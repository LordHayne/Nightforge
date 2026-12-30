// The waits a pause leaves asleep for good, woken once the game runs on (after-pause.c, part of hide-steam-dock.dylib).
#ifndef NIGHTFORGE_AFTER_PAUSE_H
#define NIGHTFORGE_AFTER_PAUSE_H

#include <stdint.h>

// A thread at a look: its number, and the processor time it has used so far.
typedef struct {
    uint64_t thread, used;
} nightforge_sleeper;

// Whether the thread waited at the first look too and hasn't run since: `before` holds the `count` threads that waited then.
int nightforge_slept_on(const nightforge_sleeper *before, unsigned count, nightforge_sleeper now);

#endif
