// What Nightforge's library may do in a game's own process while it plays (part of hide-steam-dock.dylib): the display
// switched while the game runs, a look at how its picture reaches the screen, Wine's empty window picture out of the
// way, D3DMetal's picture as macOS shows it Direct (game-window.m), the waits a pause left asleep woken (after-pause.c), and
// one screen only for a game in console mode (one-screen.c), and the screen's sharp picture kept (sharp-picture.c).
#ifndef NIGHTFORGE_PLAY_PERMIT_H
#define NIGHTFORGE_PLAY_PERMIT_H

// The permit's number, PlayPermit.Allows in the app. A game without a permit gets none of it.
#define NIGHTFORGE_PLAY_DISPLAY 1  // the performance display or Nightforge's own line, as the player switches it
#define NIGHTFORGE_PLAY_LOOK 2     // reads whether the picture is Direct, and says it in the log
#define NIGHTFORGE_PLAY_CLEAR 4    // takes Wine's own picture of the window away where the game's covers it
#define NIGHTFORGE_PLAY_FRAMES 8   // measuring: each frame's time on the screen and the shaders built meanwhile (frame-watch.m)
#define NIGHTFORGE_PLAY_DIRECT 16  // a 10-bit picture of D3DMetal's in the order macOS shows Direct, blue first
#define NIGHTFORGE_PLAY_MEMORY 32  // D3DMetal's word on the graphics memory put right (d3dmetal-memory.m)
#define NIGHTFORGE_PLAY_RESUME 128  // the waits a pause left asleep, woken once the game runs on (after-pause.c)
#define NIGHTFORGE_PLAY_SHARP 256  // a full screen of the game's own keeps the screen's sharp picture (sharp-picture.c)
#define NIGHTFORGE_PLAY_RATE 512   // … but not before a faster one: the player wants every frame

// What the permit file allows the program this process runs, 0 for nothing: no file (a game with an anti-cheat or a
// cheat protection of its own never gets one), another game's folder, or a process Wine hasn't named yet. The file is
// "<number>\n<Windows folder of the game>\n", read as d3dmetal-pace.h reads its own, once per process.
int nightforge_play_allows(void);

// The same, asked as the library loads: Wine hasn't named the process yet, and its loader still stands in front of the
// program ("wine C:\\…\\game.exe"). Nothing is remembered of it. For what a process without a window needs too.
int nightforge_play_allows_from_start(void);

// The program this process runs as Wine names it ("C:\…\game.exe"), NULL before Wine has.
const char *nightforge_play_program(void);

// Every CAMetalLayer asked for 10 bits red first gets them blue first from here on (game-window.m). Once, only in a process
// that has D3DMetal and whose permit has NIGHTFORGE_PLAY_DIRECT.
void nightforge_blue_first(void);

#endif
