// The rules of d3dmetal-pace.m, apart so a test can run them on made-up values (tests/D3DMetalPaceTest).
#include <CoreFoundation/CoreFoundation.h>
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <xlocale.h>
#include "d3dmetal-pace.h"

/// 0…4095 (the play permit's number has twelve bits' room), -1 for anything else.
static int parseLimit(const char *text, const char **end) {
    if (!text || !isdigit((unsigned char)*text)) return -1;
    long value = 0;
    while (isdigit((unsigned char)*text) && value <= 4095) value = value * 10 + (*text++ - '0');
    *end = text;
    return value <= 4095 ? (int)value : -1;
}

static char folded(char c) { return c == '/' ? '\\' : (char)tolower((unsigned char)c); }

/// `bytes` as a string with Windows' slashes, NULL for what isn't UTF-8.
static CFStringRef text(const char *bytes, size_t length) {
    char *copy = malloc(length + 1);
    if (!copy) return NULL;
    for (size_t i = 0; i < length; i++) copy[i] = bytes[i] == '/' ? '\\' : bytes[i];
    CFStringRef made = CFStringCreateWithBytes(NULL, (const UInt8 *)copy, (CFIndex)length, kCFStringEncodingUTF8, false);
    free(copy);
    return made;
}

/// Whether `program` lies in `folder`. A name's "ü" is one character or two, and one path may have both: started by
/// Nightforge it is as the Mac writes it, by Steam as the list of libraries and Valve do. So past ASCII the letters count,
/// not the bytes.
static int liesIn(const char *program, const char *folder, size_t length) {
    size_t i = 0;
    for (; i < length; i++) {
        if ((program[i] | folder[i]) & 0x80) break;
        if (!program[i] || folded(program[i]) != folded(folder[i])) return 0;
    }
    if (i == length && !(program[i] & 0x80)) return folded(program[i]) == '\\';
    CFStringRef whole = text(program, strlen(program)), part = text(folder, length);
    CFRange found;
    int lies = whole && part
        && CFStringFindWithOptions(whole, part, CFRangeMake(0, CFStringGetLength(whole)),
                                   kCFCompareAnchored | kCFCompareCaseInsensitive | kCFCompareNonliteral, &found)
        && found.location + found.length < CFStringGetLength(whole)
        && CFStringGetCharacterAtIndex(whole, found.location + found.length) == '\\';
    if (whole) CFRelease(whole);
    if (part) CFRelease(part);
    return lies;
}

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
    return liesIn(program, folder, length) ? limit : -1;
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
