// Asks for a Dock icon as winemac does when a game shows its window, shows a window nobody sees (off the screen, clear,
// not activated) and hides it again, then says after the library's patience whether the process is still a regular app.
// tests/SteamBackgroundTest/run.sh runs it with hide-steam-dock.dylib loaded:
//   ends       the window hidden for good: the icon goes ("accessory")
//   again      a window shown again two seconds later: the icon stays ("regular")
//   closes     the window closed instead of hidden: the icon goes as well
#import <AppKit/AppKit.h>
#include <string.h>

static void spin(NSTimeInterval seconds) {
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}

static NSWindow *window(void) {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-20000, -20000, 1, 1) styleMask:NSWindowStyleMaskBorderless
                                                     backing:NSBackingStoreBuffered defer:NO];
    window.releasedWhenClosed = NO;
    window.alphaValue = 0;
    window.ignoresMouseEvents = YES;
    [window orderFrontRegardless];
    return window;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        const char *mode = argc > 1 ? argv[1] : "ends";
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        [NSApp finishLaunching];
        NSWindow *first = window();
        spin(0.3);
        if (strcmp(mode, "closes") == 0) [first close]; else [first orderOut:nil];
        NSWindow *second = nil;
        if (strcmp(mode, "again") == 0) {
            spin(2);
            second = window();
        }
        spin(12);
        puts([NSApp activationPolicy] == NSApplicationActivationPolicyRegular ? "regular" : "accessory");
        [second orderOut:nil];
    }
    return 0;
}
