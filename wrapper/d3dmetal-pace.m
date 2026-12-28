// Nightforge's frame limit (60 FPS, say) for games on Apple's D3DMetal, which has no switch for one: D3DMetal 3.0
// hands each frame over with -[MTLCommandBuffer presentDrawable:], D3DMetal 4 on its Metal 4 backend, which has no such
// command buffers, with the drawable's own present, or one of its two others with a time. DXMT holds the same limit with
// presentDrawable:afterMinimumDuration: (its winemetal.so; d3d11.preferredMaxFrameRate), so here a D3DMetal
// process gets that too: each frame is shown no sooner than 1/limit seconds after the one before, on the
// display's beat. For that beat to count, the layer's display sync stays on.
//
// Only in a process that loads D3DMetal.framework, with Nightforge's marker in its environment (d3dmetal-pace.h), a
// permit file that Nightforge wrote for this one game's start (neither ever for a game with an anti-cheat or a cheat
// protection of its own), and Metal's class and methods there. The limit stands in the permit alone, read once when D3DMetal
// loads; 0 is a start without one. The same permit has d3dmetal-registers.c called from here.
// Anything missing: nothing is changed, not even the sync. One line in the log when it takes hold.
// docs/ENTWURF-D3DMETAL-FPS.md.
//
// The same frames are counted on their way through, and their rate goes to the log every 10 s for two minutes, then every
// minute – the line DXMT and Nightforge's Vulkan layer write, so FramePacing.swift learns on D3DMetal too which limit the
// game holds on this Mac. Only where the limit holds: nothing more is hooked for it, and a process that gets no limit is
// left alone as before. Per frame it's one look at the clock and a few comparisons; no thread, no timer, nothing waits.
//
// Metal and QuartzCore aren't linked: the library is in every Wine process, and one without D3DMetal – Steam, its web
// helpers, a game with an anti-cheat – loads neither for it (docs/AUDIT-0.3.5.md, M1). They're opened here, in a
// process that has D3DMetal (which has them already), and their classes looked up by name.

#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <crt_externs.h>
#import <mach-o/dyld.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "d3dmetal-memory.h"
#include "d3dmetal-pace.h"
#include "d3dmetal-registers.h"
#include "d3dmetal-tessellation.h"
#include "play-permit.h"

static int paceLimit;
static void (*originalPresent)(id, SEL, id);
static void (*originalDrawablePresent)(id, SEL);
static void (*originalDrawableAfter)(id, SEL, CFTimeInterval);
static void (*originalDrawableAt)(id, SEL, CFTimeInterval);
static void (*originalSetDisplaySync)(id, SEL, BOOL);

/// Inside the paced call on this thread: should Metal's presentDrawable:afterMinimumDuration: ever hand on to
/// presentDrawable: itself, that one goes to Metal's own instead of round again – a loop that would end the game
/// (docs/AUDIT-0.3.5.md, S1).
static _Thread_local int insidePaced;
/// Metal did hand on that way: it then calls the drawable's plain present itself, at its own time and on its own thread,
/// for a frame that was paced and counted already.
static atomic_int metalHandsOn;

/// Once every 10 s or minute: apart, so a frame in between carries nothing of it.
static __attribute__((noinline)) void logPeriod(const nightforge_pace_period *ended) {
    char line[1280];
    char **argv = *_NSGetArgv();  // Wine has put the program's Windows path there
    if (nightforge_pace_line(line, sizeof line, argv ? argv[0] : NULL, ended)) fputs(line, stderr);
}

/// A frame the game handed over. Should two threads present at the very same moment, the second one's frame goes
/// uncounted rather than having it wait.
static void countFrame(void) {
    static atomic_flag counting = ATOMIC_FLAG_INIT;
    static nightforge_pace_count count;
    nightforge_pace_period ended;
    if (atomic_flag_test_and_set_explicit(&counting, memory_order_acquire)) return;
    int due = nightforge_pace_frame(&count, clock_gettime_nsec_np(CLOCK_UPTIME_RAW), &ended);
    atomic_flag_clear_explicit(&counting, memory_order_release);
    if (due) logPeriod(&ended);
}

/// One line for each way this process hands its frames over, at the first one: a limit that doesn't hold shows here.
static void sayWay(int way) {
    static const char *const names[] = {"a command buffer", "the drawable itself", "the drawable, after a duration", "the drawable, at a time"};
    static atomic_uint said;
    if (atomic_load_explicit(&said, memory_order_relaxed) & 1u << way) return;
    if (atomic_fetch_or(&said, 1u << way) & 1u << way) return;
    fprintf(stderr, "info:  [nightforge] D3DMetal hands its pictures over through %s\n", names[way]);
}

static void pacedPresent(id self, SEL _cmd, id drawable) {
    if (insidePaced) {
        atomic_store_explicit(&metalHandsOn, 1, memory_order_relaxed);
        originalPresent(self, _cmd, drawable);
        return;
    }
    sayWay(0);
    insidePaced = 1;
    ((void (*)(id, SEL, id, CFTimeInterval))objc_msgSend)(self, @selector(presentDrawable:afterMinimumDuration:),
                                                          drawable, 1.0 / paceLimit);
    insidePaced = 0;
    countFrame();
}

/// The same limit on Metal 4, where the game asks the drawable itself. A frame from a command buffer comes by here too, once
/// Metal shows it: with the limit's own duration, so it goes through as it is.
static void paceDrawable(id drawable, CFTimeInterval duration, int way) {
    sayWay(way);
    insidePaced = 1;
    originalDrawableAfter(drawable, @selector(presentAfterMinimumDuration:), duration);
    insidePaced = 0;
    countFrame();
}

static void pacedDrawablePresent(id self, SEL _cmd) {
    if (insidePaced || atomic_load_explicit(&metalHandsOn, memory_order_relaxed)) originalDrawablePresent(self, _cmd);
    else paceDrawable(self, 1.0 / paceLimit, 1);
}

static void pacedDrawableAfter(id self, SEL _cmd, CFTimeInterval duration) {
    if (insidePaced || duration == 1.0 / paceLimit) originalDrawableAfter(self, _cmd, duration);
    else paceDrawable(self, duration > 1.0 / paceLimit ? duration : 1.0 / paceLimit, 2);
}

/// The time asked for is a beat or two of the display ahead: the limit is longer than that, and takes its place.
static void pacedDrawableAt(id self, SEL _cmd, CFTimeInterval time) {
    if (insidePaced) originalDrawableAt(self, _cmd, time);
    else paceDrawable(self, 1.0 / paceLimit, 3);
}

/// Metal's own is known before the first call can come through ours: the game draws on another thread.
static void put(Method method, IMP ours, void *original) {
    *(IMP *)original = method_getImplementation(method);
    method_setImplementation(method, ours);
}

static void syncedSetDisplaySync(id self, SEL _cmd, BOOL enabled) {
    originalSetDisplaySync(self, _cmd, YES);
}

static char *permitText(void) {
    const char *home = getenv("HOME");
    if (!home) return NULL;
    char path[1024];
    if (snprintf(path, sizeof path, "%s/Library/Application Support/Nightforge/d3dmetal-pace", home) >= (int)sizeof path) return NULL;
    FILE *file = fopen(path, "r");
    if (!file) return NULL;
    char *text = calloc(1, 2048);
    if (text) fread(text, 1, 2047, file);
    fclose(file);
    return text;
}

static void takeHold(void) {
    char **argv = *_NSGetArgv();
    char *permit = permitText();
    int limit = nightforge_pace_permitted(getenv(NIGHTFORGE_PACE_MARKER), permit, argv ? argv[0] : NULL);
    free(permit);
    if (limit < 0) return;
    // With a limit or without one: a game on D3DMetal crashes without it (d3dmetal-registers.c).
    if (nightforge_keep_thread_blocks())
        fputs("info:  [nightforge] D3DMetal: a thread keeps macOS's block after a signal, so macOS's locks stay whole\n", stderr);
    BOOL direct = (nightforge_play_allows() & NIGHTFORGE_PLAY_DIRECT) != 0;
    BOOL memory = (nightforge_play_allows() & NIGHTFORGE_PLAY_MEMORY) != 0;
    BOOL tessellation = (nightforge_play_allows() & NIGHTFORGE_PLAY_TESSELLATION) != 0;
    if (!limit && !direct && !memory && !tessellation) return;
    if (!dlopen("/System/Library/Frameworks/Metal.framework/Metal", RTLD_NOW | RTLD_NOLOAD)
        && !dlopen("/System/Library/Frameworks/Metal.framework/Metal", RTLD_NOW)) return;
    if (tessellation) nightforge_limit_tessellation();  // first: the game may build shaders already
    if (memory) nightforge_right_memory();
    if (!dlopen("/System/Library/Frameworks/QuartzCore.framework/QuartzCore", RTLD_NOW)) return;
    if (direct) nightforge_blue_first();
    if (!limit) return;
    Class buffer = objc_getClass("_MTLCommandBuffer");
    Class layer = objc_getClass("CAMetalLayer");
    Method present = buffer ? class_getInstanceMethod(buffer, @selector(presentDrawable:)) : NULL;
    Method sync = layer ? class_getInstanceMethod(layer, @selector(setDisplaySyncEnabled:)) : NULL;
    if (!present || !sync || !class_getInstanceMethod(buffer, @selector(presentDrawable:afterMinimumDuration:))) return;
    paceLimit = limit;
    originalPresent = (void *)method_setImplementation(present, (IMP)pacedPresent);
    originalSetDisplaySync = (void *)method_setImplementation(sync, (IMP)syncedSetDisplaySync);
    Class drawable = objc_getClass("CAMetalDrawable");
    Method now = drawable ? class_getInstanceMethod(drawable, @selector(present)) : NULL;
    Method after = drawable ? class_getInstanceMethod(drawable, @selector(presentAfterMinimumDuration:)) : NULL;
    Method at = drawable ? class_getInstanceMethod(drawable, @selector(presentAtTime:)) : NULL;
    if (now && after && at) {
        put(after, (IMP)pacedDrawableAfter, &originalDrawableAfter);  // first: the other two go through it
        put(now, (IMP)pacedDrawablePresent, &originalDrawablePresent);
        put(at, (IMP)pacedDrawableAt, &originalDrawableAt);
    }
    fprintf(stderr, "info:  [nightforge] D3DMetal frame limit %d FPS: each frame shown no sooner than %.2f ms after the last, as DXMT does\n",
            limit, 1000.0 / limit);
}

static void imageAdded(const struct mach_header *header, intptr_t slide) {
    static int seen = 0;
    if (seen) return;
    Dl_info info;
    if (!dladdr(header, &info) || !nightforge_is_d3dmetal(info.dli_fname)) return;
    seen = 1;
    // After dyld is done with the image and Metal's classes are ready: never from inside its callback.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{ takeHold(); });
}

__attribute__((constructor)) static void watchForD3DMetal(void) {
    // Not in a process without the marker – a game with an anti-cheat, a Steam no D3DMetal game was played in yet:
    // those go without even the watch.
    if (!nightforge_pace_marked(getenv(NIGHTFORGE_PACE_MARKER))) return;
    _dyld_register_func_for_add_image(imageAdded);
}
