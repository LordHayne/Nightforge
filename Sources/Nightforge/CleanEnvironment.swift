import Foundation

/// What Nightforge hands on of its own environment to the programs it starts: Wine and the wineserver, Steam (Windows and
/// Mac), legendary, gogdl, Battle.net, Nightforge Helper and `/usr/bin/open`, its scripts and the system's tools. Each start
/// takes `inherited` as it is (Subprocess, DetachedProcess, a `Process` of its own) or builds on top of it
/// (Engine.environment(wine:), Legendary and GOGDL). What Nightforge sets itself comes after the filter and is never
/// filtered: DockHider's DYLD_INSERT_LIBRARIES, WINEPREFIX, a profile's variables.
///
/// Started from the Dock, Finder or at login, Nightforge has only what macOS gives every app, and all of it passes. Started
/// from a shell (`./build.sh --install`, a Terminal, a coding agent's session), it had that shell's environment as well and
/// handed it on to Wine and every game: on 14.12.2026 a session's CLAUDE_* variables, a token among them, reached the games.
/// No game, launcher or Steam needs any of that, and some of it changes how a program runs (DYLD_*, PYTHONPATH,
/// NODE_OPTIONS). So only names on this list pass.
enum CleanEnvironment {
    /// What macOS gives an app it starts (launchd, Launch Services, CoreFoundation), by name, with why it stays. The test
    /// with a made-up environment is tests/CleanEnvironmentTest.
    static let system: [String: String] = [
        "HOME": "the user's home: Wine's prefix, Steam for Mac and every program find their files by it; a test home as well",
        "USER": "the user's name: Wine names the Windows user's folder after it (drive_c/users/<name>)",
        "LOGNAME": "the same name, for the programs that read this one",
        "PATH": "where programs are found; Engine.environment(wine:) puts Wine's folder in front",
        "SHELL": "the shell a script or a program starts",
        "TMPDIR": "the user's own temporary folder: Wine, legendary and gogdl unpacking themselves, the scripts",
        "SSH_AUTH_SOCK": "launchd's agent socket, which every app has: a path, no key",
        "__CF_USER_TEXT_ENCODING": "CoreFoundation's text encoding and language of the user",
        "COMMAND_MODE": "how the system's commands behave (unix2003), as for every app; ps and the scripts' tools read it",
        "XPC_SERVICE_NAME": "launchd's name of the app; the programs it started always had it",
        "XPC_FLAGS": "launchd's flags for the same",
        "__CFBundleIdentifier": "Launch Services' name of the app that started; the programs it started always had it",
        "LaunchInstanceID": "Launch Services' mark of this app start",
        "SECURITYSESSIONID": "macOS's login session, set for every app",
        "LANG": "language and character set where set (macOS sets none for an app; Wine and Python read it then)",
        "LANGUAGE": "the order of languages where set, as LANG",
        "CFFIXED_USER_HOME": "a test home: CoreFoundation's home beside HOME, so nothing started in one reaches the real home",
    ]

    /// LC_ALL, LC_CTYPE, LC_MESSAGES …: the locale where set, as LANG.
    static let localePrefix = "LC_"

    /// The families Nightforge sets for Wine, its graphics layers and itself. One of them from the environment Nightforge was
    /// started with (a developer's WINEDEBUG or DXVK_HUD, a test's NIGHTFORGE_QUIT_LIMIT) passes as before; where Nightforge
    /// sets the same name, its own value wins.
    static let ownPrefixes: [String: String] = [
        "WINE": "Wine's own (WINEPREFIX, WINEDEBUG, WINEDLLOVERRIDES, WINEMSYNC, WINE_LARGE_ADDRESS_AWARE …)",
        "CX_": "winecx's and CrossOver's (CX_APPLEGPTK_LIBD3DSHARED_PATH, CX_LIBVULKAN …)",
        "D3DM_": "D3DMetal",
        "DXMT_": "DXMT",
        "DXVK_": "DXVK",
        "VKD3D_": "vkd3d",
        "MVK_": "MoltenVK",
        "MTL_": "Metal, its HUD",
        "VK_": "the Vulkan loader (VK_DRIVER_FILES, VK_ADD_IMPLICIT_LAYER_PATH)",
        "MESA_": "KosmicKrisp (MESA_SHADER_CACHE_DIR)",
        "ROSETTA_": "Rosetta (ROSETTA_ADVERTISE_AVX)",
        "NIGHTFORGE_": "Nightforge's own and its test switches (NIGHTFORGE_QUIT_LIMIT, NIGHTFORGE_TEST_STEAM_SECONDS …)",
        "DISABLE_NIGHTFORGE_": "the switch that keeps Nightforge's Vulkan layer out",
    ]

    /// Of those families, what only a game's start may set: the marker for the frame limit on D3DMetal (D3DMetalPace.marker,
    /// the same name by CleanEnvironmentTest) – a game with an anti-cheat must never have it.
    static let startsOnly: Set<String> = ["NIGHTFORGE_D3DMETAL_PACE"]

    /// Whether a variable of the environment Nightforge was started with goes on to what it starts. DYLD_* never: it loads
    /// code into every program (Nightforge's own library comes after the filter). Nor `startsOnly`.
    static func keeps(_ name: String) -> Bool {
        if name.hasPrefix("DYLD_") || startsOnly.contains(name) { return false }
        return system[name] != nil || name.hasPrefix(localePrefix) || ownPrefixes.keys.contains { name.hasPrefix($0) }
    }

    /// The variables of `environment` that pass, with their values as they are.
    static func filtered(_ environment: [String: String]) -> [String: String] {
        environment.filter { keeps($0.key) }
    }

    /// The names of `environment` that stay behind, sorted.
    static func leftOut(_ environment: [String: String]) -> [String] {
        environment.keys.filter { !keeps($0) }.sorted()
    }

    /// Nightforge's own environment as every program it starts gets it. The one place that reads Nightforge's environment
    /// for a start (CleanEnvironmentTest reads the sources for others).
    static var inherited: [String: String] { filtered(ProcessInfo.processInfo.environment) }

    /// How many names a line shows before "…".
    static let shownInLine = 12

    /// The line for wine.log: how many variables stayed behind and their names, never a value – names that share their
    /// first word as one ("CLAUDE_* (33)"). Nil when none did (a start from the Dock).
    static func line(leftOut names: [String]) -> String? {
        guard !names.isEmpty else { return nil }
        var groups: [String: [String]] = [:]
        for name in names { groups[word(name), default: []].append(name) }
        let shown = groups.keys.sorted().map { key -> String in
            let members = groups[key] ?? []
            return members.count == 1 ? members[0] : "\(key)* (\(members.count))"
        }
        let list = shown.prefix(shownInLine).joined(separator: ", ") + (shown.count > shownInLine ? ", …" : "")
        return "Environment: \(names.count) variable\(names.count == 1 ? "" : "s") Nightforge was started with reach no program it starts: \(list)"
    }

    /// "CLAUDE_" of "CLAUDE_CODE_ENTRYPOINT"; a name without "_" after its first letter is its own word.
    private static func word(_ name: String) -> String {
        guard let underscore = name.dropFirst().firstIndex(of: "_") else { return name }
        return String(name[...underscore])
    }

    /// Once, as Nightforge starts: the line, if anything stayed behind. The log is handed in, so this file needs no other
    /// (test series that compile a few files with one of the starters below build it alone).
    static func noteAtStart(_ note: (String) -> Void) {
        if let line = line(leftOut: leftOut(ProcessInfo.processInfo.environment)) { note(line) }
    }
}
