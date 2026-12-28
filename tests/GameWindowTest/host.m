// A game's window as game-window.m meets it: a Metal layer inside the window's own layers, drawing 60 frames a second far
// off the screen. It says whenever the display on the layer changes: "line <text>", "no line", "hud <mode>".
// host <seconds>
#import <AppKit/AppKit.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#include <dlfcn.h>
#include <unistd.h>

static NSString *state(CAMetalLayer *layer) {
    for (CALayer *plate in layer.sublayers)
        for (CALayer *inner in plate.sublayers)
            if ([inner isKindOfClass:[CATextLayer class]]) return [NSString stringWithFormat:@"line %@", ((CATextLayer *)inner).string];
    return [NSString stringWithFormat:@"no line, hud %@", layer.developerHUDProperties[@"mode"] ?: @"-"];
}

int main(int argc, char **argv) { @autoreleasepool {
    double seconds = argc > 1 ? atof(argv[1]) : 5;
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device) { puts("no-metal"); return 0; }
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-9000, -9000, 640, 360) styleMask:NSWindowStyleMaskBorderless
                                                     backing:NSBackingStoreBuffered defer:NO];
    window.contentView.wantsLayer = YES;
    CAMetalLayer *layer = [CAMetalLayer layer];
    layer.device = device;
    layer.frame = window.contentView.bounds;
    layer.drawableSize = CGSizeMake(640, 360);
    layer.opaque = YES;
    [window.contentView.layer addSublayer:layer];
    // As a game on D3DMetal has it: 10 bits, red first, in sRGB, and made before the window shows.
    BOOL picture = getenv("HOST_PICTURE") != NULL;
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    if (getenv("HOST_LOADS")) {
        dlopen(getenv("HOST_LOADS"), RTLD_NOW);
        usleep(500000);  // a game makes its device meanwhile
    }
    if (picture) { layer.pixelFormat = MTLPixelFormatRGB10A2Unorm; layer.colorspace = space; }
    [window orderFrontRegardless];
    id<MTLCommandQueue> queue = [device newCommandQueue];
    setvbuf(stdout, NULL, _IOLBF, 0);
    // What hide-steam-dock.m posts as a game shows its first window.
    [[NSNotificationCenter defaultCenter] postNotificationName:@"io.github.lordhayne.nightforge.window" object:nil];
    puts("up");
    __block NSString *last = @"";
    [NSTimer scheduledTimerWithTimeInterval:1.0 / 60 repeats:YES block:^(NSTimer *timer) { @autoreleasepool {
        id<CAMetalDrawable> drawable = [layer nextDrawable];
        if (drawable) {
            id<MTLCommandBuffer> buffer = [queue commandBuffer];
            [buffer presentDrawable:drawable];
            [buffer commit];
        }
        NSString *now = state(layer);
        if (![now isEqual:last]) { last = now; puts(now.UTF8String); }
    } }];
    [NSTimer scheduledTimerWithTimeInterval:seconds repeats:NO block:^(NSTimer *timer) { exit(0); }];
    [NSApp run];
} return 0; }
