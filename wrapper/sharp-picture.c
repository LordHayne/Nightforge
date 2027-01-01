// A game in a full screen of its own keeps the screen's sharp picture.
//
// macOS lists a size twice: 1920×1080 drawn with as many pixels, and the same page drawn with 3840×2160. A game that takes the
// screen asks Wine for 1920×1080 at 60 Hz, and Wine takes the first in the list that is as large (find_best_display_mode in
// winemac.drv/display.c), the plain one. Dishonored 2 took a TV from 4K to 1080p that way on 1.1.2027: MetalFX went on
// scaling to 4K, and the Mac sent the TV a quarter of it. Here such a change is left out, as the screen is that size already.
//
// And back: Wine ends its full screen with CGRestorePermanentDisplayConfiguration, the player's own settings. Nightforge's
// 4K isn't among those, it holds for as long as Nightforge runs (TVPicture.swift). So where a game changed nothing nothing is
// put back, and where it did the picture from before comes back instead.
//
// Only in a game with a permit (play-permit.h), never with an anti-cheat, and not in Wine's Retina mode: there 1920×1080 is a
// quarter of the 4K page (PlayPermit.allows).
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <pthread.h>
#include <stdio.h>
#include "play-permit.h"
#include "sharp-picture.h"

int nightforge_is_sharper(nightforge_picture now, nightforge_picture asked) {
    double rate = now.hz > 0 ? now.hz : 60, wanted = asked.hz > 0 ? asked.hz : 60;
    return now.width > 0 && now.width == asked.width && now.height == asked.height && fabs(rate - wanted) < 0.5
        && now.pixel_width > asked.pixel_width && now.pixel_height > asked.pixel_height;
}

static nightforge_picture picture(CGDisplayModeRef mode) {
    return (nightforge_picture){CGDisplayModeGetWidth(mode), CGDisplayModeGetHeight(mode), CGDisplayModeGetPixelWidth(mode),
                                CGDisplayModeGetPixelHeight(mode), CGDisplayModeGetRefreshRate(mode)};
}

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
// The one screen this process changed, and its mode from before. Wine changes the main screen only.
static CGDirectDisplayID changedScreen;
static CGDisplayModeRef before;

static CGError setMode(CGDirectDisplayID display, CGDisplayModeRef mode, CFDictionaryRef options) {
    if (!mode || !(nightforge_play_allows() & NIGHTFORGE_PLAY_SHARP)) return CGDisplaySetDisplayMode(display, mode, options);
    static int said = 0;
    CGError result = kCGErrorSuccess;
    pthread_mutex_lock(&lock);
    CGDisplayModeRef now = CGDisplayCopyDisplayMode(display);
    if (now && nightforge_is_sharper(picture(now), picture(mode))) {
        if (!said++) {
            nightforge_picture kept = picture(now);
            fprintf(stderr, "info:  [nightforge] The game's full screen keeps the sharp picture: %zu×%zu drawn with %zu×%zu\n",
                    kept.width, kept.height, kept.pixel_width, kept.pixel_height);
        }
    } else if (before && display == changedScreen && nightforge_is_sharper(picture(before), picture(mode))
               && CGDisplaySetDisplayMode(display, before, options) == kCGErrorSuccess) {
        // From a smaller size to the page's own: the picture from before, not the plain one.
        CGDisplayModeRelease(before);
        before = NULL;
    } else {
        result = CGDisplaySetDisplayMode(display, mode, options);
        if (result == kCGErrorSuccess && now && !before) {
            changedScreen = display;
            before = CGDisplayModeRetain(now);
        }
    }
    if (now) CGDisplayModeRelease(now);
    pthread_mutex_unlock(&lock);
    return result;
}

static void restoreSettings(void) {
    if (!(nightforge_play_allows() & NIGHTFORGE_PLAY_SHARP)) return CGRestorePermanentDisplayConfiguration();
    pthread_mutex_lock(&lock);
    if (before) {
        if (CGDisplaySetDisplayMode(changedScreen, before, NULL) != kCGErrorSuccess) CGRestorePermanentDisplayConfiguration();
        CGDisplayModeRelease(before);
        before = NULL;
    }
    pthread_mutex_unlock(&lock);
}

#ifndef NIGHTFORGE_SHARP_PLAYED  // tests/GameWindowTest/sharp.c
__attribute__((used)) static struct {
    const void *replacement, *original;
} interpose_modes[] __attribute__((section("__DATA,__interpose"))) = {
    {(const void *)setMode, (const void *)CGDisplaySetDisplayMode},
    {(const void *)restoreSettings, (const void *)CGRestorePermanentDisplayConfiguration},
};
#endif
