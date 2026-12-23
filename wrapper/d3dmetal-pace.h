// Nightforge's frame limit for games on Apple's D3DMetal (d3dmetal-pace.m, part of hide-steam-dock.dylib).
#ifndef NIGHTFORGE_D3DMETAL_PACE_H
#define NIGHTFORGE_D3DMETAL_PACE_H
// The marker and the permit let the library's other work on D3DMetal in as well (d3dmetal-registers.c).

#include <stddef.h>
#include <stdint.h>

// The marker in a process's environment, "1" where its Steam (or a store game's own start) may hold a limit on D3DMetal
// (D3DMetalPace.marker in the app). Nightforge's own start never sets it for a game with an anti-cheat or a cheat
// protection of its own, but such a game can inherit it (from a Steam that began with it, when it starts beside a running
// game or from Steam's own window): then the permit is missing, and there is no hook and no counting. It says
// nothing of the limit, so Steam keeps it from one D3DMetal game to the next.
#define NIGHTFORGE_PACE_MARKER "NIGHTFORGE_D3DMETAL_PACE"

// Whether `marker`, the variable's value or NULL, is that "1".
int nightforge_pace_marked(const char *marker);

// Whether Nightforge's library may do anything in a process on D3DMetal: the limit the permit says, 0 where the start has
// none, -1 where it may not. Three things have to agree, each from a different place:
// `marker` – NIGHTFORGE_PACE_MARKER from the environment the process inherited;
// `permit` – the text of Nightforge's permit file, written for one start only and never for a game with an
//   anti-cheat or a cheat protection of its own: "<limit>\n<Windows folder of the game>\n", the limit 0…1000;
// `program` – the process's argv[0], which Wine sets to the Windows path of the program it runs.
// The program has to lie in the permit's folder (case and slashes aside).
int nightforge_pace_permitted(const char *marker, const char *permit, const char *program);

// The frame limit a process gets, 0 for none: that of nightforge_pace_permitted.
int nightforge_pace_limit(const char *marker, const char *permit, const char *program);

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
