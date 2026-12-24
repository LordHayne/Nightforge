// Measuring only (the hidden switch play.frames): when each frame really came onto the screen, and what the game built
// meanwhile. An average hides what the player sees: God of War Ragnarök held 60 FPS on 24.12.2026 and still hung for 0.1
// to 0.5 s now and then, in bright scenes. A long frame with a shader built in it is the shader's; one without is not.
//
// - Metal says for each drawable when it was shown (addPresentedHandler:, public), 0 for one that never was. That is the
//   screen's own time: a frame that missed its beat shows here as 33 ms, while the game handed it over evenly.
// - The calls that build shaders and pipelines on the game's own threads are timed. They go on to Metal unchanged.
//
// Every minute a line with the spread, and one for each frame over 50 ms, 40 a minute at most:
//   [nightforge-frames] game: at 1766534472 60 s, 3580 frames, 95% 17, 99% 18, 99.9% 121 ms, longest 326 ms, over 25 ms 9, dropped 0, shaders 14 in 402 ms
//   [nightforge-frames] game: at 1766534460 long 326 ms, shaders 3 in 291 ms, longest 210 ms

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <os/lock.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include "frame-watch.h"

typedef struct { uint32_t count; double all, longest; } Built;

static os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
static nightforge_frame_times times;
static Built sinceFrame, sinceLine;
static double shownLast, lineSince;
static int longLines;
static char name[128];

static void say(const char *line, int length, size_t size) {
    if (length > 0) (void)write(2, line, (size_t)length < size ? (size_t)length : size - 1);
}

static void shown(double at) {
    char minute[384], one[256];
    int minuteLength = 0, oneLength = 0;
    os_unfair_lock_lock(&lock);
    if (at <= 0) {
        times.dropped++;
        os_unfair_lock_unlock(&lock);
        return;
    }
    if (!lineSince) lineSince = at;
    double gap = shownLast ? (at - shownLast) * 1000 : 0;
    if (gap > 0) {
        nightforge_frame_add(&times, gap);
        if (gap > 50 && longLines++ < 40)
            oneLength = snprintf(one, sizeof one, "[nightforge-frames] %s: at %ld long %.0f ms, shaders %u in %.0f ms, longest %.0f ms\n",
                                 name, (long)time(NULL), gap, sinceFrame.count, sinceFrame.all, sinceFrame.longest);
    }
    if (at > shownLast) shownLast = at;
    sinceFrame = (Built){0};
    if (at - lineSince >= 60) {
        uint32_t late = 0;
        for (int i = 25; i < NIGHTFORGE_FRAME_BINS; i++) late += times.bins[i];
        minuteLength = snprintf(minute, sizeof minute,
            "[nightforge-frames] %s: at %ld %.0f s, %u frames, 95%% %d, 99%% %d, 99.9%% %d ms, longest %.0f ms, over 25 ms %u, dropped %u, shaders %u in %.0f ms\n",
            name, (long)time(NULL), at - lineSince, times.frames, nightforge_frame_within(&times, 0.95), nightforge_frame_within(&times, 0.99),
            nightforge_frame_within(&times, 0.999), times.longest, late, times.dropped, sinceLine.count, sinceLine.all);
        memset(&times, 0, sizeof times);
        sinceLine = (Built){0};
        lineSince = at;
        longLines = 0;
    }
    os_unfair_lock_unlock(&lock);
    say(one, oneLength, sizeof one);
    say(minute, minuteLength, sizeof minute);
}

static id (*metalNextDrawable)(id, SEL);

static id watchedNextDrawable(id self, SEL _cmd) {
    id drawable = metalNextDrawable(self, _cmd);
    [(id<MTLDrawable>)drawable addPresentedHandler:^(id<MTLDrawable> done) { shown(done.presentedTime); }];
    return drawable;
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
    int frames = put(NSClassFromString(@"CAMetalLayer"), "nextDrawable", (IMP)watchedNextDrawable, &metalNextDrawable);
    fprintf(stderr, "[nightforge-frames] %s: at %ld watching, %d of 5 calls that build shaders%s\n", name, (long)time(NULL), calls,
            frames ? "" : ", but no frames");
}
