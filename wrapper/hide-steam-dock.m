// Keeps Steam's own processes out of the Dock when Nightforge runs it in the background.
//
// Wine turns a process into a regular Dock app as soon as it shows any window. Steam's browser
// (steamwebhelper) does that even with -silent, for tiny invisible menu windows. This library is
// loaded into Wine processes via DYLD_INSERT_LIBRARIES and downgrades that request to an accessory
// app – only for Steam's processes, so its dialogs still appear but no Dock icon does. Games keep
// their normal Dock icon.
//
// With Game Mode on, Wine runs from an app bundle (see Engine.installGameBundle), and macOS makes every
// process started from a bundle a Dock app right away, without asking setActivationPolicy:. So
// all of them start as accessory apps, and only a process that shows a window (a game) gets one.
//
// Steam's tray icon stays out of the menu bar too: winemac makes a menu bar item of every tray icon
// (cocoa_status_item.m), one for each Windows Steam that runs – beside Steam for Mac's own, the
// player saw three at once (27.10.2026). Its menu (Store, Friends, Exit) is nothing to click for a
// Steam Nightforge runs in the background. Steam for Mac isn't a Wine process and keeps its own.
//
// Build (x86_64, like Wine): clang -arch x86_64 -dynamiclib -framework AppKit -o hide-steam-dock.dylib hide-steam-dock.m

#import <AppKit/AppKit.h>
#import <crt_externs.h>
#import <objc/runtime.h>

static BOOL isSteamProcess(void) {
    // Wine rewrites argv[0] to the Windows path of the program it's running.
    char **argv = *_NSGetArgv();
    if (!argv || !argv[0]) return NO;
    NSString *program = [@(argv[0]) lowercaseString];
    return [program containsString:@"steamwebhelper"]
        || [program hasSuffix:@"\\steam\\steam.exe"]
        || [program containsString:@"steamservice"];
}

// The process that makes the menu bar item of a tray icon is explorer.exe, not steam.exe: Shell_NotifyIcon goes
// to explorer, which hands each icon to the Mac driver (programs/explorer/systray.c), so the item lives in
// explorer's process. Its argv[0] is the Windows path of explorer, which isSteamProcess() never matches: the
// item stayed, and its menu (a CEF window of the steamwebhelper) opened as a black window (12.12.2026).
static BOOL isExplorerProcess(void) {
    char **argv = *_NSGetArgv();
    if (!argv || !argv[0]) return NO;
    return [[@(argv[0]) lowercaseString] hasSuffix:@"\\explorer.exe"];
}

static BOOL (*originalSetActivationPolicy)(id, SEL, NSApplicationActivationPolicy);
static BOOL wantsDock = NO;

static BOOL nightforgeSetActivationPolicy(id self, SEL _cmd, NSApplicationActivationPolicy policy) {
    if (policy == NSApplicationActivationPolicyRegular) {
        if (isSteamProcess()) policy = NSApplicationActivationPolicyAccessory;
        else wantsDock = YES;
    }
    return originalSetActivationPolicy(self, _cmd, policy);
}

static NSStatusItem *(*originalStatusItem)(id, SEL, CGFloat);
static unsigned long steamItems = 0;

// Steam's own or explorer's (which carries every tray icon of the prefix, a game's too: none of them has anything
// to say in a menu bar, and Steam for Mac and the player's own apps are other processes).
// Hidden under a name of its own: macOS keeps a hidden item's state by that name, in the defaults of
// the Wine bundle Steam shares with the games – so it's never the name a game's first item gets.
static NSStatusItem *nightforgeStatusItem(id self, SEL _cmd, CGFloat length) {
    NSStatusItem *item = originalStatusItem(self, _cmd, length);
    if (item && (isSteamProcess() || isExplorerProcess())) {
        item.autosaveName = [NSString stringWithFormat:@"nightforge.steam-tray.%lu", steamItems++];
        item.visible = NO;
    }
    return item;
}

__attribute__((constructor)) static void install(void) {
    Method statusItem = class_getInstanceMethod([NSStatusBar class], @selector(statusItemWithLength:));
    if (statusItem) originalStatusItem = (void *)method_setImplementation(statusItem, (IMP)nightforgeStatusItem);

    Method method = class_getInstanceMethod([NSApplication class], @selector(setActivationPolicy:));
    if (!method) return;
    originalSetActivationPolicy = (void *)method_setImplementation(method, (IMP)nightforgeSetActivationPolicy);

    // Started from the bundle, every Wine process – Steam, explorer.exe, services – would be a Dock
    // app from the start. Make them accessory apps until Wine itself asks for a Dock icon, which it
    // does when a game shows its window (Steam's requests are turned down above).
    for (NSNotificationName name in @[NSApplicationWillFinishLaunchingNotification, NSApplicationDidFinishLaunchingNotification]) {
        [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
            if (!wantsDock && [NSApp activationPolicy] == NSApplicationActivationPolicyRegular) {
                originalSetActivationPolicy(NSApp, @selector(setActivationPolicy:), NSApplicationActivationPolicyAccessory);
            }
        }];
    }
}
