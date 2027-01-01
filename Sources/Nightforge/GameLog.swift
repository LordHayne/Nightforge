import Foundation
import SystemConfiguration

/// What Wine, DXVK and MoltenVK print while Steam and its games run. Steam's output lands here
/// (Engine.startSteam) and its games inherit it. Nightforge reads it after a start that went
/// wrong, to fix what it recognises by itself, and for problem reports.
enum GameLog {
    static var url: URL { Engine.supportDir.appendingPathComponent("Logs/wine.log") }
    /// The log before this one (`handleForSteam`).
    static var previous: URL { url.deletingLastPathComponent().appendingPathComponent("wine.previous.log") }

    /// Whether this program writes Nightforge's log. Nightforge does. A bare program – a test series, no
    /// app bundle – only in a home of its own, where the log is its own too (MacSteam.isTestHome). Most
    /// series run in the real home, and there the log is the player's: "Steam switch: the Windows Steam
    /// waits …" from tests/SteamSwitchTest stood in wine.log on 14.11., once with no Nightforge running and
    /// once in the middle of a real start – and a Steam start with a stand-in would have moved an 8 MB
    /// log aside (`handleForSteam`).
    static let writes: Bool = {
        guard let entry = getpwuid(getuid()), let real = entry.pointee.pw_dir else { return true }
        let path = { (path: String) in URL(fileURLWithPath: path).resolvingSymlinksInPath().path }
        return writes(bundled: Bundle.main.bundleIdentifier != nil, ownHome: path(NSHomeDirectory()) != path(String(cString: real)))
    }()

    static func writes(bundled: Bool, ownHome: Bool) -> Bool { bundled || ownHome }

    /// Wine's own messages that help: libraries a program can't load, and .NET without Mono.
    /// Everything else stays quiet – unless an engine test asks for more (`extraWineDebug`).
    static let wineDebug = "-all,err+module,err+mscoree" + (extraWineDebug.map { "," + $0 } ?? "")

    /// Wine debug channels an engine test adds, with `defaults write io.github.lordhayne.nightforge
    /// wineDebug -string "+loaddll,+timestamp,+pid,+tid"` (docs/TODO.md › Engine-Tests; there's no
    /// switch in the app). Read once per app run; the background Steam restarts for it
    /// (Engine.steamConfigSignature). Only channel lists count: letters, digits and + - , _.
    static let extraWineDebug = extraChannels(UserDefaults.standard.string(forKey: "wineDebug"))

    static func extraChannels(_ value: String?) -> String? {
        guard let value, !value.isEmpty, value.wholeMatch(of: #/[A-Za-z0-9+\-,_]+/#) != nil else { return nil }
        return value
    }

    /// Not a winetricks verb: Wine Mono, which Nightforge installs itself (Engine.installWineMono).
    static let wineMono = "wine-mono"

    /// A line of Nightforge's own, for problem reports and to see in a live test what happened.
    static func note(_ text: String) {
        guard writes else { return }
        let descriptor = open(url.path, O_WRONLY | O_APPEND)
        guard descriptor >= 0 else { return }
        // Not write(_:): on a full disk it throws an Objective-C exception, which Swift can't catch, and a line of the log
        // would end Nightforge – at every start again, until there's room (audit of 24.12.2026).
        try? FileHandle(fileDescriptor: descriptor, closeOnDealloc: true).write(contentsOf: Data(("info:  [nightforge] " + text + "\n").utf8))
    }

    /// The time of day for a line that needs one ("13:55:02"). Nightforge's lines have none of their
    /// own – the games' log parsers go by their exact words – so only a few say when they happened.
    static func clock(_ date: Date = Date(), tenths: Bool = false) -> String {
        var seconds = time_t(date.timeIntervalSince1970)
        var parts = tm()
        localtime_r(&seconds, &parts)
        guard tenths else { return String(format: "%02d:%02d:%02d", parts.tm_hour, parts.tm_min, parts.tm_sec) }
        let tenth = min(9, Int((date.timeIntervalSince1970 - Double(seconds)) * 10))
        return String(format: "%02d:%02d:%02d.%d", parts.tm_hour, parts.tm_min, parts.tm_sec, tenth)
    }

    /// What a start on D3DMetal goes with, by name and 1/0: MetalFX for the game's DLSS, whether Nightforge may hold a
    /// frame limit (D3DMetalPace; which one stands in "Frame limit of …", and in the library's own line once it holds it),
    /// another GPU's identity, ray tracing, and Wine's Retina mode – so a live test can tell what was on.
    static func d3dMetalStart(_ game: String, environment: [String: String], retina: Bool) -> String {
        let names = ["D3DM_ENABLE_METALFX", D3DMetalPace.marker, "D3DM_VENDOR_ID", "D3DM_DEVICE_ID", "D3DM_SUPPORT_DXR"]
        let settings = names.map { "\($0)=\(environment[$0]?.isEmpty == false ? 1 : 0)" } + ["retina=\(retina ? 1 : 0)"]
        return "\(game) starts on D3DMetal: " + settings.joined(separator: " ")
    }

    /// For a Steam about to start: appends to the log, starting a fresh one when it has grown large – but not under a Steam that
    /// runs. A game's start comes through here too, and its Steam's games would write on in the one moved aside: no frame rate, no
    /// crash of theirs was seen until Steam started again (Palworld, 31.12.2026).
    static func handleForSteam() -> FileHandle? {
        guard writes else { return nil }
        let fm = FileManager.default
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let size = (try? fm.attributesOfItem(atPath: url.path))?[.size] as? UInt64, size > 8_000_000, !isWritten {
            try? fm.removeItem(at: previous)
            try? fm.moveItem(at: url, to: previous)
        }
        // O_APPEND: an old Steam still shutting down and the new one both write to it.
        let descriptor = open(url.path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
        return descriptor < 0 ? nil : FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    }

    /// Whether another program has the log open: Steam and its games, for as long as they run. Under 0.1 s.
    private static var isWritten: Bool {
        var pids = [pid_t](repeating: 0, count: 64)
        let bytes = proc_listpidspath(UInt32(PROC_ALL_PIDS), 0, url.path, 0, &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        return bytes > 0 && pids.prefix(Int(bytes) / MemoryLayout<pid_t>.size).contains { $0 > 0 && $0 != getpid() }
    }

    /// Where the log ends now; what a launch prints comes after it.
    static func mark() -> UInt64 {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? UInt64 ?? 0
    }

    static func text(since mark: UInt64) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        let end = (try? handle.seekToEnd()) ?? 0
        let start = mark <= end ? mark : 0  // a fresh log was started meanwhile
        try? handle.seek(toOffset: max(start, end > 4_000_000 ? end - 4_000_000 : 0))
        return String(decoding: (try? handle.readToEnd()) ?? Data(), as: UTF8.self)
    }

    /// Which file a mark counts in, for one read much later: a file keeps its number when it is moved aside.
    static func fileNumber(of file: URL = url) -> UInt64? {
        ((try? FileManager.default.attributesOfItem(atPath: file.path))?[.systemFileNumber] as? NSNumber)?.uint64Value
    }

    /// What a game's session wrote, from its mark in the log `number` (`fileNumber`) on. It is read at the game's next start,
    /// days later perhaps: a Steam started in between may have moved its log aside, and much may have come after it – so
    /// from the mark on, not the end of the log. nil, a mark from before the numbers: as `text(since:)`.
    /// Only Nightforge's own lines ("[nightforge…"): an evening is many megabytes of Wine's, and the start waits for this.
    static func session(since mark: UInt64, file number: UInt64?) -> String {
        guard let number else { return text(since: mark) }
        if number == fileNumber() { return ownLines(of: url, from: mark) }
        guard number == fileNumber(of: previous) else { return "" }  // moved aside twice: its lines are gone
        return ownLines(of: previous, from: mark) + ownLines(of: url, from: 0)
    }

    private static func ownLines(of file: URL, from mark: UInt64) -> String {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return "" }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: mark)) != nil else { return "" }
        // Found in the bytes: as text, 12 MB took 0.7 s to go through on an M5 Pro, this way 0.02 s (25.12.2026).
        let data = (try? handle.read(upToCount: 16_000_000)) ?? Data(), newline = UInt8(ascii: "\n")
        var lines = Data(), at = data.startIndex
        while let hit = data.range(of: Data("[nightforge".utf8), in: at..<data.endIndex) {
            let start = data[at..<hit.lowerBound].lastIndex(of: newline).map { $0 + 1 } ?? at
            let end = data[hit.upperBound...].firstIndex(of: newline).map { $0 + 1 } ?? data.endIndex
            lines.append(data[start..<end])
            at = end
        }
        return String(decoding: lines, as: UTF8.self)
    }

    /// The game died on a processor instruction Rosetta doesn't run – what a game does that takes
    /// Rosetta's AVX hint (`ROSETTA_ADVERTISE_AVX`) at its word on a path Rosetta lacks. Wine says
    /// so in the log; Unreal games catch it themselves and leave a crash report in their folder.
    static func illegalInstruction(since mark: UInt64, installDir: URL, startedAt: Date) -> Bool {
        illegalInstruction(in: text(since: mark)) || crashReports(installDir: installDir, since: startedAt).contains {
            ((try? String(contentsOf: $0, encoding: .utf8)) ?? "").contains("EXCEPTION_ILLEGAL_INSTRUCTION")
        }
    }

    /// A Windows program crashed: Wine says "wine: Unhandled page fault on …", "wine: Unhandled
    /// exception …" (and starts its debugger). The log is shared, so it may be another program of
    /// the session – good enough as one sign among others (LaunchHealth.earlyEnd).
    static func crashed(in text: String) -> Bool {
        text.contains("wine: Unhandled ") || text.contains("Unhandled exception:")
    }

    static func illegalInstruction(in text: String) -> Bool {
        text.lowercased().contains("unhandled illegal instruction") || text.contains("EXCEPTION_ILLEGAL_INSTRUCTION")
    }

    /// Unreal's crash reports (…/Saved/Crashes/<id>/CrashContext.runtime-xml) written since `date`.
    static func unrealCrashes(in installDir: URL, since date: Date) -> [URL] {
        let fm = FileManager.default
        guard let files = fm.enumerator(at: installDir, includingPropertiesForKeys: [.contentModificationDateKey],
                                        options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var found: [URL] = []
        for case let file as URL in files {
            if files.level > 5 { files.skipDescendants(); continue }
            guard file.lastPathComponent == "CrashContext.runtime-xml",
                  let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                  modified >= date
            else { continue }
            found.append(file)
        }
        return found
    }

    /// The crash reports of a start, wherever the game keeps them. A shipped Unreal game writes to
    /// %LOCALAPPDATA%\<project>\Saved\Crashes rather than its own folder (Hogwarts Legacy, 9.11.2026:
    /// two crashes nobody read). An ensure is a report from a game that goes on: no crash.
    static func crashReports(installDir: URL, since date: Date, prefix: URL = Engine.prefix) -> [URL] {
        (unrealCrashes(in: installDir, since: date) + crashesInPrefix(prefix, since: date)).filter {
            crashContext(reportText($0)).type?.lowercased() != "ensure"
        }
    }

    /// What those reports say, one message each.
    static func crashMessages(installDir: URL, since date: Date, prefix: URL = Engine.prefix) -> [String] {
        crashReports(installDir: installDir, since: date, prefix: prefix).compactMap { crashContext(reportText($0)).message }
    }

    /// The minidumps of a start: Unreal's lies beside its crash report (UE4Minidump.dmp, UEMinidump.dmp),
    /// Unity's in %TEMP%\<company>\<product>\Crashes\<crash>\crash.dmp.
    static func crashDumps(installDir: URL, since date: Date, prefix: URL = Engine.prefix) -> [URL] {
        let fm = FileManager.default
        func folders(_ url: URL) -> [URL] {
            (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        }
        func dumps(in folder: URL) -> [URL] {
            folders(folder).filter { file in
                file.pathExtension.lowercased() == "dmp"
                    && ((try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate).map { $0 >= date } == true
            }
        }
        var found = crashReports(installDir: installDir, since: date, prefix: prefix).flatMap { dumps(in: $0.deletingLastPathComponent()) }
        for user in folders(prefix.appendingPathComponent("drive_c/users")) {
            for company in folders(user.appendingPathComponent("AppData/Local/Temp")) {
                for product in folders(company) {
                    for crash in folders(product.appendingPathComponent("Crashes")) { found += dumps(in: crash) }
                }
            }
        }
        return found
    }

    /// A crash report's kind ("Crash", "Assert", "Ensure") and its message.
    static func crashContext(_ text: String) -> (type: String?, message: String?) {
        func field(_ name: String) -> String? {
            guard let open = text.range(of: "<\(name)>"),
                  let close = text.range(of: "</\(name)>", range: open.upperBound..<text.endIndex)
            else { return nil }
            let value = text[open.upperBound..<close.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        return (field("CrashType"), field("ErrorMessage"))
    }

    private static func reportText(_ file: URL) -> String {
        String(decoding: (try? Data(contentsOf: file)) ?? Data(), as: UTF8.self)
    }

    private static func crashesInPrefix(_ prefix: URL, since date: Date) -> [URL] {
        func folders(_ url: URL) -> [URL] {
            (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        }
        var found: [URL] = []
        for user in folders(prefix.appendingPathComponent("drive_c/users")) {
            for owner in folders(user.appendingPathComponent("AppData/Local")) {
                for crash in folders(owner.appendingPathComponent("Saved/Crashes")) {
                    let file = crash.appendingPathComponent("CrashContext.runtime-xml")
                    if let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                       modified >= date {
                        found.append(file)
                    }
                }
            }
        }
        return found
    }

    /// Runtimes (winetricks verbs) a game's programs needed and didn't find, since `mark`.
    static func missingRuntimes(since mark: UInt64, gameFolder: String) -> [String] {
        missingRuntimes(in: text(since: mark), gameFolder: gameFolder)
    }

    static func missingRuntimes(in text: String, gameFolder: String) -> [String] {
        var verbs: [String] = []
        let folder = gameFolder.lowercased()
        for line in text.split(whereSeparator: \.isNewline) {
            let lower = line.lowercased()
            let dll: Substring?
            if lower.contains("import_dll"), lower.contains("not found") || lower.contains("failed"),
               lower.contains(folder) || !lower.contains("which is needed by") {
                // err:module:import_dll Library MSVCP120.dll (which is needed by L"C:\\…\\Game.exe") not found
                dll = lower.range(of: "library ").map { lower[$0.upperBound...].prefix { $0 != " " } }
            } else if lower.contains("wine mono is not installed") || lower.contains("install mono for windows") {
                if !verbs.contains(wineMono) { verbs.append(wineMono) }
                dll = nil
            } else if let range = lower.range(of: "unimplemented function ") {
                // wine: Call from … to unimplemented function msvcp140.dll.?_Xbad_alloc@std@@YAXXZ, aborting
                let function = lower[range.upperBound...]
                dll = function.range(of: ".dll").map { function[..<$0.upperBound] }
            } else {
                dll = nil
            }
            if let dll, let verb = winetricksVerb(forDLL: String(dll)), !verbs.contains(verb) { verbs.append(verb) }
        }
        return verbs
    }

    /// Which winetricks verb installs a Windows library Wine lacks or only half implements.
    static func winetricksVerb(forDLL dll: String) -> String? {
        let name = dll.lowercased()
        let table: [(prefixes: [String], verb: String)] = [
            (["msvcp140", "vcruntime140", "concrt140", "vcomp140", "mfc140", "vccorlib140"], "vcrun2022"),
            (["msvcp120", "msvcr120", "vcomp120", "mfc120"], "vcrun2013"),
            (["msvcp110", "msvcr110", "vcomp110", "mfc110"], "vcrun2012"),
            (["msvcp100", "msvcr100", "vcomp100", "mfc100"], "vcrun2010"),
            (["msvcp90", "msvcr90", "mfc90"], "vcrun2008"),
            (["d3dx9_"], "d3dx9"),
            (["d3dx10_"], "d3dx10"),
            (["d3dx11_"], "d3dx11_43"),
            (["d3dcompiler_43"], "d3dcompiler_43"),
            (["d3dcompiler_47"], "d3dcompiler_47"),
            (["xinput1_3"], "xinput"),
            (["physxloader", "physxcore", "physxcooking"], "physx"),
            (["openal32"], "openal"),
        ]
        return table.first { entry in entry.prefixes.contains { name.hasPrefix($0) } }?.verb
    }

    /// Whether the Direct3D layer gave up since `mark`: DXVK couldn't create its device or its
    /// buffers on MoltenVK, or found no Vulkan device it can use (upstream DXVK, KosmicKrisp not
    /// loaded). The game then shows its own error box ("Failed to create D3D device") and stays
    /// open, so running past its first seconds doesn't mean it started.
    /// `programs`: the game's own programs (Engine.executables). The log is the session's: with two games on DXVK, the older
    /// one's error would end the one that has just begun (audit 0.4, start, finding 6). Empty: every line but a launcher's.
    static func graphicsFailed(since mark: UInt64, layer: GraphicsLayer, programs: Set<String> = []) -> Bool {
        graphicsFailed(in: text(since: mark), layer: layer, programs: programs)
    }

    /// The signs are DXVK's, so they count only for a start on DXVK: the log is shared, and on
    /// another way they aren't the game's renderer failing. A WineD3D start of Mafia II (1.11.2026)
    /// was ended over two such lines and moved on to DXVK, which never gets a device on MoltenVK.
    /// Nor do another company's launcher's lines count (LogProcesses.withoutStarters): on DXVK, Ubisoft Connect's Chromium
    /// window gets no device either, and the game it starts would be ended over it (package 7). Filtered only once a sign is
    /// there: the first-seconds watch asks every second.
    static func graphicsFailed(in text: String, layer: GraphicsLayer, programs: Set<String> = []) -> Bool {
        layer == .dxvk && graphicsFailed(in: text) && graphicsFailed(in: LogProcesses.withoutStarters(LogProcesses.lines(of: programs, in: text)))
    }

    /// DXVK's signs on a start that isn't DXVK's: under D3DMetal and DXMT Direct3D 9 is still DXVK's, which gets
    /// no device on MoltenVK – so the game draws with Direct3D 9 (Alan Wake on D3DMetal: "could not initialize
    /// your 3D graphics card", 11.11.2026). The log is shared: it counts once the start has failed anyway, never
    /// as a reason to end a game that runs.
    /// `programs`: the game's own programs (Engine.executables); only their lines count, not those of the launcher
    /// the game hands over to – Far Cry 3's DXVK error came from Ubisoft Connect's Chromium window (LogProcesses).
    /// Empty: every line but a launcher's (LogProcesses.withoutStarters), which never counts.
    static func direct3D9Failed(in text: String, layer: GraphicsLayer, programs: Set<String> = []) -> Bool {
        direct3D9IsDXVKs(on: layer) && graphicsFailed(in: text)
            && graphicsFailed(in: LogProcesses.withoutStarters(LogProcesses.lines(of: programs, in: text)))
    }

    /// The ways that aren't DXVK's and leave Direct3D 9 to it all the same.
    static func direct3D9IsDXVKs(on layer: GraphicsLayer) -> Bool { layer == .d3dmetal || layer == .dxmt }

    static func graphicsFailed(in text: String) -> Bool {
        let signs = ["dxvkadapter: failed to create device", "dxvkbuffer: failed to create buffer",
                     "dxvk: no adapters found", "failed to create vulkan device"]
        let lower = text.lowercased()
        return signs.contains { lower.contains($0) }
    }

    /// A log line without what identifies the player or lets anyone in as them: the Mac's home
    /// folder, the account name in Windows and prefix paths (C:\users\<name>, which Wine's own
    /// messages print as C:\\users\\<name>; drive_c/users/<name>) and anywhere else as a word, the
    /// names of external drives (often their owner's: /Volumes/<name>, Z:\Volumes\<name>), the Mac's
    /// computer and host names (Steam's LOCAL_HOSTNAME=…), macOS's per-account temp folder, Steam
    /// account ids, GOG user ids, the sign-in arguments a store hands a game (Epic's -AUTH_PASSWORD
    /// exchange code, -epicusername), tokens and e-mail addresses. A heuristic: what it misses is in
    /// whatever the line goes into, which is why log lines stay out of report links (ProblemReportText).
    /// For everything that leaves the Mac – a problem report's link and clipboard, a shared report (ProblemReportText,
    /// CompatReport) – on top of `redacted`: the paths Nightforge keeps in its own settings (Steam's environment per
    /// game, `Engine.launchMemoryPaths`: KosmicKrisp, the Vulkan loader, with the home folder in them) go as a whole,
    /// and a home folder under any name (`/Users/<name>`, Wine's `C:\users\<name>`, `drive_c/users/<name>`) loses its
    /// name, not only the account's own: another account, a HOME set elsewhere, a name of one or two letters (audit L1).
    /// Wine's own names stay (steamuser, Public, Shared). `user` "" keeps a word like the account's name, as for a game's.
    /// And the player themselves: `fullName` as macOS has it ("Jane Doe", each part), and the Steam accounts this Mac knows
    /// (`accounts`: login name, shown name, number) – a save folder or a mod in an error line carries them.
    static func outbound(_ text: String, home: String = NSHomeDirectory(), user: String = NSUserName(), fullName: String = NSFullUserName(),
                         accounts: [String] = SteamLogin.accountNames(), machine: [String] = machineNames,
                         kept: [String] = Engine.launchMemoryPaths()) -> String {
        var text = text
        // Longest first: one path inside another goes whole.
        for path in Set(kept).filter({ $0.count >= 4 }).sorted(by: { $0.count > $1.count }) {
            text = text.replacingOccurrences(of: path, with: "<setting>")
        }
        text = redacted(text, home: home, user: user, machine: machine)
        for (pattern, template) in homePatterns {
            text = text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
        }
        guard !user.isEmpty else { return text }
        for name in machineNameList(accounts).map(\.precomposedStringWithCanonicalMapping) {
            text = text.replacingOccurrences(of: #"(?i)(?<![\p{L}\p{N}<])"# + NSRegularExpression.escapedPattern(for: name) + #"(?![\p{L}\p{N}>])"#,
                                             with: "<account>", options: .regularExpression)
        }
        // Each part of the name, however the program writes itself ("jane-mod.dll"), not inside another word.
        for word in fullName.precomposedStringWithCanonicalMapping.split(separator: " ") where word.count >= 3 {
            text = text.replacingOccurrences(of: #"(?i)(?<![\p{L}<])"# + NSRegularExpression.escapedPattern(for: String(word)) + #"(?![\p{L}>])"#,
                                             with: "<user>", options: .regularExpression)
        }
        return text
    }

    /// A home folder's name in a path, whoever's: the Mac's (/Users/<name>), Wine's (C:\users\<name> with one or two
    /// backslashes, drive_c/users/<name>). Not Wine's own accounts, nor one done already.
    private static let homePatterns: [(String, String)] = {
        let own = #"(?!(?:steamuser|public|shared|default|crossover|<user>)(?![\p{L}\p{N}_.-]))"#
        return [
            (#"(?i)(?<![\p{L}\p{N}_])(users/)"# + own + #"[^/\\\s"'<>|]+"#, "$1<user>"),
            (#"(?i)(?<![\p{L}\p{N}_])(users\\{1,2})"# + own + #"[^/\\\s"'<>|]+"#, "$1<user>"),
        ]
    }()

    static func redacted(_ line: String, home: String = NSHomeDirectory(), user: String = NSUserName(),
                         machine: [String] = machineNames) -> String {
        let line = spelledOut(line), machine = machine.map(\.precomposedStringWithCanonicalMapping)
        var text = home.isEmpty ? line : line.replacingOccurrences(of: home, with: "~")
        for (pattern, template) in drivePatterns {
            text = text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
        }
        for name in machine {
            text = text.replacingOccurrences(of: #"(?i)(?<![\p{L}\p{N}_])"# + NSRegularExpression.escapedPattern(for: name) + #"(?![\p{L}\p{N}_])"#,
                                             with: "<computer>", options: .regularExpression)
        }
        if !user.isEmpty {
            // One, two or no backslashes between the parts, or a slash; not "users\thomasine".
            text = text.replacingOccurrences(of: #"(?i)\b(users)(\\{1,2}|/)"# + NSRegularExpression.escapedPattern(for: user) + #"(?![\p{L}\p{N}_])"#,
                                             with: "$1$2<user>", options: .regularExpression)
        }
        for (pattern, template) in secretPatterns {
            text = text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
        }
        if user.count >= 3 {
            // The account name in other programs' lines ("uid 501 (jane)", "owner jane"), as a word only –
            // last, so an e-mail address or a sign-in argument is recognised whole first.
            text = text.replacingOccurrences(of: #"(?i)(?<![\p{L}\p{N}_<])"# + NSRegularExpression.escapedPattern(for: user) + #"(?![\p{L}\p{N}_>])"#,
                                             with: "<user>", options: .regularExpression)
        }
        return text
    }

    /// A line with its letters as they are looked for: "ü" as one character, and not as the "\x00fc" Wine writes for it in
    /// L"…" (include/wine/debug.h) – behind that a drive's or a player's name went on.
    static func spelledOut(_ line: String) -> String {
        let text = line.precomposedStringWithCanonicalMapping
        guard text.contains(#"\x"#) else { return text }
        let source = Array(text.utf16)
        var units: [UInt16] = [], at = 0
        while at < source.count {
            if source[at] == 0x5C, at + 1 < source.count {
                if source[at + 1] == 0x5C {  // a backslash of the path's own
                    units += [0x5C, 0x5C]
                    at += 2
                    continue
                }
                if source[at + 1] == 0x78, at + 5 < source.count,
                   let unit = UInt16(String(decoding: source[(at + 2)...(at + 5)], as: UTF16.self), radix: 16), unit >= 0x80 {
                    units.append(unit)
                    at += 6
                    continue
                }
            }
            units.append(source[at])
            at += 1
        }
        return String(decoding: units, as: UTF16.self)
    }

    /// Paths that name the Mac's drives and its account's temp folder: an external drive's name up to
    /// the next separator (Steam writes Z:\Volumes\<name>\…, Wine's messages Z:\\Volumes\\<name>), and
    /// macOS's /var/folders/<xx>/<id>, which is one account's.
    private static let drivePatterns: [(String, String)] = [
        (#"(/Volumes/)[^/\\\n"'<>]+"#, "$1<drive>"),
        (#"(?i)(\\{1,2}Volumes\\{1,2})[^\\/\n"'<>]+"#, "$1<drive>"),
        // Not one done already ("/var/folders/<id>/T/…"): redacting twice must change nothing (GameTest.leaks).
        (#"(/(?:private/)?var/folders/)(?!<id>)[^/\s"']+/[^/\s"']+"#, "$1<id>"),
    ]

    /// The Mac's names as other programs print them: its computer name ("Jane’s MacBook Pro"), its
    /// host name with and without ".local", and the NetBIOS name Wine makes of it (upper case, at
    /// most 15 characters) – each at least 3 characters long, so a shorter one doesn't eat words.
    /// Read again once they're 10 s old, so each report has the names of its moment: one a network
    /// (DHCP) changed since Nightforge started is no longer readable in it.
    static var machineNames: [String] {
        machineNamesRead.withLock { read in
            if let read, Date().timeIntervalSince(read.at) < 10 { return read.names }
            var names: [String] = []
            if let computer = SCDynamicStoreCopyComputerName(nil, nil) as String? { names.append(computer) }
            var buffer = [CChar](repeating: 0, count: 256)
            if gethostname(&buffer, buffer.count) == 0 {
                let host = String(cString: buffer)
                let short = host.split(separator: ".").first.map(String.init) ?? host
                names += [host, short, String(short.prefix(15))]
            }
            read = (Date(), machineNameList(names))
            return read!.names
        }
    }

    private static let machineNamesRead = LockedValue<(at: Date, names: [String])?>(nil)

    /// `names` without repeats (ignoring case) and short ones, the longest first so a longer name
    /// is replaced whole before a shorter one that's part of it.
    static func machineNameList(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.filter { $0.count >= 3 && seen.insert($0.lowercased()).inserted }.sorted { $0.count > $1.count }
    }

    /// Patterns for `redacted`, in order. The sign-in arguments Epic's launcher parameters bring
    /// (and legendary passes on to the game) come first: quoted as a whole when the value holds a
    /// space ("-epicusername=Jane Doe"), then bare or with the value in quotes.
    private static let secretPatterns: [(String, String)] = {
        let epic = "(?:AUTH_PASSWORD|AUTH_LOGIN|epicusername|epicuserid)"
        let words = "access_token|refresh_token|id_token|session_id|sessionid|exchange_code|exchangecode|authorization_code|auth_code"
            + "|client_secret|api_key|apikey|password|passwd|secret|token"
        return [
            (#"(?i)("\s*-{1,2}"# + epic + #"\s*=)[^"]*""#, "$1<hidden>\""),
            (#"(?i)(-{1,2}"# + epic + #"\s*=)(?:"[^"]*"|[^\s"]*)"#, "$1<hidden>"),
            // JSON, key=value and key: value, also a quoted key ("refresh_token": "…").
            (#"(?i)(?<![A-Za-z0-9])("# + words + #")(["']?\s*[:=]\s*["']?)[^"'\s,&}]+"#, "$1$2<hidden>"),
            (#"(?i)\b(Bearer\s+)[A-Za-z0-9._~+/=-]{8,}"#, "$1<hidden>"),
            // A signed token on its own (Epic's, Ubisoft's …): three parts, the first always begins as JSON does.
            (#"\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}(?:\.[A-Za-z0-9_-]*)?"#, "<token>"),
            // An address with its port: a version number has none ("31.0.101.4502").
            (#"(?<![\w.])(?!(?:127|0)\.)(?:\d{1,3}\.){3}\d{1,3}(?=:\d{2,5}\b)"#, "<ip>"),
            // Battle.net's name with its number.
            (#"(?<![\p{L}\p{N}_#])\p{L}[\p{L}\p{N}]{2,11}#\d{4,6}(?!\d)"#, "<battletag>"),
            (#"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}"#, "<email>"),
            // Steam: the friend code, the 64-bit ID and the account number in userdata\<number>.
            (#"\[U:1:\d+\]"#, "<steam id>"),
            (#"\b7656119\d{10}\b"#, "<steam id>"),
            (#"(?i)(\buserdata(?:\\{1,2}|/))\d{3,}"#, "$1<steam id>"),
            // GOG: the user id in galaxy-library.gog.com/users/<id>/… and in gogdl's JSON.
            (#"(?i)(\busers/)\d{6,}"#, "$1<gog user>"),
            (#"(?i)(?<![A-Za-z0-9])((?:galaxy_?)?user_?id)(["']?\s*[:=]\s*["']?)\d{6,}"#, "$1$2<gog user>"),
        ]
    }()

    /// The error lines since `mark`, for a problem report: Wine, DXVK and MoltenVK errors, without
    /// repeats, Steam's own noise (`steamNoise`) and the Mac's home folder.
    static func errors(since mark: UInt64, limit: Int = 30) -> [String] {
        errors(in: text(since: mark), limit: limit)
    }

    static func errors(in text: String, limit: Int = 30) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let lower = line.lowercased()
            guard lower.contains(":err:") || lower.contains("mvk-error") || lower.hasPrefix("err:")
                || lower.hasPrefix("wine:") || lower.contains("unhandled"), !steamNoise(lower)
            else { continue }
            let cleaned = redacted(String(withoutIDs(line)))
            if seen.insert(cleaned).inserted { result.append(cleaned) }
        }
        return Array(result.suffix(limit))
    }

    /// A line of Wine's without what stands before its class: the thread's id ("0124:err:…"), with +pid the
    /// process's before that ("0810:0124:err:…") – every start's since step E5 (CloserLook.everyStart) – and
    /// with +timestamp a time before both. They differ between otherwise equal lines: with only the first id
    /// taken off, one error of a game with a dozen threads filled the problem report's list by itself.
    static func withoutIDs(_ line: Substring) -> Substring {
        var rest = line
        for _ in 0..<3 {
            let start = rest.drop { $0 == " " }
            guard let colon = start.firstIndex(of: ":") else { break }
            let id = start[..<colon]
            let isID = id.count >= 4 && id.allSatisfy(\.isHexDigit)
            let isTime = id.contains(".") && id.allSatisfy { $0.isNumber || $0 == "." }
            guard isID || isTime else { break }
            rest = start[start.index(after: colon)...]
        }
        return rest
    }

    /// An error Steam's own helpers print at every start, whatever the game: its driver probes
    /// (bin\gldriverquery.exe, vulkandriverquery.exe) miss SDL2.dll under Wine, and its browser
    /// (steamwebhelper, bin\cef\…). In a report they hid the game's own lines (live test of
    /// Control, 3.11.2026). No game lives in Steam\bin – Steam puts them under steamapps; steam.exe's
    /// own lines stay, a Steam that can't load its client matters.
    static func steamNoise(_ line: String) -> Bool {
        let lower = line.lowercased().replacingOccurrences(of: #"\\"#, with: #"\"#).replacingOccurrences(of: "/", with: #"\"#)
        return lower.contains(#"\steam\bin\"#)
            || ["gldriverquery", "vulkandriverquery", "steamwebhelper"].contains { lower.contains($0) }
    }
}
