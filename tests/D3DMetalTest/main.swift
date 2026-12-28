// Checks where Apple's D3DMetal comes from: the answer on file, a copy from before the question, the
// import from Apple's toolkit, the wait for the download: tests/D3DMetalTest/run.sh
import CryptoKit
import Foundation

@main
struct D3DMetalTest {
    static var failures = 0
    static let fm = FileManager.default

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    typealias Supply = D3DMetalSupply

    static func main() async {
        // Settings into the test's folder: .standard is a domain named after the program in ~/Library/Preferences,
        // whatever HOME says, and each run left d3dmetal-test.plist or drive-takeover-test.plist there (23.11.2026).
        TestDefaults.useWorkFolder()
        guard fm.homeDirectoryForCurrentUser.path.contains("/home") else {
            print("✗ runs only in its own home (tests/D3DMetalTest/run.sh)")
            exit(1)
        }
        let work = fm.temporaryDirectory.appendingPathComponent("d3dmetal-test-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }

        answer(work)
        current(work)
        folders(work)
        imports(work)
        windowsFiles(work)
        diskImages(work)
        await downloads(work)
        games()
        build()
        versions(work)
        licence(work)
        engineFiles(work)
        unrealWarning(work)
        beside(work)
        wayBack(work)
        perGame()

        print(failures == 0 ? "✓ D3DMetal" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: Fixtures

    static func write(_ text: String, to url: URL) {
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: url)
    }

    /// Apple's toolkit as it lies on its disk image: redist/lib with the framework, libd3dshared.dylib and the
    /// Windows front ends, the notices beside redist/. Not signed by anyone – the checks take a stand-in.
    @discardableResult
    static func toolkit(at root: URL, version: String = "3.0", notices: Bool = true, marker: String = "a") -> URL {
        let lib = root.appendingPathComponent("redist/lib", isDirectory: true)
        write("dylib \(marker)", to: lib.appendingPathComponent("external/libd3dshared.dylib"))
        let info: NSDictionary = ["CFBundleShortVersionString": version]
        let plist = lib.appendingPathComponent("external/D3DMetal.framework/Versions/A/Resources/Info.plist")
        try? fm.createDirectory(at: plist.deletingLastPathComponent(), withIntermediateDirectories: true)
        info.write(to: plist, atomically: true)
        write("framework \(marker)", to: lib.appendingPathComponent("external/D3DMetal.framework/Versions/A/D3DMetal"))
        for dll in frontEnds {
            write(frontEnd(dll, marker), to: lib.appendingPathComponent("wine/x86_64-windows/\(dll)"))
        }
        let unix = lib.appendingPathComponent("wine/x86_64-unix", isDirectory: true)
        try? fm.createDirectory(at: unix, withIntermediateDirectories: true)
        try? fm.createSymbolicLink(atPath: unix.appendingPathComponent("d3d12.so").path,
                                   withDestinationPath: "../../external/libd3dshared.dylib")
        if notices {
            write("licence", to: root.appendingPathComponent("License.rtf"))
            write("thanks", to: root.appendingPathComponent("Acknowledgements.rtf"))
        }
        return lib
    }

    static let frontEnds = ["d3d12.dll", "d3d11.dll", "dxgi.dll"]
    static func frontEnd(_ dll: String, _ marker: String) -> String { "front end \(dll) \(marker)" }

    /// Nightforge's list of Windows files as it would be for the stand-in toolkits: their front ends, by version.
    static func known(_ marker: String = "a") -> [String: [String: String]] {
        let files = Dictionary(uniqueKeysWithValues: frontEnds.map { dll in
            (dll, SHA256.hash(data: Data(frontEnd(dll, marker).utf8)).map { String(format: "%02x", $0) }.joined())
        })
        return ["3.0": files, "4.0b3": files, "4.0": files]
    }

    static func manifest(d3dmetal version: String?) -> ComponentManifest? {
        let entry = version.map { """
            {"id": "d3dmetal", "kind": "graphics", "version": "\($0)", "url": "https://example.test/d3dmetal/nightforge-d3dmetal-\($0).tar.gz",
             "sha256": "\(String(repeating: "ab", count: 32))", "size": 1000, "license": "Apple", "source": "https://example.test"}
            """ } ?? ""
        let engine = """
            {"id": "winecx", "kind": "engine", "version": "4.7.3", "url": "https://example.test/winecx/Libraries.tar.gz",
             "sha256": "\(String(repeating: "cd", count: 32))", "size": 1000, "license": "LGPL", "source": "https://example.test"}
            """
        let json = #"{"schemaVersion": 1, "generated": "2026-11-01", "components": [\#(engine)\#(entry.isEmpty ? "" : ", " + entry)]}"#
        return try? JSONDecoder().decode(ComponentManifest.self, from: Data(json.utf8))
    }

    static func fresh(_ work: URL, _ name: String) -> URL {
        let dir = work.appendingPathComponent(name, isDirectory: true)
        try? fm.removeItem(at: dir)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // MARK: The answer

    static func answer(_ work: URL) {
        let folder = fresh(work, "answer")
        check(Supply.choice(in: folder) == nil, "nothing on file, no answer")
        let choice = Supply.Choice(source: .apple, version: "3.0", accepted: Date(timeIntervalSince1970: 1_800_000_000))
        Supply.save(choice, in: folder)
        check(Supply.choice(in: folder) == choice, "the answer comes back as it was saved")
        Supply.forget(in: folder)
        check(Supply.choice(in: folder) == nil, "taken back")
        write("not json", to: folder.appendingPathComponent("choice.json"))
        check(Supply.choice(in: folder) == nil, "a damaged file is no answer")
    }

    // MARK: What the engine gets

    static func current(_ work: URL) {
        let components = fresh(work, "components")
        let folder = fresh(work, "current")
        let list = manifest(d3dmetal: "3.0")
        check(list?.component("d3dmetal")?.version == "3.0", "the test list holds D3DMetal 3.0")

        check(Supply.current(manifest: list, componentsRoot: components, folder: folder) == nil
              && Supply.choice(in: folder) == nil, "never asked, nothing from before: no D3DMetal, and nothing recorded")

        // A copy an earlier Nightforge downloaded (no question was asked): it stays in use, and counts as answered.
        let old = components.appendingPathComponent("d3dmetal/4.0b3", isDirectory: true)
        // The package keeps lib/ directly under its folder (scripts/package-d3dmetal.sh): external/ and wine/ in it.
        let packed = old.appendingPathComponent("nightforge-d3dmetal-4.0b3/lib", isDirectory: true)
        try? fm.createDirectory(at: packed.deletingLastPathComponent(), withIntermediateDirectories: true)
        let laidOut = fresh(work, "laid-out")
        toolkit(at: laidOut, version: "4.0b3")
        try? fm.moveItem(at: laidOut.appendingPathComponent("redist/lib"), to: packed)
        check(Supply.earlierInstall(in: components) == nil, "a download without its marker isn't one")
        write("hash", to: old.appendingPathComponent(".sha256"))
        check(Supply.earlierInstall(in: components) == "4.0b3", "a finished download from before is found")
        let kept = Supply.current(manifest: list, componentsRoot: components, folder: folder)
        // A beta is never every game's (0.4): the list's finished one takes its place, the copy stays for nothing else.
        check(kept?.version == "3.0" && kept?.origin == .download(list!.component("d3dmetal")!),
              "a beta from before gives way to the list's finished one: \(String(describing: kept))")
        check(Supply.choice(in: folder)?.source == .nightforge && Supply.choice(in: folder)?.version == "4.0b3",
              "and it is on file as answered, at that version")
        check(Supply.current(manifest: nil, componentsRoot: components, folder: folder)?.origin == .kept(old),
              "without the list it stays in use")
        check(Supply.current(manifest: manifest(d3dmetal: "4.0b3"), componentsRoot: components, folder: folder)?.origin == .kept(old),
              "and with a list that has nothing finished either")

        // The copy is gone: the download the player agreed to is the list's.
        try? fm.removeItem(at: old)
        let again = Supply.current(manifest: list, componentsRoot: components, folder: folder)
        check(again?.version == "3.0" && again?.origin == .download(list!.component("d3dmetal")!), "a vanished copy: the list's D3DMetal")
        check(Supply.current(manifest: manifest(d3dmetal: nil), componentsRoot: components, folder: folder) == nil
              && Supply.current(manifest: nil, componentsRoot: components, folder: folder) == nil, "nothing on offer, nothing to give")
        check(Supply.canDownload(list) && !Supply.canDownload(manifest(d3dmetal: nil)) && !Supply.canDownload(nil),
              "Nightforge's download is on offer only while the list has one")

        // Nightforge's download, chosen.
        let chosen = fresh(work, "chosen")
        Supply.save(.init(source: .nightforge, version: nil, accepted: Date()), in: chosen)
        check(Supply.current(manifest: list, componentsRoot: fresh(work, "empty-components"), folder: chosen)?.version == "3.0",
              "chosen: the list's version")

        // Apple's, imported.
        let apple = fresh(work, "apple")
        Supply.save(.init(source: .apple, version: "3.0", accepted: Date()), in: apple)
        check(Supply.current(manifest: list, componentsRoot: components, folder: apple) == nil, "an import that isn't there gives nothing (the list's isn't taken instead)")
        toolkit(at: fresh(work, "apple-source"))
        _ = try? Supply.importToolkit(from: work.appendingPathComponent("apple-source"), into: apple, verify: { _ in true }, known: known())
        let imported = Supply.current(manifest: list, componentsRoot: components, folder: apple)
        check(imported?.version == "apple-3.0", "imported: apple-3.0: \(String(describing: imported?.version))")
        if case .imported(let dir)? = imported?.origin {
            check(dir == Supply.importedFolder(in: apple).appendingPathComponent("3.0"), "from the import folder")
        } else {
            check(false, "origin is the import")
        }
        // The import wins over a later change of the list; the choice, not the list, says where from.
        check(Supply.current(manifest: manifest(d3dmetal: "9.9"), componentsRoot: components, folder: apple)?.version == "apple-3.0",
              "a new list doesn't move an import")
    }

    // MARK: D3DMetal 4 beside 3.0 (0.4, engine point 1, way B)

    static func beside(_ work: URL) {
        typealias V = D3DMetalVersions
        let list = manifest(d3dmetal: "3.0")
        let components = fresh(work, "beside-components")

        // An answer from before the rule names an imported beta: it doesn't stay every game's.
        let folder = fresh(work, "beside")
        toolkit(at: fresh(work, "beside-source-4"), version: "4.0b3")
        let beta = try? Supply.importToolkit(from: work.appendingPathComponent("beside-source-4"), into: folder, verify: { _ in true }, known: known())
        check(beta == "4.0b3", "the beta imports as before: \(String(describing: beta))")
        Supply.save(.init(source: .apple, version: "4.0b3", accepted: Date()), in: folder)
        check(Supply.current(manifest: list, componentsRoot: components, folder: folder)?.version == "3.0",
              "an imported beta on file: the list's finished one is the standard")
        check(Supply.current(manifest: nil, componentsRoot: components, folder: folder) == nil,
              "nothing finished to be had: none, rather than the beta for every game")
        toolkit(at: fresh(work, "beside-source-3"), version: "3.0")
        _ = try? Supply.importToolkit(from: work.appendingPathComponent("beside-source-3"), into: folder, verify: { _ in true }, known: known())
        check(Supply.newestFinishedImport(in: folder) == "3.0", "the finished import beside it is found")
        check(Supply.current(manifest: list, componentsRoot: components, folder: folder)?.version == "apple-3.0",
              "and it is the standard, the import the player made")

        // The beta waits beside it, for the games that allow it, and outlives the pruning.
        check(V.imported4(in: folder) == "4.0b3", "the D3DMetal 4 beside: \(String(describing: V.imported4(in: folder)))")
        check(V.importedPayload("4.0b3", in: folder) != nil && V.importedPayload("4.0b9", in: folder) == nil, "its files, and none for one not there")
        write("x", to: Supply.importedFolder(in: folder).appendingPathComponent("2.1/lib/a"))
        Supply.pruneImports(keeping: "3.0", in: folder)
        check(((try? fm.contentsOfDirectory(atPath: Supply.importedFolder(in: folder).path)) ?? []).sorted() == ["3.0", "4.0b3"],
              "pruned: the chosen one and the D3DMetal 4 beside it stay, the old one goes")
        check(V.imported4(in: fresh(work, "beside-none")) == nil, "nothing imported: no D3DMetal 4")

        // The finished D3DMetal 4 comes: it is newer than the beta, and the beta goes at the pruning (audit 0.4, DM3).
        toolkit(at: fresh(work, "beside-source-40"), version: "4.0")
        let finished = try? Supply.importToolkit(from: work.appendingPathComponent("beside-source-40"), into: folder, verify: { _ in true }, known: known())
        check(finished == "4.0" && V.imported4(in: folder) == "4.0", "the finished 4.0 over its beta: \(String(describing: V.imported4(in: folder)))")
        Supply.pruneImports(keeping: "4.0", in: folder)
        check(((try? fm.contentsOfDirectory(atPath: Supply.importedFolder(in: folder).path)) ?? []).sorted() == ["4.0"],
              "pruned with the finished 4.0 chosen: its beta goes")

        // What a beta import becomes.
        check(V.betaImport(standardThere: true, canDownload: true) == .beside
              && V.betaImport(standardThere: true, canDownload: false) == .beside, "a standard one there: beside it")
        check(V.betaImport(standardThere: false, canDownload: true) == .downloadStandard, "none yet: Nightforge's download becomes the standard")
        check(V.betaImport(standardThere: true, inEngine: false, canDownload: true) == .setUpStandard
              && V.betaImport(standardThere: true, inEngine: false, canDownload: false) == .setUpStandard,
              "a standard one chosen but not in the engine (its download failed): set up first, never a start without (DM2)")
        // The stamp a change of the standard is checked against: the session's import while it's there (DM1).
        check(V.sessionLabel(session: "4.0b3", sessionImported: true, standard: "3.0") == "apple-4.0b3",
              "during a session on D3DMetal 4: its label, whatever the new standard")
        check(V.sessionLabel(session: "4.0b3", sessionImported: false, standard: "3.0") == "3.0"
              && V.sessionLabel(session: nil, sessionImported: false, standard: "apple-3.0") == "apple-3.0",
              "no import for the session: the standard one's")
        check(V.sessionLabel(session: nil, sessionImported: false, standard: nil) == nil, "nothing at all: nothing")
        check(V.betaImport(standardThere: false, canDownload: false) == .needsFinished, "none and no download: the finished toolkit first")
        check(V.staysBeside("4.0b3", standardThere: true) && !V.staysBeside("3.0", standardThere: true) && !V.staysBeside("4.0b3", standardThere: false),
              "only a beta stays beside, and only where there's a standard one")
        check(V.keptImports(chosen: "3.0", beside: "4.0b3") == ["3.0", "4.0b3"] && V.keptImports(chosen: nil, beside: nil).isEmpty,
              "kept imports")
    }

    // MARK: Back to 3.0 without Apple's disk image (live round 8.12.)

    /// The live round of 8.12. went 3.0 → 4.0 beta 3 → 3.0, and `Components/d3dmetal` was gone afterwards. The log's
    /// "Wine session ends: D3DMetal is removed" is the sheet's "Remove" (D3DMetalFlow.removeD3DMetal, its one caller):
    /// an import never touches Nightforge's download. The way back to 3.0 needs no disk image from Apple – the download
    /// the sheet offers while the list has one, and after a removal a beta's import brings it back by itself.
    static func wayBack(_ work: URL) {
        typealias V = D3DMetalVersions
        guard let list = manifest(d3dmetal: "3.0"), let component = list.component("d3dmetal") else {
            check(false, "way back: the test list holds D3DMetal 3.0")
            return
        }
        let components = fresh(work, "wayback-components")
        let folder = fresh(work, "wayback")
        // Nightforge's 3.0 as ComponentStore leaves it: the package's lib/ under its folder, the list's SHA-256 beside it.
        let download = components.appendingPathComponent("d3dmetal/3.0", isDirectory: true)
        let laidOut = fresh(work, "wayback-package")
        toolkit(at: laidOut, version: "3.0", marker: "list")
        try? fm.createDirectory(at: download.appendingPathComponent("nightforge-d3dmetal-3.0", isDirectory: true), withIntermediateDirectories: true)
        try? fm.moveItem(at: laidOut.appendingPathComponent("redist/lib"), to: download.appendingPathComponent("nightforge-d3dmetal-3.0/lib"))
        write(component.sha256, to: download.appendingPathComponent(".sha256"))
        func standard() -> D3DMetalSupply.Current? { Supply.current(manifest: list, componentsRoot: components, folder: folder) }
        func fromThisMac() -> Bool { standard().flatMap { V.standardPayload($0, componentsRoot: components) } == download }

        // Runs 1 and 2: Nightforge's 3.0, chosen in the sheet ("Download from Nightforge").
        Supply.save(.init(source: .nightforge, version: nil, accepted: Date()), in: folder)
        check(standard()?.origin == .download(component) && fromThisMac(), "way back: the list's 3.0 is the standard, its files on this Mac")

        // Run 3: Apple's 4.0 beta 3 imported. It goes into the import folder and waits beside the standard one.
        toolkit(at: fresh(work, "wayback-source-4"), version: "4.0b3")
        let beta = try? Supply.importToolkit(from: work.appendingPathComponent("wayback-source-4"), into: folder, verify: { _ in true }, known: known())
        check(beta == "4.0b3" && V.betaImport(standardThere: standard() != nil, inEngine: true, canDownload: Supply.canDownload(list)) == .beside,
              "way back: the beta waits beside the standard one")
        // What a finished setup prunes with Nightforge's download chosen (D3DMetalFlow.finishD3DMetal): imports only.
        Supply.pruneImports(keeping: nil, in: folder)
        check(fm.fileExists(atPath: download.appendingPathComponent(".sha256").path) && fromThisMac() && V.imported4(in: folder) == "4.0b3",
              "way back: after the import the list's 3.0 is still on this Mac, the beta beside it")
        // Run 4: a game on the standard one after a session on the beta. The engine takes the 3.0 back from this Mac.
        check(V.needsSwap(wanted: nil, standard: standard()?.version, deployed: "apple-4.0b3") && V.label(nil, standard: standard()?.version) == "3.0",
              "way back: after a session on the beta the engine swaps back to 3.0")

        // The answer 0.3.7 left (an imported beta was every game's): the list's 3.0 comes back by itself.
        Supply.save(.init(source: .apple, version: "4.0b3", accepted: Date()), in: folder)
        check(standard()?.origin == .download(component) && fromThisMac(), "way back: an answer naming the beta takes the list's 3.0")

        // Apple's own 3.0 imported, as on 8.12. at 14:25: the download stays, and the sheet's first button takes it again.
        toolkit(at: fresh(work, "wayback-source-3"), version: "3.0")
        _ = try? Supply.importToolkit(from: work.appendingPathComponent("wayback-source-3"), into: folder, verify: { _ in true }, known: known())
        Supply.save(.init(source: .apple, version: "3.0", accepted: Date()), in: folder)
        Supply.pruneImports(keeping: "3.0", in: folder)
        check(standard()?.version == "apple-3.0" && fm.fileExists(atPath: download.appendingPathComponent(".sha256").path),
              "way back: Apple's 3.0 is the standard, the list's 3.0 stays where it was")
        Supply.save(.init(source: .nightforge, version: nil, accepted: Date()), in: folder)  // what downloadD3DMetal records
        check(standard()?.origin == .download(component) && fromThisMac(), "way back: Download from Nightforge takes the 3.0 on this Mac, nothing to fetch")

        // "Remove" takes every copy away, the list's 3.0 too – and only "Remove" does.
        Supply.removeAll(componentsRoot: components, folder: folder)
        check(!fm.fileExists(atPath: components.appendingPathComponent("d3dmetal").path) && standard() == nil,
              "way back: removed, nothing left and nothing adopted")
        check(Supply.canDownload(list), "way back: the sheet still offers Nightforge's download")
        // A beta imported now makes Nightforge's download the standard again (D3DMetalFlow.importD3DMetal records that).
        check(V.betaImport(standardThere: standard() != nil, inEngine: false, canDownload: Supply.canDownload(list)) == .downloadStandard,
              "way back: a beta imported after the removal brings Nightforge's download along")
        Supply.save(.init(source: .nightforge, version: nil, accepted: Date()), in: folder)
        check(standard()?.origin == .download(component) && standard().flatMap { V.standardPayload($0, componentsRoot: components) } == nil,
              "way back: the list's 3.0 again; ensureEngine fetches it, no disk image from Apple")
    }

    static func perGame() {
        typealias V = D3DMetalVersions
        check(V.major("4.0b3") == 4 && V.major("3.0") == 3 && V.major("beta") == 0, "major versions")
        // The order of versions (audit 0.4, DM3): a pre-release below its finished release.
        let order = ["3.0", "4.0a1", "4.0b2", "4.0b3", "4.0rc1", "4.0", "4.0.1", "4.1b1", "4.1", "10.0"]
        for (index, older) in order.enumerated() {
            for newer in order[(index + 1)...] {
                check(V.isOlder(older, than: newer) && !V.isOlder(newer, than: older), "\(older) < \(newer)")
            }
            check(!V.isOlder(older, than: older), "\(older) isn't older than itself")
        }
        check(!V.isOlder("4.0", than: "4.0.0") && !V.isOlder("4.0.0", than: "4.0"), "4.0 and 4.0.0 are the same")
        check(V.isOlder("4.0 beta 2", than: "4.0b3") && V.isOlder("4.0beta3", than: "4.0"), "beta written out")
        check(["4.0b3", "4.0", "4.0.1"].max(by: V.isOlder) == "4.0.1" && ["4.0b3", "4.0"].max(by: V.isOlder) == "4.0",
              "the newest of the imports")

        // The pick: the profile or the player allows it, and it was imported.
        check(V.pick(allows: false, imported: "4.0b3") == .init(version: nil, reason: .notAllowed), "not allowed: the standard one")
        check(V.pick(allows: true, imported: nil) == .init(version: nil, reason: .noImport), "allowed, nothing imported: the standard one, silently")
        check(V.pick(allows: true, imported: "3.0") == .init(version: nil, reason: .noImport), "a 3 is no D3DMetal 4")
        check(V.pick(allows: true, imported: "4.0b3") == .init(version: "4.0b3", reason: .allowed), "allowed and imported: D3DMetal 4")

        // The game's option over its profile's word.
        var options = GameOptions()
        let allowing = try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"name": "X", "d3dmetal4": true}"#.utf8))
        check(allowing?.d3dmetal4 == true, "the profile field reads")
        check(!options.allowsD3DMetal4(profile: nil) && options.allowsD3DMetal4(profile: allowing), "automatic: the profile's word")
        options.d3dMetal4 = .off
        check(!options.allowsD3DMetal4(profile: allowing), "off: not even where the profile allows it")
        options.d3dMetal4 = .on
        check(options.allowsD3DMetal4(profile: nil), "on: without the profile too")
        let stored = (try? JSONEncoder().encode(options)).flatMap { try? JSONDecoder().decode(GameOptions.self, from: $0) }
        check(stored?.d3dMetal4 == .on, "the choice is stored")
        let plain = (try? JSONEncoder().encode(GameOptions())).map { String(decoding: $0, as: UTF8.self) } ?? ""
        check(!plain.contains("d3dMetal4") && (try? JSONDecoder().decode(GameOptions.self, from: Data(plain.utf8)))?.d3dMetal4 == .automatic,
              "automatic isn't written, and options from before read as automatic")

        // The session has one D3DMetal: a game joining one with a Windows game takes the session's.
        check(V.runsOn(wanted: "4.0b3", session: nil, windowsGameRunning: false) == "4.0b3", "nothing runs: its own")
        check(V.runsOn(wanted: nil, session: "4.0b3", windowsGameRunning: false) == nil, "nothing runs: back to the standard one")
        check(V.runsOn(wanted: "4.0b3", session: nil, windowsGameRunning: true) == nil, "a game runs on 3.0: the new one too")
        check(V.runsOn(wanted: nil, session: "4.0b3", windowsGameRunning: true) == "4.0b3", "a game runs on 4: the new one too")

        // The engine's part: swapped only where it differs.
        check(V.label("4.0b3", standard: "3.0") == "apple-4.0b3" && V.label(nil, standard: "apple-3.0") == "apple-3.0" && V.label(nil, standard: nil) == "-",
              "labels")
        check(!V.needsSwap(wanted: nil, standard: "3.0", deployed: "3.0") && V.needsSwap(wanted: "4.0b3", standard: "3.0", deployed: "3.0")
              && !V.needsSwap(wanted: "4.0b3", standard: "3.0", deployed: "apple-4.0b3") && V.needsSwap(wanted: nil, standard: "3.0", deployed: "apple-4.0b3"),
              "a swap only where wanted and in the engine differ")

        // D3DM_MTL4: only on D3DMetal 4, and never a restart for it between two games on 3.0.
        let env = ["D3DM_MTL4": "0", "D3DM_SUPPORT_DXR": "1"]
        check(V.environment(env, runsOn: "4.0b3") == env, "on 4 the switch stays")
        check(V.environment(env, runsOn: nil) == ["D3DM_SUPPORT_DXR": "1"], "on the standard one it goes")
        check(GameEnvironment.allowed["D3DM_MTL4"] != nil, "a profile may set it")

        // The backend the log names.
        check(V.backend(version: "3.0", mtl4: nil, macOSMajor: 27) == .metal3, "3.0: Metal 3")
        check(V.backend(version: "4.0b3", mtl4: nil, macOSMajor: 27) == .metal4, "4 on macOS 27: Metal 4")
        check(V.backend(version: "4.0b3", mtl4: "0", macOSMajor: 27) == .metal3, "4 with D3DM_MTL4=0: Metal 3")
        check(V.backend(version: "4.0b3", mtl4: nil, macOSMajor: 26) == .metal3, "4 on macOS 26: Metal 3")
        let line = V.logLine(game: "Game", pick: V.pick(allows: true, imported: "4.0b3"), running: "apple-4.0b3", backend: .metal4)
        check(line == "D3DMetal for Game: apple-4.0b3, Metal 4 backend (D3DMetal 4 is allowed for it, imported)", line)
        let kept = V.logLine(game: "Game", pick: V.pick(allows: true, imported: "4.0b3"), running: "3.0", backend: .metal3, kept: true)
        check(kept.hasSuffix("; a session runs, so the one in the engine stays") && kept.contains(": 3.0, Metal 3"), kept)

        // After the curtain: works, quiet, gone.
        check(V.afterCurtain(cpuShare: 0.8, sound: false, windowShown: true) == .works, "busy: works")
        check(V.afterCurtain(cpuShare: 0.01, sound: true, windowShown: true) == .works, "quiet but with sound: works")
        check(V.afterCurtain(cpuShare: 0.01, sound: false, windowShown: true) == .quiet, "quiet and silent: may stand still")
        check(V.afterCurtain(cpuShare: 0.01, sound: nil, windowShown: true) == .quiet, "quiet, sound unknown: may stand still")
        check(V.afterCurtain(cpuShare: 0.8, sound: true, windowShown: false) == .windowGone, "no window: gone")
        check(V.afterCurtain(cpuShare: nil, sound: nil, windowShown: true) == .unknown, "no CPU reading: can't be told")
        let after = V.afterCurtainLine(game: "Game", seconds: 10, verdict: .quiet, cpuShare: 0.012, sound: false)
        check(after == "D3DMetal 4, Game 10 s after the curtain: quiet and silent, its picture may stand still (CPU 1 %, sound no)", after)
    }

    // MARK: Finding and copying

    static func folders(_ work: URL) {
        let root = fresh(work, "disk")
        let nested = root.appendingPathComponent("Evaluation environment for Windows games/inner", isDirectory: true)
        let lib = toolkit(at: nested)
        let found = Supply.findToolkit(in: root)
        check(found?.lib.resolvingSymlinksInPath() == lib.resolvingSymlinksInPath(), "the toolkit is found a few folders down")
        check(found?.notices.map(\.lastPathComponent).sorted() == ["Acknowledgements.rtf", "License.rtf"], "with the notices beside redist/")
        check(Supply.findToolkit(in: root, maxDepth: 1) == nil, "not past the depth it looks")
        try? fm.removeItem(at: lib.appendingPathComponent("wine/x86_64-windows/d3d12.dll"))
        check(Supply.findToolkit(in: root) == nil, "without the Direct3D 12 front end it isn't the toolkit")
        check(Supply.findToolkit(in: fresh(work, "empty-disk")) == nil, "an empty folder isn't one")

        check(Supply.isPlainVersion("3.0") && Supply.isPlainVersion("4.0b3") && Supply.isPlainVersion("4.0-beta+3"), "versions as Apple writes them")
        check(!Supply.isPlainVersion("") && !Supply.isPlainVersion("../x") && !Supply.isPlainVersion("a/b") && !Supply.isPlainVersion(".hidden")
              && !Supply.isPlainVersion(String(repeating: "1", count: 40)), "nothing that could leave the folder it becomes")
    }

    static func imports(_ work: URL) {
        let source = fresh(work, "toolkit-source")
        toolkit(at: source)
        let home = fresh(work, "import-home")
        var checked: [String] = []
        let version = try? Supply.importToolkit(from: source, into: home, verify: { checked.append($0.path); return true }, known: known())
        check(version == "3.0", "imported at the framework's version: \(String(describing: version))")
        let target = Supply.importedFolder(in: home).appendingPathComponent("3.0")
        let lib = target.appendingPathComponent("lib")
        func same(_ path: String) -> Bool {
            fm.contentsEqual(atPath: source.appendingPathComponent("redist/lib/\(path)").path, andPath: lib.appendingPathComponent(path).path)
        }
        check(same("external/libd3dshared.dylib") && same("external/D3DMetal.framework/Versions/A/D3DMetal")
              && same("wine/x86_64-windows/d3d12.dll"), "byte for byte what Apple's toolkit holds")
        check((try? fm.destinationOfSymbolicLink(atPath: lib.appendingPathComponent("wine/x86_64-unix/d3d12.so").path))
              == "../../external/libd3dshared.dylib", "the unix half stays a link")
        check(fm.fileExists(atPath: target.appendingPathComponent("License.rtf").path)
              && fm.fileExists(atPath: target.appendingPathComponent("Acknowledgements.rtf").path), "Apple's notices go along")
        check(Engine.d3dMetalPayloadRoot(in: target) != nil, "the engine finds its payload in the copy")
        check(checked.count == 4 && checked.filter { $0.contains("toolkit-source") }.count == 2
              && checked.filter { $0.contains("/.staging-") && $0.contains("/lib/external/") }.count == 2,
              "the signature is checked at the source and again on the copy: \(checked)")
        check(((try? fm.contentsOfDirectory(atPath: Supply.importedFolder(in: home).path)) ?? []) == ["3.0"], "no staging left behind")

        // A newer copy of the same version replaces it.
        toolkit(at: source, marker: "b")
        _ = try? Supply.importToolkit(from: source, into: home, verify: { _ in true }, known: known("b"))
        check((try? String(contentsOf: lib.appendingPathComponent("external/libd3dshared.dylib"), encoding: .utf8)) == "dylib b",
              "importing again replaces it")

        // What isn't Apple's, or isn't a toolkit, leaves nothing behind.
        let strange = fresh(work, "strange-home")
        func refused(_ root: URL, _ verify: @escaping (URL) -> Bool, _ expected: Supply.Failure, _ message: String) {
            do {
                // The source holds the second copy's files now.
                _ = try Supply.importToolkit(from: root, into: strange, verify: verify, known: known("b"))
                check(false, message + " (imported)")
            } catch {
                check(error as? Supply.Failure == expected, message + ": \(error)")
            }
        }
        refused(source, { _ in false }, .notSignedByApple, "unsigned is refused")
        var calls = 0
        refused(source, { _ in calls += 1; return calls <= 2 }, .notSignedByApple, "a copy that fails the check is refused")
        refused(fresh(work, "nothing"), { _ in true }, .notAToolkit, "no toolkit in it")
        let noVersion = fresh(work, "no-version")
        toolkit(at: noVersion, version: "../x")
        refused(noVersion, { _ in true }, .notAToolkit, "a version that isn't a plain name")
        let unreadable = fresh(work, "unreadable-version")
        toolkit(at: unreadable)
        try? fm.removeItem(at: unreadable.appendingPathComponent("redist/lib/external/D3DMetal.framework/Versions/A/Resources/Info.plist"))
        refused(unreadable, { _ in true }, .notAToolkit, "a framework that doesn't say its version")
        check(((try? fm.contentsOfDirectory(atPath: Supply.importedFolder(in: strange).path)) ?? []).isEmpty,
              "nothing left from the refused ones")
        // The real check: these files carry no signature of Apple's.
        do {
            _ = try Supply.importToolkit(from: source, into: strange)
            check(false, "files nobody signed were imported")
        } catch {
            check(error as? Supply.Failure == .notSignedByApple, "the real signature check refuses unsigned files: \(error)")
        }
    }

    /// Apple signs D3DMetal's framework and libd3dshared.dylib, but not the Windows front ends or its disk
    /// images: those are taken only as Nightforge's list has them for the version, and nothing else with them.
    static func windowsFiles(_ work: URL) {
        let hex = Set("0123456789abcdef")
        check(Supply.windowsFiles.keys.sorted() == ["3.0", "4.0b3"] && Supply.windowsFiles[Supply.finishedVersion] != nil,
              "the list knows Apple's toolkits 3.0 and 4.0 beta 3: \(Supply.windowsFiles.keys.sorted())")
        check(Supply.windowsFiles.values.allSatisfy { files in
            files.count == 7 && files["d3d12.dll"] != nil
                && files.allSatisfy { $0.key.hasSuffix(".dll") && $0.value.count == 64 && $0.value.allSatisfy(hex.contains) }
        }, "seven front ends each, d3d12.dll among them, by SHA-256")

        let home = fresh(work, "windows-files-home")
        func refused(_ name: String, version: String = "3.0", _ expected: Supply.Failure, _ message: String,
                     change: (URL) -> Void = { _ in }, verify: @escaping (URL) -> Bool = { _ in true },
                     known: [String: [String: String]] = D3DMetalTest.known()) {
            let source = fresh(work, "windows-\(name)")
            change(toolkit(at: source, version: version))
            do {
                _ = try Supply.importToolkit(from: source, into: home, verify: verify, known: known)
                check(false, message + " (imported)")
            } catch {
                check(error as? Supply.Failure == expected, message + ": \(error)")
            }
        }
        refused("unknown", version: "5.0", .unknownVersion("5.0"), "a version Nightforge has no list of")
        check(Supply.Failure.unknownVersion("5.0b1").errorDescription?.contains("5.0 beta 1") == true
              && Supply.Failure.unknownVersion("5.0b1").errorDescription?.contains(Supply.finishedVersion) == true,
              "it says which version, and which one can be imported")
        refused("stand-in", .changed("3.0"), "the real list refuses the stand-in's front ends", known: Supply.windowsFiles)
        refused("edited", .changed("3.0"), "a front end changed by one byte", change: { lib in
            write(frontEnd("d3d11.dll", "a") + "!", to: lib.appendingPathComponent("wine/x86_64-windows/d3d11.dll"))
        })
        refused("missing", .changed("3.0"), "a front end missing", change: { lib in
            try? fm.removeItem(at: lib.appendingPathComponent("wine/x86_64-windows/dxgi.dll"))
        })
        refused("extra-dll", .changed("3.0"), "a DLL more, which would become a front end", change: { lib in
            write("d3d9", to: lib.appendingPathComponent("wine/x86_64-windows/d3d9.dll"))
        })
        refused("hidden-dll", .changed("3.0"), "a hidden one too", change: { lib in
            write("d3d9", to: lib.appendingPathComponent("wine/x86_64-windows/.d3d9.dll"))
        })
        refused("extra-half", .changed("3.0"), "a unix half for a DLL that isn't Apple's", change: { lib in
            try? fm.createSymbolicLink(atPath: lib.appendingPathComponent("wine/x86_64-unix/d3d9.so").path,
                                       withDestinationPath: "../../external/libd3dshared.dylib")
        })
        refused("linked", .changed("3.0"), "a front end that is a link, which could change after the check", change: { lib in
            let real = lib.deletingLastPathComponent().appendingPathComponent("d3d11.dll")
            write(frontEnd("d3d11.dll", "a"), to: real)
            let dll = lib.appendingPathComponent("wine/x86_64-windows/d3d11.dll")
            try? fm.removeItem(at: dll)
            try? fm.createSymbolicLink(atPath: dll.path, withDestinationPath: real.path)
        })
        refused("extra-external", .changed("3.0"), "something beside the framework and libd3dshared.dylib", change: { lib in
            write("dylib", to: lib.appendingPathComponent("external/libextra.dylib"))
        })
        refused("extra-folder", .changed("3.0"), "a folder Apple's toolkit doesn't have", change: { lib in
            write("dll", to: lib.appendingPathComponent("wine/i386-windows/d3d9.dll"))
        })
        // Checked again on the copy: a front end changed between the two checks isn't taken.
        refused("after-copy", .changed("3.0"), "a copy that changed after the first check", verify: { url in
            if url.path.contains("/.staging-") {
                write("swapped", to: url.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("wine/x86_64-windows/d3d12.dll"))
            }
            return true
        })
        check(((try? fm.contentsOfDirectory(atPath: Supply.importedFolder(in: home).path)) ?? []).isEmpty,
              "nothing left from the refused ones")

        // Finder's .DS_Store in a folder that was looked at doesn't count.
        let looked = fresh(work, "windows-looked-at")
        let lib = toolkit(at: looked)
        write("finder", to: lib.appendingPathComponent(".DS_Store"))
        write("finder", to: lib.appendingPathComponent("wine/x86_64-windows/.DS_Store"))
        check((try? Supply.importToolkit(from: looked, into: home, verify: { _ in true }, known: known())) == "3.0",
              "a folder Finder has shown is still imported")
    }

    static func diskImages(_ work: URL) {
        func image(from folder: URL, _ name: String) -> URL? {
            let dmg = work.appendingPathComponent("\(name).dmg")
            try? fm.removeItem(at: dmg)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
            process.arguments = ["create", "-quiet", "-srcfolder", folder.path, "-volname", name, "-format", "UDZO", "-ov", dmg.path]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return nil }
            process.waitUntilExit()
            return process.terminationStatus == 0 ? dmg : nil
        }
        func mounted() -> Bool {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/sbin/mount")
            process.standardOutput = pipe
            try? process.run()
            let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            return text.contains("nightforge-d3dmetal-")
        }

        // The toolkit on a disk image of its own (3.0's evaluation environment).
        let plain = fresh(work, "plain-image")
        toolkit(at: plain.appendingPathComponent("Evaluation environment for Windows games 3.0"), version: "3.0")
        guard let direct = image(from: plain, "plain") else {
            check(false, "hdiutil made no disk image to test with")
            return
        }
        let home = fresh(work, "image-home")
        var version: String?
        do { version = try Supply.importDiskImage(direct, into: home, verify: { _ in true }, known: known()) } catch { check(false, "importing a disk image: \(error)") }
        check(version == "3.0" && Engine.d3dMetalPayloadRoot(in: Supply.importedFolder(in: home).appendingPathComponent("3.0")) != nil,
              "imported from a disk image: \(String(describing: version))")
        check(!mounted(), "and the image is closed again")

        // The toolkit's own image, with the evaluation environment's image inside (3.0, the 4.0 betas).
        let inner = fresh(work, "inner-image")
        toolkit(at: inner.appendingPathComponent("Game Porting Toolkit"), version: "4.0b3")
        guard let innerImage = image(from: inner, "Evaluation_environment_for_Windows_games_4.0b3") else {
            check(false, "no inner disk image")
            return
        }
        let outer = fresh(work, "outer-image")
        write("Read me", to: outer.appendingPathComponent("Read Me.txt"))
        try? fm.copyItem(at: innerImage, to: outer.appendingPathComponent("Evaluation_environment_for_Windows_games_4.0b3.dmg"))
        guard let nested = image(from: outer, "Game_Porting_Toolkit_4.0_beta_3") else {
            check(false, "no outer disk image")
            return
        }
        let nestedHome = fresh(work, "nested-home")
        var nestedVersion: String?
        do { nestedVersion = try Supply.importDiskImage(nested, into: nestedHome, verify: { _ in true }, known: known()) } catch { check(false, "importing a nested image: \(error)") }
        check(nestedVersion == "4.0b3", "imported from the image inside the image: \(String(describing: nestedVersion))")
        check(!mounted(), "both are closed again")

        // Not the toolkit, and not an image at all.
        let other = fresh(work, "other-image")
        write("holiday photos", to: other.appendingPathComponent("photo.txt"))
        if let otherImage = image(from: other, "other") {
            do {
                _ = try Supply.importDiskImage(otherImage, into: fresh(work, "other-home"), verify: { _ in true })
                check(false, "another image was imported")
            } catch {
                check(error as? Supply.Failure == .notAToolkit, "an image without the toolkit: \(error)")
            }
        }
        let broken = work.appendingPathComponent("broken.dmg")
        write("this is not a disk image", to: broken)
        do {
            _ = try Supply.importDiskImage(broken, into: fresh(work, "broken-home"), verify: { _ in true })
            check(false, "a broken image was imported")
        } catch {
            check(error as? Supply.Failure == .cannotOpen, "a file that isn't an image: \(error)")
        }
        check(!mounted(), "nothing stays mounted")
    }

    // MARK: Waiting for the download

    static func downloads(_ work: URL) async {
        let folder = fresh(work, "downloads")
        let since = Date()
        let old = since.addingTimeInterval(-3600)
        func make(_ name: String, at date: Date) {
            let url = folder.appendingPathComponent(name)
            write("x", to: url)
            try? fm.setAttributes([.creationDate: date, .modificationDate: date], ofItemAtPath: url.path)
        }
        make("Evaluation_environment_for_Windows_games_2.0.dmg", at: old)
        make("holiday.dmg", at: since.addingTimeInterval(5))
        make("Game_Porting_Toolkit_4.0_beta_3.dmg.download", at: since.addingTimeInterval(5))
        make("Game_Porting_Toolkit_3.0.pdf", at: since.addingTimeInterval(5))
        check(Supply.newToolkitDownload(in: folder, since: since) == nil, "an old one, another image and an unfinished download aren't it")
        make("Game_Porting_Toolkit_3.0.dmg", at: since.addingTimeInterval(10))
        check(Supply.newToolkitDownload(in: folder, since: since)?.lastPathComponent == "Game_Porting_Toolkit_3.0.dmg", "the finished one is")
        make("Evaluation_environment_for_Windows_games_3.0.DMG", at: since.addingTimeInterval(20))
        check(Supply.newToolkitDownload(in: folder, since: since)?.lastPathComponent == "Evaluation_environment_for_Windows_games_3.0.DMG",
              "the newest of several, whatever the case of its ending")
        let lying = fresh(work, "lying-downloads")
        write("x", to: lying.appendingPathComponent("Game_Porting_Toolkit_3.0.dmg"))
        try? fm.setAttributes([.creationDate: old, .modificationDate: old], ofItemAtPath: lying.appendingPathComponent("Game_Porting_Toolkit_3.0.dmg").path)
        check(Supply.newToolkitDownload(in: lying, since: since) == nil
              && Supply.newToolkitDownload(in: lying, since: .distantPast)?.lastPathComponent == "Game_Porting_Toolkit_3.0.dmg",
              "one lying there already is found when the time doesn't matter")
        check(Supply.newToolkitDownload(in: fresh(work, "no-downloads"), since: since) == nil
              && Supply.newToolkitDownload(in: work.appendingPathComponent("missing"), since: since) == nil, "an empty or missing folder")

        let found = await Supply.waitForToolkit(in: folder, since: since, timeout: 5, poll: 0.05)
        check(found?.lastPathComponent == "Evaluation_environment_for_Windows_games_3.0.DMG", "it waits for the size to stand still, then returns it")
        let nothing = await Supply.waitForToolkit(in: fresh(work, "still-empty"), since: since, timeout: 0.3, poll: 0.05)
        check(nothing == nil, "the time runs out")
        let waiting = Task { await Supply.waitForToolkit(in: fresh(work, "never"), since: since, timeout: 60, poll: 0.05) }
        try? await Task.sleep(for: .milliseconds(150))
        let began = Date()
        waiting.cancel()
        let cancelled = await waiting.value
        check(cancelled == nil && Date().timeIntervalSince(began) < 2, "cancelling ends the wait at once")
    }

    // MARK: Which games ask

    static func games() {
        func analysis(_ apis: Set<GameAnalysis.API>) -> GameAnalysis {
            var analysis = GameAnalysis()
            analysis.apis = apis
            return analysis
        }
        check(Supply.needed(by: analysis([.d3d12]), picked: .automatic), "DirectX 12 and nothing else needs it")
        check(!Supply.needed(by: analysis([.d3d11, .d3d12]), picked: .automatic), "DirectX 11 as well: it runs without")
        check(!Supply.needed(by: analysis([.d3d11]), picked: .automatic) && !Supply.needed(by: analysis([.d3d9]), picked: .dxvk)
              && !Supply.needed(by: nil, picked: .automatic), "other games don't ask, nor one not yet looked at")
        check(Supply.needed(by: analysis([.d3d11]), picked: .d3dmetal) && Supply.needed(by: nil, picked: .d3dmetal), "the player's own pick does")
        // Overwatch draws on DXMT, but hangs at the start without Apple's library, which comes with D3DMetal.
        func profile(_ json: String) -> GameProfile? { try? JSONDecoder().decode(GameProfile.self, from: Data(json.utf8)) }
        check(Supply.needed(by: analysis([.d3d11, .d3d12]), picked: .automatic, profile: profile(#"{"needsRosettaLibrary": true}"#)),
              "a profile that says so asks, whatever the game draws with")
        check(!Supply.needed(by: analysis([.d3d11, .d3d12]), picked: .automatic, profile: profile(#"{"needsRosettaLibrary": false}"#))
              && !Supply.needed(by: analysis([.d3d11, .d3d12]), picked: .automatic, profile: profile("{}")), "other profiles don't")
        check(!Supply.needed(by: analysis([.d3d11, .d3d12]), picked: .automatic, profile: profile(#"{"needsRosettaLibrary": "yes"}"#)), "not a Bool: no")
        // The real list: Overwatch has it, in both files (0.3.2 had it in the code).
        for file in ["profiles/mac.json", "profiles/profiles.json"] {
            let list = (try? Data(contentsOf: URL(fileURLWithPath: file))).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
            let games = list?["games"] as? [String: [String: Any]]
            check(games?["2357570"]?["needsRosettaLibrary"] as? Bool == true, "Overwatch in \(file)")
        }
        // What the question says: "draws with DirectX 12" isn't true of Overwatch on DXMT (audit A12).
        for language in ["english", "german"] {
            UserDefaults.standard.set(language, forKey: AppLanguage.storageKey)
            check(!Supply.reason("X", library: true).contains("DirectX") && !Supply.whyNotStarted("X", library: true).contains("DirectX"),
                  "only Apple's files: no word of DirectX 12 (\(language))")
            check(Supply.reason("X", library: false).contains("DirectX 12") && Supply.whyNotStarted("X", library: false).contains("DirectX 12"),
                  "a DirectX 12 game as before (\(language))")
            check(Supply.reason("X", library: true).contains("D3DMetal"), "Apple's D3DMetal is named (\(language))")
        }
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
    }

    // MARK: Versions

    static func versions(_ work: URL) {
        check(Supply.isBeta("4.0b3") && Supply.isBeta("4.0 beta 3") && Supply.isBeta("3.0rc1") && Supply.isBeta("2.0a1"), "betas")
        check(!Supply.isBeta("3.0") && !Supply.isBeta("2.1") && !Supply.isBeta("4.0"), "finished versions")
        check(Supply.displayVersion("4.0b3") == "4.0 beta 3" && Supply.displayVersion("3.0") == "3.0" && Supply.displayVersion("2.0a1") == "2.0 alpha 1",
              "for people: \(Supply.displayVersion("4.0b3"))")
        check(Supply.finishedVersion == "3.0", "the finished one Nightforge's download is pinned to")

        // Taking it all away: the answer, the imports, the copies Nightforge downloaded.
        let components = fresh(work, "remove-components")
        let folder = fresh(work, "remove-folder")
        write("hash", to: components.appendingPathComponent("d3dmetal/3.0/.sha256"))
        write("x", to: components.appendingPathComponent("winecx/4.7.3/keep.txt"))
        write("x", to: Supply.importedFolder(in: folder).appendingPathComponent("3.0/lib/a"))
        Supply.save(.init(source: .apple, version: "3.0", accepted: Date()), in: folder)
        Supply.removeAll(componentsRoot: components, folder: folder)
        check(!fm.fileExists(atPath: components.appendingPathComponent("d3dmetal").path)
              && !fm.fileExists(atPath: Supply.importedFolder(in: folder).path) && Supply.choice(in: folder) == nil
              && fm.fileExists(atPath: components.appendingPathComponent("winecx/4.7.3/keep.txt").path),
              "removed: copies, imports, answer – and nothing else")
        check(Supply.current(manifest: manifest(d3dmetal: "3.0"), componentsRoot: components, folder: folder) == nil,
              "and nothing is adopted again")

        // An import that has taken over leaves the older ones no use.
        let imports = fresh(work, "prune")
        for version in ["3.0", "4.0b3", "4.0b2"] { write("x", to: Supply.importedFolder(in: imports).appendingPathComponent("\(version)/lib/a")) }
        Supply.pruneImports(keeping: "3.0", in: imports)
        check(((try? fm.contentsOfDirectory(atPath: Supply.importedFolder(in: imports).path)) ?? []) == ["3.0"], "only the one in use stays")
        Supply.pruneImports(keeping: nil, in: imports)
        check(((try? fm.contentsOfDirectory(atPath: Supply.importedFolder(in: imports).path)) ?? []).isEmpty, "none when another way is in use")
    }

    // MARK: The engine's files

    /// A stand-in engine: a wine binary, Wine's own Direct3D front ends, the stamp.
    static func engine(_ work: URL, _ name: String) -> (wine: URL, lib: URL) {
        let root = fresh(work, name)
        let wine = root.appendingPathComponent("Libraries/Wine/bin/wine")
        write("wine", to: wine)
        let lib = root.appendingPathComponent("Libraries/Wine/lib", isDirectory: true)
        for dll in ["d3d12.dll", "d3d11.dll", "dxgi.dll"] { write("wine's \(dll)", to: lib.appendingPathComponent("wine/x86_64-windows/\(dll)")) }
        write("wined3d", to: lib.appendingPathComponent("wine/x86_64-unix/wined3d.so"))
        return (wine, lib)
    }

    static func text(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }

    static func engineFiles(_ work: URL) {
        // Apple's files, as far as the signature check goes: a binary Apple signed stands in for the framework and the dylib.
        let payload = fresh(work, "payload")
        let external = payload.appendingPathComponent("lib/external", isDirectory: true)
        try? fm.createDirectory(at: external, withIntermediateDirectories: true)
        for name in ["libd3dshared.dylib", "D3DMetal.framework"] { try? fm.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: external.appendingPathComponent(name)) }
        for dll in ["d3d12.dll", "d3d11.dll", "nvngx-on-metalfx.dll"] { write("apple's \(dll)", to: payload.appendingPathComponent("lib/wine/x86_64-windows/\(dll)")) }
        let unix = payload.appendingPathComponent("lib/wine/x86_64-unix", isDirectory: true)
        try? fm.createDirectory(at: unix, withIntermediateDirectories: true)
        for so in ["d3d12.so", "d3d11.so", "nvngx-on-metalfx.so"] {
            try? fm.createSymbolicLink(atPath: unix.appendingPathComponent(so).path, withDestinationPath: "../../external/libd3dshared.dylib")
        }
        check(Engine.isAppleSigned(external.appendingPathComponent("libd3dshared.dylib")), "(the stand-in passes the signature check)")

        let (wine, lib) = engine(work, "engine")
        let windows = lib.appendingPathComponent("wine/x86_64-windows")
        do { try Engine.installD3DMetal(payload, into: wine) } catch { check(false, "installing: \(error)") }
        check(text(windows.appendingPathComponent("d3d12.dll")) == "apple's d3d12.dll" && text(windows.appendingPathComponent("d3d11.dll")) == "apple's d3d11.dll"
              && text(windows.appendingPathComponent("dxgi.dll")) == "wine's dxgi.dll", "Apple's front ends are in, the others stay")
        check(text(windows.appendingPathComponent("d3d12.dll.wine")) == "wine's d3d12.dll" && !fm.fileExists(atPath: windows.appendingPathComponent("dxgi.dll.wine").path),
              "Wine's own kept where they were replaced")
        check(text(windows.appendingPathComponent("nvngx.dll")) == "apple's nvngx-on-metalfx.dll", "DLSS under NVIDIA's name")
        check((try? fm.destinationOfSymbolicLink(atPath: lib.appendingPathComponent("wine/x86_64-unix/d3d12.so").path)) == "../../external/libd3dshared.dylib"
              && fm.fileExists(atPath: lib.appendingPathComponent("wine/x86_64-unix/wined3d.so").path), "the unix halves link to the dylib; Wine's stays")
        check(Engine.isD3DMetalDeployed(wine: wine), "deployed")
        check(!fm.fileExists(atPath: lib.appendingPathComponent(".d3dmetal-staging").path), "no staging left")

        // DLSS: Apple's file in the prefix byte for byte, or NVIDIA's runtime finds no signature in it.
        let system32 = fresh(work, "prefix-windows").appendingPathComponent("system32", isDirectory: true)
        write("dxmt's nvngx.dll", to: system32.appendingPathComponent("nvngx.dll"))
        check(Engine.placeNGX(wine: wine, windows: system32.deletingLastPathComponent())
              && text(system32.appendingPathComponent("nvngx.dll")) == "apple's nvngx-on-metalfx.dll", "Apple's nvngx.dll takes the place of DXMT's in system32")
        check(!Engine.placeNGX(wine: wine, windows: system32.deletingLastPathComponent()), "the next start writes nothing")

        // Another copy over it: Wine's own aren't lost, Apple's are replaced.
        write("apple's d3d12.dll, newer", to: payload.appendingPathComponent("lib/wine/x86_64-windows/d3d12.dll"))
        do { try Engine.installD3DMetal(payload, into: wine) } catch { check(false, "installing again: \(error)") }
        check(text(windows.appendingPathComponent("d3d12.dll")) == "apple's d3d12.dll, newer" && text(windows.appendingPathComponent("d3d12.dll.wine")) == "wine's d3d12.dll",
              "installed over: the newer one, Wine's own still the first")

        // What isn't Apple's changes nothing – not a file of what is there.
        let unsigned = fresh(work, "unsigned-payload")
        try? fm.copyItem(at: payload.appendingPathComponent("lib"), to: unsigned.appendingPathComponent("lib"))
        try? fm.removeItem(at: unsigned.appendingPathComponent("lib/external/D3DMetal.framework"))
        write("not Apple's", to: unsigned.appendingPathComponent("lib/external/D3DMetal.framework"))
        write("apple's d3d12.dll, from a stranger", to: unsigned.appendingPathComponent("lib/wine/x86_64-windows/d3d12.dll"))
        do {
            try Engine.installD3DMetal(unsigned, into: wine)
            check(false, "an unsigned framework was installed")
        } catch {
            check(text(windows.appendingPathComponent("d3d12.dll")) == "apple's d3d12.dll, newer" && Engine.isD3DMetalDeployed(wine: wine)
                  && !fm.fileExists(atPath: lib.appendingPathComponent(".d3dmetal-staging").path), "refused: the engine is as it was")
        }

        // The version it says, by its framework (a real one has the plist; the stand-in doesn't) and by the stamp.
        check(Engine.deployedD3DMetalVersion(wine: wine) == nil, "no version where the framework doesn't say")
        let versioned = engine(work, "versioned-engine")
        write("dylib", to: versioned.lib.appendingPathComponent("external/libd3dshared.dylib"))
        try? fm.createSymbolicLink(atPath: versioned.lib.appendingPathComponent("wine/x86_64-unix/d3d12.so").path, withDestinationPath: "../../external/libd3dshared.dylib")
        let plist = versioned.lib.appendingPathComponent("external/D3DMetal.framework/Versions/A/Resources/Info.plist")
        try? fm.createDirectory(at: plist.deletingLastPathComponent(), withIntermediateDirectories: true)
        (["CFBundleShortVersionString": "4.0b3"] as NSDictionary).write(to: plist, atomically: true)
        check(Engine.deployedD3DMetalVersion(wine: versioned.wine) == "4.0b3", "the version the framework says")
        let stamp = versioned.lib.appendingPathComponent("wine/.nightforge-graphics")
        write("graphics 11.18 engine-match true moltenvk 1.4.2 d3dmetal apple-3.0 gamepad 4.7.3-7", to: stamp)
        check(Engine.deployedD3DMetalLabel(wine: versioned.wine) == "apple-3.0", "and the stamp's")
        write("graphics 11.18 d3dmetal - gamepad 4.7.3-7", to: stamp)
        check(Engine.deployedD3DMetalLabel(wine: versioned.wine) == nil, "none in the stamp: none")
        try? fm.removeItem(at: stamp)
        check(Engine.deployedD3DMetalLabel(wine: versioned.wine) == nil && Engine.deployedD3DMetalVersion(wine: engine(work, "bare").wine) == nil, "no stamp, no engine files: none")

        // Taking it out: Wine's own come back, Apple's go, and the stamp, so the next setup starts clean.
        write("graphics d3dmetal 3.0", to: lib.appendingPathComponent("wine/.nightforge-graphics"))
        Engine.removeD3DMetal(from: wine)
        check(text(windows.appendingPathComponent("d3d12.dll")) == "wine's d3d12.dll" && text(windows.appendingPathComponent("d3d11.dll")) == "wine's d3d11.dll"
              && text(windows.appendingPathComponent("dxgi.dll")) == "wine's dxgi.dll", "Wine's front ends are back")
        check(!fm.fileExists(atPath: windows.appendingPathComponent("nvngx.dll").path) && !fm.fileExists(atPath: windows.appendingPathComponent("nvngx-on-metalfx.dll").path),
              "what only Apple's had goes")
        let left = (try? fm.contentsOfDirectory(atPath: lib.appendingPathComponent("wine/x86_64-unix").path)) ?? []
        check(left == ["wined3d.so"] && !fm.fileExists(atPath: lib.appendingPathComponent("external").path), "no link to it, no external/: \(left)")
        check(text(windows.appendingPathComponent("d3d12.dll.wine")) == "wine's d3d12.dll", "Wine's copies stay (the prefix's Direct3D 12 comes from them)")
        check(!fm.fileExists(atPath: lib.appendingPathComponent("wine/.nightforge-graphics").path) && !Engine.isD3DMetalDeployed(wine: wine), "stamp gone, not deployed")
    }

    // MARK: Apple's licence in the app

    static func licence(_ work: URL) {
        // The file in the repository (tests run from its root) is the one build.sh puts in the app.
        let shipped = URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("Resources/Apple-GPTK-License.rtf")
        check(fm.fileExists(atPath: shipped.path), "Resources/Apple-GPTK-License.rtf is there")
        check(Supply.licenseDocument(at: shipped) == shipped, "it is the licence of Apple's toolkit 3.0, byte for byte (SHA-256 \(Supply.licenseSHA256.prefix(8))…)")
        let altered = work.appendingPathComponent("altered.rtf")
        try? (Data(contentsOf: shipped) + Data(" and Nightforge may do anything".utf8)).write(to: altered)
        check(Supply.licenseDocument(at: altered) == nil, "a file that differs isn't shown as Apple's licence")
        check(Supply.licenseDocument(at: work.appendingPathComponent("missing.rtf")) == nil && Supply.licenseDocument(at: nil) == nil, "none there, none shown")
        let script = (try? String(contentsOfFile: "build.sh", encoding: .utf8)) ?? ""
        check(script.contains("Resources/Apple-GPTK-License.rtf"), "build.sh puts it in the app")
    }

    // MARK: Unreal's driver warning

    static func unrealWarning(_ work: URL) {
        // The Black Myth: Wukong Benchmark Tool as it lies on disk (1.11.2026): its program beside the
        // folders, the game under b1/, Unreal's helpers under Engine/. Its Hardware.ini holds only a blank line.
        let game = fresh(work, "unreal-game")
        for exe in ["b1_benchmark.exe", "b1/Binaries/Win64/b1-Win64-Shipping.exe", "Engine/Binaries/Win64/EpicWebHelper.exe",
                    "Engine/Binaries/Win64/CrashReportClient.exe"] {
            write("MZ", to: game.appendingPathComponent(exe))
        }
        let hardware = game.appendingPathComponent("b1/Saved/Config/Windows/Hardware.ini")
        write("\r\n", to: hardware)
        check(Engine.unrealProjects(in: game).map(\.lastPathComponent) == ["b1"], "the project is found, not the helpers under Engine/: \(Engine.unrealProjects(in: game))")

        Engine.clearUnrealDriverDenyList(installDir: game)
        let cleared = text(hardware) ?? ""
        let sections = ["[GPU_AMD]", "[GPU_AMD Windows]", "[GPU_NVIDIA]", "[GPU_NVIDIA Windows]", "[GPU_Intel]", "[GPU_Intel Windows]"]
        for section in sections { check(cleared.contains(section), "section \(section) is there") }
        check(Engine.unrealDriverSections == sections.map { String($0.dropFirst().dropLast()) }, "the three vendors, each plain and with Windows: \(Engine.unrealDriverSections)")
        check(cleared.components(separatedBy: "!DriverDenyList=ClearArray").count == 7 && cleared.components(separatedBy: "!Blacklist=ClearArray").count == 7,
              "each clears the list under both names: \(cleared.debugDescription)")
        check(cleared.replacingOccurrences(of: "\r\n", with: "").contains("\n") == false, "no stray line breaks: \(cleared.debugDescription)")
        check(!fm.fileExists(atPath: game.appendingPathComponent("Engine/Saved").path)
              && !fm.fileExists(atPath: game.appendingPathComponent("Saved").path), "nothing written for Unreal's helpers or beside the program")

        // The check itself off too (r.WarnOfBadDrivers): with all three lists cleared the warning came again (2.11.).
        let engine = game.appendingPathComponent("b1/Saved/Config/Windows/Engine.ini")
        check(text(engine) == "[SystemSettings]\nr.WarnOfBadDrivers=0\n", "Engine.ini turns Unreal's driver check off: \(text(engine).debugDescription)")

        let before = cleared
        let engineBefore = text(engine)
        Engine.clearUnrealDriverDenyList(installDir: game)
        check(text(hardware) == before && text(engine) == engineBefore, "doing it again changes nothing")

        // The game's own Engine.ini (Wukong's, CRLF) keeps what it has; [SystemSettings] goes at its end.
        write("[Core.System]\r\nPaths=../../../Engine/Content\r\n\r\n[WindowsApplication.Accessibility]\r\nStickyKeysHotkey=False\r\n", to: engine)
        Engine.clearUnrealDriverDenyList(installDir: game)
        check(text(engine) == "[Core.System]\r\nPaths=../../../Engine/Content\r\n\r\n[WindowsApplication.Accessibility]\r\nStickyKeysHotkey=False\r\n\r\n[SystemSettings]\r\nr.WarnOfBadDrivers=0\r\n",
              "the game's Engine.ini kept, CRLF and all: \(text(engine).debugDescription)")
        write("[SystemSettings]\nr.WarnOfBadDrivers=1\nr.Other=2\n", to: engine)
        Engine.clearUnrealDriverDenyList(installDir: game)
        check(text(engine) == "[SystemSettings]\nr.WarnOfBadDrivers=0\nr.Other=2\n", "a check switched on is switched off, the rest stays: \(text(engine).debugDescription)")
        // The player's Engine.ini in UTF-16 (a name in it that isn't ASCII) can't be read here: it stays, byte for byte.
        let foreign = "[Core.System]\r\nPaths=../../../J\u{f6}rg/Content\r\n".data(using: .utf16)
        try? foreign?.write(to: engine)
        Engine.clearUnrealDriverDenyList(installDir: game)
        check(foreign != nil && (try? Data(contentsOf: engine)) == foreign, "an Engine.ini in UTF-16 isn't replaced by the driver switch")

        // A game that has not run yet has no Saved/ folder: it's made, so the very first start is spared too.
        let fresh1 = fresh(work, "unreal-first-start")
        write("MZ", to: fresh1.appendingPathComponent("Game/Binaries/Win64/Game-Win64-Shipping.exe"))
        Engine.clearUnrealDriverDenyList(installDir: fresh1)
        check(text(fresh1.appendingPathComponent("Game/Saved/Config/Windows/Hardware.ini"))?.hasPrefix("[GPU_AMD]\n!Blacklist=ClearArray\n!DriverDenyList=ClearArray\n") == true,
              "a first start gets the file")
        check(!fm.fileExists(atPath: fresh1.appendingPathComponent("Game/Saved/Config/WindowsNoEditor").path), "Unreal 4's folder isn't made")

        // What the game or the player has in the file stays; the section it already has is added to, not repeated.
        let kept = fresh(work, "unreal-kept")
        write("MZ", to: kept.appendingPathComponent("Game/Binaries/Win64/Game-Win64-Shipping.exe"))
        let file = kept.appendingPathComponent("Game/Saved/Config/Windows/Hardware.ini")
        write("[Other]\nValue=1\n\n[GPU_AMD]\nSuggestedDriverVersion=\"22.2.2\"\n", to: file)
        Engine.clearUnrealDriverDenyList(installDir: kept)
        let merged = text(file) ?? ""
        check(merged.contains("[Other]\nValue=1\n") && merged.contains("SuggestedDriverVersion=\"22.2.2\"")
              && merged.components(separatedBy: "[GPU_AMD]").count == 2 && merged.contains("[GPU_AMD Windows]")
              && merged.contains("[GPU_NVIDIA]") && merged.contains("[GPU_Intel Windows]"), "the rest stays, one [GPU_AMD]: \(merged.debugDescription)")

        // A file an earlier Nightforge wrote (AMD only) gets the others added, and none twice.
        let earlier = fresh(work, "unreal-earlier")
        write("MZ", to: earlier.appendingPathComponent("Game/Binaries/Win64/Game-Win64-Shipping.exe"))
        let earlierFile = earlier.appendingPathComponent("Game/Saved/Config/Windows/Hardware.ini")
        write("[GPU_AMD]\n!Blacklist=ClearArray\n!DriverDenyList=ClearArray\n\n[GPU_AMD Windows]\n!Blacklist=ClearArray\n!DriverDenyList=ClearArray\n", to: earlierFile)
        Engine.clearUnrealDriverDenyList(installDir: earlier)
        let upgraded = text(earlierFile) ?? ""
        check(upgraded.components(separatedBy: "[GPU_AMD]").count == 2 && upgraded.contains("[GPU_NVIDIA]") && upgraded.contains("[GPU_Intel Windows]")
              && upgraded.components(separatedBy: "!DriverDenyList=ClearArray").count == 7, "an AMD-only file is completed: \(upgraded.debugDescription)")

        // Unreal 4 keeps its saved files in WindowsNoEditor once it has run.
        let old = fresh(work, "unreal-4")
        write("MZ", to: old.appendingPathComponent("Game/Binaries/Win64/Game-Win64-Shipping.exe"))
        write("", to: old.appendingPathComponent("Game/Saved/Config/WindowsNoEditor/Engine.ini"))
        Engine.clearUnrealDriverDenyList(installDir: old)
        check(text(old.appendingPathComponent("Game/Saved/Config/WindowsNoEditor/Engine.ini"))?.contains("r.WarnOfBadDrivers=0") == true,
              "Unreal 4: the check off in its Engine.ini too")
        check(text(old.appendingPathComponent("Game/Saved/Config/WindowsNoEditor/Hardware.ini"))?.contains("!Blacklist=ClearArray") == true
              && fm.fileExists(atPath: old.appendingPathComponent("Game/Saved/Config/Windows/Hardware.ini").path), "Unreal 4: its folder as well")

        // Games that aren't Unreal are left alone; so is a project's program that isn't the shipping one.
        let other = fresh(work, "not-unreal")
        write("MZ", to: other.appendingPathComponent("Game.exe"))
        write("MZ", to: other.appendingPathComponent("Game/Binaries/Win64/Launcher.exe"))
        write("MZ", to: other.appendingPathComponent("Unity/Game_Data/x.exe"))
        Engine.clearUnrealDriverDenyList(installDir: other)
        let leftovers = (fm.enumerator(atPath: other.path)?.allObjects as? [String] ?? []).filter { $0.contains("Hardware.ini") }
        let engines = (fm.enumerator(atPath: other.path)?.allObjects as? [String] ?? []).filter { $0.contains("Engine.ini") }
        check(Engine.unrealProjects(in: other).isEmpty && leftovers.isEmpty && engines.isEmpty, "no Unreal, no file: \(leftovers + engines)")

        // Two projects in one folder (a game and its benchmark), both done.
        let two = fresh(work, "two-projects")
        write("MZ", to: two.appendingPathComponent("A/Binaries/Win64/A-Win64-Shipping.exe"))
        write("MZ", to: two.appendingPathComponent("B/Binaries/Win64/B-Win64-Shipping.exe"))
        Engine.clearUnrealDriverDenyList(installDir: two)
        check(Engine.unrealProjects(in: two).map(\.lastPathComponent) == ["A", "B"]
              && ["A", "B"].allSatisfy { text(two.appendingPathComponent("\($0)/Saved/Config/Windows/Hardware.ini")) != nil }, "both projects")

        // Hogwarts Legacy (9.11.2026): its program isn't "-Shipping" but Unreal's Engine/Binaries lies beside
        // it, and it reads the player's files from AppData/Local/HogwartsLegacy, not from the game folder.
        let hogwarts = fresh(work, "unreal-appdata")
        for exe in ["HogwartsLegacy.exe", "Phoenix/Binaries/Win64/HogwartsLegacy.exe", "Engine/Binaries/Win64/CrashReportClient.exe"] {
            write("MZ", to: hogwarts.appendingPathComponent(exe))
        }
        let project = hogwarts.appendingPathComponent("Phoenix")
        check(Engine.unrealProjects(in: hogwarts).map(\.lastPathComponent) == ["Phoenix"], "beside Engine/Binaries any program makes a project: \(Engine.unrealProjects(in: hogwarts))")
        check(Engine.unrealSavedNames(project) == ["HogwartsLegacy", "Phoenix"], "the program's name first: \(Engine.unrealSavedNames(project))")
        let abzu = fresh(work, "unreal-abzu")
        write("MZ", to: abzu.appendingPathComponent("AbzuGame/Binaries/Win64/AbzuGame-Win64-Shipping.exe"))
        check(Engine.unrealSavedNames(abzu.appendingPathComponent("AbzuGame")) == ["AbzuGame"], "-Win64-Shipping goes, no name twice")
        let prefix = fresh(work, "unreal-prefix")
        let local = prefix.appendingPathComponent("drive_c/users/player/AppData/Local")
        let saved = local.appendingPathComponent("HogwartsLegacy/Saved/Config/WindowsNoEditor/Engine.ini")
        write("[Core.System]\nPaths=x\n", to: saved)
        Engine.clearUnrealDriverDenyList(installDir: hogwarts, prefix: prefix)
        check(text(saved) == "[Core.System]\nPaths=x\n\n[SystemSettings]\nr.WarnOfBadDrivers=0\n", "the player's Engine.ini under AppData: \(text(saved).debugDescription)")
        check(text(local.appendingPathComponent("HogwartsLegacy/Saved/Config/WindowsNoEditor/Hardware.ini"))?.contains("!DriverDenyList=ClearArray") == true,
              "and its Hardware.ini")
        check(!fm.fileExists(atPath: local.appendingPathComponent("Phoenix").path), "no folder under the project's name beside the game's")
        check(text(project.appendingPathComponent("Saved/Config/Windows/Engine.ini"))?.contains("r.WarnOfBadDrivers=0") == true, "the game folder as before")

        // Before the first start: the folder under the program's name for this Mac's user, Unreal 4's and 5's.
        let first = fresh(work, "unreal-prefix-first")
        let firstLocal = first.appendingPathComponent("drive_c/users/\(NSUserName())/AppData/Local")
        try? fm.createDirectory(at: firstLocal, withIntermediateDirectories: true)
        Engine.clearUnrealDriverDenyList(installDir: hogwarts, prefix: first)
        check(["Windows", "WindowsNoEditor"].allSatisfy {
            text(firstLocal.appendingPathComponent("HogwartsLegacy/Saved/Config/\($0)/Engine.ini")) == "[SystemSettings]\nr.WarnOfBadDrivers=0\n"
        }, "a first start gets both folders")
        // A prefix begun with winecx: its user is "crossover", and the first start looks there, not under this Mac's.
        let winecx = fresh(work, "unreal-prefix-winecx")
        let winecxLocal = winecx.appendingPathComponent("drive_c/users/crossover/AppData/Local")
        try? fm.createDirectory(at: winecxLocal, withIntermediateDirectories: true)
        Engine.clearUnrealDriverDenyList(installDir: hogwarts, prefix: winecx)
        check(["Windows", "WindowsNoEditor"].allSatisfy {
            text(winecxLocal.appendingPathComponent("HogwartsLegacy/Saved/Config/\($0)/Engine.ini")) == "[SystemSettings]\nr.WarnOfBadDrivers=0\n"
        }, "a first start in a prefix begun with winecx too")
        // A Config folder without the game's own yet (its crash reporter's, 24.12.2026) says nothing about Unreal 4 or 5: both.
        let reporter = fresh(work, "unreal-prefix-reporter")
        let reporterConfig = reporter.appendingPathComponent("drive_c/users/player/AppData/Local/HogwartsLegacy/Saved/Config")
        write("x", to: reporterConfig.appendingPathComponent("CrashReportClient/log.txt"))
        Engine.clearUnrealDriverDenyList(installDir: hogwarts, prefix: reporter)
        check(["Windows", "WindowsNoEditor"].allSatisfy { text(reporterConfig.appendingPathComponent("\($0)/Engine.ini"))?.contains("r.WarnOfBadDrivers=0") == true },
              "a Config folder the game hasn't written to: both folders")
        let noUser = fresh(work, "unreal-prefix-none")
        Engine.clearUnrealDriverDenyList(installDir: hogwarts, prefix: noUser)
        check(!fm.fileExists(atPath: noUser.appendingPathComponent("drive_c").path), "a prefix without the user's folder gets nothing")
    }

    // MARK: In the engine's list

    static func build() {
        guard let list = manifest(d3dmetal: "3.0"), let component = list.component("d3dmetal"), let engine = list.component("winecx") else {
            check(false, "no component to build with")
            return
        }
        let with = EngineBuild(engine: engine, graphics: [], d3dMetal: "apple-3.0", stamp: "s")
        check(with.version(of: "d3dmetal") == "apple-3.0" && with.graphics == ["d3dmetal@apple-3.0"],
              "a build holds the D3DMetal it carries, imported or not: \(with.graphics)")
        let without = EngineBuild(engine: engine, graphics: [], stamp: "s")
        check(without.version(of: "d3dmetal") == nil && without.graphics.isEmpty, "none: none")
        check(EngineBuild(engine: engine, graphics: [], d3dMetal: "4.0b3", stamp: "s") != EngineBuild(engine: engine, graphics: [], d3dMetal: "3.0", stamp: "s"),
              "another D3DMetal is another build")
    }
}
