// The rule of wrapper/after-pause.c on made-up threads: tests/AfterPauseTest/run.sh
#include <stdio.h>
#include "after-pause.h"

static int failed;

static void check(int right, const char *what)
{
    if (!right) { printf("✗ %s\n", what); failed = 1; }
}

int main(void)
{
    const nightforge_sleeper before[] = {{101, 5000}, {102, 0}, {103, 7000}};

    check(nightforge_slept_on(before, 3, (nightforge_sleeper){101, 5000}), "a thread that waited at both looks and never ran is woken");
    check(nightforge_slept_on(before, 3, (nightforge_sleeper){102, 0}), "one that has never used a moment, too");
    check(!nightforge_slept_on(before, 3, (nightforge_sleeper){103, 7001}), "one that ran meanwhile got its signal by itself");
    check(!nightforge_slept_on(before, 3, (nightforge_sleeper){104, 0}), "one that came after the pause never lost a signal");
    check(!nightforge_slept_on(before, 0, (nightforge_sleeper){101, 5000}), "nothing known from the first look: nobody is woken");
    check(!nightforge_slept_on(NULL, 0, (nightforge_sleeper){101, 5000}), "no memory for the first look: nobody is woken");
    if (!failed) puts("✓ the rule: only a thread that has slept since the game ran on");
    return failed;
}
