// The arithmetic of frame-watch.m, apart so a test can run it on made-up times (tests/GameWindowTest).
#include <math.h>
#include "frame-watch.h"

void nightforge_frame_add(nightforge_frame_times *times, double milliseconds) {
    if (!(milliseconds >= 0)) return;
    int bin = milliseconds >= NIGHTFORGE_FRAME_BINS - 1 ? NIGHTFORGE_FRAME_BINS - 1 : (int)lround(milliseconds);
    times->bins[bin]++;
    times->frames++;
    if (milliseconds > times->longest) times->longest = milliseconds;
}

int nightforge_frame_within(const nightforge_frame_times *times, double share) {
    if (!times->frames) return 0;
    uint64_t wanted = (uint64_t)ceil(share * times->frames), seen = 0;
    for (int i = 0; i < NIGHTFORGE_FRAME_BINS; i++) {
        seen += times->bins[i];
        if (seen >= wanted) return i;
    }
    return NIGHTFORGE_FRAME_BINS - 1;
}
