import Foundation

/// What a game test writes: report.json for tools – each game's entry carries compat-report.yml's
/// fields under the same names and words (CompatReport), so the compatibility list can count it
/// like a player's report – and report.md, a short German summary for people. Both go into the
/// repository (docs/spieletest, scripts/import-game-test.py): no paths, no account names.
extension GameTest {
    struct Entry: Codable, Equatable {
        // compat-report.yml's fields.
        var game: String
        /// steam, epic, gog
        var store: String
        /// The store's ID: Steam's app ID, Epic's app name, GOG's product ID.
        var storeID: String
        /// windows, mac
        var platform: String
        /// good, problems, no-start; nil when it wasn't tried.
        var result: String?
        /// The way it last started with (`LaunchAttempt.id`), "mac" for a Mac version.
        var way: String?
        /// GameRating.Issue's words: crashed, lowFrameRate.
        var issues: [String] = []

        // What the run saw.
        var outcome: Outcome
        var skip: Skip?
        var ways: [Way] = []
        var notYet: Bool?
        /// From the test basket: the way expected first, the popular games this result stands for.
        var hint: String?
        var standsFor: [String]?
        /// The Mac's load just before it started.
        var load: Load?
        var startedAt: Date?
        var secondsToProcess: Double?
        var secondsToPicture: Double?
        /// With a picture: seconds from it to a crash report the game left (`GameTest.crashAfterPicture`). Such a start
        /// has issues "crashed", so its result isn't "good", and its check.start says "crashAfterPicture". With the outcome
        /// `crash`: seconds from its picture to its end, a crash by Wine's word in the log (PictureCrash).
        var secondsToCrash: Double?
        var frames: Frames?
        /// With a picture, since format 2: the size it drew at, the limit it was held to, why no frames (GameTestMeasure).
        var measure: Measure?
        /// Since format 2: whether this run saw a clean start and a frame rate that counts (`GameTest.check`);
        /// nil when it wasn't started. And what the game takes on the disk.
        var check: Check?
        var sizeBytes: Int64?
        /// wine.log's error lines since the start (GameLog.errors), when it had no picture or ended.
        var errors: [String]?
        /// Where it hung (`topOfStack`).
        var stack: [String]?
        /// Why no sample was taken of a game that hung (GameTest.handsOff): "ownAntiCheat", "antiCheat".
        var noSample: String?
        /// In German, for people: what else came up.
        var notes: [String]?
        /// Files in the run's folder with more: the log since the start, the sample.
        var files: [String]?

        init(_ candidate: Candidate, outcome: Outcome, skip: Skip? = nil) {
            game = candidate.name
            store = candidate.store.rawValue
            storeID = candidate.storeID
            platform = candidate.platform.rawValue
            self.outcome = outcome
            self.skip = skip
            notYet = candidate.notYet ? true : nil
            hint = candidate.hint
            standsFor = candidate.standsFor
            sizeBytes = candidate.sizeBytes
            if skip != nil, let note = candidate.skipNote { notes = [note] }
        }

        static func skipped(_ candidate: Candidate, _ skip: Skip) -> Entry {
            Entry(candidate, outcome: .skipped, skip: skip)
        }

        /// Every text in it without what identifies the player (GameLog.redacted).
        func redacted(home: String = NSHomeDirectory(), user: String = NSUserName()) -> Entry {
            func clean(_ text: String) -> String { GameLog.redacted(text, home: home, user: user) }
            var entry = self
            entry.game = clean(game)
            entry.errors = errors?.map(clean)
            entry.stack = stack?.map(clean)
            entry.notes = notes?.map(clean)
            return entry
        }
    }

    struct Report: Codable, Equatable {
        /// 2 (14.11.2026): `measure`, `check` and `sizeBytes` per game, the frames' slowest and source, `built`,
        /// `onBattery`, `lowPower`, `frameLog`, `wineFps`.
        /// A format 1 report reads as before.
        static let format = 2
        static let underRosetta = "x86_64 under Rosetta"

        var formatVersion = Report.format
        var started: Date
        var finished: Date?
        /// Ended early by `gameTest.stop`.
        var stopped = false
        var nightforge: String
        /// When this Nightforge was built (its program's date): test builds between two versions share the
        /// version, not this. Since format 2.
        var built: Date?
        /// The engine's parts (EngineBuild.parts): "winecx@4.7.3", "dxmt@…".
        var engine: [String]?
        /// Chip and macOS.
        var mac: String
        /// How Wine ran, so a later engine's run isn't compared with this one blindly. Missing in reports
        /// from before 8.11.2026, which all ran under Rosetta.
        var runsOn: String? = Report.underRosetta
        var pictureWait: Double
        var playSeconds: Double
        /// Minutes the run waited for a locked screen.
        var waitedLocked: Int?
        /// Minutes the run waited for a process list (ps not answering) before it ended or started a game.
        var waitedProcessList: Int?
        /// The Mac's load when the first game started, after waiting up to `loadPatience` for it to drop.
        var load: Load?
        /// The Mac ran on battery, or in Low Power Mode, when the run began: its frame rates don't compare
        /// with a run on mains (the battery's 30 FPS, a CPU and GPU held back). Only written when true.
        var onBattery: Bool?
        var lowPower: Bool?
        /// The run's starts had Apple's Metal HUD log their frames (GameTest.logsFrames): a picture without
        /// frame rates on D3DMetal or DXVK then says the HUD logged none, not that the way reports none.
        /// Only written when true.
        var frameLog: Bool?
        /// Wine's fps channel was on for the run (the engine test's switch `wineDebug` with "+fps",
        /// GameTest.wineFpsOn): Wine's own Direct3D then says its frame rate, and a picture on it without one
        /// says the log held none. Only written when true.
        var wineFps: Bool?
        /// The test basket it went by: when it was built, how many games it has, how many of them are installed here.
        var basket: BasketUse?
        /// In German, for people: what else came up (a basket that couldn't be read).
        var notes: [String]?
        var games: [Entry] = []

        /// For writing: the run's own notes through GameLog.redacted as the entries' are (a basket's file
        /// name may be anything).
        func redacted(home: String = NSHomeDirectory(), user: String = NSUserName(), machine: [String] = GameLog.machineNames) -> Report {
            var report = self
            report.notes = notes?.map { GameLog.redacted($0, home: home, user: user, machine: machine) }
            return report
        }

        struct BasketUse: Codable, Equatable {
            var generated: String?
            var entries: Int
            var installed: Int
        }
    }

    static func json(_ report: Report) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(report)) ?? Data()
    }

    static func report(from data: Data) -> Report? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(Report.self, from: data)
    }

    /// Whether `text` still holds what GameLog.redacted takes out: whatever redacting it once more
    /// would change – the home folder, the account name in a path or as a word, an external drive's
    /// name, the Mac's names as words (a Mac called "Mini" or "Studio" mustn't stop every import),
    /// the temp folder, e-mail addresses, tokens and sign-in arguments, Steam and GOG ids. Redacted
    /// text stays as it is (its "<drive>", "<computer>", "<hidden>" …). macOS's own /System/Volumes is
    /// no drive.
    static func leaks(_ text: String, home: String = NSHomeDirectory(), user: String = NSUserName(),
                      machine: [String] = GameLog.machineNames) -> Bool {
        let plain = text.replacingOccurrences(of: "/System/Volumes/", with: "/System/")
        return GameLog.redacted(plain, home: home, user: user, machine: machine) != plain
    }

    /// The run's folder, and its date for docs/spieletest: "2026-11-03-0112".
    static func folderName(_ date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        return formatter.string(from: date)
    }

    /// A file name for a game's log or sample: its key without anything a path could make of it.
    static func fileName(_ key: String, _ suffix: String) -> String {
        String(key.map { $0.isLetter || $0.isNumber || "._-".contains($0) ? $0 : "_" }) + "." + suffix
    }

    // MARK: - The German summary

    static func summary(_ report: Report, timeZone: TimeZone = .current) -> String {
        func time(_ date: Date, _ format: String) -> String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "de_DE")
            formatter.timeZone = timeZone
            formatter.dateFormat = format
            return formatter.string(from: date)
        }
        let tried = report.games.filter { $0.outcome != .skipped && $0.outcome != .needsPlayer }
        let pictures = tried.filter { $0.outcome == .picture }
        let without = tried.filter { $0.outcome != .picture }
        let calledOff = report.games.filter { $0.outcome == .needsPlayer }
        let skipped = report.games.filter { $0.outcome == .skipped }

        var lines = ["# Spieletest vom \(time(report.started, "d.M.yyyy"))", ""]
        lines.append((["Nightforge \(report.nightforge)"] + (report.engine ?? []) + [report.mac]).joined(separator: " · "))
        let end = report.finished.map { ", Ende \(time($0, "HH:mm"))" } ?? ", noch nicht fertig"
        lines.append("Start \(time(report.started, "HH:mm"))\(end)\(report.stopped ? " (angehalten)" : ""). "
                     + "Je Spiel bis \(Int(report.pictureWait)) s auf das erste Bild gewartet, mit Bild \(Int(report.playSeconds)) s laufen lassen.")
        if let load = report.load {
            lines.append("Systemlast zu Beginn: \(decimal(load.average)) bei \(load.cores) Kernen – "
                         + (load.low ? "niedrig." : "hoch: Andere Arbeit lief mit, die FPS-Werte sind nicht verlässlich."))
        }
        if report.frameLog == true {
            lines.append("Apples Metal-HUD hat die Frames mitgeschrieben (unsichtbar, wo die Leistungsanzeige aus ist): "
                         + "FPS-Werte auf jedem Weg, der über Metal zeichnet.")
        }
        if report.wineFps == true {
            lines.append("Wines fps-Kanal war an: WineD3D-Spiele melden ihre Bildrate (Ø und tiefste zehn Sekunden, kein 1-%-Tief).")
        }
        let busy = report.games.filter { $0.load?.low == false && $0.outcome != .skipped }.count
        if busy > 0 {
            lines.append("Bei \(busy) \(busy == 1 ? "Spiel" : "Spielen") war die Last beim Start hoch (in der Tabelle markiert).")
        }
        if let basket = report.basket {
            lines.append("Testkorb vom \(basket.generated.map { String($0.prefix(10)) } ?? "–"): \(basket.entries) Einträge, "
                         + "\(basket.installed) davon hier installiert und zuerst gespielt. Die übrigen bräuchten einen Download.")
        }
        for note in report.notes ?? [] { lines.append(note) }
        if let locked = report.waitedLocked, locked > 0 {
            lines.append("Der Bildschirm war gesperrt: \(locked) min gewartet.")
        }
        if let blind = report.waitedProcessList, blind > 0 {
            lines.append("Ohne Prozessliste (ps antwortete nicht): \(blind) min gewartet.")
        }
        lines.append("")
        var counts = "**\(tried.count) gestartet: \(pictures.count) mit Bild"
        if !without.isEmpty {
            let kinds: [(Outcome, String)] = [(.crash, "abgestürzt"), (.hang, "hängt"), (.startWindow, "braucht einen Klick im Startfenster"),
                                              (.dialog, "wartet auf einen Klick"), (.unknown, "unbekannt"),
                                              (.noWindow, "ohne Fenster"), (.noStart, "nicht gestartet")]
            let parts = kinds.compactMap { kind, word in
                let count = without.filter { $0.outcome == kind }.count
                return count > 0 ? "\(count) \(word)" : nil
            }
            counts += ", \(without.count) ohne (\(parts.joined(separator: ", ")))"
        }
        if !calledOff.isEmpty { counts += ". \(calledOff.count) abgebrochen" }
        if !skipped.isEmpty { counts += ". \(skipped.count) nicht gestartet" }
        lines += [counts + ".**", ""]

        if !tried.isEmpty || !calledOff.isEmpty {
            lines += ["| Spiel | Laden | Fassung | Weg | Ergebnis | Bild nach | FPS Ø / tief |", "|---|---|---|---|---|---|---|"]
            for entry in tried + calledOff {
                let cells = [cell(entry.game), storeLabel(entry.store), entry.platform == "mac" ? "Mac" : "Windows",
                             cell(waysText(entry)), cell(german(entry)),
                             entry.secondsToPicture.map { "\(Int($0.rounded())) s" } ?? "–", framesText(entry)]
                lines.append("| " + cells.joined(separator: " | ") + " |")
            }
            lines.append("")
        }

        lines += measures(report)
        lines += checklist(report)

        let troubled = report.games.filter { entry in
            entry.outcome != .skipped && (entry.outcome != .picture || !entry.issues.isEmpty || entry.notes != nil)
        }
        if !troubled.isEmpty {
            lines += ["## Genauer", ""]
            for entry in troubled {
                lines += ["### \(entry.game) (\(storeLabel(entry.store)), \(entry.platform == "mac" ? "Mac" : "Windows"))", ""]
                lines.append("\(german(entry)). Wege: \(waysText(entry))." + (entry.hint.map { " Erwartet laut Testkorb: \($0)." } ?? ""))
                for note in entry.notes ?? [] { lines.append("- \(note)") }
                if let stack = entry.stack, !stack.isEmpty {
                    lines += ["", "Wo es hängt (sample):", "", "```"] + stack + ["```"]
                } else if let why = entry.noSample {
                    lines += ["", "Wo es hängt: \(noSampleText(why))."]
                }
                if let errors = entry.errors, !errors.isEmpty {
                    lines += ["", "Fehler im wine.log:", "", "```"] + errors + ["```"]
                }
                if let files = entry.files, !files.isEmpty {
                    lines += ["", "Mehr im Ordner des Laufs: " + files.joined(separator: ", ")]
                }
                lines.append("")
            }
        }

        if !skipped.isEmpty {
            lines += ["## Nicht gestartet", ""]
            for entry in skipped {
                let note = entry.notes.map { " (" + $0.joined(separator: "; ") + ")" } ?? ""
                lines.append("- \(entry.game) (\(storeLabel(entry.store))): \(entry.skip?.german ?? "–")\(note)")
            }
            lines.append("")
        }
        lines.append("Für die Kompatibilitätsliste: report.json (Format \(report.formatVersion)), je Spiel game, store, storeID, result, way, issues wie im Meldeformular.")
        return lines.joined(separator: "\n") + "\n"
    }

    private static func storeLabel(_ store: String) -> String {
        Provider(rawValue: store)?.label ?? store
    }

    private static func cell(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
    }

    private static func waysText(_ entry: Entry) -> String {
        if entry.ways.isEmpty { return entry.way ?? "–" }
        return entry.ways.map(\.way).joined(separator: " → ")
    }

    private static func german(_ entry: Entry) -> String {
        var text: String
        switch entry.outcome {
        case .picture: text = "Bild"
        case .noWindow: text = "kein Fenster, beendet"
        case .crash: text = entry.secondsToCrash.map { "abgestürzt \(decimal($0)) s nach dem ersten Bild (laut wine.log)" } ?? "abgestürzt ohne Bild"
        case .hang: text = "hängt ohne Bild"
        case .unknown: text = "unbekannt: keine Prozessliste (ps antwortete nicht)"
        case .startWindow: text = "braucht einen Klick: Startfenster des Spiels (Unity, „Play!“)"
        case .dialog: text = "wartet auf einen Klick in seinem eigenen Fenster (Starter oder Dialog)"
        case .noStart: text = "nicht gestartet"
        case .needsPlayer: text = "abgebrochen: " + (entry.skip?.german ?? "brauchte den Spieler")
        case .skipped: text = "nicht gestartet: " + (entry.skip?.german ?? "–")
        }
        if entry.outcome == .crash {
            // Said already.
        } else if let crash = entry.secondsToCrash {
            text += ", \(decimal(crash)) s nach dem Bild abgestürzt (Absturzbericht)"
        } else if entry.issues.contains("crashed") { text += ", danach von selbst beendet" }
        if entry.issues.contains("lowFrameRate") { text += ", wenig FPS" }
        if entry.notYet == true { text += " (laut Profil „noch nicht“)" }
        return text
    }

    private static func decimal(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}
