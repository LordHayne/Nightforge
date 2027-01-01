// Wakes the waits a pause leaves asleep for good.
//
// The overlay stops a Windows game with SIGSTOP and lets it run on with SIGCONT. With msync a thread waits in the kernel by
// itself, not with the wineserver, so the server ends its wait for a socket or an overlapped pipe with a signal (SIGUSR1,
// winecx 4.7.3, server/thread.c, queue_apc). Sent to a stopped process, the signal is only kept, and when the process runs
// on, macOS doesn't end the wait for it: the thread sleeps on, and that connection stays silent for the rest of the game
// (measured 30.12.2026, docs/STUDIE-SCHNELLFORTSETZEN.md, section 2).
//
// So once the game runs on, its waits are ended here, and the kept signal comes through with them, to Wine's own handler.
//
// - No signal is sent, no handler is set up. kqueue says that a SIGCONT came, whatever is done with the signal, and
//   thread_abort_safely ends a wait. A thread in Windows code is never touched: no signal frame, no register gs to set.
// - Only msync's own wait: the thread stands in __ulock_wait2, called from Wine's ntdll.so. That is the one that sleeps on, and
//   Wine asks it again. A game's thread waits in Metal, D3DMetal or Rosetta too, and there macOS may hold signals off for a
//   reason: this would end such a wait all the same, where a signal wouldn't.
// - Only Wine's threads: macOS keeps slot 6 of a thread's own data free for Windows, and Wine puts the thread's block (TEB)
//   there. Threads of macOS's own (sound, Metal, dispatch) don't have one.
// - Only threads that have slept since the game ran on: at both of two looks, without a moment of processor time between them.
//   One that ran got its signal by itself.
//
// Whatever is woken for nothing goes back to sleep: Wine asks its waits again after EINTR (dlls/ntdll/unix/msync.c), as every
// program on macOS has to. So a SIGCONT without a stop before it does no harm either.
//
// Only in a process that Nightforge's permit names (play-permit.h, NIGHTFORGE_PLAY_RESUME), never written for a game with an
// anti-cheat or a cheat protection of its own. Without it nothing is set up here. One line in the log each time.

#include "after-pause.h"
#include "play-permit.h"

#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int nightforge_slept_on(const nightforge_sleeper *before, unsigned count, nightforge_sleeper now)
{
    for (unsigned i = 0; i < count; i++)
        if (before[i].thread == now.thread) return before[i].used == now.used;
    return 0;
}

// libSystem's, what msync waits with (winecx 4.7.3, dlls/ntdll/unix/msync.c, ulock_wait).
extern int __ulock_wait2(uint32_t operation, void *address, uint64_t value, uint64_t nanoseconds, uint64_t value2);

// Between the two looks: nobody notices it after a pause.
#define NIGHTFORGE_BETWEEN_LOOKS (50 * NSEC_PER_MSEC)

// All of it on one queue, `resumes`' own.
static dispatch_source_t resumes;
static nightforge_sleeper *sleepers;
static unsigned slept, resumed;

// Memory of a thread that may end this moment: asked of the kernel, which says no where a pointer would crash.
static uint64_t word_at(uint64_t address)
{
    uint64_t word = 0;
    mach_vm_size_t size = 0;
    if (mach_vm_read_overwrite(mach_task_self(), address, sizeof(word), (mach_vm_address_t)&word, &size)) return 0;
    return word;
}

// A thread of Wine's that waits in the kernel.
static int waits(thread_t thread, nightforge_sleeper *sleeper)
{
    thread_extended_info_data_t info;
    thread_identifier_info_data_t name;
    mach_msg_type_number_t count = THREAD_EXTENDED_INFO_COUNT;
    uint64_t block;

    if (thread_info(thread, THREAD_EXTENDED_INFO, (thread_info_t)&info, &count) || info.pth_run_state != TH_STATE_WAITING) return 0;
    count = THREAD_IDENTIFIER_INFO_COUNT;
    if (thread_info(thread, THREAD_IDENTIFIER_INFO, (thread_info_t)&name, &count) || !name.thread_handle) return 0;
    // Slot 6 of the thread's own data; a TEB names itself at 0x30 (d3dmetal-registers.h).
    block = word_at(name.thread_handle + 6 * sizeof(void *));
    if (!block || word_at(block + 0x30) != block) return 0;
    *sleeper = (nightforge_sleeper){name.thread_id, info.pth_user_time + info.pth_system_time};
    return 1;
}

// Whether a waiting thread's wait is msync's: in the kernel by __ulock_wait2, a few instructions long, called from ntdll.so.
static int waits_in_msync(thread_t thread)
{
    uint64_t at, caller;
    const char *name;
    Dl_info image;
#if defined(__x86_64__)
    x86_thread_state64_t state;
    mach_msg_type_number_t count = x86_THREAD_STATE64_COUNT;
    if (thread_get_state(thread, x86_THREAD_STATE64, (thread_state_t)&state, &count)) return 0;
    at = state.__rip;
    caller = word_at(state.__rsp);
#else
    arm_thread_state64_t state;
    mach_msg_type_number_t count = ARM_THREAD_STATE64_COUNT;
    if (thread_get_state(thread, ARM_THREAD_STATE64, (thread_state_t)&state, &count)) return 0;
    at = (uint64_t)arm_thread_state64_get_pc(state);
    caller = (uint64_t)arm_thread_state64_get_lr(state);
#endif
    if (at - (uint64_t)__ulock_wait2 >= 32 || !dladdr((const void *)caller, &image) || !image.dli_fname) return 0;
    name = strrchr(image.dli_fname, '/');
    return !strcmp(name ? name + 1 : image.dli_fname, "ntdll.so");
}

static void first_look(void)
{
    thread_act_array_t threads;
    mach_msg_type_number_t count, i;

    free(sleepers);
    sleepers = NULL;
    slept = 0;
    if (task_threads(mach_task_self(), &threads, &count)) return;
    sleepers = calloc(count, sizeof(*sleepers));
    for (i = 0; i < count; i++) {
        if (sleepers && waits(threads[i], &sleepers[slept])) slept++;
        mach_port_deallocate(mach_task_self(), threads[i]);
    }
    vm_deallocate(mach_task_self(), (vm_address_t)threads, count * sizeof(*threads));
}

static void second_look(void)
{
    thread_act_array_t threads;
    mach_msg_type_number_t count, i;
    unsigned woken = 0;
    char line[512];
    const char *program = nightforge_play_program(), *name = program ? strrchr(program, '\\') : NULL;
    int length;

    if (task_threads(mach_task_self(), &threads, &count)) return;
    for (i = 0; i < count; i++) {
        nightforge_sleeper now;
        if (waits(threads[i], &now) && nightforge_slept_on(sleepers, slept, now) && waits_in_msync(threads[i])
            && !thread_abort_safely(threads[i])) woken++;
        mach_port_deallocate(mach_task_self(), threads[i]);
    }
    vm_deallocate(mach_task_self(), (vm_address_t)threads, count * sizeof(*threads));
    // One write: wine.log is shared by every program of the session.
    length = snprintf(line, sizeof(line), "info:  [nightforge] Runs on after a pause: %u of %u threads woken (%.200s)\n",
                      woken, count, name ? name + 1 : "?");
    if (length > 0) (void)!write(STDERR_FILENO, line, (size_t)length < sizeof(line) ? (size_t)length : sizeof(line) - 1);
}

__attribute__((constructor)) static void nightforge_watch_resumes(void)
{
    dispatch_queue_t queue;

    if (!(nightforge_play_allows_from_start() & NIGHTFORGE_PLAY_RESUME)) return;
    queue = dispatch_queue_create("io.github.lordhayne.nightforge.after-pause",
                                  dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0));
    resumes = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGCONT, 0, queue);
    if (!resumes) return;
    dispatch_source_set_event_handler(resumes, ^{
        unsigned mine = ++resumed;
        first_look();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NIGHTFORGE_BETWEEN_LOOKS), queue, ^{
            // Stopped and run on again meanwhile: that one's look comes.
            if (mine == resumed) second_look();
        });
    });
    dispatch_resume(resumes);
}
