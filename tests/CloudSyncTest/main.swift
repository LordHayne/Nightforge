// When a save goes to GOG's or Epic's cloud and when one comes from there (CloudSaveSync, GOGCloudSaves, EpicCloudSaves):
//   tests/CloudSyncTest/run.sh      with the stores and their programs made up (worlds.swift)
//   tests/CloudSyncTest/probe.sh    the same cases with gogdl and legendary themselves against a server on 127.0.0.1
// Each case also runs the way 0.4.0 did it and has to be red there.
import Foundation

/// What a case has to come to: in the cloud (Epic: its newest state), on the Mac, and what the player is told.
struct End: Equatable {
    var cloud: [String: String]
    var mac: [String: String]
    var said: CloudSaves.State?
}

struct Case {
    let name: String
    var worksIn040 = false
    let play: (World, Mac) async -> Void
    let end: End
    /// Texts that have to be in Backups.
    var kept: [String] = []
}

let day = 86_400.0

let gogCases: [Case] = [
    Case(name: "new on this Mac, the first start without a network, two rounds", play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        world.putGOG("saves/slot2.sav", "20 h", at: world.now - 40 * day)
        world.online = false
        await mac.gog(.start)
        world.online = true
        mac.write("autosave.sav", "10 min")
        await mac.gog(.end)
        await mac.gog(.start)
        world.pass(60)
        mac.write("autosave.sav", "30 min")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/slot1.sav": "40 h", "saves/slot2.sav": "20 h", "saves/autosave.sav": "30 min"],
                mac: ["slot1.sav": "40 h", "slot2.sav": "20 h", "autosave.sav": "30 min"], said: .synced)),
    Case(name: "the same, and the game writes over the same name", play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        world.online = false
        await mac.gog(.start)
        world.online = true
        mac.write("slot1.sav", "10 min")
        await mac.gog(.end)
        await mac.gog(.start)
        world.pass(60)
        mac.write("slot1.sav", "30 min")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/slot1.sav": "40 h"], mac: ["slot1.sav": "30 min"], said: .conflict), kept: ["10 min", "30 min"]),
    Case(name: "synced before, removed and loaded again, then the first start without a network", play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        world.putGOG("saves/slot2.sav", "20 h", at: world.now - 40 * day)
        await mac.gog(.start)
        world.pass(day)
        mac.wipe()
        world.online = false
        await mac.gog(.start)
        world.online = true
        mac.write("slot1.sav", "10 min")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/slot1.sav": "40 h", "saves/slot2.sav": "20 h"], mac: ["slot1.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "nothing here, the cloud full", worksIn040: true, play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/slot1.sav": "40 h"], mac: ["slot1.sav": "40 h"], said: .synced)),
    Case(name: "saves here, the cloud empty", worksIn040: true, play: { world, mac in
        mac.write("a.sav", "Mac v1")
        mac.write("sub/b.sav", "Mac v1")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v1", "saves/sub/b.sav": "Mac v1"], mac: ["a.sav": "Mac v1", "sub/b.sav": "Mac v1"], said: .synced)),
    Case(name: "both changed", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        await mac.gog(.start)
        world.pass(day)
        mac.write("a.sav", "Mac v2")
        world.putGOG("saves/a.sav", "PC v2", at: world.now)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v3")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "PC v2"], mac: ["a.sav": "Mac v3"], said: .conflict), kept: ["Mac v3"]),
    Case(name: "the cloud newer, and a file here that never went up", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        await mac.gog(.start)
        mac.write("only here.sav", "old", at: world.now - 39 * day)
        world.pass(day)
        world.putGOG("saves/a.sav", "PC v2", at: world.now)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/a.sav": "PC v2", "saves/only here.sav": "old"], mac: ["a.sav": "PC v2", "only here.sav": "old"], said: .synced), kept: ["v1"]),
    Case(name: "this Mac newer, and a file the game took away", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        world.putGOG("saves/auto1.sav", "x", at: world.now - 40 * day)
        await mac.gog(.start)
        world.pass(day)
        mac.remove("auto1.sav")
        mac.write("a.sav", "Mac v2")
        await mac.gog(.end)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/a.sav": "Mac v2", "saves/auto1.sav": "x"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "this Mac's clock two days ahead, played elsewhere, then here", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        world.putGOG("saves/b.sav", "v1", at: world.now - 40 * day)
        world.ahead = 2 * day
        await mac.gog(.start)
        world.pass(3600)
        world.putGOG("saves/a.sav", "PC v2", at: world.now)
        await mac.gog(.start)
        mac.write("b.sav", "Mac v2 after \(mac.saves["a.sav"] ?? "")")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "PC v2", "saves/b.sav": "Mac v2 after PC v2"], mac: ["a.sav": "PC v2", "b.sav": "Mac v2 after PC v2"], said: .synced)),
    Case(name: "the clock was ahead and is right again", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - 40 * day)
        world.ahead = 2 * day
        await mac.gog(.start)
        world.ahead = 0
        world.pass(3600)
        mac.write("a.sav", "Mac v2")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "one of three files doesn't come, then a round", play: { world, mac in
        for name in ["a", "b", "c"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        world.fail("GET", after: 1, how: "500")
        await mac.gog(.start)
        world.fail(nil, after: 0, how: "")
        world.pass(60)
        mac.write("a.sav", "Mac v2")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "v1", "saves/b.sav": "v1", "saves/c.sav": "v1"], mac: ["a.sav": "Mac v2"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "the second file doesn't go up, later it does", play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        await mac.gog(.start)
        world.pass(60)
        for name in ["a", "b"] { mac.write("\(name).sav", "Mac v2") }
        world.fail("PUT", after: 1, how: "500")
        let first = await mac.gog(.end)
        world.fail(nil, after: 0, how: "")
        await mac.gog(.start)
        await mac.gog(.end)
        if first == .synced { mac.said = .failed }  // said to be with GOG, and it wasn't
    }, end: End(cloud: ["saves/a.sav": "Mac v2", "saves/b.sav": "Mac v2"], mac: ["a.sav": "Mac v2", "b.sav": "Mac v2"], said: .synced)),
    Case(name: "the line goes in the middle of an upload", play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        await mac.gog(.start)
        world.pass(60)
        for name in ["a", "b"] { mac.write("\(name).sav", "Mac v2") }
        world.pass(60)
        world.fail("PUT", after: 1, how: "cut")
        await mac.gog(.end)
        world.fail(nil, after: 0, how: "")
        await mac.gog(.start)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v2", "saves/b.sav": "Mac v2"], mac: ["a.sav": "Mac v2", "b.sav": "Mac v2"], said: .synced)),
    Case(name: "the note comes from another Mac, the folder has only a part", play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        await mac.gog(.start)
        mac.remove("b.sav")
        world.pass(60)
        await mac.gog(.start)
        mac.write("a.sav", "Mac v2")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v2", "saves/b.sav": "v1"], mac: ["a.sav": "Mac v2", "b.sav": "v1"], said: .synced)),
    Case(name: "from 0.4.0: played elsewhere since its last sync", worksIn040: true, play: { world, mac in
        mac.write("a.sav", "v1", at: world.now - 40 * day)
        mac.before = world.now - 30 * day
        world.putGOG("saves/a.sav", "PC v2", at: world.now - day)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/a.sav": "PC v2"], mac: ["a.sav": "PC v2"], said: .synced)),
    Case(name: "no note of a last sync, both sides hold different saves", play: { world, mac in
        world.putGOG("saves/a.sav", "PC v2", at: world.now - 2 * day)
        mac.write("a.sav", "Mac v2", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        await mac.gog(.end)
        mac.write("a.sav", "Mac v3")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "PC v2"], mac: ["a.sav": "Mac v3"], said: .conflict)),
    Case(name: "names: accents, a quote, another folder that begins alike", worksIn040: true, play: { world, mac in
        world.putGOG("saves/Pok\u{e9}mon's.sav", "v1", at: world.now - 40 * day)
        world.putGOG("saves/deep/er/Caf\u{e9}.sav", "v1", at: world.now - 40 * day)
        world.putGOG("saves2/other.sav", "other", at: world.now - 40 * day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("new.sav", "Mac v2")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/Pok\u{e9}mon's.sav": "v1", "saves/deep/er/Caf\u{e9}.sav": "v1", "saves2/other.sav": "other", "saves/new.sav": "Mac v2"],
                mac: ["Pok\u{e9}mon's.sav": "v1", "deep/er/Caf\u{e9}.sav": "v1", "new.sav": "Mac v2"], said: .synced)),
]

let epicCases: [Case] = [
    Case(name: "new on this Mac, the first start without a network, one round", play: { world, mac in
        world.putEpic(["slot1.sav": "40 h", "slot2.sav": "20 h"], at: world.now - 40 * day)
        world.online = false
        await mac.epic(.start)
        world.online = true
        mac.write("autosave.sav", "10 min")
        await mac.epic(.end)
    }, end: End(cloud: ["slot1.sav": "40 h", "slot2.sav": "20 h"], mac: ["autosave.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "synced before, removed and loaded again, then the first start without a network", play: { world, mac in
        world.putEpic(["slot1.sav": "40 h"], at: world.now - 40 * day)
        await mac.epic(.start)
        mac.wipe()
        world.online = false
        await mac.epic(.start)
        world.online = true
        mac.write("slot1.sav", "10 min")
        await mac.epic(.end)
    }, end: End(cloud: ["slot1.sav": "40 h"], mac: ["slot1.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "nothing here, the cloud full", worksIn040: true, play: { world, mac in
        world.putEpic(["slot1.sav": "40 h"], at: world.now - 40 * day)
        await mac.epic(.start)
    }, end: End(cloud: ["slot1.sav": "40 h"], mac: ["slot1.sav": "40 h"], said: .synced)),
    Case(name: "saves here, the cloud empty", worksIn040: true, play: { world, mac in
        mac.write("a.sav", "Mac v1")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "Mac v1"], mac: ["a.sav": "Mac v1"], said: .synced)),
    Case(name: "both changed, this Mac later", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(.start)
        world.putEpic(["a.sav": "PC v2"], at: world.now - 7200)
        mac.write("a.sav", "Mac v2", at: world.now - 3600)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v3")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "PC v2"], mac: ["a.sav": "Mac v3"], said: .conflict), kept: ["Mac v3"]),
    Case(name: "both changed, the cloud later", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2", at: world.now - 7200)
        mac.write("only here.sav", "x", at: world.now - 7200)
        world.putEpic(["a.sav": "PC v2"], at: world.now - 3600)
        await mac.epic(.start)
    }, end: End(cloud: ["a.sav": "PC v2"], mac: ["a.sav": "Mac v2", "only here.sav": "x"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "this Mac's clock two days behind", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 3600)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2", at: world.now - 2 * day)
        await mac.epic(.end)
        await mac.epic(.start)
    }, end: End(cloud: ["a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "a round of half a minute", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 30)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "the cloud newer: it comes, and this Mac's is in Backups", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(.start)
        world.putEpic(["a.sav": "PC v2"], at: world.now - 3600)
        await mac.epic(.start)
    }, end: End(cloud: ["a.sav": "PC v2"], mac: ["a.sav": "PC v2"], said: .synced), kept: ["v1"]),
    Case(name: "a part doesn't come, then a round", play: { world, mac in
        world.putEpic(["a.sav": "v1", "b.sav": "w1"], at: world.now - 40 * day)
        world.fail("GET", after: 1, how: "500")
        await mac.epic(.start)
        world.fail(nil, after: 0, how: "")
        mac.write("a.sav", "Mac v2")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "v1", "b.sav": "w1"], mac: ["a.sav": "Mac v2"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "the line goes in the middle of a fetch", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(.start)
        world.putEpic(["a.sav": "PC v2", "b.sav": "PC v2"], at: world.now - 3600)
        world.fail("GET", after: 1, how: "cut")
        await mac.epic(.start)
        world.fail(nil, after: 0, how: "")
    }, end: End(cloud: ["a.sav": "PC v2", "b.sav": "PC v2"], mac: ["a.sav": "v1"], said: .failed)),
    Case(name: "Epic turns the upload down", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2")
        world.fail("PUT", after: 0, how: "500")
        await mac.epic(.end)
        world.fail(nil, after: 0, how: "")
    }, end: End(cloud: ["a.sav": "v1"], mac: ["a.sav": "Mac v2"], said: .failed)),
    Case(name: "the line goes in the middle of an upload, the next one brings it up", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2")
        world.fail("PUT", after: 0, how: "cut")
        await mac.epic(.end)
        world.fail(nil, after: 0, how: "")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "saves in the game's own folder: just loaded, the cloud full", play: { world, mac in
        world.filter = SaveFilter(include: ["Saves/*", "*.sav"])
        world.putEpic(["Saves/a.sav": "40 h"], at: world.now - 40 * day)
        mac.write("Game.exe", "MZ")
        mac.write("Data/big.pak", "x")
        await mac.epic(.start)
        world.pass(120)
        mac.write("Saves/a.sav", (mac.saves["Saves/a.sav"] ?? "new game") + " 10 min")
        await mac.epic(.end)
    }, end: End(cloud: ["Saves/a.sav": "40 h 10 min"], mac: ["Game.exe": "MZ", "Data/big.pak": "x", "Saves/a.sav": "40 h 10 min"], said: .synced)),
    Case(name: "from 0.4.0: played elsewhere since its last sync", worksIn040: true, play: { world, mac in
        let then = world.now - 40 * day  // read once: a real upload takes a while, and the save has the state's own time
        world.putEpic(["a.sav": "v1"], at: then)
        mac.write("a.sav", "v1", at: then)
        world.putEpic(["a.sav": "PC v2"], at: world.now - day)
        await mac.epic(.start)
    }, end: End(cloud: ["a.sav": "PC v2"], mac: ["a.sav": "PC v2"], said: .synced), kept: ["v1"]),
    Case(name: "an older save put back by the player", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 40 * day)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2", at: world.now - 3600)
        await mac.epic(.end)
        mac.write("a.sav", "v1", at: world.now - 40 * day)
        await mac.epic(.start)
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "v1"], mac: ["a.sav": "v1"], said: .synced)),
]

@main
enum CloudSyncTest {
    static var failures = 0

    static func check(_ passed: Bool, _ what: String) {
        if passed { return print("✓ \(what)") }
        failures += 1
        print("✗ \(what)")
    }

    static func play(_ store: String, _ cases: [Case], in world: World, madeUp: Bool) async {
        for one in cases {
            func end(_ rule: Rule) async -> (End, Mac) {
                world.clear()
                let mac = Mac(world, rule)
                await one.play(world, mac)
                let cloud = store == "GOG" ? world.gog() : world.epic().last?.files ?? [:]
                return (End(cloud: cloud, mac: mac.saves, said: mac.said), mac)
            }
            let (now, mac) = await end(.now)
            check(now == one.end, "\(store): \(one.name)" + (now == one.end ? "" : " – \(now) instead of \(one.end); \(mac.notes); \(mac.asked)"))
            for text in one.kept { check(mac.hasInBackups(text), "\(store): \(one.name) – “\(text)” is in Backups") }
            if madeUp, !one.worksIn040 {
                let (then, _) = await end(.asIn040)
                check(then != one.end, "… and red the way 0.4.0 did it")
            }
        }
    }

    static func main() async {
        if CommandLine.arguments.dropFirst().first == "--play" { playProgram(Array(CommandLine.arguments.dropFirst(2))) }
        let environment = ProcessInfo.processInfo.environment
        if let gogdl = environment["PROBE_GOGDL"], let legendary = environment["PROBE_LEGENDARY"], let port = environment["PROBE_PORT"], let config = environment["PROBE_CONFIG"] {
            let real = Real(gogdl: gogdl, legendary: legendary, port: port, config: config)
            await play("GOG", gogCases + gogFound, in: real, madeUp: false)
            await play("Epic", epicCases + epicFound, in: real, madeUp: false)
            await found(real)
            check(real.configStays, "Epic: legendary's own list of games never changed")
        } else {
            let world = MadeUp()
            await play("GOG", gogCases + gogFound, in: world, madeUp: true)
            await play("Epic", epicCases + epicFound, in: world, madeUp: true)
            await found(world)
            await foundMadeUp(world)
            rule()
            reading()
            copies()
            staging()
            await corners(world)
            await syncs()
            await anyOrder()
            await throughTheStores()
            await updatesThroughTheStores()
            await roundsBesideUpdates()
            await unlisted()
        }
        print(failures == 0 ? "All good" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
