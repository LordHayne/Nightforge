// wrapper/sharp-picture.c with a screen that's only played: no screen is read or changed. Prints one line for each course.
#include <CoreGraphics/CoreGraphics.h>
#include <stdio.h>

typedef struct { size_t width, height, pixelWidth, pixelHeight; double hz; } Played;
static Played plain = {1920, 1080, 1920, 1080, 60}, sharp = {1920, 1080, 3840, 2160, 60}, small = {1280, 720, 1280, 720, 60},
              plainFast = {1920, 1080, 1920, 1080, 120}, sharpFast = {1920, 1080, 3840, 2160, 120};
static Played *screen, *own = &plain;
static int sets, restores, refuses, allowed;

#define M(mode) ((Played *)(mode))
#define CGDisplayModeGetWidth(mode) (M(mode)->width)
#define CGDisplayModeGetHeight(mode) (M(mode)->height)
#define CGDisplayModeGetPixelWidth(mode) (M(mode)->pixelWidth)
#define CGDisplayModeGetPixelHeight(mode) (M(mode)->pixelHeight)
#define CGDisplayModeGetRefreshRate(mode) (M(mode)->hz)
#define CGDisplayModeRetain(mode) (mode)
#define CGDisplayModeRelease(mode) ((void)(mode))
#define CGDisplayCopyDisplayMode(display) ((CGDisplayModeRef)screen)
#define CGDisplaySetDisplayMode(display, mode, options) ((void)(display), (void)(options), playedSet((Played *)(mode)))
#define CGRestorePermanentDisplayConfiguration() playedRestore()
static CGError playedSet(Played *mode) {
    sets++;
    if (refuses) return kCGErrorFailure;
    screen = mode;
    return kCGErrorSuccess;
}
static void playedRestore(void) { restores++; screen = own; }
#define NIGHTFORGE_SHARP_PLAYED
#include "sharp-picture.c"
int nightforge_play_allows(void) { return allowed; }

static void begin(Played *at, int allows) { screen = at; sets = restores = refuses = 0; before = NULL; allowed = allows; }
static void end(const char *course) { printf("%s: %zu, %d set, %d put back\n", course, screen->pixelWidth, sets, restores); }
static CGError ask(Played *mode) { return setMode(1, (CGDisplayModeRef)mode, NULL); }

int main(int count, char **names) {
    if (count > 1) {  // the names of programs: which one is Wine's desktop
        for (int i = 1; i < count; i++) putchar(nightforge_is_desktop(names[i]) ? '1' : '0');
        putchar('\n');
        return 0;
    }
    begin(&sharp, NIGHTFORGE_PLAY_SHARP);
    int worked = ask(&plain) == kCGErrorSuccess;
    end(worked ? "4K, the game asks for 1080p" : "refused");
    restoreSettings();
    end("... and leaves it");
    begin(&sharp, NIGHTFORGE_PLAY_SHARP); ask(&small); end("it asks for 720p");
    ask(&plain); end("... then 1080p");
    restoreSettings(); end("... and leaves it");
    begin(&sharp, NIGHTFORGE_PLAY_SHARP); ask(&plainFast); end("1080p at a faster rate");
    restoreSettings(); end("... and leaves it");
    begin(&sharp, NIGHTFORGE_PLAY_SHARP | NIGHTFORGE_PLAY_RATE); ask(&plainFast); end("the player wants every frame");
    restoreSettings(); end("... and the game leaves it");
    begin(&sharp, NIGHTFORGE_PLAY_SHARP | NIGHTFORGE_PLAY_RATE); ask(&plain); end("... and it asks for no faster one");
    begin(&sharpFast, NIGHTFORGE_PLAY_SHARP); ask(&plain); end("4K at 120 Hz, the game asks for 60");
    begin(&plain, NIGHTFORGE_PLAY_SHARP); ask(&small); restoreSettings(); end("a TV at 1080p");
    begin(&sharp, NIGHTFORGE_PLAY_SHARP); ask(&small); refuses = 1; restoreSettings(); end("the way back refused");
    begin(&sharp, 0); ask(&plain); end("no permit"); restoreSettings(); end("... as Wine does it");
    return 0;
}
