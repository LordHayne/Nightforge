// Checks the Direct3D layouts of both engines: tests/EngineLayoutTest/run.sh [D3DMetal payload folder]
import Foundation

@main
struct EngineLayoutTest {
    static var failures = 0
    static let fm = FileManager.default

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// The names Wine's install has on disk; this test's layouts below spell them out on their own.
    static func folderNames() {
        check(WineFolders.unix == "x86_64-unix", "Unix halves' folder")
        check(WineFolders.windows == "x86_64-windows", "64-bit modules' folder")
        check(WineFolders.windows32 == "i386-windows", "32-bit modules' folder")
    }

    /// A DLL-sized file, builtin-marked like Wine's own when `builtin`.
    static func dll(_ tag: String, builtin: Bool = false) -> Data {
        var bytes = Data(count: 0x100)
        bytes[0] = 0x4D; bytes[1] = 0x5A
        if builtin { bytes.replaceSubrange(0x40..<0x50, with: Data("Wine builtin DLL".utf8)) }
        bytes.append(Data(tag.utf8))
        return bytes
    }

    /// A minimal Windows program header: PE32+ (64-bit) or PE32.
    static func writeExe(_ url: URL, bits64: Bool) {
        var bytes = [UInt8](repeating: 0, count: 0x200)
        bytes[0] = 0x4D; bytes[1] = 0x5A; bytes[0x3C] = 0x40
        bytes.replaceSubrange(0x40..<0x44, with: [0x50, 0x45, 0, 0])
        bytes[0x40 + 24] = 0x0B; bytes[0x40 + 25] = bits64 ? 0x02 : 0x01  // 0x20B PE32+, 0x10B PE32
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        fm.createFile(atPath: url.path, contents: Data(bytes))
    }

    static func write(_ data: Data, _ url: URL) {
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url)
    }

    /// "Steam restarts for …" says which parts of Steam's settings changed, by name only: the cost of a switch between
    /// games can be counted from the log (claude/spielwechsel-035), and no value – a path with the user's name – goes in.
    static func restartNames() {
        let environment = Engine.launchEnvironment, retina = Engine.launchRetina, msync = Engine.msync
        defer { Engine.launchEnvironment = environment; Engine.launchRetina = retina; Engine.msync = msync }
        Engine.launchEnvironment = [:]
        Engine.launchRetina = false
        Engine.msync = true
        // Black Myth: Wukong on D3DMetal with MetalFX, after nothing.
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true)
              && Engine.launchChanges == ["D3DM_ENABLE_METALFX", D3DMetalPace.marker], "a D3DMetal game: its two variables, sorted")
        check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true) && Engine.launchChanges.isEmpty,
              "the same game again: nothing, no restart")
        // A DXMT game without AVX: D3DMetal's variables stay (they do nothing there), AVX goes.
        check(Engine.prepareLaunchEnvironment(avx: false, d3dMetal: false, upscaling: false)
              && Engine.launchChanges == ["ROSETTA_ADVERTISE_AVX"], "a DXMT game without AVX after it: only Rosetta's AVX")
        check(Engine.prepareLaunchEnvironment(avx: false, d3dMetal: false, upscaling: false,
                                              retina: true, environment: ["WINE_SIMULATE_WRITECOPY": "1"], msyncWanted: false)
              && Engine.launchChanges == ["WINE_SIMULATE_WRITECOPY", "retina", "msync"], "a profile's switch, Retina and msync: by name")
        check(Engine.prepareLaunchEnvironment(avx: false, d3dMetal: false, upscaling: false, retina: true,
                                              vulkan: .kosmicKrisp(URL(fileURLWithPath: "/Users/someone/kk")), msyncWanted: false)
              && Engine.launchChanges.contains("CX_LIBVULKAN") && Engine.launchChanges.contains("WINE_SIMULATE_WRITECOPY")
              && !Engine.launchChanges.contains { $0.contains("/") || $0.contains("someone") },
              "KosmicKrisp: the variables' names, never their paths")
        // A game with a cheat protection after a D3DMetal game: the frame limit's marker goes, and the line says so.
        _ = Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, retina: true, msyncWanted: false)
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, retina: true, msyncWanted: false,
                                              antiCheat: true) && Engine.launchChanges == [D3DMetalPace.marker],
              "a game with a cheat protection after it: the frame limit's marker goes, by name")

        check(Engine.changedParts(environment: ["A": "1", "B": "x"], to: ["B": "y", "C": "2"], retina: false, to: false, msync: true, to: true)
              == ["A", "B", "C"], "gone, changed, new: each once, sorted")
        check(Engine.changedParts(environment: [:], to: [:], retina: true, to: true, msync: false, to: false).isEmpty, "nothing changed: nothing")
        check(LibraryModel.restartParts(settings: ["D3DM_ENABLE_METALFX"], program: true, debug: true, frameLog: true)
              == ["D3DM_ENABLE_METALFX", "program", "debug", "framelog"], "the program, a closer look and the frame log after the settings")
        check(LibraryModel.restartReason(stuck: false, parts: ["D3DM_ENABLE_METALFX", "retina"])
              == ": the game's settings come with its environment (D3DM_ENABLE_METALFX, retina)", "the line names them")
        check(LibraryModel.restartReason(stuck: true, parts: ["program"])
              == ": it got stuck signing in, and the game's settings come with its environment (program)", "… after a stuck sign-in")
        check(LibraryModel.restartReason(stuck: true, parts: []) == ": it got stuck signing in" && LibraryModel.restartReason(stuck: false, parts: []).isEmpty,
              "without a change: as before")
    }

    /// The session goes by the library's content in the data folder, not by its version number (22.11.2026: the
    /// release in /Applications put its older library there and began a session with it; the test build, same
    /// number, kept that session and Steam waited 20 s for the network).
    static func libraryContent(_ work: URL) {
        let wine = URL(fileURLWithPath: "/nonexistent/bin/wine")
        let homeBefore = DockHider.home, bundledBefore = DockHider.bundled
        defer { DockHider.home = homeBefore; DockHider.bundled = bundledBefore }
        let data = work.appendingPathComponent("library-data", isDirectory: true)
        let ours = work.appendingPathComponent("library-ours/hide-steam-dock.dylib")
        let older = Data("the release's older library".utf8), newer = Data("this build's library with the network order".utf8)
        write(newer, ours)
        DockHider.home = data
        DockHider.bundled = ours
        let installed = data.appendingPathComponent(DockHider.name)

        // DockHider: another copy renames its own library over ours (as `install` does), or writes it in place.
        check(DockHider.path() == installed.path && (try? Data(contentsOf: installed)) == newer, "library put into the data folder")
        let ourFingerprint = DockHider.fingerprint()
        check(ourFingerprint == DockHider.hash(newer) && ourFingerprint?.count == 32, "its fingerprint: SHA-256 of the content")
        let foreign = data.appendingPathComponent(".other-copy")
        write(older, foreign)
        check(rename(foreign.path, installed.path) == 0, "(the other copy's library renamed over ours)")
        check(DockHider.path() == installed.path && (try? Data(contentsOf: installed)) == newer,
              "replaced by another Nightforge's copy: put back from this one's bundle before anything starts with it")
        check(DockHider.fingerprint() == ourFingerprint, "… and the fingerprint is this build's again")
        try? older.write(to: installed)
        _ = DockHider.path()
        check((try? Data(contentsOf: installed)) == newer, "written over in place by another copy: put back as well")
        try? fm.removeItem(at: installed)
        _ = DockHider.path()
        check((try? Data(contentsOf: installed)) == newer, "gone: put back")

        // The decision alone.
        let wanted = Engine.librarySessionValue(fingerprint: ourFingerprint)
        check(Engine.librarySessionEnds(noted: nil, wanted: wanted), "a session from before anything was noted ends")
        check(Engine.librarySessionEnds(noted: DockHider.sessionVersion, wanted: wanted),
              "a session noted with a version number (Nightforge up to 0.3.4, the release included) ends: same number, other code")
        check(Engine.librarySessionEnds(noted: Engine.librarySessionValue(fingerprint: DockHider.hash(older)), wanted: wanted),
              "a session begun with another library's content ends")
        check(!Engine.librarySessionEnds(noted: wanted, wanted: wanted), "a session begun with this library stays")
        check(Engine.librarySessionEnds(noted: Engine.librarySessionValue(fingerprint: nil), wanted: wanted),
              "a session begun without a library ends once there is one")
        check(UserDefaults(suiteName: TestDefaults.domain("library-int")).map { suite -> Bool in
            suite.set(wanted, forKey: "librarySession")
            return suite.integer(forKey: "librarySession") == 0
        } == true, "what's noted now reads as version 0 to Nightforge up to 0.3.4: the release ends this session too, and notes its own")

        // The whole step: the release began the session with its library and noted "2".
        let defaults = TestDefaults.suite("library-content")
        defaults.set(DockHider.sessionVersion, forKey: "librarySession")
        var ended = 0
        let running: () -> [(pid: pid_t, command: String)]? = { [(pid: 4242, command: #"c:\windows\system32\winedevice.exe"#)] }
        FakeProcesses.installEmpty()
        Engine.applyLibraryVersion(wine, defaults: defaults, session: { nil }) { _, _ in ended += 1 }
        check(ended == 0 && defaults.object(forKey: "librarySession") as? Int == DockHider.sessionVersion,
              "release's session without a process list: not ended, not noted")
        Engine.applyLibraryVersion(wine, defaults: defaults, session: running) { _, _ in ended += 1 }
        check(ended == 1 && defaults.string(forKey: "librarySession") == wanted, "release's session: ended, and this library noted")
        Engine.applyLibraryVersion(wine, defaults: defaults, session: running) { _, _ in ended += 1 }
        _ = DockHider.path()
        Engine.applyLibraryVersion(wine, defaults: defaults, session: running) { _, _ in ended += 1 }
        check(ended == 1, "… exactly once: the next starts keep the session")
        // Another copy put its library in, but began no session: it's put back, and the session (begun with ours) stays.
        write(older, foreign)
        _ = rename(foreign.path, installed.path)
        Engine.applyLibraryVersion(wine, defaults: defaults, session: running) { _, _ in ended += 1 }
        check(ended == 1 && (try? Data(contentsOf: installed)) == newer, "library replaced without a new session: put back, session stays")
        // This build's own library changes (a new build): the session ends once more.
        let nextBuild = work.appendingPathComponent("library-next-build/hide-steam-dock.dylib")
        write(older, nextBuild)
        DockHider.bundled = nextBuild
        Engine.applyLibraryVersion(wine, defaults: defaults, session: running) { _, _ in ended += 1 }
        check(ended == 2 && defaults.string(forKey: "librarySession") == Engine.librarySessionValue(fingerprint: DockHider.hash(older)),
              "new content in this build's bundle: the session ends once more")
        // Whether a game runs can't be told (no process list): nothing ends, nothing is noted. (A game the list shows
        // takes a process from inside the data folder, which a test can't fake; the guard is applyMsyncMode's.)
        defaults.set(DockHider.sessionVersion, forKey: "librarySession")
        FakeProcesses.installDown()
        Engine.applyLibraryVersion(wine, defaults: defaults, session: running) { _, _ in ended += 1 }
        check(ended == 2 && defaults.object(forKey: "librarySession") as? Int == DockHider.sessionVersion,
              "not when it can't be told whether a game runs")
        FakeProcesses.installEmpty()
        sessionMarker(wine, wanted: Engine.librarySessionValue(fingerprint: DockHider.fingerprint()))
    }

    /// S2 (audit 23.11.2026): another copy of Nightforge with the same settings begins a session with its own library
    /// and notes nothing (0.3.4) or something else. The session's own marker tells, whatever the note here says.
    static func sessionMarker(_ wine: URL, wanted: String) {
        let other = Engine.librarySessionValue(fingerprint: DockHider.hash(Data("another copy's library".utf8)))
        // The decision.
        check(!Engine.librarySessionEnds(noted: wanted, began: [wanted], wanted: wanted), "note and marker both this library: stays")
        check(!Engine.librarySessionEnds(noted: wanted, began: nil, wanted: wanted), "marker not readable: the note decides, as before")
        check(Engine.librarySessionEnds(noted: wanted, began: [""], wanted: wanted),
              "a session without a marker (0.3.4, or a build before it) ends, though the note here matches")
        check(Engine.librarySessionEnds(noted: wanted, began: [other], wanted: wanted), "a session marked with another library ends")
        check(Engine.librarySessionEnds(noted: wanted, began: [wanted, other], wanted: wanted), "two servers, one foreign: ends")
        check(Engine.librarySessionEnds(noted: other, began: [wanted], wanted: wanted), "the note still counts: a foreign note ends it too")

        // Only wineservers are read, and "" (no marker) is kept apart from "can't be read".
        let session: [(pid: pid_t, command: String)] = [(pid: 11, command: #"c:\windows\system32\winedevice.exe"#),
                                                         (pid: 12, command: "/x/engine/bin/wineserver"),
                                                         (pid: 13, command: "/x/engine/bin/wineserver -p")]
        var read: [pid_t] = []
        check(Engine.librarySessionMarkers(session) { read.append($0); return $0 == 12 ? "" : nil } == [""] && read == [12, 13],
              "the markers: wineservers only, one without a marker, one unreadable")
        check(Engine.librarySessionMarkers(session) { _ in nil } == nil, "none readable: nil")
        check(Engine.librarySessionMarkers([session[0]]) { _ in wanted } == nil, "no wineserver: nil")

        // The whole step: the note matches, but the release began the session without a marker while it ran beside.
        let defaults = TestDefaults.suite("library-marker")
        defaults.set(wanted, forKey: "librarySession")
        var reasons: [String] = []
        let running: () -> [(pid: pid_t, command: String)]? = { session }
        Engine.applyLibraryVersion(wine, defaults: defaults, session: running, markers: { _ in [wanted] }, others: { [] }) { reasons.append($1) }
        check(reasons.isEmpty, "this copy's session, marker and note: kept")
        Engine.applyLibraryVersion(wine, defaults: defaults, session: running, markers: { _ in nil }, others: { [] }) { reasons.append($1) }
        check(reasons.isEmpty, "marker unreadable, note matches: kept")
        Engine.applyLibraryVersion(wine, defaults: defaults, session: running, markers: { _ in [""] },
                                   others: { ["/Applications"] }) { reasons.append($1) }
        check(reasons == ["another hide-steam-dock.dylib, by the session's own marker (another Nightforge runs from /Applications)"]
              && defaults.string(forKey: "librarySession") == wanted,
              "the release's session without a marker: ended, said in wine.log with the other copy's place")
        Engine.applyLibraryVersion(wine, defaults: defaults, session: { [] }, markers: { _ in [""] }, others: { [] }) { reasons.append($1) }
        check(reasons.count == 1, "nothing runs: nothing to end, no marker asked for")

        // Every Wine start carries the marker, also without a library in the build.
        check(Engine.environment(wine: wine)[Engine.librarySessionMarker] == wanted, "environment: the marker is this library's")

        // The other copy's place, never a path with the user's name.
        check(Engine.copyPlace("/Applications/Nightforge.app", home: "/Users/someone") == "/Applications"
              && Engine.copyPlace("/Users/someone/Applications/Nightforge.app", home: "/Users/someone") == "~/Applications"
              && Engine.copyPlace("/Users/someone/dev/build/Nightforge.app", home: "/Users/someone") == "elsewhere"
              && Engine.copyPlace(nil) == "elsewhere", "the place of another copy: a name, no path")
    }

    /// What Steam's process starts with (Engine.steamLaunch), and where Steam goes with an engine held back (steamEngineStep).
    static func steamLaunchRule() {
        let wine = URL(fileURLWithPath: "/e/bin/wine"), loader = URL(fileURLWithPath: "/e/bin/wine-preloader")
        let session = ["WINEPREFIX": "/p", "WINEDEBUG": "-all", "WINEDLLOVERRIDES": "mscoree,mshtml=", "KEEP": "1"]
        let plain = Engine.steamLaunch(wine: wine, loader: wine, clientInstalled: true, arguments: ["-silent"], session: session,
                                       extraEnvironment: [:])
        check(plain.arguments == [Engine.steamExeWindowsPath] + Engine.startArguments(clientInstalled: true) + ["-silent"],
              "steam.exe, its own arguments, then the caller's: \(plain.arguments)")
        check(plain.environment["WINEDLLOVERRIDES"] == Engine.steamDLLOverrides && plain.environment["WINEDEBUG"] == Engine.wineDebug,
              "Steam's DLL overrides and WINEDEBUG over the session's")
        check(plain.environment["WINELOADER"] == nil && plain.environment["KEEP"] == "1" && plain.environment["WINEPREFIX"] == "/p",
              "wine itself loads: no WINELOADER; the session's environment stays")
        let other = Engine.steamLaunch(wine: wine, loader: loader, clientInstalled: false, arguments: [], session: session,
                                       extraEnvironment: ["WINEDEBUG": "+loaddll", "EXTRA": "x"])
        check(other.environment["WINELOADER"] == loader.path, "another loader is named")
        check(other.environment["WINEDEBUG"] == "+loaddll" && other.environment["EXTRA"] == "x", "the caller's environment over everything")
        check(other.arguments == [Engine.steamExeWindowsPath] + Engine.startArguments(clientInstalled: false), "no client yet: its arguments")
        let held = URL(fileURLWithPath: "/engines/held/bin/wine"), newer = URL(fileURLWithPath: "/engines/new/bin/wine")
        check(Engine.steamEngineStep(held: held, session: nil, gameRunning: true) == .held, "no session: the held engine")
        check(Engine.steamEngineStep(held: held, session: URL(fileURLWithPath: "/engines/held/bin/../bin/wine"), gameRunning: false) == .held,
              "a session on the held engine, by its standardized path: nothing ends")
        check(Engine.steamEngineStep(held: held, session: newer, gameRunning: true) == .session(newer), "a game in another engine's session: Steam joins it")
        check(Engine.steamEngineStep(held: held, session: newer, gameRunning: false) == .endSessionThenHeld(newer), "no game there: that session ends first")
    }

    /// The Mac's folders in a prefix. `users`: its Windows users' folder, "thomas" and the link "crossover" in it.
    static func macFolders(users: URL) {
        let prefix = users.deletingLastPathComponent().deletingLastPathComponent()
        let work = prefix.deletingLastPathComponent()
        // The user's Desktop is a folder, with winecx' link to the Mac's in it; Documents is a link itself.
        let mac = work.appendingPathComponent("mac", isDirectory: true), user = users.appendingPathComponent("thomas", isDirectory: true)
        for name in ["Desktop", "Documents"] {
            try? fm.createDirectory(at: mac.appendingPathComponent(name), withIntermediateDirectories: true)
            try? Data("the player's".utf8).write(to: mac.appendingPathComponent("\(name)/a file"))
        }
        let desktop = user.appendingPathComponent("Desktop"), macLink = desktop.appendingPathComponent("My Mac Desktop")
        try? fm.createDirectory(at: desktop, withIntermediateDirectories: true)
        try? fm.createSymbolicLink(atPath: macLink.path, withDestinationPath: mac.appendingPathComponent("Desktop").path)
        try? fm.createSymbolicLink(atPath: user.appendingPathComponent("Documents").path, withDestinationPath: mac.appendingPathComponent("Documents").path)
        try? Data("a shortcut".utf8).write(to: desktop.appendingPathComponent("Some Launcher.lnk"))
        // A user folder that is a link out of the prefix, and in it the same name: nothing of that is Wine's.
        let other = work.appendingPathComponent("other/Desktop", isDirectory: true)
        try? fm.createDirectory(at: other, withIntermediateDirectories: true)
        try? fm.createSymbolicLink(atPath: other.appendingPathComponent("My Mac Desktop").path, withDestinationPath: mac.appendingPathComponent("Desktop").path)
        try? fm.createSymbolicLink(at: users.appendingPathComponent("elsewhere"), withDestinationURL: other.deletingLastPathComponent())
        // And one with a file of its own by that name.
        let file = users.appendingPathComponent("Public/Desktop/My Mac Desktop")
        try? fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data("no link".utf8).write(to: file)
        func isLink(_ url: URL) -> Bool { (try? fm.destinationOfSymbolicLink(atPath: url.path)) != nil }
        check(isLink(macLink) && isLink(user.appendingPathComponent("Documents")), "both links are laid out")
        for round in ["once", "again"] {
            Engine.detachUserFolders(in: prefix)
            check(!isLink(macLink) && (try? fm.contentsOfDirectory(atPath: desktop.path)) == ["Some Launcher.lnk"],
                  "\(round): the link to the Mac's Desktop is gone, what else lies there stays")
            check(!isLink(user.appendingPathComponent("Documents"))
                  && (try? fm.contentsOfDirectory(atPath: user.appendingPathComponent("Documents").path)) == [], "\(round): Documents is a folder of the prefix")
            for name in ["Desktop", "Documents"] {
                check((try? String(contentsOf: mac.appendingPathComponent("\(name)/a file"), encoding: .utf8)) == "the player's",
                      "\(round): the Mac's own \(name) is as it was")
            }
            check(isLink(other.appendingPathComponent("My Mac Desktop")), "\(round): nothing is taken away through a link out of the prefix")
            check((try? String(contentsOf: file, encoding: .utf8)) == "no link", "\(round): a file by that name stays")
        }
    }

    static func main() {
        TestDefaults.useWorkFolder()
        folderNames()
        steamLaunchRule()
        let work = fm.temporaryDirectory.appendingPathComponent("elt-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: work) }

        // MARK: Which copy of each DLL a layer takes
        check(Engine.layerOverrides(.dxmt, d3dMetalEngine: false) == ["dxgi": "builtin", "d3d11": "builtin", "d3d10core": "builtin"],
              "Gcenx: DXMT is the builtin")
        check(Engine.layerOverrides(.dxvk, d3dMetalEngine: false).isEmpty, "Gcenx: DXVK is the default native")
        check(Engine.layerOverrides(.dxmt, d3dMetalEngine: true) == ["dxgi": "native", "d3d11": "native", "d3d10core": "native",
                                                                    "d3d12": "native", "d3d12core": "native"],
              "winecx: DXMT is the native in system32, and D3DMetal's d3d12 stays away from it")
        check(Engine.layerOverrides(.dxvk, d3dMetalEngine: true)["d3d11"] == "native", "winecx: DXVK is native (next to the game)")
        let metal = Engine.layerOverrides(.d3dmetal, d3dMetalEngine: true)
        check(["dxgi", "d3d11", "d3d12", "d3d12core"].allSatisfy { metal[$0] == "builtin" }, "D3DMetal takes the builtins")
        check(Engine.layerOverrides(.wined3d, d3dMetalEngine: true) == ["d3d9": "builtin"], "WineD3D unchanged")
        // It Takes Two, 10.11.2026: PhysX 3 → the PhysX System Software's update loader → nvapi64 → null.
        for layer in [GraphicsLayer.d3dmetal, .dxmt, .dxvk, .wined3d] {
            let plain = Engine.gameDllOverrides(layer, profile: nil, d3dMetalEngine: true)
            check(plain["physxupdateloader64"] == "" && plain["physxupdateloader"] == "", "PhysX's update loader is off on \(layer)")
        }
        let profile = { (json: String) in try? JSONDecoder().decode(GameProfile.self, from: Data(json.utf8)) }
        let recall = profile(#"{"graphics": "dxmt", "dllOverrides": {"nvapi64": "", "nvngx": ""}}"#)
        let ow = Engine.gameDllOverrides(.dxmt, profile: recall, d3dMetalEngine: true)
        check(ow["nvapi64"] == "" && ow["nvngx"] == "" && ow["d3d11"] == "native" && ow["physxupdateloader64"] == "",
              "a profile's overrides stay, beside the layer's and the loader's")
        let wants = profile(#"{"dllOverrides": {"physxupdateloader64": "native", "d3d11": "builtin"}}"#)
        let w = Engine.gameDllOverrides(.dxvk, profile: wants, d3dMetalEngine: true)
        check(w["physxupdateloader64"] == "native", "a profile that wants the loader gets it")
        check(w["d3d11"] == "native", "the layer's Direct3D copies win over a profile's")
        check(Engine.defaultLoadOrder("dxgi", d3dMetalEngine: true) == "builtin"
              && Engine.defaultLoadOrder("d3d9", d3dMetalEngine: true) == "native,builtin",
              "winecx: programs without a choice (Steam's browser) don't get DXMT")
        check(Engine.defaultLoadOrder("dxgi", d3dMetalEngine: false) == "native,builtin", "Gcenx: DXVK stays the default")
        check(GraphicsLayer.d3dmetal.upscales, "D3DMetal upscales with MetalFX (a game's DLSS)")

        // MARK: Builtin marker
        let marked = work.appendingPathComponent("marked.dll")
        try? fm.createDirectory(at: work, withIntermediateDirectories: true)
        try? Engine.writeAsNative(dll("dxmt", builtin: true), to: marked)
        let written = (try? Data(contentsOf: marked)) ?? Data()
        check(written.count == dll("dxmt", builtin: true).count && written.subdata(in: 0x40..<0x50) == Data(count: 16),
              "the builtin marker is cleared")
        check(written.suffix(4) == Data("dxmt".utf8), "the rest of the DLL is kept")
        let plain = work.appendingPathComponent("plain.dll")
        try? Engine.writeAsNative(dll("dxvk"), to: plain)
        check((try? Data(contentsOf: plain)) == dll("dxvk"), "a native DLL is copied as it is")

        // MARK: DXMT natives in the prefix
        let graphics = work.appendingPathComponent("graphics/v0.80", isDirectory: true)
        for name in ["dxgi", "d3d11", "d3d10core", "winemetal", "nvapi64"] {
            write(dll("64-\(name)", builtin: true), graphics.appendingPathComponent("x86_64-windows/\(name).dll"))
        }
        for name in ["dxgi", "d3d11", "winemetal"] {
            write(dll("32-\(name)", builtin: true), graphics.appendingPathComponent("i386-windows/\(name).dll"))
        }
        let windows = work.appendingPathComponent("prefix/drive_c/windows", isDirectory: true)
        for folder in ["system32", "syswow64"] {
            try? fm.createDirectory(at: windows.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        try? Engine.installDXMTNatives(work.appendingPathComponent("graphics"), windows: windows)
        let d3d11 = (try? Data(contentsOf: windows.appendingPathComponent("system32/d3d11.dll"))) ?? Data()
        check(d3d11.suffix(8) == Data("64-d3d11".utf8),
              "64-bit DXMT goes to system32")
        check(d3d11.count > 0x50 && d3d11.subdata(in: 0x40..<0x50) == Data(count: 16), "…as a native")
        check(fm.fileExists(atPath: windows.appendingPathComponent("syswow64/dxgi.dll").path), "32-bit DXMT goes to syswow64")
        check(!fm.fileExists(atPath: windows.appendingPathComponent("system32/winemetal.dll").path),
              "winemetal stays a builtin in the engine")

        let engineLib = work.appendingPathComponent("wcx/Libraries/Wine/lib/wine/x86_64-windows", isDirectory: true)
        write(dll("wine's d3d12", builtin: true), engineLib.appendingPathComponent("d3d12.dll.wine"))
        try? Engine.installWineD3D12Natives(wine: work.appendingPathComponent("wcx/Libraries/Wine/bin/wine"), windows: windows)
        let wineD3D12 = (try? Data(contentsOf: windows.appendingPathComponent("system32/d3d12.dll"))) ?? Data()
        check(wineD3D12.suffix(12) == Data("wine's d3d12".utf8) && wineD3D12.subdata(in: 0x40..<0x50) == Data(count: 16),
              "Wine's own d3d12 waits in system32 as a native for games on DXMT and DXVK")

        // MARK: DXVK next to the game
        let dxvk = work.appendingPathComponent("dxvk/dxvk-1.10.3", isDirectory: true)
        for arch in ["x64", "x32"] {
            for name in Engine.dxvkGameLibraries + ["d3d9.dll"] { write(dll("\(arch)-\(name)"), dxvk.appendingPathComponent("\(arch)/\(name)")) }
        }
        let game = work.appendingPathComponent("common/Game", isDirectory: true)
        writeExe(game.appendingPathComponent("Game.exe"), bits64: true)
        writeExe(game.appendingPathComponent("Old/Launcher.exe"), bits64: false)
        write(dll("the game's own"), game.appendingPathComponent("Old/dxgi.dll"))
        check(Engine.isPE32Plus(game.appendingPathComponent("Game.exe")) == true, "a 64-bit program is recognised")
        check(Engine.isPE32Plus(game.appendingPathComponent("Old/Launcher.exe")) == false, "a 32-bit program is recognised")
        Engine.placeDXVK(true, dxvkDir: work.appendingPathComponent("dxvk"), installDir: game)
        check((try? Data(contentsOf: game.appendingPathComponent("d3d11.dll"))) == dll("x64-d3d11.dll"), "64-bit DXVK next to the 64-bit program")
        check((try? Data(contentsOf: game.appendingPathComponent("Old/d3d11.dll"))) == dll("x32-d3d11.dll"), "32-bit DXVK next to the 32-bit one")
        check((try? Data(contentsOf: game.appendingPathComponent("Old/dxgi.dll"))) == dll("the game's own"), "a DLL the game ships stays")
        check(!fm.fileExists(atPath: game.appendingPathComponent("d3d9.dll").path), "d3d9 stays in system32")
        Engine.placeDXVK(false, dxvkDir: work.appendingPathComponent("dxvk"), installDir: game)
        check(!fm.fileExists(atPath: game.appendingPathComponent("d3d11.dll").path)
              && !fm.fileExists(atPath: game.appendingPathComponent("Old/d3d11.dll").path), "another layer takes DXVK away again")
        check((try? Data(contentsOf: game.appendingPathComponent("Old/dxgi.dll"))) == dll("the game's own"), "…but not the game's own DLL")

        writeExe(game.appendingPathComponent("b1/Binaries/Win64/b1-Win64-Shipping.exe"), bits64: true)
        check(Engine.executables(in: game).contains("b1-Win64-Shipping.exe"), "Unreal's program four levels down is found")
        try? fm.removeItem(at: game.appendingPathComponent("b1"))

        // MARK: Engine trees
        let winecx = work.appendingPathComponent("winecx/4.7.3", isDirectory: true)
        let wine = winecx.appendingPathComponent("Libraries/Wine/bin/wine")
        write(Data("#!/bin/sh\n".utf8), wine)
        _ = try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: wine.path)
        check(Engine.wineBinary(in: winecx) == wine, "winecx's Libraries/Wine tree is found")
        check(!Engine.isGPTKCapable(wine: wine), "no version file: not D3DMetal-capable")
        let plist = try? PropertyListSerialization.data(fromPropertyList: ["gptkCapable": true], format: .xml, options: 0)
        write(plist ?? Data(), winecx.appendingPathComponent("Libraries/WhiskyWineVersion.plist"))
        check(Engine.isGPTKCapable(wine: wine), "gptkCapable in the version file")
        check(!Engine.isD3DMetalDeployed(wine: wine), "no D3DMetal before installing it")

        // MARK: D3DMetal
        let fake = work.appendingPathComponent("fake-gptk/lib", isDirectory: true)
        write(Data("not apple".utf8), fake.appendingPathComponent("external/libd3dshared.dylib"))
        try? fm.createDirectory(at: fake.appendingPathComponent("external/D3DMetal.framework"), withIntermediateDirectories: true)
        write(dll("apple d3d12", builtin: true), fake.appendingPathComponent("wine/x86_64-windows/d3d12.dll"))
        check(Engine.d3dMetalPayloadRoot(in: work.appendingPathComponent("fake-gptk")) == fake.standardizedFileURL
              || Engine.d3dMetalPayloadRoot(in: work.appendingPathComponent("fake-gptk"))?.resolvingSymlinksInPath() == fake.resolvingSymlinksInPath(),
              "the payload is found inside its download")
        check((try? Engine.installD3DMetal(work.appendingPathComponent("fake-gptk"), into: wine)) == nil,
              "a payload Apple didn't sign is refused")
        check(!Engine.isD3DMetalDeployed(wine: wine), "…and nothing of it installed")
        if let real = CommandLine.arguments.dropFirst().first {
            let lib = winecx.appendingPathComponent("Libraries/Wine/lib/wine", isDirectory: true)
            write(dll("wine's d3d12", builtin: true), lib.appendingPathComponent("x86_64-windows/d3d12.dll"))
            try? fm.createDirectory(at: lib.appendingPathComponent("x86_64-unix"), withIntermediateDirectories: true)
            do {
                try Engine.installD3DMetal(URL(fileURLWithPath: real), into: wine)
                check(Engine.isD3DMetalDeployed(wine: wine), "Apple's D3DMetal is installed")
                if fm.fileExists(atPath: lib.appendingPathComponent("x86_64-windows/nvngx-on-metalfx.dll").path) {
                    check(fm.contentsEqual(atPath: lib.appendingPathComponent("x86_64-windows/nvngx.dll").path,
                                           andPath: lib.appendingPathComponent("x86_64-windows/nvngx-on-metalfx.dll").path)
                          && (try? fm.destinationOfSymbolicLink(atPath: lib.appendingPathComponent("x86_64-unix/nvngx.so").path)) != nil,
                          "DLSS → MetalFX under NVIDIA's name, as Apple's readme says")
                }
                check((try? fm.destinationOfSymbolicLink(atPath: lib.appendingPathComponent("x86_64-unix/dxgi.so").path))
                      == "../../external/libd3dshared.dylib", "unix bridges link to libd3dshared")
                check((try? Data(contentsOf: lib.appendingPathComponent("x86_64-windows/d3d12.dll.wine"))) == dll("wine's d3d12", builtin: true),
                      "Wine's own d3d12 is kept")
                try Engine.installD3DMetal(URL(fileURLWithPath: real), into: wine)
                check((try? Data(contentsOf: lib.appendingPathComponent("x86_64-windows/d3d12.dll.wine"))) == dll("wine's d3d12", builtin: true),
                      "installing again keeps Wine's original, not Apple's copy")
            } catch {
                check(false, "the real payload installs (\(error))")
            }
        }

        // MARK: Gamepad package
        let pad = work.appendingPathComponent("gamepad/nightforge-gamepad-winecx-4.7.3-1", isDirectory: true)
        write(Data("sdl winebus".utf8), pad.appendingPathComponent("x86_64-unix/winebus.so"))
        write(Data("sdl2".utf8), pad.appendingPathComponent("lib/libSDL2-2.0.0.dylib"))
        let unixDir = winecx.appendingPathComponent("Libraries/Wine/lib/wine/x86_64-unix", isDirectory: true)
        write(Data("plain winebus".utf8), unixDir.appendingPathComponent("winebus.so"))
        try? Engine.installGamepad(work.appendingPathComponent("gamepad"), into: wine)
        check((try? String(contentsOf: unixDir.appendingPathComponent("winebus.so"), encoding: .utf8)) == "sdl winebus",
              "winebus.so with SDL goes into the engine")
        check((try? String(contentsOf: unixDir.appendingPathComponent("winebus.so.engine"), encoding: .utf8)) == "plain winebus",
              "the engine's own is kept")
        check(fm.fileExists(atPath: winecx.appendingPathComponent("Libraries/Wine/lib/libSDL2-2.0.0.dylib").path),
              "SDL2 sits in the engine's lib, where winebus.so's rpath looks")
        try? Engine.installGamepad(work.appendingPathComponent("gamepad"), into: wine)
        check((try? String(contentsOf: unixDir.appendingPathComponent("winebus.so.engine"), encoding: .utf8)) == "plain winebus",
              "installing again keeps the engine's original")

        // MARK: Engine fix package (.github/workflows/enginefix.yml)
        func text(_ name: String) -> String? { try? String(contentsOf: unixDir.appendingPathComponent(name), encoding: .utf8) }
        func sha256(_ text: String) -> String {
            let file = work.appendingPathComponent("hash-\(UUID().uuidString)")
            write(Data(text.utf8), file)
            defer { try? fm.removeItem(at: file) }
            return (try? ComponentStore.sha256(of: file)) ?? ""
        }
        write(Data("winecx ntdll".utf8), unixDir.appendingPathComponent("ntdll.so"))
        write(Data("winecx coreaudio".utf8), unixDir.appendingPathComponent("winecoreaudio.so"))
        let fixRoot = work.appendingPathComponent("enginefix", isDirectory: true)
        let fix = fixRoot.appendingPathComponent("nightforge-enginefix-winecx-4.7.3-1", isDirectory: true)
        write(Data("fixed ntdll".utf8), fix.appendingPathComponent("x86_64-unix/ntdll.so"))
        write(Data("downmix coreaudio".utf8), fix.appendingPathComponent("x86_64-unix/winecoreaudio.so"))
        write(Data("\(sha256("winecx ntdll"))  ntdll.so\n\(sha256("winecx coreaudio")) *winecoreaudio.so\n\(sha256("x"))  ../../evil.so\n".utf8),
              fix.appendingPathComponent("originals.sha256"))
        check(Engine.engineFixPackage(in: fixRoot)?.lastPathComponent == fix.lastPathComponent, "the package folder is found in the download")
        check(Engine.engineFixOriginals(in: fix) == ["ntdll.so": sha256("winecx ntdll"), "winecoreaudio.so": sha256("winecx coreaudio")],
              "originals.sha256 as shasum writes it; names outside the engine fix's files don't count")
        check((try? Engine.installEngineFix(fixRoot, into: wine)) == true, "the fix fits the runtime it was built for")
        check(text("ntdll.so") == "fixed ntdll" && text("winecoreaudio.so") == "downmix coreaudio", "both modules go into the engine")
        check(text("ntdll.so.engine") == "winecx ntdll" && text("winecoreaudio.so.engine") == "winecx coreaudio", "the engine's own are kept")
        check(!fm.fileExists(atPath: unixDir.appendingPathComponent("../../evil.so").standardizedFileURL.path), "nothing outside goes anywhere")
        check((try? Engine.installEngineFix(fixRoot, into: wine)) == true && text("ntdll.so.engine") == "winecx ntdll",
              "installing again checks the kept original, and keeps it")
        // The graphics package of the Gcenx engine brings an msync pair, which winecx doesn't take:
        // its msync step mustn't count the engine fix's *.engine copies as its own.
        let graphicsWithMsync = work.appendingPathComponent("graphics-msync/v0.80", isDirectory: true)
        write(Data("gcenx ntdll".utf8), graphicsWithMsync.appendingPathComponent("msync/x86_64-unix/ntdll.so"))
        write(Data("gcenx wineserver".utf8), graphicsWithMsync.appendingPathComponent("msync/bin/wineserver"))
        write(dll("winemetal", builtin: true), graphicsWithMsync.appendingPathComponent("x86_64-windows/winemetal.dll"))
        try? Engine.installGraphics(work.appendingPathComponent("graphics-msync"), into: wine, matchesEngine: false, nativeInPrefix: true)
        check(text("ntdll.so") == "fixed ntdll", "winecx's graphics install leaves the engine fix's ntdll.so in place")
        check((try? Engine.installEngineFix(nil, into: wine)) == false, "without a package…")
        check(text("ntdll.so") == "winecx ntdll" && text("winecoreaudio.so") == "winecx coreaudio", "…the engine's own come back")
        // Another runtime's files: a fix built for 4.7.3 mustn't go over them.
        write(Data("other ntdll".utf8), unixDir.appendingPathComponent("ntdll.so"))
        try? fm.removeItem(at: unixDir.appendingPathComponent("ntdll.so.engine"))
        check((try? Engine.installEngineFix(fixRoot, into: wine)) == false, "files other than the ones it was built against: not in")
        check(text("ntdll.so") == "other ntdll" && text("winecoreaudio.so") == "winecx coreaudio", "both stay the engine's own")
        write(Data("winecx ntdll".utf8), unixDir.appendingPathComponent("ntdll.so"))
        // A later package with ntdll.so alone: the downmix it no longer has goes back to the engine's own.
        check((try? Engine.installEngineFix(fixRoot, into: wine)) == true, "in again")
        write(Data("\(sha256("winecx ntdll"))  ntdll.so\n".utf8), fix.appendingPathComponent("originals.sha256"))
        try? fm.removeItem(at: fix.appendingPathComponent("x86_64-unix/winecoreaudio.so"))
        check((try? Engine.installEngineFix(fixRoot, into: wine)) == true, "a package with ntdll.so alone")
        check(text("ntdll.so") == "fixed ntdll" && text("winecoreaudio.so") == "winecx coreaudio", "only what it carries stays replaced")
        write(Data("not a hash list".utf8), fix.appendingPathComponent("originals.sha256"))
        check((try? Engine.installEngineFix(fixRoot, into: wine)) == false && text("ntdll.so") == "winecx ntdll",
              "a package that names no originals changes nothing but taking the fix out")

        // MARK: Engine test switches (docs/TODO.md › Engine-Tests)
        check(Engine.msync && Engine.environment(wine: wine)["WINEMSYNC"] == "1", "msync is on unless an engine test turns it off")
        check(!Engine.steamConfigSignature.contains("nomsync"), "…and Steam's settings don't mention it then")
        check(Engine.msyncSessionEnds(wanted: false, session: nil) && Engine.msyncSessionEnds(wanted: true, session: false)
              && !Engine.msyncSessionEnds(wanted: true, session: nil) && !Engine.msyncSessionEnds(wanted: false, session: false),
              "a session started with msync the other way ends; one from before the switch had it")
        // Starting Steam from the window's side takes seconds (ps, an engine held back, the helper app; extra review,
        // 3.11.): nothing outside Engine calls the synchronous startSteam – the callers on the main actor wait for the
        // off-main one – and the window variant is awaited.
        let sources = URL(fileURLWithPath: "Sources/Nightforge", isDirectory: true)
        var startLines = 0
        for file in ((try? FileManager.default.contentsOfDirectory(at: sources, includingPropertiesForKeys: nil)) ?? [])
        where file.pathExtension == "swift" && file.lastPathComponent != "Engine.swift" {
            for (number, line) in ((try? String(contentsOf: file, encoding: .utf8)) ?? "").components(separatedBy: "\n").enumerated() {
                if line.contains("Engine.startSteam(") {
                    check(false, "\(file.lastPathComponent):\(number + 1) starts Steam synchronously: Engine.startSteamOffMain")
                }
                if line.contains("Engine.showSteamWindow(") || line.contains("Engine.startSteamOffMain(") {
                    startLines += 1
                    check(line.contains("await"), "\(file.lastPathComponent):\(number + 1) doesn't wait for the off-main start")
                }
            }
        }
        check(startLines >= 5, "the callers of the off-main start were found: \(startLines)")
        // Steam's last start is written off the main thread and read on it (review N12): never half of one value.
        let engines = (0..<4).map { URL(fileURLWithPath: "/engine/\($0)/bin/wine") }
        let torn = LockedValue(0)
        DispatchQueue.concurrentPerform(iterations: 4000) { index in
            let which = index % 4
            Engine.lastSteamStart = (engines[which], Date(timeIntervalSince1970: Double(which)))
            if let start = Engine.lastSteamStart, engines.firstIndex(of: start.wine).map(Double.init) != start.at.timeIntervalSince1970 {
                torn.withLock { $0 += 1 }
            }
        }
        check(torn.withLock { $0 } == 0 && Engine.lastSteamStart != nil, "lastSteamStart under concurrent writes: always one start's engine and time")
        Engine.lastSteamStart = nil
        // No process list (review N7): whether a session runs is not known – none is ended, and the switch isn't
        // noted as if one had been; with a list that says "none", it is noted.
        let msyncSession = TestDefaults.suite("msync-session")
        msyncSession.set(false, forKey: "msyncSession")
        FakeProcesses.installDown()
        Engine.applyMsyncMode(URL(fileURLWithPath: "/nonexistent/bin/wine"), defaults: msyncSession)
        check(msyncSession.object(forKey: "msyncSession") as? Bool == false, "msync switch without a process list: not noted, the next start looks again")
        FakeProcesses.installEmpty()
        Engine.applyMsyncMode(URL(fileURLWithPath: "/nonexistent/bin/wine"), defaults: msyncSession)
        check(msyncSession.object(forKey: "msyncSession") as? Bool == true, "… with a list that shows no process: noted")
        // The same for a session begun with an older hide-steam-dock.dylib (network order, 22.11.2026): its device
        // host keeps the old library until the session ends, so a new version restarts Steam and ends the session.
        let librarySession = TestDefaults.suite("library-session")
        FakeProcesses.installDown()
        Engine.applyLibraryVersion(URL(fileURLWithPath: "/nonexistent/bin/wine"), defaults: librarySession)
        check(librarySession.object(forKey: "librarySession") == nil, "library version without a process list: not noted, the next start looks again")
        FakeProcesses.installEmpty()
        Engine.applyLibraryVersion(URL(fileURLWithPath: "/nonexistent/bin/wine"), defaults: librarySession)
        check(librarySession.string(forKey: "librarySession") == Engine.librarySessionValue(fingerprint: DockHider.fingerprint())
              && DockHider.sessionVersion >= 1, "… with a list that shows no process: noted")
        libraryContent(work)
        restartNames()
        // Every Steam start that brings its own session settings – also the one woken for Play (F5) – takes all three:
        // a session begun with another msync or an older library is noted as fresh only after it.
        let wokenSession = TestDefaults.suite("woken-session")
        wokenSession.set(false, forKey: "msyncSession")
        let msyncBefore = Engine.msync
        Engine.msync = true
        Engine.applySessionSettings(URL(fileURLWithPath: "/nonexistent/bin/wine"), defaults: wokenSession)
        check(wokenSession.object(forKey: "msyncSession") as? Bool == true
              && wokenSession.string(forKey: "librarySession") == Engine.librarySessionValue(fingerprint: DockHider.fingerprint()),
              "session settings for a Steam start: msync and the library version together")
        Engine.msync = msyncBefore
        check(Engine.steamConfigSignature.hasPrefix("\(Engine.steamConfigVersion)-lib\(DockHider.sessionVersion)-"),
              "a new library version changes Steam's signature: Steam restarts, and with it the session")
        check(Engine.steamShutdownScript.contains(#"MSYNC="${7:-1}""#) && Engine.steamShutdownScript.contains(#"WINEMSYNC="$MSYNC""#),
              "the quit script's Wine agrees with the session (msync on when it isn't told)")
        check(GameLog.extraChannels("+loaddll,+timestamp,warn+msync") == "+loaddll,+timestamp,warn+msync"
              && GameLog.extraChannels("+loaddll; rm -rf ~") == nil && GameLog.extraChannels("") == nil,
              "extra Wine debug channels: channel lists only")
        check(GameLog.wineDebug == "-all,err+module,err+mscoree", "Wine stays quiet without an engine test")

        // MARK: The Rosetta library, off for one game: "off" and no other value, least of all a path.
        check(GameEnvironment.sanitized(["CX_APPLEGPTK_LIBD3DSHARED_PATH": "off"]).count == 1, "the Rosetta library can be switched off")
        check(GameEnvironment.sanitized(["CX_APPLEGPTK_LIBD3DSHARED_PATH": "libevil.dylib"]).isEmpty, "winecx loads what it names: nothing else gets through")
        check(GameEnvironment.sanitized(["CX_APPLEGPTK_LIBD3DSHARED_PATH": "/tmp/evil.dylib"]).isEmpty, "no path")

        // MARK: A game's Wine switches (GameEnvironment: profile "environment", test switch gameEnvironment.<key>)
        check(GameEnvironment.sanitized(["WINE_SIMULATE_WRITECOPY": "1", "DYLD_INSERT_LIBRARIES": "/tmp/x.dylib",
                                         "CX_ACTIVE_GRAPHICS_BACKEND": "../dxmt", "CX_HACK_FILESYSTEM_TYPE": "1 2",
                                         "CX_GRAPHICS_BACKEND": ""]) == ["WINE_SIMULATE_WRITECOPY": "1"],
              "only the allowed names, with plain short values")
        let withSwitches = try? JSONDecoder().decode(GameProfile.self, from: Data(
            #"{"environment": {"WINE_SIMULATE_WRITECOPY": "1", "DYLD_INSERT_LIBRARIES": "/x", "CX_ACTIVE_GRAPHICS_BACKEND": "dxmt"}}"#.utf8))
        check(withSwitches?.environment == ["WINE_SIMULATE_WRITECOPY": "1", "CX_ACTIVE_GRAPHICS_BACKEND": "dxmt"],
              "a profile's environment, without what isn't allowed")
        let onlyBad = try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"environment": {"DYLD_INSERT_LIBRARIES": "/x"}}"#.utf8))
        check(onlyBad != nil && onlyBad?.environment == nil, "nothing allowed: no environment, and the profile still reads")
        do {
            let test = TestDefaults.suite("game-environment")
            let overwatch = GameID.steam(2357570)
            check(GameEnvironment.wanted(for: overwatch, profile: withSwitches, defaults: test)
                  == ["WINE_SIMULATE_WRITECOPY": "1", "CX_ACTIVE_GRAPHICS_BACKEND": "dxmt"], "without a test switch: the profile's")
            test.set(["WINE_SIMULATE_WRITECOPY": "0", "CX_HACK_FILESYSTEM_TYPE": NSNumber(value: 1), "DYLD_FRAMEWORK_PATH": "/x"],
                     forKey: GameEnvironment.testKey(overwatch))
            check(GameEnvironment.testKey(overwatch) == "gameEnvironment.steam.2357570", "the test switch is keyed by the game")
            check(GameEnvironment.wanted(for: overwatch, profile: withSwitches, defaults: test)
                  == ["WINE_SIMULATE_WRITECOPY": "0", "CX_HACK_FILESYSTEM_TYPE": "1", "CX_ACTIVE_GRAPHICS_BACKEND": "dxmt"],
                  "the test switch wins over the profile, numbers as `defaults` writes them count, the rest stays out")
            check(GameEnvironment.wanted(for: .steam(550), profile: nil, defaults: test).isEmpty, "another game gets none of it")
            // What a game's files ask for (God of War Ragnarök leaves Sony's runtime out where Steam says it's on a Deck).
            var sony = GameAnalysis()
            sony.fileNames = ["gowr.exe", "pspcsdkruntimeinstaller.msi"]
            let ragnarok = GameID.steam(2322010), asked = GameEnvironment.byFiles(sony)
            check(asked == ["SteamDeck": "1", "WINE": "1"], "a game with Sony's SDK hears the answer it has for a Steam Deck and for Wine")
            check(asked.keys.allSatisfy { GameEnvironment.allowed[$0] == nil } && GameEnvironment.sanitized(asked).isEmpty,
                  "names no profile and no test switch can put into Steam's environment")
            check(GameEnvironment.wanted(for: ragnarok, profile: nil, defaults: test).isEmpty, "Steam's environment has nothing of it")
            check(GameEnvironment.wanted(for: ragnarok, profile: nil, byFiles: asked, defaults: test) == asked, "a store game's own start hands them over")
            check(GameEnvironment.wanted(for: overwatch, profile: withSwitches, byFiles: asked, defaults: test)["CX_ACTIVE_GRAPHICS_BACKEND"] == "dxmt",
                  "beside its profile's switches")
            sony.antiCheat = ["nProtect GameGuard"]
            check(GameEnvironment.byFiles(sony).isEmpty && GameEnvironment.byFiles(GameAnalysis()).isEmpty && GameEnvironment.byFiles(nil).isEmpty,
                  "not beside an anti-cheat, and no other game")
            // D3DMetal's card for a test with DLSS (Control): an NVIDIA one by its hex ids.
            test.set(["D3DM_VENDOR_ID": "0x10de", "D3DM_DEVICE_ID": "0x2684", "D3DM_SUPPORT_DXR": NSNumber(value: 1)],
                     forKey: GameEnvironment.testKey(.epic("calluna")))
            let nvidia = GameEnvironment.wanted(for: .epic("calluna"), profile: nil, defaults: test)
            check(nvidia == ["D3DM_VENDOR_ID": "0x10de", "D3DM_DEVICE_ID": "0x2684", "D3DM_SUPPORT_DXR": "1"]
                  && GameLog.d3dMetalStart("Control", environment: nvidia, retina: false).contains("D3DM_VENDOR_ID=1 D3DM_DEVICE_ID=1 D3DM_SUPPORT_DXR=1"),
                  "D3DMetal's card and ray tracing can be set for a game, and its start line says so")
        }
        // MARK: The prefix's registry: nothing in HKCU\Environment any more (Wine never hands it to games)
        let registry = Engine.prefixRegistry
        check(Engine.formerRegistryEnvironment.allSatisfy { registry.contains("\"\($0)\"=-") },
              "the values earlier versions wrote there are taken away")
        check(!registry.contains("=\"") && registry.contains("[HKEY_LOCAL_MACHINE\\System\\CurrentControlSet\\Services\\winebus]"),
              "nothing is set in the user environment; the controller setting stays")
        // DXVK_STATE_CACHE_PATH came after the registry was given up (30.11.2026): no version wrote it there.
        check(Set(Engine.gameEnvironment.keys).subtracting(["DXVK_STATE_CACHE_PATH"]).isSubset(of: Set(Engine.formerRegistryEnvironment)),
              "every game setting earlier versions could have left there is on the list")
        check(Set(Engine.gameEnvironment.keys).isSubset(of: Set(Engine.steamEnvironment.keys)),
              "and each of them comes with Steam's own environment")

        // MARK: Direct3D 9 on DXVK through the Vulkan loader (engine test switch vulkanLoader, off)
        do {
            let switches = TestDefaults.suite("vulkan-loader")
            let loader = work.appendingPathComponent("loader/libvulkan.1.dylib")
            write(Data("loader".utf8), loader)
            check(Engine.vulkanLoader(for: wine, defaults: switches) == nil, "off unless an engine test turns it on")
            switches.set(loader.path, forKey: "vulkanLoader")
            check(Engine.vulkanLoader(for: wine, defaults: switches)?.path == loader.path, "a loader named by its path")
            let plain = work.appendingPathComponent("plain/bin/wine")
            write(Data("#!/bin/sh\n".utf8), plain)
            check(Engine.vulkanLoader(for: plain, defaults: switches) == nil, "only for winecx: the Gcenx engine has a loader of its own")
            let env = Engine.vulkanLoaderEnvironment(layer: .dxvk, d3d9: true, wine: wine, defaults: switches)
            let bundle = winecx.appendingPathComponent("Libraries/Wine/Nightforge Game.app/Contents/Resources/vulkan").path
            check(env == ["CX_LIBVULKAN": loader.path, "CX_ACTIVE_GRAPHICS_BACKEND": "wined3d",
                          "VK_DRIVER_FILES": bundle + "/icd.d/MoltenVK_icd.json", "VK_ADD_IMPLICIT_LAYER_PATH": bundle + "/implicit_layer.d"],
                  "Direct3D 9 on DXVK: the loader, wined3d for CW Hack 25909, MoltenVK and the layer from the game bundle")
            check(Engine.vulkanLoaderEnvironment(layer: .dxvk, d3d9: false, wine: wine, defaults: switches).isEmpty
                  && Engine.vulkanLoaderEnvironment(layer: .dxmt, d3d9: true, wine: wine, defaults: switches).isEmpty,
                  "Direct3D 11 on DXVK (OxyRail draws without) and other layers: nothing")
            // A direct start (Epic, GOG) goes by the start's analysis: the game's files are read once, by insight.
            let source = work.appendingPathComponent("direct/Source Game", isDirectory: true)
            writeExe(source.appendingPathComponent("game.exe"), bits64: false)
            write(Data(), source.appendingPathComponent("bin/shaderapidx9.dll"))
            check(GameAnalysis.analyze(installDir: source, launchExecutable: "game.exe").usesD3D9,
                  "the test game's files say Direct3D 9 (a Source game's renderer in bin/)")
            func direct(_ folder: URL, usesD3D9: Bool) -> [String: String] {
                let game = Game(gameID: .gog("1"), name: "Source Game", bottle: Engine.bottle, steamRoot: Engine.steamRoot,
                                steamExeWindowsPath: "", installDir: folder, sizeOnDisk: 0)
                return Launcher.directEnvironment(game, layer: .dxvk, usesD3D9: usesD3D9, runner: wine, options: GameOptions(),
                                                  profile: nil, environment: [:])
            }
            UserDefaults.standard.set(loader.path, forKey: "vulkanLoader")
            check(direct(source, usesD3D9: false)["CX_LIBVULKAN"] == nil,
                  "the start's analysis says no: no loader, though a second look at the files would say Direct3D 9")
            check(direct(work.appendingPathComponent("direct/not there"), usesD3D9: true)["CX_LIBVULKAN"] == loader.path,
                  "the start's analysis says yes: the loader, with no game folder there to read")
            // AVX is the session's (docs/ENTWURF-AVX.md): Nightforge's own Wine starts carry it, so that one of them coming
            // first doesn't begin a session whose games are told there is none; a game's own start says it for itself.
            let avx = "ROSETTA_ADVERTISE_AVX", kept = Engine.launchEnvironment
            Engine.launchEnvironment = [:]
            check(Engine.environment(wine: wine)[avx] == "1", "regedit, winetricks and the helpers begin a session with AVX")
            func own(_ on: Bool) -> String? {
                let game = Game(gameID: .gog("1"), name: "Source Game", bottle: Engine.bottle, steamRoot: Engine.steamRoot,
                                steamExeWindowsPath: "", installDir: source, sizeOnDisk: 0)
                return Launcher.directEnvironment(game, layer: .dxmt, usesD3D9: false, runner: wine, options: GameOptions(), profile: nil,
                                                  environment: Engine.directLaunchEnvironment(avx: on, d3dMetal: false, upscaling: false))[avx]
            }
            check(own(true) == "1" && own(false) == nil, "a direct start: on or off as the game wants it")
            Engine.launchEnvironment = [avx: ""]
            check(Engine.environment(wine: wine)[avx] == nil, "Steam starts for a game without AVX (Wukong): what comes before it carries none either")
            check(Engine.environment(wine: wine).merging(Engine.steamEnvironment) { _, new in new }[avx] == nil && own(true) == "1",
                  "nor does Steam itself, while a direct start still says it for itself")
            Engine.launchEnvironment = kept
            // A closer look (CloserLook): a store's game gets the channels with its own start.
            check(direct(source, usesD3D9: false)["WINEDEBUG"] == CloserLook.usualWineDebug, "a direct start: Wine's usual channels")
            Engine.setCloserLook(true)
            check(direct(source, usesD3D9: false)["WINEDEBUG"] == CloserLook.wineDebug, "… and a closer look's on top when the start carries them")
            Engine.setCloserLook(false)
            check(direct(source, usesD3D9: false)["WINEDEBUG"] == CloserLook.usualWineDebug, "… gone again with the next start")
            UserDefaults.standard.removeObject(forKey: "vulkanLoader")
            switches.set("/nowhere/libvulkan.1.dylib", forKey: "vulkanLoader")
            check(Engine.vulkanLoader(for: wine, defaults: switches) == nil, "a path that isn't there: off")
            let before = Engine.launchEnvironment
            Engine.launchEnvironment = [:]
            check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false,
                                                  environment: ["CX_ACTIVE_GRAPHICS_BACKEND": "dxmt"], vulkanLoader: env)
                  && Engine.steamEnvironment["CX_LIBVULKAN"] == loader.path && Engine.steamEnvironment["CX_ACTIVE_GRAPHICS_BACKEND"] == "wined3d",
                  "through Steam: the loader's variables, and wined3d over a profile's backend")
            // With KosmicKrisp (vulkanDriver): a start that draws without Vulkan leaves Steam's driver as it is.
            let switchedOn = TestDefaults.suite("vulkan-loader-on"), switchedOff = TestDefaults.suite("vulkan-loader-off")
            switchedOn.set(loader.path, forKey: "vulkanLoader")
            check(Engine.vulkanLoaderSwitchedOn(defaults: switchedOn) && !Engine.vulkanLoaderSwitchedOn(defaults: switchedOff)
                  && !Engine.vulkanLoaderSwitchedOn(defaults: switches), "the switch: on with a loader that's there, off without one")
            check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, defaults: switchedOn)
                  && Engine.steamEnvironment["CX_LIBVULKAN"] == loader.path && Engine.steamEnvironment["CX_ACTIVE_GRAPHICS_BACKEND"] == "wined3d",
                  "a game without Vulkan after it (DXMT), the switch on: no restart, the loader stays")
            check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false,
                                                  environment: ["CX_ACTIVE_GRAPHICS_BACKEND": "dxmt"], defaults: switchedOff)
                  && Engine.vulkanLoaderNames.allSatisfy { Engine.steamEnvironment[$0] == nil }
                  && Engine.steamEnvironment["CX_ACTIVE_GRAPHICS_BACKEND"] == "dxmt",
                  "the switch off: Steam restarts without the loader's variables; a game's own backend switch stays")
            let kosmicKrisp = URL(fileURLWithPath: "/kk")
            check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, vulkan: .kosmicKrisp(kosmicKrisp))
                  && Engine.steamEnvironment["CX_LIBVULKAN"] == "/kk/libvulkan.1.dylib"
                  && Engine.steamEnvironment["VK_DRIVER_FILES"] == "/kk/kosmickrisp_icd.json"
                  && Engine.steamEnvironment["MESA_SHADER_CACHE_DIR"] == Engine.mesaShaderCache.path
                  && Engine.steamEnvironment["VK_ADD_IMPLICIT_LAYER_PATH"] == nil,
                  "KosmicKrisp after it, the loader off: its own variables, none of the loader's left")
            check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, vulkan: .moltenVK, vulkanLoader: env)
                  && Engine.steamEnvironment["CX_LIBVULKAN"] == loader.path && Engine.steamEnvironment["MESA_SHADER_CACHE_DIR"] == nil,
                  "the loader again (it wins over KosmicKrisp): its variables, KosmicKrisp's cache folder gone")
            check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, vulkan: .moltenVK)
                  && Engine.vulkanLoaderNames.allSatisfy { Engine.steamEnvironment[$0] == nil }
                  && Engine.steamEnvironment["CX_ACTIVE_GRAPHICS_BACKEND"] == nil,
                  "a DirectX 11 game on DXVK (MoltenVK) after it: Steam restarts without them")
            Engine.launchEnvironment = before
        }
        // Through Steam they go into its environment; the next game without them takes them away again.
        // Read in a task of its own (a Steam start) while the main thread replaces it: under one lock, so no
        // half-replaced Dictionary is ever read.
        do {
            let before = Engine.launchEnvironment
            let stop = LockedValue(false)
            let readers = DispatchGroup()
            for _ in 0..<4 {
                DispatchQueue.global().async(group: readers) {
                    while !stop.withLock({ $0 }) { _ = Engine.steamEnvironment.count + Engine.steamConfigSignature.count }
                }
            }
            for round in 0..<2000 {
                _ = Engine.prepareLaunchEnvironment(avx: round % 2 == 0, d3dMetal: true,
                                                    upscaling: round % 3 == 0, retina: round % 5 == 0)
            }
            stop.withLock { $0 = true }
            check(readers.wait(timeout: .now() + 10) == .success, "read off the main thread while it's set 2000 times: no crash, readers done")
            Engine.launchEnvironment = before
            Engine.launchRetina = false
        }
        let launchBefore = Engine.launchEnvironment
        Engine.launchEnvironment = [:]
        _ = Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false)
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false,
                                              environment: ["WINE_SIMULATE_WRITECOPY": "1"])
              && Engine.steamEnvironment["WINE_SIMULATE_WRITECOPY"] == "1", "a game with a switch: Steam restarts with it")
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false)
              && Engine.steamEnvironment["WINE_SIMULATE_WRITECOPY"] == nil, "the next game without it: Steam restarts without it")
        check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false),
              "and one more game without it: no restart")
        // A closer look's debug channels (CloserLook, step C): one place sets them for the start about to happen.
        let quietSignature = Engine.steamConfigSignature
        check(Engine.wineDebug == CloserLook.usualWineDebug && Engine.steamEnvironment["WINEDEBUG"] == CloserLook.usualWineDebug
              && CloserLook.usualWineDebug == "-all,err+module,err+mscoree,+pid,+loaddll,+msgbox",
              "without a closer look: Wine's usual channels, for Steam too")
        check(!Engine.setCloserLook(false), "off while it's off: nothing changes")
        check(Engine.setCloserLook(true), "a closer look: the channels change, Steam has to restart")
        check(Engine.wineDebug == CloserLook.wineDebug && Engine.steamEnvironment["WINEDEBUG"] == CloserLook.wineDebug
              && Engine.wineDebug == "-all,err+module,err+mscoree,+pid,+loaddll,warn+debugstr,+wintrust,+chain,+msgbox",
              "… Steam and its games get them on top of the usual ones")
        check(Engine.steamConfigSignature != quietSignature && Engine.steamConfigSignature.contains("WINEDEBUG=" + CloserLook.wineDebug),
              "… and Steam's signature says so")
        check(!Engine.setCloserLook(true), "the next start with them: no restart")
        // The HUD's frame log for a game test's starts (GameTest.logsFrames): kept the same way.
        do {
            let before = Engine.steamConfigSignature, quiet = Engine.gameEnvironment
            check(Engine.frameLogEnvironment(hudShown: false) == ["MTL_HUD_ENABLED": "1", "MTL_HUD_LOG_ENABLED": "1", "MTL_HUD_OPACITY": "0"],
                  "the HUD off: it logs at opacity 0, drawing nothing")
            check(Engine.frameLogEnvironment(hudShown: true) == ["MTL_HUD_ENABLED": "1", "MTL_HUD_LOG_ENABLED": "1"],
                  "the HUD on: it logs and stays as the player has it")
            check(!Engine.frameLog && quiet["MTL_HUD_LOG_ENABLED"] == nil && quiet["MTL_HUD_OPACITY"] == nil, "a start by Play: no frame log")
            check(!Engine.setFrameLog(false), "off while it's off: nothing changes")
            check(Engine.setFrameLog(true) && Engine.frameLog, "a game test's start: it changes, Steam has to restart")
            check(Engine.gameEnvironment["MTL_HUD_LOG_ENABLED"] == "1" && Engine.gameEnvironment["MTL_HUD_ENABLED"] == "1"
                  && Engine.steamEnvironment["MTL_HUD_LOG_ENABLED"] == "1"
                  && Engine.directLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false)["MTL_HUD_LOG_ENABLED"] == "1",
                  "… Steam's games and a game started straight both get it")
            check(Engine.steamConfigSignature != before && Engine.steamConfigSignature.contains("-framelog"), "… and Steam's signature says so")
            check(!Engine.setFrameLog(true), "the next start of the run: no restart")
            check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false)
                  && Engine.steamEnvironment["MTL_HUD_LOG_ENABLED"] == "1" && Engine.wineDebug == CloserLook.wineDebug,
                  "preparing a start leaves it on, beside a closer look's channels, and asks for no restart of its own")
            check(Engine.setFrameLog(false) && Engine.gameEnvironment == quiet && Engine.steamConfigSignature == before,
                  "the run's end, or the next start by Play: the environment and the signature are what they were")
        }
        check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false)
              && Engine.wineDebug == CloserLook.wineDebug, "preparing a start leaves them on, and asks for no restart of its own")
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false,
                                              environment: ["WINE_SIMULATE_WRITECOPY": "1"])
              && Engine.wineDebug == CloserLook.wineDebug && Engine.steamEnvironment["WINE_SIMULATE_WRITECOPY"] == "1",
              "… also beside a game's own switch")
        check(Engine.setCloserLook(false) && Engine.wineDebug == CloserLook.usualWineDebug && Engine.steamEnvironment["WINEDEBUG"] == CloserLook.usualWineDebug,
              "a start without them again: Steam restarts once more, quiet as before")
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false)
              && Engine.wineDebug == CloserLook.usualWineDebug && Engine.steamConfigSignature == quietSignature,
              "preparing a start doesn't bring them back, and the signature is as before")
        Engine.launchEnvironment = launchBefore

        // MARK: CrossOver's user folder
        let users = work.appendingPathComponent("prefix/drive_c/users", isDirectory: true)
        try? fm.createDirectory(at: users.appendingPathComponent("thomas"), withIntermediateDirectories: true)
        Engine.linkCrossOverProfile(users: users, userName: "thomas")
        check((try? fm.destinationOfSymbolicLink(atPath: users.appendingPathComponent("crossover").path)) == "thomas",
              "crossover points at the existing user folder")
        Engine.linkCrossOverProfile(users: users, userName: "thomas")
        check((try? fm.destinationOfSymbolicLink(atPath: users.appendingPathComponent("crossover").path)) == "thomas", "repeating is harmless")

        macFolders(users: users)

        // MARK: AVX
        // GameLog's file lies in Application Support: only ever in the test's own home (run.sh).
        let realHome = String(cString: getpwuid(getuid())!.pointee.pw_dir)
        guard !GameLog.url.path.hasPrefix(realHome + "/") else {
            check(false, "wine.log would be the player's own (\(GameLog.url.path)): run through run.sh")
            finish()
        }
        gameLog()
        check(GameLog.illegalInstruction(in: "wine: Unhandled illegal instruction at address 0000000140123456"),
              "Wine's crash line is read")
        check(!GameLog.illegalInstruction(in: "err:module:import_dll Library foo.dll not found"), "other errors aren't")
        let crash = game.appendingPathComponent("b1/Saved/Crashes/UECC-1/CrashContext.runtime-xml")
        write(Data("<ErrorMessage>Unhandled Exception: EXCEPTION_ILLEGAL_INSTRUCTION</ErrorMessage>".utf8), crash)
        check(GameLog.illegalInstruction(since: UInt64.max, installDir: game, startedAt: Date().addingTimeInterval(-60)),
              "Unreal's crash report is read")
        check(!GameLog.illegalInstruction(since: UInt64.max, installDir: game, startedAt: Date().addingTimeInterval(60)),
              "an older crash report doesn't count")
        let noAVXProfile = try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"avx": false}"#.utf8))
        let app = GameID.steam(990_002)
        UserDefaults.standard.removeObject(forKey: "learned.noAVX.\(app.key)")
        check(LearnedFixes.avx(app, profile: nil), "AVX is advertised by default")
        check(!LearnedFixes.avx(app, profile: noAVXProfile), "a profile turns it off")
        LearnedFixes.setNoAVX(app)
        check(!LearnedFixes.avx(app, profile: nil), "a learned crash turns it off")
        UserDefaults.standard.removeObject(forKey: "learned.noAVX.\(app.key)")

        // MARK: Steam's environment
        Engine.launchEnvironment = [:]
        check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true),
              "a DXMT game with AVX needs no restart")
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true)
              && Engine.steamEnvironment[D3DMetalPace.marker] == "1" && Engine.steamEnvironment["D3DM_ENABLE_METALFX"] == "1",
              "a D3DMetal game brings the frame limit's marker and MetalFX into Steam's environment")
        check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true),
              "the next D3DMetal game with the same settings needs no restart")
        check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false),
              "a DXMT game in between leaves D3DMetal's settings alone")
        check(Engine.prepareLaunchEnvironment(avx: false, d3dMetal: true, upscaling: true)
              && Engine.steamEnvironment["ROSETTA_ADVERTISE_AVX"] == nil, "a game without AVX gets a Steam without the hint")
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true)
              && Engine.steamEnvironment["ROSETTA_ADVERTISE_AVX"] == "1", "…and the next one gets it back")
        check(Engine.steamConfigSignature.contains("D3DM_ENABLE_METALFX=1") && Engine.steamConfigSignature.contains(D3DMetalPace.marker + "=1"),
              "Steam restarts when these change")
        Engine.launchEnvironment = [:]

        // MARK: KosmicKrisp for DXVK's Direct3D 9 (winecx)
        let kk = URL(fileURLWithPath: "/kk")
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, vulkan: .kosmicKrisp(kk))
              && Engine.steamEnvironment["CX_ACTIVE_GRAPHICS_BACKEND"] == "wined3d"
              && Engine.steamEnvironment["CX_LIBVULKAN"] == "/kk/libvulkan.1.dylib"
              && Engine.steamEnvironment["VK_DRIVER_FILES"] == "/kk/kosmickrisp_icd.json"
              && Engine.steamEnvironment["MESA_SHADER_CACHE_DIR"] == Engine.mesaShaderCache.path,
              "a DirectX 9 game on DXVK brings KosmicKrisp into Steam's environment")
        check(Engine.steamConfigSignature.contains("CX_LIBVULKAN=/kk/libvulkan.1.dylib"), "Steam restarts for it")
        check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, vulkan: .kosmicKrisp(kk)),
              "the next one needs no restart")
        check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false)
              && Engine.steamEnvironment["CX_LIBVULKAN"] != nil, "a game without Vulkan in between (DXMT) leaves it alone")
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, vulkan: .moltenVK)
              && Engine.kosmicKrispVariables.allSatisfy { Engine.steamEnvironment[$0] == nil },
              "a game on MoltenVK gets a Steam without it")
        Engine.launchEnvironment = [:]
        let direct = Engine.directLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, vulkan: .kosmicKrisp(kk))
        check(direct["VK_DRIVER_FILES"] == "/kk/kosmickrisp_icd.json" && direct["DXVK_ASYNC"] == "1",
              "GOG and Epic games get it straight, on top of the game environment")
        check(Engine.kosmicKrispVariables.allSatisfy {
            Engine.directLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, vulkan: .moltenVK)[$0] == nil
        }, "…and on MoltenVK nothing of it")

        let d3d9 = GameAnalysis(apis: [.d3d9])
        check(Engine.vulkanDriver(layer: .dxvk, analysis: d3d9, winecx: true, kosmicKrisp: kk) == .kosmicKrisp(kk),
              "winecx: DXVK's Direct3D 9 draws on KosmicKrisp")
        check(Engine.vulkanDriver(layer: .dxvk, analysis: d3d9, winecx: true, kosmicKrisp: nil) == .moltenVK, "without it on MoltenVK")
        check(Engine.vulkanDriver(layer: .dxvk, analysis: d3d9, winecx: false, kosmicKrisp: kk) == nil,
              "Gcenx: its own loader, never VK_DRIVER_FILES")
        check(Engine.vulkanDriver(layer: .wined3d, analysis: d3d9, winecx: true, kosmicKrisp: kk) == nil, "WineD3D draws without Vulkan")
        check(Engine.vulkanDriver(layer: .dxvk, analysis: GameAnalysis(apis: [.d3d11]), winecx: true, kosmicKrisp: kk) == .moltenVK,
              "DXVK for DirectX 11 stays on MoltenVK")
        check(Engine.vulkanDriver(layer: .dxvk, analysis: GameAnalysis(apis: [.d3d9, .d3d11]), winecx: true, kosmicKrisp: kk) == .moltenVK,
              "so does a game with DirectX 11 as well")
        check(Engine.vulkanDriver(layer: .dxmt, analysis: GameAnalysis(apis: [.vulkan]), winecx: true, kosmicKrisp: kk) == .moltenVK,
              "Vulkan games: MoltenVK")
        check(Engine.vulkanDriver(layer: .dxmt, analysis: GameAnalysis(), winecx: true, kosmicKrisp: kk) == .moltenVK
              && Engine.vulkanDriver(layer: .dxmt, analysis: nil, winecx: true, kosmicKrisp: kk) == .moltenVK,
              "nothing known about the game: MoltenVK, to be safe")
        check(Engine.vulkanDriver(layer: .dxmt, analysis: GameAnalysis(apis: [.d3d11]), winecx: true, kosmicKrisp: kk) == nil
              && Engine.vulkanDriver(layer: .d3dmetal, analysis: GameAnalysis(apis: [.d3d12]), winecx: true, kosmicKrisp: kk) == nil,
              "DXMT and D3DMetal: no Vulkan, Steam keeps what it has")

        let unpacked = work.appendingPathComponent("kosmickrisp/27.0.0-devel-44989e5a", isDirectory: true)
        let staged = unpacked.appendingPathComponent("nightforge-kosmickrisp-27.0.0-devel-44989e5a", isDirectory: true)
        write(Data("loader".utf8), staged.appendingPathComponent("libvulkan.1.dylib"))
        write(Data("driver".utf8), staged.appendingPathComponent("libvulkan_kosmickrisp.dylib"))
        check(Engine.kosmicKrispFolder(in: unpacked) == nil, "without its manifest it's no driver")
        write(Data("{}".utf8), staged.appendingPathComponent("kosmickrisp_icd.json"))
        check(Engine.kosmicKrispFolder(in: unpacked)?.lastPathComponent == staged.lastPathComponent, "the archive's folder is found")
        check(Engine.kosmicKrispFolder(in: staged)?.lastPathComponent == staged.lastPathComponent, "and the folder itself")

        check(GameLog.graphicsFailed(in: "warn:  DXVK: No adapters found. Please check your device filter settings"),
              "upstream DXVK without a device it can use counts as a graphics failure")
        check(GameLog.graphicsFailed(in: "err:   Failed to create Vulkan device: VK_ERROR_FEATURE_NOT_PRESENT"), "so does a failed device")
        check(!GameLog.graphicsFailed(in: "info:  Found device: Apple M5 (KosmicKrisp 27.0.0)"), "a device found doesn't")

        // MARK: Layer configs
        let configs = work.appendingPathComponent("configs/Game", isDirectory: true)
        try? fm.createDirectory(at: configs, withIntermediateDirectories: true)
        Engine.writeGameConfigs(installDir: configs, frameLimit: 60, upscaling: false, antiCheat: false)
        let dxvkConf = (try? String(contentsOf: configs.appendingPathComponent("dxvk.conf"), encoding: .utf8)) ?? ""
        check(dxvkConf.contains("dxgi.maxFrameRate = 60") && dxvkConf.contains("d3d9.maxFrameRate = 60"),
              "the frame limit reaches DXVK's Direct3D 9 as well as its DirectX 10/11")
        func dxmtConfig(_ folder: URL) -> String { (try? String(contentsOf: folder.appendingPathComponent("dxmt.conf"), encoding: .utf8)) ?? "" }
        check(dxmtConfig(configs).contains("d3d11.prepareShaders = 1"), "a game gets early shader translation")

        let earlyOff = TestDefaults.suite("early-translation-off")
        earlyOff.set(false, forKey: ShaderCaches.earlyTranslationKey)
        Engine.writeGameConfigs(installDir: configs, frameLimit: 60, upscaling: false, antiCheat: false, defaults: earlyOff)
        check(!dxmtConfig(configs).contains("prepareShaders") && dxmtConfig(configs).contains("preferredMaxFrameRate = 60"),
              "the hidden setting takes the line out again, the others stay")

        let overwatch = work.appendingPathComponent("configs/Overwatch", isDirectory: true)
        write(Data("exe".utf8), overwatch.appendingPathComponent("_retail_/Overwatch.exe"))
        Engine.writeGameConfigs(installDir: overwatch, frameLimit: 60, upscaling: false, antiCheat: false)
        check(!dxmtConfig(overwatch).contains("prepareShaders"), "Overwatch doesn't get early translation")
        check(!dxmtConfig(overwatch.appendingPathComponent("_retail_")).contains("prepareShaders"), "nor next to its program")
        check(dxmtConfig(overwatch).contains("d3d11.releaseShaderIR = True")
              && dxmtConfig(overwatch.appendingPathComponent("_retail_")).contains("d3d11.releaseShaderIR = True"),
              "Overwatch's DXMT drops its parsed shaders, also next to its program")
        check(!dxmtConfig(configs).contains("releaseShaderIR"), "other games keep them")
        let irOn = TestDefaults.suite("release-ir-on")
        irOn.set(true, forKey: ShaderCaches.releaseIRKey)
        Engine.writeGameConfigs(installDir: configs, frameLimit: 60, upscaling: false, antiCheat: false, defaults: irOn)
        check(dxmtConfig(configs).contains("d3d11.releaseShaderIR = True") && dxmtConfig(configs).contains("d3d11.prepareShaders = 1"),
              "the test switch gives any game the line, beside early translation")

        Engine.writeGameConfigs(installDir: configs, frameLimit: 60, upscaling: false, antiCheat: true)
        check(!dxmtConfig(configs).contains("prepareShaders") && dxmtConfig(configs).contains("preferredMaxFrameRate = 60"),
              "a game with anti-cheat doesn't get early translation, its other settings stay")

        let ownConfig = work.appendingPathComponent("configs/Own", isDirectory: true)
        write(Data("d3d11.preferredMaxFrameRate = 30\n".utf8), ownConfig.appendingPathComponent("dxmt.conf"))
        Engine.writeGameConfigs(installDir: ownConfig, frameLimit: 60, upscaling: false, antiCheat: false)
        check(dxmtConfig(ownConfig) == "d3d11.preferredMaxFrameRate = 30\n", "a dxmt.conf the game ships itself stays as it is")

        // MARK: Settings files
        let settings = game.appendingPathComponent("b1/Saved/Config/Windows/GameUserSettings.ini")
        let edits = (try? JSONDecoder().decode(GameProfile.self, from: Data(#"""
            {"fileEdits": [{"path": "b1/Saved/Config/Windows/GameUserSettings.ini",
                            "find": "(\"InsertFrame\", \"1\")", "replace": "(\"InsertFrame\", \"0\")"},
                           {"path": "../../escape.txt", "find": "a", "replace": "b"}]}
            """#.utf8)))?.fileEdits ?? []
        check(edits.count == 2, "a profile's file edits are read")
        check(!Engine.applyFileEdits(edits, installDir: game), "no settings file yet: nothing to change")
        write(Data(#"UISettingData=(("Dlss", "1"),("InsertFrame", "1"),("Rtx", "0"))"#.utf8), settings)
        let escape = game.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("escape.txt")
        write(Data("a".utf8), escape)
        check(Engine.applyFileEdits(edits, installDir: game), "the game's settings file is changed")
        check((try? String(contentsOf: settings, encoding: .utf8)) == #"UISettingData=(("Dlss", "1"),("InsertFrame", "0"),("Rtx", "0"))"#,
              "frame generation goes off, everything else stays")
        check((try? String(contentsOf: escape, encoding: .utf8)) == "a", "nothing outside the game folder is touched")
        check(!Engine.applyFileEdits(edits, installDir: game), "a second time there's nothing left to change")

        launchMemory()
        antiCheatPace()
        paceAcrossGames()
        paceUnderAnotherGame()
        paceFromOldSettings()
        besideARunningGame()
        displaySwitchedDuringAGame()
        besideAStoresGame()
        finish()
    }

    /// Nightforge's frame limit on D3DMetal (D3DMetalPace): a game with an anti-cheat or a cheat protection of its own
    /// never runs with the marker that lets the library in, on any way – straight, through a Steam started for it, through a Steam with the
    /// remembered settings (F5), after a game with a limit – and never gets the permit.
    static func antiCheatPace() {
        let defaults = TestDefaults.suite("pace-memory")
        let before = (Engine.launchEnvironment, Engine.launchRetina, Engine.msync)
        defer { (Engine.launchEnvironment, Engine.launchRetina, Engine.msync) = before }
        func limited() -> Bool { Engine.steamEnvironment[D3DMetalPace.marker] != nil }

        // Straight (Epic, GOG).
        let straight = Engine.directLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false)
        check(straight[D3DMetalPace.marker] == "1" && !straight.values.contains("60"), "straight on D3DMetal: the marker, the limit only in the permit")
        check(Engine.directLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false, antiCheat: true)[D3DMetalPace.marker] == nil,
              "straight, an anti-cheat game on D3DMetal: no marker")
        check(Engine.directLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false)[D3DMetalPace.marker] == nil,
              "straight on another layer: no marker, the library doesn't even watch")

        // Through Steam: the anti-cheat game on D3DMetal itself, and one on DXMT after a D3DMetal game with a limit.
        Engine.launchEnvironment = [:]
        _ = Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false, antiCheat: true)
        check(!limited(), "through Steam, an anti-cheat game on D3DMetal: no marker in Steam's environment")
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false) && limited(),
              "a D3DMetal game after it: Steam restarts with the marker")
        Engine.rememberLaunch(for: "steam:limited", defaults: defaults)
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, antiCheat: true) && !limited(),
              "an anti-cheat game on DXMT after it: Steam restarts without the marker (where a game without one keeps it)")
        check(LibraryModel.restartsSteamForStart(environmentChanged: true, stuck: false, running: true, gamesRunning: false),
              "… and that restart happens while no game runs in Steam")
        Engine.rememberLaunch(for: "steam:protected", defaults: defaults)
        check(Engine.rememberedLaunch(for: "steam:protected", defaults: defaults).map { $0.environment[D3DMetalPace.marker] == nil } == true,
              "what's noted for the anti-cheat game has no marker")

        // F5: a Steam that starts with the remembered settings – the last game's (with the marker), or the anti-cheat game's own.
        Engine.launchEnvironment = Engine.rememberedLaunch(for: "steam:limited", defaults: defaults)?.environment ?? [:]
        check(limited(), "a Steam begun with the last game's settings has the marker")
        check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false, antiCheat: true) && !limited(),
              "the anti-cheat game started in it: Steam restarts without the marker")
        Engine.launchEnvironment = Engine.rememberedLaunch(for: "steam:limited", defaults: defaults)?.environment ?? [:]
        check(Engine.takeRememberedLaunch(for: "steam:protected", defaults: defaults) && !limited(),
              "Steam woken for the anti-cheat game takes its own settings: no marker")
        check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false, antiCheat: true) && !limited(),
              "… and its start finds them so: no restart, no marker")

        // The permit: for this one start of a game without an anti-cheat, on D3DMetal, with a limit or without – else none.
        check(D3DMetalPace.permit(limit: 60, gameFolder: #"C:\Games\Test"#, handsOff: false, d3dMetal: true) == "60\nC:\\Games\\Test\n",
              "the permit: the limit and the game's folder")
        check(D3DMetalPace.permit(limit: 60, gameFolder: #"C:\Games\Test\"#, handsOff: false, d3dMetal: true) == "60\nC:\\Games\\Test\n",
              "… without a backslash at its end")
        check(D3DMetalPace.permit(limit: 60, gameFolder: #"C:\Games\Test"#, handsOff: true, d3dMetal: true) == nil,
              "an anti-cheat game: no permit")
        check(D3DMetalPace.permit(limit: 60, gameFolder: #"C:\Games\Test"#, handsOff: false, d3dMetal: false) == nil, "another layer: no permit")
        check(D3DMetalPace.permit(limit: 0, gameFolder: #"C:\Games\Test"#, handsOff: false, d3dMetal: true) == "0\nC:\\Games\\Test\n",
              "no limit: a permit that says 0, so macOS's locks stay whole there too (wrapper/d3dmetal-registers.c)")
        check(D3DMetalPace.permit(limit: 0, gameFolder: #"C:\Games\Test"#, handsOff: true, d3dMetal: true) == nil
              && D3DMetalPace.permit(limit: 0, gameFolder: #"C:\Games\Test"#, handsOff: false, d3dMetal: false) == nil,
              "no limit, an anti-cheat game or another layer: no permit")
        check(D3DMetalPace.permit(limit: -1, gameFolder: #"C:\Games\Test"#, handsOff: false, d3dMetal: true) == nil, "below 0: no permit")
        check(D3DMetalPace.permit(limit: 60, gameFolder: #"C:\"#, handsOff: false, d3dMetal: true) == nil, "a whole drive: no permit")
        let folder = fm.temporaryDirectory.appendingPathComponent("pace-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: folder) }
        let file = folder.appendingPathComponent("d3dmetal-pace")
        let game = Engine.prefix.appendingPathComponent("drive_c/Games/Test", isDirectory: true)
        D3DMetalPace.prepare(limit: 60, installDir: game, handsOff: false, d3dMetal: true, file: file)
        check((try? String(contentsOf: file, encoding: .utf8)) == "60\nC:\\Games\\Test\n", "written before a D3DMetal start, as Wine names the folder")
        D3DMetalPace.prepare(limit: 60, installDir: game, handsOff: true, d3dMetal: true, file: file)
        check(!fm.fileExists(atPath: file.path), "an anti-cheat game's start takes it away")
        D3DMetalPace.prepare(limit: 60, installDir: game, handsOff: false, d3dMetal: true, file: file)
        D3DMetalPace.prepare(limit: 60, installDir: game, handsOff: false, d3dMetal: false, file: file)
        check(!fm.fileExists(atPath: file.path), "a start on another layer takes it away too")
    }

    /// Starts as LibraryModel.launch makes them, Steam's settings first and then the permit: whether Steam has to restart,
    /// and the permit the game finds. `defaults`: where the signature of the Steam that runs is noted.
    struct PaceStarts {
        let defaults: UserDefaults
        let file: URL

        func start(_ game: String, limit: Int, d3dMetal: Bool = true, handsOff: Bool = false) -> (restart: Bool, permit: String?) {
            let restart = Engine.prepareLaunchEnvironment(avx: true, d3dMetal: d3dMetal, upscaling: false, antiCheat: handsOff, defaults: defaults)
            D3DMetalPace.prepare(limit: limit, installDir: Engine.prefix.appendingPathComponent("drive_c/Games/\(game)", isDirectory: true),
                                 handsOff: handsOff, d3dMetal: d3dMetal, file: file)
            return (restart, try? String(contentsOf: file, encoding: .utf8))
        }

        /// Steam (re)started: it has the settings as they are now.
        func steamStarts() { defaults.set(Engine.steamConfigSignature, forKey: "steamConfigSignature") }
    }

    static func paceStarts(_ name: String, _ body: (PaceStarts) -> Void) {
        let before = (Engine.launchEnvironment, Engine.launchRetina, Engine.msync)
        let folder = fm.temporaryDirectory.appendingPathComponent("\(name)-\(UUID().uuidString)", isDirectory: true)
        defer {
            (Engine.launchEnvironment, Engine.launchRetina, Engine.msync) = before
            try? fm.removeItem(at: folder)
        }
        Engine.launchEnvironment = [:]
        Engine.launchRetina = false
        body(PaceStarts(defaults: TestDefaults.suite(name), file: folder.appendingPathComponent("d3dmetal-pace")))
    }

    /// The limit stands in the permit alone: going from one D3DMetal game to the next, whatever their limits, restarts no
    /// Steam (a restart is 5–29 s) – and a game with a cheat protection after them has it restart without the marker.
    static func paceAcrossGames() {
        paceStarts("pace-games") { steam in
            let first = steam.start("A", limit: 60)
            check(first.restart && first.permit == "60\nC:\\Games\\A\n", "the first D3DMetal game: Steam restarts with the marker, the permit says 60")
            steam.steamStarts()
            let signature = Engine.steamConfigSignature
            let second = steam.start("B", limit: 40)
            check(!second.restart && second.permit == "40\nC:\\Games\\B\n", "another D3DMetal game at 40 after it: no restart, its own permit")
            let free = steam.start("B", limit: 0)
            check(!free.restart && free.permit == "0\nC:\\Games\\B\n", "the same without a limit: no restart, the permit says 0")
            let learned = steam.start("A", limit: 40)
            check(!learned.restart && learned.permit == "40\nC:\\Games\\A\n", "the first one at a limit it learned: no restart, the permit says 40")
            let dxmt = steam.start("C", limit: 60, d3dMetal: false)
            check(!dxmt.restart && dxmt.permit == nil, "a DXMT game in between: no restart, no permit left of the game before")
            check(Engine.steamConfigSignature == signature && !signature.contains("D3DM_MAX_FPS"), "Steam's signature is the same through all of them")

            let protected = steam.start("P", limit: 60, d3dMetal: false, handsOff: true)
            check(protected.restart && Engine.launchChanges == [D3DMetalPace.marker] && protected.permit == nil
                  && Engine.steamEnvironment[D3DMetalPace.marker] == nil,
                  "a game with a cheat protection after them: Steam restarts for the marker alone, and there's no permit")
            steam.steamStarts()
            check(!steam.start("P", limit: 60, handsOff: true).restart && Engine.steamEnvironment[D3DMetalPace.marker] == nil,
                  "… again, on D3DMetal itself: no restart, no marker")
            // The first D3DMetal game of a Steam may be one without a limit: the next one with a limit finds the marker.
            check(steam.start("B", limit: 0).restart, "a D3DMetal game without a limit after it: Steam restarts with the marker")
            steam.steamStarts()
            let limited = steam.start("A", limit: 60)
            check(!limited.restart && limited.permit != nil, "… and the next one with a limit needs no restart")
        }
    }

    /// Another game runs in Steam, so a start can't restart it: the settings then say what that Steam doesn't have. The next
    /// start that minds the marker has it put right; one on another layer doesn't mind.
    static func paceUnderAnotherGame() {
        paceStarts("pace-beside") { steam in
            check(Engine.steamBeganWithPace(defaults: steam.defaults) == nil, "no Steam started yet: nothing known")
            steam.steamStarts()
            check(Engine.steamBeganWithPace(defaults: steam.defaults) == false, "a Steam started for no D3DMetal game")
            check(steam.start("A", limit: 60).restart, "a D3DMetal game while another game runs in that Steam: it can't restart")
            check(!steam.start("C", limit: 60, d3dMetal: false).restart, "then a DXMT game: no restart for the marker")
            check(steam.start("B", limit: 40).restart && Engine.launchChanges == [D3DMetalPace.marker],
                  "then a D3DMetal game: Steam still lacks the marker, so it restarts")
            steam.steamStarts()
            check(!steam.start("A", limit: 60).restart, "… once")

            let beside = steam.start("P", limit: 60, d3dMetal: false, handsOff: true)
            check(beside.restart && beside.permit == nil, "a game with a cheat protection beside a D3DMetal game: no restart possible, but no permit either")
            check(steam.start("P", limit: 60, d3dMetal: false, handsOff: true).restart && Engine.launchChanges == [D3DMetalPace.marker]
                  && Engine.steamEnvironment[D3DMetalPace.marker] == nil,
                  "that game again, alone now: Steam still has the marker, so it restarts without it")
            steam.steamStarts()
            check(!steam.start("P", limit: 60, d3dMetal: false, handsOff: true).restart, "… once")

            // Wherever Steam really starts afresh (the window, an uninstall), the signature is noted in that one place.
            Engine.noteSteamBegan(signature: "x-" + D3DMetalPace.marker + "=1", defaults: steam.defaults)
            check(Engine.steamBeganWithPace(defaults: steam.defaults) == true, "a Steam begun with the marker by any start: noted")
            Engine.noteSteamBegan(signature: "x-other", defaults: steam.defaults)
            check(Engine.steamBeganWithPace(defaults: steam.defaults) == false, "…and one begun without it")
        }
    }

    /// Settings noted while the limit itself stood in Steam's environment (F5, until 20.12.2026).
    static func paceFromOldSettings() {
        paceStarts("pace-old-settings") { steam in
            let noted: (String) -> [String: Any] = {
                ["version": Engine.steamConfigVersion, "environment": ["D3DM_MAX_FPS": $0, "D3DM_ENABLE_METALFX": "1"], "retina": false, "msync": Engine.msync]
            }
            let old: [String: Any] = ["games": ["steam:limited": noted("60"), "steam:emptied": noted("")], "order": ["steam:emptied", "steam:limited"]]
            steam.defaults.set(try? JSONSerialization.data(withJSONObject: old), forKey: Engine.launchMemoryKey)
            check(Engine.rememberedLaunch(for: "steam:limited", defaults: steam.defaults)?.environment
                  == [D3DMetalPace.marker: "1", "D3DM_ENABLE_METALFX": "1"], "a limit noted there reads as the marker, the rest as it was")
            check(Engine.rememberedLaunch(for: nil, defaults: steam.defaults)?.environment["D3DM_MAX_FPS"] == nil, "… also for the game started last")
            check(Engine.rememberedLaunch(for: "steam:emptied", defaults: steam.defaults)?.environment == ["D3DM_ENABLE_METALFX": "1"],
                  "an emptied one (a game with a cheat protection): neither the variable nor the marker")
            check(Engine.takeRememberedLaunch(for: "steam:limited", defaults: steam.defaults), "Steam woken for the game takes them")
            steam.steamStarts()
            check(!Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, defaults: steam.defaults)
                  && Engine.steamEnvironment["D3DM_MAX_FPS"] == nil, "… and its start finds them as it wants them: no restart, no old variable")
            Engine.rememberLaunch(for: "steam:limited", defaults: steam.defaults)
            check(steam.defaults.data(forKey: Engine.launchMemoryKey).flatMap { String(data: $0, encoding: .utf8) }?.contains(D3DMetalPace.marker) == true,
                  "noted again with the marker")
            // A game noted with a limit that counts as protected since: its Steam restarts without the marker.
            check(Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, antiCheat: true, defaults: steam.defaults)
                  && Engine.steamEnvironment[D3DMetalPace.marker] == nil && Engine.steamEnvironment["D3DM_MAX_FPS"] == nil,
                  "one that has a cheat protection since: Steam restarts with neither")
        }
    }

    /// A Steam (re)started as Nightforge does it: the session's Retina mode first (applySessionSettings), then the note.
    /// `gameRuns`: beside a running game Retina mode stays as it is.
    static func steamBegins(_ defaults: UserDefaults, gameRuns: Bool = false) {
        if !gameRuns { defaults.set(Engine.launchRetina, forKey: "retinaMode") }
        Engine.noteSteamBegan(Engine.steamBeginsNow(defaults: defaults), defaults: defaults)
    }

    /// The performance display and Game Mode switched while a game ran: Steam's own start has them, and no restart was possible then.
    /// The next start of a game, with Steam idle, asks for the one restart – by the note of what Steam began with.
    static func displaySwitchedDuringAGame() {
        func start(_ defaults: UserDefaults, hud: Bool, gameMode: Bool, steamRuns: Bool = true) -> Bool {
            Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, msyncWanted: true, steamRuns: steamRuns,
                                            hud: hud, gameMode: gameMode, defaults: defaults)
        }
        func begins(_ defaults: UserDefaults, hud: Bool, gameMode: Bool) {
            defaults.set(Engine.launchRetina, forKey: "retinaMode")
            Engine.noteSteamBegan(Engine.steamBeginsNow(defaults: defaults, hud: hud, gameMode: gameMode), defaults: defaults)
        }
        paceStarts("display-switch") { steam in
            let defaults = steam.defaults
            Engine.msync = true
            _ = start(defaults, hud: false, gameMode: true)
            begins(defaults, hud: false, gameMode: true)
            check(!start(defaults, hud: false, gameMode: true), "the display and Game Mode as Steam began: no restart")
            check(start(defaults, hud: true, gameMode: true) && Engine.launchChanges == ["performanceHUD"], "the display switched on during a game: the next start restarts, by name")
            check(start(defaults, hud: true, gameMode: true), "… and again, until Steam has begun anew")
            check(!start(defaults, hud: true, gameMode: true, steamRuns: false), "no Steam running: nothing to restart")
            check(start(defaults, hud: false, gameMode: false) && Engine.launchChanges == ["gameMode"], "Game Mode switched off: the restart, by name")
            check(start(defaults, hud: true, gameMode: false) && Set(Engine.launchChanges) == ["gameMode", "performanceHUD"],
                  "both switched: one restart naming both: \(Engine.launchChanges)")
            begins(defaults, hud: true, gameMode: false)
            check(!start(defaults, hud: true, gameMode: false) && Engine.launchChanges.isEmpty, "Steam begun with the new switches: no restart")
            // A note from before they were noted holds as it did.
            var old = Engine.steamBeginsNow(defaults: defaults, hud: true, gameMode: false)
            old.hud = nil
            old.gameMode = nil
            Engine.noteSteamBegan(old, defaults: defaults)
            check(!start(defaults, hud: false, gameMode: true), "a note without the switches: held as before, no restart")
        }
    }

    /// Game A runs in Steam, B starts beside it: Steam can't restart, so it never gets B's settings. B's next start, alone,
    /// has to ask for the restart again – held against what Steam began with, not against what B wanted last time.
    static func besideARunningGame() {
        let kosmicKrisp = fm.temporaryDirectory.appendingPathComponent("beside-kk-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: kosmicKrisp) }
        for file in ["libvulkan.1.dylib", "kosmickrisp_icd.json"] { write(Data("x".utf8), kosmicKrisp.appendingPathComponent(file)) }
        typealias Start = (UserDefaults) -> Bool
        // A, B, and a game on another layer that minds nothing of what sets the two apart.
        let cases: [(name: String, a: Start, b: Start, other: Start, changes: [String])] = [
            ("AVX",
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: false, d3dMetal: true, upscaling: true, msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, msyncWanted: true, defaults: $0) },
             ["ROSETTA_ADVERTISE_AVX"]),
            ("MetalFX",
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false, msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, msyncWanted: true, defaults: $0) },
             ["D3DM_ENABLE_METALFX"]),
            ("Retina",
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, retina: true, msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, vulkan: .moltenVK, msyncWanted: true, defaults: $0) },
             ["retina"]),
            ("the Vulkan driver",
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, vulkan: .moltenVK, msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, vulkan: .kosmicKrisp(kosmicKrisp), msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, msyncWanted: true, defaults: $0) },
             ["CX_ACTIVE_GRAPHICS_BACKEND", "CX_LIBVULKAN", "MESA_SHADER_CACHE_DIR", "VK_DRIVER_FILES"]),
            ("a game's own Wine switch",
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: true, environment: ["WINE_SIMULATE_WRITECOPY": "1"],
                                               msyncWanted: true, defaults: $0) },
             { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, vulkan: .moltenVK, msyncWanted: true, defaults: $0) },
             ["WINE_SIMULATE_WRITECOPY"]),
        ]
        for (index, game) in cases.enumerated() {
            let name = game.name
            paceStarts("beside-\(index)") { steam in
                let defaults = steam.defaults
                Engine.msync = true
                check(Engine.steamBegan(defaults: defaults) == nil, "\(name): no Steam started yet, nothing noted")
                _ = game.a(defaults)
                steamBegins(defaults)
                let signature = Engine.steamConfigSignature
                check(!game.a(defaults), "\(name): A in the Steam begun for it, no restart")
                check(game.b(defaults) && Engine.launchChanges == game.changes, "\(name): B beside it wants other settings, by name")
                check(Engine.steamConfigSignature != signature, "… and they are what the next Steam begins with")
                Engine.rememberLaunch(for: "steam:b", defaults: defaults)
                check(game.b(defaults) && Engine.launchChanges == game.changes, "\(name): B again, alone: Steam never got them, so it restarts")
                // Nightforge opened again while that Steam runs: it begins with the last game's settings (F5), B's.
                Engine.launchEnvironment = [:]
                Engine.launchRetina = false
                check(Engine.takeRememberedLaunch(for: "steam:b", defaults: defaults), "\(name): what's noted for B (F5) is what B wants")
                check(game.b(defaults) && Engine.launchChanges == game.changes, "\(name): … Nightforge opened again since: the same restart")
                steamBegins(defaults)
                check(!game.b(defaults) && Engine.launchChanges.isEmpty && !game.b(defaults), "\(name): … once, B twice more needs none")

                // B beside A again, then a game on another layer: it minds none of it, and Steam stays as it is.
                check(game.a(defaults), "\(name): A after it has Steam restart for its own")
                steamBegins(defaults)
                _ = game.b(defaults)
                check(!game.other(defaults) && Engine.launchChanges.isEmpty, "\(name): B beside A, then a game on another layer: no restart")
                check(Engine.steamConfigSignature == signature, "\(name): … and the settings are that Steam's again, nothing for ensureSteamRunning to restart")
                check(game.b(defaults) && Engine.launchChanges == game.changes, "\(name): … B after it: the restart it needs")
                check(!game.a(defaults), "\(name): B beside A, then A alone: Steam still has A's settings, no restart")

                // Without the note (begun by an older Nightforge): as it was before.
                _ = game.a(defaults)
                defaults.removeObject(forKey: Engine.steamBeganKey)
                check(game.b(defaults) && !game.b(defaults), "\(name): no note of Steam's start: held against the last start, as before")
            }
        }
    }

    /// What else the note of Steam's start decides: a Steam begun beside a store's game, the start's debug channels and
    /// frame log, the D3DMetal version, the cheat protection's marker – and when it doesn't count.
    static func besideAStoresGame() {
        func dxmt(_ defaults: UserDefaults, retina: Bool = false, msync: Bool? = nil, antiCheat: Bool = false, steamRuns: Bool = true) -> Bool {
            Engine.prepareLaunchEnvironment(avx: true, d3dMetal: false, upscaling: false, retina: retina, msyncWanted: msync,
                                            antiCheat: antiCheat, steamRuns: steamRuns, defaults: defaults)
        }
        paceStarts("beside-store") { steam in
            let defaults = steam.defaults
            // Epic's game runs in a session without Retina mode; Steam starts beside it for a game that wants it.
            _ = dxmt(defaults, retina: true, steamRuns: false)
            steamBegins(defaults, gameRuns: true)
            check(Engine.steamBegan(defaults: defaults)?.launch.retina == false, "Steam begun beside a store's game: noted with the session's Retina mode, not the wish")
            check(dxmt(defaults, retina: true) && Engine.launchChanges == ["retina"], "… the game again, alone: Steam restarts for Retina mode")
            steamBegins(defaults)
            check(!dxmt(defaults, retina: true), "… once")

            // The last Steam is gone: what it began with says nothing about the next one's session.
            Engine.launchRetina = false
            _ = Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, msyncWanted: true, defaults: defaults)
            steamBegins(defaults)
            Engine.launchEnvironment = [:]
            Engine.msync = false
            check(!dxmt(defaults, steamRuns: false) && !Engine.msync && Engine.launchEnvironment.isEmpty,
                  "no Steam runs: the settings here count, msync as the session of the game that runs has it")
            Engine.msync = false
            check(!dxmt(defaults) && Engine.msync && Engine.launchEnvironment["D3DM_ENABLE_METALFX"] == "1",
                  "a Steam runs: what a start leaves as it is, is that Steam's")

            // The note counts for the Steam it was written for only.
            defaults.set("13-another", forKey: "steamConfigSignature")
            check(Engine.steamBegan(defaults: defaults) == nil, "another Nightforge started Steam since: the note doesn't count")
            var old = Engine.steamBeginsNow(defaults: defaults)
            old.launch.version -= 1
            Engine.noteSteamBegan(old, defaults: defaults)
            check(Engine.steamBegan(defaults: defaults) == nil, "a note from another version's settings doesn't either")
            defaults.set(Data("nonsense".utf8), forKey: Engine.steamBeganKey)
            check(Engine.steamBegan(defaults: defaults) == nil, "… nor an unreadable one")

            // Its paths stay on the Mac, as the F5 memory's do.
            Engine.launchEnvironment = ["CX_LIBVULKAN": "/Users/jane/kk/libvulkan.1.dylib"]
            steamBegins(defaults)
            let kept = Engine.launchMemoryPaths(defaults: defaults, home: "/Users/jane")
            check(kept == ["/Users/jane/kk/libvulkan.1.dylib"]
                  && GameLog.outbound("loads /Users/jane/kk/libvulkan.1.dylib now", home: "/nowhere", user: "", machine: [], kept: kept) == "loads <setting> now",
                  "the note's paths: out of whatever leaves the Mac")
        }
        paceStarts("beside-switches") { steam in
            let defaults = steam.defaults
            Engine.msync = true
            defer { Engine.setCloserLook(false, defaults: defaults); Engine.setFrameLog(false, defaults: defaults); Engine.launchD3DMetal = nil }
            steamBegins(defaults)
            check(!Engine.setCloserLook(false, defaults: defaults) && !Engine.setFrameLog(false, defaults: defaults), "a start by Play in a quiet Steam: nothing")
            check(Engine.setCloserLook(true, defaults: defaults) && Engine.setCloserLook(true, defaults: defaults),
                  "a closer look beside a running game, and again alone: the channels still aren't there, Steam restarts")
            check(Engine.setFrameLog(true, defaults: defaults) && Engine.setFrameLog(true, defaults: defaults), "the frame log the same")
            check(!dxmt(defaults) && Engine.wineDebug == CloserLook.wineDebug, "preparing the start leaves the channels, and doesn't count them twice")
            check(!Engine.setCloserLook(false, defaults: defaults) && !Engine.setFrameLog(false, defaults: defaults),
                  "a start without them instead: that Steam never had them, no restart")
            Engine.setCloserLook(true, defaults: defaults)
            Engine.setFrameLog(true, defaults: defaults)
            steamBegins(defaults)
            check(!Engine.setCloserLook(true, defaults: defaults) && !Engine.setFrameLog(true, defaults: defaults), "a Steam begun with both: the next such start needs none")
            check(Engine.setCloserLook(false, defaults: defaults) && Engine.setCloserLook(false, defaults: defaults)
                  && Engine.setFrameLog(false, defaults: defaults) && Engine.setFrameLog(false, defaults: defaults),
                  "… and one without them asks until Steam began without them")
            steamBegins(defaults)
            check(!Engine.setCloserLook(false, defaults: defaults) && !Engine.setFrameLog(false, defaults: defaults), "… then no more")

            let imported = { Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, d3dMetalVersion: "4.0b3", defaults: defaults) }
            _ = Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, defaults: defaults)
            steamBegins(defaults)
            check(imported() && Engine.launchChanges == ["d3dmetal"] && imported() && Engine.launchChanges == ["d3dmetal"],
                  "another D3DMetal: asked for until Steam's session began with it")
            check(!dxmt(defaults), "… a DXMT game in between doesn't mind")
            steamBegins(defaults)
            check(!imported(), "… then no more")
        }
        // Both places that start a Steam write the note: one that doesn't would leave the last Steam's, and every start after
        // it would be held against a Steam that's gone.
        for (file, line) in [("Engine", "if let began { noteSteamBegan(began) }"), ("Launcher", "if let steamBegins { Engine.noteSteamBegan(steamBegins) }")] {
            let source = (try? String(contentsOfFile: "Sources/Nightforge/\(file).swift", encoding: .utf8)) ?? ""
            check(source.contains(line), "\(file).swift notes what a Steam it starts begins with")
        }
        // A cheat protection: no marker, whatever the note says.
        paceStarts("beside-protected") { steam in
            let defaults = steam.defaults
            steamBegins(defaults)
            _ = Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false, defaults: defaults)
            check(dxmt(defaults, antiCheat: true) && Engine.launchChanges == [D3DMetalPace.marker] && Engine.steamEnvironment[D3DMetalPace.marker] == nil,
                  "a marker in the settings here, none in the note: Steam restarts for a protected game all the same")
            check(!dxmt(defaults, antiCheat: true), "… once")
            _ = Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: false, defaults: defaults)
            steamBegins(defaults)
            check(dxmt(defaults, antiCheat: true) && dxmt(defaults, antiCheat: true) && Engine.launchChanges == [D3DMetalPace.marker],
                  "a Steam begun with the marker: asked for until it began without")
            steamBegins(defaults)
            check(!dxmt(defaults, antiCheat: true), "… then no more")
        }
    }

    /// F5: Steam starts with what a game had at its last start, so that start needs no second Steam start.
    static func launchMemory() {
        let defaults = TestDefaults.suite("launch-memory")
        let before = (Engine.launchEnvironment, Engine.launchRetina, Engine.msync)
        defer { (Engine.launchEnvironment, Engine.launchRetina, Engine.msync) = before }
        check(Engine.rememberedLaunch(for: nil, defaults: defaults) == nil, "nothing noted yet: Steam starts as before")

        // The whole way: a D3DMetal game with Retina wants a restart once; noted, the next run's Steam starts with it.
        Engine.launchEnvironment = [:]
        Engine.launchRetina = false
        Engine.msync = true
        let prepare = {
            Engine.prepareLaunchEnvironment(avx: true, d3dMetal: true, upscaling: true, retina: true,
                                            environment: ["WINE_SIMULATE_WRITECOPY": "1"], msyncWanted: true)
        }
        check(prepare(), "the game's first start this run: its settings differ from Steam's")
        Engine.setCloserLook(true)
        Engine.rememberLaunch(for: "steam:1", defaults: defaults)
        let noted = Engine.rememberedLaunch(for: "steam:1", defaults: defaults, msyncAllowed: true)
        check(noted?.environment[D3DMetalPace.marker] == "1" && noted?.environment["WINE_SIMULATE_WRITECOPY"] == "1"
              && noted?.retina == true && noted?.msync == true, "noted: its environment, Retina and msync")
        check(noted?.environment["WINEDEBUG"] == nil, "… without a closer look's channels")
        Engine.setCloserLook(false)
        Engine.launchEnvironment = [:]
        Engine.launchRetina = false
        check(Engine.takeRememberedLaunch(for: "steam:1", defaults: defaults), "Steam asleep, Play: its settings are taken")
        check(!prepare(), "… and the start finds them as it wants them: no restart")
        check(!Engine.takeRememberedLaunch(for: "steam:1", defaults: defaults), "taken twice: nothing changes")
        check(!Engine.takeRememberedLaunch(for: "steam:2", defaults: defaults), "a game never started: Steam's settings stay")
        Engine.setCloserLook(true)
        Engine.launchEnvironment = ["WINEDEBUG": CloserLook.wineDebug]
        check(Engine.takeRememberedLaunch(for: "steam:1", defaults: defaults) && Engine.wineDebug == CloserLook.wineDebug,
              "a closer look this Play stays when they're taken")
        Engine.setCloserLook(false)

        // The last one is the one a Steam started before any game begins with.
        Engine.launchEnvironment = ["ROSETTA_ADVERTISE_AVX": ""]
        Engine.launchRetina = false
        Engine.msync = false
        Engine.rememberLaunch(for: "steam:3", defaults: defaults)
        check(Engine.rememberedLaunch(for: nil, defaults: defaults)?.environment == ["ROSETTA_ADVERTISE_AVX": ""],
              "nil: the game started last")

        // What doesn't hold any more is not taken.
        check(Engine.rememberedLaunch(for: "steam:1", defaults: defaults, msyncAllowed: false) == nil,
              "msync noted, the engine test's switch off: not taken")
        Engine.launchEnvironment = ["CX_LIBVULKAN": "/gone/libvulkan.1.dylib", "MESA_SHADER_CACHE_DIR": "/not/yet/made"]
        Engine.rememberLaunch(for: "steam:4", defaults: defaults)
        check(Engine.rememberedLaunch(for: "steam:4", defaults: defaults) == nil, "a file it names is gone (KosmicKrisp replaced): not taken")
        check(Engine.rememberedLaunch(for: "steam:4", defaults: defaults, exists: { $0.hasSuffix(".dylib") }) != nil,
              "… there: taken; a cache folder doesn't have to be")
        Engine.launchEnvironment = ["VK_ADD_IMPLICIT_LAYER_PATH": "/layers"]
        Engine.rememberLaunch(for: "steam:5", defaults: defaults)
        check(Engine.rememberedLaunch(for: "steam:5", defaults: defaults, exists: { _ in true }) == nil,
              "the engine test's Vulkan loader, its switch off since: not taken")
        let old = try? JSONSerialization.data(withJSONObject: [
            "games": ["steam:6": ["version": Engine.steamConfigVersion - 1, "environment": [String: String](), "retina": false, "msync": false]],
            "order": ["steam:6"]])
        let stale = TestDefaults.suite("launch-memory-old")
        stale.set(old, forKey: Engine.launchMemoryKey)
        check(Engine.rememberedLaunch(for: "steam:6", defaults: stale) == nil, "from an older Nightforge's settings: not taken")
        stale.set(Data("nonsense".utf8), forKey: Engine.launchMemoryKey)
        check(Engine.rememberedLaunch(for: nil, defaults: stale) == nil, "an unreadable note: Steam starts as before")

        // Kept for the last games only.
        Engine.launchEnvironment = [:]
        for game in 0..<(Engine.launchMemoryLimit + 6) { Engine.rememberLaunch(for: "many:\(game)", defaults: defaults) }
        check(Engine.rememberedLaunch(for: "many:0", defaults: defaults) == nil
              && Engine.rememberedLaunch(for: "many:\(Engine.launchMemoryLimit + 5)", defaults: defaults) != nil
              && Engine.rememberedLaunch(for: "many:6", defaults: defaults) != nil
              && Engine.rememberedLaunch(for: "many:5", defaults: defaults) == nil,
              "the last \(Engine.launchMemoryLimit) games are kept, older ones go")
    }

    static func finish() -> Never {
        print(failures == 0 ? "✓ all checks passed" : "\(failures) check(s) failed")
        exit(failures == 0 ? 0 : 1)
    }

    /// wine.log as Steam and its games write it: where a start begins, what came after, a fresh one.
    static func gameLog() {
        check(GameLog.mark() == 0 && GameLog.text(since: 0).isEmpty, "no log yet: nothing to read")
        guard let steam = GameLog.handleForSteam() else { return check(false, "Steam gets the log to write to") }
        steam.write(Data("[Steam] starting\n".utf8))
        let start = GameLog.mark()
        check(start == 17, "the mark is where the log ends: \(start)")
        steam.write(Data("""
            err:module:import_dll Library MSVCP120.dll (which is needed by L"C:\\Games\\Odd\\odd.exe") not found
            err:   DxvkAdapter: Failed to create device
            wine: Unhandled illegal instruction at address 0000000140123456

            """.utf8))
        try? steam.close()
        check(GameLog.text(since: start).hasPrefix("err:module") && !GameLog.text(since: start).contains("[Steam] starting"),
              "a start reads only what came after it")
        check(GameLog.missingRuntimes(since: start, gameFolder: #"C:\Games\Odd"#) == ["vcrun2013"], "the runtime its program missed")
        check(GameLog.graphicsFailed(since: start, layer: .dxvk) && !GameLog.graphicsFailed(since: GameLog.mark(), layer: .dxvk),
              "DXVK gave up, since that start only")
        check(!GameLog.graphicsFailed(since: start, layer: .wined3d), "which isn't a WineD3D start failing")
        // Before every start: Wine's debugger ends a crashed game at once, with no "Program Error" window
        // (Control 1.11.2026 ran on behind it, so its next start was turned away as "already running").
        check(Engine.crashDialogOff == "[HKEY_CURRENT_USER\\Software\\Wine\\WineDbg]\n\"ShowCrashDialog\"=dword:00000000",
              "Wine's crash window off, as a .reg section")
        check(GameLog.errors(since: start).contains { $0.contains("DxvkAdapter") }, "the errors for a problem report")
        check(GameLog.illegalInstruction(since: start, installDir: FileManager.default.temporaryDirectory, startedAt: Date()),
              "the crash Rosetta's AVX hint causes")
        check(GameLog.text(since: GameLog.mark() + 1_000).contains("[Steam] starting"), "a mark past the end: a fresh log, read whole")

        // Grown past 8 MB: the next Steam starts a fresh log and keeps the last one beside it.
        if let handle = FileHandle(forWritingAtPath: GameLog.url.path) { try? handle.truncate(atOffset: 8_000_001); try? handle.close() }
        // Not while a Steam writes to it: its games would write on in the old one, where nobody looks.
        let running = Process(), end = Pipe()
        running.executableURL = URL(fileURLWithPath: "/bin/cat")
        running.standardInput = end
        running.standardOutput = FileHandle(forWritingAtPath: GameLog.url.path)
        try? running.run()
        try? GameLog.handleForSteam()?.close()
        check(running.isRunning && GameLog.mark() == 8_000_001 && !FileManager.default.fileExists(atPath: GameLog.previous.path), "a Steam that runs keeps its log")
        try? end.fileHandleForWriting.close()
        running.waitUntilExit()
        let fresh = GameLog.handleForSteam()
        try? fresh?.close()
        let previous = GameLog.url.deletingLastPathComponent().appendingPathComponent("wine.previous.log")
        check(GameLog.mark() == 0 && FileManager.default.fileExists(atPath: previous.path), "a fresh log, the old one kept as wine.previous.log")
        // A session is read at the game's next start, and Nightforge's own Steam start may have moved its log aside by then.
        func write(_ text: String) {
            let handle = FileHandle(forWritingAtPath: GameLog.url.path)
            _ = try? handle?.seekToEnd()
            try? handle?.write(contentsOf: Data(text.utf8))
            try? handle?.close()
        }
        write("an older game\n")
        let (mark, number) = (GameLog.mark(), GameLog.fileNumber())
        let evening = "info:  [nightforge-dxmt] Game: 60.0 FPS over 60 s\n", note = "info:  [nightforge] a note\n"
        write("Wine's own\n" + evening + "Steam\nSteam\n" + note + "Steam\n")
        check(number != nil && GameLog.session(since: mark, file: number) == evening + note && GameLog.session(since: mark, file: nil).contains(evening),
              "the log it began in: Nightforge's own lines, whole, of an evening's many megabytes")
        if let handle = FileHandle(forWritingAtPath: GameLog.url.path) { try? handle.truncate(atOffset: 8_000_001); try? handle.close() }
        try? GameLog.handleForSteam()?.close()
        write(String(repeating: "Steam\n", count: 30) + "info:  [nightforge] cut o")
        let across = GameLog.session(since: mark, file: number)
        check(GameLog.mark() > mark && !GameLog.text(since: mark).contains(evening), "from its mark alone it can't be told any more")
        check(across == evening + note + "info:  [nightforge] cut o", "moved aside: from its mark in the old log on, however much came after, and the new one whole")
        try? GameLog.handleForSteam()?.close()
        check(GameLog.session(since: mark, file: 1).isEmpty, "a log that is gone says nothing")
        try? FileManager.default.removeItem(at: GameLog.url.deletingLastPathComponent())
    }
}
