// A game in a full screen of its own keeps the screen's sharp picture (sharp-picture.c, part of hide-steam-dock.dylib).
#ifndef NIGHTFORGE_SHARP_PICTURE_H
#define NIGHTFORGE_SHARP_PICTURE_H

#include <stddef.h>

// A mode as macOS lists it: the page in points, the picture in pixels, the rate (0 where macOS names none: 60, as Wine reads it).
typedef struct {
    size_t width, height, pixel_width, pixel_height;
    double hz;
} nightforge_picture;

// The screen shows what the game asks for already, only sharper: as large, with more pixels. `rate_first`: not where the game
// asks for a faster one.
int nightforge_is_sharper(nightforge_picture now, nightforge_picture asked, int rate_first);

// Wine's desktop, by the name Wine gives the process (argv[0]): it never takes the screens.
int nightforge_is_desktop(const char *program);

#endif
