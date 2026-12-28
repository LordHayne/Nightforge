// A game's process as D3DMetal fills it: loads Metal and the image, then gives a shader its constants, and says what Metal
// itself was given, "<factor asked for>:<factor given>" for each.
//   probe <image>
// It stands under the library: Metal's method is replaced here first, by one that notes what arrives.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdio.h>
#include <unistd.h>

static int devices;
__attribute__((visibility("default"))) id<MTLDevice> MTLCreateSystemDefaultDevice(void) { devices++; return nil; }

static double arrived;
static void noted(id self, SEL _cmd, const void *value, MTLDataType type, NSString *name) {
    arrived = type == MTLDataTypeFloat ? *(const float *)value : type == MTLDataTypeUInt ? *(const unsigned *)value : -1;
}

static double given(id constants, const void *value, MTLDataType type, NSString *name) {
    arrived = -2;
    [constants setConstantValue:value type:type withName:name];
    return arrived;
}

int main(int count, char **arguments) {
    @autoreleasepool {
        dlopen("/System/Library/Frameworks/Metal.framework/Metal", RTLD_NOW);
        id constants = [[objc_getClass("MTLFunctionConstantValues") alloc] init];
        Method set = constants ? class_getInstanceMethod(object_getClass(constants), @selector(setConstantValue:type:withName:)) : NULL;
        if (!set) { puts("no Metal"); return 1; }
        method_setImplementation(set, (IMP)noted);
        if (count < 2 || !dlopen(arguments[1], RTLD_NOW)) { puts("no image"); return 1; }
        usleep(500000);  // the library takes hold on another thread; a game makes its device first
        NSString *factor = @"max_tessellation_factor_fc";
        for (int i = 0; i < 5; i++) {
            const float asked[] = {64, 16, 4, 2, 1};
            printf("%g:%g ", asked[i], given(constants, &asked[i], MTLDataTypeFloat, factor));
        }
        const float size = 64;
        const unsigned whole = 64;
        printf("other:%g whole:%g", given(constants, &size, MTLDataTypeFloat, @"vertex_shader_output_size_fc"), given(constants, &whole, MTLDataTypeUInt, factor));
        puts(devices ? " a Metal device was made" : "");
    }
    return 0;
}
