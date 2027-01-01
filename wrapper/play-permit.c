// The permit of play-permit.h: written by Nightforge for one start (PlayPermit.swift), never for a game with an anti-cheat.
#include <crt_externs.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "d3dmetal-pace.h"
#include "play-permit.h"

const char *nightforge_play_program(void) {
    char **argv = *_NSGetArgv();
    const char *program = argv ? argv[0] : NULL;
    return program && strlen(program) > 3 && program[1] == ':' ? program : NULL;
}

/// What the file allows `program`, 0 for nothing.
static int permitted(const char *program) {
    const char *home = getenv("HOME");
    int allows = 0;
    char path[1024], text[2048] = {0};
    if (home && snprintf(path, sizeof path, "%s/Library/Application Support/Nightforge/play-permit", home) < (int)sizeof path) {
        FILE *file = fopen(path, "r");
        if (file) {
            fread(text, 1, sizeof text - 1, file);
            fclose(file);
            allows = nightforge_pace_permitted("1", text, program);
        }
    }
    return allows < 0 ? 0 : allows;
}

int nightforge_play_allows(void) {
    static _Atomic int known = -1;  // asked on the main thread and as D3DMetal loads
    int before = known;
    if (before >= 0) return before;
    const char *program = nightforge_play_program();
    if (!program) return 0;  // asked again once Wine has named it
    return known = permitted(program);
}

int nightforge_play_allows_from_start(void) {
    char **argv = *_NSGetArgv();
    const char *program = nightforge_play_program();
    if (!program && argv && argv[0]) program = argv[1];
    return program && strlen(program) > 3 && program[1] == ':' ? permitted(program) : 0;
}
