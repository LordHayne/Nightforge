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
        let all = text.split(separator: "\n", omittingEmptySubsequences: false)
        var program: [String: String] = [:]
        for line in all {
            guard let pid = pid(of: line), program[pid] == nil, let name = loadedProgram(line) else { continue }
            program[pid] = name
        }
        guard !program.isEmpty else { return text }
        var current: String?
        var kept: [Substring] = []
        for line in all {
            if let pid = pid(of: line) { current = pid }
            if let current, let name = program[current], !names.contains(name) { continue }
            kept.append(line)
        }
        return kept.joined(separator: "\n")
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
        guard line.contains(":loaddll:"), let start = line.range(of: "Loaded L\"") else { return nil }
        let rest = line[start.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        let path = rest[..<end]
        guard path.lowercased().hasSuffix(".exe") else { return nil }
        return path.split(whereSeparator: { $0 == "\\" || $0 == "/" }).last.map { $0.lowercased() }
    }
}
