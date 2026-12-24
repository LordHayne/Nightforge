// One screen for Wine while Nightforge plays in console mode (one-screen.c, part of hide-steam-dock.dylib).
#ifndef NIGHTFORGE_ONE_SCREEN_H
#define NIGHTFORGE_ONE_SCREEN_H

// Wine's own programs and Steam's, by the Windows path Wine gives them: they make the list of screens every program of
// the session reads. Not a game below Steam's folder.
int nightforge_one_screen_program(const char *program);

#endif
