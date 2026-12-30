// Wine's ntdll.so as far as wrapper/after-pause.c looks: a wait in the kernel that is asked again after EINTR, until the word
// changes, as msync_wait_single does. Built as "ntdll.so" by run.sh, since the caller's name is part of the rule.
#include <errno.h>
#include <stdatomic.h>
#include <stdint.h>

extern int __ulock_wait2(uint32_t operation, void *address, uint64_t value, uint64_t nanoseconds, uint64_t value2);

void wait_as_msync(_Atomic int *word, atomic_int *asked_again)
{
    while (!atomic_load(word)) {
        int result = __ulock_wait2(0x3 | 0x01000000, (void *)word, 0, 0, 0);
        if (result == -EINTR) atomic_fetch_add(asked_again, 1);
    }
}
