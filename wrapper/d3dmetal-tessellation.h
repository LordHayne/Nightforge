// A limit on a game's tessellation on Apple's D3DMetal (d3dmetal-tessellation.m, part of hide-steam-dock.dylib).
#ifndef NIGHTFORGE_D3DMETAL_TESSELLATION_H
#define NIGHTFORGE_D3DMETAL_TESSELLATION_H

// The highest factor a game that crawled gets; Direct3D's own is 64. Factor 16 took 11.7 ms without it and 2.8 with it (M5 Pro).
#define NIGHTFORGE_TESSELLATION_LIMIT 4.0f

// From D3DMetal's load on, once, in a process whose permit has NIGHTFORGE_PLAY_TESSELLATION, with Metal loaded.
void nightforge_limit_tessellation(void);

#endif
