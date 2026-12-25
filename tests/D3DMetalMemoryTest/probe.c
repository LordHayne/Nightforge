// A game's process: loads the image, waits as a game does before its first picture, and asks through the adapter's table.
//   probe <image>  →  "apple" where Apple's answer came through as it was, "right" where it was put right, else what is wrong
// It stands in front of Metal, too: a device made before the game asks would take D3DMetal's shader cache away.
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <unistd.h>
typedef struct { uint64_t budget, usage, reservable, reserved; } Answer;
typedef __attribute__((ms_abi)) int (*Method)(void *, unsigned, int, Answer *);
static int volatile devices;
__attribute__((visibility("default"))) void *MTLCreateSystemDefaultDevice(void) {
    void *metal = dlopen("/System/Library/Frameworks/Metal.framework/Metal", RTLD_NOW);
    devices++;
    return ((void *(*)(void))dlsym(metal, "MTLCreateSystemDefaultDevice"))();
}
int main(int count, char **arguments) {
    void *image = count > 1 ? dlopen(arguments[1], RTLD_NOW) : NULL;
    Method const *(*table)(void) = image ? (Method const *(*)(void))dlsym(image, "adapter_table") : NULL;
    if (!table) { puts("no image"); return 1; }
    sleep(1);
    int early = devices;
    Method volatile method = table()[1];
    Answer local = {0}, other = {0}, none = {7, 7, 7, 7};
    int first = method(0, 0, 0, &local), second = method(0, 0, 1, &other), third = method(0, 1, 0, &none);
    if (early) puts("a Metal device before the game asked");
    else if (first || second || third != -1 || none.budget != 7) puts("results lost");
    else if (other.budget != 999ull << 40 || other.usage != 5) puts("the other memory changed");
    else if (local.budget == 999ull << 40 && local.usage == 5) puts("apple");
    else if (local.budget > 1ull << 30 && local.budget < 1ull << 40 && local.usage != 5 && local.reservable == local.budget / 2)
        puts(devices ? "right" : "Metal's device came past this program");
    else printf("budget %llu usage %llu\n", local.budget, local.usage);
    return 0;
}
