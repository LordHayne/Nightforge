// The rules of d3dmetal-memory.m, apart so a test can run them on made-up values (tests/D3DMetalMemoryTest).
#include "d3dmetal-memory.h"

#define MB (1024ull * 1024)
#define GB (1024 * MB)

uint64_t nightforge_memory_budget(const nightforge_memory *now) {
    return now->physical ? now->working_set : 0;
}

int nightforge_memory_right(nightforge_video_memory *answer, uint64_t budget, uint64_t graphics) {
    nightforge_video_memory before = *answer;
    // Only ever less than D3DMetal says: a version that knows better keeps its word.
    if (budget && budget < answer->budget) answer->budget = budget;
    answer->usage = graphics;
    if (answer->reservable > answer->budget / 2) answer->reservable = answer->budget / 2;  // as D3DMetal 4 has it
    return before.budget != answer->budget || before.usage != answer->usage || before.reservable != answer->reservable;
}
