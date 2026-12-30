import Foundation

/// A crash right after the first picture that leaves no crash report, only Wine's word in the log. SOMA, 30.12.2026: in the
/// picture after 10 s, "wine: Unhandled page fault on read access to …" and gone in the same second – and the start went down as
/// one that had shown its picture, in the way's favour, in the game test and on the list of games that start. A crash report
/// after the picture counted already (CrashSigns; Dead Island 2, REANIMAL), Wine's own line only went into the log
/// (SelfHealNotes): Steam's programs write to the same one.
///
/// So the line counts only where it can be the game's (`isTold`) and the end can be nobody else's (`counts`).
enum PictureCrash {
    /// An end this soon after the first picture. The crashes on record came after 0 to 21 s; a picture that stood longer was one,
    /// whatever ended it (scripts/laeuft-liste.py, CRASH_SOON).
    static let soon: TimeInterval = 30

    /// What Wine writes when it ends a program for an error it didn't handle, without the process in front: "wine: Unhandled page
    /// fault on read access to … at address … (thread 1018), starting debugger...". `GameLog.crashed` looks for it too.
    private static let said = "wine: Unhandled "

    /// Whether the log since a start has such a line that can be the game's, `programs` being the ones in its folder: the thread's
    /// lines before it (+pid) name its process, and that one's first program (+loaddll) is the one it was started from.
    ///
    /// A thread that never wrote a line stays unnamed, and counts: most of a game's threads don't. One of a process the log knows
    /// by number only doesn't: every program started since the mark is named, so that one ran before the game – Steam's.
    static func isTold(in log: String, programs: Set<String>) -> Bool {
        let names = Set(programs.map { $0.lowercased() })
        guard !names.isEmpty, log.contains(said) else { return false }
        var process: [Substring: Substring] = [:]
        var program: [Substring: String] = [:]
        for line in log.split(whereSeparator: \.isNewline) {
            if let ids = ids(of: line) {
                process[ids.thread] = ids.process
                if program[ids.process] == nil, let name = LogProcesses.loadedProgram(line) { program[ids.process] = name }
            } else if let at = line.range(of: said), let thread = thread(in: line[at.upperBound...]) {
                guard let its = process[thread] else { return true }
                if let name = program[its], names.contains(name) { return true }
            }
        }
        return false
    }

    /// "1014:1018:trace:…", also with +timestamp's seconds in front ("25605.152:1014:1018:trace:…").
    private static func ids(of line: Substring) -> (process: Substring, thread: Substring)? {
        var parts = line.split(separator: ":", maxSplits: 3, omittingEmptySubsequences: false)
        if let first = parts.first, first.contains("."), first.allSatisfy({ $0.isNumber || $0 == "." }) { parts.removeFirst() }
        guard parts.count >= 3, parts[0...1].allSatisfy({ (3...8).contains($0.count) && $0.allSatisfy(\.isHexDigit) }) else { return nil }
        return (parts[0], parts[1])
    }

    private static func thread(in line: Substring) -> Substring? {
        guard let open = line.range(of: "(thread ") else { return nil }
        let id = line[open.upperBound...].prefix(while: \.isHexDigit)
        return id.isEmpty ? nil : id
    }

    /// Whether an end after the picture was the game's crash. `told`: `isTold`. `pictureFor`: how long the picture stood, to the
    /// last look that saw the game (LaunchHealth.pictureStood); nil: right after its first frames.
    ///
    /// Never where the end can be the player's: through Nightforge, at a question of the game's own, or with a key, the mouse or
    /// the pad used since the picture came (`atControls`, HandsWatch) – ⌘Q, Alt+F4 or the game's own menu look like that from
    /// outside, and some games fall over on their way out. Nor with a new start in its place (`calledOff`), whose press on Play
    /// hides what the hands did before, nor where another company's launcher starts the game (`throughStarter`): it shows a window,
    /// opens the game and goes.
    static func counts(told: Bool, pictureFor: TimeInterval?, quitThroughNightforge: Bool, atOwnQuestion: Bool, atControls: Bool,
                       calledOff: Bool, throughStarter: Bool) -> Bool {
        guard told, (pictureFor ?? 0) <= soon else { return false }
        return !quitThroughNightforge && !atOwnQuestion && !atControls && !calledOff && !throughStarter
    }
}
