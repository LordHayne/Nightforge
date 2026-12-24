// The rules of wrapper/one-screen.c and wrapper/play-permit.c as a plain program: rules <program name>… says for each
// whether it's one of Wine's or Steam's; with "permit" alone, what the permit in $HOME allows the name it runs under.
#include <stdio.h>
#include <string.h>
#include "one-screen.h"
#include "play-permit.h"

int main(int argc, char **argv) {
    if (argc == 2 && !strcmp(argv[1], "permit")) {
        printf("%d\n", nightforge_play_allows());
        return 0;
    }
    for (int i = 1; i < argc; i++) printf("%d", nightforge_one_screen_program(argv[i]));
    printf("\n");
    return 0;
}
