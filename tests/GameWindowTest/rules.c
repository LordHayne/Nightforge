// The rules of wrapper/one-screen.c and wrapper/play-permit.c as a plain program: rules <program name>… says for each
// whether it's one of Wine's or Steam's; with "permit" alone, what the permit in $HOME allows the name it runs under.
#include <stdio.h>
#include <string.h>
#include "frame-watch.h"
#include "one-screen.h"
#include "play-permit.h"

int main(int argc, char **argv) {
    if (argc == 2 && !strcmp(argv[1], "permit")) {
        printf("%d\n", nightforge_play_allows());
        return 0;
    }
    if (argc == 2 && !strcmp(argv[1], "frames")) {
        // 990 frames on the beat, nine a beat late, one that hung: the average says 60, the last thousandth doesn't.
        nightforge_frame_times times = {{0}, 0, 0, 0};
        printf("%d ", nightforge_frame_within(&times, 0.99));
        for (int i = 0; i < 990; i++) nightforge_frame_add(&times, 16.67);
        for (int i = 0; i < 9; i++) nightforge_frame_add(&times, 33.3);
        nightforge_frame_add(&times, 326);
        printf("%u %d %d %d %.0f\n", times.frames, nightforge_frame_within(&times, 0.99), nightforge_frame_within(&times, 0.999),
               nightforge_frame_within(&times, 1), times.longest);
        return 0;
    }
    for (int i = 1; i < argc; i++) printf("%d", nightforge_one_screen_program(argv[i]));
    printf("\n");
    return 0;
}
