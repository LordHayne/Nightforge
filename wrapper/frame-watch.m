// Measuring only (the hidden switch gameTest.playFrames): when each frame really came onto the screen, and what the game built
// meanwhile. An average hides what the player sees: God of War Ragnarök held 60 FPS on 24.12.2026 and still hung for 0.1
// to 0.5 s now and then, in bright scenes. A long frame the GPU worked through is an effect that costs too much; one with
// shaders built in it is theirs; one with neither waited for something else (loading, a lock); and one that was asked for
// in time was late on the way to the screen.
//
// - Metal says for each drawable when it was shown (addPresentedHandler:, public), 0 for one that never was. That is the
//   screen's own time: a frame that missed its beat shows here as 33 ms, while the game handed it over evenly.
// - The calls that build shaders and pipelines on the game's own threads are timed. They go on to Metal unchanged.
// - Each command buffer says when the GPU began and ended it (GPUStartTime, public). Counted up to the frame shown next,
//   overlaps once: a frame or two apart from the one it belongs to, near enough for a long one.
//
// - What the game asked for counts too, shown or not. God of War with its Vsync off held 60 FPS and macOS named no time for
//   a single frame (24.12.2026): how long it waited for a free picture says whether the way to the screen holds it back or
//   the game itself.
//
// - A picture on every beat can still show a movement that jumps: when the game takes its steps unevenly, or a frame is seen
//   sooner or later after it was asked for than its neighbours. So the line has both ends of each: "1% within" and "99% within"
//   between two asked for, and from asking to seeing (God of War at a small fire, 27.12.2026: 3601 of 3601 beats, and it stuttered).
//
// - What the memory did in that minute, for this process and the Mac. A GPU that waits for memory brought back from the disk
//   and one with too much to draw look the same in the times alone (God of War Ragnarök at 6 FPS, 25.12.2026).
//
// Every minute a line with the spread, and one for each frame that missed a beat (over 30 ms, and half as long again as the minute before had them), 40 a minute at most:
//   [nightforge-frames] game: at 1766534472 60 s, 3580 frames, 95% 17, 99% 18, 99.9% 121 ms, longest 326 ms, over 25 ms 9, dropped 0, gpu 12.4 ms a frame, shaders 14 in 402 ms, asked 3581 times, 1% within 15, 99% within 18, 99.9% within 119, longest gap 320 ms, seen after 31 to 35 ms, waited 6.1 ms a frame, at most 17 ms, made ready in 0.4 ms a frame, memory: graphics 9120 MB of 13568, process 14950, free 1800, back from the disk 0, out to it 0 MB
//   [nightforge-frames] game: at 1766534460 long 326 ms, asked for after 310 ms, gpu 12 ms, shaders 3 in 291 ms, longest 210 ms, back from the disk since the line before 0 MB

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <os/lock.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include "d3dmetal-memory.h"
#include "frame-watch.h"

/// How often the minute's line comes; a test doesn't wait that long.
#ifndef NIGHTFORGE_FRAME_LINE_SECONDS
#define NIGHTFORGE_FRAME_LINE_SECONDS 60
#endif

typedef struct { uint32_t count; double all, longest; } Built;

static os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
static nightforge_frame_times times, asks;  // between two frames shown, and between two asked for
static nightforge_frame_times lag;          // from asking for a frame to seeing it
static Built sinceFrame, sinceLine;
static double shownLast, askedLast, lineSince;
static double usual;                       // milliseconds between two frames in the minute before: 33 in a game held to 30
static double askLast, waited, waitedLongest;
static double gpuUntil, gpuSinceFrame, gpuSinceLine;  // seconds
static double kernelSinceLine;             // seconds macOS took to make the work ready, before the GPU began it
static uint64_t swappedInLast, swappedOutLast, swappedInLong;
static int longLines;
static char name[128];

static void say(const char *line, int length, size_t size) {
    if (length > 0) (void)write(2, line, (size_t)length < size ? (size_t)length : size - 1);
}

static void shown(double at, double asked) {
    char one[320];
    int oneLength = 0;
    os_unfair_lock_lock(&lock);
    if (at <= 0) {
        times.dropped++;
        os_unfair_lock_unlock(&lock);
        return;
    }
    double gap = shownLast ? (at - shownLast) * 1000 : 0;
    if (at > asked) nightforge_frame_add(&lag, (at - asked) * 1000);
    if (gap > 0) {
        nightforge_frame_add(&times, gap);
        if (gap > 30 && gap > usual * 1.5 && longLines++ < 40) {  // two beats of 60 Hz are 33 ms: one missed beat is what a player feels as a hitch
            uint64_t in = nightforge_look_at_memory().swapped_in;
            oneLength = snprintf(one, sizeof one,
                "[nightforge-frames] %s: at %ld long %.0f ms, asked for after %.0f ms, gpu %.0f ms, shaders %u in %.0f ms, longest %.0f ms, back from the disk since the line before %llu MB\n",
                name, (long)time(NULL), gap, (asked - askedLast) * 1000, gpuSinceFrame * 1000, sinceFrame.count, sinceFrame.all, sinceFrame.longest,
                swappedInLong ? (in - swappedInLong) >> 20 : 0);
            swappedInLong = in;
        }
    }
    if (at > shownLast) {
        shownLast = at;
        askedLast = asked;
    }
    sinceFrame = (Built){0};
    gpuSinceFrame = 0;
    os_unfair_lock_unlock(&lock);
    say(one, oneLength, sizeof one);
}

/// A frame the game asked for at `asked` and got a picture for at `got`. The minute's line comes from here, not from the
/// frames shown: it's due as well when none ever is.
static void askedFor(double asked, double got) {
    char minute[960];
    int length = 0;
    os_unfair_lock_lock(&lock);
    if (!lineSince) lineSince = asked;
    if (askLast) nightforge_frame_add(&asks, (asked - askLast) * 1000);
    askLast = asked;
    double wait = (got - asked) * 1000;
    waited += wait;
    if (wait > waitedLongest) waitedLongest = wait;
    if (asked - lineSince >= NIGHTFORGE_FRAME_LINE_SECONDS && asks.frames) {
        uint32_t late = 0;
        for (int i = 25; i < NIGHTFORGE_FRAME_BINS; i++) late += times.bins[i];
        nightforge_memory_look memory = nightforge_look_at_memory();
        length = snprintf(minute, sizeof minute,
            "[nightforge-frames] %s: at %ld %.0f s, %u frames, 95%% %d, 99%% %d, 99.9%% %d ms, longest %.0f ms, over 25 ms %u, dropped %u, gpu %.1f ms a frame, shaders %u in %.0f ms, "
            "asked %u times, 1%% within %d, 99%% within %d, 99.9%% within %d, longest gap %.0f ms, seen after %d to %d ms, waited %.1f ms a frame, at most %.0f ms, "
            "made ready in %.1f ms a frame, memory: graphics %llu MB of %llu, process %llu, free %llu, back from the disk %llu, out to it %llu MB\n",
            name, (long)time(NULL), asked - lineSince, times.frames, nightforge_frame_within(&times, 0.95), nightforge_frame_within(&times, 0.99),
            nightforge_frame_within(&times, 0.999), times.longest, late, times.dropped, gpuSinceLine * 1000 / asks.frames,
            sinceLine.count, sinceLine.all, asks.frames, nightforge_frame_within(&asks, 0.01), nightforge_frame_within(&asks, 0.99),
            nightforge_frame_within(&asks, 0.999), asks.longest, nightforge_frame_within(&lag, 0.01), nightforge_frame_within(&lag, 0.99), waited / asks.frames, waitedLongest, kernelSinceLine * 1000 / asks.frames,
            memory.process.graphics >> 20, memory.budget >> 20, memory.process.footprint >> 20, memory.free >> 20,
            swappedInLast ? (memory.swapped_in - swappedInLast) >> 20 : 0, swappedOutLast ? (memory.swapped_out - swappedOutLast) >> 20 : 0);
        swappedInLast = memory.swapped_in;
        swappedOutLast = memory.swapped_out;
        usual = nightforge_frame_within(&times, 0.5);
        memset(&times, 0, sizeof times);
        memset(&asks, 0, sizeof asks);
        memset(&lag, 0, sizeof lag);
        sinceLine = (Built){0};
        gpuSinceLine = kernelSinceLine = waited = waitedLongest = 0;
        lineSince = asked;
        longLines = 0;
    }
    os_unfair_lock_unlock(&lock);
    say(minute, length, sizeof minute);
}

static id (*metalNextDrawable)(id, SEL);

static id watchedNextDrawable(id self, SEL _cmd) {
    double asked = clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e9;  // before it waits for a free one
    id drawable = metalNextDrawable(self, _cmd);
    askedFor(asked, clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e9);
    [(id<MTLDrawable>)drawable addPresentedHandler:^(id<MTLDrawable> done) { shown(done.presentedTime, asked); }];
    return drawable;
}

// MARK: - What the GPU worked

static void (*metalCommit)(id, SEL);

static void watchedCommit(id self, SEL _cmd) {
    [(id<MTLCommandBuffer>)self addCompletedHandler:^(id<MTLCommandBuffer> done) {
        double from = done.GPUStartTime, to = done.GPUEndTime;
        double ready = done.kernelEndTime - done.kernelStartTime;
        os_unfair_lock_lock(&lock);
        if (ready > 0) kernelSinceLine += ready;
        if (from < gpuUntil) from = gpuUntil;
        if (from > 0 && to > from) {
            gpuSinceFrame += to - from;
            gpuSinceLine += to - from;
            gpuUntil = to;
        }
        os_unfair_lock_unlock(&lock);
    }];
    metalCommit(self, _cmd);
}

// MARK: - What is built

/// One of these calls may go through another: only the outermost counts.
static _Thread_local int inside;

static double seconds(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e9; }
static double began(void) { return inside++ ? 0 : seconds(); }

static void ended(double from) {
    if (--inside || !from) return;
    double took = (seconds() - from) * 1000;
    os_unfair_lock_lock(&lock);
    for (Built *built = &sinceFrame; built; built = built == &sinceFrame ? &sinceLine : NULL) {
        built->count++;
        built->all += took;
        if (took > built->longest) built->longest = took;
    }
    os_unfair_lock_unlock(&lock);
}

static id (*metalRender)(id, SEL, id, NSUInteger, id *, NSError **);
static id (*metalMesh)(id, SEL, id, NSUInteger, id *, NSError **);
static id (*metalCompute)(id, SEL, id, NSUInteger, id *, NSError **);
static id (*metalLibraryData)(id, SEL, id, NSError **);
static id (*metalLibraryFile)(id, SEL, id, NSError **);

#define TIMED(result) double from = began(); id made = result; ended(from); return made
static id timedRender(id self, SEL _cmd, id what, NSUInteger options, id *reflection, NSError **error) {
    TIMED(metalRender(self, _cmd, what, options, reflection, error));
}
static id timedMesh(id self, SEL _cmd, id what, NSUInteger options, id *reflection, NSError **error) {
    TIMED(metalMesh(self, _cmd, what, options, reflection, error));
}
static id timedCompute(id self, SEL _cmd, id what, NSUInteger options, id *reflection, NSError **error) {
    TIMED(metalCompute(self, _cmd, what, options, reflection, error));
}
static id timedLibraryData(id self, SEL _cmd, id what, NSError **error) { TIMED(metalLibraryData(self, _cmd, what, error)); }
static id timedLibraryFile(id self, SEL _cmd, id what, NSError **error) { TIMED(metalLibraryFile(self, _cmd, what, error)); }

/// Metal's own is known before anything can come through the new one: the game's threads run on meanwhile.
static int put(Class class, const char *selector, IMP ours, void *original) {
    Method method = class ? class_getInstanceMethod(class, sel_registerName(selector)) : NULL;
    if (!method) return 0;
    *(IMP *)original = method_getImplementation(method);
    method_setImplementation(method, ours);
    return 1;
}

void nightforge_watch_frames(id device, const char *program) {
    static BOOL watching;
    if (watching || !device) return;
    watching = YES;
    const char *file = program ? strrchr(program, '\\') : NULL;
    strlcpy(name, file ? file + 1 : "?", sizeof name);
    Class class = object_getClass(device);
    int calls = put(class, "newRenderPipelineStateWithDescriptor:options:reflection:error:", (IMP)timedRender, &metalRender)
        + put(class, "newRenderPipelineStateWithMeshDescriptor:options:reflection:error:", (IMP)timedMesh, &metalMesh)
        + put(class, "newComputePipelineStateWithDescriptor:options:reflection:error:", (IMP)timedCompute, &metalCompute)
        + put(class, "newLibraryWithData:error:", (IMP)timedLibraryData, &metalLibraryData)
        + put(class, "newLibraryWithFile:error:", (IMP)timedLibraryFile, &metalLibraryFile);
    // The class that commits is the driver's, not one with a public name: a queue of our own shows it.
    id<MTLCommandQueue> queue = [(id<MTLDevice>)device newCommandQueue];
    int gpu = put(object_getClass([queue commandBuffer]), "commit", (IMP)watchedCommit, &metalCommit);
    [queue release];
    int frames = put(NSClassFromString(@"CAMetalLayer"), "nextDrawable", (IMP)watchedNextDrawable, &metalNextDrawable);
    fprintf(stderr, "[nightforge-frames] %s: at %ld watching, %d of 5 calls that build shaders%s%s\n", name, (long)time(NULL), calls,
            gpu ? "" : ", no GPU times", frames ? "" : ", no frames");
}
