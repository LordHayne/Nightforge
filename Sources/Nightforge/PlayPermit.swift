import Foundation

/// What Nightforge's library may do in a Windows game's own process while it plays (wrapper/play-permit.h): written for one
/// start only, beside the frame limit's permit (D3DMetalPace) and in its form, for every way a game draws. A game with an
/// anti-cheat or a cheat protection of its own (NextStart.handsOff) never gets one, and nothing is done in its process.
enum PlayPermit {
    struct Allows: OptionSet {
        let rawValue: Int
        /// The performance display, or Nightforge's own line, switched while the game runs (HUDSwitch).
        static let display = Allows(rawValue: 1)
        /// Reads whether the game's picture is Direct and says it in wine.log (wrapper/game-window.m).
        static let look = Allows(rawValue: 2)
        /// Takes Wine's own picture of the window away where the game's covers it.
        static let clear = Allows(rawValue: 4)
        /// Measuring only: each frame's time on the screen and the shaders built meanwhile (wrapper/frame-watch.m).
        static let frames = Allows(rawValue: 8)
        /// Two tries for Direct in a game on D3DMetal (wrapper/game-window.m): its picture without a colour space, or its
        /// 10-bit picture in macOS's own order.
        static let colour = Allows(rawValue: 16), format = Allows(rawValue: 32)
    }

    static let name = "play-permit"
    static var permitFile: URL { Engine.supportDir.appendingPathComponent(name) }

    /// Hidden switches until they have been measured in games (docs/TODO.md, „Direkt aufs Display“). The look reads a
    /// method of macOS's that isn't public: the player allowed it for tests on 3.11.2026.
    static let lookKey = "direct.look", clearKey = "direct.clear"

    /// Measuring frames while a game is played: not in the finished build, not even the switch's name (as
    /// GameTest.measuresPlay; the user, 15.11.2026).
    #if !NIGHTFORGE_RELEASE
    static let framesKey = "play.frames"

    /// Tries, only for test rounds: God of War on D3DMetal stayed Composited on the TV where Sandrock on DXMT was Direct
    /// (24.12.2026). What helps becomes a rule of its own, without a switch.
    static let colourKey = "direct.tryColour", formatKey = "direct.tryFormat"
    #endif

    static func allows(defaults: UserDefaults = .standard) -> Allows {
        var allows: Allows = .display
        if defaults.bool(forKey: lookKey) { allows.insert(.look) }
        if defaults.bool(forKey: clearKey) { allows.insert(.clear) }
        #if !NIGHTFORGE_RELEASE
        if defaults.bool(forKey: framesKey) { allows.insert(.frames) }
        if defaults.bool(forKey: colourKey) { allows.insert(.colour) }
        if defaults.bool(forKey: formatKey) { allows.insert(.format) }
        #endif
        return allows
    }

    /// Before every start of a Windows game in Nightforge's prefix: the permit for this one, or none.
    static func prepare(installDir: URL, handsOff: Bool, allows: Allows? = nil, file: URL = permitFile) {
        D3DMetalPace.prepare(limit: (allows ?? Self.allows()).rawValue, installDir: installDir, handsOff: handsOff, d3dMetal: true, file: file)
    }

    /// With the frame limit's: at Nightforge's start and once the games it started have ended.
    static func clear(file: URL = permitFile) { D3DMetalPace.clear(file: file) }
}

/// One screen for Wine in console mode (wrapper/one-screen.c): a game can't leave the screen Nightforge and its curtain are
/// on, whatever screen its own settings name (Hogwarts Legacy on 24.12.2026: the picture on the open MacBook, the curtain
/// on the TV). At a desk Wine sees every screen, as before.
enum OneScreen {
    static let name = "one-screen"
    static var noteFile: URL { Engine.supportDir.appendingPathComponent(name) }

    /// Hidden switch, on unless set to false: the way out should a game need its other screen.
    static let key = "console.oneScreen"

    /// `screens`: those that mirror nothing; a mirror set is one already.
    static func wanted(consoleMode: Bool, screens: Int, allowed: Bool) -> Bool { consoleMode && screens > 1 && allowed }

    static func allowed(defaults: UserDefaults = .standard) -> Bool { defaults.object(forKey: key) as? Bool ?? true }

    /// Puts the file there or takes it away, before Wine lists the screens. Not from a test program with the player's home.
    static func keep(_ wanted: Bool, file: URL = noteFile) {
        guard !TestGuard.keepsOut(file.path) else { return }
        let there = FileManager.default.fileExists(atPath: file.path)
        if wanted, !there {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data().write(to: file)
        } else if !wanted, there {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
