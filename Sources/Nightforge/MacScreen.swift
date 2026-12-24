import CoreGraphics
import Foundation

/// The MacBook's own screen, off while a game is played on another one in console mode. With one screen left no game can
/// open on the wrong one, a Mac version neither, and nothing else has to be drawn beside it (Hogwarts Legacy moved to the
/// open MacBook on 24.12.2026).
///
/// It comes back by itself, whatever happens: the change is made for Nightforge's lifetime only (`forAppOnly`), so macOS
/// takes it back when Nightforge quits or crashes. Nightforge gives it back when the game has ended, and at once when the
/// other screen goes – a TV pulled out must never leave a Mac without a picture.
///
/// macOS has no public call that turns a screen off: `CGSConfigureDisplayEnabled` isn't documented. Where it's missing, or
/// the screen is still there after it, nothing is changed and the game plays with both.
@MainActor
enum MacScreen {
    /// Hidden switch until the way back has been seen on this Mac (docs/TODO.md, „Direkt aufs Display“).
    nonisolated static let key = "console.macScreenOff"

    /// `externals`: the other screens that show a picture of their own; `playsOnMac`: Nightforge, and so the game, is on
    /// the Mac's own.
    nonisolated static func turnsOff(consoleMode: Bool, allowed: Bool, macScreenOn: Bool, externals: Int, playsOnMac: Bool) -> Bool {
        consoleMode && allowed && macScreenOn && externals > 0 && !playsOnMac
    }

    /// The Mac's own screen while Nightforge has it off, nil otherwise.
    nonisolated static var held: CGDirectDisplayID? { off.withLock { $0 } }
    private nonisolated static let off = LockedValue<CGDirectDisplayID?>(nil)
    private static var watching = false

    /// Before a game starts, once its screen is the main one.
    static func gameStarts(consoleMode: Bool = ConsoleMode.isOn(), defaults: UserDefaults = .standard) {
        guard !TestGuard.testProgram, held == nil else { return }
        let screens = active(), main = CGDisplayPrimaryDisplay(CGMainDisplayID())
        guard let mac = screens.first(where: { CGDisplayIsBuiltin($0) != 0 }) else { return }
        let externals = screens.filter { CGDisplayIsBuiltin($0) == 0 && CGDisplayMirrorsDisplay($0) == kCGNullDirectDisplay }
        guard turnsOff(consoleMode: consoleMode, allowed: defaults.bool(forKey: key), macScreenOn: true,
                       externals: externals.count, playsOnMac: main == mac) else { return }
        watch()
        // Known as off before macOS says so: what follows the screens then doesn't take it for unplugged.
        off.withLock { $0 = mac }
        guard set(mac, on: false) else {
            off.withLock { $0 = nil }
            GameLog.note("The Mac's own screen stays on: macOS didn't turn it off")
            return
        }
        GameLog.note("The Mac's own screen is off while the game plays")
        Task {
            try? await Task.sleep(for: .seconds(2))
            // Nothing shows a picture, or the screen it should have turned off still does: back to how it was.
            if held != nil, !othersShow() || CGDisplayIsActive(mac) != 0 { back("it didn't work out") }
        }
    }

    /// After the game, as Nightforge quits, and when the other screen goes.
    static func back(_ why: String) {
        guard let mac = held else { return }
        let worked = set(mac, on: true)
        // The way out where the call fails: everything as the player's settings have it.
        if !worked { CGRestorePermanentDisplayConfiguration() }
        off.withLock { $0 = nil }
        GameLog.note("The Mac's own screen is on again (\(why))\(worked ? "" : ", through the player's display settings")")
    }

    private static func othersShow() -> Bool { active().contains { CGDisplayIsBuiltin($0) == 0 && CGDisplayIsAsleep($0) == 0 } }

    /// macOS says so before AppKit does, and also when no screen is left.
    private static func watch() {
        guard !watching else { return }
        watching = true
        CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
            guard !flags.contains(.beginConfigurationFlag) else { return }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if MacScreen.held != nil, !MacScreen.othersShow() { MacScreen.back("the other screen went") }
                }
            }
        }, nil)
    }

    private typealias Enable = @convention(c) (CGDisplayConfigRef, CGDirectDisplayID, Bool) -> CGError
    private static let enable: Enable? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGSConfigureDisplayEnabled")
        .map { unsafeBitCast($0, to: Enable.self) }

    private static func set(_ display: CGDirectDisplayID, on: Bool) -> Bool {
        guard let enable else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else { return false }
        guard enable(config, display, on) == .success else {
            CGCancelDisplayConfiguration(config)
            return false
        }
        return CGCompleteDisplayConfiguration(config, .forAppOnly) == .success
    }

    private static func active() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return Array(displays.prefix(Int(count)))
    }
}
