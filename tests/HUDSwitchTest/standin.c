// Stands in for DXMT's winemetal.so: the patch's own nightforge_hud.h, polled each "frame" as _MetalLayer_nextDrawable
// polls it. --rules checks the decisions; otherwise it listens with the flag and the notification name it's given and
// says "change <n> shown <0|1>" on stdout for each ask it takes.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "nightforge_hud.h"

static int failures;
static void check(int ok, const char *what) {
  if (!ok) {
    failures++;
    printf("✗ %s\n", what);
  }
}

static int rules(void) {
  struct nightforge_hud hud;
  int shown = -1;

  check(nightforge_hud_wanted(1) == 1 && nightforge_hud_wanted(2) == 0, "1 shows, 2 hides");
  check(nightforge_hud_wanted(0) == -1 && nightforge_hud_wanted(3) == -1, "anything else is no ask");
  check(!strcmp(NIGHTFORGE_HUD_FLAG, "DXMT_HUD_TOGGLE"), "the variable Nightforge sets");

  nightforge_hud_listen(&hud, NULL, "io.github.lordhayne.nightforge.hud-rules");
  check(hud.token == NOTIFY_TOKEN_INVALID && nightforge_hud_poll(&hud, &shown) == 0, "without the variable: it doesn't listen");
  check(shown == -1, "… and says nothing of the HUD");
  nightforge_hud_listen(&hud, "0", "io.github.lordhayne.nightforge.hud-rules");
  check(hud.token == NOTIFY_TOKEN_INVALID, "\"0\": it doesn't listen either");
  nightforge_hud_listen(&hud, "", "io.github.lordhayne.nightforge.hud-rules");
  check(hud.token == NOTIFY_TOKEN_INVALID, "empty: nor that");
  return failures ? 1 : 0;
}

int main(int argc, char **argv) {
  struct nightforge_hud hud;
  uint64_t said = 0;

  if (argc == 2 && !strcmp(argv[1], "--rules")) {
    int result = rules();
    if (!result)
      printf("✓ nightforge_hud.h rules\n");
    return result;
  }
  if (argc != 3)
    return 2;
  alarm(60);  // never left behind
  setvbuf(stdout, NULL, _IOLBF, 0);
  nightforge_hud_listen(&hud, argv[1], argv[2]);
  printf("up %s\n", hud.token == NOTIFY_TOKEN_INVALID ? "deaf" : "listening");
  for (;;) {
    int shown = 1;
    uint64_t change = nightforge_hud_poll(&hud, &shown);
    if (change != said) {
      printf("change %llu shown %d\n", (unsigned long long)change, shown);
      said = change;
    }
    usleep(5000);
  }
}
