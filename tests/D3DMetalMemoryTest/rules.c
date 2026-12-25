// The rules of wrapper/d3dmetal-memory.m on made-up Macs and answers.
#include <stdio.h>
#include "d3dmetal-memory.h"

#define MB (1024ull * 1024)
#define GB (1024 * MB)
static int failures;
static void check(int condition, const char *message) {
    if (!condition) { failures++; printf("✗ %s\n", message); }
}
static uint64_t budget(double ram, double set, double footprint, double graphics) {
    nightforge_memory now = {(uint64_t)(ram * GB), (uint64_t)(set * GB), (uint64_t)(footprint * GB), (uint64_t)(graphics * GB)};
    return nightforge_memory_budget(&now);
}

int main(void) {
    check(budget(24, 17.75, 0.5, 0.25) == (uint64_t)(17.75 * GB), "24 GB, a game that has just begun: Metal's working set, no more");
    check(budget(24, 17.75, 16, 9) == 13 * GB, "24 GB, the game holds 7 GB for itself: 13 GB for graphics");
    check(budget(16, 11.8, 12, 6) == 7 * GB, "16 GB, 6 GB for itself: 3 GB for the rest of the Mac, 7 for graphics");
    check(budget(8, 5.4, 9, 3) == (uint64_t)(5.4 * GB) / 2, "8 GB, more held than there is: half the working set, never less");
    check(budget(128, 96, 30, 20) == 96 * GB, "128 GB: the working set");
    check(budget(24, 17.75, 6, 9) == (uint64_t)(17.75 * GB), "more graphics reserved than the footprint counts: nothing held for itself");
    check(budget(24, 17.75, 16.1, 9) % (256 * MB) == 0, "in steps of 256 MB");
    check(budget(0, 17.75, 1, 1) == 0 && budget(24, 0, 1, 1) == 0, "a Mac that tells nothing: no budget");

    // D3DMetal 3.0 on a Mac with 24 GB, 4 GB and 258 MB in use (measured 25.12.2026).
    nightforge_video_memory answer = {36372 * MB, 258 * MB, 36372 * MB, 258 * MB};
    check(nightforge_memory_right(&answer, 13 * GB, 4354 * MB), "3.0's answer changes");
    check(answer.budget == 13 * GB && answer.usage == 4354 * MB && answer.reservable == 13 * GB / 2, "… to the budget and the whole usage");
    check(!nightforge_memory_right(&answer, 13 * GB, 4354 * MB), "right already: nothing changes");
    nightforge_video_memory less = {8 * GB, 1 * GB, 4 * GB, 0};
    check(!nightforge_memory_right(&less, 13 * GB, 1 * GB) && less.budget == 8 * GB, "less said than thought: D3DMetal's word stays");
    nightforge_video_memory unknown = {36 * GB, 0, 4 * GB, 0};
    nightforge_memory_right(&unknown, 0, 5 * GB);
    check(unknown.budget == 36 * GB && unknown.usage == 5 * GB, "no budget of ours: only the usage is put right");
    if (!failures) puts("✓ the rules: what a game may plan with, and D3DMetal's answer put right");
    return failures != 0;
}
