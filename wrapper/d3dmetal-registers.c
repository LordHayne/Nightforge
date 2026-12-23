// Keeps macOS's own code working on a game's threads after a signal, for games on Apple's D3DMetal.
//
// On x86_64 both Windows and macOS find a thread's own data through the register gs: Windows its thread block (TEB), macOS
// its own, with the thread's number at gs:0x18, which every lock in macOS is taken and given back with. A game on D3DMetal
// calls Apple's code straight from its Windows threads, on its own stack, so gs has to be macOS's there. It is: Wine sets
// it so on the way into every call of its own and leaves it, and Rosetta serves Windows code the TEB whatever gs says
// (libd3dshared's register_non_native_code_region; measured 23.12.2026, docs/TODO.md).
//
// All but after a signal. Wine's leave_handler (winecx 4.7.3, dlls/ntdll/unix/signal_x86_64.c) sets gs to the TEB when the
// thread isn't on Wine's own stack – and D3DMetal's never is. A thread that grows its stack inside D3DMetal, or is halted
// there for a moment, goes on with 0 for its number: locks nobody holds, two threads in at once, and sooner or later macOS
// ends the game by itself (os_unfair_lock_assert_owner in malloc, _os_unfair_lock_unowned_abort). REANIMAL in all three
// starts on D3DMetal, 6 to 13 s after its picture (threads PSOPrecompilePool and RHISubmissionThread), Black Myth: Wukong
// in four of six crashes on this Mac (RHIThread).
//
// So here Wine's request for the TEB is let go by where Rosetta serves Windows code anyway. Everything else goes through
// as asked. One way out of a corner: Wine takes a fault on an instruction with gs for a game that has bent the register,
// and has it tried again with the TEB set (check_invalid_gsbase). Should that ever go round and round, it gets its TEB.
//
// Loaded into every Wine process as a part of hide-steam-dock.dylib, but at work only where the frame limit on D3DMetal may
// be, too (d3dmetal-pace.h): D3DMetal loaded, Nightforge's marker, and a permit for this one game's start, never written
// for a game with an anti-cheat or a cheat protection of its own. Anywhere else Wine's call goes through unchanged.

#include "d3dmetal-registers.h"

#include <stddef.h>

int nightforge_is_windows_block(const void *base)
{
    return base && *(void *const *)((const char *)base + 0x30) == base;
}

int nightforge_returns_stuck(uint64_t *note, uint64_t now)
{
    uint64_t last = *note >> 10, count = *note & 1023;
    int stuck;

    count = now - last <= 100 ? count + 1 : 0;
    stuck = count == 1023;
    *note = now << 10 | (stuck ? 0 : count);
    return stuck;
}

#if defined(__x86_64__)

#include <dlfcn.h>
#include <errno.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

// libSystem's, what Wine sets gs with.
extern void _thread_set_tsd_base(uint64_t base);

static atomic_bool keeping, told;
static pthread_key_t returns;

// Runs inside Wine's signal handlers: no malloc, no stdio, no lock. Wine has set gs to macOS's block before (init_handler),
// so the thread's own values are there to read.
static void nightforge_set_tsd_base(uint64_t base)
{
    static const char line[] = "info:  [nightforge] D3DMetal: a signal came, and the thread kept macOS's block\n";

    if (atomic_load_explicit(&keeping, memory_order_acquire) && nightforge_is_windows_block((const void *)base)) {
        uint64_t note = (uint64_t)pthread_getspecific(returns);
        int stuck = nightforge_returns_stuck(&note, clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1000);
        pthread_setspecific(returns, (const void *)note);
        if (!stuck) {
            // Once: that the game met with it at all.
            if (!atomic_exchange_explicit(&told, true, memory_order_relaxed)) {
                int saved = errno;
                (void)!write(STDERR_FILENO, line, sizeof(line) - 1);
                errno = saved;
            }
            return;
        }
    }
    _thread_set_tsd_base(base);
}

__attribute__((used)) static const struct {
    const void *replacement;
    const void *replacee;
} interpose_thread_set_tsd_base __attribute__((section("__DATA,__interpose"))) = {
    (const void *)nightforge_set_tsd_base, (const void *)_thread_set_tsd_base
};

int nightforge_keep_thread_blocks(void)
{
    // Wine's own condition for having Windows modules marked (loader.c, pe_module_loaded): the library this names, and its
    // word that Rosetta does it. Wine has it open by now; it isn't loaded for this.
    const char *path = getenv("CX_APPLEGPTK_LIBD3DSHARED_PATH");
    void *shared = path ? dlopen(path, RTLD_LOCAL | RTLD_NOLOAD) : NULL;
    bool (*supported)(void) = shared ? (bool (*)(void))dlsym(shared, "supports_non_native_code_regions") : NULL;

    if (!supported || !supported()) return 0;
    if (atomic_load(&keeping)) return 1;
    if (pthread_key_create(&returns, NULL)) return 0;
    atomic_store_explicit(&keeping, true, memory_order_release);
    return 1;
}

#else

int nightforge_keep_thread_blocks(void) { return 0; }

#endif
