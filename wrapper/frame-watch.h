// Every frame's time on the screen, and the shaders built meanwhile (frame-watch.m, part of hide-steam-dock.dylib).
#ifndef NIGHTFORGE_FRAME_WATCH_H
#define NIGHTFORGE_FRAME_WATCH_H

#include <stddef.h>
#include <stdint.h>

// The times between two frames, a count for each millisecond; the last one holds everything from 250 ms on.
#define NIGHTFORGE_FRAME_BINS 251
typedef struct {
    uint32_t bins[NIGHTFORGE_FRAME_BINS];
    uint32_t frames;    // times counted
    uint32_t dropped;   // handed over and never shown
    double longest;     // milliseconds
} nightforge_frame_times;

void nightforge_frame_add(nightforge_frame_times *times, double milliseconds);
// The time a share of the frames stays within (0.99: the 99th percentile), to the millisecond; 0 without frames.
int nightforge_frame_within(const nightforge_frame_times *times, double share);

// Begins to watch what this process draws: once, on the main thread, with the device its Metal layer draws on. Only under a
// hidden switch of the app's (PlayPermit.Allows.frames), never with an anti-cheat.
#ifdef __OBJC__
#import <objc/objc.h>
void nightforge_watch_frames(id device, const char *program);
#endif

#endif
