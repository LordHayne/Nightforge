// Small logic no other series reaches, with the values that hurt: the download lines (nothing known, the whole file,
// no size), every launch phase's words in both languages, a damaged rating, a test day in a profile's note,
// and the move of Nightforge's data folder when the new one already exists: tests/SmallLogicTest/run.sh
import Foundation

@main
struct SmallLogicTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() {
        TestDefaults.useWorkFolder()
        downloadLines()
        phases()
        repairs()
        errorBox()
        ratings()
        testDays()
        moving()
        damagedLogNumbers()
        print(failures == 0 ? "✓ Small logic" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    static func game(_ install: InstallState) -> Game {
        var game = Game(gameID: .steam(4000), name: "G", bottle: Engine.bottle, steamRoot: Engine.bottle.url, steamExeWindowsPath: "",
                        installDir: Engine.bottle.url, sizeOnDisk: 1)
        game.install = install
        return game
    }

    static func downloadLines() {
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        check(DownloadsPanel.status(fraction: 0.37, total: 0, rate: nil).progress == "37%", "no size known: the percent alone")
        let sized = DownloadsPanel.status(fraction: 0.5, total: 2_000_000_000, rate: nil)
        check(sized.progress.hasPrefix("50% of ") && sized.speed == nil, "with a size: \(sized)")
        check(DownloadsPanel.status(fraction: 0, total: 1, rate: nil).progress.hasPrefix("0%"), "just begun")
        check(DownloadsPanel.status(fraction: 1, total: 1, rate: nil).progress.hasPrefix("100%"), "the end")
        UserDefaults.standard.set("german", forKey: AppLanguage.storageKey)
        check(!DownloadsPanel.status(fraction: 0.5, total: 2_000_000_000, rate: nil).progress.contains("%@"), "in German too, with no placeholder left")
        check(DownloadsPanel.status(fraction: 0.5, total: 0, rate: nil).progress == "50 %" && Format.percent(7) == "7 %", "German puts a space before the sign")
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)

        check(DownloadsButton.progress([]) == 0, "nothing downloading: 0, not a division by nothing")
        check(DownloadsButton.progress([game(.downloading(nil))]) == 0, "one without a share yet: 0")
        check(abs(DownloadsButton.progress([game(.downloading(0.5)), game(.downloading(1))]) - 0.75) < 0.0001, "the average")
    }

    static func phases() {
        let all: [LaunchPhase] = [.startingSteam, .startingSteamForMac, .signingIn, .signingInAgain, .steamCloudSync, .signInInSteamWindow, .signInAgain,
                                  .savingToCloud, .settingUp, .steamPreparing, .settingUpDotNet, .restartingSteam, .restartingSteamForGame, .steamNotResponding,
                                  .retrying("DXVK"), .updating(0.42), .updating(nil), .signingInEpic, .syncingSaves,
                                  .rollingBack, .heldEngine, .settingUpWindowsParts(nil), .settingUpWindowsParts("vcredist")]
        for language in ["english", "german"] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            for phase in all {
                check(!phase.title.isEmpty && !phase.title.contains("%@") && !phase.title.contains("%ld"), "\(phase) in \(language): “\(phase.title)”")
                check(!phase.hint.isEmpty && !phase.hint.contains("%@"), "\(phase)'s line under it, in \(language): “\(phase.hint)”")
            }
        }
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        check(LaunchPhase.updating(0.42).title == "Updating … 42%", "how far an update is: \(LaunchPhase.updating(0.42).title)")
        check(LaunchPhase.retrying("DXVK").title.contains("DXVK"), "which way it tries next")
        // The curtain's line (the user, 22.11.2026: "at a console nobody wants to know what happens technically"): none
        // while Nightforge only works, the light on the seam says it's under way; a line where the player has something to
        // do, and an update's figures.
        let silent: [LaunchPhase] = all.filter {
            switch $0 {
            case .signInInSteamWindow, .signInAgain, .updating, .steamPreparing: return false
            default: return true
            }
        } + [.licenceAnswered, .startingBattleNet]
        for phase in silent {
            check(phase.curtainTitle == nil && phase.curtainSentence == nil, "\(phase): nothing on the curtain")
        }
        for phase in [LaunchPhase.signInInSteamWindow, .signInAgain, .signInInBattleNetWindow, .battleNetAsks] {
            check(phase.curtainTitle == phase.title && phase.curtainSentence != nil, "\(phase): the player acts, the curtain says where")
        }
        check(LaunchPhase.steamPreparing.curtainTitle == "Steam is getting the game ready …" && LaunchPhase.steamPreparing.onlyTheFirstTime
              && LibraryModel.phaseExplainsWait(.steamPreparing), "Steam's setup says so on the curtain")
        UserDefaults.standard.set("german", forKey: AppLanguage.storageKey)
        check(LaunchPhase.steamPreparing.curtainTitle == "Steam bereitet das Spiel vor …", "in German: \(LaunchPhase.steamPreparing.curtainTitle ?? "nil")")
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        check(LaunchPhase.updating(0.42).curtainTitle == "Updating … 42%" && LaunchPhase.updating(nil).curtainTitle == "Updating …",
              "an update keeps its figures")
        check([LaunchPhase.settingUp, .settingUpDotNet, .settingUpWindowsParts("vcredist"), .settingUpWindowsParts(nil)].allSatisfy(\.onlyTheFirstTime)
              && !LaunchPhase.startingSteam.onlyTheFirstTime && !LaunchPhase.restartingSteam.onlyTheFirstTime, "what's done once per game")
        // Nothing on the curtain ever says something's wrong while a start only takes its time.
        for language in ["english", "german"] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            let words = all.flatMap { [$0.curtainTitle, $0.curtainSentence].compactMap { $0 } } + [LaunchPhase.firstTimeSentence, LaunchPhase.macOSUpdateSentence]
                + [CurtainEscape.Reason.storeQuiet, .updating, .updateStuck].flatMap { reason in
                    [CurtainEscape.tip(reason, pad: nil).text, CurtainEscape.tip(reason, pad: PadSymbols()).text] }
            for text in words {
                for fault in ["stuck", "Stuck", "hängen", "Hängt", "hängt"] {
                    check(!text.contains(fault), "on the curtain in \(language) without “\(fault)”: “\(text)”")
                }
            }
            check(LaunchPhase.firstTimeSentence == (language == "german" ? "Beim ersten Mal dauert es etwas länger." : "The first time takes a little longer."),
                  "the first time's sentence in \(language)")
        }
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        // A planned restart for the game's settings never sounds like a fault (the user, 22.11.2026: "Konsolen-Feeling");
        // waiting for Steam's own sign-in says no more than that; the cloud line only where Steam signs in afresh.
        for language in ["english", "german"] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            let planned = LaunchPhase.restartingSteamForGame
            for text in [planned.title, planned.hint] {
                for fault in ["stuck", "hängen", "fix", "behebt", "Restarting", "neu gestartet"] {
                    check(!text.contains(fault), "a planned restart in \(language) without “\(fault)”: “\(text)”")
                }
            }
            check(planned.title != LaunchPhase.restartingSteam.title, "\(language): the planned restart has a line of its own")
            check(LaunchPhase.signingIn.hint != LaunchPhase.signingInAgain.hint
                  && !LaunchPhase.signingIn.hint.lowercased().contains("cloud") && LaunchPhase.signingInAgain.hint.lowercased().contains("cloud"),
                  "\(language): the cloud line only where Steam signs in afresh")
            check(LaunchPhase.signingIn.title == LaunchPhase.signingInAgain.title, "\(language): both say they sign in")
            check(!LaunchPhase.steamCloudSync.hint.contains(LaunchPhase.signingInAgain.hint), "\(language): the cloud sync isn't a sign-in")
        }
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        check(LibraryModel.restartPhase(stuck: false) == .restartingSteamForGame && LibraryModel.restartPhase(stuck: true) == .restartingSteam,
              "the settings alone: the planned restart; stuck (with or without settings): the fault")
        // A repair's try is for the log, the end of a start for the curtain.
        check(LaunchRepair.onceMore.curtainTitle == nil && LaunchRepair.settingUp.curtainTitle == nil && LaunchRepair.settingUp.curtainDetail == nil
              && LaunchRepair.gaveUp.curtainTitle == LaunchRepair.gaveUp.title && LaunchRepair.gaveUp.curtainDetail == LaunchRepair.gaveUp.detail,
              "a repair's try silent, the end said")
        check(LaunchPhase.updating(0.1).kind == LaunchPhase.updating(0.9).kind && LaunchPhase.retrying("DXVK").kind.contains("DXVK"),
              "an update's figures make no new phase in the log; the way does go there")
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
    }

    /// What the curtain says while Nightforge mends a start (LaunchRepair): one line, after the rule of 15.11.2026.
    static func repairs() {
        let all: [LaunchRepair] = [.looking, .again, .onceMore, .otherWay, .settingUp, .closerLook, .gaveUp, .rootAdded, .rootDeclined,
                                   .keptPlace, .noOtherWay, .guarded]
        let ends: [LaunchRepair] = [.settingUp, .gaveUp, .rootDeclined, .keptPlace, .noOtherWay, .guarded]
        for language in ["english", "german"] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            for repair in all {
                check(!repair.title.isEmpty && (repair.detail != nil) == ends.contains(repair) && !(repair.detail?.isEmpty ?? false),
                      "\(repair) in \(language): a line, a sentence only once or at the end")
                check(!repair.logLine.isEmpty, "\(repair): what left the screen is in the log")
            }
        }
        UserDefaults.standard.set("german", forKey: AppLanguage.storageKey)
        // The board's words ("Vorhang nach der Regel", the player's pick).
        check(Set([LaunchRepair.looking, .again, .onceMore, .otherWay, .closerLook, .rootAdded].map(\.title)) == ["Noch ein Versuch …"],
              "whatever Nightforge mends: one more try")
        check(LaunchRepair.settingUp.title == "Wird eingerichtet …" && LaunchRepair.settingUp.detail == "Nur beim ersten Mal.", "setting up, once")
        check(LaunchRepair.gaveUp.title == "Das hat nicht geklappt." && LaunchRepair.gaveUp.detail == "Gleich bist du zurück in der Bibliothek.", "the honest end")
        check(LaunchRepair.rootDeclined.title == "Das Spiel startet so nicht." && LaunchRepair.rootDeclined.detail == "Ohne das Zertifikat läuft es nicht.",
              "after the root question")
        // Nothing technical on the curtain: no way, no DLL, no layer.
        let technical = ["DXVK", "DXMT", "D3DMetal", "Wine", "DLL", "nvapi", "PhysX", "AVX", "Direct3D"]
        for language in ["english", "german"] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            for repair in all {
                let words = [repair.title, repair.detail ?? ""].joined(separator: " ")
                check(!technical.contains { words.contains($0) }, "\(repair) in \(language) says nothing technical: \(words)")
            }
        }
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        // "One more try …" right at the end of a start, before Nightforge has read why: only where a try can come.
        // An end that may be the player's own had the line too, up to 17.11.2026, and then the page.
        check(LaunchRepair.saysLooking(provenFirstShortEnd: false, endedAtOwnQuestion: false), "a start that failed: Nightforge looks into it, and says so")
        check(!LaunchRepair.saysLooking(provenFirstShortEnd: true, endedAtOwnQuestion: false),
              "a proven way's first short end is the player's by the look of it: no promise (its quiet start more says its own)")
        check(!LaunchRepair.saysLooking(provenFirstShortEnd: false, endedAtOwnQuestion: true)
              && !LaunchRepair.saysLooking(provenFirstShortEnd: true, endedAtOwnQuestion: true),
              "an end at the game's own question may be the player's choice: no promise before that's known")
        check(LaunchRepair.onceMore.title == LaunchRepair.looking.title && !LaunchRepair.onceMore.endsStart,
              "the quiet start more says the try once it comes")
        // What the decision after a failed start puts on the curtain.
        let learned = StartRecipe.Learned()
        check(LaunchRepair.after(.again(learned, why: ["nvidia-interface"])) == .again
              && LaunchRepair.after(.again(learned, why: [NextStart.fileEdits])) == .again, "the recipe changed: one more try")
        check(LaunchRepair.after(.again(learned, why: ["missing-runtime"])) == .settingUp
              && LaunchRepair.after(.again(learned, why: ["illegal-instruction", "missing-runtime"])) == .settingUp, "a runtime: setting up")
        check(LaunchRepair.after(.again(learned, why: [NextStart.closerLook])) == .closerLook, "a closer look")
        check(LaunchRepair.after(.again(learned, why: [NextStart.engineBefore])) == nil, "the engine before has its own line")
        check(LaunchRepair.after(.way(2, why: nil)) == .otherWay && LaunchRepair.after(.way(1, why: "refused-switch")) == .otherWay, "another way")
        check(LaunchRepair.after(.giveUp) == .gaveUp, "the honest end")
        // "One more try …" is a promise: where no start follows, the curtain says the end – a proven way that keeps
        // its place and a way chosen by hand ended without a word up to 15.11.2026, right after that line.
        check(LaunchRepair.after(.keepsItsPlace) == .keptPlace && LaunchRepair.after(.noOtherWay) == .noOtherWay, "a start that just ends says so")
        UserDefaults.standard.set("german", forKey: AppLanguage.storageKey)
        for end in [LaunchRepair.keptPlace, .noOtherWay] {
            check(end.title == LaunchRepair.gaveUp.title && end.detail == LaunchRepair.gaveUp.detail && end.title == "Das hat nicht geklappt.",
                  "\(end): the end in the words the curtain has for it already")
            check(end.logLine != LaunchRepair.gaveUp.logLine && !end.logLine.contains("every way"), "\(end): the log says which end it was")
        }
        let promise = LaunchRepair.looking.title
        for repair in all {
            check(repair.endsStart == (repair.title != promise && repair != .settingUp), "\(repair): a try is promised, or the end is said")
        }
        let steps: [(step: NextStart.Step, starts: Bool)] = [
            (.again(learned, why: ["nvidia-interface"]), true), (.again(learned, why: ["missing-runtime"]), true),
            (.again(learned, why: [NextStart.closerLook]), true), (.again(learned, why: [NextStart.fileEdits]), true),
            (.way(1, why: nil), true), (.way(2, why: "needs-d3d12"), true),
            (.giveUp, false), (.keepsItsPlace, false), (.noOtherWay, false),
        ]
        for (step, starts) in steps {
            check(LaunchRepair.after(step).map { !$0.endsStart } == starts, "\(step): the curtain promises a try exactly where one comes")
        }
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        check(LaunchRepair.endStands >= 2 && LaunchRepair.endStands <= 5, "the end stands long enough to read, not longer")
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
    }

    /// The game's own error box under the curtain (board way 1, 15.11.2026).
    static func errorBox() {
        let wake = "Alan Wake could not initialize your 3D graphics card. Technical: DEVICE_CREATE_ERROR - Not available"
        check(CloserLook.errorNotice(wake) && CloserLook.errorNotice("Failed to load SteamAPI")
              && CloserLook.errorNotice("Das Spiel konnte nicht gestartet werden."), "a box that reports a failure and asks nothing")
        check(CloserLook.errorNotice("Kein geeigneter D3D12 Adapter gefunden. Bitte prüfe die minimalen Voraussetzungen auf der Verkaufsseite.")
              && !CloserLook.errorNotice("Willkommen! DirectX 11 oder DirectX 12 wählst du in den Optionen.") && !CloserLook.errorNotice("DirectX 12 verwenden?"),
              "one that names DirectX 12 alone and asks nothing says it is missing (Guardians of the Galaxy, 22.12.2026)")
        check(!CloserLook.errorNotice("Fatal error! Would you like to send a crash report?") && !CloserLook.errorNotice("Start in safe mode?")
              && !CloserLook.errorNotice("Your graphics driver is older than recommended.") && !CloserLook.errorNotice(""),
              "one that asks, even after a failure, or only says something: not one")
        for language in ["english", "german"] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            let line = LibraryModel.curtainStatus(phase: nil, shaders: false, gameRuns: true, asks: true, errorBox: true)
            check(line == L10n.t("The game reports an error") && line?.isEmpty == false, "the line over an error box, in \(language): \(line ?? "nil")")
            let withPad = LibraryModel.curtainDetail(sentence: "hint", asks: true, errorBox: true, goesOn: true, pad: true)
            let withoutPad = LibraryModel.curtainDetail(sentence: "hint", asks: true, errorBox: true, goesOn: true, pad: false)
            let buttons = LibraryModel.curtainButtons(asks: true, errorBox: true, macOSAsks: false, pad: PadSymbols())
            check(withPad == L10n.t("Nightforge takes care of the rest.") && withoutPad?.contains("OK") == true
                  && buttons.map(\.label) == ["OK"], "under it what to press: the pad's OK as a button, without a pad in the sentence, in \(language)")
        }
        UserDefaults.standard.set("german", forKey: AppLanguage.storageKey)
        check(LibraryModel.curtainStatus(phase: nil, shaders: false, gameRuns: true, asks: true, errorBox: true) == "Das Spiel meldet einen Fehler"
              && LibraryModel.curtainDetail(sentence: nil, asks: true, errorBox: true, goesOn: true) == "Drück OK – Nightforge kümmert sich um den Rest.",
              "the board's words")
        check(LibraryModel.curtainDetail(sentence: nil, asks: true, errorBox: true) == "Drück OK – danach siehst du, was du tun kannst."
              && LibraryModel.curtainDetail(sentence: nil, asks: true, errorBox: true, pad: true) == "Danach siehst du, was du tun kannst.",
              "no start follows: nothing promised (God of War Ragnarök, 23.12.2026)")
        check(LibraryModel.curtainStatus(phase: nil, shaders: false, gameRuns: true, asks: true, crashed: true) == "Das Spiel ist abgestürzt"
              && LibraryModel.curtainDetail(sentence: nil, asks: true, crashed: true, pad: true) == "Schließ das Fenster – danach siehst du, was du tun kannst.",
              "a crash reporter's window: said so, with a pad too")
        check(LibraryModel.curtainDetail(sentence: nil, asks: true, errorBox: true, pressed: true) == "Nightforge kümmert sich um den Rest.",
              "pressed by Nightforge itself: nothing for the player to press (22.12.2026)")
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        // A question, macOS's question, or no box read: as before.
        check(LibraryModel.curtainStatus(phase: nil, shaders: false, gameRuns: true, asks: true)?.contains("asking") == true
              && LibraryModel.curtainDetail(sentence: "hint", asks: true, pad: true) == nil, "the game's question with a pad: no second line")
        check(LibraryModel.curtainStatus(phase: nil, shaders: false, gameRuns: true, asks: true, errorBox: true, macOSAsks: true)?.contains("macOS") == true,
              "macOS's question comes first")
        check(LibraryModel.curtainStatus(phase: nil, shaders: false, gameRuns: true, asks: false, errorBox: true) == nil,
              "no question on screen: no box said, no line")
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
    }

    static func ratings() {
        let defaults = TestDefaults.suite("ratings")
        let id = GameID.steam(4242)
        check(GameRatings.load(id, from: defaults) == nil, "not rated: nil")
        defaults.set(Data("not json".utf8), forKey: "rating.\(id.key)")
        check(GameRatings.load(id, from: defaults) == nil, "a damaged rating is none")
        defaults.set("a string", forKey: "rating.\(id.key)")
        check(GameRatings.load(id, from: defaults) == nil, "so is one of another type")
        GameRatings.save(.choice(good: false, issues: [.crashed], way: "dxmt -dx11"), for: id, to: defaults)
        check(GameRatings.load(id, from: defaults)?.issues == [.crashed] && GameRatings.load(id, from: defaults)?.way == "dxmt -dx11", "written, and read back")
    }

    static func testDays() {
        check(ProfileOrigin.testDay(in: nil) == nil && ProfileOrigin.testDay(in: "no date") == nil, "no note, no day")
        check(ProfileOrigin.testDay(in: "Tested 2026-99-99 on M5") == nil, "a date that doesn't exist: none")
        let day = ProfileOrigin.testDay(in: "Tested 2026-10-26 on M5: fine")
        check(day != nil, "the day of a note")
        if let day {
            UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
            let calendar = Calendar.current
            check(ProfileOrigin.daysAgo(day, now: day) == "today", "the same day: \(ProfileOrigin.daysAgo(day, now: day))")
            check(ProfileOrigin.daysAgo(day, now: calendar.date(byAdding: .day, value: 1, to: day)!) == "yesterday", "a day later")
            check(ProfileOrigin.daysAgo(calendar.date(byAdding: .day, value: 3, to: day)!, now: day) == "today", "a day ahead of the clock: not “in 3 days”")
            UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
        }
    }

    /// Numbers in Steam's logs as a damaged file holds them: read, not a crash at the next look.
    static func damagedLogNumbers() {
        let digits = String(repeating: "9", count: 400)
        let now = Date()
        func stamp(_ date: Date) -> String {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
            formatter.locale = Locale(identifier: "en_US_POSIX")
            return formatter.string(from: date)
        }
        let line = "[\(stamp(now.addingTimeInterval(-30)))] Current download rate: \(digits) Mbps"
        check(MacSteamProgress.received(since: now.addingTimeInterval(-60), log: line, now: now) >= 0, "a download rate past any number")
        let run = "[\(stamp(now))] AppID 7 update started : download 9223372036854775807/9223372036854775807, x\n[\(stamp(now))] AppID 7 App update changed : Downloading,"
        let found = MacSteamProgress.currentRun(appID: 7, log: run)
        check((found?.done ?? 0) + 9_000_000 > 0, "a run's numbers leave room to add to them: \(String(describing: found))")
        check(found?.total == Game.largestSize, "and stay what they are otherwise: \(String(describing: found))")
        check(Double.infinity.clampedBytes == Game.largestSize || Double.infinity.clampedBytes == 0, "inf")
        check(Double.nan.clampedBytes == 0, "nan")
        check((-1.0).clampedBytes == 0, "below zero")
        check(1e30.clampedBytes == Game.largestSize, "past the ceiling")
        check(Legendary.progress(inLog: "Download size: \(digits) MiB").downloadSize != nil, "legendary's size past any number is read")
        check(Legendary.progress(inLog: "Download size: 99999999999999999999 MiB").downloadSize == Game.largestSize, "and one past Int64 stops at the ceiling")
    }

    static func moving() {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("move-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let old = root.appendingPathComponent("Nachtschicht", isDirectory: true), new = root.appendingPathComponent("Nightforge", isDirectory: true)
        try? fm.createDirectory(at: old.appendingPathComponent("Prefix"), withIntermediateDirectories: true)
        try? Data("old list".utf8).write(to: old.appendingPathComponent("components.json"))
        try? Data("the game".utf8).write(to: old.appendingPathComponent("Prefix/game.bin"))
        check(LegacyMigration.moveContents(of: old, into: new) && fm.fileExists(atPath: new.appendingPathComponent("Prefix/game.bin").path) && !fm.fileExists(atPath: old.path),
              "no new folder yet: the old one simply moves")

        try? fm.createDirectory(at: old.appendingPathComponent("Prefix2"), withIntermediateDirectories: true)
        try? Data("from before".utf8).write(to: old.appendingPathComponent("components.json"))
        try? Data("new list".utf8).write(to: new.appendingPathComponent("components.json"))
        check(LegacyMigration.moveContents(of: old, into: new), "a new folder exists: what it lacks still comes over")
        check(fm.fileExists(atPath: new.appendingPathComponent("Prefix2").path), "the prefix, above all")
        check((try? String(contentsOf: new.appendingPathComponent("components.json"), encoding: .utf8)) == "new list", "and the new copy wins")
    }
}
