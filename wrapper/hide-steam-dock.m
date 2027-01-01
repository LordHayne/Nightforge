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
// A game's Dock icon goes with its last window: a game's process often runs on after it (Black Myth: Wukong 48 s on
// 23.11.2026, saving and freeing what it held), and the icon stood in the Dock all that time, beside Nightforge come back.
// With no window shown or in the Dock for as long as Nightforge waits before it takes the game as ending
// (GameStage.endingPatience), the process becomes an accessory app again. A window of its coming later brings the icon
// back: winemac's transformProcessToForeground asks for a regular app whenever a window shows and the app isn't one.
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
    BOOL first = NO;
    if (policy == NSApplicationActivationPolicyRegular) {
        // Wine's desktop neither: it asks as soon as a game's full screen is over, and as an app of the Dock it was the one
        // macOS gave the front to next, without a window of its own (1.1.2027, sharp-picture.c).
        if (isSteamProcess() || isExplorerProcess()) policy = NSApplicationActivationPolicyAccessory;
        else {
            first = !wantsDock;
            wantsDock = YES;
        }
    }
    BOOL done = originalSetActivationPolicy(self, _cmd, policy);
    // A game shows its first window: game-window.m begins here, if the game's permit lets it.
    if (first) [[NSNotificationCenter defaultCenter] postNotificationName:@"io.github.lordhayne.nightforge.window" object:nil];
    return done;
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

// Seconds without a window before the icon goes: GameStage.endingPatience, longer than a game takes to build its window
// anew (full screen on and off, a launcher handing over).
static const int64_t noWindowPatience = 10;
static unsigned long windowLook = 0;

// A window the player sees or gets back from the Dock. Not menus or menu bar items: those aren't the game's picture.
static BOOL showsAWindow(void) {
    for (NSWindow *window in [NSApp windows]) {
        NSString *kind = NSStringFromClass([window class]);
        if ([kind containsString:@"StatusBar"] || [kind containsString:@"Menu"]) continue;
        if ([window isVisible] || [window isMiniaturized]) return YES;
    }
    return NO;
}

// A window went: looked at again after the patience, only the last of several goings counts.
static void windowWent(void) {
    if (!wantsDock || isSteamProcess()) return;
    unsigned long look = ++windowLook;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, noWindowPatience * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (look != windowLook || [NSApp isHidden] || showsAWindow()) return;
        if ([NSApp activationPolicy] != NSApplicationActivationPolicyRegular) return;
        originalSetActivationPolicy(NSApp, @selector(setActivationPolicy:), NSApplicationActivationPolicyAccessory);
        fprintf(stderr, "info:  [nightforge] no window left for %lld s: the game's Dock icon goes while its process ends\n",
                (long long)noWindowPatience);
    });
}

static void (*originalOrderOut)(id, SEL, id);

static void nightforgeOrderOut(id self, SEL _cmd, id sender) {
    originalOrderOut(self, _cmd, sender);
    windowWent();
}

__attribute__((constructor)) static void install(void) {
    Method statusItem = class_getInstanceMethod([NSStatusBar class], @selector(statusItemWithLength:));
    if (statusItem) originalStatusItem = (void *)method_setImplementation(statusItem, (IMP)nightforgeStatusItem);

    Method method = class_getInstanceMethod([NSApplication class], @selector(setActivationPolicy:));
    if (!method) return;
    originalSetActivationPolicy = (void *)method_setImplementation(method, (IMP)nightforgeSetActivationPolicy);

    // winemac hides a window with orderOut: and destroys it with close, which needn't pass orderOut:.
    Method orderOut = class_getInstanceMethod([NSWindow class], @selector(orderOut:));
    if (orderOut) originalOrderOut = (void *)method_setImplementation(orderOut, (IMP)nightforgeOrderOut);
    [[NSNotificationCenter defaultCenter] addObserverForName:NSWindowWillCloseNotification object:nil queue:nil
                                                  usingBlock:^(NSNotification *note) { windowWent(); }];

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
