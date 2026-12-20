// A clock for the library under test alone: each look it takes is 5 s after the one before, so its line for wine.log
// (every 10 s) comes within the probe's three frames. Everyone else in the process – Metal, the probe – has the real one.
#include <dlfcn.h>
#include <stdatomic.h>
#include <string.h>
#include <time.h>

static uint64_t madeUp(clockid_t clock) {
    static _Atomic uint64_t looks;
    Dl_info info;
    if (!dladdr(__builtin_return_address(0), &info) || !info.dli_fname || !strstr(info.dli_fname, "/hide-steam-dock.dylib"))
        return clock_gettime_nsec_np(clock);
    return (atomic_fetch_add(&looks, 1) + 1) * 5000000000ull;
}

__attribute__((used, section("__DATA,__interpose"))) static struct { const void *with, *original; } swap = {
    (const void *)madeUp, (const void *)clock_gettime_nsec_np
};
