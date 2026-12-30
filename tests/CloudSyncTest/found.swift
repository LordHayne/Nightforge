// The ways to lose a save, or to never sync again, that an independent check found in the first version of the rule
// (30 December 2026, docs/AUDIT-0.4-DATEIEN.md), and what else turned up on the way. Like the other cases they run with the
// stores and programs made up, and with the programs themselves.
import Foundation

let gogFound: [Case] = [
    Case(name: "the Windows version played, then the Mac version, whose folder is new", worksIn040: true, play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("slot1.sav", "41 h")
        await mac.gog(.end)
        mac.changeVersion(to: "Application Support")
        world.pass(60)
        await mac.gog(.start)
        world.pass(60)
        mac.write("slot1.sav", (mac.saves["slot1.sav"] ?? "new game") + " + 10 min")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/slot1.sav": "41 h + 10 min"], mac: ["slot1.sav": "41 h + 10 min"], said: .synced)),
    Case(name: "the same, and an older save lies in the Mac version's folder", play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("slot1.sav", "41 h")
        await mac.gog(.end)
        mac.changeVersion(to: "Application Support")
        mac.write("slot1.sav", "5 h", at: world.now - 100 * day)
        world.pass(60)
        await mac.gog(.start)
        world.pass(60)
        mac.write("slot1.sav", "5 h + 10 min")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/slot1.sav": "41 h"], mac: ["slot1.sav": "5 h + 10 min"], said: .conflict), kept: ["5 h", "5 h + 10 min"]),
    Case(name: "to the Mac version and back: each folder has its own note", worksIn040: true, play: { world, mac in
        world.putGOG("saves/slot1.sav", "40 h", at: world.now - 40 * day)
        await mac.gog(.start)
        mac.changeVersion(to: "Application Support")
        await mac.gog(.start)
        world.pass(60)
        mac.write("slot1.sav", "41 h")
        await mac.gog(.end)
        mac.changeVersion(to: "prefix/Saved Games")
        await mac.gog(.start)
    }, end: End(cloud: ["saves/slot1.sav": "41 h"], mac: ["slot1.sav": "41 h"], said: .synced), kept: ["40 h"]),
    Case(name: "GOG says once that nothing is there, before a start", play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        await mac.gog(.start)
        world.pass(60)
        world.putGOG("saves/a.sav", "PC v2", at: world.now)
        world.lie(after: 0, times: 1)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/a.sav": "PC v2", "saves/b.sav": "v1"], mac: ["a.sav": "v1", "b.sav": "v1"], said: .failed)),
    Case(name: "GOG says once that nothing is there, after a round", play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
        await mac.gog(.start)
        world.pass(60)
        world.putGOG("saves/b.sav", "PC v2", at: world.now)
        mac.write("a.sav", "Mac v2")
        world.lie(after: 0, times: 1)
        await mac.gog(.end)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "v1", "saves/b.sav": "PC v2"], mac: ["a.sav": "Mac v2", "b.sav": "v1"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "GOG says once that nothing is there, to a Mac that knows nothing", play: { world, mac in
        world.putGOG("saves/a.sav", "40 h", at: world.now - 40 * day)
        mac.write("a.sav", "10 min")
        world.lie(after: 0, times: 1)
        await mac.gog(.end)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "40 h"], mac: ["a.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "played elsewhere alone, and a small file has the content again that this Mac sent", worksIn040: true, play: { world, mac in
        world.putGOG("saves/x.sav", "x", at: world.now - day)
        await mac.gog(.start)
        mac.write("slot.sav", "s1")
        mac.write("current.txt", "1")
        await mac.gog(.end)
        world.pass(60)
        world.putGOG("saves/slot.sav", "s2 PC", at: world.now)
        world.putGOG("saves/current.txt", "2", at: world.now)
        await mac.gog(.start)
        world.pass(60)
        world.putGOG("saves/slot.sav", "s3 PC", at: world.now)
        world.putGOG("saves/current.txt", "1", at: world.now)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/x.sav": "x", "saves/slot.sav": "s3 PC", "saves/current.txt": "1"], mac: ["x.sav": "x", "slot.sav": "s3 PC", "current.txt": "1"], said: .synced)),
    Case(name: "an older save put back elsewhere", worksIn040: true, play: { world, mac in
        world.putGOG("saves/x.sav", "x", at: world.now - day)
        await mac.gog(.start)
        mac.write("slot.sav", "A")
        await mac.gog(.end)
        world.pass(60)
        world.putGOG("saves/slot.sav", "B PC", at: world.now)
        await mac.gog(.start)
        world.pass(60)
        world.putGOG("saves/slot.sav", "A", at: world.now)
        await mac.gog(.start)
        mac.write("slot.sav", (mac.saves["slot.sav"] ?? "") + " + Mac")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/x.sav": "x", "saves/slot.sav": "A + Mac"], mac: ["x.sav": "x", "slot.sav": "A + Mac"], said: .synced)),
    Case(name: "moved to another drive with its saves, and played elsewhere meanwhile", worksIn040: true, play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        world.putGOG("saves/a.sav", "PC v2", at: world.now)
        mac.move()
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", (mac.saves["a.sav"] ?? "") + " + Mac")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "PC v2 + Mac"], mac: ["a.sav": "PC v2 + Mac"], said: .synced), kept: ["v1"]),
    Case(name: "moved to another drive with a round that hadn't gone up", worksIn040: true, play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v2")
        world.online = false
        await mac.gog(.end)
        world.online = true
        mac.move()
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", (mac.saves["a.sav"] ?? "") + " + more")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v2 + more"], mac: ["a.sav": "Mac v2 + more"], said: .synced)),
    Case(name: "a folder here in other capitals than in the cloud", play: { world, mac in
        world.putGOG("saves/SaveGames/slot1.sav", "v1", at: world.now - day)
        mac.write("savegames/options.ini", "x")
        await mac.gog(.start)
        for round in 2..<4 {
            world.pass(60)
            mac.write("savegames/slot2.sav", "Mac v\(round)")
            await mac.gog(.end)
        }
    }, end: End(cloud: ["saves/SaveGames/slot1.sav": "v1", "saves/SaveGames/options.ini": "x", "saves/SaveGames/slot2.sav": "Mac v3"],
                mac: ["savegames/slot1.sav": "v1", "savegames/options.ini": "x", "savegames/slot2.sav": "Mac v3"], said: .synced)),
    Case(name: "the game crashes while it saves and leaves an empty file", play: { world, mac in
        world.putGOG("saves/a.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "")
        await mac.gog(.end)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/a.sav": "40 h"], mac: ["a.sav": "40 h"], said: .synced)),
    Case(name: "two save folders, changed on both sides in one of them: neither moves", play: { world, mac in
        mac.more = [("profile", mac.home.appendingPathComponent("prefix/Profile", isDirectory: true))]
        world.putGOG("saves/slot.sav", "v1", at: world.now - day)
        world.putGOG("profile/index.dat", "says v1", at: world.now - day)
        await mac.gog(.start)
        mac.write("slot.sav", "Mac v2")
        world.pass(60)
        world.putGOG("saves/slot.sav", "PC v2", at: world.now)
        world.putGOG("profile/index.dat", "says PC v2", at: world.now)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/slot.sav": "PC v2", "profile/index.dat": "says PC v2"], mac: ["slot.sav": "Mac v2", "profile: index.dat": "says v1"], said: .conflict), kept: ["Mac v2", "says v1"]),
    Case(name: "two save folders, each a round", play: { world, mac in
        let profile = mac.home.appendingPathComponent("prefix/Profile", isDirectory: true)
        mac.more = [("profile", profile)]
        world.putGOG("saves/slot.sav", "v1", at: world.now - day)
        world.putGOG("profile/index.dat", "says v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("slot.sav", "Mac v2")
        MadeUp.write(Data("says Mac v2".utf8), "index.dat", in: profile, at: world.now)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/slot.sav": "Mac v2", "profile/index.dat": "says Mac v2"], mac: ["slot.sav": "Mac v2", "profile: index.dat": "says Mac v2"], said: .synced)),
    Case(name: "Nightforge is never there when the game ends", play: { world, mac in
        for name in ["a", "old"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - day) }
        await mac.gog(.start)
        mac.remove("old.sav")
        for round in 2..<5 {
            world.pass(3600)
            mac.write("a.sav", "Mac v\(round)")
            await mac.gog(.start)
        }
    }, end: End(cloud: ["saves/a.sav": "Mac v4", "saves/old.sav": "v1"], mac: ["a.sav": "Mac v4", "old.sav": "v1"], said: .synced)),
    Case(name: "Nightforge wasn't there when the game ended, and is opened later", play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(3600)
        mac.write("a.sav", "Mac v2")
        await mac.gog(.missed)
    }, end: End(cloud: ["saves/a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "the same, and it was played elsewhere: opening it fetches nothing", worksIn040: true, play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(3600)
        world.putGOG("saves/b.sav", "PC", at: world.now)
        await mac.gog(.missed)
    }, end: End(cloud: ["saves/a.sav": "v1", "saves/b.sav": "PC"], mac: ["a.sav": "v1"], said: .synced)),
    Case(name: "another computer sends a new file half a second after the newest one, before this Mac's upload", worksIn040: true, play: { world, mac in
        let stamp = (world.now - 3600).rounded(.down) + 0.2
        world.putGOG("saves/a.sav", "v1", at: stamp)
        await mac.gog(.start)
        mac.write("a.sav", "Mac v2")
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 2 { world.putGOG("saves/new.sav", "PC", at: stamp + 0.5) } }
        await mac.gog(.end)
        mac.beforeRun = nil
        await mac.gog(.start)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v2", "saves/new.sav": "PC"], mac: ["a.sav": "Mac v2", "new.sav": "PC"], said: .synced)),
    Case(name: "the same with the file this Mac changed", worksIn040: true, play: { world, mac in
        let stamp = (world.now - 3600).rounded(.down) + 0.2
        world.putGOG("saves/a.sav", "v1", at: stamp)
        await mac.gog(.start)
        mac.write("a.sav", "Mac v2")
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 2 { world.putGOG("saves/a.sav", "PC", at: stamp + 0.5) } }
        await mac.gog(.end)
        mac.beforeRun = nil
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "PC"], mac: ["a.sav": "Mac v2"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "0.4.0's last upload didn't arrive, then played elsewhere", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v2, never arrived")
        world.pass(60)
        world.fail("PUT", after: 0, how: "500")
        await mac.gog(.end)
        world.fail(nil, after: 0, how: "")
        world.pass(day)
        world.putGOG("saves/a.sav", "PC v2", at: world.now)
        mac.rule = .now
        world.pass(60)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/a.sav": "PC v2"], mac: ["a.sav": "PC v2"], said: .synced), kept: ["Mac v2, never arrived"]),
    // GOG's list says nothing of why: it is with GOG again, or “synced” would be said of a save that is on this Mac alone.
    Case(name: "a file both had is gone in the cloud: it goes up again", play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - day) }
        await mac.gog(.start)
        world.removeGOG("saves/b.sav")
        mac.write("a.sav", "v2")
        world.pass(60)
        await mac.gog(.end)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/a.sav": "v2", "saves/b.sav": "v1"], mac: ["a.sav": "v2", "b.sav": "v1"], said: .synced)),
    Case(name: "all saves are gone in the cloud, the game's other folder has something there", play: { world, mac in
        let config = mac.home.appendingPathComponent("prefix/Config", isDirectory: true)
        mac.more = [("config", config)]
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "40 h", at: world.now - day) }
        world.putGOG("config/settings.ini", "x", at: world.now - day)
        await mac.gog(.start)
        for name in ["a", "b"] { world.removeGOG("saves/\(name).sav") }
        world.pass(60)
        MadeUp.write(Data("y".utf8), "settings.ini", in: config, at: world.now)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "40 h", "saves/b.sav": "40 h", "config/settings.ini": "y"], mac: ["a.sav": "40 h", "b.sav": "40 h", "config: settings.ini": "y"], said: .synced)),
    Case(name: "saves in the game's folder, removed by hand and loaded again; the game brings one along", play: { world, mac in
        for name in ["profile", "slot1"] { world.putGOG("saves/\(name).sav", "40 h", at: world.now - day) }
        await mac.gog(.start)
        world.pass(60)
        mac.load(["profile.sav": "as it comes"], byHand: true)
        await mac.gog(.start)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/profile.sav": "40 h", "saves/slot1.sav": "40 h"], mac: ["profile.sav": "40 h", "slot1.sav": "40 h"], said: .synced), kept: ["as it comes"]),
    Case(name: "the same, removed with Nightforge", play: { world, mac in
        for name in ["profile", "slot1"] { world.putGOG("saves/\(name).sav", "40 h", at: world.now - day) }
        await mac.gog(.start)
        world.pass(60)
        mac.load(["profile.sav": "as it comes"], byHand: false)
        await mac.gog(.start)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/profile.sav": "40 h", "saves/slot1.sav": "40 h"], mac: ["profile.sav": "40 h", "slot1.sav": "40 h"], said: .synced), kept: ["as it comes"]),
    Case(name: "the same, and the first round without a network", play: { world, mac in
        world.putGOG("saves/profile.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.load(["profile.sav": "as it comes"], byHand: true)
        world.online = false
        await mac.gog(.start)
        mac.write("profile.sav", "10 min")
        world.online = true
        await mac.gog(.end)
    }, end: End(cloud: ["saves/profile.sav": "40 h"], mac: ["profile.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "the game still writes while its saves go up, then a round begun without a network", worksIn040: true, play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v2")
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 1 { mac.write("a.sav", "Mac v3") } }
        await mac.gog(.end)
        mac.beforeRun = nil
        world.online = false
        await mac.gog(.start)
        world.online = true
        world.pass(60)
        mac.write("a.sav", "Mac v4")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v4"], mac: ["a.sav": "Mac v4"], said: .synced)),
    // Second round of the same check.
    Case(name: "an update puts a file of its own over a save", play: { world, mac in
        for name in ["profile", "slot1"] { world.putGOG("saves/\(name).sav", "40 h", at: world.now - day) }
        await mac.gog(.start)
        await mac.gog(.end)
        world.pass(120)
        mac.update(["profile.sav": "as it comes"])
        await mac.gog(.start)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/profile.sav": "40 h", "saves/slot1.sav": "40 h"], mac: ["profile.sav": "40 h", "slot1.sav": "40 h"], said: .synced), kept: ["as it comes"]),
    Case(name: "the same after a round that never went up", play: { world, mac in
        world.putGOG("saves/profile.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        world.pass(120)
        mac.write("profile.sav", "41 h")
        world.online = false
        await mac.gog(.end)
        world.online = true
        mac.update(["profile.sav": "as it comes"])
        await mac.gog(.missed)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/profile.sav": "40 h"], mac: ["profile.sav": "40 h"], said: .synced), kept: ["41 h", "as it comes"]),
    Case(name: "the same, and the start after it without a network", play: { world, mac in
        world.putGOG("saves/profile.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        await mac.gog(.end)
        world.pass(120)
        mac.update(["profile.sav": "as it comes"])
        world.online = false
        await mac.gog(.start)
        world.online = true
        world.pass(600)
        mac.write("profile.sav", "10 min")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/profile.sav": "40 h"], mac: ["profile.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "0.4.0's last round didn't arrive, and nobody played elsewhere", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v2")
        await mac.gog(.end)
        world.pass(60)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v3")  // Nightforge isn't there when the game ends
        world.pass(60)
        mac.rule = .now
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v4")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v4"], mac: ["a.sav": "Mac v4"], said: .synced), kept: ["Mac v2"]),
    Case(name: "0.4.0 synced 41 h, then the game was removed and loaded again: ten minutes never go over them", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putGOG("saves/a.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "41 h")
        await mac.gog(.end)
        await mac.gog(.start)
        world.pass(60)
        mac.load([:], byHand: true)
        mac.rule = .now
        world.online = false
        await mac.gog(.start)
        world.online = true
        world.pass(600)
        mac.write("a.sav", "10 min")
        await mac.gog(.end)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/a.sav": "41 h"], mac: ["a.sav": "10 min"], said: .conflict), kept: ["41 h", "10 min"]),
    Case(name: "0.4.0 synced 41 h with the Windows version, then the Mac version, with a save of 5 h from before", worksIn040: true, play: { world, mac in
        let windows = mac.folder
        mac.changeVersion(to: "Application Support")
        mac.write("a.sav", "5 h", at: world.now - 100 * day)
        mac.changeVersion(to: "prefix/Saved Games")
        mac.rule = .asIn040
        world.putGOG("saves/a.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "41 h")
        await mac.gog(.end)
        await mac.gog(.start)
        if mac.folder.path != windows.path { mac.notes.append("another folder") }
        mac.changeVersion(to: "Application Support")
        mac.rule = .now
        world.pass(60)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "5 h + 10 min")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "41 h"], mac: ["a.sav": "5 h + 10 min"], said: .conflict), kept: ["41 h", "5 h"]),
    Case(name: "0.4.0's only round didn't arrive: no copy says where it came from, so neither moves", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v2")
        mac.rule = .now
        await mac.gog(.start)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "v1"], mac: ["a.sav": "Mac v2"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "it went up, but it can't be fetched to make sure, and then a round", worksIn040: true, play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(120)
        mac.write("a.sav", "Mac v2")  // Nightforge isn't there when the game ends
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 3 { world.fail("GET", after: 0, how: "500") } }
        await mac.gog(.start)
        mac.beforeRun = nil
        world.fail(nil, after: 0, how: "")
        world.pass(120)
        mac.write("a.sav", "Mac v3")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v3"], mac: ["a.sav": "Mac v3"], said: .synced)),
    Case(name: "the game makes its save folder anew, and Nightforge isn't there when it ends", worksIn040: true, play: { world, mac in
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(120)
        mac.wipe()
        mac.write("a.sav", "Mac v2")
        await mac.gog(.missed)
        world.pass(120)
        await mac.gog(.start)
        mac.write("a.sav", "Mac v3")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v3"], mac: ["a.sav": "Mac v3"], said: .synced)),
    Case(name: "the save folder removed by hand while a round is open, and begun anew without Nightforge", worksIn040: true, play: { world, mac in
        world.putGOG("saves/a.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        world.pass(120)
        mac.wipe()
        mac.write("a.sav", "10 min")
        world.online = false
        await mac.gog(.missed)
        world.online = true
        world.pass(600)
        await mac.gog(.start)
        mac.write("a.sav", "20 min")
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "20 min"], mac: ["a.sav": "20 min"], said: .synced), kept: ["40 h"]),
    // Known and left so: nothing is there to lose, and the saves of the other account stay on the Mac.
    Case(name: "another account, whose cloud is empty, gets this Mac's saves", worksIn040: true, play: { world, mac in
        mac.write("a.sav", "account A")
        await mac.gog(.end)
        world.clear()
        mac.records = CloudSaveRecords()  // belong(to:)
        await mac.gog(.start)
    }, end: End(cloud: ["saves/a.sav": "account A"], mac: ["a.sav": "account A"], said: .synced)),
]

let epicFound: [Case] = [
    Case(name: "Epic turns one part of a state down and takes the rest", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2")
        world.fail("PUT", after: 0, how: "part")
        await mac.epic(.end)
        world.fail(nil, after: 0, how: "")
        // Another Mac gets it.
        let other = Mac(world, mac.rule)
        await other.epic(.start)
        if mac.said == .synced, other.saves != ["a.sav": "Mac v2"] { mac.said = .failed }
    }, end: End(cloud: ["a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "Epic does so again and again, then no more", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        for round in 2..<4 {
            world.pass(120)
            mac.write("a.sav", "Mac v\(round)")
            mac.beforeRun = { _ in world.fail(mac.uploads ? "PUT" : nil, after: 0, how: "part") }
            if await mac.epic(.end) == .synced { mac.notes.append("said to be with Epic") }
        }
        mac.beforeRun = nil
        world.fail(nil, after: 0, how: "")
        if !mac.notes.contains("said to be with Epic") { await mac.epic(.start) }
    }, end: End(cloud: ["a.sav": "Mac v3"], mac: ["a.sav": "Mac v3"], said: .synced)),
    Case(name: "0.4.0 left half a state, then the rule", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2", at: world.now - 3600)
        world.fail("PUT", after: 0, how: "part")
        await mac.epic(.end)
        world.fail(nil, after: 0, how: "")
        mac.rule = .now
        await mac.epic(.start)
        mac.write("a.sav", "Mac v3")
        mac.doubtsLong()
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "Mac v3"], mac: ["a.sav": "Mac v3"], said: .synced)),
    Case(name: "moved to another drive with its saves", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        world.pass(120)
        mac.write("a.sav", "Mac v2")
        await mac.epic(.end)
        mac.move()
        await mac.epic(.start)
        world.pass(120)
        mac.write("a.sav", "Mac v3", at: world.now + 120)
        await mac.epic(.end)
        await mac.epic(.start)
    }, end: End(cloud: ["a.sav": "Mac v3"], mac: ["a.sav": "Mac v3"], said: .synced)),
    Case(name: "a save from summer goes up in winter", worksIn040: true, play: { world, mac in
        mac.write("a.sav", "40 h", at: 1_783_944_000)  // 13 July 2026
        await mac.epic(.end)
        await mac.epic(.start)
        mac.write("a.sav", "41 h")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "41 h"], mac: ["a.sav": "41 h"], said: .synced)),
    Case(name: "from 0.4.0: saves in the game's own folder beside a younger file that is none", worksIn040: true, play: { world, mac in
        world.filter = SaveFilter(include: ["Saves/*"])
        mac.rule = .asIn040
        mac.write("Game.exe", "MZ", at: world.now - 9000)
        mac.write("Saves/a.sav", "40 h", at: world.now - 7200)
        mac.write("Game.log", "x", at: world.now - 7000)
        await mac.epic(.end)
        mac.rule = .now
        await mac.epic(.start)
        mac.write("Saves/a.sav", "41 h")
        await mac.epic(.end)
    }, end: End(cloud: ["Saves/a.sav": "41 h"], mac: ["Game.exe": "MZ", "Saves/a.sav": "41 h", "Game.log": "x"], said: .synced)),
    Case(name: "the same, and played elsewhere since", worksIn040: true, play: { world, mac in
        world.filter = SaveFilter(include: ["Saves/*"])
        mac.rule = .asIn040
        mac.write("Saves/a.sav", "40 h", at: world.now - 7200)
        mac.write("Game.log", "x", at: world.now - 7000)
        await mac.epic(.end)
        world.pass(60)
        world.putEpic(["Saves/a.sav": "PC"], at: world.now - 600)
        mac.rule = .now
        await mac.epic(.start)
    }, end: End(cloud: ["Saves/a.sav": "PC"], mac: ["Saves/a.sav": "PC", "Game.log": "x"], said: .synced), kept: ["40 h"]),
    Case(name: "a save whose name changes, and Nightforge wasn't there when the game ended", worksIn040: true, play: { world, mac in
        world.putEpic(["save_001.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        mac.remove("save_001.sav")
        mac.write("save_002.sav", "Mac v2")
        world.pass(3600)
        await mac.epic(.start)
        world.pass(3600)
        mac.write("save_002.sav", "Mac v3")
        await mac.epic(.end)
    }, end: End(cloud: ["save_002.sav": "Mac v3"], mac: ["save_002.sav": "Mac v3"], said: .synced)),
    Case(name: "Nightforge wasn't there when the game ended, and is opened later", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        world.pass(3600)
        mac.write("a.sav", "Mac v2")
        await mac.epic(.missed)
    }, end: End(cloud: ["a.sav": "Mac v2"], mac: ["a.sav": "Mac v2"], said: .synced)),
    Case(name: "the only save taken away in the game comes back", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        mac.remove("a.sav")
        await mac.epic(.end)
        await mac.epic(.start)
    }, end: End(cloud: ["a.sav": "v1"], mac: ["a.sav": "v1"], said: .synced)),
    Case(name: "saves in the game's folder, removed by hand and loaded again; the game brings one along", play: { world, mac in
        world.putEpic(["profile.sav": "40 h", "slot1.sav": "40 h"], at: world.now - day)
        await mac.epic(.start)
        world.pass(60)
        mac.load(["profile.sav": "as it comes"], byHand: true)
        await mac.epic(.start)
        await mac.epic(.end)
    }, end: End(cloud: ["profile.sav": "40 h", "slot1.sav": "40 h"], mac: ["profile.sav": "40 h", "slot1.sav": "40 h"], said: .synced), kept: ["as it comes"]),
    Case(name: "the same, removed with Nightforge", play: { world, mac in
        world.putEpic(["profile.sav": "40 h", "slot1.sav": "40 h"], at: world.now - day)
        await mac.epic(.start)
        world.pass(60)
        mac.load(["profile.sav": "as it comes"], byHand: false)
        await mac.epic(.start)
        await mac.epic(.end)
    }, end: End(cloud: ["profile.sav": "40 h", "slot1.sav": "40 h"], mac: ["profile.sav": "40 h", "slot1.sav": "40 h"], said: .synced), kept: ["as it comes"]),
    Case(name: "the game crashes while it saves and leaves an empty file", play: { world, mac in
        world.putEpic(["a.sav": "40 h", "b.sav": "x"], at: world.now - day)
        await mac.epic(.start)
        mac.write("a.sav", "")
        let end = await mac.epic(.end)
        await mac.epic(.start)
        if end == .synced { mac.said = .failed }
    }, end: End(cloud: ["a.sav": "40 h", "b.sav": "x"], mac: ["a.sav": "40 h", "b.sav": "x"], said: .synced)),
    Case(name: "one file empty and another changed: it goes up, and what the cloud had is in Backups", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "40 h", "b.sav": "x"], at: world.now - day)
        await mac.epic(.start)
        mac.write("a.sav", "")
        mac.write("b.sav", "Mac")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "", "b.sav": "Mac"], mac: ["a.sav": "", "b.sav": "Mac"], said: .synced), kept: ["40 h"]),
    Case(name: "the game still writes while its saves go up, then a round begun without a network", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2")
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 1 { mac.write("a.sav", "Mac v3") } }
        await mac.epic(.end)
        mac.beforeRun = nil
        world.online = false
        await mac.epic(.start)
        world.online = true
        world.pass(120)
        mac.write("a.sav", "Mac v4", at: world.now + 120)
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "Mac v4"], mac: ["a.sav": "Mac v4"], said: .synced)),
    // Second round of the same check.
    Case(name: "an update puts a file of its own over a save", play: { world, mac in
        world.putEpic(["profile.sav": "40 h", "slot1.sav": "40 h"], at: world.now - day)
        await mac.epic(.start)
        await mac.epic(.end)
        world.pass(120)
        mac.update(["profile.sav": "as it comes"])
        await mac.epic(.start)
        await mac.epic(.end)
    }, end: End(cloud: ["profile.sav": "40 h", "slot1.sav": "40 h"], mac: ["profile.sav": "40 h", "slot1.sav": "40 h"], said: .synced), kept: ["as it comes"]),
    Case(name: "the same after a round that never went up", play: { world, mac in
        world.putEpic(["profile.sav": "40 h"], at: world.now - day)
        await mac.epic(.start)
        world.pass(120)
        mac.write("profile.sav", "41 h")
        world.online = false
        await mac.epic(.end)
        world.online = true
        mac.update(["profile.sav": "as it comes"])
        await mac.epic(.missed)
        await mac.epic(.start)
    }, end: End(cloud: ["profile.sav": "40 h"], mac: ["profile.sav": "40 h"], said: .synced), kept: ["41 h", "as it comes"]),
    Case(name: "the same, and the start after it without a network", play: { world, mac in
        world.putEpic(["profile.sav": "40 h"], at: world.now - day)
        await mac.epic(.start)
        await mac.epic(.end)
        world.pass(120)
        mac.update(["profile.sav": "as it comes"])
        world.online = false
        await mac.epic(.start)
        world.online = true
        world.pass(600)
        mac.write("profile.sav", "10 min")
        await mac.epic(.end)
    }, end: End(cloud: ["profile.sav": "40 h"], mac: ["profile.sav": "10 min"], said: .conflict), kept: ["10 min"]),
    Case(name: "from 0.4.0, played elsewhere since, and the first round is without a network and saves nothing", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putEpic(["a.sav": "v1"], at: world.now - 2 * day)
        await mac.epic(.start)
        await mac.epic(.end)
        world.putEpic(["a.sav": "PC v2"], at: world.now - 3600)
        mac.rule = .now
        world.online = false
        await mac.epic(.start)
        world.online = true
        world.pass(60)
        await mac.epic(.end)
        await mac.epic(.start)
    }, end: End(cloud: ["a.sav": "PC v2"], mac: ["a.sav": "PC v2"], said: .synced), kept: ["v1"]),
    Case(name: "0.4.0's last round didn't arrive, and nobody played elsewhere", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v2", at: world.now - 7200)
        await mac.epic(.end)
        world.pass(60)
        await mac.epic(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v3", at: world.now - 3600)  // Nightforge isn't there when the game ends
        world.pass(60)
        mac.rule = .now
        await mac.epic(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v4")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "Mac v4"], mac: ["a.sav": "Mac v4"], said: .synced), kept: ["Mac v2"]),
    Case(name: "0.4.0 synced 41 h, then the game was removed and loaded again: ten minutes never go over them", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putEpic(["a.sav": "40 h"], at: world.now - day)
        await mac.epic(.start)
        world.pass(60)
        mac.write("a.sav", "41 h", at: world.now - 3600)
        await mac.epic(.end)
        await mac.epic(.start)
        world.pass(60)
        mac.load([:], byHand: true)
        mac.rule = .now
        world.online = false
        await mac.epic(.start)
        world.online = true
        world.pass(600)
        mac.write("a.sav", "10 min")
        await mac.epic(.end)
        await mac.epic(.start)
    }, end: End(cloud: ["a.sav": "41 h"], mac: ["a.sav": "10 min"], said: .conflict), kept: ["41 h", "10 min"]),
    Case(name: "the game makes its save folder anew, and Nightforge isn't there when it ends", worksIn040: true, play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        world.pass(120)
        mac.wipe()
        mac.write("a.sav", "Mac v2", at: world.now - 3600)
        await mac.epic(.missed)
        world.pass(120)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v3")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "Mac v3"], mac: ["a.sav": "Mac v3"], said: .synced)),
    Case(name: "removed by hand in the middle of a round and loaded again: one of its files is as it was", play: { world, mac in
        world.putEpic(["profile.sav": "as it comes", "slot1.sav": "40 h"], at: world.now - day)
        await mac.epic(.start)
        world.pass(60)
        mac.load(["profile.sav": "as it comes"], byHand: true)
        await mac.epic(.start)
    }, end: End(cloud: ["profile.sav": "as it comes", "slot1.sav": "40 h"], mac: ["profile.sav": "as it comes", "slot1.sav": "40 h"], said: .synced)),
    Case(name: "the first start had no network and left empty files", play: { world, mac in
        world.putEpic(["a.sav": "40 h", "mark": ""], at: world.now - day)
        world.online = false
        await mac.epic(.start)
        world.online = true
        for name in ["a.sav", "mark"] { mac.write(name, "") }
        if await mac.epic(.end) == .synced { mac.notes.append("said to be with Epic") }
        await mac.epic(.start)
        if mac.notes.contains("said to be with Epic") { mac.said = .failed }
    }, end: End(cloud: ["a.sav": "40 h", "mark": ""], mac: ["a.sav": "40 h", "mark": ""], said: .synced)),
    Case(name: "another computer's state arrives between Epic's list and the fetch", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 3 * day)
        await mac.epic(.start)
        await mac.epic(.end)
        world.putEpic(["a.sav": "PC v2"], at: world.now - 2 * day)
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 2 { world.putEpic(["a.sav": "PC v3"], at: world.now - day) } }
        await mac.epic(.start)
        mac.beforeRun = nil
        world.pass(120)
        mac.write("a.sav", (mac.saves["a.sav"] ?? "–") + " + Mac")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "PC v3 + Mac"], mac: ["a.sav": "PC v3 + Mac"], said: .synced)),
    Case(name: "the same, and what is in the state before it was looked at earlier", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 3 * day)
        await mac.epic(.start)
        await mac.epic(.end)
        world.putEpic(["a.sav": "PC v2"], at: world.now - 2 * day)
        await mac.epic(.missed)
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 2 { world.putEpic(["a.sav": "PC v3"], at: world.now - day) } }
        await mac.epic(.start)
        mac.beforeRun = nil
        world.pass(120)
        mac.write("a.sav", (mac.saves["a.sav"] ?? "–") + " + Mac")
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "PC v3 + Mac"], mac: ["a.sav": "PC v3 + Mac"], said: .synced)),
    // Plain legendary there goes by the name of the state: one far ahead of the clock would win over the round played after it.
    Case(name: "a short round here, then ten minutes on a PC with legendary alone", play: { world, mac in
        world.putEpic(["a.sav": "v1"], at: world.now - 30)
        await mac.epic(.start)
        mac.write("a.sav", "Mac v2")
        await mac.epic(.end)
        let pc = mac.home.appendingPathComponent("pc", isDirectory: true), sync = ["sync-saves", "ProbeGame", "-y", "--accept-path"]
        _ = world.legendary(sync + ["--skip-upload"], folder: pc)
        world.pass(600)
        MadeUp.write(Data("\(Mac.saves(in: pc)["a.sav"] ?? "–") + PC".utf8), "a.sav", in: pc, at: world is MadeUp ? world.now : world.now + 600)
        _ = world.legendary(sync + ["--skip-download"], folder: pc)
        await mac.epic(.start)
    }, end: End(cloud: ["a.sav": "Mac v2 + PC"], mac: ["a.sav": "Mac v2 + PC"], said: .synced)),
]

extension CloudSyncTest {
    static func text(_ state: CloudSaves.State?) -> String { state.map { "\($0)" } ?? "–" }

    /// What takes more than one end to look at, with the made-up programs and with the real ones.
    static func found(_ world: World) async {
        // GOG's list is wrong once, whichever of a sync's looks that is: the cloud keeps all it has, and it goes on after.
        for (round, after) in [SaveRound.start, .end].flatMap({ round in (0..<4).map { (round, $0) } }) {
            world.clear()
            let mac = Mac(world)
            for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - 40 * day) }
            await mac.gog(.start)
            world.pass(60)
            world.putGOG("saves/b.sav", "PC v2", at: world.now)
            world.putGOG("saves/c.sav", "PC v1", at: world.now)
            world.lie(after: after, times: 1)
            await mac.gog(round)
            let kept = world.gog() == ["saves/a.sav": "v1", "saves/b.sav": "PC v2", "saves/c.sav": "PC v1"]
            world.lie(after: 0, times: 0)
            await mac.gog(.start)
            world.pass(60)
            mac.write("a.sav", "Mac v2")
            world.lie(after: after, times: 1)
            await mac.gog(.end)
            world.lie(after: 0, times: 0)
            await mac.gog(.end)
            check(kept && mac.said == .synced && world.gog() == ["saves/a.sav": "Mac v2", "saves/b.sav": "PC v2", "saves/c.sav": "PC v1"],
                  "GOG: a wrong “nothing there” at look \(after + 1) \(round == .start ? "before a start" : "after a round"): nothing is lost, and it goes on: \(text(mac.said)), \(world.gog())")
        }

        // Nightforge goes in the middle of a fetch, or the Mac does, at whichever note: no conflict with itself after.
        for (epic, left) in [false, true].flatMap({ epic in (0..<5).map { (epic, $0) } }) {
            world.clear()
            let mac = Mac(world)
            func sync(_ round: SaveRound) async -> CloudSaves.State { epic ? await mac.epic(round) : await mac.gog(round) }
            if epic { world.putEpic(["a.sav": "v1"], at: world.now - day) } else { world.putGOG("saves/a.sav", "v1", at: world.now - day) }
            _ = await sync(.start)
            world.pass(60)
            if epic { world.putEpic(["a.sav": "PC v2"], at: world.now - 3600) } else { world.putGOG("saves/a.sav", "PC v2", at: world.now) }
            mac.keepsLeft = left
            _ = await sync(.start)
            mac.keepsLeft = nil
            let start = await sync(.start)
            world.pass(60)
            mac.write("a.sav", (mac.saves["a.sav"] ?? "") + " + Mac")
            let end = await sync(.end), there = epic ? world.epic().last?.files["a.sav"] : world.gog()["saves/a.sav"]
            check(start == .synced && end == .synced && there == "PC v2 + Mac", "\(epic ? "Epic" : "GOG"): gone after \(left) notes of a fetch, the next round goes on: \(text(start)), \(text(end)), \(there ?? "–")")
        }

        // Two Macs end their round at the same time.
        world.clear()
        let one = Mac(world), two = Mac(world)
        world.putEpic(["a.sav": "v1"], at: world.now - day)
        await one.epic(.start)
        await two.epic(.start)
        one.write("a.sav", "Mac 1", at: world.now - 600)
        two.write("a.sav", "Mac 2", at: world.now - 300)
        let calls = one.asked.count
        one.beforeRun = { if $0 == calls + 2 { await two.epic(.end) } }
        let first = await one.epic(.end)
        one.beforeRun = nil
        world.pass(60)
        let next = await two.epic(.start)
        check(first == .conflict && next == .synced && two.saves == ["a.sav": "Mac 1"] && two.hasInBackups("Mac 2"), "Epic: two Macs at the same time: said so, and the other one's is in Backups there: \(text(first)), \(text(next)), \(two.saves)")
        world.pass(120)
        two.write("a.sav", "Mac 1 + 2", at: world.now + 60)
        await two.epic(.end)
        let on = await one.epic(.start)
        check(on == .synced && one.saves == ["a.sav": "Mac 1 + 2"], "Epic: and both go on from there: \(text(on)), \(one.saves)")

        // Half a state from another computer on top of one this Mac doesn't know: it may be the only trace of forty hours.
        world.clear()
        let mac = Mac(world)
        world.putEpic(["a.sav": "40 h"], at: world.now - 2 * day)
        world.fail("PUT", after: 0, how: "part")
        let other = Mac(world, .asIn040)
        other.write("a.sav", "41 h", at: world.now - day)
        await other.epic(.end)
        world.fail(nil, after: 0, how: "")
        mac.write("a.sav", "10 min")
        let half = await mac.epic(.end), states = world.epic().count
        mac.doubtsLong()
        let still = await mac.epic(.end)
        check(half == .failed && still == .failed && world.epic().count == states && mac.saves == ["a.sav": "10 min"], "Epic: half a state on top of an unknown one: nothing goes over them: \(text(half)), \(text(still))")
    }

    /// With the made-up stores alone.
    @MainActor
    static func foundMadeUp(_ world: MadeUp) async {
        // GOG's cloud really is empty: after a day it is believed, and what is here goes up.
        world.clear()
        var mac = Mac(world)
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.removeGOG("saves/a.sav")
        let first = await mac.gog(.end)
        mac.doubtsLong()
        let later = await mac.gog(.end)
        check(first == .failed && later == .synced && world.gog() == ["saves/a.sav": "v1"], "GOG: emptied for good: \(text(first)), a day later \(text(later)), \(world.gog())")

        // Once a day and more ago, and now again, at the first look or at two in a row: it isn't believed, and the round goes up after.
        for (lies, elsewhere) in [(1, false), (2, true)] {
            world.clear()
            mac = Mac(world)
            world.putGOG("saves/a.sav", "v1", at: world.now - day)
            await mac.gog(.start)
            world.lie(after: 0, times: 1)
            mac.write("a.sav", "Mac v2")
            await mac.gog(.end)
            mac.doubtsLong()
            world.pass(7 * day)
            if elsewhere { world.putGOG("saves/a.sav", "PC v2", at: world.now - 3600) }
            world.lie(after: 0, times: lies)
            let again = await mac.gog(.end)
            world.lie(after: 0, times: 0)
            await mac.gog(.end)
            check(again == .failed && (elsewhere ? world.gog() == ["saves/a.sav": "PC v2"] && mac.said == .conflict : world.gog() == ["saves/a.sav": "Mac v2"] && mac.said == .synced),
                  "GOG: a wrong “nothing there” twice, days apart, \(lies) in a row: \(text(again)), then \(text(mac.said)), \(world.gog())")
        }

        // What 0.4.0 left goes up only once the cloud's state is in Backups, too.
        for epic in [false, true] {
            world.clear()
            mac = Mac(world, .asIn040)
            func sync(_ round: SaveRound) async -> CloudSaves.State { epic ? await mac.epic(round) : await mac.gog(round) }
            if epic { world.putEpic(["a.sav": "v1"], at: world.now - day) } else { world.putGOG("saves/a.sav", "v1", at: world.now - day) }
            _ = await sync(.start)
            _ = await sync(.start)
            world.pass(3600)
            mac.write("a.sav", "Mac v2")
            mac.rule = .now
            mac.isFull = true
            let full = await sync(.end), before = epic ? world.epic().last?.files : world.gog()
            mac.isFull = false
            let then = await sync(.end), after = epic ? world.epic().last?.files : world.gog()
            let copies = MadeUp.list(mac.backups).filter { $0.name.hasSuffix("/Cloud/a.sav") }.map { String(decoding: $0.data, as: UTF8.self) }
            check(full == .failed && before?.values.sorted() == ["v1"] && then == .synced && after?.values.sorted() == ["Mac v2"] && copies == ["v1"],
                  "\(epic ? "Epic" : "GOG"): 0.4.0's last round goes up over a copy of the cloud's, not without one: \(text(full)), \(text(then)), \(after ?? [:]), \(copies)")
        }

        // A folder made anew while a round is open: the cloud's is copied before it is replaced, or nothing goes up – and once, not every round.
        func ofCloud() -> [String] { MadeUp.list(mac.backups).filter { $0.name.contains("/Cloud/") }.map { String(decoding: $0.data, as: UTF8.self) }.sorted() }
        for name in ["a.sav", "b.sav"] {
            world.clear()
            mac = Mac(world)
            world.putGOG("saves/a.sav", "40 h", at: world.now - day)
            await mac.gog(.start)
            world.pass(120)
            mac.wipe()
            mac.write(name, "10 min")
            mac.isFull = true
            let full = await mac.gog(.missed), before = world.gog(), said = mac.notes.last ?? ""
            mac.isFull = false
            let then = await mac.gog(.missed), after = world.gog(), copies = ofCloud()
            if name == "a.sav" {
                check(full == .failed && before == ["saves/a.sav": "40 h"] && said.contains("not uploaded, the cloud's couldn't be copied to Backups"), "GOG: begun anew, no room for a copy of the cloud's: nothing goes up: \(text(full)), \(before), \(said)")
                check(then == .synced && after == ["saves/a.sav": "10 min"] && copies == ["40 h"], "GOG: and with room it does, the cloud's is in Backups: \(text(then)), \(after), \(copies)")
                await mac.gog(.start)
                world.pass(600)
                mac.write(name, "20 min")
                let calls = mac.asked.count, next = await mac.gog(.end)
                check(next == .synced && world.gog() == ["saves/a.sav": "20 min"] && ofCloud() == ["40 h"] && mac.asked.count - calls == 3, "GOG: the round after it copies nothing and fetches nothing more: \(text(next)), \(ofCloud()), \(mac.asked.count - calls) calls")
            } else {
                check(full == .synced && after == ["saves/a.sav": "40 h", "saves/b.sav": "10 min"] && copies.isEmpty, "GOG: a new name replaces nothing, so there is no copy: \(text(full)), \(after), \(copies)")
            }
        }

        // The same as from 0.4.0 where the game's other folder can't be looked at: nothing is noted that would let it go up without the copy.
        world.clear()
        mac = Mac(world, .asIn040)
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        for _ in 0..<2 { await mac.gog(.start) }
        world.pass(3600)
        mac.write("a.sav", "Mac v2")
        mac.rule = .now
        mac.more = [("config", mac.home.appendingPathComponent("prefix/Config", isDirectory: true))]
        world.putGOG("config/settings.ini", "x", at: world.now)
        mac.lineGoesAfter = 2
        let half = await mac.gog(.end)
        mac.lineGoesAfter = nil
        mac.isFull = true
        let full = await mac.gog(.end), stays = world.gog()["saves/a.sav"]
        mac.isFull = false
        await mac.gog(.end)
        check(half == .failed && full == .failed && stays == "v1" && world.gog()["saves/a.sav"] == "Mac v2" && mac.hasInBackups("v1"),
              "GOG: nor where the other folder's files didn't come before: \(text(half)), \(text(full)), \(stays ?? "nothing"), then \(world.gog())")

        // Too many files: said, and neither copied nor synced.
        world.clear()
        mac = Mac(world)
        for number in 0...CloudSaveBackup.mostFiles { FileManager.default.createFile(atPath: mac.folder.path + "/\(number).sav", contents: Data("x".utf8)) }
        let gog = await mac.gog(.end), epic = await mac.epic(.end)
        check(gog == .tooLarge && epic == .tooLarge && world.gog().isEmpty && world.epic().isEmpty, "more files than saves take: \(text(gog)), \(text(epic))")

        // The copy before an update: no room for it holds the update up, a folder that can never be copied doesn't.
        func updates(_ reserve: Int64) async -> Bool {
            await CloudSaveBackup.beforeUpdate([CloudSaveBackup.Source(name: "saves", folder: mac.folder)], game: "Probe", store: "Store", backups: mac.backups, reserve: reserve)
        }
        let large = await updates(0)
        mac.wipe()
        let empty = await updates(.max / 2)
        mac.write("a.sav", "41 h")
        let noRoom = await updates(.max / 2), room = await updates(0)
        check(large && empty && !noRoom && room && mac.hasInBackups("41 h"), "before an update: too large \(large), nothing there \(empty), no room \(noRoom), room \(room)")

        // A start given up while the cloud's saves are on their way, and another right after.
        for inTime in [false, true] {
            world.clear()
            mac = Mac(world)
            let syncs = SaveSyncs(), slow = mac
            world.putGOG("saves/a.sav", "v1", at: world.now - day)
            await mac.gog(.start)
            world.pass(60)
            world.putGOG("saves/a.sav", "PC v2", at: world.now)
            mac.beforeRun = { _ in try? await Task.sleep(for: .seconds(inTime ? 0.05 : 0.3)) }
            async let given = syncs.run("gog/1") { turn in await slow.gog(.start, turn) }
            try? await Task.sleep(for: .seconds(0.02))
            let second = await syncs.run("gog/1", patience: inTime ? 5 : 0.1) { turn in await slow.gog(.start, turn) }
            let read = mac.saves["a.sav"] ?? "–"  // the game starts and reads its save
            _ = await given
            let under = mac.saves["a.sav"] ?? "–"
            mac.beforeRun = nil
            world.pass(3600)
            mac.write("a.sav", read + " + 1 h")
            let end = await syncs.run("gog/1") { turn in await slow.gog(.end, turn) }
            check(under == read && (inTime ? second == .synced && end == .synced && world.gog()["saves/a.sav"] == "PC v2 + 1 h" : second == nil && end == .conflict && world.gog()["saves/a.sav"] == "PC v2"),
                  "a start given up and begun again, the fetch \(inTime ? "in time" : "slower than the start waits"): nothing comes under a running game: read \(read), then \(under), \(text(end ?? nil)), \(world.gog())")
        }

        // The game starts although the sync isn't done: from now on nothing comes.
        world.clear()
        mac = Mac(world)
        let syncs = SaveSyncs(), started = mac
        world.putEpic(["a.sav": "PC v2"], at: world.now - day)
        mac.write("a.sav", "")
        mac.remove("a.sav")
        mac.beforeRun = { if $0 == 2 { await MainActor.run { syncs.gameStarts("epic/1") } } }
        let late = await syncs.run("epic/1") { turn in await started.epic(.start, turn) }
        check(late == .failed && mac.saves.isEmpty, "the game has started: nothing comes any more: \(text(late ?? nil)), \(mac.saves)")

        // What only goes up doesn't hold the start up.
        world.clear()
        mac = Mac(world)
        let up = mac
        world.putGOG("saves/a.sav", "v1", at: world.now - day)
        await mac.gog(.start)
        world.pass(60)
        mac.write("a.sav", "Mac v2")  // Nightforge isn't there when the game ends
        world.pass(60)
        let calls = mac.asked.count
        mac.beforeRun = { if $0 > calls + 1 { try? await Task.sleep(for: .seconds(0.3)) } }
        let begun = Date(), start = await syncs.run("gog/1") { turn in await up.gog(.start, turn) }, waited = Date().timeIntervalSince(begun)
        check(start == .syncing && waited < 0.25 && syncs.isBusy, "a missed round goes up beside the start: \(text(start ?? nil)) after \(waited) s")
        await syncs.finish(within: 5)
        check(world.gog()["saves/a.sav"] == "Mac v2" && mac.said == .synced, "and it arrives: \(world.gog())")

        // Epic's clock on the wall: a save from the other half of the year.
        let berlin = TimeZone(identifier: "Europe/Berlin")!, july = Date(timeIntervalSince1970: 1_783_944_000), december = Date(timeIntervalSince1970: 1_798_645_856)
        check(EpicSaves.stated(july, zone: berlin, now: december) == july + 3600 && EpicSaves.stated(december, zone: berlin, now: december) == december, "a state's time from the other half of the year is an hour off")
    }
}
