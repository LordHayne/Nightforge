// The graphics memory a game on Apple's D3DMetal is told of (d3dmetal-memory.m, part of hide-steam-dock.dylib).
#ifndef NIGHTFORGE_D3DMETAL_MEMORY_H
#define NIGHTFORGE_D3DMETAL_MEMORY_H

#include <stdint.h>

// All in bytes.
typedef struct {
    uint64_t physical;     // the Mac's memory
    uint64_t working_set;  // what Metal recommends a process to use at most (recommendedMaxWorkingSetSize)
    uint64_t footprint;    // what this process holds in all, graphics included
    uint64_t graphics;     // what Metal has given it (currentAllocatedSize)
} nightforge_memory;

// What a game may plan with for its graphics on this Mac: all that Metal recommends, as D3DMetal 4 says it. The game gets what
// the Mac has (Thomas, 27.12.2026). Until then it was what macOS and the game's own memory left, 11.5 of 24 GB in God of War
// Ragnarök: the game showed its graphics memory in red, 104 % full, at 60 FPS all the same. 0 where the Mac didn't tell.
uint64_t nightforge_memory_budget(const nightforge_memory *now);

// DXGI_QUERY_VIDEO_MEMORY_INFO.
typedef struct { uint64_t budget, usage, reservable, reserved; } nightforge_video_memory;

// D3DMetal's answer for the Mac's own memory ("local"), put right. 1 when anything in it changed.
int nightforge_memory_right(nightforge_video_memory *answer, uint64_t budget, uint64_t graphics);

// From the first D3DMetal image on, once, in a process whose permit has NIGHTFORGE_PLAY_MEMORY.
void nightforge_right_memory(void);

// For the measuring line (frame-watch.m): this process and the Mac now, and pages the Mac has brought back from the disk
// and put there since it started.
typedef struct {
    nightforge_memory process;
    uint64_t budget, free, swapped_in, swapped_out;
} nightforge_memory_look;
nightforge_memory_look nightforge_look_at_memory(void);

#endif
