// A program like a Wine process on D3DMetal that gets a signal: loads an image named like D3DMetal.framework (argv[1],
// "-" for none) and Apple's bridge library where CX_APPLEGPTK_LIBD3DSHARED_PATH names one, then has a signal handler that
// does with gs what Wine's does (init_handler, leave_handler in dlls/ntdll/unix/signal_x86_64.c). Says whether the thread
// has its own number after it: "whole" or "lost", and whether a lock taken before the signal can be given back.
#include <dlfcn.h>
#include <mach/mach.h>
#include <os/lock.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

extern void _thread_set_tsd_base(uint64_t base);

static uint64_t own;
static uint64_t block[1024] __attribute__((aligned(4096)));  // stands for the TEB

static void handler(int signal) {
    (void)signal;
    _thread_set_tsd_base(own);
    _thread_set_tsd_base((uint64_t)block);
}

static inline uint64_t number(void) {
    uint64_t value;
    __asm__ volatile("movq %%gs:0x18, %0" : "=r"(value));
    return value;
}

int main(int argc, char **argv) {
    struct thread_identifier_info info;
    mach_msg_type_number_t count = THREAD_IDENTIFIER_INFO_COUNT;
    if (thread_info(mach_thread_self(), THREAD_IDENTIFIER_INFO, (thread_info_t)&info, &count)) return 2;
    own = info.thread_handle;
    block[6] = (uint64_t)block;  // 0x30: a TEB names itself; 0x18 stays 0, as in a Windows program
    const char *shared = getenv("CX_APPLEGPTK_LIBD3DSHARED_PATH");
    if (shared && !dlopen(shared, RTLD_LOCAL)) { printf("dlopen failed\n"); return 2; }
    if (argc > 1 && strcmp(argv[1], "-") != 0 && !dlopen(argv[1], RTLD_NOW)) { printf("dlopen failed\n"); return 2; }
    usleep(500000);  // the library takes hold after dyld is done
    stack_t stack = {.ss_sp = malloc(65536), .ss_size = 65536};
    sigaltstack(&stack, NULL);
    struct sigaction action = {.sa_handler = handler, .sa_flags = SA_ONSTACK};
    sigaction(SIGUSR1, &action, NULL);
    pid_t me = getpid();
    uint64_t before = number();
    os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
    os_unfair_lock_lock(&lock);
    kill(me, SIGUSR1);
    kill(me, SIGUSR1);
    uint64_t after = number();
    if (after == before) os_unfair_lock_unlock(&lock);  // with another number macOS ends the program here
    _thread_set_tsd_base(own);  // macOS's own block always goes through
    uint64_t last = number();
    printf("%s%s\n", after == before ? "whole" : "lost", last == before ? "" : ", and not to be had back");
    return 0;
}
