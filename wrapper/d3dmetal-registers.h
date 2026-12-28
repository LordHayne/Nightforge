// Keeps macOS's own code working on a game's threads after a signal, for games on Apple's D3DMetal (d3dmetal-registers.c).
#ifndef NIGHTFORGE_D3DMETAL_REGISTERS_H
#define NIGHTFORGE_D3DMETAL_REGISTERS_H

#include <stdint.h>

// From here on Wine's signal handlers leave this process's threads at macOS's own block. Called once D3DMetal is loaded,
// in a process Nightforge's permit names. 1 where it takes hold, 0 where Rosetta doesn't serve Windows code by itself.
int nightforge_keep_thread_blocks(void);

// Whether `base`, what gs is to point at, is a Windows thread block (a TEB): that one names itself at 0x30. macOS's own
// thread block has the TEB's address there, which is another.
int nightforge_is_windows_block(const void *base);

// Whether a thread's returns from signals go round without getting anywhere: 1023 of them, each within 100 µs of the one
// before. `note` is the thread's own, zero at first; `now` in microseconds. After a 1 it counts anew.
int nightforge_returns_stuck(uint64_t *note, uint64_t now);

#endif
