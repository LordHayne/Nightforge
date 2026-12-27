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

// From this much memory on a game may plan with all that Metal recommends; below, this much is left to macOS and the programs
// beside the game. (The test builds the library with others, to run a small Mac's rule on any.)
#ifndef NIGHTFORGE_ALL_GRAPHICS_FROM
#define NIGHTFORGE_ALL_GRAPHICS_FROM (24ull * 1024 * 1024 * 1024)
#endif
#ifndef NIGHTFORGE_LEFT_TO_THE_MAC
#define NIGHTFORGE_LEFT_TO_THE_MAC (3ull * 1024 * 1024 * 1024)
#endif

// What a game may plan with for its graphics on this Mac now (Thomas, 27.12.2026).
// - 24 GB and more: all that Metal recommends, as D3DMetal 4 says it. Measured with God of War Ragnarök on 24 GB; with less the
//   game showed its graphics memory in red, 104 % full, at 60 FPS all the same.
// - Less: the Mac's memory without 3 GB for macOS and the programs beside the game and without what the game holds for itself.
//   Never over Metal's working set, never under half of it, in steps of 256 MB so a game doesn't move its textures for every
//   small change. Calculated, no such Mac was measured: God of War Ragnarök holds 17 GB, a Mac with 16 would only swap.
// 0 where the Mac didn't tell enough.
uint64_t nightforge_memory_budget(const nightforge_memory *now);

// The budget to say after `before`: less at once, more only from 512 MB on. A game that holds just about a step's worth would else
// be told 256 MB more and less by turns, every second.
uint64_t nightforge_memory_settled(uint64_t before, uint64_t now);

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
