import Foundation

/// Which program of Wine's log a line belongs to. The log is shared by everything the prefix runs: the game, the
/// launcher it hands over to, the launcher's Chromium window, Steam's helpers. What the diagnosis counts for a game
/// is what the game's own programs said (docs/ENTWURF-SMARTER-START.md 3.4).
///
/// The measure is Far Cry 3, 13.12.2026: the "DxvkAdapter: Failed to create device" that sent the start to DXVK came
/// from UplayWebCore.exe, Ubisoft Connect's Chromium window, not from farcry3.exe.
enum LogProcesses {
    /// `text` with only the lines of `programs` (file names, any case) – and every line that can't be told apart:
    /// without the process id in front (a log without +pid), or of a process whose program the log doesn't name.
    /// DXVK's own lines ("err:   DxvkAdapter: …") and MoltenVK's carry no id: they belong to the process of the
    /// line before them. Nothing known to filter by (`programs` empty) leaves the text as it is.
    static func lines(of programs: Set<String>, in text: String) -> String {
        let names = Set(programs.map { $0.lowercased() })
        guard !names.isEmpty else { return text }
        return filtered(text) { path in names.contains(name(of: path)) }
    }

    /// `text` without the lines of another company's launcher (Starters: upc.exe, UplayWebCore.exe, EADesktop.exe …), the rest
    /// as it is – the lines a start is judged by (package 7): a launcher's Chromium window failing on DXVK isn't the game's
    /// graphics failing, on any way. A line that can't be told apart stays, as in `lines(of:in:)`.
    static func withoutStarters(_ text: String) -> String {
        filtered(text) { Starters.family(ofPath: $0) == nil }
    }

    /// The lines of the processes whose program (its Windows path, lower-cased) `keeps`, and every line that can't be told
    /// apart. A log that names no program stays whole.
    private static func filtered(_ text: String, keeps: (String) -> Bool) -> String {
        let all = text.split(separator: "\n", omittingEmptySubsequences: false)
        var program: [String: String] = [:]
        for line in all {
            guard let pid = pid(of: line), program[pid] == nil, let path = loadedPath(line) else { continue }
            program[pid] = path
        }
        guard !program.isEmpty else { return text }
        var kept: [String: Bool] = [:]
        var current: String?
        var lines: [Substring] = []
        for line in all {
            if let pid = pid(of: line) { current = pid }
            if let current, let path = program[current] {
                let keep = kept[path] ?? keeps(path)
                kept[path] = keep
                if !keep { continue }
            }
            lines.append(line)
        }
        return lines.joined(separator: "\n")
    }

    /// A program's file name from its path, lower-cased.
    private static func name(of path: String) -> String {
        path.split(whereSeparator: { $0 == "\\" || $0 == "/" }).last.map { $0.lowercased() } ?? path
    }

    /// "08b0:08b4:trace:…": the first field, when the line starts with two hex fields.
    static func pid(of line: Substring) -> String? {
        let parts = line.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, (3...8).contains(parts[0].count), (3...8).contains(parts[1].count),
              parts[0].allSatisfy(\.isHexDigit), parts[1].allSatisfy(\.isHexDigit)
        else { return nil }
        return String(parts[0])
    }

    /// The program a +loaddll line says its process was started from: `…Loaded L"C:\\Dir\\Game.exe" at 00400000: native`.
    static func loadedProgram(_ line: Substring) -> String? {
        loadedPath(line).map(name(of:))
    }

    /// The same line's whole path, lower-cased, Wine's doubled backslashes as single ones: `c:\program files (x86)\…\upc.exe`.
    static func loadedPath(_ line: Substring) -> String? {
        guard line.contains(":loaddll:"), let start = line.range(of: "Loaded L\"") else { return nil }
        let rest = line[start.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        let path = rest[..<end].lowercased().replacingOccurrences(of: #"\\"#, with: #"\"#)
        return path.hasSuffix(".exe") ? path : nil
    }
}
