import CoreGraphics
import Foundation

/// Full screen on the screen a Windows game plays on. Unity and Unreal games remember the
/// resolution of their last start, and under Wine full screen at another size than the screen's is
/// a smaller window: a game first played on the MacBook comes up as a window on the TV. So before
/// every start the remembered size becomes the screen's – as long as the game is set to full screen.
/// A game the player put in a window keeps its window; a lower full-screen resolution, on the other
/// hand, only ever gave a smaller window under Wine, so nothing is lost there. A Unity game that has
/// no screen of its own yet starts in full screen (`unityPlan`).
///
/// Unity keeps its screen in the registry (HKCU\Software\<company>\<product>), Unreal in
/// GameUserSettings.ini. The registry rather than Unity's -screen-width/-screen-height arguments:
/// "Use Native" there lets the game take the screen the way Wine shows it, whatever Retina mode or
/// mirroring make of it, where arguments only carry fixed numbers. The prefix is the same for
/// every store, and arguments would also ride along in Steam's -applaunch, count as another way
/// in LaunchHealth and could clash with the player's own.
enum GameResolution {
    struct Size: Hashable, CustomStringConvertible {
        var width: Int
        var height: Int

        var description: String { "\(width)×\(height)" }
    }

    /// The screen as Wine shows it to games: in points, in pixels with Wine's Retina mode on.
    static func wineSize(points: Size, pixels: Size, retina: Bool) -> Size {
        retina ? pixels : points
    }

    /// Every connected display's size as Wine sees it, with Retina mode and without: a game's window
    /// at one of them is a full screen's, Nightforge's or the game's own, not one the player picked.
    static func screenSizes() -> [Size] {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &displays, &count) == .success else { return [] }
        return displays.prefix(Int(count)).flatMap { display -> [Size] in
            guard let mode = CGDisplayCopyDisplayMode(display), mode.width > 0, mode.height > 0 else { return [] }
            return [Size(width: mode.width, height: mode.height), Size(width: mode.pixelWidth, height: mode.pixelHeight)]
        }
    }

    /// The main display, where Wine opens full screen (GameDisplay has made the game's screen main
    /// by now). Mirrored, it's the mirror set's master, whose mode the whole set shows.
    static func mainScreen(retina: Bool) -> Size? {
        guard let mode = CGDisplayCopyDisplayMode(CGDisplayPrimaryDisplay(CGMainDisplayID())),
              mode.width > 0, mode.height > 0
        else { return nil }
        return wineSize(points: Size(width: mode.width, height: mode.height),
                        pixels: Size(width: mode.pixelWidth, height: mode.pixelHeight), retina: retina)
    }

    /// Before a Windows game starts on Nightforge's engine. `retina`: Wine's Retina mode for it.
    /// Never while the game runs: Wine holds the registry then, and the game writes its own
    /// settings back when it ends. `arguments`: the start's and the player's own for the game.
    static func fit(_ game: Game, profile: GameProfile? = nil, arguments: [String] = [], retina: Bool, wine: URL,
                    places: SaveTransfer.Places = SaveTransfer.Places.ofGames()) {
        guard !leftAlone.contains(game.gameID.key) else {
            GameLog.note("Resolution of \(game.name) left alone (resolutionFitOff)")
            return
        }
        guard let size = mainScreen(retina: retina) else { return }
        let marker = game.windowsFolderMarker
        // Its program by its Windows path, or one a launcher started by its bare name (GameProcesses.runsFrom).
        // Not while it runs – nor while that can't be told (no process list): Wine holds the registry then.
        guard let running = Engine.ownProcessesKnown(), !running.contains(where: { process in
            let command = process.command.lowercased()
            return command.contains(marker.lowercased())
                || command.contains(".exe") && GameProcesses.runsFrom([marker], command: command, cwd: GameProcesses.cwd(of: process.pid))
        }) else { return }
        var notes: [String] = []
        // user.reg on disk can lag the wineserver's copy by up to half a minute; the values a game
        // wrote when it ended a while ago are there.
        let registry = (try? String(contentsOf: places.prefix.appendingPathComponent("user.reg"), encoding: .utf8)) ?? ""
        // Arguments of the player's own that set the screen rule; a VR game's window only mirrors the headset.
        let modeStays = game.isVROnly || MacUnityScreen.setsScreen(arguments)
        for (key, version) in unityPrograms(installDir: game.installDir) {
            let mark = screenMark(game.gameID, key: key)
            let plan = unityPlan(dwordValues(inRegistry: registry, key: key), version: version, size: size, screens: screenSizes(),
                                 known: screenKnown(mark), modeStays: modeStays)
            if !plan.changes.isEmpty, !Engine.importRegistry(registryImport(key: key, values: plan.changes), wine: wine) { continue }
            noteScreen(mark, plan.next)
            guard !plan.changes.isEmpty else { continue }
            notes.append("\(key.split(separator: "\\").last ?? ""): \(plan.was.map { "\($0) → " } ?? "")\(size)")
        }
        // Eidos-Montréal's and Crystal Dynamics' games: Fullscreen, FullscreenWidth, FullscreenHeight.
        for key in screenKeys(inRegistry: registry, gameName: game.name) {
            let mark = screenMark(game.gameID, key: key), known = screenKnown(mark)
            let plan = screenPlan(dwordValues(inRegistry: registry, key: key), size: size, known: known)
            if !plan.changes.isEmpty, !Engine.importRegistry(registryImport(key: key, values: plan.changes), wine: wine) { continue }
            noteScreen(mark, plan.next)
            guard !plan.changes.isEmpty else { continue }
            notes.append("\(key.split(separator: "\\").last ?? ""): "
                         + (known == .waiting ? "no picture since the last time, again → " : plan.wasWindow ? "window → " : "") + "\(size)")
        }
        // A game whose profile says where it keeps its resolution (its own format).
        if let saved = profile?.resolution, let file = savedFile(saved, installDir: game.installDir, places: places),
           let text = try? String(contentsOf: file, encoding: .utf8),
           let fitted = savedFitted(text, saved, size: size),
           (try? fitted.write(to: file, atomically: true, encoding: .utf8)) != nil {
            notes.append("\(file.lastPathComponent): \(size)")
        }
        for file in unrealSettings(installDir: game.installDir, places: places) {
            guard let text = try? String(contentsOf: file, encoding: .utf8), let fitted = unrealFitted(text, size: size, screens: screenSizes()),
                  (try? fitted.write(to: file, atomically: true, encoding: .utf8)) != nil
            else { continue }
            notes.append("\(file.lastPathComponent): \(size)")
        }
        // In the game log, for problem reports and to see it happen.
        guard !notes.isEmpty else { return }
        let descriptor = open(GameLog.url.path, O_WRONLY | O_APPEND)
        guard descriptor >= 0 else { return }
        let log = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        try? log.write(contentsOf: Data(("info:  [nightforge] Full screen " + notes.joined(separator: ", ") + "\n").utf8))
    }

    /// The file a profile names for the game's resolution, if it lies in its root (the game folder or
    /// a Windows one) with the links on the way resolved (Engine.isInside): a folder the game links
    /// elsewhere isn't written through, the atomic write would land at the link's end.
    static func savedFile(_ saved: GameProfile.SavedResolution, installDir: URL, places: SaveTransfer.Places) -> URL? {
        guard let base = saved.root.map({ SaveTransfer.windowsRoot($0, places) }) ?? installDir else { return nil }
        let file = base.appendingPathComponent(saved.path).standardizedFileURL
        return Engine.isInside(file, base) ? file : nil
    }

    // MARK: - Unity

    /// The registry keys of the Unity programs in a game folder: Software\<company>\<product>, as
    /// <Program>_Data/app.info names them.
    static func unityKeys(installDir: URL) -> [String] { unityPrograms(installDir: installDir).map(\.key) }

    /// Each such key once, with the major version of the Unity that built the program (5, 2017, 6000); nil where it can't be read.
    static func unityPrograms(installDir: URL) -> [(key: String, version: Int?)] {
        var programs: [String: Int?] = [:]
        for data in unityDataFolders(installDir: installDir) {
            guard let info = try? String(contentsOf: data.appendingPathComponent("app.info"), encoding: .utf8), let key = unityKey(appInfo: info),
                  programs[key] == nil else { continue }
            programs[key] = .some(UnityDialog.unityVersion(dataFolder: data)?.major)
        }
        return programs.keys.sorted().map { ($0, programs[$0]!) }
    }

    /// A game folder's <Program>_Data folders: next to the program, which some games keep one folder down.
    static func unityDataFolders(installDir: URL) -> [URL] {
        let fm = FileManager.default
        let top = (try? fm.contentsOfDirectory(at: installDir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        let folders = top + top.flatMap { folder in
            folder.lastPathComponent.hasSuffix("_Data") ? []
                : (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        }
        return folders.filter { $0.lastPathComponent.hasSuffix("_Data") }
    }

    /// "Team17\nOvercooked2" → Software\Team17\Overcooked2, "Röki" as the game writes it (`Engine.registryFile` carries such
    /// letters). Nil for names a .reg file can't carry safely and for keys a game has no business in.
    static func unityKey(appInfo text: String) -> String? {
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        guard lines.count >= 2 else { return nil }
        let names = lines.prefix(2)
        guard names.allSatisfy(Engine.isPlainProgramName) else { return nil }
        let key = "Software\\" + names.joined(separator: "\\")
        return Engine.isAllowedRegistryKey("HKEY_CURRENT_USER\\" + key) ? key : nil
    }

    /// "Screenmanager Resolution Width_h182942802" → "Screenmanager Resolution Width". Unity puts a
    /// hash of the name behind it, the same in every game (`unityName`).
    static func unityBase(_ name: String) -> String {
        guard let marker = name.range(of: "_h", options: .backwards) else { return name }
        let hash = name[marker.upperBound...]
        return !hash.isEmpty && hash.allSatisfy(\.isASCII) && hash.allSatisfy(\.isNumber) ? String(name[..<marker.lowerBound]) : name
    }

    /// "Screenmanager Resolution Width" → "Screenmanager Resolution Width_h182942802", for a game that has stored nothing
    /// yet: Bernstein's hash of the name (times 33, xor), which gives every number in the registries read so far.
    static func unityName(_ base: String) -> String {
        "\(base)_h\(base.utf8.reduce(UInt32(5381)) { ($0 &* 33) ^ UInt32($1) })"
    }

    /// What a Unity game's remembered screen needs for full screen at `size`: only when it's set to
    /// full screen (Unity 2018 and later: "Fullscreen mode" 0 exclusive, 1 full-screen window, 3 a
    /// window; before: "Is Fullscreen mode" 1), only values the game wrote itself, only those that
    /// differ. "Use Native" makes Unity take the screen's own size, the width and height count where
    /// a Unity has no such value.
    static func unityChanges(_ values: [String: UInt32], size: Size) -> [String: UInt32] {
        func names(_ base: String) -> [String] { values.keys.filter { unityBase($0) == base }.sorted() }
        let fullScreen: Bool
        if let mode = names("Screenmanager Fullscreen mode").first {
            fullScreen = values[mode]! <= 1
        } else if let mode = names("Screenmanager Is Fullscreen mode").first {
            fullScreen = values[mode]! == 1
        } else {
            return [:]
        }
        guard fullScreen, size.width > 0, size.height > 0 else { return [:] }
        var changes: [String: UInt32] = [:]
        let wanted: [(String, UInt32)] = [("Screenmanager Resolution Width", UInt32(size.width)),
                                          ("Screenmanager Resolution Height", UInt32(size.height)),
                                          ("Screenmanager Resolution Use Native", 1)]
        for (base, value) in wanted {
            for name in names(base) where values[name] != value { changes[name] = value }
        }
        return changes
    }

    /// What to write before a Unity game starts, and what is known of its key (`ScreenKnown`) once that's done.
    ///
    /// **No mode of its own yet, the first start.** Unity then takes the build's default, and that can be a window:
    /// EARTHLOCK (Unity 5.6) came up as 1512×982 with a title bar over the MacBook's 1512×982 (31.12.2026) and kept that.
    /// So the mode is written beforehand, not given as `-screen-fullscreen 1` as Mac versions get it (MacUnityScreen):
    /// arguments ride along in Steam's -applaunch, where they'd drop the launch option the player chose
    /// (SteamLaunchChoice.keepsArguments) and reach none of the options that take none, and the start ladder would count
    /// them as another way. What keeps MacUnityScreen from the preferences doesn't hold here: every Unity up to 2017
    /// has the same key and names, and compares nothing. From 2018 on Unity drops a stored mode whose "… Default" isn't
    /// the build's, which Nightforge can't read. So the default goes along as a window (3): where that's the build's,
    /// the mode written stays; where it isn't, Unity goes back to a build's default that is no window. A Unity whose
    /// version can't be read gets nothing. The key stays unknown: should the game open its window after all, that
    /// picture isn't the player's choice, and the next start mends it.
    ///
    /// **A window nobody picked** is as large as a display (`screens`, `fillsScreen`), before any start in full screen showed a picture
    /// (`.seen`): it becomes full screen, once. From then on a window is the player's for good (`.seen` stays, unlike in
    /// `screenPlan`). One of another size is left alone.
    ///
    /// `modeStays`: arguments set the screen, or it's a VR game – only a full screen's size is kept right.
    static func unityPlan(_ values: [String: UInt32], version: Int?, size: Size, screens: [Size], known: ScreenKnown?,
                          modeStays: Bool = false) -> (changes: [String: UInt32], next: ScreenKnown?, was: String?) {
        let newer = "Screenmanager Fullscreen mode", older = "Screenmanager Is Fullscreen mode"
        func stored(_ base: String) -> String? { values.keys.sorted().first { unityBase($0) == base } }
        guard size.width > 0, size.height > 0 else { return ([:], known, nil) }
        guard let mode = stored(newer) ?? stored(older) else {
            guard let version, !modeStays else { return ([:], known, nil) }
            var first = ["Screenmanager Resolution Width": UInt32(size.width), "Screenmanager Resolution Height": UInt32(size.height)]
            if version < 2018 {
                first[older] = 1
            } else {
                first.merge([newer: 1, newer + " Default": 3, "Screenmanager Resolution Use Native": 1]) { _, new in new }
            }
            return (Dictionary(uniqueKeysWithValues: first.map { (stored($0.key) ?? unityName($0.key), $0.value) }), known, "first start")
        }
        let isWindow = unityBase(mode) == newer ? values[mode]! > 1 : values[mode] != 1
        if isWindow {
            guard !modeStays, known != .seen, let window = unityWindow(values), fillsScreen(window, screens) else { return ([:], known, nil) }
        }
        var full = values
        if isWindow { full[mode] = 1 }  // Unity 2018 and later: the full-screen window, no switch of the Mac's mode
        var changes = unityChanges(full, size: size)
        // No picture since the last start: user.reg may not have the window yet that start left (see `screenPlan`).
        if isWindow || known == .waiting { changes[mode] = full[mode] }
        return (changes, known == .seen ? .seen : .waiting, isWindow ? "window" : unitySize(values)?.description)
    }

    /// As wide as a display and as high, or short of it by no more than the menu bar and the window's title take: Cat Quest's first
    /// window on a 1920×1080 TV was 1920×1018 inside (1.1.2027). That's 6 % there and about 7 % on a MacBook; 1920×1080 on a
    /// 1920×1200 display is short by 10 % and a size somebody may have picked.
    static func fillsScreen(_ window: Size, _ screens: [Size]) -> Bool {
        screens.contains { $0.width == window.width && window.height <= $0.height && ($0.height - window.height) * 100 <= $0.height * 8 }
    }

    /// The size of a Unity game's window: newer ones keep it beside the full screen's (Unity 6: "Resolution Window Width").
    static func unityWindow(_ values: [String: UInt32]) -> Size? {
        func value(_ base: String) -> UInt32? { values.first { unityBase($0.key) == base }?.value }
        guard let width = value("Screenmanager Resolution Window Width"), let height = value("Screenmanager Resolution Window Height") else {
            return unitySize(values)
        }
        return Size(width: Int(width), height: Int(height))
    }

    /// The size a Unity game remembers, for the log.
    static func unitySize(_ values: [String: UInt32]) -> Size? {
        func value(_ base: String) -> UInt32? { values.first { unityBase($0.key) == base }?.value }
        guard let width = value("Screenmanager Resolution Width"), let height = value("Screenmanager Resolution Height") else { return nil }
        return Size(width: Int(width), height: Int(height))
    }

    /// A .reg file's section setting `values` as DWORDs under HKEY_CURRENT_USER\`key`.
    static func registryImport(key: String, values: [String: UInt32]) -> String {
        "[HKEY_CURRENT_USER\\\(key)]\n" + values.keys.sorted()
            .map { Engine.regString($0) + "=dword:" + String(format: "%08x", values[$0]!) }.joined(separator: "\n")
    }

    /// The DWORD values of `key` ("Software\Team17\Overcooked2", any case) in a Wine registry file
    /// (user.reg): keys and names there are escaped (`\\`, `\"`, `\x…`).
    static func dwordValues(inRegistry text: String, key: String) -> [String: UInt32] {
        var values: [String: UInt32] = [:]
        var inKey = false
        for line in text.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("[") {
                if inKey { break }  // a key's values all follow its header
                let (name, end) = registryString(line.dropFirst(), until: "]")
                inKey = end != nil && name.caseInsensitiveCompare(key) == .orderedSame
                continue
            }
            guard inKey, line.hasPrefix("\"") else { continue }
            let (name, end) = registryString(line.dropFirst(), until: "\"")
            guard let end, line[end...].hasPrefix("=dword:"),
                  let value = UInt32(line[end...].dropFirst("=dword:".count).trimmingCharacters(in: .whitespaces), radix: 16)
            else { continue }
            values[name] = value
        }
        return values
    }

    /// The escaped text up to an unescaped `end`, and where the rest begins (nil without `end`).
    private static func registryString(_ text: Substring, until end: Character) -> (String, Substring.Index?) {
        var result = ""
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            index = text.index(after: index)
            if character == end { return (result, index) }
            guard character == "\\", index < text.endIndex else {
                result.append(character)
                continue
            }
            let escaped = text[index]
            index = text.index(after: index)
            switch escaped {
            case "x":
                // Up to four hex digits: a character outside ASCII.
                var digits = ""
                while digits.count < 4, index < text.endIndex, text[index].isHexDigit {
                    digits.append(text[index])
                    index = text.index(after: index)
                }
                if let code = UInt32(digits, radix: 16), let scalar = Unicode.Scalar(code) { result.unicodeScalars.append(scalar) }
            case "n": result.append("\n")
            case "r": result.append("\r")
            case "t": result.append("\t")
            default: result.append(escaped)
            }
        }
        return (result, nil)
    }

    // MARK: - A profile's own format

    /// A game's own resolution file (`GameProfile.resolution`) set to `size` when it's set to full
    /// screen at another size: one the screen lacks the game can't get ("Failed to change display
    /// mode"), and one it has Wine gives back as soon as the game loses the front – Mafia II at
    /// 1920×1080 sat in the corner of a 2560×1440 monitor on 1.11. A window stays as the player
    /// chose. Nil when nothing changes.
    static func savedFitted(_ text: String, _ saved: GameProfile.SavedResolution, size: Size) -> String? {
        guard size.width > 0, size.height > 0 else { return nil }
        let on = Set((saved.fullscreenOn ?? ["1"]).map { $0.lowercased() })
        func needs(width: String?, height: String?, fullscreen: String?) -> Bool {
            guard let width = width.flatMap(Int.init), let height = height.flatMap(Int.init) else { return false }
            let stored = Size(width: width, height: height)
            return (fullscreen.map { on.contains($0.lowercased()) } ?? true) && stored != size
        }
        if let fields = saved.fields {
            // The first line with values; the line end it had stays.
            var lines = text.components(separatedBy: "\n")
            guard let index = lines.firstIndex(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { return nil }
            let carriage = lines[index].hasSuffix("\r")
            var values = lines[index].trimmingCharacters(in: .whitespacesAndNewlines)
                .split(whereSeparator: \.isWhitespace).map(String.init)
            guard max(fields.width, fields.height, fields.fullscreen ?? 0) < values.count,
                  needs(width: values[fields.width], height: values[fields.height], fullscreen: fields.fullscreen.map { values[$0] })
            else { return nil }
            values[fields.width] = String(size.width)
            values[fields.height] = String(size.height)
            lines[index] = values.joined(separator: " ") + (carriage ? "\r" : "")
            return lines.joined(separator: "\n")
        }
        if let section = saved.section, let keys = saved.keys {
            var current: String?
            var found: [String: String] = [:]
            for line in text.components(separatedBy: "\n") {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
                    current = String(trimmed.dropFirst().dropLast())
                    continue
                }
                guard current?.caseInsensitiveCompare(section) == .orderedSame, let equals = trimmed.firstIndex(of: "=") else { continue }
                let key = trimmed[..<equals].trimmingCharacters(in: .whitespaces)
                if found[key] == nil { found[key] = trimmed[trimmed.index(after: equals)...].trimmingCharacters(in: .whitespaces) }
            }
            guard needs(width: found[keys.width], height: found[keys.height], fullscreen: keys.fullscreen.map { found[$0] ?? "" })
            else { return nil }
            return Engine.mergingIni(text, section: section, values: [keys.width: String(size.width), keys.height: String(size.height)])
        }
        return nil
    }

    // MARK: - Unreal

    /// The GameUserSettings.ini files of an Unreal game: under %LOCALAPPDATA% (or Documents\My
    /// Games) in <Project>\Saved\Config\Windows (UE5) or WindowsNoEditor (UE4). The project is the
    /// folder holding Binaries\Win64, or what the -Shipping program is named after. Beside Unreal's own
    /// Engine\Binaries any program there counts, as in `Engine.unrealProjects`: Hogwarts Legacy's is
    /// Phoenix\Binaries\Win64\HogwartsLegacy.exe, and it kept the MacBook's 1512×982 on the TV (24.12.2026).
    static func unrealSettings(installDir: URL, places: SaveTransfer.Places) -> [URL] {
        let fm = FileManager.default
        let inside = installDir.standardizedFileURL.path + "/"
        let besideEngine = fm.fileExists(atPath: installDir.appendingPathComponent("Engine/Binaries").path)
        var projects = Set<String>()
        if let files = fm.enumerator(at: installDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
            for case let file as URL in files {
                // <Project>/Binaries/Win64/<Project>-Win64-Shipping.exe
                if files.level > 4 { files.skipDescendants(); continue }
                let name = file.lastPathComponent
                let shipping = name.lowercased().hasSuffix("-shipping.exe")
                let win64 = file.deletingLastPathComponent(), binaries = win64.deletingLastPathComponent()
                guard shipping || besideEngine && name.lowercased().hasSuffix(".exe")
                        && win64.lastPathComponent == "Win64" && binaries.lastPathComponent == "Binaries" else { continue }
                if shipping, let prefix = name.split(separator: "-").first { projects.insert(String(prefix)) }
                let project = binaries.deletingLastPathComponent()
                if project.standardizedFileURL.path.hasPrefix(inside),
                   project.lastPathComponent.caseInsensitiveCompare("Engine") != .orderedSame {
                    projects.insert(project.lastPathComponent)
                    if !shipping { projects.insert(String(name.dropLast(4))) }
                }
            }
        }
        let roots = [SaveTransfer.windowsRoot("WinAppDataLocal", places),
                     SaveTransfer.windowsRoot("WinMyDocuments", places)?.appendingPathComponent("My Games", isDirectory: true)]
        var found: [URL] = []
        for root in roots.compactMap({ $0 }) {
            for project in projects.sorted() {
                let config = root.appendingPathComponent("\(project)/Saved/Config", isDirectory: true)
                let platforms = (try? fm.contentsOfDirectory(atPath: config.path)) ?? []
                for platform in platforms.sorted() where platform.lowercased().hasPrefix("windows") {
                    let file = config.appendingPathComponent("\(platform)/GameUserSettings.ini")
                    // Both roots are in the prefix; a project folder the game links out of it isn't written through.
                    if fm.fileExists(atPath: file.path), Engine.isInside(file, places.prefix) { found.append(file) }
                }
            }
        }
        return found
    }

    /// GameUserSettings.ini with its remembered resolution set to `size`, in every section where the
    /// game is set to full screen (FullscreenMode 0 exclusive, 1 full-screen window; 2 is a window).
    /// Games with their own settings class keep these in its section ([/Script/Game.GameSettings]).
    /// Older ones with a class of their own (ABZU, Unreal 4.8) say "Fullscreen=ON" instead and keep
    /// the size in DesiredScreenWidth/Height: ABZU came up 1920×1200 on a 1512×982 MacBook (game
    /// test, 3.11.2026), its file untouched. Those get a full-screen window at `size` (`olderFitted`).
    /// Only values the game wrote itself. Nil when nothing changes.
    static func unrealFitted(_ text: String, size: Size, screens: [Size] = []) -> String? {
        guard size.width > 0, size.height > 0 else { return nil }
        var sections: [(name: String, values: [String: String])] = []
        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
                sections.append((String(trimmed.dropFirst().dropLast()), [:]))
                continue
            }
            guard !sections.isEmpty, let equals = trimmed.firstIndex(of: "=") else { continue }
            let key = trimmed[..<equals].trimmingCharacters(in: .whitespaces)
            let value = trimmed[trimmed.index(after: equals)...].trimmingCharacters(in: .whitespaces)
            if sections[sections.count - 1].values[key] == nil { sections[sections.count - 1].values[key] = value }
        }
        var result = text
        for (name, values) in sections {
            // ABZU's kind, with a FullscreenMode of Nightforge's or none: always olderFitted's way.
            if values["Fullscreen"] != nil {
                if let older = olderFitted(values, size: size, screens: screens) { result = Engine.mergingIni(result, section: name, values: older) }
                continue
            }
            guard let mode = values["FullscreenMode"].flatMap(Int.init), mode == 0 || mode == 1 else { continue }
            let resolution: [String: String] = ["ResolutionSizeX": "\(size.width)", "ResolutionSizeY": "\(size.height)",
                                                "LastUserConfirmedResolutionSizeX": "\(size.width)",
                                                "LastUserConfirmedResolutionSizeY": "\(size.height)"]
            var wanted = resolution.filter { values[$0.key] != nil && values[$0.key] != $0.value }
            // True makes Unreal size the picture by DesiredScreenWidth/Height instead.
            if values["bUseDesiredScreenHeight"]?.lowercased() == "true" { wanted["bUseDesiredScreenHeight"] = "False" }
            guard !wanted.isEmpty else { continue }
            result = Engine.mergingIni(result, section: name, values: wanted)
        }
        return result == text ? nil : result
    }

    /// For a section of ABZU's kind ("Fullscreen=ON" or OFF, True/False, 1/0, beside Unreal's own
    /// keys): Fullscreen off, DesiredScreenWidth/Height at `size` and Unreal's FullscreenMode 1, a
    /// window without a frame over the whole screen – no switch of the Mac's mode. Live tests of ABZU
    /// (Unreal 4.8, DXMT/winecx) on the 1512×982 MacBook:
    /// - Fullscreen=ON at the desktop's resolution (3.11. evening), and Unreal's ResolutionSizeX/Y at
    ///   1512×982 with FullscreenMode 2 (4.11.), both died after the loading screen, before the first
    ///   window, with nothing in the log.
    /// - Fullscreen=OFF with Unreal's keys left out started in a 1512×982 window. Left out, they're
    ///   the game's defaults (its pak's DefaultGameUserSettings.ini: 1920×1080, FullscreenMode 0,
    ///   exclusive) – the saved file has only what differs – and after the intro it switched the Mac
    ///   to 1920×1200.
    /// So only Unreal's mode changes, its sizes stay unwritten. A window at one of the Mac's `screens`
    /// sizes is a full screen's and follows the screen (a TV); one of another size is the player's
    /// (1280×720, for frames) and stays as it is. Only a section with the size stored; nil when
    /// nothing differs.
    static func olderFitted(_ values: [String: String], size: Size, screens: [Size] = []) -> [String: String]? {
        let windowed = ["on": "OFF", "true": "False", "1": "0"]  // the game's own word for off
        guard let fullscreen = values["Fullscreen"]?.lowercased(),
              windowed[fullscreen] != nil || ["off", "false", "0"].contains(fullscreen),
              let desiredWidth = values["DesiredScreenWidth"].flatMap(Int.init),
              let desiredHeight = values["DesiredScreenHeight"].flatMap(Int.init)
        else { return nil }
        let desired = Size(width: desiredWidth, height: desiredHeight)
        if windowed[fullscreen] == nil, desired != size, !screens.contains(desired) { return nil }
        let screen: [String: String] = ["DesiredScreenWidth": "\(size.width)", "DesiredScreenHeight": "\(size.height)",
                                        "FullscreenMode": "1", "LastConfirmedFullscreenMode": "1"]
        var wanted = screen.filter { values[$0.key] != $0.value }
        if let off = windowed[fullscreen] { wanted["Fullscreen"] = off }
        guard !wanted.isEmpty else { return nil }
        return wanted
    }

    // MARK: - Eidos-Montréal and Crystal Dynamics

    /// Publishers whose games keep their screen in the registry as Fullscreen, FullscreenWidth and
    /// FullscreenHeight: Software\Eidos Montreal\Guardians of the Galaxy (9.11.2026); Crystal Dynamics'
    /// Tomb Raider games keep theirs the same way, a key further down (…\Graphics).
    static let screenKeyVendors = ["Eidos Montreal", "Crystal Dynamics", "Square Enix"]

    /// The keys under those publishers that hold such a screen, for a game whose name holds the key's
    /// title or the other way round ("Guardians of the Galaxy" and "Marvel's Guardians of the Galaxy").
    static func screenKeys(inRegistry text: String, gameName: String) -> [String] {
        let wanted = plainName(gameName)
        var keys: [String] = []
        var current: String?
        var width = false, mode = false
        func close() {
            if let current, width, mode { keys.append(current) }
        }
        for line in text.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("[") {
                close()
                (current, width, mode) = (nil, false, false)
                let (name, end) = registryString(line.dropFirst(), until: "]")
                let parts = name.split(separator: "\\").map(String.init)
                guard end != nil, parts.count >= 3, parts[0].caseInsensitiveCompare("Software") == .orderedSame,
                      screenKeyVendors.contains(where: { $0.caseInsensitiveCompare(parts[1]) == .orderedSame }),
                      Engine.isAllowedRegistryKey("HKEY_CURRENT_USER\\" + name),
                      name.unicodeScalars.allSatisfy({ $0.value >= 0x20 && $0.value < 0x7f })
                else { continue }
                let title = plainName(parts[2])
                if title.count >= 4, !wanted.isEmpty, wanted.contains(title) || title.contains(wanted) { current = name }
                continue
            }
            guard current != nil else { continue }
            let lower = line.lowercased()
            if lower.hasPrefix("\"fullscreenwidth\"=dword:") { width = true }
            if lower.hasPrefix("\"fullscreen\"=dword:") { mode = true }
        }
        close()
        return keys
    }

    /// Letters and digits, lower case: "Marvel's Guardians of the Galaxy" → "marvelsguardiansofthegalaxy".
    static func plainName(_ name: String) -> String { String(name.lowercased().filter { $0.isLetter || $0.isNumber }) }

    /// What Nightforge knows of such a key, or of a Unity game's, from the starts before.
    enum ScreenKnown: String {
        /// Full screen when the game last started, no picture since. A window found now is the game's own: its
        /// start on DXMT failed for want of Direct3D 12 and put its first window back within five seconds
        /// (Guardians of the Galaxy, 22.12.2026), and that window then passed for the player's at every start.
        case waiting
        /// A picture came since: from then on a window is the player's, who had a menu to pick it in.
        case seen
        /// Fitted by a Nightforge up to 22.12.2026, which noted it before the start had shown anything.
        case before
    }

    /// The window Guardians of the Galaxy sets itself (9.11. and 22.12.2026).
    static let firstWindow = Size(width: 1280, height: 720)

    /// What to write so that the game starts in full screen at `size`, and what is known of the key once that's done.
    /// A window stays one when it's the player's (`ScreenKnown.seen`). One an older Nightforge left can't be told: at the
    /// game's own size it's taken for the game's, once; at another the player picked it. Exclusive or not stays the game's.
    /// After a start without a picture everything is written again, whatever the file says: user.reg lags the
    /// wineserver's copy by up to half a minute, and the next way starts sooner than that.
    static func screenPlan(_ values: [String: UInt32], size: Size,
                           known: ScreenKnown?) -> (changes: [String: UInt32], next: ScreenKnown?, wasWindow: Bool) {
        func name(_ wanted: String) -> String? { values.keys.sorted().first { $0.caseInsensitiveCompare(wanted) == .orderedSame } }
        guard let mode = name("Fullscreen"), size.width > 0, size.height > 0 else { return ([:], known, false) }
        let width = name("FullscreenWidth") ?? "FullscreenWidth", height = name("FullscreenHeight") ?? "FullscreenHeight"
        let isWindow = values[mode] == 0
        if isWindow {
            let own = values[width] == UInt32(firstWindow.width) && values[height] == UInt32(firstWindow.height)
            if known == .seen || known == .before && !own { return ([:], .seen, true) }
        }
        var wanted = [width: UInt32(size.width), height: UInt32(size.height)]
        if isWindow || known == .waiting { wanted[mode] = isWindow ? 1 : values[mode] }
        return (known == .waiting ? wanted : wanted.filter { values[$0.key] != $0.value }, .waiting, isWindow)
    }

    private static let screensKey = "resolutionScreens"
    /// `fit` runs beside the main thread, a picture is noted on it.
    private static let screensLock = NSLock()

    /// "<game>|<key>", as the notes name it.
    static func screenMark(_ game: GameID, key: String) -> String { game.key + "|" + key.lowercased() }

    static func screenKnown(_ mark: String, _ defaults: UserDefaults = .standard) -> ScreenKnown? {
        if let noted = (defaults.dictionary(forKey: screensKey)?[mark] as? String).flatMap(ScreenKnown.init) { return noted }
        return (defaults.stringArray(forKey: "resolutionScreenKeysFitted") ?? []).contains(mark) ? .before : nil
    }

    static func noteScreen(_ mark: String, _ known: ScreenKnown?, _ defaults: UserDefaults = .standard) {
        guard let known, known != .before else { return }
        screensLock.withLock {
            var noted = defaults.dictionary(forKey: screensKey) ?? [:]
            guard noted[mark] as? String != known.rawValue else { return }
            noted[mark] = known.rawValue
            defaults.set(noted, forKey: screensKey)
        }
    }

    /// The game showed its picture, or ran long enough to count as working (LaunchHealth): what its keys say when it
    /// ends may be the player's choice.
    static func screenSeen(_ game: GameID, _ defaults: UserDefaults = .standard) {
        screensLock.withLock {
            guard var noted = defaults.dictionary(forKey: screensKey) else { return }
            let waiting = noted.filter { $0.key.hasPrefix(game.key + "|") && $0.value as? String == ScreenKnown.waiting.rawValue }
            guard !waiting.isEmpty else { return }
            for mark in waiting.keys { noted[mark] = ScreenKnown.seen.rawValue }
            defaults.set(noted, forKey: screensKey)
        }
    }

    /// Games whose resolution Nightforge leaves alone, by GameID key: for live tries with a settings
    /// file edited by hand, `defaults write io.github.lordhayne.nightforge resolutionFitOff -array
    /// epic.Curry` (there's no switch in the app). Read at every start.
    static var leftAlone: Set<String> { Set(UserDefaults.standard.stringArray(forKey: "resolutionFitOff") ?? []) }
}
