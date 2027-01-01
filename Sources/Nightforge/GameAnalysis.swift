import Foundation

/// What a game's files reveal before it runs: the graphics interfaces its programs link, its
/// engine, anti-cheat, .NET and the other launchers it needs. Read from the Windows import tables
/// and the file names; nothing is executed.
struct GameAnalysis: Codable, Equatable {
    enum API: String, Codable, CaseIterable, Comparable {
        case legacy, d3d9, d3d10, d3d11, d3d12, vulkan, openGL

        var label: String {
            switch self {
            case .legacy: return "DirectX 7/8"
            case .d3d9: return "DirectX 9"
            case .d3d10: return "DirectX 10"
            case .d3d11: return "DirectX 11"
            case .d3d12: return "DirectX 12"
            case .vulkan: return "Vulkan"
            case .openGL: return "OpenGL"
            }
        }

        static func < (a: API, b: API) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
    }

    enum GameEngine: String, Codable {
        case unreal, unity, other
    }

    var apis: Set<API> = []
    var engine = GameEngine.other
    /// "Easy Anti-Cheat", "BattlEye": online play with them doesn't work on a Mac, and the game's way never changes by itself
    /// (AntiCheatEffect.locksWay). Whether one stops the game is AntiCheatWay.fileBlock's, after the profile lists.
    var antiCheat: [String] = []
    /// A .NET program (or a .NET launcher in front of the game): it needs Wine Mono.
    var usesDotNet = false
    /// Another company's launcher the game starts through ("Ubisoft Connect", "EA app", …).
    var launcher: String?
    /// Microsoft WebView2 draws some of its windows (login, news); under Wine they often stay empty.
    var usesWebView2 = false
    /// NVIDIA's DLSS library beside the game (nvngx_dlss.dll: Control, Overwatch). D3DMetal hands DLSS
    /// to MetalFX (D3DM_ENABLE_METALFX); four folders deep at most, like everything here, so Unreal's
    /// DLSS plugin further down isn't seen.
    var usesDLSS = false
    /// The names of the files in the game folder, lower case, without their folders, as deep as the look goes (four
    /// levels). A way rule's `files` condition asks these (WayRule.files): a rule can come with a newer list than this
    /// analysis, which is kept for the app's run, so the names are answered from here and the folder isn't read at every
    /// start. nil in what was kept before they were recorded, and for a folder with no files or with more than `fileNamesLimit` of them.
    var fileNames: Set<String>? = nil
    static let fileNamesLimit = 50_000
    /// Sony's PlayStation PC SDK, by the installer of its runtime in the game folder (GameEnvironment.byFiles).
    var bringsPlayStationSDK: Bool { fileNames?.contains("pspcsdkruntimeinstaller.msi") == true }
    /// The game's own DirectX 12 program beside the one the store starts, relative to the game
    /// folder (Control: Control.exe hands over to Control_DX11.exe, Control_DX12.exe lies beside
    /// it). D3DMetal starts it (GameProgram); the other layers have no DirectX 12 and keep the store's.
    var d3d12Program: String?
    /// The switch past the game's own launcher window (Play, Options, …), where its program knows one:
    /// Guardians of the Galaxy's gotg.exe takes -nolauncher (9.11.2026). Given at every start, not a way of its own.
    var launcherSwitch: String?
    /// The engine's version, major and minor ("4.26", "2017.4"), where the files say it (GameKind).
    var engineVersion: String?
    /// The libraries the game brings along ("physx3", "steamworks", …; GameKind.middleware).
    var middleware: [String] = []
    /// Where the files showed DirectX 12 (`d3d12Source`: "import", "text", "agility", "program"); nil without it.
    var d3d12From: String?
    /// Its program is a 64-bit one; nil when its header wasn't read.
    var is64Bit: Bool?
    /// A 32-bit game's own modules without NX_COMPAT in their PE header (the started program and the libraries beside
    /// it, names as in the folder). Wine turns DEP off for the whole process when it loads one (ntdll's loader,
    /// ProcessExecuteFlags; a 64-bit process ignores that), and every readable page below 4 GB becomes executable
    /// (force_exec_prot): under Rosetta each first write to such a page traps, which can stall a game for seconds
    /// (docs/KOMPATIBILITAET-0.4.md, section 5). Only knowledge for the log and the game test: nothing changes at a start.
    /// nil: not looked at (a 64-bit game, or its width unknown).
    var withoutNXCompat: [String]?
    /// "PunkBuster": anti-cheat that only matters online (AntiCheatEffect.onlinePlay). Said on the game's page; its way stays free.
    var antiCheatOnline: [String]? = nil
    /// Anti-cheat whose meaning on a Mac isn't set yet (AntiCheatEffect.unknown): only named in a problem report.
    var antiCheatUnknown: [String]? = nil

    /// Direct3D 10/11 is what DXMT and DXVK translate.
    var usesD3D11: Bool { apis.contains(.d3d10) || apis.contains(.d3d11) }
    var usesD3D9: Bool { apis.contains(.d3d9) || apis.contains(.legacy) }
    /// Nothing Nightforge can translate well: Direct3D 12 and no other way to draw.
    var onlyD3D12: Bool { apis == [.d3d12] }

    /// Arguments that make a game with both Direct3D 11 and 12 pick 11, which runs far better on a
    /// Mac. Only for engines whose switch is known.
    var preferD3D11Arguments: [String] {
        guard apis.contains(.d3d12), usesD3D11 else { return [] }
        switch engine {
        case .unreal: return ["-dx11"]
        case .unity: return ["-force-d3d11"]
        case .other: return []
        }
    }

    /// … and the ones that make it pick 12, for a player who picked D3DMetal for it (UE5 starts on 12
    /// by itself, UE4 and Unity on 11). Self-healing's D3DMetal way goes without, as before.
    var preferD3D12Arguments: [String] {
        guard apis.contains(.d3d12), usesD3D11 else { return [] }
        switch engine {
        case .unreal: return ["-dx12"]
        case .unity: return ["-force-d3d12"]
        case .other: return []
        }
    }

    /// "DirectX 11 · Unity" for the game's details and problem reports.
    var summary: String {
        var parts = [apis.sorted().map(\.label).joined(separator: ", ")]
        if engine == .unreal { parts.append("Unreal Engine") }
        if engine == .unity { parts.append("Unity") }
        if usesDotNet { parts.append(".NET") }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// The log's line, nil when there's nothing to say (64-bit, or every module has NX_COMPAT).
    var depLine: String? {
        guard let names = withoutNXCompat, !names.isEmpty else { return nil }
        return "32-bit, \(Self.listed(names)) without NX_COMPAT: Wine turns DEP off for the whole process (Rosetta: slow first writes)"
    }

    /// The game test's note, in German like its other notes.
    var depNote: String? {
        guard let names = withoutNXCompat, !names.isEmpty else { return nil }
        return "32 Bit, ohne NX_COMPAT: \(Self.listed(names)) – Wine schaltet DEP für den ganzen Prozess ab (unter Rosetta langsame erste Schreibzugriffe)"
    }

    /// At most four names, then how many more.
    static func listed(_ names: [String]) -> String {
        let shown = names.prefix(4).joined(separator: ", ")
        return names.count > 4 ? shown + " and \(names.count - 4) more" : shown
    }
}

extension GameAnalysis {
    /// Which of the places that showed DirectX 12 counts: the order of the look – a program's imports, the program's
    /// text, the Agility SDK, a program of its own (Just Cause 4 and Overwatch against Guardians, docs/ENTWURF-SMARTER-START.md 2.4).
    static func d3d12Source(_ found: Set<String>) -> String? {
        ["import", "text", "agility", "program"].first(where: found.contains)
    }

    /// Looks at the program Steam starts (`launchExecutable`, relative to the game folder), the
    /// engine binaries next to it and, for Unreal's small starter programs, the real game program.
    /// `detection`: the anti-cheat and launcher rules from FileDetectionRuleSets (the profile list's, else the app's own copy; a test hands in its own).
    static func analyze(installDir: URL, launchExecutable: String?, detection: FileDetection? = FileDetection.current) -> GameAnalysis {
        let fm = FileManager.default
        var analysis = GameAnalysis()
        let contents = scan(installDir)
        let programs = contents.programs
        var targets: [URL] = []
        if let launchExecutable {
            let relative = launchExecutable.replacingOccurrences(of: "\\", with: "/")
            targets.append(installDir.appendingPathComponent(relative))
        }
        targets += programs.filter { $0.lastPathComponent.lowercased().contains("-shipping") }
        // Steam may start a launcher that draws nothing itself; then the biggest program is the game.
        let fallback = targets.count
        let largest = programs.max(by: { size($0) < size($1) })
        if let largest { targets.append(largest) }

        var engineLibraries: [URL] = []
        // Direct3D 12's Agility SDK ships as D3D12Core.dll in a folder next to the game. It says the
        // game can draw with Direct3D 12, not that it does nothing else: what its programs link
        // still decides the rest, so it's only added at the end (Overwatch.exe links nothing but
        // Overwatch_loader.dll, which links Direct3D 11 – taken for a pure DirectX 12 game, it ran
        // on D3DMetal alone, 1.11.2026).
        var agilitySDK = false
        var linked = Set<String>()
        var d3d12Found = Set<String>()
        for (index, file) in targets.enumerated() where fm.fileExists(atPath: file.path) {
            if index == fallback, !analysis.apis.isEmpty || analysis.engine == .unity { break }
            guard let imports = PEImports.dlls(of: file) else { continue }
            linked.formUnion(imports)
            let folder = file.deletingLastPathComponent()
            analysis.apis.formUnion(imports.compactMap(api(forDLL:)))
            if imports.contains(where: { api(forDLL: $0) == .d3d12 }) { d3d12Found.insert("import") }
            if imports.contains("mscoree.dll") { analysis.usesDotNet = true }
            // The game's own big libraries can be where it draws (Source's engine.dll and the like);
            // upscalers and SDKs link every graphics interface they support, so they don't count.
            engineLibraries += imports
                .filter { dll in !middleware.contains { dll.hasPrefix($0) } && !dll.hasPrefix("api-ms-") }
                .compactMap { existingFile(folder.appendingPathComponent($0)) }
                .filter { size($0) > 3_000_000 }
            if ["D3D12/D3D12Core.dll", "D3D12Core.dll"].contains(where: { existingFile(folder.appendingPathComponent($0)) != nil }) {
                agilitySDK = true
            }
            if existingFile(folder.appendingPathComponent("UnityPlayer.dll")) != nil || hasUnityData(file) { analysis.engine = .unity }
        }
        if analysis.engine == .unity {
            // UnityPlayer.dll links every interface Unity has; the game uses Direct3D 11 unless its
            // build carries Direct3D 12 (the D3D12 folder found above).
            analysis.apis.formUnion([.d3d11])
            analysis.apis.subtract([.openGL])
        } else if analysis.apis.isEmpty {
            for library in engineLibraries.prefix(6) {
                let found = (PEImports.dlls(of: library) ?? []).compactMap(api(forDLL:))
                analysis.apis.formUnion(found)
                if found.contains(.d3d12) { d3d12Found.insert("import") }
            }
        }
        // Source games (Left 4 Dead 2, Team Fortress 2, …) load their renderer at run time from
        // bin/shaderapi*.dll, so no import names it; Direct3D 9 is the one they use.
        if analysis.apis.isEmpty, contents.hasItem(named: "shaderapidx9.dll") {
            analysis.apis.insert(.d3d9)
        }
        // Still nothing: the game's own libraries beside its programs, whatever their size – some engines keep
        // their renderer in a small one, linked by another (Alan Wake: d3d_f_Win32.dll, 190 KB, links Direct3D 9;
        // taken for a game that shows nothing, it started on D3DMetal, which has no Direct3D 9; 11.11.2026). Not
        // the graphics DLLs themselves: DXVK's copies lie beside a game that runs on it (Engine.placeDXVK).
        if analysis.apis.isEmpty, analysis.engine != .unity {
            let folders = Set(targets.filter { fm.fileExists(atPath: $0.path) }.map { $0.deletingLastPathComponent() })
            let beside = folders.flatMap { (try? fm.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? [] }
                .filter { file in
                    let name = file.lastPathComponent.lowercased()
                    return name.hasSuffix(".dll") && !middleware.contains(where: name.hasPrefix) && !name.hasPrefix("api-ms-")
                        && api(forDLL: name) == nil && !graphicsLayerDLLs.contains(name)
                }
                .sorted { $0.path < $1.path }
            for library in beside.prefix(64) {
                let found = (PEImports.dlls(of: library) ?? []).compactMap(api(forDLL:))
                analysis.apis.formUnion(found)
                if found.contains(.d3d12) { d3d12Found.insert("import") }
            }
            // … or what the small ones name in their text: a renderer loaded by name (d3d_f_Win32.dll holds
            // "D3D9.DLL" and "Direct3DCreate9", and links neither).
            if analysis.apis.isEmpty {
                for library in beside.filter({ size($0) <= 8 << 20 }).prefix(24) {
                    let found = ProgramText.apis(in: library)
                    analysis.apis.formUnion(found)
                    if found.contains(.d3d12) { d3d12Found.insert("text") }
                }
            }
        }
        // No import table says anything: a copy protection hides it, or the renderer is loaded at run
        // time. The program's own text still names what it can draw with (Guardians of the Galaxy and
        // GTA V Enhanced, 9.11.2026: nothing detected, so they started on DXMT, which has no DirectX 12).
        if analysis.apis.isEmpty, analysis.engine != .unity, let largest {
            let found = ProgramText.apis(in: largest)
            analysis.apis.formUnion(found)
            if found.contains(.d3d12) { d3d12Found.insert("text") }
        }
        // Still nothing: the programs and libraries beside the started one. The store may start a launcher that links
        // nothing (Batman: BmLauncher.exe, the game is ShippingPC-BmGame.exe beside it), and a renderer can sit in a big
        // library that only names its interfaces (Kingdom Come: WHGame.dll, 47 MB).
        if analysis.apis.isEmpty, analysis.engine != .unity {
            let folders = Set(targets.filter { fm.fileExists(atPath: $0.path) }.map { $0.deletingLastPathComponent() })
            if let (found, source) = apisBeside(folders) {
                analysis.apis.formUnion(found)
                if found.contains(.d3d12) { d3d12Found.insert(source) }
            }
        }
        if agilitySDK {
            analysis.apis.insert(.d3d12)
            d3d12Found.insert("agility")
        }
        // Programs of its own for DirectX 11 and 12 beside the store's: the game draws each there,
        // whatever libraries hold its renderer (Control's sit in DLLs the look above doesn't reach).
        if let started = targets.first(where: { fm.fileExists(atPath: $0.path) }) {
            if let d3d12 = d3d12Program(near: started, in: installDir) {
                analysis.d3d12Program = d3d12
                analysis.apis.insert(.d3d12)
                d3d12Found.insert("program")
            }
            if program(named: "dx11|d3d11", near: started, in: installDir) != nil { analysis.apis.insert(.d3d11) }
        }
        if analysis.engine == .other, programs.contains(where: { $0.lastPathComponent.lowercased().contains("-win64-shipping") })
            || fm.fileExists(atPath: installDir.appendingPathComponent("Engine/Binaries").path) {
            analysis.engine = .unreal
        }
        // Unreal Engine 3 keeps Binaries beside Engine and its game in <Name>Game/CookedPC… (Batman: Arkham Asylum,
        // Dishonored; 11.11.2026): no Engine/Binaries and no -Win64-Shipping program to know it by.
        var unreal3 = false
        if analysis.engine == .other, contents.paths.contains("engine/config"), contents.paths.contains("binaries"),
           contents.paths.contains(where: { $0.split(separator: "/").count == 2 && $0.contains("game/cookedpc") }) {
            analysis.engine = .unreal
            unreal3 = true
        }
        if let started = targets.first(where: { fm.fileExists(atPath: $0.path) }) {
            analysis.launcherSwitch = ProgramText.launcherSwitch(in: started)
        }
        analysis.d3d12From = analysis.apis.contains(.d3d12) ? d3d12Source(d3d12Found) : nil
        // Anti-cheat and launchers by the rule file and Nightforge's own names; the rule file's launcher first, the own list after.
        let found = detection?.find(in: contents.ruleInput) ?? FileDetection.Found()
        let cheats = AntiCheatSystem.found(ruleNames: found.antiCheat, has: contents.hasItem(named:))
        analysis.antiCheat = cheats.filter(\.locksWay).map(\.name)
        let online = cheats.filter { $0.effect == .onlinePlay }.map(\.name)
        analysis.antiCheatOnline = online.isEmpty ? nil : online
        let unknown = cheats.filter { $0.effect == .unknown }.map(\.name)
        analysis.antiCheatUnknown = unknown.isEmpty ? nil : unknown
        // Before both the store's own word: an entry that is a launcher's address starts nothing else.
        analysis.launcher = launchExecutable.flatMap(launcher(ofEntry:)) ?? found.launchers.first.map(FileDetection.launcherName)
            ?? launchers.first { $0.paths.contains(where: contents.has) }?.name
        analysis.usesWebView2 = contents.hasItem(named: "webview2loader.dll")
        analysis.usesDLSS = contents.hasItem(named: "nvngx_dlss.dll")
        analysis.fileNames = !contents.fileNames.isEmpty && contents.fileNames.count <= fileNamesLimit ? contents.fileNames : nil
        // The game's sort (GameKind): what it brings along, its program's width, its engine's version.
        analysis.middleware = GameKind.middleware(in: linked.union(contents.paths.map { ($0 as NSString).lastPathComponent }))
        let program = largest ?? targets.first { fm.fileExists(atPath: $0.path) }
        let facts = program.flatMap(PEImports.facts(of:))
        analysis.is64Bit = facts?.is64Bit
        if analysis.is64Bit == false {
            let started = targets.filter { fm.fileExists(atPath: $0.path) }
            analysis.withoutNXCompat = withoutNXCompat(programs: Array(started.prefix(1)) + (program.map { [$0] } ?? []))
        }
        switch analysis.engine {
        case .unreal: analysis.engineVersion = GameKind.unrealVersion(facts?.fileVersion) ?? (unreal3 ? "3" : nil)
        case .unity:
            // The started program's own data folder first: The Forest has three (its own on Unity 5.6, its VR
            // build's on 2017.4).
            let started = targets.first { fm.fileExists(atPath: $0.path) }
            let own = started.flatMap { program in
                ["globalgamemanagers", "data.unity3d"].lazy.map {
                    program.deletingLastPathComponent()
                        .appendingPathComponent(program.deletingPathExtension().lastPathComponent + "_Data").appendingPathComponent($0)
                }.first { fm.fileExists(atPath: $0.path) }
            }
            analysis.engineVersion = (own ?? contents.unityData).flatMap(head).flatMap(GameKind.unityVersion(inHead:))
        case .other: break
        }
        return analysis
    }

    /// Whether anti-cheat that fixes the game's way lies in its folder (AntiCheatEffect.locksWay; the rule file and
    /// Nightforge's own names, AntiCheatSystem.ownFiles), for a game no list knows about. Not PunkBuster: it only matters
    /// online, and a file alone mustn't keep an old game from its way rules (13.12.2026).
    static func hasAntiCheatFiles(in installDir: URL, detection: FileDetection? = FileDetection.current) -> Bool {
        let contents = scan(installDir)
        let found = detection?.find(in: contents.ruleInput).antiCheat ?? []
        return AntiCheatSystem.found(ruleNames: found, has: contents.hasItem(named:)).contains(where: \.locksWay)
    }

    /// Launchers of other stores, recognised by files they leave in the game folder (paths are
    /// relative to it; a bare name may be anywhere). Nightforge's own names: the rule file's go first (FileDetection).
    private static let launchers: [(name: String, paths: [String])] = [
        // The 64-bit loaders, the 32-bit ones (Far Cry 3 has bin/upc_r1_loader.dll) and the installers Ubisoft's games leave
        // in their folder (UbisoftConnectInstaller.exe, UplayInstaller.exe).
        ("Ubisoft Connect", ["upc_r2_loader64.dll", "upc_r1_loader64.dll", "uplay_r1_loader64.dll", "uplay_r2_loader64.dll", "uplay_r164.dll",
                             "upc_r2_loader.dll", "upc_r1_loader.dll", "uplay_r1_loader.dll", "uplay_r2_loader.dll",
                             "ubisoftconnectinstaller.exe", "uplayinstaller.exe"]),
        ("EA app", ["__installer/installerdata.xml"]),
        ("Rockstar Games Launcher", ["playgtav.exe", "playrdr2.exe", "rockstar-games-launcher.exe"]),
        ("Paradox Launcher", ["launcher-settings.json"]),
    ]

    /// The launcher a store's launch entry goes to when it's an address instead of a program: Steam starts EA's games by
    /// "steam2ea://launchgame/<app ID>?platform=steam…", older ones by "link2ea://…". Nil for a program.
    static func launcher(ofEntry entry: String) -> String? {
        let entry = entry.lowercased()
        return ["steam2ea://", "link2ea://"].contains(where: entry.hasPrefix) ? "EA app" : nil
    }

    private static func api(forDLL dll: String) -> API? {
        switch dll {
        case "ddraw.dll", "d3d8.dll": return .legacy
        case "d3d9.dll": return .d3d9
        case "d3d10.dll", "d3d10_1.dll", "d3d10core.dll": return .d3d10
        case "d3d11.dll": return .d3d11
        case "d3d12.dll", "d3d12core.dll": return .d3d12
        case "vulkan-1.dll": return .vulkan
        case "opengl32.dll": return .openGL
        default:
            // D3DX is made for one Direct3D each: a game that links d3dx9_43.dll draws with Direct3D 9, also when
            // it loads d3d9.dll by name at run time (Alan Wake, 11.11.2026).
            if dll.hasPrefix("d3dx9_") { return .d3d9 }
            if dll.hasPrefix("d3dx10_") { return .d3d10 }
            if dll.hasPrefix("d3dx11_") { return .d3d11 }
            return nil
        }
    }

    /// Libraries games ship that link graphics interfaces for their own purposes (upscalers,
    /// overlays, SDKs), by name prefix.
    private static let middleware = [
        "sl.", "libxess", "nvngx", "gfsdk", "amd_", "ffx", "nvlowlatency", "openvr", "steam_api", "eossdk",
        "galaxy", "discord", "bink", "fmod", "physx", "nvapi", "d3dcompiler", "msvcp", "vcruntime", "ucrtbase",
        "msvcr", "d3dx", "xinput", "reshade",
    ]

    /// Graphics DLLs that aren't a game's own, though they may lie beside it: a layer's copies.
    private static let graphicsLayerDLLs: Set<String> = ["dxgi.dll", "winemetal.dll", "d3d10_1.dll", "d3d12core.dll", "nvapi64.dll"]

    /// The game folder a few levels deep (where Unity and Unreal put their programs).
    private struct Contents {
        /// Windows programs, without installers and crash reporters.
        var programs: [URL] = []
        /// Every file and folder, lower-cased and relative to the game folder.
        var paths = Set<String>()
        /// The names of its files (not folders), lower-cased.
        var fileNames = Set<String>()
        /// The same in the folder's order, a folder's with "/" at its end: what the rule file's rules are asked about.
        var ruleInput: [String] = []
        /// Unity's data file that begins with the engine's version (<Game>_Data/globalgamemanagers, or
        /// data.unity3d where the data is packed).
        var unityData: URL?

        /// `path` relative to the game folder, or a bare name anywhere in it.
        func has(_ path: String) -> Bool { path.contains("/") ? paths.contains(path) : hasItem(named: path) }
        func hasItem(named name: String) -> Bool { paths.contains(name) || paths.contains { $0.hasSuffix("/" + name) } }
    }

    /// Programs that aren't the game, by a part of their name: installers, crash reporters, anti-cheat services.
    private static let helpers = ["crash", "redist", "dxsetup", "vcredist", "setup", "installer", "unins", "easyanticheat", "beservice", "report"]

    /// Unity before 2017.2 has no UnityPlayer.dll, the engine is inside the program. The program's own data folder says
    /// so: `<Program>_Data/globalgamemanagers` (since 5.5) or `data.unity3d` (a packed build). Older ones (`mainData`)
    /// stay out: they may draw with Direct3D 9, which nothing here shows.
    private static func hasUnityData(_ program: URL) -> Bool {
        let data = program.deletingLastPathComponent()
            .appendingPathComponent(program.deletingPathExtension().lastPathComponent + "_Data")
        return ["globalgamemanagers", "data.unity3d"].contains { FileManager.default.fileExists(atPath: data.appendingPathComponent($0).path) }
    }

    /// Folders that hold what a store installs before the first start (.NET, DirectX, PhysX, Visual C++). A program in one
    /// is never the game, however big: the biggest program of Batman: Arkham Asylum was redist/PhysX_…_SystemSoftware.exe,
    /// Far Cry 3's Support/dotNetFramework/…/netfx35_ia64.exe (23.12.2026), and the game's width, engine version and
    /// text would have been read from it. Whole folder names only; the program a store starts counts wherever it lies.
    private static let installerFolders: Set<String> = [
        "redist", "redists", "redistributable", "redistributables", "_commonredist", "__installer", "commonredist",
        "directx", "dotnet", "dotnetfx", "dotnetframework", "vcredist", "vc_redist", "prerequisites", "prereqs", "installers",
    ]

    /// `path`: lowercase, relative to the game folder.
    static func inInstallerFolder(_ path: String) -> Bool {
        path.split(separator: "/").dropLast().contains { installerFolders.contains(String($0)) }
    }

    /// Tools that lie beside a game's program and link other DirectX than it draws with (UE3ShaderCompileWorker.exe links d3dx10).
    private static let tools = ["overlay", "worker", "compile", "editor"]

    /// The most files `apisBeside` opens, and the most bytes of text it reads (the analysis runs at the app's start).
    static let besideFileLimit = 48
    static let besideTextLimit = 128 << 20

    /// What DirectX the game's own programs and libraries show that lie straight in `folders` (not deeper): their imports
    /// first, else the interface names in their text. A file counts unless it is one the game brings along (`middleware`
    /// – EOS, Steam, the shader compiler, DLSS and the like link every interface they support – overlays, crash
    /// reporters, installers) or one of the graphics DLLs themselves. nil when nothing shows – or when the files
    /// disagree: Direct3D 9 in one and 10/11/12 in another, no file with both, is a game that ships a build for each
    /// (Far Cry 3: FC3.dll and FC3_d3d11.dll, picked by the program), and claiming either would be a guess.
    /// `source` says where it showed: "import" or "text".
    static func apisBeside(_ folders: Set<URL>) -> (found: Set<API>, source: String)? {
        let fm = FileManager.default
        var files: [URL] = []
        for folder in folders.sorted(by: { $0.path < $1.path }) {
            files += ((try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
                .filter { file in
                    let name = file.lastPathComponent.lowercased()
                    return ["exe", "dll"].contains(file.pathExtension.lowercased())
                        && !middleware.contains(where: name.hasPrefix) && !name.hasPrefix("api-ms-")
                        && !tools.contains(where: name.contains) && !helpers.contains(where: name.contains) && api(forDLL: name) == nil && !graphicsLayerDLLs.contains(name)
                }
                .sorted { $0.lastPathComponent.lowercased() < $1.lastPathComponent.lowercased() }
        }
        files = Array(files.prefix(besideFileLimit))
        // Each file's own set; the files that say nothing leave no entry.
        func settled(_ sets: [Set<API>]) -> Set<API>? {
            let sets = sets.filter { !$0.isEmpty }
            let all = sets.reduce(into: Set<API>()) { $0.formUnion($1) }
            guard !all.isEmpty else { return nil }
            let newer = all.subtracting([.d3d9, .legacy, .openGL, .vulkan])
            if all.contains(.d3d9), !newer.isEmpty, !sets.contains(where: { $0.contains(.d3d9) && !$0.isDisjoint(with: newer) }) {
                return nil
            }
            return all
        }
        let imported = files.map { Set((PEImports.dlls(of: $0) ?? []).compactMap(api(forDLL:))) }
        if imported.contains(where: { !$0.isEmpty }) {
            // Only the Direct3D family counts here; OpenGL or Vulkan beside a game's own DirectX is for tools.
            let sets = imported.map { $0.isDisjoint(with: [.legacy, .d3d9, .d3d10, .d3d11, .d3d12]) ? $0 : $0.subtracting([.openGL, .vulkan]) }
            return settled(sets).map { ($0, "import") }
        }
        var spent = 0
        var texts: [Set<API>] = []
        for file in files {
            guard let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size <= 64 << 20,
                  spent + size <= besideTextLimit else { continue }
            spent += size
            texts.append(ProgramText.apis(in: file))
        }
        return settled(texts).map { ($0, "text") }
    }

    /// How the crash reporters' programs begin that games and engines bring along: Unreal, Unity, Crashpad and Breakpad,
    /// CrashRpt, BugSplat, Sony's. By the whole beginning, not by "crash" in it: a game may be called that.
    static let crashReporters = [
        "crashreportclient", "unitycrashhandler", "crashpad_handler", "crashpad-handler", "breakpad", "crashsender", "bssndrpt",
        "crs-handler", "crs-uploader", "crashreporter", "crash_reporter", "crashhandler", "crash_handler", "crashuploader",
    ]

    /// The game's programs beside `program` (the one the store starts), relative to the game folder,
    /// by name – what a player can pick to start instead (GameOptions.program). Not installers and
    /// the like, nor the crash reporters a game brings (Sony's crs-handler beside God of War, 24.12.2026).
    static func programs(near program: URL, in installDir: URL) -> [String] {
        let folder = program.deletingLastPathComponent()
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { file in
                let name = file.lastPathComponent.lowercased()
                return file.pathExtension.lowercased() == "exe" && !helpers.contains(where: name.contains)
                    && !crashReporters.contains(where: name.hasPrefix)
            }
            .compactMap { relative($0, to: installDir) }
            .sorted { $0.lowercased() < $1.lowercased() }
    }

    /// The program beside `program` named for DirectX 12 ("Control_DX12.exe", "Game-D3D12.exe"),
    /// relative to the game folder; nil when there's none.
    static func d3d12Program(near program: URL, in installDir: URL) -> String? {
        self.program(named: "dx12|d3d12", near: program, in: installDir)
    }

    /// The program beside `program` with one of `tags` ("dx12|d3d12") as a word of its name.
    private static func program(named tags: String, near program: URL, in installDir: URL) -> String? {
        guard let tag = try? Regex("(^|[^a-z0-9])(\(tags))($|[^a-z0-9])") else { return nil }
        return programs(near: program, in: installDir).first { path in
            let name = (path as NSString).lastPathComponent.lowercased().replacingOccurrences(of: ".exe", with: "")
            return name.firstMatch(of: tag) != nil
        }
    }

    /// `file`'s path inside `dir` ("Binaries/Win64/Game.exe"); nil when it lies elsewhere.
    private static func relative(_ file: URL, to dir: URL) -> String? {
        let base = dir.standardizedFileURL.path + "/"
        let path = file.standardizedFileURL.path
        return path.hasPrefix(base) ? String(path.dropFirst(base.count)) : nil
    }

    /// The modules of `programs` and the libraries beside them (at most `limit` per folder, by name) whose PE header
    /// lacks NX_COMPAT, by file name, each once. Only headers are read: a few hundred bytes a file.
    static func withoutNXCompat(programs: [URL], limit: Int = 256) -> [String] {
        let fm = FileManager.default
        var files: [URL] = []
        for program in programs where !files.contains(program) { files.append(program) }
        for folder in Set(programs.map { $0.deletingLastPathComponent() }).sorted(by: { $0.path < $1.path }) {
            let libraries = ((try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension.lowercased() == "dll" }
                .sorted { $0.lastPathComponent.lowercased() < $1.lastPathComponent.lowercased() }
            files += libraries.prefix(limit)
        }
        var seen = Set<String>()
        return files.compactMap { file in
            let name = file.lastPathComponent
            guard seen.insert(name.lowercased()).inserted, PEImports.nxCompat(of: file) == false else { return nil }
            return name
        }
    }

    private static func scan(_ dir: URL) -> Contents {
        var contents = Contents()
        guard let files = FileManager.default.enumerator(
            at: dir, includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return contents }
        let base = dir.standardizedFileURL.path.count + 1
        for case let file as URL in files {
            if files.level > 4 { files.skipDescendants(); continue }
            let path = String(file.standardizedFileURL.path.dropFirst(base)).lowercased()
            contents.paths.insert(path)
            let isFolder = (try? file.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            contents.ruleInput.append(isFolder ? path + "/" : path)
            if !isFolder, contents.fileNames.count <= fileNamesLimit { contents.fileNames.insert(file.lastPathComponent.lowercased()) }
            let name = file.lastPathComponent.lowercased()
            let installers = path.hasPrefix("_commonredist") || path.hasPrefix("__installer") || inInstallerFolder(path)
            if name.hasSuffix(".exe"), !installers, !helpers.contains(where: name.contains) { contents.programs.append(file) }
            if path.contains("_data/"), name == "globalgamemanagers" || (name == "data.unity3d" && contents.unityData == nil) {
                contents.unityData = file
            }
        }
        return contents
    }

    private static func size(_ file: URL) -> Int {
        (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    }

    /// A file's first 4 KB.
    private static func head(_ file: URL) -> Data? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        return try? handle.read(upToCount: 4096)
    }

    /// Windows file names ignore case; the Mac's disk usually does too, but not always.
    private static func existingFile(_ url: URL) -> URL? {
        let fm = FileManager.default
        if fm.fileExists(atPath: url.path) { return url }
        let folder = url.deletingLastPathComponent()
        let name = url.lastPathComponent.lowercased()
        return (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil))?
            .first { $0.lastPathComponent.lowercased() == name }
    }
}

/// What a Windows program's own text names, for one whose import table says nothing. Read in pieces,
/// so a drive pulled out only ends the look.
enum ProgramText {
    private static let names: [(text: String, api: GameAnalysis.API)] = [
        ("d3d12.dll", .d3d12), ("D3D12CreateDevice", .d3d12),
        ("d3d11.dll", .d3d11), ("D3D11CreateDevice", .d3d11),
        ("d3d10.dll", .d3d10),
        ("d3d9.dll", .d3d9), ("Direct3DCreate9", .d3d9),
        ("vulkan-1.dll", .vulkan),
        ("opengl32.dll", .openGL),
    ]

    /// A program that names DirectX 11 or 12 draws with those: the other interfaces it names are for
    /// overlays and tools.
    static func apis(in file: URL) -> Set<GameAnalysis.API> {
        let seen = find(names.map(\.text), in: file)
        let found = Set(names.filter { seen.contains($0.text) }.map(\.api))
        let direct = found.intersection([.d3d11, .d3d12])
        return direct.isEmpty ? found : direct
    }

    /// The switches past a game's own launcher window that programs are known to take, as they
    /// spell them (Guardians of the Galaxy: "-nolauncher" and "-NoLauncher" in gotg.exe).
    static let launcherSwitches = ["-nolauncher", "-NoLauncher"]

    /// The switch, in the first spelling the program holds; nil when it holds none. Not in programs over
    /// 2 GB: read in full once per game and app run, a bigger one costs more than a launcher window.
    static func launcherSwitch(in file: URL) -> String? {
        guard let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size <= 2 << 30 else { return nil }
        let seen = find(launcherSwitches, in: file)
        return launcherSwitches.first(where: seen.contains)
    }

    /// Which of `texts` the file holds, read in 16 MB pieces.
    static func find(_ texts: [String], in file: URL) -> Set<String> {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return [] }
        defer { try? handle.close() }
        var found = Set<String>()
        var tail = Data()  // a name across two pieces
        var reading = true
        while reading, found.count < texts.count {
            autoreleasepool {
                guard let piece = try? handle.read(upToCount: 16 << 20), !piece.isEmpty else {
                    reading = false
                    return
                }
                let window = tail + piece
                window.withUnsafeBytes { bytes in
                    guard let base = bytes.baseAddress else { return }
                    for text in texts where !found.contains(text) {
                        if text.withCString({ memmem(base, bytes.count, $0, strlen($0)) }) != nil { found.insert(text) }
                    }
                }
                tail = Data(window.suffix(32))
            }
        }
        return found
    }
}

/// The DLLs a Windows program loads at start or on first use (delay-load), from its PE headers.
enum PEImports {
    static func dlls(of file: URL) -> [String]? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        func read(_ offset: UInt64, _ count: Int) -> Data? {
            guard (try? handle.seek(toOffset: offset)) != nil else { return nil }
            return try? handle.read(upToCount: count)
        }

        guard let dos = read(0, 64), dos.count == 64, dos.u16(0) == 0x5A4D else { return nil }  // "MZ"
        let pe = UInt64(dos.u32(0x3C))
        guard let coff = read(pe, 24), coff.count == 24, coff.u32(0) == 0x4550 else { return nil }  // "PE\0\0"
        let sectionCount = Int(coff.u16(6))
        let optionalSize = Int(coff.u16(20))
        guard let optional = read(pe + 24, optionalSize), optional.count == optionalSize, optionalSize >= 96 else { return nil }
        let is64 = optional.u16(0) == 0x20B
        let directories = is64 ? 112 : 96
        let imageBase = is64 ? optional.u64(24) : UInt64(optional.u32(28))
        func directory(_ index: Int) -> UInt32 {
            let at = directories + index * 8
            return at + 8 <= optional.count ? optional.u32(at) : 0
        }

        guard let table = read(pe + 24 + UInt64(optionalSize), sectionCount * 40), table.count == sectionCount * 40 else { return nil }
        func fileOffset(_ rva: UInt32) -> UInt64? {
            for index in 0..<sectionCount {
                let at = index * 40
                let virtualSize = table.u32(at + 8), address = table.u32(at + 12)
                let rawSize = table.u32(at + 16), rawPointer = table.u32(at + 20)
                if rva >= address, rva < address &+ max(virtualSize, rawSize) {
                    return UInt64(rawPointer) + UInt64(rva - address)
                }
            }
            return nil
        }
        func name(at rva: UInt32) -> String? {
            guard rva != 0, let offset = fileOffset(rva), let bytes = read(offset, 128) else { return nil }
            let text = String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self).lowercased()
            return text.hasSuffix(".dll") || text.hasSuffix(".drv") ? text : nil
        }

        var names: [String] = []
        // Import descriptors: 20 bytes each, the DLL name's address at +12, ended by an empty one.
        if let start = fileOffset(directory(1)), directory(1) != 0, let block = read(start, 20 * 512) {
            var at = 0
            while at + 20 <= block.count, block.u32(at + 12) != 0 {
                if let dll = name(at: block.u32(at + 12)) { names.append(dll) }
                at += 20
            }
        }
        // Delay-load descriptors: 32 bytes each, the name at +4 (an address in old linkers).
        if let start = fileOffset(directory(13)), directory(13) != 0, let block = read(start, 32 * 256) {
            var at = 0
            while at + 32 <= block.count, block.u32(at + 4) != 0 {
                var rva = block.u32(at + 4)
                if block.u32(at) & 1 == 0, UInt64(rva) > imageBase { rva = UInt32(truncatingIfNeeded: UInt64(rva) - imageBase) }
                if let dll = name(at: rva) { names.append(dll) }
                at += 32
            }
        }
        return names
    }

    /// IMAGE_DLLCHARACTERISTICS_NX_COMPAT (0x0100) in the optional header's DllCharacteristics (at 70 in PE32 and
    /// PE32+); nil for a file that isn't a PE image.
    static func nxCompat(of file: URL) -> Bool? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        func read(_ offset: UInt64, _ count: Int) -> Data? {
            guard (try? handle.seek(toOffset: offset)) != nil else { return nil }
            return try? handle.read(upToCount: count)
        }
        guard let dos = read(0, 64), dos.count == 64, dos.u16(0) == 0x5A4D else { return nil }
        let pe = UInt64(dos.u32(0x3C))
        guard let coff = read(pe, 24), coff.count == 24, coff.u32(0) == 0x4550, coff.u16(20) >= 72,
              let optional = read(pe + 24, 72), optional.count == 72,
              [0x10B, 0x20B].contains(optional.u16(0))
        else { return nil }
        return optional.u16(70) & 0x0100 != 0
    }

    /// Whether a program is a 64-bit one, and the version in its version resource (VS_FIXEDFILEINFO's
    /// file version, four numbers) – found by its signature in the resource section, which is read up
    /// to 32 MB: icons come before it.
    static func facts(of file: URL) -> (is64Bit: Bool, fileVersion: [Int]?)? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        func read(_ offset: UInt64, _ count: Int) -> Data? {
            guard (try? handle.seek(toOffset: offset)) != nil else { return nil }
            return try? handle.read(upToCount: count)
        }
        guard let dos = read(0, 64), dos.count == 64, dos.u16(0) == 0x5A4D else { return nil }
        let pe = UInt64(dos.u32(0x3C))
        guard let coff = read(pe, 24), coff.count == 24, coff.u32(0) == 0x4550 else { return nil }
        let sectionCount = Int(coff.u16(6))
        let optionalSize = Int(coff.u16(20))
        guard let optional = read(pe + 24, optionalSize), optional.count == optionalSize, optionalSize >= 96 else { return nil }
        let is64 = optional.u16(0) == 0x20B
        let resources = (is64 ? 112 : 96) + 2 * 8
        guard resources + 8 <= optional.count, optional.u32(resources) != 0, sectionCount <= 96,
              let table = read(pe + 24 + UInt64(optionalSize), sectionCount * 40), table.count == sectionCount * 40
        else { return (is64, nil) }
        let rva = optional.u32(resources), size = Int(optional.u32(resources + 4))
        var offset: UInt64?
        for index in 0..<sectionCount {
            let at = index * 40
            let virtualSize = table.u32(at + 8), address = table.u32(at + 12)
            let rawSize = table.u32(at + 16), rawPointer = table.u32(at + 20)
            if rva >= address, rva < address &+ max(virtualSize, rawSize) { offset = UInt64(rawPointer) + UInt64(rva - address) }
        }
        guard let offset, let block = read(offset, min(size, 32 << 20)),
              let found = block.range(of: Data([0xBD, 0x04, 0xEF, 0xFE]))
        else { return (is64, nil) }
        let at = found.lowerBound - block.startIndex
        guard at + 16 <= block.count else { return (is64, nil) }
        let high = block.u32(at + 8), low = block.u32(at + 12)
        return (is64, [Int(high >> 16), Int(high & 0xFFFF), Int(low >> 16), Int(low & 0xFFFF)])
    }
}

private extension Data {
    func u16(_ at: Int) -> UInt16 {
        guard at + 2 <= count else { return 0 }
        return UInt16(self[startIndex + at]) | UInt16(self[startIndex + at + 1]) << 8
    }

    func u32(_ at: Int) -> UInt32 {
        guard at + 4 <= count else { return 0 }
        return UInt32(u16(at)) | UInt32(u16(at + 2)) << 16
    }

    func u64(_ at: Int) -> UInt64 {
        guard at + 8 <= count else { return 0 }
        return UInt64(u32(at)) | UInt64(u32(at + 4)) << 32
    }
}
