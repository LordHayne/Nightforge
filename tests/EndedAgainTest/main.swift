// The one sentence for a start that ended again right away (EndedAgain): up to 25.12.2026 Nightforge said nothing when a
// game was gone soon after its picture, or within its first minutes without one, and nothing started it again – the player
// stood in the library without a word (audit 0.4, start). Checked here: the rule, what becomes of the sentence while
// Nightforge comes back from the end, its words, and that every such end in LibraryModel asks the rule.
import Foundation

@main
struct EndedAgainTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// The rule with everything off but what a case names.
    static func says(_ end: EndedAgain.End, quit: Bool = false, ownQuestion: Bool = false, atControls: Bool = false, startsAgain: Bool = false,
                     mayStillRun: Bool = false, calledOff: Bool = false, gameTest: Bool = false) -> Bool {
        EndedAgain.says(end, quitThroughNightforge: quit, atOwnQuestion: ownQuestion, atControls: atControls, startsAgain: startsAgain,
                        mayStillRun: mayStillRun, calledOff: calledOff, gameTest: gameTest)
    }

    static func main() {
        TestDefaults.useWorkFolder()
        rule()
        delivery()
        words()
        loopAndWatch()
        if failures > 0 {
            print("✗ \(failures) check(s) failed")
            exit(1)
        }
        print("✓ EndedAgainTest: the sentence for a start that ended again right away, when it is said and when not")
    }

    static let ends: [EndedAgain.End] = [.soonAfterPicture, .crashReport, .withoutPicture]

    static func rule() {
        // Said: the game went by itself and nothing follows.
        for end in ends { check(says(end), "\(end): gone by itself, nothing follows – said") }
        // Not said: the player's own end.
        for end in ends {
            check(!says(end, quit: true), "\(end): quit through Nightforge – the player knows")
            check(!says(end, ownQuestion: true), "\(end): closed at a question of its own – the player's choice")
        }
        check(!says(.soonAfterPicture, atControls: true), "a key, the mouse or the pad since the picture: most likely left through its own menu")
        check(!says(.withoutPicture, atControls: true), "no picture, hands at it since the start: a launcher's window closed is the player's end")
        check(says(.crashReport, atControls: true), "a crash report is the game's own end, whatever the hands did")
        // Not said: Nightforge starts it again by itself, and the curtain speaks.
        for end in ends { check(!says(end, startsAgain: true), "\(end): Nightforge starts it once more – no word to press Play") }
        // Not said: not sure it is gone, a new start has its place, a game test.
        for end in ends {
            check(!says(end, mayStillRun: true), "\(end): it may still run – that has its own message")
            check(!says(end, calledOff: true), "\(end): called off by a new start")
            check(!says(end, gameTest: true), "\(end): a game test's run")
        }
        // Any one reason against it is enough, whatever else holds.
        check(!says(.crashReport, quit: true, atControls: true), "a crash report after Quit Game: still the player's end")
        check(!says(.crashReport, startsAgain: true, mayStillRun: true), "two reasons against it")
    }

    static func delivery() {
        typealias D = EndedAgain.Delivery
        func after(newStart: Bool = false, other: Bool = false, ending: Bool = false, sheet: Bool = false, waited: TimeInterval = 1) -> D {
            EndedAgain.delivery(newStart: newStart, otherGameRuns: other, stillEnding: ending, sheetUp: sheet, waited: waited)
        }
        check(after() == .say, "Nightforge is back, nothing is up: said")
        check(after(ending: true) == .wait, "the curtain still comes down: it waits")
        check(after(ending: true, waited: EndedAgain.waitLimit - 1) == .wait, "… up to the limit")
        check(after(ending: true, waited: EndedAgain.waitLimit) == .drop, "… and not past it: the sentence would come out of nowhere")
        check(after(sheet: true) == .drop, "a message of this start that says more, or \"Welcome back\", is up: dropped, not laid over it")
        check(after(ending: true, sheet: true) == .wait, "a sheet under the curtain: decided once Nightforge is back")
        check(after(newStart: true) == .drop, "Play was pressed already: nothing to ask for")
        check(after(newStart: true, ending: true) == .drop, "… also while that start still runs")
        check(after(other: true) == .drop, "the player is in another game")
        check(EndedAgain.waitLimit >= 10 && EndedAgain.waitLimit <= 60, "the wait covers a way back and no more: \(EndedAgain.waitLimit) s")
    }

    static func words() {
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        let english = EndedAgain.text("ABZU")
        check(english == "ABZU ended again right away. Press “Play” once more.", "English: \(english)")
        UserDefaults.standard.set("german", forKey: AppLanguage.storageKey)
        let german = EndedAgain.text("ABZU")
        check(german == "ABZU hat sich gleich wieder beendet. Drück noch einmal auf „Spielen“.", "German: \(german)")
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
        let both = (english + " " + german).lowercased()
        check(!["dxvk", "dxmt", "wine", "graphics", "grafik", "weg ", "way ", "error", "fehler", "ehrlich", "leider", "sorry"].contains(where: both.contains),
              "one sentence, no technical word, no apology: \(both)")
        check(german.filter { $0 == "." }.count == 2, "what happened, and what to do: two short sentences")
    }

    // MARK: - LibraryModel: every end that was silent asks the rule

    static func loopAndWatch() {
        let model = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        check(!model.isEmpty, "LibraryModel.swift read")
        func count(_ text: String) -> Int { model.components(separatedBy: text).count - 1 }
        // The start loop: a picture and the end within the first seconds; a proven way's first short end with no quiet second
        // start. The watch: a crash report after the picture; an end soon after the picture or without one.
        check(count("if EndedAgain.says(") == 4, "four ends ask the rule, found \(count("if EndedAgain.says("))")
        check(count("sayEndedAgain(game)\n") == 4, "… and each says it through the one place, found \(count("sayEndedAgain(game)\n"))")
        check(count("EndedAgain.text(") == 1 && count("gameMessage(EndedAgain.text(game.name), for: game)") == 1,
              "the sentence is the game's own message, said in one place")
        check(count("EndedAgain.delivery(") == 1, "… which goes by the rule for its moment")
        // Each place, by what stands right before it.
        let places: [(String, String, String)] = [
            ("noteEnded(crashReport ? \"crash report after its first picture\" : \"ended shortly after its first picture\", picture: true)",
             "if EndedAgain.says(crashReport ? .crashReport : .soonAfterPicture", "the loop: a picture, then the end"),
            ("if !quietly {", "if EndedAgain.says(.withoutPicture", "the loop: a proven way's first short end, no quiet second start"),
            ("StartEvidence.close(open, .ended, reason: \"crash report after its first picture\", picture: true,",
             "if EndedAgain.says(.crashReport", "the watch: a crash report after the picture"),
            ("if watched == .brief || watched == .endedWithoutPicture {", "if EndedAgain.says(pictured ? .soonAfterPicture : .withoutPicture",
             "the watch: gone soon after its picture, or without one"),
        ]
        for (before, call, what) in places {
            guard let at = model.range(of: before) else {
                check(false, "\(what): its place in LibraryModel")
                continue
            }
            check(model[at.upperBound...].prefix(900).contains(call), "\(what): the rule is asked there")
        }
        // The watch's own way out for the player's end stays out of it.
        check(count("watched == .quit || ") == 0 && !model.contains("case .quit:\n                    sayEndedAgain"), "Quit Game never says it")
        // What the watch hands the rule: the hands since the picture – since the start without one –, and the next Play.
        check(model.contains("let since = pictured ? LaunchHealth.pictureDate(game.gameID, since: startedAt) : startedAt"),
              "the hands count from the picture, without one from the start")
        check(model.contains("mayStillRun: !gone || nextPlay"), "a crash report while its window still stands says nothing yet")
        // Where it is said: not during a start or a way back, not over another sheet.
        if let at = model.range(of: "private func sayEndedAgain(_ game: Game) {") {
            let body = String(model[at.upperBound...].prefix(1400))
            for part in ["self.launchingID != nil", "self.judging != nil", "self.comingBackSince != nil", "GameBackdrop.isRaised",
                         "self.playing.contains(game.id)", "self.launchNumber != number", "!self.openSheets.isEmpty"] {
                check(body.contains(part), "the moment looks at \(part)")
            }
        } else {
            check(false, "sayEndedAgain in LibraryModel")
        }
        let strings = (try? String(contentsOfFile: "Sources/Nightforge/Strings.swift", encoding: .utf8)) ?? ""
        check(strings.components(separatedBy: "\"%@ ended again right away. Press “Play” once more.\": \"%@ hat sich gleich wieder beendet.").count == 2,
              "one German line for it")
    }
}
