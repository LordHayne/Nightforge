// In console mode Wine sees one screen, the one Nightforge plays on.
//
// A game picks its screen itself, and some pick the wrong one: Hogwarts Legacy opened on the TV on 24.12.2026 and moved
// to the open MacBook beside it as soon as it had read its own settings, while Nightforge and its curtain stayed on the
// TV. Every game keeps that choice in a place of its own, so the way out isn't in the games: where Wine lists the Mac's
// screens it gets the main one alone, and there is no other to move to. Nightforge makes its own screen the main one
// before a game starts (GameDisplay.enterGame).
//
// Only while Nightforge's file says so (OneScreen.swift: console mode with more than one screen), so a player at a desk
// keeps both. Wine makes the list in its own programs and Steam's and keeps it for the session; the app begins a new
// session where that list would differ. A game gets the short list in its own process only with a permit
// (play-permit.h): with an anti-cheat nothing is answered differently there.
#include <CoreGraphics/CoreGraphics.h>
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "one-screen.h"
#include "play-permit.h"

int nightforge_one_screen_program(const char *program) {
    char path[1024];
    size_t length = 0;
    if (!program) return 0;
    for (; program[length] && length < sizeof path - 1; length++)
        path[length] = program[length] == '/' ? '\\' : (char)tolower((unsigned char)program[length]);
    path[length] = 0;
    if (length < 4 || path[1] != ':') return 0;
    if (!strncmp(path + 1, ":\\windows\\", 10)) return 1;
    return strstr(path, "\\steam\\") && !strstr(path, "\\steamapps\\");
}

static int oneScreen(void) {
    char path[1024];
    const char *home = getenv("HOME");
    if (!home || snprintf(path, sizeof path, "%s/Library/Application Support/Nightforge/one-screen", home) >= (int)sizeof path) return 0;
    if (access(path, F_OK) != 0) return 0;
    return nightforge_one_screen_program(nightforge_play_program()) || nightforge_play_allows() != 0;
}

/// The list as macOS gave it, or the main screen alone. Asked for the number only, `displays` is NULL.
static CGError onlyMain(CGError result, uint32_t most, CGDirectDisplayID *displays, uint32_t *count) {
    if (result != kCGErrorSuccess || !count || *count < 2 || !oneScreen()) return result;
    CGDirectDisplayID main = CGMainDisplayID();
    if (main == kCGNullDirectDisplay) return result;
    if (displays && most > 0) displays[0] = main;
    *count = 1;
    return result;
}

static CGError onlineDisplays(uint32_t most, CGDirectDisplayID *displays, uint32_t *count) {
    return onlyMain(CGGetOnlineDisplayList(most, displays, count), most, displays, count);
}

static CGError activeDisplays(uint32_t most, CGDirectDisplayID *displays, uint32_t *count) {
    return onlyMain(CGGetActiveDisplayList(most, displays, count), most, displays, count);
}

__attribute__((used)) static struct {
    const void *replacement, *original;
} interpose_displays[] __attribute__((section("__DATA,__interpose"))) = {
    {(const void *)onlineDisplays, (const void *)CGGetOnlineDisplayList},
    {(const void *)activeDisplays, (const void *)CGGetActiveDisplayList},
};
