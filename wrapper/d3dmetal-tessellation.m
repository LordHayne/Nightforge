// A limit on how finely a game's surfaces are divided (tessellation) on Apple's D3DMetal, for a game that crawled there.
//
// Many small patches with a high factor are what Apple's GPUs are slowest at: God of War Ragnarök stood at 7 FPS with its
// tessellation on Ultra and at 60 with it on Low (27.12.2026). D3DMetal gives the shader that works out the factors the
// highest one the game's hull shader names, as a Metal function constant of this name. A lower number there is the same as
// min(factor, limit) in the game's own shader: the same picture bit for bit in a test program, without gaps, in all ways of
// dividing. The surface gets coarser, nothing else changes. What each patch costs by itself stays.
//
// Metal's own shader cache goes by the constants, so a game whose shaders were built without the limit gets it at once, and
// loses nothing when it goes again (measured 28.12.2026, docs/TODO.md).
//
// Only after a minute under 15 FPS on D3DMetal (TessellationLimit in SlowPlay.swift), and only where marker, permit and
// program agree (d3dmetal-pace.h): never a game with an anti-cheat. Not found: nothing changes. No Metal device is
// asked for here (d3dmetal-memory.m says why).

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <objc/runtime.h>
#include <stdatomic.h>
#include <stdio.h>
#include "d3dmetal-tessellation.h"
#include "play-permit.h"

static void (*originalSet)(id, SEL, const void *, MTLDataType, NSString *);

static void limitedSet(id self, SEL _cmd, const void *value, MTLDataType type, NSString *name) {
    // The type first: a comparison of names for floats only.
    if (type == MTLDataTypeFloat && value && *(const float *)value > NIGHTFORGE_TESSELLATION_LIMIT
        && [name isEqualToString:@"max_tessellation_factor_fc"]) {
        const float limit = NIGHTFORGE_TESSELLATION_LIMIT;
        static atomic_flag said = ATOMIC_FLAG_INIT;
        if (!atomic_flag_test_and_set(&said))
            fprintf(stderr, "info:  [nightforge] D3DMetal: tessellation held to %g where the game asks for up to %g, after a session that crawled\n",
                    limit, *(const float *)value);
        originalSet(self, _cmd, &limit, type, name);
        return;
    }
    originalSet(self, _cmd, value, type, name);
}

void nightforge_limit_tessellation(void) {
    static atomic_flag begun = ATOMIC_FLAG_INIT;
    if (!(nightforge_play_allows() & NIGHTFORGE_PLAY_TESSELLATION) || atomic_flag_test_and_set(&begun)) return;
    // Metal isn't linked (d3dmetal-pace.m). What alloc gives is a class of Metal's own, and its method is the one that is called.
    id values = [[objc_getClass("MTLFunctionConstantValues") alloc] init];
    Method set = values ? class_getInstanceMethod(object_getClass(values), @selector(setConstantValue:type:withName:)) : NULL;
    [values release];
    if (!set) {
        fputs("info:  [nightforge] D3DMetal's tessellation: left as the game asks for it\n", stderr);
        return;
    }
    // Metal's own is known before the first call can come through ours: the game builds its shaders on other threads.
    originalSet = (void *)method_getImplementation(set);
    method_setImplementation(set, (IMP)limitedSet);
}
