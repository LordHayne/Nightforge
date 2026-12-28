// A program like a Wine process on D3DMetal: loads an image named like D3DMetal.framework (argv[1], "-" for none),
// presents through a command buffer and sets its layer's display sync off, and says what Metal was asked:
// "redirected <n> sync <0|1>" – n presents that went to presentDrawable:afterMinimumDuration: with 1/60 s, or with
// 1/NIGHTFORGE_TEST_LIMIT s where that is set. With
// NIGHTFORGE_TEST_REENTER set, that one hands on to presentDrawable: itself, as a later Metal might: the library has
// to take Metal's own then, not loop. With NIGHTFORGE_TEST_METAL4 set it presents as D3DMetal 4 does on Metal 4: no command
// buffer, the drawable itself – "now" with present, "after" with a shorter duration, "at" with a time, "mixed" the first one
// through a command buffer; n are then those that went to the drawable's presentAfterMinimumDuration:.
#import <Metal/Metal.h>
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static int redirected = 0;
static int reenter = 0;
static double wanted = 1.0 / 60;
static const char *metal4;
static void (*originalAfter)(id, SEL, id, CFTimeInterval);

static void countedAfter(id self, SEL _cmd, id drawable, CFTimeInterval duration) {
    if (!metal4 && duration > wanted - 0.0001 && duration < wanted + 0.0001) redirected++;
    if (reenter) {
        ((void (*)(id, SEL, id))objc_msgSend)(self, @selector(presentDrawable:), drawable);
        return;
    }
    originalAfter(self, _cmd, drawable, duration);
}

static void (*originalDrawableAfter)(id, SEL, CFTimeInterval);

static void countedDrawableAfter(id self, SEL _cmd, CFTimeInterval duration) {
    if (duration > wanted - 0.0001 && duration < wanted + 0.0001) redirected++;
    originalDrawableAfter(self, _cmd, duration);
}

/// Three frames the way of Metal 4; 0 where this Mac's Metal has none.
static int presentOnMetal4(id<MTLDevice> device, CAMetalLayer *layer) {
    if (@available(macOS 26.0, *)) {
        id<MTL4CommandQueue> queue = [device newMTL4CommandQueue];
        if (!queue) return 0;
        for (int i = 0; i < 3; i++) {
            id<CAMetalDrawable> drawable = [layer nextDrawable];
            if (i == 0 && strcmp(metal4, "mixed") == 0) {
                id<MTLCommandBuffer> buffer = [[device newCommandQueue] commandBuffer];
                [buffer presentDrawable:drawable];
                [buffer commit];
                [buffer waitUntilCompleted];
                continue;
            }
            [queue waitForDrawable:drawable];
            [queue signalDrawable:drawable];
            if (strcmp(metal4, "after") == 0) [drawable presentAfterMinimumDuration:1.0 / 240];
            else if (strcmp(metal4, "at") == 0) [drawable presentAtTime:CACurrentMediaTime() + 0.004];
            else [drawable present];
        }
        usleep(100000);
        return 1;
    }
    return 0;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        Method after = class_getInstanceMethod(objc_getClass("_MTLCommandBuffer"), @selector(presentDrawable:afterMinimumDuration:));
        if (!after) { printf("no-class\n"); return 0; }
        originalAfter = (void *)method_setImplementation(after, (IMP)countedAfter);
        metal4 = getenv("NIGHTFORGE_TEST_METAL4");
        Method drawableAfter = class_getInstanceMethod(objc_getClass("CAMetalDrawable"), @selector(presentAfterMinimumDuration:));
        if (metal4 && !drawableAfter) { printf("no-class\n"); return 0; }
        if (metal4) originalDrawableAfter = (void *)method_setImplementation(drawableAfter, (IMP)countedDrawableAfter);
        reenter = getenv("NIGHTFORGE_TEST_REENTER") != NULL;
        if (getenv("NIGHTFORGE_TEST_LIMIT")) wanted = 1.0 / atoi(getenv("NIGHTFORGE_TEST_LIMIT"));
        if (argc > 1 && strcmp(argv[1], "-") != 0 && !dlopen(argv[1], RTLD_NOW)) { printf("dlopen failed\n"); return 2; }
        usleep(500000);  // the library takes hold after dyld is done
        id<MTLDevice> device = MTLCreateSystemDefaultDevice();
        id<MTLCommandQueue> queue = [device newCommandQueue];
        CAMetalLayer *layer = [CAMetalLayer layer];
        layer.device = device;
        layer.drawableSize = CGSizeMake(64, 64);
        layer.displaySyncEnabled = NO;
        if (metal4 && !presentOnMetal4(device, layer)) { printf("no-class\n"); return 0; }
        for (int i = 0; i < 3 && !metal4; i++) {
            id<CAMetalDrawable> drawable = [layer nextDrawable];
            id<MTLCommandBuffer> buffer = [queue commandBuffer];
            MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
            pass.colorAttachments[0].texture = drawable.texture;
            pass.colorAttachments[0].loadAction = MTLLoadActionClear;
            [[buffer renderCommandEncoderWithDescriptor:pass] endEncoding];
            [buffer presentDrawable:drawable];
            [buffer commit];
            [buffer waitUntilCompleted];
        }
        printf("redirected %d sync %d\n", redirected, layer.displaySyncEnabled ? 1 : 0);
    }
    return 0;
}
