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
    // Third check (docs/AUDIT-0.4-DATEIEN.md).
    Case(name: "an update puts its file over a round that never went up, and so do the next ones: the copy stays", worksIn040: true, play: { world, mac in
        world.putGOG("saves/a.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        world.pass(120)
        mac.write("a.sav", "41 h")
        for round in 1...4 {
            world.pass(60)
            mac.update(["a.sav": "as it comes \(round)"])
            await mac.gog(.start)
            world.pass(120)
            mac.write("a.sav", "round \(round)")
            await mac.gog(.end)
        }
    }, end: End(cloud: ["saves/a.sav": "round 4"], mac: ["a.sav": "round 4"], said: .synced), kept: ["41 h", "round 1"]),
    Case(name: "an update writes over the save while the round goes up", play: { world, mac in
        world.putGOG("saves/a.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        world.pass(120)
        mac.write("a.sav", "41 h")
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 1 { mac.update(["a.sav": "as it comes"]) } }
        let end = await mac.gog(.end)
        mac.beforeRun = nil
        await mac.gog(.start)
        if end != .failed { mac.said = .failed }
    }, end: End(cloud: ["saves/a.sav": "40 h"], mac: ["a.sav": "40 h"], said: .synced), kept: ["41 h"]),
    Case(name: "two files went up, only one can be fetched to make sure, and then a round", worksIn040: true, play: { world, mac in
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - day) }
        await mac.gog(.start)
        world.pass(120)
        for name in ["a", "b"] { mac.write("\(name).sav", "Mac v2") }
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 3 { world.fail("GET", after: 1, how: "500") } }
        await mac.gog(.end)
        mac.beforeRun = nil
        world.fail(nil, after: 0, how: "")
        world.pass(120)
        for name in ["a", "b"] { mac.write("\(name).sav", "Mac v3") }
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "Mac v3", "saves/b.sav": "Mac v3"], mac: ["a.sav": "Mac v3", "b.sav": "Mac v3"], said: .synced)),
    Case(name: "from 0.4.0, and of its copy one file is as in the cloud and the other isn't: played elsewhere", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "v1", at: world.now - day) }
        await mac.gog(.start)
        await mac.gog(.start)
        world.pass(60)
        world.putGOG("saves/b.sav", "PC v2", at: world.now)
        world.pass(60)
        mac.write("b.sav", "Mac v2")
        mac.rule = .now
        await mac.gog(.start)
        await mac.gog(.end)
    }, end: End(cloud: ["saves/a.sav": "v1", "saves/b.sav": "PC v2"], mac: ["a.sav": "v1", "b.sav": "Mac v2"], said: .conflict), kept: ["Mac v2"]),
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
    // Third check.
    Case(name: "an update writes over the save while the round goes up", play: { world, mac in
        world.putEpic(["a.sav": "40 h"], at: world.now - day)
        await mac.epic(.start)
        world.pass(120)
        mac.write("a.sav", "41 h")
        let calls = mac.asked.count
        mac.beforeRun = { if $0 == calls + 1 { mac.update(["a.sav": "as it comes"]) } }
        let end = await mac.epic(.end)
        mac.beforeRun = nil
        await mac.epic(.start)
        if end != .failed { mac.said = .failed }
    }, end: End(cloud: ["a.sav": "40 h"], mac: ["a.sav": "40 h"], said: .synced), kept: ["41 h"]),
    Case(name: "from 0.4.0, and of its copy one file is as in the cloud and the other isn't: played elsewhere", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putEpic(["a.sav": "v1", "b.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        await mac.epic(.start)
        world.putEpic(["a.sav": "v1", "b.sav": "PC v2"], at: world.now - 7200)
        mac.write("b.sav", "Mac v2", at: world.now - 3600)
        mac.rule = .now
        await mac.epic(.start)
        await mac.epic(.end)
    }, end: End(cloud: ["a.sav": "v1", "b.sav": "PC v2"], mac: ["a.sav": "v1", "b.sav": "Mac v2"], said: .conflict), kept: ["Mac v2"]),
    Case(name: "from 0.4.0, its last round didn't arrive, and an update put a file of its own beside it", worksIn040: true, play: { world, mac in
        mac.rule = .asIn040
        world.putEpic(["a.sav": "40 h", "b.sav": "v1"], at: world.now - day)
        await mac.epic(.start)
        await mac.epic(.start)
        world.pass(60)
        mac.write("b.sav", "Mac v2", at: world.now - 3600)
        mac.rule = .now
        mac.update(["a.sav": "as it comes"])
        await mac.epic(.start)
        await mac.epic(.missed)
    }, end: End(cloud: ["a.sav": "40 h", "b.sav": "v1"], mac: ["a.sav": "as it comes", "b.sav": "Mac v2"], said: .conflict), kept: ["40 h", "Mac v2"]),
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

        // The game had taken a save away itself, and the cloud has it still: begun anew, what replaces it comes only rounds later. The copy is due then.
        do {
            world.clear()
            mac = Mac(world)
            for name in ["a", "b"] { world.putGOG("saves/\(name).sav", "40 h of \(name)", at: world.now - day) }
            await mac.gog(.start)
            world.pass(120)
            mac.remove("a.sav")
            await mac.gog(.end)
            await mac.gog(.start)
            world.pass(120)
            mac.wipe()
            mac.write("c.sav", "10 min")
            await mac.gog(.start)
            let first = world.gog(), none = ofCloud()
            world.pass(600)
            mac.write("a.sav", "20 min")
            let replaces = await mac.gog(.end), kept = ofCloud()
            check(first == ["saves/a.sav": "40 h of a", "saves/b.sav": "40 h of b", "saves/c.sav": "10 min"] && none.isEmpty && replaces == .synced && world.gog()["saves/a.sav"] == "20 min" && kept.contains("40 h of a"),
                  "GOG: begun anew, and the cloud's is replaced a round later: it is in Backups first: \(first), \(none), \(text(replaces)), \(world.gog()), \(kept)")
            await mac.gog(.start)
            world.pass(600)
            mac.write("a.sav", "30 min")
            let asked = mac.asked.count, once = await mac.gog(.end)
            check(once == .synced && ofCloud() == kept && mac.asked.count - asked == 3, "GOG: and once: \(text(once)), \(ofCloud()), \(mac.asked.count - asked) calls")
        }

        // Made anew with the same saves in it: nothing to send, and that settles it – the next round is one like any other.
        world.clear()
        mac = Mac(world)
        world.putGOG("saves/a.sav", "40 h", at: world.now - day)
        await mac.gog(.start)
        world.pass(120)
        mac.anew()
        let same = await mac.gog(.missed), settled = mac.record.anew
        await mac.gog(.start)
        world.pass(600)
        mac.write("a.sav", "41 h")
        let before = mac.asked.count, on = await mac.gog(.end)
        check(same == .synced && settled == nil && on == .synced && world.gog() == ["saves/a.sav": "41 h"] && ofCloud().isEmpty && mac.asked.count - before == 3,
              "GOG: made anew with the same saves: the round after it copies nothing: \(text(same)), \(String(describing: settled)), \(text(on)), \(ofCloud()), \(mac.asked.count - before) calls")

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
        func updates(_ megabytes: Int64) async -> Bool {
            await CloudSaveBackup.beforeUpdate([CloudSaveBackup.Source(name: "saves", folder: mac.folder)], game: "Probe", store: "Store", backups: mac.backups, free: { _ in megabytes << 20 })
        }
        let large = await updates(900)
        mac.wipe()
        let empty = await updates(0)
        mac.write("a.sav", "41 h")
        let noRoom = await updates(100), room = await updates(101)  // a nearly full disk: the copy, and 100 MB beside it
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

/// A game at GOG or Epic with its saves in its own folder, and the updates it gets: the store, its program made up, Nightforge's files.
@MainActor
final class Shop {
    let epic: Bool, id: String, game: URL, file: URL
    /// Whether GOG answers, and the save folder it names in the game's; nil: it keeps no saves of it.
    let online = LockedValue(true), place = LockedValue<String?>("Saves"), free = LockedValue(Int64(1) << 40)
    /// What GOG answers instead, and the save.
    let status = LockedValue<Int?>(nil)
    private(set) var save = "Saves/a.sav"
    private var gog = GOGStore(), legendary = EpicStore(), probe: Game!

    private static let backups = Engine.supportDir.appendingPathComponent("Backups", isDirectory: true)
    private var folder: URL { Engine.supportDir.appendingPathComponent(epic ? "Epic" : "GOG", isDirectory: true) }

    /// `noted`: legendary has the save folder already.
    init?(_ id: String, epic: Bool, noted: Bool = true, saves: String = "{InstallDir}\\") async {
        (self.epic, self.id) = (epic, id)
        file = Engine.supportDir.appendingPathComponent("cloud-\(id).json")
        game = (epic ? Legendary.gamesDir : GOGDL.windowsGamesDir).appendingPathComponent("Shop \(id)", isDirectory: true)
        let config = Legendary.configDir, world = MadeUp(), now = Date().timeIntervalSince1970
        try? await Task.sleep(for: .milliseconds(200))  // the store of the shop before still notes what its update took
        CloudSyncTest.install(epic ? Legendary.componentID : GOGDL.componentID, epic ? "legendary" : "gogdl", world: file)
        try? FileManager.default.removeItem(at: folder.appendingPathComponent("cloud.json"))
        write("MZ", "probe.exe")
        Self.json(["username": "Geralt", "displayName": "Geralt"], folder.appendingPathComponent("account.json"))
        world.now = now
        if epic {
            Self.encode(EpicLibrary(games: [EpicGame(appName: id, title: "Shop \(id)", folder: "Shop \(id)", cloudSaves: true)], loaded: Date()), folder.appendingPathComponent("library.json"))
            Self.json(["account_id": "geralt"], config.appendingPathComponent("user.json"))
            let entry = ["app_name": id, "install_path": game.path, "executable": "probe.exe", "version": "1"].merging(noted ? ["save_path": game.path] : [:]) { $1 }
            Self.json([id: entry], config.appendingPathComponent("installed.json"))
            Self.json(["metadata": ["customAttributes": ["CloudSaveFolder": ["value": saves], "CloudIncludeList": ["value": "Saves/"]]]], config.appendingPathComponent("metadata/\(id).json"))
            Self.json(["Windows": [["app_name": id, "build_version": "2"]]], config.appendingPathComponent("assets.json"))
            world.putEpic(["Saves/a.sav": "40 h"], at: now - day)
        } else {
            write(#"{"name": "Shop", "buildId": "1", "clientId": "c", "playTasks": [{"isPrimary": true, "path": "probe.exe"}]}"#, "goggame-\(id).info")
            Self.encode(GOGLibrary(games: [GOGGame(id: id, title: "Shop \(id)")], loaded: Date()), folder.appendingPathComponent("library.json"))
            Self.encode([id: GOGInstall(id: id, path: game, platform: .windows, build: "1", language: "en-US", size: 1)], folder.appendingPathComponent("installed.json"))
            Self.json([String: String](), GOGDL.authFile)
            world.putGOG("saves/a.sav", "40 h", at: now - day)
        }
        world.save(to: file)
        guard await open() else { return nil }
    }

    /// Nightforge opened anew.
    @discardableResult func open() async -> Bool {
        let (online, place, free, status) = (self.online, self.place, self.free, self.status)
        if epic {
            legendary = EpicStore()
            legendary.online = { false }
            legendary.free = { _ in free.withLock { $0 } }
            probe = await legendary.library().first { $0.gameID == .epic(id) }
        } else {
            gog = GOGStore()
            gog.online = { false }
            gog.free = { _ in free.withLock { $0 } }
            gog.fetch = { _, _ in
                guard online.withLock({ $0 }) else { throw URLError(.notConnectedToInternet) }
                if let status = status.withLock({ $0 }) { throw GOGFetchError.status(status) }
                guard let place = place.withLock({ $0 }) else { return Data(#"{"content": {"Windows": {"cloudStorage": {"enabled": false, "locations": []}}}}"#.utf8) }
                let storage = #"{"cloudStorage": {"enabled": true, "locations": [{"name": "saves", "location": "<?INSTALL?>/\#(place)"}]}}"#
                return Data(#"{"content": {"Windows": \#(storage), "MacOS": \#(storage)}}"#.utf8)
            }
            probe = await gog.library().first { $0.gameID == .gog(id) }
        }
        return probe != nil
    }

    @discardableResult func sync(_ round: SaveRound) async -> CloudSaves.State { epic ? await legendary.syncSaves(probe, round) : await gog.syncSaves(probe, round) }
    func play(_ text: String) {
        if epic { legendary.recordStart(probe) } else { gog.recordStart(probe) }
        write(text, save)
    }
    /// Nightforge doesn't know yet that all of the last round is in the cloud.
    var isOpen: Bool { epic ? legendary.missedRound(probe) : gog.missedRound(probe) }
    /// The store's program does nothing for saves, and fails.
    func deaf(_ isDeaf: Bool) {
        let mark = file.appendingPathExtension("deaf")
        if isDeaf { try? Data().write(to: mark) } else { try? FileManager.default.removeItem(at: mark) }
    }
    /// The save folder is in one of the game's that is a link to somewhere else. legendary notes where that ends.
    func link(to other: URL) async {
        try? FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        try? FileManager.default.createSymbolicLink(at: game.appendingPathComponent("Data"), withDestinationURL: other)
        save = "Data/Saves/a.sav"
        place.withLock { $0 = "Data/Saves" }
        if epic {
            let entry = ["app_name": id, "install_path": game.path, "executable": "probe.exe", "version": "1", "save_path": Engine.realPath(other)]
            Self.json([id: entry], Legendary.configDir.appendingPathComponent("installed.json"))
        }
        await open()
    }
    /// Another computer's save arrives at the store.
    func elsewhere(_ text: String) {
        let world = MadeUp(file), now = Date().timeIntervalSince1970 + 5
        if epic { world.putEpic(["Saves/a.sav": text], at: now) } else { world.putGOG("saves/a.sav", text, at: now) }
        world.save(to: file)
    }
    /// The disk was full while the cloud's save was put in place, and the one from before couldn't be put back.
    func cutOff(_ text: String) {
        let folder = epic ? game : game.appendingPathComponent("Saves"), key = CloudSaveRecords.key(epic ? id : id + "/saves", folder)
        guard let before = SaveFolder.read(folder, filter: epic ? EpicSaves.filter(of: id) : SaveFilter()) else { return }
        try? SaveUndo.begin(before, in: folder, at: CloudSaveRecords.undo(key, in: self.folder))
        write(text, save)
    }
    /// GOG's Mac version in the same folder.
    func becomesMac() async {
        Self.encode([id: GOGInstall(id: id, path: game, platform: .mac, build: "1", language: "en-US", size: 1)], folder.appendingPathComponent("installed.json"))
        await open()
    }
    /// An update that brings `files`, after so many seconds.
    func update(_ files: [String: String] = ["Saves/a.sav": "as it comes"], takes seconds: Double = 0) async -> StoreUpdate {
        Self.encode([game.path: files], file.appendingPathExtension("update"))
        Self.encode([seconds], file.appendingPathExtension("takes"))
        return epic ? await legendary.update(probe, progress: { _ in }) : await gog.update(probe, progress: { _ in })
    }
    /// Each call of the store's program for a save takes so long.
    func line(_ seconds: Double) { Self.encode([seconds], file.appendingPathExtension("line")) }

    func write(_ text: String, _ name: String) {
        let url = game.appendingPathComponent(name)
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: url)
    }
    var here: String { read(save) }
    func read(_ name: String) -> String { (try? String(contentsOf: game.appendingPathComponent(name), encoding: .utf8)) ?? "–" }
    var there: String { (epic ? MadeUp(file).epic().last?.files["Saves/a.sav"] : MadeUp(file).gog()["saves/a.sav"]) ?? "–" }
    var copies: [String] {
        CloudSaveBackup.own(CloudSaveBackup.folders(in: Self.backups), prefix: CloudSaveBackup.prefix(game: "Shop \(id)", store: epic ? "Epic" : "GOG"))
            .flatMap { MadeUp.list(Self.backups.appendingPathComponent($0, isDirectory: true)) }.map { String(decoding: $0.data, as: UTF8.self) }
    }

    static func json(_ object: Any, _ url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONSerialization.data(withJSONObject: object).write(to: url)
    }
    private static func encode<T: Encodable>(_ value: T, _ url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(value).write(to: url)
    }
}

extension CloudSyncTest {
    /// The third check: what an update does to saves in the game's folder, through the stores.
    @MainActor
    static func updatesThroughTheStores() async {
        guard NSHomeDirectory().contains("/cloud-sync-test") else { return check(false, "the stores need a home of their own") }

        // Nothing is noted of the saves yet: 0.4.0 synced last, or every round so far was without a network.
        for (id, epic) in [("81", false), ("82", false), ("Igel", true)] {
            guard let shop = await Shop(id, epic: epic, noted: false) else { return check(false, "the game \(id) is in the library") }
            if id == "81" {
                shop.write("40 h", "Saves/a.sav")
                Shop.json(["81/saves": Date().timeIntervalSince1970 - 3600], Engine.supportDir.appendingPathComponent("GOG/saves.json"))
                await shop.open()
            } else if id == "82" {
                shop.online.withLock { $0 = false }
                await shop.sync(.start)
            }
            shop.play("41 h (\(id))")
            if id == "82" { await shop.sync(.end) }
            if !epic {
                shop.online.withLock { $0 = false }
                let unasked = await shop.update()
                shop.online.withLock { $0 = true }
                check(unasked == .skipped(.offline) && shop.here == "41 h (\(id))", "GOG: nobody knows where the saves are, and GOG can't be asked: no update now: \(unasked), \(shop.here)")
            }
            let update = await shop.update(), brought = shop.here
            check(update == .updated && brought == "as it comes" && shop.copies.contains("41 h (\(id))"), "\(epic ? "Epic" : "GOG"): an update before the first sync by this rule (\(id)): the last round is in Backups: \(update), \(brought), \(shop.copies)")
            if !epic {
                let start = await shop.sync(.start)
                check(start == .synced && shop.here == "40 h" && shop.there == "40 h", "GOG: and the start after it brings the cloud's: \(start), \(shop.here), \(shop.there)")
            }
        }
        // No cloud, or saves elsewhere: an update like any other.
        for (id, epic) in [("83", false), ("Dachs", true)] {
            guard let shop = await Shop(id, epic: epic, noted: false, saves: "{AppData}/Dachs") else { return check(false, "the game \(id) is in the library") }
            shop.place.withLock { $0 = nil }
            shop.play("41 h")
            let update = await shop.update()
            check(update == .updated && shop.here == "as it comes" && shop.copies.isEmpty, "\(epic ? "Epic" : "GOG"): no cloud saves in its folder, nothing to copy: \(update), \(shop.copies)")
        }
        if let shop = await Shop("Otter", epic: true, noted: false) {
            try? FileManager.default.removeItem(at: Legendary.configDir.appendingPathComponent("metadata/Otter.json"))
            shop.play("41 h")
            let update = await shop.update()
            check(update == .skipped(.offline) && shop.here == "41 h", "Epic: nothing says where the saves are: no update now: \(update), \(shop.here)")
        }

        for epic in [false, true] {
            let store = epic ? "Epic" : "GOG"
            guard let shop = await Shop(epic ? "Luchs" : "84", epic: epic) else { return check(false, "the game is in the library") }
            // The round is on its way up when the update begins.
            await shop.sync(.start)
            shop.play("41 h")
            shop.line(0.5)
            async let round = shop.sync(.end)
            try? await Task.sleep(for: .seconds(0.2))
            let update = await shop.update(), end = await round, there = shop.there
            shop.line(0)
            let start = await shop.sync(.start)
            check(update == .updated && end == .synced && there == "41 h" && start == .synced && shop.here == "41 h",
                  "\(store): an update while the round goes up waits for it: \(update), \(end), \(there), then \(start), \(shop.here)")

            // Hardly any room: enough for the copy, or no update.
            shop.play("42 h")
            shop.free.withLock { $0 = 90 << 20 }
            let full = await shop.update(), stays = shop.here
            shop.free.withLock { $0 = 900 << 20 }
            let fits = await shop.update(), brought = shop.here, comes = await shop.sync(.start)
            check(full == .skipped(.noRoom) && stays == "42 h" && fits == .updated && brought == "as it comes" && shop.copies.contains("42 h"),
                  "\(store): 90 MB free, then 900: \(full), \(stays), \(fits), \(shop.copies)")
            check(comes == .synced && shop.here == "42 h", "\(store): room for the update is room for the fetch after it: \(comes), \(shop.here)")

            // Called off: the program takes a moment to go, and what it still writes is the update's.
            let job = Task { await shop.update([:], takes: 30) }
            try? await Task.sleep(for: .seconds(1.5))
            job.cancel()
            let cut = await job.value, before = shop.there
            try? await Task.sleep(for: .seconds(0.2))
            shop.write("half an update", "Saves/a.sav")
            let next = await shop.sync(.start)
            check(cut == .skipped(.offline) && next == .synced && shop.here == before && shop.there == before, "\(store): an update called off, and a file of it after that: the cloud's comes back: \(cut), \(next), \(shop.here), \(shop.there)")
            shop.play("43 h")
            let after = await shop.sync(.end)
            check(after == .synced && shop.there == "43 h", "\(store): and what is played then goes up: \(after), \(shop.there)")
        }

        // GOG names another folder now, and the old one is still there: both are copied.
        if let shop = await Shop("85", epic: false) {
            await shop.sync(.start)
            shop.play("41 h, the old folder")
            shop.place.withLock { $0 = "Save" }
            await shop.sync(.start)
            shop.write("42 h, the new folder", "Save/a.sav")
            let update = await shop.update(["Saves/a.sav": "as it comes", "Save/a.sav": "as it comes"])
            check(update == .updated && shop.copies.contains("41 h, the old folder") && shop.copies.contains("42 h, the new folder"), "GOG: two folders by one name: \(update), \(shop.copies)")
        }
    }

    /// The fourth check: a round and an update of its game that come at the same time.
    @MainActor
    static func roundsBesideUpdates() async {
        guard NSHomeDirectory().contains("/cloud-sync-test") else { return check(false, "the stores need a home of their own") }
        let syncs = SaveSyncs.shared
        defer { (syncs.patience, syncs.settles) = (30, 4) }
        syncs.settles = 0.5
        for epic in [false, true] {
            let store = epic ? "Epic" : "GOG", name = { (id: String) in "\(epic ? "epic" : "gog")/\(id)" }
            func shop(_ number: Int) async -> Shop? { await Shop(epic ? "Dorn\(number)" : "9\(number)", epic: epic) }

            // The game has ended, and its update is there before its sync.
            if let shop = await shop(0) {
                await shop.sync(.start)
                shop.play("41 h")
                let update = await shop.update(), brought = shop.here, end = await shop.sync(.end), there = shop.there, start = await shop.sync(.start)
                check(update == .updated && brought == "as it comes" && end == .synced && there == "41 h" && start == .synced && shop.here == "41 h",
                      "\(store): an update between a round and its sync: the round goes up first: \(update), \(end), \(there), \(shop.here)")
                shop.play("42 h")
                async let slow = shop.update(takes: 0.5)
                try? await Task.sleep(for: .seconds(0.3))
                let beside = await shop.sync(.end)
                _ = await slow
                await shop.sync(.start)
                check(beside == .synced && shop.there == "42 h" && shop.here == "42 h", "\(store): and where both begin at once: \(beside), \(shop.there), \(shop.here)")
            }
            // It can't go up: then it is in Backups, nobody says it is with the store, and the cloud's comes back.
            for (number, round) in [(1, SaveRound.end), (2, .missed)] {
                guard let shop = await shop(number) else { return check(false, "the game is in the library") }
                await shop.sync(.start)
                shop.play("41 h")
                shop.deaf(true)
                let kept = await shop.update([:]), before = shop.isOpen, update = await shop.update(), silent = await shop.sync(round)
                shop.deaf(false)
                let end = await shop.sync(round), again = await shop.sync(round == .end ? .missed : .end), there = shop.there, open = shop.isOpen, start = await shop.sync(.start)
                check(again == .conflict, "\(store): nor does the other one after .\(round): \(again)")
                check(kept == .updated && before && update == .updated && shop.copies.contains("41 h"), "\(store): a round that can't go up holds no update up: \(kept), \(update), \(shop.copies)")
                check(silent == .conflict && end == .conflict && !open && there == "40 h" && start == .synced && shop.here == "40 h",
                      "\(store): and .\(round) doesn't say that it went up: \(silent), \(end), \(there), \(shop.here)")
                shop.play("42 h")
                let next = await shop.sync(.end)
                check(next == .synced && shop.there == "42 h", "\(store): the round after it is one like any other: \(next), \(shop.there)")
            }
            // An update that leaves the save alone leaves the round alone, too.
            if let shop = await shop(3) {
                await shop.sync(.start)
                shop.play("41 h")
                shop.deaf(true)
                _ = await shop.update(["new.txt": "x"])
                shop.deaf(false)
                let end = await shop.sync(.end)
                check(end == .synced && shop.there == "41 h", "\(store): an update that doesn't touch the save: it goes up after it: \(end), \(shop.there)")
            }
            // The first round, without a network: nothing is noted of it.
            if !epic, let shop = await shop(4) {
                shop.online.withLock { $0 = false }
                await shop.sync(.start)
                shop.play("10 min")
                shop.online.withLock { $0 = true }
                let update = await shop.update(), end = await shop.sync(.end)
                check(update == .updated && end == .conflict && shop.there == "40 h" && shop.copies.contains("10 min"), "GOG: the same with nothing noted: \(update), \(end), \(shop.there), \(shop.copies)")
            }
            // The store's programs are slow: the update goes on without the round it sent, but not beside another sync that still decides.
            if let shop = await shop(5) {
                await shop.sync(.start)
                shop.play("41 h")
                (syncs.patience, _) = (0.5, shop.line(2))
                let update = await shop.update(), copied = shop.copies.contains("41 h")
                shop.line(0)
                let since = Date(), start = await shop.sync(.start), waited = Date().timeIntervalSince(since)
                try? await Task.sleep(for: .seconds(2.5))
                check(update == .updated && copied && start == .synced && waited < 1.5 && shop.here == "40 h" && shop.there == "40 h",
                      "\(store): the round hangs: after a while the copy has to do: \(update), \(copied), \(start) after \(waited) s, \(shop.here), \(shop.there)")
                shop.play("42 h")
                shop.line(1)
                async let end = shop.sync(.end)
                try? await Task.sleep(for: .seconds(0.2))
                let skipped = await shop.update(), here = shop.here, said = await end
                shop.line(0)
                check(skipped == .skipped(.saves) && here == "42 h" && said == .synced && shop.there == "42 h", "\(store): the game's own sync takes long: \(skipped), \(here), \(said), \(shop.there)")
                syncs.patience = 30
            }
            // A game that still writes when its round goes up: once more, and once only.
            if let shop = await shop(6) {
                await shop.sync(.start)
                shop.play("41 h")
                shop.line(0.4)
                async let end = shop.sync(.end)
                try? await Task.sleep(for: .seconds(0.2))
                shop.write("41 h and the rest", "Saves/a.sav")
                let said = await end
                check(said == .synced && shop.there == "41 h and the rest" && !shop.isOpen, "\(store): written to while it goes up: \(said), \(shop.there)")
                await shop.sync(.start)
                shop.play("42 h")
                let writes = Task {
                    var count = 0
                    while !Task.isCancelled {
                        count += 1
                        // Whole each time: caught while it is empty, it counts as one the game left behind when it crashed (docs/TODO.md).
                        shop.write("42 h, \(count)", "next")
                        rename(shop.game.appendingPathComponent("next").path, shop.game.appendingPathComponent("Saves/a.sav").path)
                        try? await Task.sleep(for: .seconds(0.05))
                    }
                }
                let begun = Date(), never = await shop.sync(.end), took = Date().timeIntervalSince(begun)
                writes.cancel()
                shop.line(0)
                check(never == .failed && took < 6 && shop.there == "41 h and the rest" && shop.isOpen, "\(store): one that never stops: \(never) after \(took) s, \(shop.there)")
            }
            // Sent for late, or still on its way when the game is started: the new round isn't over.
            if let shop = await shop(7) {
                let name = name(shop.id)
                await shop.sync(.start)
                shop.play("41 h")
                _ = await syncs.updateBegins(name)
                let late = Task { await shop.sync(.missed) }
                try? await Task.sleep(for: .seconds(0.05))
                syncs.updateEnds(name)
                let start = await shop.sync(.start)
                await syncs.finish(within: 5)
                shop.play("42 h")
                let missed = await late.value
                check([.synced, .syncing].contains(start) && missed == .failed && shop.isOpen && shop.there == "41 h", "\(store): a missed round after the next start: \(start), \(missed), \(shop.isOpen), \(shop.there)")
                shop.line(0.3)
                async let sent = shop.sync(.missed)
                try? await Task.sleep(for: .seconds(0.1))
                syncs.gameStarts(name)
                _ = await sent
                shop.line(0)
                check(shop.isOpen, "\(store): the game was started while one went up")
            }
            // Two updates, and the game was played between them, past Nightforge. The first one may bring a save along.
            if let shop = await shop(9) {
                await shop.sync(.start)
                shop.play("41 h")
                let end = await shop.sync(.end), one = await shop.update(["new.txt": "1"])
                shop.write("45 h", "Saves/a.sav")
                let two = await shop.update(["new.txt": "2"]), start = await shop.sync(.start), here = shop.here
                await syncs.finish(within: 5)
                check(end == .synced && [one, two] == [.updated, .updated] && here == "45 h" && [.synced, .syncing].contains(start) && shop.there == "45 h", "\(store): played between two updates: that is the player's: \(start), \(here), \(shop.there)")
                shop.play("46 h")
                await shop.sync(.end)
                _ = await shop.update()
                _ = await shop.update(["new.txt": "3"])
                let next = await shop.sync(.start)
                check(next == .synced && shop.here == "46 h" && shop.there == "46 h", "\(store): what the first of two brought still isn't: \(next), \(shop.here), \(shop.there)")
            }
            // The disk was full in the middle of a fetch, and the game played on what was there: that goes to Backups before the old one is put back.
            if let shop = await shop(10) {
                await shop.sync(.start)
                shop.play("41 h")
                await shop.sync(.end)
                shop.elsewhere("50 h, elsewhere")
                shop.cutOff("50 h, elsewhere")
                shop.play("42 h")
                shop.free.withLock { $0 = 90 << 20 }
                let full = await shop.sync(.start), stays = shop.here
                shop.free.withLock { $0 = 900 << 20 }
                shop.online.withLock { $0 = false }
                shop.deaf(true)
                let silent = await shop.sync(.start), back = shop.here, copied = shop.copies
                shop.online.withLock { $0 = true }
                shop.deaf(false)
                let start = await shop.sync(.start)
                check(full == .failed && stays == "42 h", "\(store): played on half a fetch, and no room for a copy of that: it stays: \(full), \(stays)")
                check(silent == .failed && back == "41 h" && copied.contains("42 h") && start == .synced && shop.here == "50 h, elsewhere", "\(store): with room it is in Backups first, also without a network: \(silent), \(back), \(copied), then \(start), \(shop.here)")
            }
            // The save folder is a link, or behind one.
            if let shop = await Shop(epic ? "Dorn8" : "98", epic: epic, noted: false, saves: "{InstallDir}\\Data") {
                await shop.link(to: Engine.supportDir.appendingPathComponent("Elsewhere \(store)", isDirectory: true))
                let first = await shop.sync(.start), came = shop.here
                shop.play("41 h")
                shop.deaf(true)
                let update = await shop.update(["Data/Saves/a.sav": "as it comes"]), brought = shop.here
                shop.deaf(false)
                let end = await shop.sync(.end), start = await shop.sync(.start)
                check(first == .synced && came == "40 h" && update == .updated && brought == "as it comes" && shop.copies.contains("41 h"), "\(store): saves behind a link in the game's folder are copied: \(first), \(came), \(update), \(shop.copies)")
                check(end == .conflict && start == .synced && shop.here == "40 h" && shop.there == "40 h", "\(store): and what the update puts there isn't taken for a save: \(end), \(start), \(shop.here), \(shop.there)")
            }
        }

        // GOG names another folder than the one noted, and nobody has synced since.
        if let shop = await Shop("990", epic: false) {
            await shop.sync(.start)
            shop.place.withLock { $0 = "Save" }
            shop.online.withLock { $0 = false }
            await shop.sync(.start)
            shop.play("the old folder")
            shop.write("41 h", "Save/a.sav")
            shop.online.withLock { $0 = true }
            shop.deaf(true)
            let update = await shop.update(["Save/a.sav": "as it comes"])
            check(update == .updated && shop.read("Save/a.sav") == "as it comes" && shop.copies.contains("41 h") && shop.copies.contains("the old folder"), "GOG: another folder than noted: \(update), \(shop.copies)")
        }
        // The Windows version's saves are noted, and the Mac version is in its folder now, with saves elsewhere in it. Nobody has synced since,
        // and no round is open that would before the update.
        if let shop = await Shop("993", epic: false) {
            await shop.sync(.start)
            shop.play("the Windows version's")
            await shop.sync(.end)
            shop.place.withLock { $0 = "Save" }
            await shop.becomesMac()
            shop.write("41 h", "Save/a.sav")
            let update = await shop.update(["Save/a.sav": "as it comes"])
            check(update == .updated && shop.read("Save/a.sav") == "as it comes" && shop.copies.contains("41 h") && shop.copies.contains("the Windows version's"), "GOG: the other version in the same folder: \(update), \(shop.copies)")
        }
        // GOG turns the question down, or doesn't answer it.
        for (id, noted) in [("991", true), ("992", false)] {
            guard let shop = await Shop(id, epic: false) else { return check(false, "the game \(id) is in the library") }
            if noted { await shop.sync(.start) }
            shop.play("41 h")
            var said: [StoreUpdate] = []
            for status in [500, 503, 408, 429, 404] {
                shop.status.withLock { $0 = status }
                said.append(await shop.update())
            }
            check(said == Array(repeating: .skipped(.offline), count: 4) + [.updated] && shop.copies.contains("41 h") == noted, "GOG: no answer, then 404 (\(noted ? "saves noted" : "nothing noted")): \(said), \(shop.copies)")
        }

        // Where a game is says nothing about its saves.
        func place(_ install: String, _ value: String) -> String? {
            let metadata = try? JSONSerialization.data(withJSONObject: ["metadata": ["customAttributes": ["CloudSaveFolder": ["value": value]]]])
            return EpicSaves.folder(fromMetadata: metadata ?? Data(), in: URL(fileURLWithPath: install, isDirectory: true), account: "geralt")?.path
        }
        check(place("/Games/100% {Juice}", "{InstallDir}/Saves/{EpicID}") == "/Games/100% {Juice}/Saves/geralt" && place("/Games/Juice", "{InstallDir}/%APPDATA%") == nil && place("/Games/Juice", "{InstallDir}/{Other}") == nil,
              "Epic: a % in the game's own path: \(place("/Games/100% {Juice}", "{InstallDir}/Saves/{EpicID}") ?? "–")")
    }
}
