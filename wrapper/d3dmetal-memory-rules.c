// The rules of d3dmetal-memory.m, apart so a test can run them on made-up values (tests/D3DMetalMemoryTest).
#include "d3dmetal-memory.h"

#define MB (1024ull * 1024)

uint64_t nightforge_memory_budget(const nightforge_memory *now) {
    if (!now->physical || !now->working_set) return 0;
    if (now->physical >= NIGHTFORGE_ALL_GRAPHICS_FROM) return now->working_set;
    uint64_t own = now->footprint > now->graphics ? now->footprint - now->graphics : 0;
    uint64_t taken = NIGHTFORGE_LEFT_TO_THE_MAC + own;
    uint64_t budget = now->physical > taken ? now->physical - taken : 0;
    budget -= budget % (256 * MB);
    if (budget < now->working_set / 2) budget = now->working_set / 2;
    return budget < now->working_set ? budget : now->working_set;
}

uint64_t nightforge_memory_settled(uint64_t before, uint64_t now) {
    return now > before && now - before < 512 * MB && before ? before : now;
}

int nightforge_memory_right(nightforge_video_memory *answer, uint64_t budget, uint64_t graphics) {
    nightforge_video_memory before = *answer;
    // Only ever less than D3DMetal says: a version that knows better keeps its word.
    if (budget && budget < answer->budget) answer->budget = budget;
    answer->usage = graphics;
    if (answer->reservable > answer->budget / 2) answer->reservable = answer->budget / 2;  // as D3DMetal 4 has it
    return before.budget != answer->budget || before.usage != answer->usage || before.reservable != answer->reservable;
}
