// Every start on record gets exactly one end (docs/TODO.md, "Beweisbuch: jeder Start ein Ende", 21.12.2026): the open start
// and its one end (StartEvidence.begin, close), each way out of a start with the end it writes and how the record's readers
// take it, the closing at Nightforge's start (closeLeftOpen) – after which the readers count as before –, and LibraryModel's
// start loop and watch closing every way out. The Python readers have their own checks (tests/test_laeuft_liste.py,
// tests/test_blind_from_log.py).
import Foundation

@main
struct StartEndTest {
    typealias End = StartEvidence.End
    typealias Reason = StartEvidence.Reason

    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let folder = FileManager.default.temporaryDirectory.appendingPathComponent("start-end-\(UUID().uuidString)", isDirectory: true)

    /// A record of its own, empty.
    static func record(_ name: String) -> URL {
        let file = folder.appendingPathComponent(name + ".jsonl")
        try? FileManager.default.removeItem(at: file)
        return file
    }

    static func lines(_ file: URL) -> [String] {
        ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    static let unity = GameKind(engine: "unity", engineVersion: "2022.3", apis: ["d3d11"], middleware: [], launcher: nil, antiCheat: false, bits: 64)

    /// What the record's readers in the app make of it: each game's proof, the first starts' count (all of them, and from the
    /// strict count on), and every game's scores for the ways from the others' proofs, at the closest kinship and at any.
    struct Readings: Equatable {
        var proofs: [String: StartEvidence.Proof]
        var summary: StartEvidence.Summary
        var strict: StartEvidence.Summary
        var scores: [String: [String: StartEvidence.SortScore]]
    }

    static func readings(_ file: URL) -> Readings {
        let entries = StartEvidence.load(from: file)
        let proofs = StartEvidence.proofs(entries)
        var scores: [String: [String: StartEvidence.SortScore]] = [:]
        for (game, proof) in proofs {
            guard let kind = proof.kind else { continue }
            for closest in [1, StartEvidence.closestKin] {
                scores["\(game)/\(closest)"] = StartEvidence.sortScores(for: kind, excluding: game, proofs: proofs, closest: closest)
            }
        }
        return Readings(proofs: proofs, summary: StartEvidence.summary(entries),
                        strict: StartEvidence.summary(entries, since: StartEvidence.sinceStrict), scores: scores)
    }

    static func main() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        oneEnd()
        exits()
        closingAtLaunch()
        copyOfTheRecord()
        loopAndWatch()
        print(failures == 0 ? "✓ Every start on record gets exactly one end" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: - The open start and its one end

    static func oneEnd() {
        let file = record("one-end")
        let alpha = GameID.steam(101)
        let start = StartEvidence.begin(game: alpha, way: "dxmt", known: false, kind: unity, to: file)
        check(StartEvidence.openStart(of: alpha, in: file) == start && start.way == "dxmt", "a start is held open from its line on")
        check(StartEvidence.close(start, .ended, reason: "quit by the player", picture: true, seconds: 200), "its first end is written")
        check(!StartEvidence.close(start, .worked(proven: false, seconds: 200)), "a second end for the same start isn't")
        check(!StartEvidence.close(start, .noJudgement), "… nor the safety net's after it")
        let entries = StartEvidence.load(from: file)
        check(entries.map(\.event) == [.started, .ended] && entries.last?.reason == "quit by the player",
              "one start, one end (\(entries.map(\.event)))")
        check(StartEvidence.openStart(of: alpha, in: file) == nil, "closed: nothing held for the game")

        // A newer start of the game while one is held (a task called off that hasn't wound down yet): the older one ends
        // first, not judged, and its own end later writes nothing – after the new start's line it would be read as that one's.
        let older = StartEvidence.begin(game: alpha, way: "dxmt", known: false, to: file)
        let newer = StartEvidence.begin(game: alpha, way: "dxvk", known: false, to: file)
        check(!StartEvidence.close(older, .calledOffByNewStart(picture: true, seconds: 9)), "the older start's late end isn't written")
        check(StartEvidence.close(newer, .worked(proven: false, seconds: 30)), "the newer start's end is")
        let after = Array(StartEvidence.load(from: file).dropFirst(2))
        check(after.map(\.event) == [.started, .ended, .started, .worked], "older start, its end, newer start, its end (\(after.map(\.event)))")
        if after.count == 4 {
            check(after[1].way == "dxmt" && after[1].reason == Reason.newerStart && after[1].picture == nil,
                  "the older one ends on its own way, not judged")
        }

        // Each game and each record on its own.
        let beta = GameID.steam(102), gamma = GameID.steam(103)
        let other = record("one-end-other")
        let b = StartEvidence.begin(game: beta, way: "d3dmetal", known: true, to: file)
        let c = StartEvidence.begin(game: gamma, way: "dxmt", known: false, to: file)
        let b2 = StartEvidence.begin(game: beta, way: "d3dmetal", known: true, to: other)
        check(StartEvidence.close(c, .notStarted(calledOff: true, seconds: 3)) && StartEvidence.close(b, .worked(proven: true, seconds: 40))
              && StartEvidence.close(b2, .leftOpen), "a start of each game, in each record, closes on its own")
        check(StartEvidence.load(from: other).map(\.event) == [.started, .ended], "the other record has its own start and end")
        // Neither a start nor the Play's end is a start's end.
        let d = StartEvidence.begin(game: gamma, way: "dxmt", known: false, to: file)
        let count = lines(file).count
        check(!StartEvidence.close(d, .gaveUp) && !StartEvidence.close(d, .started) && StartEvidence.openStart(of: gamma, in: file) == d
              && lines(file).count == count, "gaveUp and started close nothing and write nothing: the start stays open")
        StartEvidence.close(d, .noJudgement)
    }

    // MARK: - Each way out of a start

    /// Each way out with the end it writes, and how the readers take that: `worked` as a start that worked, `failed` as its
    /// way's failure, every other end leaving the first starts' count and the sort's scores as they were – and without a
    /// picture every proof too. The places in LibraryModel that write them: `loopAndWatch`.
    static func exits() {
        struct Way {
            let name: String
            let end: End
            let event: StartEvidence.Event
            let reason: String?
            let picture: Bool?
        }
        let ways: [Way] = [
            Way(name: "worked, way not proven before", end: .worked(proven: false, seconds: 40), event: .worked, reason: nil, picture: nil),
            Way(name: "worked, way proven before (2)", end: .worked(proven: true, seconds: 40), event: .ended, reason: Reason.workedAgain, picture: true),
            Way(name: "called off before the game started (3)", end: .notStarted(calledOff: true, seconds: 5), event: .ended,
                reason: Reason.calledOffBeforeStart, picture: false),
            Way(name: "Steam or the store didn't start it (3)", end: .notStarted(calledOff: false, seconds: 120), event: .ended,
                reason: Reason.notStarted, picture: false),
            Way(name: "not watched (4)", end: .notWatched, event: .ended, reason: Reason.notWatched, picture: nil),
            Way(name: "launcher wait called off (5)", end: .calledOffAtLauncher(picture: false, seconds: 30), event: .ended,
                reason: Reason.calledOffAtLauncher, picture: false),
            // Steam's setup before the game (SteamSetup, Batman 12./13.12.2026): the player's end there, its way not tried.
            Way(name: "quit while Steam set it up", end: .quitInSetup(seconds: 145), event: .ended, reason: Reason.quitInSetup, picture: nil),
            Way(name: "called off while Steam set it up", end: .calledOffInSetup(seconds: 57), event: .ended,
                reason: Reason.calledOffInSetup, picture: nil),
            Way(name: "called off by a new start (6, 8)", end: .calledOffByNewStart(picture: false, seconds: 12), event: .ended,
                reason: Reason.calledOffByNewStart, picture: false),
            Way(name: "may still run or hang (6)", end: .mayStillRun(picture: false, seconds: 60), event: .ended, reason: Reason.mayStillRun, picture: false),
            Way(name: "the engine before takes over (7)", end: .engineBefore(diagnosis: ["crash in d3d11.dll"]), event: .failed,
                reason: Reason.engineBefore, picture: nil),
            Way(name: "left open when Nightforge ended (1)", end: .leftOpen, event: .ended, reason: Reason.leftOpen, picture: nil),
            Way(name: "a newer start began", end: .newerStart, event: .ended, reason: Reason.newerStart, picture: nil),
            Way(name: "a way out that closed nothing", end: .noJudgement, event: .ended, reason: Reason.noJudgement, picture: nil),
        ]
        for way in ways {
            check(way.end.event == way.event && way.end.reason == way.reason && way.end.picture == way.picture, "\(way.name): \(way.end)")
            // The proven way's end comes only after a start that found its way proven (`known`).
            for known in way.reason == Reason.workedAgain ? [true] : [false, true] {
                let file = record("exit")
                let game = GameID.steam(200)
                // A game of the same sort, proven: the scores this game's end mustn't move.
                StartEvidence.note(.started, game: .steam(201), way: "dxmt", known: false, kind: unity, to: file)
                StartEvidence.note(.worked, game: .steam(201), way: "dxmt", to: file)
                // A first start that never worked, then the start that ends here.
                StartEvidence.note(.started, game: game, way: "dxvk", known: false, kind: unity, to: file)
                StartEvidence.note(.ended, game: game, way: "dxvk", reason: "quit by the player", picture: false, seconds: 20, to: file)
                let start = StartEvidence.begin(game: game, way: "dxvk", known: known, kind: unity, to: file)
                let before = readings(file)
                check(StartEvidence.close(start, way.end), "\(way.name): written")
                let entries = StartEvidence.load(from: file)
                check(entries.count == 6 && entries.last?.event == way.event && entries.last?.way == "dxvk", "\(way.name): one line, its end")
                check(StartEvidence.leftOpen(entries).isEmpty, "\(way.name): nothing left open")
                let after = readings(file)
                switch way.event {
                case .worked:
                    check(after.summary.firstWay == before.summary.firstWay + 1 && after.summary.open == before.summary.open - 1,
                          "\(way.name): a first start that worked (\(after.summary))")
                case .failed:
                    check(known || after.proofs[game.key]?.failed.contains("dxvk") == true, "\(way.name): its way's failure")
                    check(after.summary == before.summary && after.scores == before.scores, "\(way.name): nothing else moves")
                default:
                    check(after.summary == before.summary, "\(way.name), known \(known): the first starts' count as before (\(after.summary))")
                    check(after.strict == before.strict, "\(way.name), known \(known): … from the strict count on too")
                    check(after.scores == before.scores, "\(way.name), known \(known): the sort's scores as before")
                    if way.picture == true {
                        // Its picture: on a way the start's `known` had as worked already.
                        var proof = after.proofs[game.key]
                        check(proof.map { $0.picture.isSubset(of: $0.worked) } == true, "\(way.name): its picture on a way that worked")
                        proof?.picture = before.proofs[game.key]?.picture ?? []
                        check(proof == before.proofs[game.key], "\(way.name): nothing else in the proof")
                    } else {
                        check(after.proofs == before.proofs, "\(way.name), known \(known): every proof as before")
                    }
                }
            }
        }
        // Red proof of the choice for the proven way: a second `worked` would have made the never-working first start one
        // that worked on its first way.
        let file = record("exit-worked")
        StartEvidence.note(.started, game: .steam(300), way: "dxvk", known: false, kind: unity, to: file)
        StartEvidence.note(.ended, game: .steam(300), way: "dxvk", reason: "quit by the player", picture: false, seconds: 20, to: file)
        StartEvidence.note(.started, game: .steam(300), way: "dxvk", known: true, kind: unity, to: file)
        let open = StartEvidence.summary(StartEvidence.load(from: file))
        StartEvidence.note(.worked, game: .steam(300), way: "dxvk", to: file)
        check(open.open == 1 && StartEvidence.summary(StartEvidence.load(from: file)).firstWay == 1,
              "a worked after a proven way's start counts as a first start that worked: why it's an end with a picture")
    }

    // MARK: - Closed at Nightforge's start

    static func write(_ entries: [StartEvidence.Entry], to file: URL) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        let text = entries.compactMap { try? encoder.encode($0) }.map { String(decoding: $0, as: UTF8.self) }.joined(separator: "\n") + "\n"
        try? text.write(to: file, atomically: true, encoding: .utf8)
    }

    static func closingAtLaunch() {
        func line(_ minutes: Double, _ game: String, _ event: StartEvidence.Event, _ way: String, known: Bool? = nil,
                  picture: Bool? = nil) -> StartEvidence.Entry {
            // From the strict count on, so that both counts have something to count.
            var entry = StartEvidence.Entry(at: StartEvidence.sinceStrict.addingTimeInterval(minutes * 60), game: game, event: event,
                                            way: way, known: known)
            if event == .started { entry.kind = unity }
            entry.picture = picture
            return entry
        }
        let file = record("left-open")
        write([
            line(0, "steam.1", .started, "dxmt", known: false), line(3, "steam.1", .worked, "dxmt"),
            line(10, "steam.2", .started, "dxvk", known: false),                                    // Nightforge quit while it was watched
            line(20, "steam.3", .started, "d3dmetal", known: false), line(21, "steam.3", .failed, "d3dmetal"),
            line(21.5, "steam.3", .started, "dxmt", known: false),                                  // the ladder's next way, left open
            line(30, "steam.4", .started, "dxmt", known: true), line(34, "steam.4", .ended, "dxmt", picture: true),
            line(40, "steam.5", .started, "dxmt", known: false), line(41, "steam.5", .failed, "dxmt"), line(41, "steam.5", .gaveUp, "dxmt"),
            line(50, "steam.6", .started, "dxmt", known: true),                                     // a proven way's good start before 21.12.
            line(60, "steam.1", .started, "dxmt", known: true),                                     // the game's last start, open
            line(70, "steam.7", .started, "wined3d", known: false), line(71, "steam.7", .ended, "wined3d", picture: false),
        ], to: file)
        let before = readings(file)
        check(before.summary == StartEvidence.Summary(firstWay: 1, laterWay: 0, noWay: 1, open: 3) && before.strict == before.summary,
              "the record's first starts: \(before.summary)")
        let open = StartEvidence.leftOpen(StartEvidence.load(from: file))
        check(open.map(\.game) == ["steam.2", "steam.3", "steam.6", "steam.1"] && open.map(\.way) == ["dxvk", "dxmt", "dxmt", "dxmt"],
              "each game's last start without an end, in the order they began (\(open.map(\.game)))")
        let count = lines(file).count
        check(StartEvidence.closeLeftOpen(in: file) == 4, "the four closed")
        let appended = Array(StartEvidence.load(from: file).suffix(4))
        check(appended.allSatisfy { $0.event == .ended && $0.picture == nil && $0.seconds == nil && $0.reason == Reason.leftOpen },
              "as ended, not judged (\(appended.map(\.reason)))")
        check(appended.count == 4 && zip(appended, open).allSatisfy { $0.game == $1.game && $0.way == $1.way && $0.at == $1.at },
              "each on its start's way, with its start's own time")
        check(lines(file).count == count + 4 && Array(lines(file).prefix(count)).count == count, "appended, nothing rewritten")
        check(readings(file) == before, "the readers count as before the closing (\(readings(file).summary))")
        check(StartEvidence.closeLeftOpen(in: file) == 0 && StartEvidence.leftOpen(StartEvidence.load(from: file)).isEmpty,
              "once: the next start of Nightforge finds nothing open")

        // A start this Nightforge holds open is under way: not closed, and gets its own end.
        let held = record("left-open-held")
        let start = StartEvidence.begin(game: .steam(8), way: "dxvk", known: false, kind: unity, to: held)
        check(StartEvidence.closeLeftOpen(in: held) == 0 && StartEvidence.openStart(of: .steam(8), in: held) == start,
              "a start held open here isn't closed")
        check(StartEvidence.close(start, .notStarted(calledOff: true, seconds: 2)) && lines(held).count == 2, "… and gets its own end")

        // Another Nightforge runs (the release beside a test build, one record): it may be watching a start – nothing closed.
        let shared = record("left-open-shared")
        write([line(0, "steam.9", .started, "dxmt", known: false)], to: shared)
        StartEvidence.closeLeftOpenAtLaunch(otherCopies: ["/Applications"], file: shared)
        check(lines(shared).count == 1, "with another Nightforge running nothing is closed")
        StartEvidence.closeLeftOpenAtLaunch(otherCopies: [], file: shared)
        check(lines(shared).count == 2 && StartEvidence.load(from: shared).last?.reason == Reason.leftOpen, "alone it closes")

        // … and a start of a game whose last line there is an open `started` (another Nightforge's, which the launch left
        // alone): `begin` reads the record, closes the old one as not judged, then writes its own.
        let twoCopies = record("left-open-begin")
        write([line(0, "steam.9", .started, "dxmt", known: false), line(5, "steam.4", .started, "dxvk", known: false),
               line(6, "steam.4", .ended, "dxvk", picture: false)], to: twoCopies)
        let fresh = StartEvidence.begin(game: .steam(9), way: "dxvk", known: false, to: twoCopies)
        let seen = StartEvidence.load(from: twoCopies)
        check(seen.count == 5 && seen[3].game == "steam.9" && seen[3].event == .ended && seen[3].reason == Reason.leftOpen
              && seen[3].way == "dxmt" && seen[3].at == seen[0].at && seen[4].event == .started && seen[4].way == "dxvk",
              "begin closes the game's old open start in the record first, then writes its own (\(seen.map { "\($0.game) \($0.event)" }))")
        check(StartEvidence.leftOpen(seen).map(\.game) == ["steam.9"] && StartEvidence.close(fresh, .notStarted(calledOff: true, seconds: 1)),
              "only the new one is open, and it gets its end")
        let ended = StartEvidence.begin(game: .steam(4), way: "dxvk", known: false, to: twoCopies)
        check(StartEvidence.load(from: twoCopies).filter { $0.reason == Reason.leftOpen }.count == 1, "a game whose last start has an end: nothing closed")
        _ = ended
    }

    /// The record as it is on this Mac, copied into a test folder (NIGHTFORGE_EVIDENCE_COPY): closed in place, its readers
    /// before and after. Never the real record.
    static func copyOfTheRecord() {
        guard let path = ProcessInfo.processInfo.environment["NIGHTFORGE_EVIDENCE_COPY"], !path.isEmpty else { return }
        let copy = URL(fileURLWithPath: path)
        guard !copy.standardizedFileURL.path.contains("/Library/Application Support/Nightforge/") else {
            check(false, "the copy lies in Nightforge's data folder: not closed")
            return
        }
        let count = lines(copy).count
        let before = readings(copy)
        let open = StartEvidence.leftOpen(StartEvidence.load(from: copy)).count
        let closed = StartEvidence.closeLeftOpen(in: copy)
        let after = readings(copy)
        check(closed == open && lines(copy).count == count + closed, "the copy: every start left open closed, appended (\(closed) of \(open))")
        check(after == before, "the copy: its readers count as before")
        print("  copy: \(count) lines, \(closed) closed; first starts \(before.summary) → \(after.summary); from the strict count "
              + "\(before.strict) → \(after.strict); \(before.proofs.count) proofs alike: \(after.proofs == before.proofs), "
              + "scores alike: \(after.scores == before.scores)")
    }

    // MARK: - LibraryModel's start loop and watch

    static func loopAndWatch() {
        let model = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        check(!model.isEmpty, "LibraryModel.swift read")
        for event in ["started", "worked", "failed", "ended"] {
            check(!model.contains("StartEvidence.note(.\(event)"), "no \(event) written past begin and close")
        }
        check(model.components(separatedBy: "StartEvidence.begin(").count == 2, "one start on record: begin, once")
        check(model.contains("defer { if let open, !watchHasIt { StartEvidence.close(open, .noJudgement) } }"),
              "the loop's turn closes what a way out left, unless the watch has the start")
        check(model.contains("defer { if let open { StartEvidence.close(open, .noJudgement) } }"), "… and so does the watch")
        check(model.contains("watchHasIt = true\n                    confirmOnceDrawing(game, attempts: automatic ? attempts : [], open: open,"),
              "the watch gets the start where it's handed over")
        // Each way out, by the end it writes (`exits`), as often as it's there: 3 the cancel checks before the game is handed
        // over and `guard started`; 4 `guard watchFirstSeconds`; 5 the launcher wait called off; 6 called off by a new start
        // after a start without a picture (twice) and a game that may still run; 7 the engine before; 8 the watch not begun;
        // 2 a proven way's start that counted as working, in the first seconds and in the watch; at `guard started` the player's
        // end while Steam set the game up, quit or called off (SteamSetup).
        let uses: [(String, Int)] = [
            ("closeStart(.notStarted(calledOff: true", 3), ("closeStart(.notStarted(calledOff: Task.isCancelled", 1), ("closeStart(.notWatched)", 1),
            ("closeStart(.quitInSetup(", 1), ("closeStart(.calledOffInSetup(", 1),
            ("closeStart(.calledOffAtLauncher(", 1), ("closeStart(.calledOffByNewStart(", 2), ("closeStart(.mayStillRun(", 1),
            ("closeStart(.engineBefore(", 1), ("closeStart(.worked(proven: wayConfirmed", 1),
            ("StartEvidence.close(open, .worked(proven: wasConfirmed", 1), ("StartEvidence.close(open, .calledOffByNewStart(", 1),
            ("noteEnded(StartEvidence.Reason.calledOffByNewStart, picture: true)", 1),
        ]
        for (use, count) in uses {
            let found = model.components(separatedBy: use).count - 1
            check(found == count, "\(use): \(count) way(s) out, found \(found)")
        }
        if let guardAt = model.range(of: "guard launchingID != game.id else {") {
            check(model[guardAt.upperBound...].prefix(400).contains("StartEvidence.close(open, .calledOffByNewStart("),
                  "the watch not begun for a new Play closes the start (8)")
        } else {
            check(false, "the watch's guard for a new Play")
        }
        // The same way again with only the settings file fixed has its end too: no `if onLadder` around it any more.
        check(!model.contains("if onLadder { noteFailed() }"), "the same way again: its failure on record, the recipe changed or not")
        let app = (try? String(contentsOfFile: "Sources/Nightforge/App.swift", encoding: .utf8)) ?? ""
        if let initAt = app.range(of: "init() {"), let closing = app.range(of: "StartEvidence.closeLeftOpenAtLaunch()"),
           let body = app.range(of: "var body: some Scene") {
            check(initAt.lowerBound < closing.lowerBound && closing.lowerBound < body.lowerBound,
                  "Nightforge's start closes what the last session left open, in App.init, before any window or start (1)")
        } else {
            check(false, "App.init closes what the last session left open (1)")
        }
    }
}
