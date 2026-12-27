// The graphics memory a game on Apple's D3DMetal is told of, put right.
//
// A Windows game asks IDXGIAdapter3::QueryVideoMemoryInfo, many of them every frame, how much memory it may use and how much
// it does, and streams its textures by the answer. D3DMetal 3.0's is wrong twice (measured 25.12.2026 on a Mac with 24 GB):
// - The budget is Metal's working set counted double: 36.4 GB on a Mac with 24.
// - The usage is cut off at 32 bits: past 4 GB it begins at 0 again. A game never sees that its memory runs full.
// God of War Ragnarök takes 0.75 × budget − usage for its textures, 8 GB at most: with these numbers always the most.
// D3DMetal 4.0b3 says both right. The budget is Metal's working set, once; on a Mac with less than 24 GB what the game's own
// memory leaves of it (nightforge_memory_budget), there on 4.0b3, too.
//
// The method is virtual: its place in the adapter's table, which is data of D3DMetal's, gets ours, and ours asks
// Apple's first. No code of Apple's is changed, nothing on the disk. Only where the frame limit on D3DMetal may be, too
// (d3dmetal-pace.h): marker, permit and program agree, never a game with an anti-cheat. Not found: nothing changes.

#import <Metal/Metal.h>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/getsect.h>
#include <mach/mach.h>
#include <os/lock.h>
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>
#include <sys/sysctl.h>
#include <time.h>
#include "d3dmetal-memory.h"
#include "d3dmetal-pace.h"
#include "play-permit.h"

/// Metal's one device on an Apple silicon Mac, the game's too. Metal isn't linked (d3dmetal-pace.m): asked for by name.
/// Never before D3DMetal has made its own: it tells Metal the game's shader cache right before (DXGIFactory), and that counts
/// for the first device only. Asked for earlier, every game built its shaders anew into a cache of Nightforge's
/// (God of War Ragnarök, 25.12.2026: hitches of up to 3.4 s). A game asking for its memory has D3DMetal's adapter already.
static id<MTLDevice> metalDevice(void) {
    static id<MTLDevice> device;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        id<MTLDevice> (*create)(void) = dlsym(RTLD_DEFAULT, "MTLCreateSystemDefaultDevice");
        if (create) device = create();
    });
    return device;
}

static _Atomic uint64_t budgetNow;

static nightforge_memory processMemory(void) {
    id<MTLDevice> metal = metalDevice();
    static uint64_t physical;
    if (!physical) {
        size_t size = sizeof physical;
        sysctlbyname("hw.memsize", &physical, &size, NULL, 0);
    }
    nightforge_memory now = {.physical = physical, .working_set = metal.recommendedMaxWorkingSetSize, .graphics = metal.currentAllocatedSize};
    task_vm_info_data_t info;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) == KERN_SUCCESS) now.footprint = info.phys_footprint;
    return now;
}

nightforge_memory_look nightforge_look_at_memory(void) {
    nightforge_memory_look look = {.process = processMemory(), .budget = atomic_load(&budgetNow)};
    vm_statistics64_data_t pages;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    static mach_port_t host;
    if (!host) host = mach_host_self();
    if (host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&pages, &count) == KERN_SUCCESS) {
        // The kernel's own pages: 16 KB on this Mac, whatever Rosetta tells an x86_64 program.
        look.free = ((uint64_t)pages.free_count + pages.external_page_count + pages.purgeable_count) * vm_kernel_page_size;
        look.swapped_in = pages.swapins * vm_kernel_page_size;
        look.swapped_out = pages.swapouts * vm_kernel_page_size;
    }
    return look;
}

#if defined(__x86_64__)

/// What the game may plan with, looked at anew once a second: it asks every frame, and below 24 GB what it holds counts.
static uint64_t budget(void) {
    static _Atomic uint64_t looked;
    uint64_t before = atomic_load(&looked), now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);  // in this order: never before `before`
    // Nothing known yet: every thread that asks looks for itself. One that left it to another was told D3DMetal's own budget.
    int mine = (!before || now - before > 1000000000ull) && atomic_compare_exchange_strong(&looked, &before, now);
    if (mine || !atomic_load(&budgetNow)) {
        nightforge_memory memory = processMemory();
        atomic_store(&budgetNow, nightforge_memory_settled(atomic_load(&budgetNow), nightforge_memory_budget(&memory)));
    }
    return atomic_load(&budgetNow);
}

typedef int(__attribute__((ms_abi)) *Query)(void *, unsigned, int, nightforge_video_memory *);
static Query appleQuery;

static __attribute__((ms_abi)) int rightedQuery(void *self, unsigned node, int group, nightforge_video_memory *answer) {
    int result = appleQuery(self, node, group, answer);
    if (result || group || !answer || !metalDevice()) return result;
    nightforge_video_memory said = *answer;
    static atomic_flag told = ATOMIC_FLAG_INIT;
    if (nightforge_memory_right(answer, budget(), metalDevice().currentAllocatedSize) && !atomic_flag_test_and_set(&told))
        fprintf(stderr, "info:  [nightforge] D3DMetal's memory put right: %llu MB for graphics, of %llu Metal gives on this Mac, instead of %llu, %llu MB in use\n",
                answer->budget >> 20, (uint64_t)metalDevice().recommendedMaxWorkingSetSize >> 20, said.budget >> 20, answer->usage >> 20);
    return result;
}

/// The table's place that names `method`, in D3DMetal's own data.
static void **placeOf(void *method) {
    Dl_info info;
    if (!dladdr(method, &info) || !nightforge_is_d3dmetal(info.dli_fname)) return NULL;
    static const char *const sections[] = {"__const", "__data"};
    static const char *const segments[] = {"__DATA", "__DATA_CONST"};
    for (int i = 0; i < 4; i++) {
        unsigned long size = 0;
        void **data = (void **)getsectiondata(info.dli_fbase, segments[i / 2], sections[i % 2], &size);
        for (unsigned long at = 0; data && at < size / sizeof(void *); at++) if (data[at] == method) return data + at;
    }
    return NULL;
}

/// Apple's method, NULL as long as D3DMetal is still being loaded: another thread is at it when this is asked for first,
/// and dyld doesn't give the image out before it is done (seen 25.12.2026).
static void *appleMethod(void) {
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *image = _dyld_get_image_name(i);
        if (!nightforge_is_d3dmetal(image)) continue;
        void *handle = dlopen(image, RTLD_NOW | RTLD_NOLOAD);
        void *method = handle ? dlsym(handle, "_ZN11DXGIAdapter20QueryVideoMemoryInfoEj25DXGI_MEMORY_SEGMENT_GROUPP28DXGI_QUERY_VIDEO_MEMORY_INFO") : NULL;
        if (method) return method;
    }
    return NULL;
}

/// Data of D3DMetal's in 3.0 and 4.0b3, writable already. Read-only once loaded, as newer linkers have it: its page is asked
/// for, and that page alone (the program's own 4 KB: code may lie right beside it).
static int writable(void **place) {
    vm_address_t at = (vm_address_t)place;
    vm_size_t size = 0;
    vm_region_basic_info_data_64_t info;
    mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t object;
    if (vm_region_64(mach_task_self(), &at, &size, VM_REGION_BASIC_INFO_64, (vm_region_info_t)&info, &count, &object) != KERN_SUCCESS) return 0;
    if (info.protection & VM_PROT_WRITE) return 1;
    return vm_protect(mach_task_self(), (vm_address_t)place & ~(vm_address_t)(vm_page_size - 1), vm_page_size, 0,
                      VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY) == KERN_SUCCESS;
}

static void putRight(int tries) {
    void *method = appleMethod();
    if (!method && tries > 1) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC), dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0),
                       ^{ putRight(tries - 1); });
        return;
    }
    void **place = method ? placeOf(method) : NULL;
    if (!place || !writable(place)) {
        fputs("info:  [nightforge] D3DMetal's memory: left as it says it\n", stderr);
        return;
    }
    appleQuery = (Query)method;
    atomic_store((_Atomic(void *) *)place, (void *)rightedQuery);
}

void nightforge_right_memory(void) {
    static atomic_flag begun = ATOMIC_FLAG_INIT;
    if (!(nightforge_play_allows() & NIGHTFORGE_PLAY_MEMORY) || atomic_flag_test_and_set(&begun)) return;
    putRight(100);  // 5 s
}

#else
void nightforge_right_memory(void) {}
#endif
