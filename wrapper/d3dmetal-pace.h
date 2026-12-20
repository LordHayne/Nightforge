// Nightforge's frame limit for games on Apple's D3DMetal (d3dmetal-pace.m, part of hide-steam-dock.dylib).
#ifndef NIGHTFORGE_D3DMETAL_PACE_H
#define NIGHTFORGE_D3DMETAL_PACE_H

#include <stddef.h>
#include <stdint.h>

// The limit a process gets, 0 for none. Three things have to agree, each from a different place:
// `limit` – D3DM_MAX_FPS from the environment the process inherited (1…1000);
// `permit` – the text of Nightforge's permit file, written for one start only and never for a game with an
//   anti-cheat or a cheat protection of its own: "<limit>\n<Windows folder of the game>\n";
// `program` – the process's argv[0], which Wine sets to the Windows path of the program it runs.
// The program has to lie in the permit's folder (case and slashes aside), and the permit has to name the same limit.
int nightforge_pace_limit(const char *limit, const char *permit, const char *program);

// Whether `image` (a path dyld loads) is Apple's D3DMetal.framework.
int nightforge_is_d3dmetal(const char *image);

// The frame rate for the log, counted as DXMT (engine/patches/dxmt-0.80-frame-log.patch) and Nightforge's Vulkan layer
// count theirs: a period every 10 s from the first frame for two minutes, then every minute. A pause without frames
// (loading) makes the period it falls into longer: its rate is over the time it really took, and the next one begins clean.
// Times are nanoseconds of a clock that only goes forward. All zero before the first frame.
typedef struct {
    uint64_t started;       // the first frame
    uint64_t period_start;  // the last line, or the first frame
    uint64_t last;          // the frame before
    uint64_t slowest;       // the longest time between two frames in this period
    uint32_t frames;        // in this period
} nightforge_pace_count;

typedef struct {
    uint64_t length, slowest;
    uint32_t frames;
} nightforge_pace_period;

// Counts a frame handed over at `now`. 1 when a period ends with it, which goes into `ended`; else 0.
int nightforge_pace_frame(nightforge_pace_count *count, uint64_t now, nightforge_pace_period *ended);

// The period's line for wine.log, as FramePacing.periods (FramePacing.swift) reads it:
// "info:  [nightforge-d3dmetal] Game: 58.2 FPS over 60 s, frames 17.2 ms on average, slowest 76 ms\n".
// `program` is argv[0]; its file name without ".exe" is said, as DXMT says it. 1 when the whole line fit into `line`.
int nightforge_pace_line(char *line, size_t size, const char *program, const nightforge_pace_period *ended);

#endif
