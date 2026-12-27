// A game's process: loads the image, waits as a game does before its first picture, and asks through the adapter's table.
//   probe <image>  →  "apple" where Apple's answer came through as it was, "right" where it was put right, else what is wrong
//   probe <image> grows  →  the budget in MB, and the one after the game took 800 MB for itself
// It stands in front of Metal, too: a device made before the game asks would take D3DMetal's shader cache away.
#include <dlfcn.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
typedef struct { uint64_t budget, usage, reservable, reserved; } Answer;
typedef __attribute__((ms_abi)) int (*Method)(void *, unsigned, int, Answer *);
static int volatile devices;
__attribute__((visibility("default"))) void *MTLCreateSystemDefaultDevice(void) {
    void *metal = dlopen("/System/Library/Frameworks/Metal.framework/Metal", RTLD_NOW);
    devices++;
    return ((void *(*)(void))dlsym(metal, "MTLCreateSystemDefaultDevice"))();
}
// The first question, by many threads at once: none may be told D3DMetal's own budget while another looks at the memory.
static Method volatile method;
static int volatile ready, wrong;
static void *ask(void *unused) {
    Answer answer = {0};
    while (!ready) {}
    method(0, 0, 0, &answer);
    if (answer.budget == 999ull << 40) __sync_fetch_and_add(&wrong, 1);
    return unused;
}
int main(int count, char **arguments) {
    void *image = count > 1 ? dlopen(arguments[1], RTLD_NOW) : NULL;
    Method const *(*table)(void) = image ? (Method const *(*)(void))dlsym(image, "adapter_table") : NULL;
    if (!table) { puts("no image"); return 1; }
    sleep(1);
    int early = devices;
    method = table()[1];
    pthread_t askers[6];
    for (int i = 0; i < 6; i++) pthread_create(&askers[i], NULL, ask, NULL);
    ready = 1;
    for (int i = 0; i < 6; i++) pthread_join(askers[i], NULL);
    Answer local = {0}, other = {0}, none = {7, 7, 7, 7};
    int first = method(0, 0, 0, &local), second = method(0, 0, 1, &other), third = method(0, 1, 0, &none);
    if (count > 2) {
        size_t size = 800ull << 20;
        char *own = malloc(size);
        for (size_t at = 0; own && at < size; at += 4096) own[at] = (char)(at >> 12 | 1);
        usleep(1200000);  // looked at anew once a second
        Answer later = {0};
        method(0, 0, 0, &later);
        printf("%llu %llu\n", local.budget >> 20, later.budget >> 20);
        return own && own[4096] ? 0 : 1;
    }
    if (early) puts("a Metal device before the game asked");
    else if (first || second || third != -1 || none.budget != 7) puts("results lost");
    else if (other.budget != 999ull << 40 || other.usage != 5) puts("the other memory changed");
    else if (local.budget == 999ull << 40 && local.usage == 5) puts("apple");
    else if (wrong) printf("%d of 6 threads asking at once got D3DMetal's budget\n", wrong);
    else if (local.budget > 1ull << 30 && local.budget < 1ull << 40 && local.usage != 5 && local.reservable == local.budget / 2)
        puts(devices ? "right" : "Metal's device came past this program");
    else printf("budget %llu usage %llu\n", local.budget, local.usage);
    return 0;
}
