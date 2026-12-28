// What Nightforge does in a game's own window while it plays (part of hide-steam-dock.dylib), as its permit says
// (play-permit.h; never for a game with an anti-cheat or a cheat protection of its own):
//
// - The performance display, switched while the game runs, on every way that draws with Metal: D3DMetal, DXMT, DXVK.
//   Metal loads Apple's HUD only as the game makes its device, so one that started with it has it hidden and shown
//   through the layer's developerHUDProperties. One that started without gets a line of Nightforge's own at once, the
//   frames per second, and Apple's from its next start. Nothing is loaded in advance: even hidden, Apple's HUD costs
//   about half a millisecond a frame (23.12.2026).
// - A look at how the picture reaches the screen: Direct – macOS puts the game's layer on the panel itself – or through
//   the compositor. One line in the log whenever that changes, with what may stand in the way. It only reads, and
//   it isn't in a release.
// - Wine's own picture of the window goes where the game's covers it. Wine draws the window's GDI content and a frame
//   colour into the layers around the game's, and in another Wine project (mtld3d #1123, #1150) those two alone made a
//   picture Composited.
// - A 10-bit picture of D3DMetal's blue first, so macOS can show it Direct. That one begins as D3DMetal loads
//   (d3dmetal-pace.m): the game makes its picture before its window shows.
//
// It begins with the game's first window (hide-steam-dock.m says when) and works on the main thread, which owns the
// layers. Without a permit it reads the file once and does nothing. QuartzCore isn't linked: its classes are looked up.

#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <mach-o/dyld.h>
#include <notify.h>
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include "d3dmetal-pace.h"
#include "frame-watch.h"
#include "play-permit.h"

/// HUDSwitch.defaultName; a test builds with another, so nothing of its reaches a game that runs.
#ifndef NIGHTFORGE_HUD_NAME
#define NIGHTFORGE_HUD_NAME "io.github.lordhayne.nightforge.hud"
#endif

static int allowed;
/// The player's last ask in this game: 1 shown, 0 hidden, -1 none yet.
static int asked = -1;
static dispatch_source_t beat;
static int beatSeconds;

// MARK: - The game's picture

static void findMetal(CALayer *layer, int depth, CAMetalLayer **best, double *area) {
    if (!layer || layer.hidden || layer.opacity <= 0 || depth > 16) return;
    if ([layer isKindOfClass:NSClassFromString(@"CAMetalLayer")]) {
        CGSize size = ((CAMetalLayer *)layer).drawableSize;
        if (size.width * size.height > *area) {
            *area = size.width * size.height;
            *best = (CAMetalLayer *)layer;
        }
    }
    for (CALayer *inner in [[layer.sublayers copy] autorelease]) findMetal(inner, depth + 1, best, area);
}

/// The largest Metal layer in the program's visible windows, and its window.
static CAMetalLayer *gamePicture(NSWindow **window) {
    CAMetalLayer *metal = nil;
    double area = 0;
    for (NSWindow *candidate in [NSApp windows]) {
        if (!candidate.isVisible) continue;
        NSView *content = candidate.contentView;
        double before = area;
        findMetal(content.superview.layer ?: content.layer, 0, &metal, &area);
        if (area > before) *window = candidate;
    }
    return metal;
}

// MARK: - The performance display

static BOOL hasAppleHUD(void) {
    const char *on = getenv("MTL_HUD_ENABLED");
    return on && !strcmp(on, "1");
}

static void showAppleHUD(CAMetalLayer *metal, BOOL on) {
    if (![metal respondsToSelector:NSSelectorFromString(@"setDeveloperHUDProperties:")]) return;
    NSDictionary *now = [metal valueForKey:@"developerHUDProperties"];
    NSString *mode = on ? @"default" : @"disabled";
    // A layer that was never told shows it.
    if (now[@"mode"] ? [now[@"mode"] isEqual:mode] : on) return;
    NSMutableDictionary *next = now ? [[now mutableCopy] autorelease] : [NSMutableDictionary dictionary];
    next[@"mode"] = mode;
    [metal setValue:next forKey:@"developerHUDProperties"];
}

static _Atomic uint32_t frames;
static id (*originalNextDrawable)(id, SEL);

static id countedNextDrawable(id self, SEL _cmd) {
    id drawable = originalNextDrawable(self, _cmd);
    if (drawable) atomic_fetch_add_explicit(&frames, 1, memory_order_relaxed);
    return drawable;
}

/// Counts frames only while the line shows. The game draws on another thread meanwhile, so Metal's own is known before
/// anything can come through here, and stays known after.
static void countFrames(BOOL on) {
    Method next = class_getInstanceMethod(NSClassFromString(@"CAMetalLayer"), @selector(nextDrawable));
    if (!next) return;
    IMP now = method_getImplementation(next);
    if (on && now != (IMP)countedNextDrawable) {
        originalNextDrawable = (void *)now;
        atomic_store(&frames, 0);
        method_setImplementation(next, (IMP)countedNextDrawable);
    } else if (!on && now == (IMP)countedNextDrawable) {
        method_setImplementation(next, (IMP)originalNextDrawable);
    }
}

static CALayer *plate;
static CATextLayer *rate;
static uint64_t countedSince;

static void hideLine(void) {
    countFrames(NO);
    [plate removeFromSuperlayer];
    [plate release];
    plate = nil;
    rate = nil;
    countedSince = 0;
}

/// "60 FPS" at the top left of the game's picture. It lies over the picture, so that one isn't Direct while it shows.
static void showLine(CAMetalLayer *metal, NSWindow *window) {
    uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    countFrames(YES);
    NSString *text = @"– FPS";
    if (countedSince && now > countedSince) {
        double seconds = (now - countedSince) / 1e9;
        text = [NSString stringWithFormat:@"%.0f FPS", atomic_exchange(&frames, 0) / seconds];
    }
    countedSince = now;
    Class transaction = NSClassFromString(@"CATransaction");
    [transaction begin];
    [transaction setDisableActions:YES];
    if (!plate) {
        plate = [[NSClassFromString(@"CALayer") layer] retain];
        plate.backgroundColor = [NSColor colorWithSRGBRed:0.05 green:0.07 blue:0.11 alpha:0.72].CGColor;
        plate.zPosition = 1000;
        rate = [NSClassFromString(@"CATextLayer") layer];
        rate.foregroundColor = [NSColor colorWithSRGBRed:1 green:1 blue:1 alpha:0.92].CGColor;
        rate.alignmentMode = @"center";
        [plate addSublayer:rate];
    }
    if (plate.superlayer != metal) [metal addSublayer:plate];
    CGSize picture = metal.bounds.size;
    CGFloat size = MAX(11, round(picture.height * 0.019)), margin = round(picture.height * 0.026);
    NSFont *font = [NSFont monospacedDigitSystemFontOfSize:size weight:NSFontWeightSemibold];
    NSDictionary *look = @{NSFontAttributeName: font};
    // As wide as three digits, so it doesn't jump from 99 to 100.
    CGSize wide = [@"000 FPS" sizeWithAttributes:look], tall = CGSizeMake(ceil(wide.width + size * 1.2), ceil(wide.height + size * 0.5));
    BOOL flipped = [metal contentsAreFlipped];
    plate.frame = CGRectMake(margin, flipped ? margin : picture.height - margin - tall.height, tall.width, tall.height);
    plate.cornerRadius = tall.height / 2;
    rate.font = (CFTypeRef)font;
    rate.fontSize = size;
    rate.contentsScale = window.backingScaleFactor;
    rate.string = text;
    rate.frame = CGRectMake(0, round((tall.height - wide.height) / 2), tall.width, ceil(wide.height));
    [transaction commit];
}

/// What the player asked for, on the layer the game draws to now: a new one (another resolution) starts afresh.
static void followDisplay(CAMetalLayer *metal, NSWindow *window) {
    if (asked < 0) return;
    if (hasAppleHUD()) {
        if (metal) showAppleHUD(metal, asked == 1);
    } else if (asked == 1 && metal) {
        showLine(metal, window);
    } else {
        hideLine();
    }
}

// MARK: - Direct or through the compositor

#ifndef NIGHTFORGE_RELEASE  // for Nightforge's own measuring only (PlayPermit.lookKey)
/// What -[CAMetalLayer displayCompositingInternalStatus] says: "direct", "composited 0x…", or "unknown" and why. The
/// method is private and undocumented (0 matched the HUD's Direct in every run of mtld3d #1123), so it's only read, and
/// only while macOS has it as it was: no arguments, a plain number. Otherwise the look says so and changes nothing.
__attribute__((visibility("default")))
void nightforge_display_status(id layer, char *out, size_t size) {
    SEL selector = sel_registerName("displayCompositingInternalStatus");
    Method method = layer ? class_getInstanceMethod(object_getClass(layer), selector) : NULL;
    if (!method) {
        snprintf(out, size, "unknown nomethod");
        return;
    }
    char type[8] = {0};
    method_getReturnType(method, type, sizeof type);
    BOOL wide = !strcmp(type, "Q") || !strcmp(type, "q"), narrow = !strcmp(type, "I") || !strcmp(type, "i");
    if (method_getNumberOfArguments(method) != 2 || (!wide && !narrow)) {
        snprintf(out, size, "unknown changed");
        return;
    }
    unsigned long long bits = 0;
    @try {
        bits = wide ? ((unsigned long long (*)(id, SEL))objc_msgSend)(layer, selector)
                    : ((unsigned int (*)(id, SEL))objc_msgSend)(layer, selector);
    } @catch (id exception) {
        snprintf(out, size, "unknown failed");
        return;
    }
    if (bits == (wide ? ~0ULL : 0xffffffffULL)) snprintf(out, size, "unknown invalid");
    else if (bits == 0) snprintf(out, size, "direct");
    else snprintf(out, size, "composited 0x%llx", bits);
}

#endif

static BOOL coloured(CALayer *layer) {
    return layer.backgroundColor && CGColorGetAlpha(layer.backgroundColor) > 0;
}

#ifndef NIGHTFORGE_RELEASE
static BOOL paints(CALayer *layer, int depth) {
    if (layer.hidden || layer.opacity <= 0 || depth > 8) return NO;
    if (layer.contents || coloured(layer)) return YES;
    for (CALayer *inner in layer.sublayers) if (paints(inner, depth + 1)) return YES;
    return NO;
}

/// Other windows on the screen that cover part of the game's; `nightforge`: one of them is Nightforge's.
static int windowsOver(NSWindow *window, int *nightforge) {
    CGWindowID number = (CGWindowID)window.windowNumber;
    CGRect bounds = CGRectNull;
    int count = 0;
    NSArray *own = [(NSArray *)CGWindowListCopyWindowInfo(kCGWindowListOptionIncludingWindow, number) autorelease];
    *nightforge = 0;
    if (!own.count || !CGRectMakeWithDictionaryRepresentation((CFDictionaryRef)own[0][(NSString *)kCGWindowBounds], &bounds)) return 0;
    for (NSDictionary *info in [(NSArray *)CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenAboveWindow, number) autorelease]) {
        CGRect other = CGRectNull;
        if ([info[(NSString *)kCGWindowAlpha] doubleValue] <= 0
            || !CGRectMakeWithDictionaryRepresentation((CFDictionaryRef)info[(NSString *)kCGWindowBounds], &other)
            || CGRectIsEmpty(CGRectIntersection(bounds, other))) continue;
        count++;
        pid_t owner = [info[(NSString *)kCGWindowOwnerPID] intValue];
        if ([[NSRunningApplication runningApplicationWithProcessIdentifier:owner].bundleIdentifier hasPrefix:@"io.github.lordhayne"]) *nightforge = 1;
    }
    return count;
}

/// A line whenever the state or anything that may stand in its way changes. Only the state at first: God of War's one line
/// was from the second a browser lay in front, and what was true as the player played stayed unsaid (24.12.2026).
static void sayHowItShows(CAMetalLayer *metal, NSWindow *window) {
    static char last[768];
    static int lines, looks, above, nightforge;
    static BOOL wasActive;
    char status[64], now[768];
    nightforge_display_status(metal, status, sizeof status);
    int image = 0, colour = 0, over = 0;
    CALayer *child = metal;
    for (CALayer *up = metal.superlayer; up; child = up, up = up.superlayer) {
        if (up.contents) image = 1;
        if (coloured(up)) colour = 1;
        NSUInteger index = [up.sublayers indexOfObjectIdenticalTo:child];
        for (NSUInteger i = index == NSNotFound ? up.sublayers.count : index + 1; i < up.sublayers.count; i++)
            if (paints(up.sublayers[i], 0)) over++;
    }
    // The list of windows costs more than all the rest: every fifth look, and at once as the game comes to the front.
    BOOL active = [NSApp isActive];
    if (looks++ % 5 == 0 || active != wasActive) above = windowsOver(window, &nightforge);
    wasActive = active;
    CGSize drawable = metal.drawableSize, screen = window.screen.frame.size;
    NSString *space = metal.colorspace ? [(NSString *)CGColorSpaceCopyName(metal.colorspace) autorelease] ?: @"unnamed" : @"none";
    if ([space hasPrefix:@"kCGColorSpace"]) space = [space substringFromIndex:13];
    snprintf(now, sizeof now,
        "%s drawable %.0fx%.0f format %lu opaque %d fbonly %d edr %d window %.0fx%.0f screen %.0fx%.0f "
        "screens %lu level %ld wineimage %d framecolour %d over %d above %d nightforge %d active %d "
        "space %s sync %d pictures %lu transaction %d scale %.1f of %.1f",
        status, drawable.width, drawable.height, (unsigned long)metal.pixelFormat,
        metal.opaque, metal.framebufferOnly, metal.wantsExtendedDynamicRangeContent, window.frame.size.width, window.frame.size.height,
        screen.width, screen.height, (unsigned long)[NSScreen screens].count, (long)window.level, image, colour, over, above,
        nightforge, active, space.UTF8String, metal.displaySyncEnabled, (unsigned long)metal.maximumDrawableCount,
        metal.presentsWithTransaction, metal.contentsScale, window.backingScaleFactor);
    if (!strcmp(now, last) || lines >= 200) return;
    strlcpy(last, now, sizeof last);
    lines++;
    const char *program = nightforge_play_program(), *name = program ? strrchr(program, '\\') : NULL;
    char line[1024];
    int length = snprintf(line, sizeof line, "[nightforge-display] %s: at %ld %s\n", name ? name + 1 : "?", (long)time(NULL), now);
    // One write: wine.log is shared by every program of the session.
    if (length > 0) (void)write(2, line, MIN((size_t)length, sizeof line - 1));
}
#endif

// MARK: - Direct for a game on D3DMetal

// macOS puts a 10-bit picture on the panel itself only with blue first. D3DMetal makes a game's 10-bit picture red first, so
// God of War and Hogwarts Legacy were Composited on the MacBook and on the TV; blue first they are Direct, by Apple's own
// display too, with the same colours (24.12.2026). D3DMetal draws the finished picture in whatever format the layer has, so
// the layer's public property is all it takes. Not for DXMT: it builds for the format it asked for.
static void (*originalSetPixelFormat)(id, SEL, MTLPixelFormat);

static void blueFirst(id self, SEL _cmd, MTLPixelFormat format) {
    if (format == MTLPixelFormatRGB10A2Unorm) {
        static atomic_flag said = ATOMIC_FLAG_INIT;
        if (!atomic_flag_test_and_set(&said)) fputs("info:  [nightforge] D3DMetal: the 10-bit picture blue first, so macOS can show it Direct\n", stderr);
        format = MTLPixelFormatBGR10A2Unorm;
    }
    originalSetPixelFormat(self, _cmd, format);
}

void nightforge_blue_first(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Method set = class_getInstanceMethod(objc_getClass("CAMetalLayer"), @selector(setPixelFormat:));
        if (!set) return;
        originalSetPixelFormat = (void *)method_getImplementation(set);
        method_setImplementation(set, (IMP)blueFirst);
    });
}

// MARK: - Wine's own picture of the window

/// What was taken away, to go back once the game's picture no longer covers the window: layer, contents, colour.
static NSMutableArray *taken;

static void giveBack(void) {
    for (NSArray *one in taken) {
        CALayer *layer = one[0];
        if (!layer.contents && one[1] != (id)[NSNull null]) layer.contents = one[1];
        if (!layer.backgroundColor && one[2] != (id)[NSNull null]) layer.backgroundColor = (CGColorRef)one[2];
    }
    [taken removeAllObjects];
}

static void clearBelow(CAMetalLayer *metal, NSWindow *window) {
    CALayer *root = window.contentView.layer;
    BOOL covers = metal && root && metal.opaque
        && CGRectContainsRect(CGRectInset([metal convertRect:metal.bounds toLayer:root], -1, -1), root.bounds);
    if (!covers) {
        if (taken.count) giveBack();
        return;
    }
    if (!taken) taken = [NSMutableArray new];
    for (CALayer *up = metal.superlayer; up; up = up.superlayer) {
        BOOL colour = coloured(up);
        if (!up.contents && !colour) continue;
        NSUInteger known = [taken indexOfObjectPassingTest:^BOOL(NSArray *one, NSUInteger i, BOOL *stop) { return one[0] == up; }];
        if (known != NSNotFound) [taken removeObjectAtIndex:known];
        [taken addObject:@[up, up.contents ?: [NSNull null], colour ? (id)up.backgroundColor : [NSNull null]]];
        up.contents = nil;
        if (colour) up.backgroundColor = NULL;
    }
}

// MARK: - When

static void look(void);

/// A look every second while the line shows, every two while something else has to be kept or read, none otherwise.
static void keepBeat(void) {
    BOOL line = asked == 1 && !hasAppleHUD();
    BOOL needed = line || (allowed & (NIGHTFORGE_PLAY_LOOK | NIGHTFORGE_PLAY_CLEAR | NIGHTFORGE_PLAY_FRAMES)) || (asked == 0 && hasAppleHUD());
    int seconds = !needed ? 0 : line ? 1 : 2;
    if (seconds == beatSeconds) return;
    beatSeconds = seconds;
    if (beat) {
        dispatch_source_cancel(beat);
        dispatch_release(beat);
        beat = NULL;
    }
    if (!seconds) return;
    beat = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(beat, dispatch_time(DISPATCH_TIME_NOW, seconds * NSEC_PER_SEC), seconds * NSEC_PER_SEC, NSEC_PER_SEC / 10);
    dispatch_source_set_event_handler(beat, ^{ look(); });
    dispatch_resume(beat);
}

static void look(void) {
    @autoreleasepool {
        // Whatever a game does to its layers meanwhile, a look of Nightforge's never ends it.
        @try {
            NSWindow *window = nil;
            CAMetalLayer *metal = gamePicture(&window);
            if ((allowed & NIGHTFORGE_PLAY_FRAMES) && metal) nightforge_watch_frames(metal.device, nightforge_play_program());
            followDisplay(metal, window);
            if (allowed & NIGHTFORGE_PLAY_CLEAR) clearBelow(metal, window);
#ifndef NIGHTFORGE_RELEASE
            if ((allowed & NIGHTFORGE_PLAY_LOOK) && metal) sayHowItShows(metal, window);
#endif
        } @catch (id exception) {}
    }
}

static void begin(void) {
    static BOOL begun;
    if (begun || !nightforge_play_program()) return;
    begun = YES;
    allowed = nightforge_play_allows();
    if (!allowed) return;
    if (allowed & NIGHTFORGE_PLAY_DISPLAY) {
        // Only what is posted from now on: the state from before is another game's.
        int token = 0;
        notify_register_dispatch(NIGHTFORGE_HUD_NAME, &token, dispatch_get_main_queue(), ^(int ours) {
            uint64_t state = 0;
            if (notify_get_state(ours, &state) != NOTIFY_STATUS_OK || (state != 1 && state != 2)) return;
            asked = state == 1;
            look();
            keepBeat();
            fprintf(stderr, "info:  [nightforge] Performance display %s in the running game: %s\n", asked ? "on" : "off",
                    hasAppleHUD() ? "Apple's" : "Nightforge's line");
        });
    }
    keepBeat();
}

__attribute__((constructor)) static void waitForAWindow(void) {
    [[NSNotificationCenter defaultCenter] addObserverForName:@"io.github.lordhayne.nightforge.window" object:nil queue:nil
                                                  usingBlock:^(NSNotification *note) { begin(); }];
}
