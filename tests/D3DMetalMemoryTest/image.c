// A stand-in for D3DMetal 3.0's adapter: the method under Apple's name, answering as 3.0 does, and a table that names it.
#include <stdint.h>
typedef struct { uint64_t budget, usage, reservable, reserved; } Answer;
int query(void *self, unsigned node, int group, Answer *answer)
    __asm__("__ZN11DXGIAdapter20QueryVideoMemoryInfoEj25DXGI_MEMORY_SEGMENT_GROUPP28DXGI_QUERY_VIDEO_MEMORY_INFO") __attribute__((ms_abi));
__attribute__((ms_abi)) int query(void *self, unsigned node, int group, Answer *answer) {
    if (node) return -1;
    *answer = (Answer){999ull << 40, 5, 999ull << 40, 5};
    return 0;
}
typedef __attribute__((ms_abi)) int (*Method)(void *, unsigned, int, Answer *);
static Method const table[] = {0, query, 0};
Method const *adapter_table(void) { return table; }
