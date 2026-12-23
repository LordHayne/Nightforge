// Checks what the on/off entries offer (PowerMenu). It never puts the Mac to sleep: tests/PowerMenuTest/run.sh
import Foundation

@main
struct PowerMenuTest {
    static func main() {
        var failures = 0
        func check(_ condition: Bool, _ message: String) {
            if !condition {
                failures += 1
                print("✗ " + message)
            }
        }
        let quiet = PowerMenu.rows(gameOn: false, downloading: false)
        check(quiet.map(\.entry) == [.sleepMac, .restartNightforge, .quitNightforge], "the board's three lines, in its order")
        check(quiet.allSatisfy(\.available) && PowerMenu.start(quiet) == .sleepMac, "nothing going on: all of them, starting at the top")
        for downloading in [false, true] {
            let on = PowerMenu.rows(gameOn: true, downloading: downloading)
            check(on.isEmpty && PowerMenu.start(on) == nil, "with a game on: no line, the overlay ends games")
        }
        let loading = PowerMenu.rows(gameOn: false, downloading: true)
        check(loading.map(\.entry) == quiet.map(\.entry), "a download: the sheet keeps its lines")
        check(loading.filter { !$0.available }.map(\.entry) == [.sleepMac], "only sleep waits, a download keeps the Mac awake")
        check(PowerMenu.start(loading) == .restartNightforge, "and the highlight starts below it")
        check(PowerMenu.sleepCommand.path == "/usr/bin/pmset" && PowerMenu.sleepArguments == ["sleepnow"], "the Mac's own way to sleep")
        check(FileManager.default.isExecutableFile(atPath: PowerMenu.sleepCommand.path), "and it's there")
        check(PowerMenu.Entry.allCases.filter { !$0.asks } == [.sleepMac], "only sleep acts without a question")
        check(Bundle.main.bundleIdentifier == nil, "a test program has no bundle, which is what sleepMac() goes by")
        print(failures == 0 ? "✓ PowerMenu" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
