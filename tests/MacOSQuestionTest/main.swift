// Checks what Nightforge does about macOS' questions that only the mouse or trackpad answer: when it puts "Local
// Network" itself (LocalNetworkQuestion, never from a test program), the pointer and the note for one that comes
// while a game starts or runs, and what the curtain says beforehand (MacOSQuestionHelp):
// tests/MacOSQuestionTest/run.sh
import Foundation

@main
struct MacOSQuestionTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    @MainActor
    static func main() {
        TestDefaults.useWorkFolder()
        localNetwork()
        help()
        beforehand()
        print(failures == 0 ? "✓ MacOSQuestion" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    static func localNetwork() {
        typealias Q = LocalNetworkQuestion
        let app = URL(fileURLWithPath: "/Users/x/Applications/Nightforge.app")
        check(Q.asks(bundleID: "io.github.lordhayne.nightforge", bundle: app), "Nightforge.app asks")
        check(!Q.asks(bundleID: nil, bundle: app), "no bundle identifier: nothing asked")
        check(!Q.asks(bundleID: "x", bundle: URL(fileURLWithPath: "/tmp/build")), "not an app: nothing asked")
        check(!Q.asks(bundleID: Bundle.main.bundleIdentifier, bundle: Bundle.main.bundleURL), "this test program never asks")
        let lines = [Q.line(status: 0), Q.line(status: 2), Q.line(status: 1), Q.line(status: nil)]
        check(Set(lines).count == 4 && lines.allSatisfy { $0.hasPrefix("Local network: ") }, "one line for each way it ends")
        check(Q.line(status: 1).contains("exit 1"), "a failure with its code")
    }

    static func help() {
        typealias Step = MacOSQuestionHelp.Step
        var help = MacOSQuestionHelp()
        check(help.step([], curtainUp: false, askerFront: true) == Step(), "no question, nothing to do")
        check(help.step([7], curtainUp: true, askerFront: false) == Step(tell: nil, pointTo: 7),
              "under the curtain: its lines say it, the pointer comes at once")
        check(help.step([7], curtainUp: true, askerFront: true) == Step(), "once for each window")
        check(help.step([7], curtainUp: false, askerFront: true) == Step(tell: 7, pointTo: nil),
              "the curtain gone with the question still there: said in a note, the pointer not moved again")
        check(help.step([7], curtainUp: false, askerFront: true) == Step(), "and the note once")

        help = MacOSQuestionHelp()
        check(help.step([9], curtainUp: false, askerFront: false) == Step(tell: 9, pointTo: nil),
              "over a game that has the front: only said – a moved pointer would turn its camera")
        check(help.step([9], curtainUp: false, askerFront: false) == Step(), "still the game's: still nothing")
        check(help.step([9], curtainUp: false, askerFront: true) == Step(tell: nil, pointTo: 9), "macOS' program in front: the pointer")
        check(help.step([12, 9], curtainUp: false, askerFront: true) == Step(tell: 12, pointTo: 12), "a new one in front: both again")
        check(help.step([9], curtainUp: false, askerFront: true) == Step(), "back to the one before: nothing")
    }

    static func beforehand() {
        typealias H = MacOSQuestionHelp
        check(H.announces(mac: true, shownBefore: false, padInHand: true), "a Mac version's first start with the pad: said beforehand")
        check(!H.announces(mac: false, shownBefore: false, padInHand: true), "not for a Windows game: Nightforge Helper asked at the setup")
        check(!H.announces(mac: true, shownBefore: true, padInHand: true), "not once it has shown its picture here")
        check(!H.announces(mac: true, shownBefore: false, padInHand: false), "not with the mouse in hand")

        let game = GameID(key: "steam.892970")!
        check(!LaunchHealth.showedPicture(game, since: .distantPast), "never shown here")
        LaunchHealth.pictureShown(game, at: Date(timeIntervalSince1970: 1_000))
        check(LaunchHealth.showedPicture(game, since: .distantPast), "shown once, however long ago")

        let words = H.announcement
        func detail(_ sentence: String? = nil, asks: Bool = false, macOSAsks: Bool = false, firstTime: Bool = false) -> String? {
            LibraryModel.curtainDetail(sentence: sentence, asks: asks, macOSAsks: macOSAsks, firstTime: firstTime, announcement: words)
        }
        check(detail() == words, "said on the curtain")
        check(detail("Its window is open.") == "Its window is open.", "a window to answer in comes first")
        check(detail(macOSAsks: true) == L10n.t("Answer with the mouse or trackpad."), "the question there: how to answer it")
        check(detail(asks: true) == L10n.t("Answer with the mouse or trackpad."), "so with the game's own")
        check(detail(firstTime: true) == words, "before the long first start's sentence")
    }
}
