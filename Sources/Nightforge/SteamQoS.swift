import Foundation

/// The quality-of-service class Steam's process starts with, behind a test switch (0.4, ROADMAP-0.4 engine point 2). Steam
/// starts through Nightforge Helper, a hidden app launched by /usr/bin/open, and so gets whatever macOS gives such an app.
/// With the switch on it starts as user-initiated work. Whether that shortens Steam's start, on the power adapter and on
/// battery, is what the switch is for: Thomas measures it before it becomes Nightforge's way (docs/ENTWURF-SPIELWECHSEL.md,
/// section 6).
enum SteamQoS {
    /// Nightforge's own test switch (`defaults write io.github.lordhayne.nightforge gameTest.steamUserInitiated -bool true`,
    /// `defaults delete …` ends it; read at each start of Steam). A build made with NIGHTFORGE_RELEASE has neither the key
    /// nor anything that reads it (tests/test_release_switches.py).
    #if NIGHTFORGE_RELEASE
    static func switchedOn(defaults: UserDefaults = .standard) -> Bool { false }
    #else
    static let testUserInitiatedKey = "gameTest.steamUserInitiated"
    static func switchedOn(defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: testUserInitiatedKey) }
    #endif

    /// The class for a start of Steam: user-initiated with the switch, else nil (as macOS gives it, as before).
    static func forSteam(switchedOn: Bool) -> QualityOfService? { switchedOn ? .userInitiated : nil }
}
