// A stand-in for a game under Wine, for wrapper/after-pause.c: threads that wait as msync has them wait (ntdll.c), with a thread
// block in slot 6 as Wine's have, one thread of macOS's own kind without, one of Wine's that waits elsewhere, as a game's does
// in Metal, and threads that calculate. A child plays the overlay and
// the wineserver: it stops this process, sends SIGUSR1 to it and lets it run on. x86_64, as Wine is.
//
//   probe pause          once stopped, a signal meanwhile, on again
//   probe stray          the signal and a SIGCONT with no stop before it
//   probe often <n>      n times stopped and on again in quick succession, threads coming and going meanwhile
//
// Prints one line of words for run.sh.
#include <errno.h>
#include <math.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

extern int __ulock_wait2(uint32_t operation, void *address, uint64_t value, uint64_t nanoseconds, uint64_t value2);
extern void wait_as_msync(_Atomic int *word, atomic_int *asked_again);

#define WAITERS 12
#define WORKERS 4

static _Atomic int *words;  // shared memory, touched before: what msync's objects are
static atomic_int heard, interrupted, others_interrupted, over;
static __thread uint64_t own;
static double sums[WORKERS];
static int torn;

static void on_signal(int signal) { atomic_fetch_add(&heard, 1); }

static void *block(void)  // a TEB, as far as anybody looks: it names itself at 0x30
{
    uint64_t *teb = calloc(1, 4096);
    teb[6] = (uint64_t)teb;
    return teb;
}

static void become_wines(void)
{
    void *teb = block();
    __asm__ volatile("movq %0, %%gs:0x30" :: "r"(teb));
}

static void listen(int on)
{
    sigset_t set;
    sigemptyset(&set);
    sigaddset(&set, SIGUSR1);
    pthread_sigmask(on ? SIG_UNBLOCK : SIG_BLOCK, &set, NULL);
}

static void *waiter(void *argument)
{
    int index = (int)(intptr_t)argument;
    become_wines();
    if (!index) listen(1);  // the only one a signal to the process can go to
    wait_as_msync(&words[index * 4], &interrupted);
    return NULL;
}

// macOS's own: the same wait, but no thread block.
static void *apples(void *argument)
{
    wait_as_msync(&words[WAITERS * 4], &others_interrupted);
    return NULL;
}

// Wine's, but the wait isn't: called from elsewhere than ntdll.so.
static void *drawing(void *argument)
{
    become_wines();
    while (!atomic_load(&words[WAITERS * 4]))
        if (__ulock_wait2(0x3 | 0x01000000, (void *)&words[WAITERS * 4], 0, 0, 0) == -EINTR) atomic_fetch_add(&others_interrupted, 1);
    return NULL;
}

// The same sum every time, in floating point, in the vector unit and in memory of the thread's own.
static double calculate(uint64_t seed)
{
    double sum = 0;
    own = seed;
    for (int i = 1; i < 200000; i++) {
        sum += sin(i * 1e-3 + (double)seed) / sqrt(i);
        own = own * 6364136223846793005ull + 1442695040888963407ull;
        if ((own & 0xffff) == 7) sum += 1e-9;
    }
    return sum + (double)(own >> 40);
}

static void *worker(void *argument)
{
    int index = (int)(intptr_t)argument;
    double right = calculate(index + 1);
    become_wines();
    do {
        if (calculate(index + 1) != right) torn = 1;
        sums[index]++;
    } while (!atomic_load(&over));
    return NULL;
}

static void *short_lived(void *argument) { become_wines(); usleep(1000); return NULL; }

static void *coming_and_going(void *argument)
{
    while (!atomic_load(&over)) {
        pthread_t threads[8];
        for (int i = 0; i < 8; i++) pthread_create(&threads[i], NULL, short_lived, NULL);
        for (int i = 0; i < 8; i++) pthread_join(threads[i], NULL);
    }
    return NULL;
}

// Signals that aren't at macOS's default, SIGUSR1 (the probe's own) aside. One that the parent ignores is among them: that is
// handed on to every program it starts.
static int changed_signals(void)
{
    struct sigaction now;
    int changed = 0;
    for (int i = 1; i < NSIG; i++)
        if (i != SIGUSR1 && !sigaction(i, NULL, &now) && now.sa_handler != SIG_DFL) changed++;
    return changed;
}

int main(int argc, char **argv)
{
    // How many there are before the library: run.sh asks without it.
    if (argc > 1 && !strcmp(argv[1], "signals")) return printf("%d\n", changed_signals()) < 0;
    const char *what = argc > 1 ? argv[1] : "";
    int times = argc > 2 ? atoi(argv[2]) : 1, pauses = !strcmp(what, "pause"), often = !strcmp(what, "often");
    pid_t child, self = getpid();
    pthread_t threads[WAITERS], workers[WORKERS], other, draws, spawner;
    struct sigaction action = {0};
    int handlers;

    words = mmap(NULL, 16384, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
    memset((void *)words, 0, 16384);
    listen(0);
    action.sa_handler = on_signal;
    action.sa_flags = SA_RESTART | SA_ONSTACK;  // as Wine's own
    sigaction(SIGUSR1, &action, NULL);
    for (int i = 0; i < WAITERS; i++) pthread_create(&threads[i], NULL, waiter, (void *)(intptr_t)i);
    pthread_create(&other, NULL, apples, NULL);
    pthread_create(&draws, NULL, drawing, NULL);
    if (often) {
        for (int i = 0; i < WORKERS; i++) pthread_create(&workers[i], NULL, worker, (void *)(intptr_t)i);
        pthread_create(&spawner, NULL, coming_and_going, NULL);
    }
    usleep(200000);

    if (!(child = fork())) {
        for (int i = 0; i < times; i++) {
            if (pauses || often) kill(self, SIGSTOP);
            usleep(often ? 3000 + i % 5 * 4000 : 200000);
            if (pauses || i == times - 1) kill(self, SIGUSR1);
            usleep(often ? 3000 : 100000);
            kill(self, SIGCONT);
            usleep(often ? 2000 + i % 7 * 5000 : 0);
        }
        _exit(0);
    }
    waitpid(child, NULL, 0);
    usleep(700000);
    atomic_store(&over, 1);
    if (often) for (int i = 0; i < WORKERS; i++) pthread_join(workers[i], NULL);
    if (often) pthread_join(spawner, NULL);

    handlers = changed_signals();
    printf("signal %s, waits %s, other waits %s, handlers %d, sums %s\n", atomic_load(&heard) ? "heard" : "lost",
           atomic_load(&interrupted) >= WAITERS ? "asked again" : atomic_load(&interrupted) ? "some asked again" : "left alone",
           atomic_load(&others_interrupted) ? "woken" : "left alone", handlers, torn ? "WRONG" : "right");
    return 0;
}
