// What Nightforge's library may do in a game's own process while it plays (part of hide-steam-dock.dylib): the display
// switched while the game runs, a look at how its picture reaches the screen, Wine's empty window picture out of the
// way (game-window.m), and one screen only for a game in console mode (one-screen.c).
#ifndef NIGHTFORGE_PLAY_PERMIT_H
#define NIGHTFORGE_PLAY_PERMIT_H

// The permit's number, PlayPermit.Allows in the app. A game without a permit gets none of it.
#define NIGHTFORGE_PLAY_DISPLAY 1  // the performance display or Nightforge's own line, as the player switches it
#define NIGHTFORGE_PLAY_LOOK 2     // reads whether the picture is Direct, and says it in the log
#define NIGHTFORGE_PLAY_CLEAR 4    // takes Wine's own picture of the window away where the game's covers it
// Two tries for Direct in a game on D3DMetal, one at a time, to be measured (game-window.m):
#define NIGHTFORGE_PLAY_COLOUR 16  // its picture carries no colour space, so macOS converts nothing
#define NIGHTFORGE_PLAY_FORMAT 32  // its 10-bit picture in the order macOS's own have, blue first
#define NIGHTFORGE_PLAY_FRAMES 8   // measuring: each frame's time on the screen and the shaders built meanwhile (frame-watch.m)

// What the permit file allows the program this process runs, 0 for nothing: no file (a game with an anti-cheat or a
// cheat protection of its own never gets one), another game's folder, or a process Wine hasn't named yet. The file is
// "<number>\n<Windows folder of the game>\n", read as d3dmetal-pace.h reads its own, once per process.
int nightforge_play_allows(void);

// The program this process runs as Wine names it ("C:\…\game.exe"), NULL before Wine has.
const char *nightforge_play_program(void);

#endif
