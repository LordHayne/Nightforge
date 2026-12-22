import Foundation

/// A sign that a game crashed, left in a file since its start (docs/ENTWURF-SMARTER-START.md, 3.3a). Only places a crash
/// handler writes to when it crashes, never a log that only might say so: a false alarm costs a way that works.
struct CrashSign: Equatable {
    enum Kind: String {
        /// Unreal's crash report (CrashContext.runtime-xml, not an Ensure): GameLog.crashReports.
        case unreal
        /// Unity's crash folder in %TEMP%\<company>\<product>\Crashes\<crash>.
        case unity
        /// "Crash!!!" in Unity's Player.log (LocalLow) or an old Unity's output_log.txt.
        case unityLog
        /// A minidump in the game's own folder: Source and Source 2 (CS2 beside its exe), CryEngine's error.dmp.
        case dump
        /// CrashRpt's unsent reports in %LOCALAPPDATA%\CrashRpt.
        case crashRpt
        /// macOS' own crash report of a Mac version's process.
        case macReport
    }

    var kind: Kind
    var file: URL

    /// For wine.log: "unity: crash.dmp" – a file's name, never its path.
    var line: String { "\(kind.rawValue): \(file.lastPathComponent)" }
}

enum CrashSigns {
    /// Every sign of a Windows game's crash since `date`: its own folder and the prefix's user folders. `dumps: false` leaves
    /// out the minidumps in the game's folder – the one kind no crash handler names as its own – where a sign ends the game
    /// (LibraryModel.survivesFirstSeconds): a game that wrote one ends by itself, and the folder isn't walked twice every 2 s.
    static func found(installDir: URL, since date: Date, prefix: URL = Engine.prefix, dumps: Bool = true) -> [CrashSign] {
        let users = folders(prefix.appendingPathComponent("drive_c/users"))
        return GameLog.crashReports(installDir: installDir, since: date, prefix: prefix).map { CrashSign(kind: .unreal, file: $0) }
            + unityCrashes(users: users, since: date) + unityLogs(users: users, installDir: installDir, since: date)
            + (dumps ? gameDumps(installDir: installDir, since: date) : []) + crashRpt(users: users, since: date)
    }

    /// One line for wine.log: what was found, each kind once.
    static func describe(_ signs: [CrashSign]) -> String {
        var seen: [String] = []
        for sign in signs where !seen.contains(sign.line) { seen.append(sign.line) }
        return seen.prefix(3).joined(separator: ", ") + (seen.count > 3 ? " and \(seen.count - 3) more" : "")
    }

    // MARK: - Unity

    /// Unity's crash handler writes a folder per crash beside an empty `Crashes` it makes at every start (OxyRail,
    /// 21.11.2026: the empty folder, no crash): crash.dmp and error.log inside.
    static func unityCrashes(users: [URL], since date: Date) -> [CrashSign] {
        var found: [CrashSign] = []
        for user in users {
            for company in folders(user.appendingPathComponent("AppData/Local/Temp")) {
                for product in folders(company) {
                    for crash in folders(product.appendingPathComponent("Crashes")) {
                        let files = folders(crash).filter { ["crash.dmp", "error.log"].contains($0.lastPathComponent.lowercased()) }
                        if let file = files.first(where: { written($0, since: date) }) { found.append(CrashSign(kind: .unity, file: file)) }
                    }
                }
            }
        }
        return found
    }

    /// Unity's log of this start with its crash handler's "Crash!!!": Player.log in LocalLow\<company>\<product> (Unity
    /// 2017 and later), output_log.txt in the game's <name>_Data folder before. Rewritten at every start, so only one
    /// written since then counts, and only its end is read.
    static func unityLogs(users: [URL], installDir: URL, since date: Date) -> [CrashSign] {
        var logs: [URL] = []
        for user in users {
            for company in folders(user.appendingPathComponent("AppData/LocalLow")) {
                for product in folders(company) { logs.append(product.appendingPathComponent("Player.log")) }
            }
        }
        for data in folders(installDir) where data.lastPathComponent.hasSuffix("_Data") {
            logs.append(data.appendingPathComponent("output_log.txt"))
        }
        return logs.filter { written($0, since: date) && unityCrashed(tail($0)) }.map { CrashSign(kind: .unityLog, file: $0) }
    }

    /// Unity's crash handler starts its part of the log with this line.
    static func unityCrashed(_ text: String) -> Bool {
        text.split(whereSeparator: \.isNewline).contains { $0.trimmingCharacters(in: .whitespaces) == "Crash!!!" }
    }

    // MARK: - Minidumps

    /// Minidumps in the game's folder written since `date`, down to the depth Unreal's reports lie at. One in an Unreal
    /// report's folder is that report's (an Ensure writes one too, and goes on): GameLog.crashReports decides there.
    static func gameDumps(installDir: URL, since date: Date) -> [CrashSign] {
        let fm = FileManager.default
        guard let files = fm.enumerator(at: installDir, includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
                                        options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var found: [CrashSign] = []
        for case let file as URL in files {
            if files.level > 5 { files.skipDescendants(); continue }
            guard isDump(file.lastPathComponent), written(file, since: date),
                  !fm.fileExists(atPath: file.deletingLastPathComponent().appendingPathComponent("CrashContext.runtime-xml").path)
            else { continue }
            found.append(CrashSign(kind: .dump, file: file))
        }
        return found
    }

    static func isDump(_ name: String) -> Bool {
        let lower = name.lowercased()
        return lower.hasSuffix(".dmp") || lower.hasSuffix(".mdmp")
    }

    /// CrashRpt keeps what it hasn't sent in %LOCALAPPDATA%\CrashRpt\UnsentCrashReports\<app>\<report>\crashdump.dmp.
    static func crashRpt(users: [URL], since date: Date) -> [CrashSign] {
        var found: [CrashSign] = []
        for user in users {
            for app in folders(user.appendingPathComponent("AppData/Local/CrashRpt/UnsentCrashReports")) {
                for report in folders(app) {
                    if let dump = folders(report).first(where: { isDump($0.lastPathComponent) && written($0, since: date) }) {
                        found.append(CrashSign(kind: .crashRpt, file: dump))
                    }
                }
            }
        }
        return found
    }

    // MARK: - Mac versions

    static var diagnosticReports: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports")
    }

    /// macOS' crash reports of `programs` since `date`: "<process>-<date>.ips" whose first line says a crash (bug type
    /// 309) that wasn't simulated. On 13.12.2026 at 00:19 an "ExcUserFault_steam_osx-….ips" lay there, type 309 and
    /// simulated, while Steam for Mac ran on: no crash.
    static func macReports(programs: Set<String>, since date: Date, in folder: URL = diagnosticReports) -> [CrashSign] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.filter { file in
            let name = file.lastPathComponent
            guard ["ips", "crash"].contains(file.pathExtension), written(file, since: date),
                  let program = programs.first(where: { name.hasPrefix($0 + "-") || name.hasPrefix($0 + ".") })
            else { return false }
            return file.pathExtension == "crash" || macCrash(header: firstLine(file), program: program)
        }.map { CrashSign(kind: .macReport, file: $0) }
    }

    /// The first line of an .ips report, its header: a crash of `program` that macOS didn't only simulate.
    static func macCrash(header: String, program: String) -> Bool {
        guard let object = try? JSONSerialization.jsonObject(with: Data(header.utf8)) as? [String: Any] else { return false }
        let simulated = (object["is_simulated"] as? NSNumber)?.boolValue ?? false
        let names = [object["app_name"], object["name"]].compactMap { $0 as? String }
        return object["bug_type"] as? String == "309" && !simulated && names.contains(program)
    }

    // MARK: - Files

    static func folders(_ url: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
    }

    /// When a sign's file was written, nil when it can't be read.
    static func writtenAt(_ file: URL) -> Date? {
        (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    static func written(_ file: URL, since date: Date) -> Bool {
        ((try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate).map { $0 >= date } ?? false
    }

    /// The last 256 KB of a file: where a crash handler's lines land.
    static func tail(_ file: URL, bytes: UInt64 = 262_144) -> String {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return "" }
        defer { try? handle.close() }
        let end = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: end > bytes ? end - bytes : 0)
        return String(decoding: (try? handle.readToEnd()) ?? Data(), as: UTF8.self)
    }

    static func firstLine(_ file: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return "" }
        defer { try? handle.close() }
        let head = String(decoding: (try? handle.read(upToCount: 8192)) ?? Data(), as: UTF8.self)
        return head.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
    }
}
