// Checks a download's speed and time left from the progress Nightforge reads every few seconds:
// tests/DownloadRateTest/run.sh
import Foundation

@main
struct DownloadRateTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// God of War Ragnarök, 23.12.2026: the panel said 32 % and 26.8 MB/s from the unpacked files, Steam had 40 % and
    /// fetched 22 MB/s. The lines are the evening's own; the manifest said 29530507200 after this stretch.
    static let log = """
    [2026-12-23 19:34:00] AppID 2322010 App update changed : None
    [2026-12-23 19:38:25] AppID 2322010 App update changed : Running Update,
    [2026-12-23 19:38:25] AppID 2322010 App update changed : Running Update,Preallocating,
    [2026-12-23 19:38:25] AppID 2322010 update started : download 14289383792/107627197504, store 0/0, reuse 0/0, delta 0/0, stage 14383621585/188864554983
    [2026-12-23 19:38:25] AppID 2322010 App update changed : Running Update,Downloading,Staging,
    [2026-12-23 19:38:38] Increasing target number of download connections to 9 (rate was 0.000, now 175.483)
    [2026-12-23 19:39:39] Current download rate: 174.267 Mbps
    [2026-12-23 19:40:40] Current download rate: 179.279 Mbps
    [2026-12-23 19:41:41] Current download rate: 177.929 Mbps
    [2026-12-23 19:42:43] Current download rate: 173.656 Mbps
    [2026-12-23 19:43:44] Current download rate: 175.964 Mbps
    [2026-12-23 19:44:45] Current download rate: 166.977 Mbps
    [2026-12-23 19:45:46] Current download rate: 172.358 Mbps
    [2026-12-23 19:46:47] Current download rate: 173.572 Mbps
    [2026-12-23 19:47:48] Current download rate: 172.095 Mbps
    [2026-12-23 19:48:49] Current download rate: 177.738 Mbps
    [2026-12-23 19:49:50] Current download rate: 172.982 Mbps

    """
    static let ended = """
    [2026-12-23 19:50:03] AppID 2322010 update canceled : Disabled (Suspended)
    [2026-12-23 19:50:03] AppID 2322010 App update changed : Running Update,Downloading,Staging,Stopping,
    [2026-12-23 19:50:03] AppID 2322010 App update changed : Running Update,Stopping,
    [2026-12-23 19:50:03] AppID 2322010 App update changed : None

    """

    static func steamLog() {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        func at(_ time: String) -> Date { formatter.date(from: "2026-12-23 " + time)! }
        func phase(_ log: String, _ time: String, app: Int = 2322010) -> SteamLogProgress.Phase? {
            SteamLogProgress.run(appID: app, log: log).flatMap { SteamLogProgress.phase(of: $0, now: at(time)) }
        }

        if case .fetching(let done, let total, let speed)? = phase(log, "19:50:03") {
            check(abs(Double(done) - 29_530_507_200) < 0.01 * 29_530_507_200, "within 1 % of what the manifest said afterwards: \(done)")
            check(total == 107_627_197_504, "of what it downloads: \(total)")
            check(speed == 172.982 * 1_000_000 / 8, "the last rate, in bytes: \(speed ?? -1)")
        } else {
            check(false, "a running download is read from the log: \(String(describing: phase(log, "19:50:03")))")
        }
        check(phase(log, "19:50:03", app: 23220) == nil && phase("", "19:50:03") == nil, "another game, or nothing: no word on it")
        let head = log.components(separatedBy: "\n").prefix(5).joined(separator: "\n")
        check(phase(head, "19:38:30") == .fetching(done: 14_289_383_792, total: 107_627_197_504, speed: nil), "before the first rate: the amount, no speed")
        check(phase(log, "19:52:00") != nil && phase(log, "19:53:00") == nil, "no rate for minutes: ended hard, the log has no word any more")
        check(phase(log + ended, "19:50:04") == .stopped, "paused or Steam quit: the manifest has the last word")
        check(phase(log + ended + "[2026-12-23 19:55:17] AppID 2322010 App update changed : Running Update,Reconfiguring,\n", "19:55:17") == nil,
              "the next run is only being prepared: nothing yet, not the last run's end")
        check(phase(log + ended + "[2026-12-23 19:55:30] Current download rate: 100.0 Mbps\n", "19:55:31") == .stopped, "a rate after the end is another game's")

        // Fetched, and only unpacking still; early on the same states mean checking files, which says nothing.
        let late = "[2026-12-23 19:38:25] AppID 7 update started : download 990/1000, store 0/0\n[2026-12-23 19:38:26] AppID 7 App update changed : Running Update,Staging,\n"
        check(phase(late, "19:39:00", app: 7) == .applying, "all there, unpacking: no speed to show")
        check(phase(late.replacingOccurrences(of: "990/", with: "10/"), "19:39:00", app: 7) == nil, "checking files early on is no end")
        for damaged in ["download 5/0,", "download x/9,", "download 99999999999999999999/5,", "download -4/9,", "download"] {
            check(SteamLogProgress.run(appID: 7, log: "[2026-12-23 19:38:25] AppID 7 update started : \(damaged)\n") == nil, "damaged: \(damaged)")
        }
        for rate in ["inf", "nan", "-3", "99999999999999999999999"] {
            _ = phase(log + "[2026-12-23 19:50:51] Current download rate: \(rate) Mbps\n", "19:51:00")  // must not trap
        }

        // From the file, read again only when Steam wrote; and never back when the next rate is slower.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("steam-log-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("logs/content_log.txt")
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        check(SteamLogProgress.look(appID: 2322010, steamRoot: root, now: at("19:50:00")) == nil, "no log: no word")
        try? log.write(to: file, atomically: true, encoding: .utf8)
        func done(_ phase: SteamLogProgress.Phase?) -> Int64 { if case .fetching(let done, _, _)? = phase { return done } else { return -1 } }
        let early = done(SteamLogProgress.look(appID: 2322010, steamRoot: root, now: at("19:50:00")))
        let later = done(SteamLogProgress.look(appID: 2322010, steamRoot: root, now: at("19:50:50")))
        check(early > 0 && later > early, "between two rates it goes on: \(early) \(later)")
        try? (log + "[2026-12-23 19:50:51] Current download rate: 8.0 Mbps\n").write(to: file, atomically: true, encoding: .utf8)
        let slower = SteamLogProgress.look(appID: 2322010, steamRoot: root, now: at("19:50:52"))
        check(done(slower) >= later, "a slower rate doesn't take the percentage back: \(done(slower)) \(later)")
        if case .fetching(_, _, let speed)? = slower { check(speed == 1_000_000, "but the speed is the new one: \(speed ?? -1)") }
        check(SteamLogProgress.last(appID: 2322010, steamRoot: root, now: at("19:51:00")) == slower, "the last look's word without reading")
        check(SteamLogProgress.last(appID: 2322010, steamRoot: root, now: at("19:59:00")) == nil, "an old look's word doesn't count")

        // What the panel then says: Steam's speed and the time from it, not one worked out from unpacked files.
        var rate = DownloadRate()
        rate.report(bytes: 43_600_000_000, speed: 22_000_000, at: at("20:05:41"))
        check(rate.label(total: 107_627_197_504) == "22 MB/s · 49 min left", "Steam's rate and what's left at it: \(rate.label(total: 107_627_197_504) ?? "nil")")
        rate.report(bytes: 43_700_000_000, speed: nil, at: at("20:05:44"))
        check(rate.label(total: 107_627_197_504) == nil, "no rate from Steam: none is made up")
        rate.add(bytes: 43_000_000_000, at: at("20:05:47"))
        check(!rate.isReported && rate.samples.count == 1 && rate.bytesPerSecond == nil, "worked out again: starts afresh")
    }

    static func main() {
        TestDefaults.useWorkFolder()
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let mb = 1_000_000.0

        // One look says nothing; a few seconds of progress do.
        var rate = DownloadRate()
        rate.add(bytes: 0, at: start)
        check(rate.bytesPerSecond == nil, "one look: no speed yet")
        rate.add(bytes: 30 * mb, at: start.addingTimeInterval(3))
        check(rate.bytesPerSecond == nil, "3 s are too short to tell")
        rate.add(bytes: 60 * mb, at: start.addingTimeInterval(6))
        check(rate.bytesPerSecond == 10 * mb, "10 MB/s: \(rate.bytesPerSecond ?? -1)")
        check(rate.secondsLeft(total: 660 * mb) == 60, "600 MB at 10 MB/s is a minute: \(rate.secondsLeft(total: 660 * mb) ?? -1)")

        // Only the last half minute counts: a slower stretch shows soon.
        for second in stride(from: 9, through: 60, by: 3) {
            rate.add(bytes: 60 * mb + Double(second - 6) * 2 * mb, at: start.addingTimeInterval(Double(second)))
        }
        check(abs((rate.bytesPerSecond ?? 0) - 2 * mb) < 1, "slowed to 2 MB/s: \(rate.bytesPerSecond ?? -1)")
        check(rate.samples.first.map { start.addingTimeInterval(60).timeIntervalSince($0.date) <= DownloadRate.window } == true,
              "nothing older than the window is kept")

        // Starting over (less than before) forgets the old speed; standing still says nothing.
        rate.add(bytes: 5 * mb, at: start.addingTimeInterval(63))
        check(rate.samples.count == 1 && rate.bytesPerSecond == nil, "a restart begins again")
        var stuck = DownloadRate()
        stuck.add(bytes: 50 * mb, at: start)
        stuck.add(bytes: 50 * mb, at: start.addingTimeInterval(10))
        check(stuck.bytesPerSecond == nil && stuck.label(total: 100 * mb) == nil, "no progress: no speed, no label")

        // gogdl counts what it fetched from 0 again when a download goes on: its speed by that, the rest by the share.
        var resumed = DownloadRate()
        resumed.add(bytes: 0, at: start, position: 500 * mb)
        resumed.add(bytes: 100 * mb, at: start.addingTimeInterval(10), position: 600 * mb)
        check(resumed.bytesPerSecond == 10 * mb && resumed.secondsLeft(total: 1200 * mb) == 60, "600 MB still to come at 10 MB/s")
        var update = DownloadRate()
        check(update.label(fetched: 0, of: 1_200_000_000, at: start) == nil, "one look at an update: no speed yet")
        check(update.label(fetched: 100_000_000, of: 700_000_000, at: start.addingTimeInterval(10)) == "10 MB/s · 1 min left", "then speed and time")
        check(update.label(fetched: nil, of: 1, at: start) == nil && update.label(fetched: 5, of: nil, at: start) == nil, "no count, no line")

        // What the panel says.
        var steady = DownloadRate()
        steady.add(bytes: 0, at: start)
        steady.add(bytes: 120 * mb, at: start.addingTimeInterval(10))
        let label = steady.label(total: 120 * mb + 12 * mb * 1500) ?? ""
        check(label.hasPrefix("12 MB/s · ") && label.hasSuffix(" left"), "speed and time: \(label)")
        check(DownloadRate.duration(30) == "under a minute", "under a minute")
        check(DownloadRate.duration(61) == "2 min", "rounded up to whole minutes: \(DownloadRate.duration(61))")
        check(DownloadRate.duration(5400) == "1 hr, 30 min", "hours and minutes: \(DownloadRate.duration(5400))")
        check(steady.label(total: 100 * mb) == "12 MB/s", "nothing left to wait for: the speed alone: \(steady.label(total: 100 * mb) ?? "nil")")

        // The panel: how far on one line, how fast and how long still on the next (one line cut the time off).
        let status = DownloadsPanel.status(fraction: 0.155, total: 4_110_000_000, rate: steady)
        check(status.progress == "15% of 4.11 GB" && status.speed?.hasPrefix("12 MB/s · ") == true && status.speed?.hasSuffix(" left") == true,
              "progress, then speed and time left: \(status)")
        check(DownloadsPanel.status(fraction: 0.4, total: 0, rate: nil) == ("40%", nil), "no size, no speed yet")

        // "Last played just now" – also for a date a moment ahead of the clock, not "in 0 seconds".
        check(DownloadRate.label(speed: 5_000_000, secondsLeft: 100 * 3600) == Format.bytes(5_000_000) + "/s"
              && DownloadRate.label(speed: 5_000_000, secondsLeft: 100 * 3600 - 1)?.contains("·") == true, "a hundred hours and more to go: only the speed")
        var crawl = DownloadRate()
        crawl.report(bytes: 1, speed: 1, at: start)
        check(crawl.secondsLeft(total: 1e15) == nil && crawl.secondsLeft(total: 101) == 100, "hardly any speed left: no time of thousands of years")
        check(Format.room(0) == "0 GB" && Format.bytes(0) == "–" && Format.room(5_000_000_000) == Format.bytes(5_000_000_000), "no room left is 0 GB")
        check(Format.relative(start.addingTimeInterval(0.3), now: start) == "just now", "a hair in the future: just now")
        check(Format.relative(start.addingTimeInterval(-59), now: start) == "just now", "59 s ago: just now")
        check(Format.relative(start.addingTimeInterval(-120), now: start) == "2 minutes ago",
              "two minutes ago: \(Format.relative(start.addingTimeInterval(-120), now: start))")

        // What keeps the Mac awake: a download something can be fetching, not one that only stands in a file.
        func awake(_ provider: Provider, _ platform: Platform = .windows, builtIn: Bool = true, paused: Bool = false,
                   steam: Bool = false, mac: Bool = false, blizzard: Bool = false) -> Bool {
            KeepAwake.counts(provider: provider, platform: platform, builtIn: builtIn, paused: paused, steamRunning: steam, macSteamRunning: mac, battleNetRunning: blizzard)
        }
        check(!awake(.steam, paused: true, steam: true), "paused in a running Steam: the Mac may sleep")
        check(!awake(.steam, .mac, paused: true, mac: true), "paused in Steam for Mac too")
        check(!awake(.steam, builtIn: false, paused: true), "and in a bottle of the player's, where the mark is just as good")
        check(awake(.steam, steam: true), "Steam runs: its download counts")
        check(!awake(.steam), "Steam has ended: its half-done download holds nothing up")
        check(!awake(.steam, mac: true), "the Windows Steam goes by the Windows Steam, not by Steam for Mac")
        check(awake(.steam, .mac, mac: true) && !awake(.steam, .mac, steam: true), "a Mac version goes by Steam for Mac")
        check(awake(.steam, builtIn: false), "a Steam in a bottle of the player's can't be looked at: as before")
        check(awake(.battlenet, blizzard: true) && !awake(.battlenet), "Battle.net's by its client")
        check(awake(.epic) && awake(.gog), "Epic's and GOG's are Nightforge's own jobs")

        // Steam between two starts: the hold stays for a while, then it's over (8.11., 22:27).
        typealias D = KeepAwake.Download
        let gta = D(name: "GTA", provider: .steam, platform: .windows, builtIn: true, paused: false)
        let clock = Date(timeIntervalSince1970: 2_000_000)
        func held(_ list: [D], steam: Bool = false, mac: Bool = false, seen: Date?, at seconds: TimeInterval) -> (names: [String], storeSeen: Date?) {
            KeepAwake.held(list, steamRunning: steam, macSteamRunning: mac, battleNetRunning: false, storeSeen: seen, now: clock.addingTimeInterval(seconds))
        }
        let up = held([gta], steam: true, seen: nil, at: 0)
        check(up.names == ["GTA"] && up.storeSeen == clock, "Steam runs: held, and noted")
        let between = held([gta], seen: up.storeSeen, at: 93)
        check(between.names == ["GTA"] && between.storeSeen == clock, "Steam gone 93 s, the two Steams changing over: still held")
        let over = held([gta], seen: up.storeSeen, at: KeepAwake.storeAwayGrace)
        check(over.names.isEmpty && over.storeSeen == nil, "past the grace: Steam has ended, the Mac may sleep")
        check(held([gta], seen: nil, at: 0).names.isEmpty, "Steam never seen fetching it: a leftover in a file holds nothing up")
        var paused = gta
        paused.paused = true
        check(held([paused], steam: true, seen: up.storeSeen, at: 1).names.isEmpty, "paused: no grace, the Mac may sleep at once")
        check(held([paused, gta], seen: up.storeSeen, at: 10).names == ["GTA"], "the grace holds only for what isn't paused")
        let next = held([], steam: true, seen: up.storeSeen, at: 10)
        check(next.names.isEmpty && next.storeSeen == nil, "nothing left to fetch: over at once, the Mac isn't held for the grace")

        // The queue: the next game is in the list before the one before it ends, so a change-over leaves no gap.
        var queued = gta
        queued.name = "It Takes Two"
        check(held([queued], steam: true, seen: up.storeSeen, at: 400).names == ["It Takes Two"], "the next in Steam's queue holds it")

        // What a game's state counts as.
        var game = Game(appID: 7, name: "Valheim", bottle: Engine.bottle, steamRoot: URL(fileURLWithPath: "/x"), steamExeWindowsPath: "",
                        installDir: URL(fileURLWithPath: "/x/Valheim"), sizeOnDisk: 1)
        check(KeepAwake.downloads(of: game).isEmpty, "installed: nothing to fetch")
        game.macPending = .downloading(0.2)
        check(KeepAwake.downloads(of: game).map(\.platform) == [.mac], "the Mac version coming beside the Windows one is Steam for Mac's download")
        check(held(KeepAwake.downloads(of: game), mac: true, seen: nil, at: 0).names == ["Valheim"], "and holds the Mac awake")
        game.macPendingStopped = true
        check(held(KeepAwake.downloads(of: game), mac: true, seen: nil, at: 0).names.isEmpty, "unless it's paused or out of room")
        game.macPending = nil
        game.install = .downloading(0.5)
        game.downloadNeedsSpace = 100
        check(KeepAwake.downloads(of: game).isEmpty, "waiting for room: nothing being fetched")

        steamLog()

        print(failures == 0 ? "✓ DownloadRate" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
