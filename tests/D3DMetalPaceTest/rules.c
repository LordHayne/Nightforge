// The rules of wrapper/d3dmetal-pace.m on made-up values: when a process gets Nightforge's frame limit on D3DMetal, and
// when it writes its frame rate to the log; and of wrapper/d3dmetal-registers.c.
//   rules                                          the checks
//   rules lines <program> <fps> <seconds> […]      what a session like that writes, for main.swift: stretches one after
//                                                  the other, 0 FPS for a pause
#include <locale.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "d3dmetal-pace.h"
#include "d3dmetal-registers.h"

#define MILLISECOND 1000000ull
#define SECOND (1000 * MILLISECOND)

static int failures = 0;

static void check(int condition, const char *message) {
    if (!condition) {
        failures++;
        printf("✗ %s\n", message);
    }
}

/// Plays stretches of frames ("60 FPS for 130 s") through the counter from a clock of its own, and hands each period on.
static void play(int count, const double *stretches, void (*period)(const nightforge_pace_period *, uint64_t at, void *), void *with) {
    nightforge_pace_count counter = {0};
    nightforge_pace_period ended;
    uint64_t began = 7777 * SECOND, now = began;
    for (int i = 0; i < count; i++) {
        double fps = stretches[2 * i];
        uint64_t until = now + (uint64_t)(stretches[2 * i + 1] * 1e9), from = now;
        for (uint64_t frame = 0; fps > 0; frame++) {
            uint64_t at = from + (uint64_t)(frame * 1e9 / fps);
            if (at >= until) break;
            if (nightforge_pace_frame(&counter, at, &ended)) period(&ended, at - began, with);
        }
        now = until;
    }
}

struct seen { int count; nightforge_pace_period periods[64]; uint64_t at[64]; };

static void note(const nightforge_pace_period *ended, uint64_t at, void *with) {
    struct seen *seen = with;
    if (seen->count < 64) {
        seen->periods[seen->count] = *ended;
        seen->at[seen->count++] = at;
    }
}

static int about(double value, double wanted, double off) { return fabs(value - wanted) <= off; }
static double seconds(uint64_t time) { return time / 1e9; }
static double rate(const nightforge_pace_period *period) { return period->frames / seconds(period->length); }

static void printLine(const nightforge_pace_period *ended, uint64_t at, void *with) {
    (void)at;
    char line[1280];
    if (nightforge_pace_line(line, sizeof line, with, ended)) fputs(line, stdout);
}

static void counting(void) {
    // The rhythm of DXMT's patch: every 10 s from the first frame, every minute once two minutes have passed – which is so
    // when the twelfth period of 10 s would end, so the first minute runs from 110 s on.
    struct seen steady = {0};
    play(1, (double[]){60, 310}, note, &steady);
    int rhythm = steady.count == 14;
    for (int i = 0; i < steady.count; i++) rhythm = rhythm && about(seconds(steady.at[i]), i < 11 ? 10 * (i + 1) : 110 + 60 * (i - 10), 0.3);
    check(rhythm, "310 s of play: eleven periods of 10 s, then one each minute");
    int right = 1;
    for (int i = 0; i < steady.count; i++) right = right && about(rate(&steady.periods[i]), 60, 0.2) && about(steady.periods[i].slowest / 1e6, 16.7, 0.1);
    check(right, "60 FPS in each of them, the slowest frame 16.7 ms");

    // No frames for 45 s (loading): nothing is written meanwhile, the period it falls into is as long as it was and says the
    // pause as its slowest frame, and the next one knows nothing of it.
    struct seen paused = {0};
    play(3, (double[]){60, 200, 0, 45, 60, 130}, note, &paused);
    int during = 0, with = 0;
    for (int i = 0; i < paused.count; i++) {
        if (paused.at[i] > 200 * SECOND && paused.at[i] < 245 * SECOND) during++;
        if (paused.periods[i].slowest > 40 * SECOND) with++;
    }
    check(during == 0 && with == 1, "a pause of 45 s: no line meanwhile, and one period holds it");
    const nightforge_pace_period *pause = &paused.periods[12], *after = &paused.periods[13];
    check(paused.count == 15 && about(seconds(pause->length), 75, 0.5) && about(rate(pause), 60 * 30 / 75.0, 0.5),
          "its rate is over the 75 s it really took");
    check(about(rate(after), 60, 0.2) && about(seconds(after->length), 60, 0.3) && after->slowest < 20 * MILLISECOND, "the period after it: 60 FPS again");

    // A single frame, then nothing: no line. The first one after a long wait closes the period.
    nightforge_pace_count counter = {0};
    nightforge_pace_period ended;
    check(!nightforge_pace_frame(&counter, 5 * SECOND, &ended), "the first frame writes nothing");
    check(nightforge_pace_frame(&counter, 305 * SECOND, &ended) && ended.length == 300 * SECOND && ended.frames == 2 && ended.slowest == 300 * SECOND,
          "the second one five minutes later: those five minutes");
    check(counter.frames == 0 && counter.slowest == 0 && counter.period_start == 305 * SECOND && counter.started == 5 * SECOND, "and a fresh period");

    // The line itself.
    char line[1280];
    nightforge_pace_period minute = {60 * SECOND, 76 * MILLISECOND, 3492};
    const char *expected = "info:  [nightforge-d3dmetal] b1-Win64-Shipping: 58.2 FPS over 60 s, frames 17.2 ms on average, slowest 76 ms\n";
    check(nightforge_pace_line(line, sizeof line, "C:\\Games\\Wukong\\b1\\b1-Win64-Shipping.exe", &minute) && !strcmp(line, expected), "the line, as DXMT writes it");
    check(nightforge_pace_line(line, sizeof line, "z:/volumes/games/b1-Win64-Shipping.EXE", &minute) && !strcmp(line, expected), "slashes and .EXE");
    check(nightforge_pace_line(line, sizeof line, "b1-Win64-Shipping", &minute) && !strcmp(line, expected), "a name without folder and .exe");
    if (setlocale(LC_ALL, "de_DE.UTF-8")) {
        check(nightforge_pace_line(line, sizeof line, "b1-Win64-Shipping.exe", &minute) && !strcmp(line, expected), "a process in German: still 58.2");
        setlocale(LC_ALL, "C");
    }
    check(!nightforge_pace_line(line, 40, "C:\\Games\\Game.exe", &minute), "no room for the whole line: none");
    check(!nightforge_pace_line(line, sizeof line, NULL, &minute) && !nightforge_pace_line(line, sizeof line, "C:\\Games\\", &minute), "no program: none");
    char name[1600] = "C:\\";
    memset(name + 3, 'x', 1500);
    check(!nightforge_pace_line(line, sizeof line, name, &minute), "a name longer than any file's: none");
}

/// wrapper/d3dmetal-registers.c: what gs is to point at, and a fault that goes round and round.
static void registers(void) {
    void *teb[16] = {0}, *own[16] = {0};
    teb[6] = teb;  // a TEB names itself at 0x30
    own[6] = teb;  // macOS's block has the TEB there
    check(nightforge_is_windows_block(teb), "a block that names itself at 0x30 is a TEB");
    check(!nightforge_is_windows_block(own), "macOS's own block, with the TEB's address there, isn't");
    check(!nightforge_is_windows_block(NULL), "nothing isn't");

    uint64_t note = 0, now = 5000000;
    int first = 0;
    for (int i = 1; i <= 1024 && !first; i++) if (nightforge_returns_stuck(&note, now += 100)) first = i;
    check(first == 1024, "returns 100 µs apart: the first one counts from nothing, 1023 more are a loop");
    int second = 0;
    for (int i = 1; i <= 1023 && !second; i++) if (nightforge_returns_stuck(&note, now += 3)) second = i;
    check(second == 1023, "… after which it counts anew");
    int any = 0;
    note = 0;
    for (int i = 0; i < 5000; i++) any |= nightforge_returns_stuck(&note, now += 101);
    check(!any, "5000 returns 101 µs apart are no loop");
    note = 0;
    for (int i = 0; i < 5000; i++) any |= nightforge_returns_stuck(&note, now += i % 1000 == 999 ? 101 : 1);
    check(!any, "a pause after every 999 of them, neither");
}

int main(int argc, char **argv) {
    if (argc > 4 && !strcmp(argv[1], "lines")) {
        double stretches[64];
        int values = 0;
        for (int i = 3; i < argc && values < 64; i++) stretches[values++] = atof(argv[i]);
        play(values / 2, stretches, printLine, argv[2]);
        return 0;
    }
    const char *permit = "60\nC:\\Program Files (x86)\\Steam\\steamapps\\common\\Black Myth\n";
    const char *game = "C:\\Program Files (x86)\\Steam\\steamapps\\common\\Black Myth\\b1\\Binaries\\Win64\\b1.exe";
    check(nightforge_pace_limit("1", permit, game) == 60, "marker, permit and the game's program agree: the permit's 60");
    check(nightforge_pace_limit("1", permit, "c:/program files (x86)/steam/steamapps/common/black myth/b1.exe") == 60,
          "case and slashes don't count");
    check(nightforge_pace_limit("1", "60\nC:\\Program Files (x86)\\Steam\\steamapps\\common\\Black Myth\\\n", game) == 60,
          "a folder with a backslash at its end");
    check(nightforge_pace_limit("1", "60\nZ:\\Volumes\\Games\\common\\Black Myth\n",
                                "Z:\\Volumes\\Games\\common\\Black Myth\\b1.exe") == 60, "a game on a drive (Z:)");

    // Anything missing or not agreeing: no limit, nothing hooked.
    check(nightforge_pace_limit(NULL, permit, game) == 0, "no marker (a game with an anti-cheat): nothing, whatever the permit says");
    check(nightforge_pace_limit("", permit, game) == 0, "an empty marker: nothing");
    check(nightforge_pace_limit("0", permit, game) == 0 && nightforge_pace_limit("60", permit, game) == 0
          && nightforge_pace_limit("1 ", permit, game) == 0, "a marker that isn't \"1\": nothing");
    check(nightforge_pace_marked("1") && !nightforge_pace_marked(NULL) && !nightforge_pace_marked("") && !nightforge_pace_marked("11"),
          "only \"1\" is the marker: without it the process doesn't even watch for D3DMetal");
    check(nightforge_pace_limit("1", NULL, game) == 0, "no permit (a game with an anti-cheat, or none written): nothing");
    check(nightforge_pace_limit("1", "", game) == 0, "an empty permit: nothing");
    check(nightforge_pace_limit("1", permit, NULL) == 0, "no program name: nothing");
    check(nightforge_pace_limit("1", "40\nC:\\Program Files (x86)\\Steam\\steamapps\\common\\Black Myth\n", game) == 40,
          "the next start's permit, the same environment: its limit");
    check(nightforge_pace_limit("1", permit, "C:\\Program Files (x86)\\Steam\\steamapps\\common\\Overwatch\\Overwatch.exe") == 0,
          "another game than the permit's: nothing");
    check(nightforge_pace_limit("1", permit, "C:\\Program Files (x86)\\Steam\\steam.exe") == 0, "Steam itself: nothing");
    check(nightforge_pace_limit("1", permit, "C:\\Program Files (x86)\\Steam\\steamapps\\common\\Black Myth 2\\b2.exe") == 0,
          "a folder whose name only begins like the permit's: nothing");
    check(nightforge_pace_limit("1", permit, "C:\\Program Files (x86)\\Steam\\steamapps\\common\\Black Myth") == 0,
          "the folder itself is no program: nothing");
    check(nightforge_pace_limit("1", "60\nC:\\\n", "C:\\anything.exe") == 0, "a whole drive as the folder: nothing");
    check(nightforge_pace_limit("1", "60\nGames\n", "Games\\x.exe") == 0, "a folder without a drive: nothing");
    check(nightforge_pace_limit("1", "0\nC:\\Games\\X\n", "C:\\Games\\X\\x.exe") == 0, "limit 0: no frame limit");
    // "ü" as one character (Windows, Valve) and as two (the Mac), in the drive's name and in the game's.
#define ONE_DRIVE "Spiele f\u00fcr uns"
#define TWO_DRIVE "Spiele fu\u0308r uns"
#define ONE_GAME "\u00dcberraschung"
#define TWO_GAME "U\u0308berraschung"
    const char *permits[] = {"60\nZ:\\Volumes\\" ONE_DRIVE "\\" ONE_GAME "\n", "60\nZ:\\Volumes\\" TWO_DRIVE "\\" TWO_GAME "\n",
                             "60\nZ:\\Volumes\\" TWO_DRIVE "\\" ONE_GAME "\n"};
    const char *programs[] = {"Z:\\Volumes\\" ONE_DRIVE "\\" ONE_GAME "\\x.exe", "Z:\\Volumes\\" TWO_DRIVE "\\" TWO_GAME "\\x.exe",
                              "Z:\\Volumes\\" TWO_DRIVE "\\" ONE_GAME "\\x.exe", "z:/volumes/" TWO_DRIVE "/\u00fcBERRASCHUNG/x.exe"};
    for (int i = 0; i < 3; i++) {
        for (int j = 0; j < 4; j++) {
            if (nightforge_pace_limit("1", permits[i], programs[j]) == 60) continue;
            printf("permit %d, program %d: ", i, j);
            check(0, "an umlaut in the folder's name, however it is written, is the same folder");
        }
    }
    check(nightforge_pace_limit("1", "60\nZ:\\Games\\Fu\n", "Z:\\Games\\Fu\u0308\\x.exe") == 0
          && nightforge_pace_limit("1", "60\nZ:\\Games\\F\u00fc\n", "Z:\\Games\\Fu\\x.exe") == 0
          && nightforge_pace_limit("1", "60\nZ:\\Games\\F\u00fc\n", "Z:\\Games\\Fu\u0308 2\\x.exe") == 0
          && nightforge_pace_limit("1", "60\nZ:\\Games\\F\u00fc\n", "Z:\\Games\\F\u00fc") == 0
          && nightforge_pace_limit("1", "60\nZ:\\Games\\F\xfc\n", "Z:\\Games\\F\xfc\\x.exe") == 0,
          "another letter, a longer name, the folder itself, bytes that are no text: nothing");
    check(nightforge_pace_permitted("1", "0\nC:\\Games\\X\n", "C:\\Games\\X\\x.exe") == 0, "… but the library is let in");
    check(nightforge_pace_permitted("1", permit, game) == 60, "a permit with a limit lets it in as well");
    check(nightforge_pace_permitted(NULL, "0\nC:\\Games\\X\n", "C:\\Games\\X\\x.exe") == -1
          && nightforge_pace_permitted("1", NULL, game) == -1 && nightforge_pace_permitted("1", permit, NULL) == -1
          && nightforge_pace_permitted("1", "0\nC:\\Games\\X\n", "C:\\Games\\Y\\y.exe") == -1
          && nightforge_pace_permitted("1", "x\nC:\\Games\\X\n", "C:\\Games\\X\\x.exe") == -1
          && nightforge_pace_permitted("1", "1001\nC:\\Games\\X\n", "C:\\Games\\X\\x.exe") == -1,
          "no marker, no permit, no program, another game, not a number, past 1000: not let in");
    check(nightforge_pace_limit("1", "1001\nC:\\Games\\X\n", "C:\\Games\\X\\x.exe") == 0, "past 1000: nothing");
    check(nightforge_pace_limit("1", "60x\nC:\\Games\\X\n", "C:\\Games\\X\\x.exe") == 0, "not a number: nothing");
    check(nightforge_pace_limit("1", "60 C:\\Games\\X\n", "C:\\Games\\X\\x.exe") == 0, "a permit in another shape: nothing");
    check(nightforge_pace_limit("1", "99999999999999999999\nC:\\Games\\X\n", "C:\\Games\\X\\x.exe") == 0, "a huge number: nothing");

    check(nightforge_is_d3dmetal("/x/Wine/lib/external/D3DMetal.framework/Versions/A/D3DMetal"), "D3DMetal.framework is D3DMetal");
    check(!nightforge_is_d3dmetal("/x/graphics/x86_64-unix/winemetal.so"), "DXMT's winemetal.so isn't");
    check(!nightforge_is_d3dmetal("/System/Library/Frameworks/Metal.framework/Versions/A/Metal"), "Metal isn't");
    check(!nightforge_is_d3dmetal(NULL), "no path isn't");

    // Every limit FramePacing may come to on any screen passes (25 on 50 Hz in Low Power Mode, up to a fast screen's rate).
    int every = 1;
    for (int limit = 20; limit <= 480; limit++) {
        char text[64];
        snprintf(text, sizeof text, "%d\nC:\\Games\\X\n", limit);
        every = every && nightforge_pace_limit("1", text, "C:\\Games\\X\\x.exe") == limit;
    }
    check(every, "every limit from 20 to 480 is taken as it is");

    counting();
    registers();
    printf(failures ? "%d rule check(s) failed\n" : "✓ the rules: marker, permit and program have to agree; the frame rate's rhythm, a pause, the line\n", failures);
    return failures ? 1 : 0;
}
