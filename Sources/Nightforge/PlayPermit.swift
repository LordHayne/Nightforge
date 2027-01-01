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
        /// A 10-bit picture of D3DMetal's in the order macOS shows Direct (wrapper/game-window.m).
        static let direct = Allows(rawValue: 16)
        /// D3DMetal's word on the graphics memory put right (wrapper/d3dmetal-memory.m).
        static let memory = Allows(rawValue: 32)
        /// The waits the overlay's pause left asleep, woken once the game runs on (wrapper/after-pause.c).
        static let resume = Allows(rawValue: 128)
        /// A full screen of the game's own keeps the screen's sharp picture (wrapper/sharp-picture.c).
        static let sharp = Allows(rawValue: 256)
        /// … but a faster picture goes before it: the player wants every frame.
        static let rate = Allows(rawValue: 512)
    }

    static let name = "play-permit"
    static var permitFile: URL { Engine.supportDir.appendingPathComponent(name) }

    /// Hidden switch until it has been measured in games (docs/TODO.md, „Direkt aufs Display“).
    static let clearKey = "direct.clear"

    /// On for every game unless set to false: the way out should a game's picture come out wrong. God of War and Hogwarts
    /// Legacy were Composited without it and Direct with it (24.12.2026).
    static let blueFirstKey = "direct.blueFirst"

    /// On for every game unless set to false: the way out, and the run without it for a comparison. D3DMetal 3.0 told every
    /// game of 36 GB on a Mac with 24, and of a usage that begins at 0 again past 4 GB (25.12.2026).
    static let memoryKey = "d3dmetal.memory"

    /// On for every game unless set to false: the way out, and the run without it for a comparison. A connection a game was
    /// waiting on stayed silent for good after a pause (30.12.2026, docs/STUDIE-SCHNELLFORTSETZEN.md).
    static let resumeKey = "pause.wakeWaits"

    /// On for every game unless set to false: the way out should a game's own full screen come out wrong. Dishonored 2 took the TV
    /// from 4K to 1080p as it started (1.1.2027).
    static let sharpKey = "picture.keepSharp"

    /// Measuring frames while a game is played: not in the finished build, not even the switch's name (as
    /// GameTest.measuresPlay; the user, 15.11.2026).
    #if !NIGHTFORGE_RELEASE
    static let framesKey = "gameTest.playFrames"
    /// The look reads a method of macOS's that isn't public: the player allowed it for tests on 3.11.2026. A release has
    /// neither the switch nor the look (build.sh leaves it out of the library).
    static let lookKey = "gameTest.directLook"
    #endif

    /// `retina`: Wine's Retina mode for the start. There a game's 1920 × 1080 is a quarter of the 4K page, not the same size.
    /// `everyFrame`: the player's own choice is no limit, or one past the screen's rate (`wantsEveryFrame`).
    static func allows(retina: Bool, everyFrame: Bool = false, defaults: UserDefaults = .standard) -> Allows {
        var allows: Allows = .display
        if defaults.object(forKey: blueFirstKey) as? Bool ?? true { allows.insert(.direct) }
        if defaults.object(forKey: memoryKey) as? Bool ?? true { allows.insert(.memory) }
        if defaults.object(forKey: resumeKey) as? Bool ?? true { allows.insert(.resume) }
        if !retina, defaults.object(forKey: sharpKey) as? Bool ?? true { allows.formUnion(everyFrame ? [.sharp, .rate] : .sharp) }
        if defaults.bool(forKey: clearKey) { allows.insert(.clear) }
        #if !NIGHTFORGE_RELEASE
        if defaults.bool(forKey: framesKey) { allows.insert(.frames) }
        if defaults.bool(forKey: lookKey) { allows.insert(.look) }
        #endif
        return allows
    }

    /// `limit`: the one the player chose, 0 for none, nil where Nightforge chooses. It goes by the screen's rate at the start, so
    /// a faster picture would bring such a game nothing.
    static func wantsEveryFrame(limit: Int?, refreshRate: Int) -> Bool { limit.map { $0 == 0 || $0 > refreshRate } ?? false }

    /// Before every start of a Windows game in Nightforge's prefix: the permit for this one, or none.
    static func prepare(installDir: URL, handsOff: Bool, allows: Allows, file: URL = permitFile) {
        D3DMetalPace.prepare(limit: allows.rawValue, installDir: installDir, handsOff: handsOff, d3dMetal: true, file: file)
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
