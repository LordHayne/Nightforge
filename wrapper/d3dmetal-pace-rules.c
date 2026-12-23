// The rules of d3dmetal-pace.m, apart so a test can run them on made-up values (tests/D3DMetalPaceTest).
#include <ctype.h>
#include <stdio.h>
#include <string.h>
#include <strings.h>
#include <xlocale.h>
#include "d3dmetal-pace.h"

/// 0…1000, -1 for anything else.
static int parseLimit(const char *text, const char **end) {
    if (!text || !isdigit((unsigned char)*text)) return -1;
    long value = 0;
    while (isdigit((unsigned char)*text) && value <= 1000) value = value * 10 + (*text++ - '0');
    *end = text;
    return value <= 1000 ? (int)value : -1;
}

static char folded(char c) { return c == '/' ? '\\' : (char)tolower((unsigned char)c); }

int nightforge_pace_marked(const char *marker) { return marker && !strcmp(marker, "1"); }

int nightforge_pace_permitted(const char *marker, const char *permit, const char *program) {
    if (!nightforge_pace_marked(marker) || !permit || !program) return -1;
    const char *rest = NULL;
    int limit = parseLimit(permit, &rest);
    if (limit < 0 || *rest != '\n') return -1;
    const char *folder = rest + 1;
    size_t length = strcspn(folder, "\n");
    while (length > 0 && (folder[length - 1] == '\\' || folder[length - 1] == '/' || folder[length - 1] == '\r')) length--;
    // A drive and a folder at the least ("C:\x"): never a whole drive.
    if (length < 4 || folder[1] != ':') return -1;
    for (size_t i = 0; i < length; i++) {
        if (!program[i] || folded(program[i]) != folded(folder[i])) return -1;
    }
    return program[length] == '\\' || program[length] == '/' ? limit : -1;
}

int nightforge_pace_limit(const char *marker, const char *permit, const char *program) {
    int limit = nightforge_pace_permitted(marker, permit, program);
    return limit > 0 ? limit : 0;
}

int nightforge_is_d3dmetal(const char *image) {
    return image && strstr(image, "/D3DMetal.framework/") != NULL;
}

#define SECOND 1000000000ull

int nightforge_pace_frame(nightforge_pace_count *count, uint64_t now, nightforge_pace_period *ended) {
    if (!count->started) count->started = count->period_start = count->last = now;
    if (now - count->last > count->slowest) count->slowest = now - count->last;
    count->last = now;
    count->frames++;
    if (now - count->period_start < (now - count->started < 120 * SECOND ? 10 : 60) * SECOND) return 0;
    ended->length = now - count->period_start;
    ended->slowest = count->slowest;
    ended->frames = count->frames;
    count->period_start = now;
    count->slowest = 0;
    count->frames = 0;
    return 1;
}

int nightforge_pace_line(char *line, size_t size, const char *program, const nightforge_pace_period *ended) {
    if (!program || !ended->length || !ended->frames) return 0;
    const char *name = program;
    for (const char *c = program; *c; c++) if (*c == '\\' || *c == '/') name = c + 1;
    size_t length = strlen(name);
    if (length > 4 && !strcasecmp(name + length - 4, ".exe")) length -= 4;
    if (!length || length > 1024) return 0;
    double seconds = ended->length / 1e9;
    // In the C locale whatever the game's process has set: "58,2" wouldn't read back.
    int written = snprintf_l(line, size, NULL, "info:  [nightforge-d3dmetal] %.*s: %.1f FPS over %.0f s, frames %.1f ms on average, slowest %.0f ms\n",
                             (int)length, name, ended->frames / seconds, seconds, seconds * 1000 / ended->frames, ended->slowest / 1e6);
    return written > 0 && (size_t)written < size;
}
