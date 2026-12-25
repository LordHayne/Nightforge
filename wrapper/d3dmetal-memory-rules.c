// The rules of d3dmetal-memory.m, apart so a test can run them on made-up values (tests/D3DMetalMemoryTest).
#include "d3dmetal-memory.h"

#define MB (1024ull * 1024)
#define GB (1024 * MB)

uint64_t nightforge_memory_budget(const nightforge_memory *now) {
    if (!now->physical || !now->working_set) return 0;
    // macOS, Steam and Nightforge: a sixth of the Mac, 3 GB at the least (4 GB of 24).
    uint64_t beside = now->physical / 6 > 3 * GB ? now->physical / 6 : 3 * GB;
    uint64_t own = now->footprint > now->graphics ? now->footprint - now->graphics : 0;
    uint64_t taken = beside + own;
    uint64_t budget = now->physical > taken ? now->physical - taken : 0;
    budget -= budget % (256 * MB);
    if (budget < now->working_set / 2) budget = now->working_set / 2;
    return budget < now->working_set ? budget : now->working_set;
}

int nightforge_memory_right(nightforge_video_memory *answer, uint64_t budget, uint64_t graphics) {
    nightforge_video_memory before = *answer;
    // Only ever less than D3DMetal says: a version that knows better keeps its word.
    if (budget && budget < answer->budget) answer->budget = budget;
    answer->usage = graphics;
    if (answer->reservable > answer->budget / 2) answer->reservable = answer->budget / 2;  // as D3DMetal 4 has it
    return before.budget != answer->budget || before.usage != answer->usage || before.reservable != answer->reservable;
}
