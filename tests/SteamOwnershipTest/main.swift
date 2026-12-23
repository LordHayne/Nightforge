// Checks which Steam games count as owned – read from Steam's licence list, not from every package
// Steam happens to cache – and what's offered for the rest: tests/SteamOwnershipTest/run.sh
import Foundation

@main
struct SteamOwnershipTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    // MARK: Steam's files, written the way Steam writes them

    indirect enum KV {
        case object([(String, KV)])
        case string(String)
        case int(Int32)
    }

    static func le32(_ value: UInt32) -> [UInt8] { (0..<4).map { UInt8(value >> (8 * $0) & 0xFF) } }
    static func le64(_ value: UInt64) -> [UInt8] { (0..<8).map { UInt8(value >> (8 * UInt64($0)) & 0xFF) } }

    /// Binary KeyValues; with `table`, key names are indices into it (appinfo v29).
    static func encode(_ pairs: [(String, KV)], table: inout [String]?) -> [UInt8] {
        var out: [UInt8] = []
        for (key, value) in pairs {
            switch value {
            case .object: out.append(0)
            case .string: out.append(1)
            case .int: out.append(2)
            }
            if table != nil {
                if let index = table!.firstIndex(of: key) {
                    out += le32(UInt32(index))
                } else {
                    table!.append(key)
                    out += le32(UInt32(table!.count - 1))
                }
            } else {
                out += Array(key.utf8) + [0]
            }
            switch value {
            case .object(let children): out += encode(children, table: &table)
            case .string(let text): out += Array(text.utf8) + [0]
            case .int(let number): out += le32(UInt32(bitPattern: number))
            }
        }
        return out + [8]
    }

    /// One app's KeyValues in appinfo: a game or a demo (which names its game as "parent"), its folder and,
    /// for a game named "… Launches", one launch option starting "<name without spaces>.exe".
    static func appinfoKV(_ app: (id: Int, name: String, demoOf: Int?), table: inout [String]?) -> [UInt8] {
        var common: [(String, KV)] = [("name", .string(app.name)), ("type", .string(app.demoOf == nil ? "Game" : "Demo")),
                                      ("oslist", .string("windows"))]
        if let parent = app.demoOf { common.append(("parent", .string(String(parent)))) }
        var config: [(String, KV)] = [("installdir", .string(app.name))]
        if app.name.hasSuffix("Launches") {
            config.append(("launch", .object([("0", .object([("executable", .string(app.name.filter { $0 != " " } + ".exe")),
                                                              ("type", .string("default"))]))])))
        }
        return encode([("appinfo", .object([("common", .object(common)), ("config", .object(config))]))], table: &table)
    }

    /// appinfo.vdf v29: games and demos (a demo names its game as "parent").
    static func appinfo(_ apps: [(id: Int, name: String, demoOf: Int?)]) -> Data {
        var table: [String]? = []
        var body: [UInt8] = []
        for app in apps {
            let kv = appinfoKV(app, table: &table)
            let header = [UInt8](repeating: 0, count: 60)
            body += le32(UInt32(app.id)) + le32(UInt32(header.count + kv.count)) + header + kv
        }
        body += le32(0)
        var strings = le32(UInt32(table!.count))
        for key in table! { strings += Array(key.utf8) + [0] }
        return Data(le32(0x0756_4429) + le32(1) + le64(UInt64(16 + body.count)) + body + strings)
    }

    /// appinfo v30, as the Windows client writes it since 17.12.2026: one of its 256 shards
    /// (appcache/appinfo/appinfo_00.vdf … _ff.vdf). A header with sizes and two CRC32s, an index entry per
    /// app (ID, place and size of its record, the rest as SteamDB's SteamAppInfo lists it; for the apps in
    /// `wide` with additional content and countries, which make the entry longer than 80 bytes), the
    /// shard's own key names, then each record: the SHA-1 of its KeyValues (zeros: Nightforge doesn't
    /// weigh it) and the KeyValues.
    static func appinfoShard(_ number: Int, _ apps: [(id: Int, name: String, demoOf: Int?)], wide: Set<Int> = []) -> Data {
        var table: [String]? = []
        var index: [UInt8] = []
        var data: [UInt8] = []
        for app in apps {
            let record = [UInt8](repeating: 0, count: 20) + appinfoKV(app, table: &table)
            let additional: [UInt32] = wide.contains(app.id) ? [UInt32(app.id) + 1, UInt32(app.id) + 2] : []
            index += le32(UInt32(app.id)) + le32(UInt32(data.count)) + le32(UInt32(record.count))
                + le32(64) + le32(0) + le32(0) + le64(0) + [0]          // summary size, change, last change, token, prerelease
                + [UInt8](repeating: 0, count: 20) + le32(1) + le32(0) + [0]  // SHA-1, type, parent, flags
                + le32(UInt32(additional.count)) + additional.flatMap(le32)
                + le32(4) + le32(0) + le32(4) + [0] + Array((wide.contains(app.id) ? "de,at" : "").utf8) + [0]
            data += record
        }
        let strings: [UInt8] = table!.flatMap { Array($0.utf8) + [0] }
        var header = le32(0x0756_442A) + le32(1) + le32(UInt32(number)) + le32(256) + le32(UInt32(apps.count))
            + le32(UInt32(index.count)) + le32(UInt32(table!.count)) + le32(UInt32(strings.count)) + le32(UInt32(data.count))
            + le32(SteamCatalog.crc32(index + strings))
        header += le32(SteamCatalog.crc32(header))
        return Data(header + index + strings + data)
    }

    /// packageinfo.vdf with the given packages and their apps.
    static func packageinfo(_ packages: [Int: [Int]]) -> Data {
        var out = le32(0x0656_5528) + le32(1)
        for (packageID, appIDs) in packages.sorted(by: { $0.key < $1.key }) {
            var none: [String]?
            let apps = appIDs.enumerated().map { (String($0.offset), KV.int(Int32($0.element))) }
            let kv = encode([(String(packageID), .object([("packageid", .int(Int32(packageID))), ("appids", .object(apps))]))], table: &none)
            out += le32(UInt32(packageID)) + [UInt8](repeating: 0, count: 20 + 4 + 8) + kv
        }
        return Data(out + le32(0xFFFF_FFFF))
    }

    static func varint(_ value: UInt64) -> [UInt8] {
        var value = value
        var out: [UInt8] = []
        repeat {
            out.append(UInt8(value & 0x7F) | (value > 0x7F ? 0x80 : 0))
            value >>= 7
        } while value > 0
        return out
    }

    /// licensecache as Steam keeps it: CMsgClientLicenseList (eresult 1, one License per entry with
    /// package_id, time_created, flags, purchase country, owner), its CRC32, all scrambled.
    static func licensecache(_ licenses: [(package: Int, flags: Int)], accountID: UInt32) -> [UInt8] {
        var list = [0x08] + varint(1)
        for license in licenses {
            let body = [0x08] + varint(UInt64(license.package)) + [0x15] + le32(1_700_000_000)
                + [0x38] + varint(UInt64(license.flags)) + [0x42, 2] + Array("AT".utf8) + [0x60] + varint(UInt64(accountID))
            list += [0x12] + varint(UInt64(body.count)) + body
        }
        return SteamCatalog.licenseCipher(list + le32(SteamCatalog.crc32(list)), accountID: accountID)
    }

    static func main() {
        let fm = FileManager.default

        // MARK: Steam's scrambling and checksum
        // Known answers from a reference implementation that unscrambles a real licensecache (its CRC matched).
        check(Array(SteamCatalog.licenseCipher([UInt8](repeating: 0, count: 16), accountID: 12_345_678))
              == [121, 50, 94, 44, 79, 108, 106, 66, 84, 58, 94, 61, 102, 94, 67, 68],
              "Valve's random stream seeded with the account ID")
        check(SteamCatalog.licenseCipher([UInt8](repeating: 0, count: 8), accountID: 4_000_000_000) == [77, 109, 72, 100, 116, 96, 76, 83],
              "account IDs above 2^31 seed as Steam's signed int does")
        check(SteamCatalog.crc32(Array("123456789".utf8)) == 0xCBF4_3926, "CRC32 as zlib computes it")

        // MARK: Reading a licence list
        let account: UInt32 = 87_654_321
        let sample = licensecache([(10, 0), (20, 8), (30, 512), (40, 32), (50, 8), (50, 0), (60, 1024 | 512)], accountID: account)
        let read = SteamCatalog.licenses(sample, accountID: account)
        check(read == [10: 0, 20: 8, 30: 512, 40: 32, 50: 0, 60: 1536],
              "packages and flags, a package's good licence beats its expired one: \(String(describing: read))")
        check(SteamCatalog.licenses(sample, accountID: account + 1) == nil, "another account's key doesn't check out")
        var damaged = sample
        damaged[9] ^= 0x01
        check(SteamCatalog.licenses(damaged, accountID: account) == nil, "a damaged file doesn't check out")
        check(SteamCatalog.licenses([1, 2, 3], accountID: account) == nil, "too short")
        check(SteamCatalog.licenses(licensecache([], accountID: account), accountID: account) == [:], "an empty list is a list")

        // MARK: A Steam folder
        let steam = fm.temporaryDirectory.appendingPathComponent("sot-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: steam.appendingPathComponent("appcache"), withIntermediateDirectories: true)
        let apps: [(id: Int, name: String, demoOf: Int?)] = [
            (1001, "Bought", nil), (1002, "Free Weekend Over", nil), (1003, "Store Page Opened", nil),
            (1004, "Has A Demo", nil), (1005, "Has A Demo Demo", 1004), (1006, "Demo Not Added", nil),
            (1007, "Demo Not Added Demo", 1006), (1008, "Refunded", nil), (1009, "Old Demo", 1010),
            (1011, "Bought Too", nil), (1012, "Bought Too Demo", 1011),
        ]
        try? appinfo(apps).write(to: steam.appendingPathComponent("appcache/appinfo.vdf"))
        // Steam caches packages it holds no licence for, too (98, 99): that alone isn't owning.
        try? packageinfo([10: [1001], 20: [1002], 99: [1003], 98: [1004], 60: [1005], 40: [1008], 70: [1009],
                          80: [1011, 1012]]).write(to: steam.appendingPathComponent("appcache/packageinfo.vdf"))

        func ids(_ list: [CatalogApp]) -> [Int] { list.map(\.appID).sorted() }

        // No licence list (an old Steam, never signed in): every cached package counts, as before.
        check(ids(SteamCatalog.ownedGames(steamRoot: steam)) == [1001, 1002, 1003, 1004, 1008, 1011],
              "without a licence list: \(ids(SteamCatalog.ownedGames(steamRoot: steam)))")
        check(SteamCatalog.unownedGames(steamRoot: steam).isEmpty && SteamCatalog.owns(1001, steamRoot: steam) == nil,
              "without a licence list nothing is known not to be owned")

        let config = steam.appendingPathComponent("userdata/\(account)/config", isDirectory: true)
        try? fm.createDirectory(at: config, withIntermediateDirectories: true)
        try? Data(licensecache([(10, 512), (20, 520), (40, 32), (60, 0), (70, 0), (80, 0)], accountID: account))
            .write(to: config.appendingPathComponent("licensecache"))
        // Rewritten within the same second as the catalog read above, which the cache keys on.
        try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(5)],
                              ofItemAtPath: config.appendingPathComponent("licensecache").path)

        let owned = SteamCatalog.ownedGames(steamRoot: steam)
        check(ids(owned) == [1001, 1011], "only licensed games, no demos among them: \(ids(owned))")
        let unowned = Dictionary(SteamCatalog.unownedGames(steamRoot: steam).map { ($0.appID, $0) }, uniquingKeysWith: { a, _ in a })
        check(Set(unowned.keys) == [1002, 1003, 1005, 1008], "known but not owned: \(unowned.keys.sorted())")
        check(unowned[1002]?.owned == false && unowned[1002]?.demoOf == nil, "an expired free weekend is a store entry")
        check(unowned[1003]?.owned == false, "a store page Steam cached is a store entry")
        check(unowned[1008]?.owned == false, "a refunded game is a store entry")
        check(unowned[1005]?.demoOf == 1004 && unowned[1005]?.owned == true && unowned[1005]?.name == "Has A Demo Demo",
              "a game with a demo is offered as its demo, licence already there: \(String(describing: unowned[1005]))")
        check(unowned[1004] == nil && unowned[1009] == nil && unowned[1012] == nil,
              "no entry for the game itself, an old demo of a game Steam doesn't cache, or a demo of an owned game")
        check(SteamCatalog.owns(1001, steamRoot: steam) == true && SteamCatalog.owns(1002, steamRoot: steam) == false
              && SteamCatalog.owns(1005, steamRoot: steam) == true && SteamCatalog.owns(1003, steamRoot: steam) == false,
              "owns(): licensed apps, demos included")

        // A demo whose free licence the account doesn't have yet.
        try? packageinfo([10: [1001], 97: [1006]]).write(to: steam.appendingPathComponent("appcache/packageinfo.vdf"))
        try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(10)],
                              ofItemAtPath: steam.appendingPathComponent("appcache/packageinfo.vdf").path)
        let needsLicense = SteamCatalog.unownedGames(steamRoot: steam).first { $0.appID == 1007 }
        check(needsLicense?.demoOf == 1006 && needsLicense?.owned == false, "a demo still needing its free licence: \(String(describing: needsLicense))")

        // Two accounts on one Steam: the one that signed in last counts.
        let other: UInt32 = 11_111_111
        let otherConfig = steam.appendingPathComponent("userdata/\(other)/config", isDirectory: true)
        try? fm.createDirectory(at: otherConfig, withIntermediateDirectories: true)
        try? Data(licensecache([(97, 0)], accountID: other)).write(to: otherConfig.appendingPathComponent("licensecache"))
        try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(20)],
                              ofItemAtPath: otherConfig.appendingPathComponent("licensecache").path)
        check(ids(SteamCatalog.ownedGames(steamRoot: steam)) == [1006], "the newest licence list: \(ids(SteamCatalog.ownedGames(steamRoot: steam)))")

        // A licence list that doesn't check out: back to every cached package.
        try? Data([1, 2, 3, 4, 5, 6, 7, 8]).write(to: otherConfig.appendingPathComponent("licensecache"))
        try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(30)],
                              ofItemAtPath: otherConfig.appendingPathComponent("licensecache").path)
        check(ids(SteamCatalog.ownedGames(steamRoot: steam)) == [1001, 1006] && SteamCatalog.owns(1001, steamRoot: steam) == nil,
              "an unreadable licence list falls back: \(ids(SteamCatalog.ownedGames(steamRoot: steam)))")

        // MARK: Bought while Steam for Mac was the one signed in
        // One sign-in per account: the Windows Steam is signed out then and doesn't hear of it (23.12.2026).
        func steamFolder(_ name: String, _ licences: [(package: Int, flags: Int)], account: UInt32, age: TimeInterval,
                         packages: [Int: [Int]], apps: [(id: Int, name: String, demoOf: Int?)]) -> URL {
            let root = steam.appendingPathComponent(name, isDirectory: true)
            let config = root.appendingPathComponent("userdata/\(account)/config", isDirectory: true)
            try? fm.createDirectory(at: root.appendingPathComponent("appcache"), withIntermediateDirectories: true)
            try? fm.createDirectory(at: config, withIntermediateDirectories: true)
            try? appinfo(apps).write(to: root.appendingPathComponent("appcache/appinfo.vdf"))
            try? packageinfo(packages).write(to: root.appendingPathComponent("appcache/packageinfo.vdf"))
            let list = config.appendingPathComponent("licensecache")
            try? Data(licensecache(licences, accountID: account)).write(to: list)
            try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(-age)], ofItemAtPath: list.path)
            return root
        }
        let windowsApps = apps, macApps = apps + [(id: 1020, name: "Just Bought", demoOf: nil)]
        let windowsSteam = steamFolder("two-windows", [(10, 0)], account: account, age: 1_000,
                                       packages: [10: [1001], 99: [1003], 98: [1004], 60: [1005]], apps: windowsApps)
        let bought: [(package: Int, flags: Int)] = [(10, 0), (99, 0), (98, 0), (90, 0), (40, 32)]
        let macPackages = [10: [1001], 99: [1003], 98: [1004], 90: [1020], 40: [1008]]
        let macSteam = steamFolder("two-mac", bought, account: account, age: 10, packages: macPackages, apps: macApps)
        let both = SteamCatalog.library(steamRoot: windowsSteam, beside: macSteam)
        check(ids(both.filter { $0.owned && $0.demoOf == nil }) == [1001, 1003, 1004, 1020],
              "what either Steam knows to be bought is owned: \(ids(both.filter { $0.owned && $0.demoOf == nil }))")
        check(ids(both) == Array(Set(ids(both))).sorted(), "each game once: \(ids(both))")
        check(!both.contains { $0.appID == 1005 }, "the demo of a game bought since goes")
        check(!both.contains { $0.appID == 1008 }, "a game given back isn't bought")
        check(both.first { $0.appID == 1020 }?.name == "Just Bought", "with its name, which only Steam for Mac's catalog has")
        check(SteamCatalog.owns(1020, steamRoot: windowsSteam) == false && SteamCatalog.owns(1020, steamRoot: windowsSteam, beside: macSteam) == true
              && SteamCatalog.owns(1008, steamRoot: windowsSteam, beside: macSteam) == false,
              "its download isn't taken for one Steam refuses")
        let alone = ids(SteamCatalog.library(steamRoot: windowsSteam, beside: windowsSteam))
        check(alone == ids(SteamCatalog.ownedGames(steamRoot: windowsSteam) + SteamCatalog.unownedGames(steamRoot: windowsSteam)),
              "with one Steam all is as before: \(alone)")
        let someoneElse = steamFolder("two-other", bought, account: other, age: 10, packages: macPackages, apps: macApps)
        check(ids(SteamCatalog.library(steamRoot: windowsSteam, beside: someoneElse)) == alone, "another account's purchases stay its own")
        let older = steamFolder("two-older", bought, account: account, age: 5_000, packages: macPackages, apps: macApps)
        check(ids(SteamCatalog.library(steamRoot: windowsSteam, beside: older)) == alone, "an older list says nothing new")
        let none = steam.appendingPathComponent("two-none", isDirectory: true)
        check(ids(SteamCatalog.library(steamRoot: windowsSteam, beside: none)) == alone, "without Steam for Mac all is as before")
        check(SteamCatalog.owns(1001, steamRoot: none, beside: macSteam) == nil, "no list of its own: nothing is known, as before")

        // The date PurchaseWatch looks at moves with each file a purchase changes, of either Steam.
        let roots = [windowsSteam, macSteam]
        for (index, file) in ["two-mac/userdata/\(account)/config/licensecache", "two-mac/appcache/packageinfo.vdf", "two-mac/appcache/appinfo.vdf",
                              "two-windows/userdata/\(account)/config/licensecache"].enumerated() {
            let before = SteamCatalog.lastChange(steamRoots: roots)
            try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(TimeInterval(100 * (index + 1)))],
                                  ofItemAtPath: steam.appendingPathComponent(file).path)
            check(SteamCatalog.lastChange(steamRoots: roots) > before, "a new \(file) is seen")
        }
        check(SteamCatalog.lastChange(steamRoots: [none]) == .distantPast, "no Steam, no change")

        // MARK: The library Nightforge's own Steam shows
        let prefix = steam.appendingPathComponent("prefix", isDirectory: true)
        let root = prefix.appendingPathComponent("drive_c/Program Files (x86)/Steam", isDirectory: true)
        let steamapps = root.appendingPathComponent("steamapps", isDirectory: true)
        try? fm.createDirectory(at: root.appendingPathComponent("appcache"), withIntermediateDirectories: true)
        try? fm.createDirectory(at: steamapps, withIntermediateDirectories: true)
        try? fm.createDirectory(at: root.appendingPathComponent("userdata/\(account)/config"), withIntermediateDirectories: true)
        try? Data().write(to: root.appendingPathComponent("steam.exe"))
        try? appinfo(apps).write(to: root.appendingPathComponent("appcache/appinfo.vdf"))
        try? packageinfo([10: [1001], 20: [1002], 98: [1004], 60: [1005], 97: [1006], 96: [1007]])
            .write(to: root.appendingPathComponent("appcache/packageinfo.vdf"))
        try? Data(licensecache([(10, 0), (20, 8), (60, 0)], accountID: account))
            .write(to: root.appendingPathComponent("userdata/\(account)/config/licensecache"))
        // The demo of 1006 is installed (Steam added its licence a moment ago; its list isn't rewritten yet).
        try? """
        "AppState"
        {
        \t"appid"\t\t"1007"
        \t"name"\t\t"Demo Not Added Demo"
        \t"StateFlags"\t\t"4"
        \t"installdir"\t\t"Demo Not Added Demo"
        \t"SizeOnDisk"\t\t"1000"
        }
        """.write(to: steamapps.appendingPathComponent("appmanifest_1007.acf"), atomically: true, encoding: .utf8)
        let library = Dictionary(LibraryScanner.scan(bottle: Bottle(name: "Test", url: prefix, isBuiltIn: true)).map { ($0.appID, $0) },
                                 uniquingKeysWith: { a, _ in a })
        check(Set(library.keys) == [1001, 1002, 1005, 1007], "library entries: \(library.keys.sorted())")
        check(library[1001]?.install == .notInstalled && library[1001]?.inLibrary == true, "an owned game to download")
        check(library[1002]?.install == .inStore && library[1002]?.inLibrary == false, "a free weekend that ended: from the store")
        check(library[1005]?.install == .notInstalled && library[1005]?.demoOf == 1004 && library[1005]?.demoNeedsLicense == false
              && library[1005]?.inLibrary == false && library[1005]?.installDirName == "Has A Demo Demo",
              "the demo instead of the game, ready to download: \(String(describing: library[1005]))")
        check(library[1007]?.isInstalled == true && library[1007]?.demoOf == 1006,
              "an installed demo is still a demo: \(String(describing: library[1007]?.demoOf))")

        // MARK: Steam's catalog in shards (v30, the Windows client since 17.12.2026)
        // The library showed only the installed games for three days: appinfo.vdf was gone, the shards unread (20.12.).
        let shardPrefix = steam.appendingPathComponent("sharded", isDirectory: true)
        let shardRoot = shardPrefix.appendingPathComponent("drive_c/Program Files (x86)/Steam", isDirectory: true)
        let shards = shardRoot.appendingPathComponent("appcache/appinfo", isDirectory: true)
        try? fm.createDirectory(at: shards, withIntermediateDirectories: true)
        try? fm.createDirectory(at: shardRoot.appendingPathComponent("steamapps"), withIntermediateDirectories: true)
        try? fm.createDirectory(at: shardRoot.appendingPathComponent("userdata/\(account)/config"), withIntermediateDirectories: true)
        try? Data().write(to: shardRoot.appendingPathComponent("steam.exe"))
        let shard = { (number: Int) in shards.appendingPathComponent(String(format: "appinfo_%02x.vdf", number)) }
        try? appinfoShard(0x00, [(1001, "Bought", nil), (1004, "Has A Demo", nil), (1005, "Has A Demo Demo", 1004),
                                 (1011, "Bought Too Launches", nil)], wide: [1004]).write(to: shard(0x00))
        try? appinfoShard(0x01, []).write(to: shard(0x01))  // as many are: Steam spreads few apps over 256
        try? packageinfo([10: [1001], 98: [1004], 60: [1005], 80: [1011], 90: [1013]])
            .write(to: shardRoot.appendingPathComponent("appcache/packageinfo.vdf"))
        try? Data(licensecache([(10, 0), (60, 0), (80, 0), (90, 0)], accountID: account))
            .write(to: shardRoot.appendingPathComponent("userdata/\(account)/config/licensecache"))
        let shardOwned = { ids(SteamCatalog.ownedGames(steamRoot: shardRoot)) }

        check(SteamCatalog.hasAppInfo(steamRoot: shardRoot) && !SteamCatalog.hasAppInfo(steamRoot: steam.appendingPathComponent("none")),
              "shards are a catalog, nothing isn't")
        check(shardOwned() == [1001, 1011], "owned games from the shards, past an index entry longer than 80 bytes: \(shardOwned())")
        check(SteamCatalog.unownedGames(steamRoot: shardRoot).map(\.appID) == [1005], "a demo from them too")
        check(SteamCatalog.launchExecutable(appID: 1011, steamRoot: shardRoot) == "BoughtTooLaunches.exe",
              "a game's launch option from its shard: \(String(describing: SteamCatalog.launchExecutable(appID: 1011, steamRoot: shardRoot)))")
        let shardLibrary = Dictionary(LibraryScanner.scan(bottle: Bottle(name: "Test", url: shardPrefix, isBuiltIn: true)).map { ($0.appID, $0) },
                                      uniquingKeysWith: { a, _ in a })
        check(shardLibrary[1001]?.install == .notInstalled && shardLibrary[1011]?.install == .notInstalled,
              "Nightforge's own Steam shows its games to download again: \(shardLibrary.keys.sorted())")

        // Steam writes a shard anew: the cache goes by the shards' dates, not only by appinfo.vdf's.
        try? appinfoShard(0x01, [(1013, "Bought Later", nil)]).write(to: shard(0x01))
        try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(5)], ofItemAtPath: shard(0x01).path)
        check(shardOwned() == [1001, 1011, 1013], "a shard written anew is read anew: \(shardOwned())")

        // A shard caught mid-write and one of a version to come fall away alone, each said once in the log.
        var torn = [UInt8](appinfoShard(0x02, [(1002, "Free Weekend Over", nil)]))
        torn[44] ^= 0x01
        try? Data(torn).write(to: shard(0x02))
        var future = [UInt8](appinfoShard(0x03, [(1003, "Store Page Opened", nil)]))
        future[0] = 0x2B
        try? Data(future).write(to: shard(0x03))
        try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(10)], ofItemAtPath: shard(0x03).path)
        check(shardOwned() == [1001, 1011, 1013], "the other shards still count: \(shardOwned())")
        check(SteamCatalog.noted.contains { $0.contains("appinfo_02.vdf can't be read") }
              && SteamCatalog.noted.contains { $0.contains("0x0756442B, 1 of 4 files") && $0.contains("the Windows Steam") },
              "both said in the log: \(SteamCatalog.noted.sorted())")
        check(!SteamCatalog.noted.contains { $0.contains("/") }, "no path in those lines, they go into problem reports")

        // An appinfo.vdf left behind: the form Steam wrote last counts.
        try? appinfo([(1001, "Bought", nil)]).write(to: shardRoot.appendingPathComponent("appcache/appinfo.vdf"))
        try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(-3600)],
                              ofItemAtPath: shardRoot.appendingPathComponent("appcache/appinfo.vdf").path)
        check(shardOwned() == [1001, 1011, 1013], "an older appinfo.vdf beside the shards is left: \(shardOwned())")
        try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(60)],
                              ofItemAtPath: shardRoot.appendingPathComponent("appcache/appinfo.vdf").path)
        check(shardOwned() == [1001], "a newer one is read: \(shardOwned())")

        // MARK: A download Steam won't fetch
        typealias Scanner = LibraryScanner
        check(!Scanner.downloadRefused(lastOwner: nil, unchangedFor: 30, owned: false, signedIn: true, otherDownloadRunning: false),
              "a fresh request gets a minute (a demo's licence may be on its way)")
        check(Scanner.downloadRefused(lastOwner: nil, unchangedFor: 90, owned: false, signedIn: false, otherDownloadRunning: true),
              "the licence list says not owned: refused, whatever Steam is doing")
        check(!Scanner.downloadRefused(lastOwner: "0", unchangedFor: 900, owned: true, signedIn: true, otherDownloadRunning: false),
              "owned: never refused")
        check(!Scanner.downloadRefused(lastOwner: "76561197960265729", unchangedFor: 900, owned: false, signedIn: true, otherDownloadRunning: false),
              "an owner Steam wrote in (a shared library, say) beats the list")
        check(Scanner.downloadRefused(lastOwner: "0", unchangedFor: 90, owned: nil, signedIn: true, otherDownloadRunning: false),
              "no licence list: Steam signed in, wrote no owner and does nothing else")
        check(!Scanner.downloadRefused(lastOwner: "0", unchangedFor: 900, owned: nil, signedIn: false, otherDownloadRunning: false),
              "no licence list and Steam signed out: it may not have looked yet")
        check(!Scanner.downloadRefused(lastOwner: "0", unchangedFor: 900, owned: nil, signedIn: true, otherDownloadRunning: true),
              "no licence list and another download running: it may be queued")
        check(!Scanner.downloadRefused(lastOwner: nil, unchangedFor: 900, owned: nil, signedIn: true, otherDownloadRunning: false),
              "no licence list and Steam hasn't touched the request: wait")

        func request(_ appID: Int, _ name: String, lastOwner: String?, age: TimeInterval) {
            let file = steamapps.appendingPathComponent("appmanifest_\(appID).acf")
            try? """
            "AppState"
            {
            \t"appid"\t\t"\(appID)"
            \t"name"\t\t"\(name)"
            \t"StateFlags"\t\t"1026"
            \t"installdir"\t\t"\(name)"
            \t"buildid"\t\t"0"\(lastOwner.map { "\n\t\"LastOwner\"\t\t\"\($0)\"" } ?? "")
            }
            """.write(to: file, atomically: true, encoding: .utf8)
            try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(-age)], ofItemAtPath: file.path)
        }
        request(1004, "Has A Demo", lastOwner: "0", age: 600)     // The Last Caretaker on 27.10.
        request(1002, "Free Weekend Over", lastOwner: nil, age: 5)  // just asked for
        request(1001, "Bought", lastOwner: nil, age: 600)           // Steam hasn't started since
        let requests = Dictionary(LibraryScanner.scan(bottle: Bottle(name: "Test", url: prefix, isBuiltIn: true)).map { ($0.appID, $0) },
                                  uniquingKeysWith: { a, _ in a })
        check(requests[1004]?.downloadRefused == true && requests[1004]?.install == .inStore,
              "a request for a game the account doesn't own ends as a store entry: \(String(describing: requests[1004]?.install))")
        check(requests[1005]?.demoOf == 1004, "its demo is still offered beside it")
        check(requests[1002]?.downloadRefused == false && requests[1002]?.install == .downloading(nil), "a fresh request waits")
        check(requests[1001]?.downloadRefused == false && requests[1001]?.install == .downloading(nil), "an owned game's request waits for Steam")

        // tests/SteamOwnershipTest/run.sh <Steam folder>: what a real Steam's licence list says.
        if CommandLine.arguments.count > 1 {
            let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
            let real = SteamCatalog.ownedGames(steamRoot: root)
            print("  \(real.count) owned games, licence list \(SteamCatalog.owns(7, steamRoot: root) == nil ? "unreadable" : "read")")
            for app in SteamCatalog.unownedGames(steamRoot: root) {
                print("  not owned: \(app.appID) \(app.name)\(app.demoOf.map { " – demo of \($0)\(app.owned ? "" : ", free licence missing")" } ?? "")")
            }
        }

        try? fm.removeItem(at: steam)
        print(failures == 0 ? "✓ all checks passed" : "\(failures) checks failed")
        exit(failures == 0 ? 0 : 1)
    }
}
