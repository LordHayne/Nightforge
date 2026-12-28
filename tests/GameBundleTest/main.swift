// Checks that "Nightforge Game.app", the bundle Wine runs from, is laid piece by piece and what's right stays untouched
// (GameBundle), in a made-up engine folder: tests/GameBundleTest/run.sh
import Foundation

@main
struct GameBundleTest {
    static var failures = 0
    static let fm = FileManager.default

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let name = "Nightforge Game.app"
    static let info: [String: Any] = ["CFBundleExecutable": "wine", "CFBundleIdentifier": "test.game", "LSSupportsGameMode": true]
    static let direct3D = ["d3d11.so", "d3d12.so", "dxgi.so"]

    static func main() throws {
        TestDefaults.useWorkFolder()
        let work = fm.temporaryDirectory.appendingPathComponent("game-bundle-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: work) }
        try fresh(engine(work.appendingPathComponent("fresh")))
        try untouched(engine(work.appendingPathComponent("untouched")))
        try earlier(engine(work.appendingPathComponent("earlier")))
        try changes(engine(work.appendingPathComponent("changes")))
        try repairs(engine(work.appendingPathComponent("repairs")))
        try broken(work.appendingPathComponent("broken"))
        wiring()
        if failures == 0 { print("✓ GameBundle: all checks passed") }
        exit(failures == 0 ? 0 : 1)
    }

    /// An engine as winecx has it: Wine's libraries, Direct3D's as symbolic links into D3DMetal, a folder, the other libraries.
    static func engine(_ root: URL) throws -> URL {
        let unix = root.appendingPathComponent("lib/wine/x86_64-unix", isDirectory: true)
        for folder in ["bin", "share", "lib/external", "lib/gstreamer-1.0", "lib/wine/x86_64-windows", "lib/wine/i386-windows", "lib/wine/x86_64-unix/fonts"] {
            try fm.createDirectory(at: root.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        for file in ["wine", "ntdll.so", "winemetal.so", "win32u.so"] { try Data(file.utf8).write(to: unix.appendingPathComponent(file)) }
        for file in ["lib/libMoltenVK.dylib", "lib/external/libd3dshared.dylib", "icon.icns"] { try Data(file.utf8).write(to: root.appendingPathComponent(file)) }
        for file in direct3D { try fm.createSymbolicLink(atPath: unix.appendingPathComponent(file).path, withDestinationPath: "../../external/libd3dshared.dylib") }
        return root
    }

    static func lay(_ root: URL, info: [String: Any] = info) throws -> [String] {
        usleep(20_000)  // a change now shows in the times
        return try GameBundle.lay(root: root, name: name, info: info, icon: root.appendingPathComponent("icon.icns"))
    }

    /// Number, last change of the metadata, and how many names a file has: what Rosetta knows it by, and more.
    static func state(_ path: String) -> String {
        var info = stat()
        guard lstat(path, &info) == 0 else { return "none" }
        return "\(info.st_ino) \(info.st_ctimespec.tv_sec).\(info.st_ctimespec.tv_nsec) \(info.st_nlink)"
    }

    /// Of everything below `root`, symbolic links not followed.
    static func states(_ root: URL) -> [String: String] {
        var all: [String: String] = [:]
        for case let path as String in fm.enumerator(atPath: root.path)! { all[path] = state(root.appendingPathComponent(path).path) }
        return all
    }

    static func differing(_ before: [String: String], _ after: [String: String]) -> [String] {
        Set(before.keys).union(after.keys).filter { before[$0] != after[$0] }.sorted()
    }

    static func number(_ url: URL) -> String { String(state(url.path).split(separator: " ").first ?? "") }
    static func destination(_ url: URL) -> String? { try? fm.destinationOfSymbolicLink(atPath: url.path) }

    static func fresh(_ root: URL) throws {
        let changed = try lay(root), bundle = root.appendingPathComponent(name), macOS = bundle.appendingPathComponent("Contents/MacOS")
        let unix = root.appendingPathComponent("lib/wine/x86_64-unix")
        for file in ["wine", "ntdll.so", "winemetal.so", "win32u.so"] {
            check(number(macOS.appendingPathComponent(file)) == number(unix.appendingPathComponent(file)), "\(file): the engine's own file")
        }
        for file in direct3D {
            check(destination(macOS.appendingPathComponent(file)) == "../../external/libd3dshared.dylib", "\(file): a link as in the engine")
            check((try? String(contentsOf: macOS.appendingPathComponent(file), encoding: .utf8)) == "lib/external/libd3dshared.dylib", "\(file): leads to D3DMetal from the bundle too")
        }
        check(destination(macOS.appendingPathComponent("fonts")) == "../../../lib/wine/x86_64-unix/fonts", "a folder is linked back")
        check(destination(macOS.appendingPathComponent("x86_64-unix")) == ".", "Wine finds its Unix folder")
        check(destination(macOS.appendingPathComponent("x86_64-windows")) == "../../../lib/wine/x86_64-windows"
              && destination(macOS.appendingPathComponent("i386-windows")) == "../../../lib/wine/i386-windows", "and the Windows ones")
        for (link, target) in ["bin": "../bin", "share": "../share", "libMoltenVK.dylib": "../lib/libMoltenVK.dylib", "external": "../lib/external", "gstreamer-1.0": "../lib/gstreamer-1.0"] {
            check(destination(bundle.appendingPathComponent(link)) == target, "\(link) beside Contents")
        }
        check(!fm.fileExists(atPath: bundle.appendingPathComponent("wine").path), "lib/wine isn't linked there")
        let plist = NSDictionary(contentsOf: bundle.appendingPathComponent("Contents/Info.plist"))
        check(plist?.isEqual(to: info) == true, "Info.plist")
        let driver = (try? Data(contentsOf: bundle.appendingPathComponent("Contents/Resources/vulkan/icd.d/MoltenVK_icd.json"))).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        check((driver?["ICD"] as? [String: Any])?["library_path"] as? String == root.appendingPathComponent("lib/libMoltenVK.dylib").path, "MoltenVK's place")
        check(fm.fileExists(atPath: bundle.appendingPathComponent("Contents/Resources/AppIcon.icns").path), "the icon")
        check(changed.contains("Contents/Info.plist") && changed.contains("Contents/MacOS/winemetal.so") && changed.contains("bin"), "it says what it did: \(changed)")
    }

    /// The point of it all: the second time nothing changes, no metadata of any file, so Rosetta knows them all again.
    static func untouched(_ root: URL) throws {
        _ = try lay(root)
        let before = states(root)
        for round in 1...3 {
            let changed = try lay(root)
            check(changed.isEmpty, "round \(round): nothing to do, said \(changed)")
        }
        check(differing(before, states(root)).isEmpty, "nothing touched, but: \(differing(before, states(root)))")
    }

    /// A bundle as Nightforge 0.3.x built it: right as it is, so the first start of the new version leaves it alone.
    static func earlier(_ root: URL) throws {
        let bundle = root.appendingPathComponent(name), macOS = bundle.appendingPathComponent("Contents/MacOS"), unix = root.appendingPathComponent("lib/wine/x86_64-unix")
        let icd = bundle.appendingPathComponent("Contents/Resources/vulkan/icd.d")
        try fm.createDirectory(at: macOS, withIntermediateDirectories: true)
        try fm.createDirectory(at: icd, withIntermediateDirectories: true)
        for file in try fm.contentsOfDirectory(atPath: unix.path) where file != "fonts" { try fm.linkItem(at: unix.appendingPathComponent(file), to: macOS.appendingPathComponent(file)) }
        try fm.createSymbolicLink(atPath: macOS.appendingPathComponent("fonts").path, withDestinationPath: "../../../lib/wine/x86_64-unix/fonts")
        try fm.createSymbolicLink(atPath: macOS.appendingPathComponent("x86_64-unix").path, withDestinationPath: ".")
        for arch in ["x86_64-windows", "i386-windows"] { try fm.createSymbolicLink(atPath: macOS.appendingPathComponent(arch).path, withDestinationPath: "../../../lib/wine/\(arch)") }
        for item in ["bin", "share"] { try fm.createSymbolicLink(atPath: bundle.appendingPathComponent(item).path, withDestinationPath: "../\(item)") }
        for item in try fm.contentsOfDirectory(atPath: root.appendingPathComponent("lib").path) where item != "wine" {
            try fm.createSymbolicLink(atPath: bundle.appendingPathComponent(item).path, withDestinationPath: "../lib/\(item)")
        }
        let driver: [String: Any] = ["ICD": ["is_portability_driver": true, "api_version": "1.4.0", "library_path": root.appendingPathComponent("lib/libMoltenVK.dylib").path],
                                     "file_format_version": "1.0.0"]
        try JSONSerialization.data(withJSONObject: driver).write(to: icd.appendingPathComponent("MoltenVK_icd.json"))
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: bundle.appendingPathComponent("Contents/Info.plist"))
        try fm.copyItem(at: root.appendingPathComponent("icon.icns"), to: bundle.appendingPathComponent("Contents/Resources/AppIcon.icns"))
        // Why it was built anew every time: the copy of a symbolic link is a file of its own.
        check(number(macOS.appendingPathComponent("d3d11.so")) != number(unix.appendingPathComponent("d3d11.so")), "a symbolic link's copy has a number of its own")
        let before = states(root), changed = try lay(root)
        check(changed.isEmpty && differing(before, states(root)).isEmpty, "an earlier version's bundle stays: \(changed) \(differing(before, states(root)))")
    }

    static func changes(_ root: URL) throws {
        _ = try lay(root)
        let unix = root.appendingPathComponent("lib/wine/x86_64-unix"), macOS = root.appendingPathComponent(name + "/Contents/MacOS")
        func libraries() -> [String: String] { states(unix).filter { $0.key != "winemetal.so" } }
        // New graphics: one library replaced. The others keep their translation.
        var others = libraries()
        try fm.removeItem(at: unix.appendingPathComponent("winemetal.so"))
        try Data("new".utf8).write(to: unix.appendingPathComponent("winemetal.so"))
        var changed = try lay(root)
        check(changed == ["Contents/MacOS/winemetal.so"], "new graphics: that library alone, said \(changed)")
        check((try? String(contentsOf: macOS.appendingPathComponent("winemetal.so"), encoding: .utf8)) == "new", "the new one")
        check(differing(others, libraries()).isEmpty, "the others untouched: \(differing(others, libraries()))")
        // Another D3DMetal: links lead elsewhere, one is a file now, one is gone, one is new.
        others = states(unix).filter { !$0.key.hasPrefix("d") }
        for file in direct3D { try fm.removeItem(at: unix.appendingPathComponent(file)) }
        try fm.createSymbolicLink(atPath: unix.appendingPathComponent("d3d11.so").path, withDestinationPath: "../../external/four/libd3dshared.dylib")
        try Data("file".utf8).write(to: unix.appendingPathComponent("d3d12.so"))
        try fm.createSymbolicLink(atPath: unix.appendingPathComponent("d3d10.so").path, withDestinationPath: "../../external/libd3dshared.dylib")
        changed = try lay(root)
        check(Set(changed) == Set(["d3d10.so", "d3d11.so", "d3d12.so", "dxgi.so"].map { "Contents/MacOS/" + $0 }), "another D3DMetal: \(changed)")
        check(destination(macOS.appendingPathComponent("d3d11.so")) == "../../external/four/libd3dshared.dylib" && destination(macOS.appendingPathComponent("d3d12.so")) == nil
              && state(macOS.appendingPathComponent("dxgi.so").path) == "none", "each as the engine has it")
        check(differing(others, states(unix).filter { !$0.key.hasPrefix("d") }).isEmpty, "Wine's own untouched")
        // A library folder comes and goes beside Contents.
        try fm.createDirectory(at: root.appendingPathComponent("lib/gptk-video"), withIntermediateDirectories: true)
        try fm.removeItem(at: root.appendingPathComponent("lib/gstreamer-1.0"))
        check(try lay(root) == ["gptk-video", "gstreamer-1.0"], "the libraries beside Contents follow")
        // What a new version of Nightforge says about the bundle arrives, without the libraries being touched.
        let before = states(unix)
        check(try lay(root, info: info.merging(["LSSupportsGameMode": false]) { $1 }) == ["Contents/Info.plist"], "a changed Info.plist alone")
        try Data("other".utf8).write(to: root.appendingPathComponent("icon.icns"))
        check(try lay(root, info: info.merging(["LSSupportsGameMode": false]) { $1 }) == ["Contents/Resources/AppIcon.icns"], "a changed icon alone")
        check(differing(before, states(unix)).isEmpty, "no library touched for either")
        check(try lay(root, info: info.merging(["LSSupportsGameMode": false]) { $1 }).isEmpty, "then all is right")
    }

    static func repairs(_ root: URL) throws {
        _ = try lay(root)
        let bundle = root.appendingPathComponent(name), macOS = bundle.appendingPathComponent("Contents/MacOS"), unix = root.appendingPathComponent("lib/wine/x86_64-unix")
        let driver = bundle.appendingPathComponent("Contents/Resources/vulkan/icd.d/MoltenVK_icd.json")
        // Cut off halfway: the driver's file is broken, a library is missing, Info.plist too, something doesn't belong there.
        try Data("{".utf8).write(to: driver)
        try fm.removeItem(at: macOS.appendingPathComponent("ntdll.so"))
        try fm.removeItem(at: bundle.appendingPathComponent("Contents/Info.plist"))
        try Data().write(to: macOS.appendingPathComponent("left-over.so"))
        try fm.createDirectory(at: bundle.appendingPathComponent("stray"), withIntermediateDirectories: true)
        try fm.createDirectory(at: bundle.appendingPathComponent("Contents/Resources/vulkan/implicit_layer.d"), withIntermediateDirectories: true)
        let changed = try lay(root)
        check(Set(changed) == ["Contents/MacOS/left-over.so", "Contents/MacOS/ntdll.so", "stray", "Contents/Resources/vulkan/icd.d/MoltenVK_icd.json", "Contents/Info.plist"], "each piece mended: \(changed)")
        check(number(macOS.appendingPathComponent("ntdll.so")) == number(unix.appendingPathComponent("ntdll.so")), "ntdll.so is back")
        check(fm.fileExists(atPath: bundle.appendingPathComponent("Contents/Resources/vulkan/implicit_layer.d").path), "Nightforge's Vulkan layer stays")
        check(try lay(root).isEmpty, "and then all is right")
        // A copy of the engine (EngineRollback): every library is a file of its own there.
        let copy = root.deletingLastPathComponent().appendingPathComponent("copy")
        try fm.copyItem(at: root, to: copy)
        _ = try lay(copy)
        for file in ["wine", "ntdll.so", "winemetal.so"] {
            check(number(copy.appendingPathComponent(name + "/Contents/MacOS/" + file)) == number(copy.appendingPathComponent("lib/wine/x86_64-unix/" + file)), "\(file) of a copied engine is its own")
        }
        let own = (try? Data(contentsOf: copy.appendingPathComponent(name + "/Contents/Resources/vulkan/icd.d/MoltenVK_icd.json"))).flatMap { String(data: $0, encoding: .utf8) } ?? ""
        check(own.replacingOccurrences(of: "\\/", with: "/").contains(copy.path), "and its MoltenVK")
        check(number(macOS.appendingPathComponent("wine")) == number(unix.appendingPathComponent("wine")), "the original's stays")
    }

    static func broken(_ root: URL) throws {
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        check((try? lay(root)) == nil, "no engine: no bundle")
        check(!fm.fileExists(atPath: root.appendingPathComponent(name).path), "and nothing half of one")
    }

    static func wiring() {
        let engine = (try? String(contentsOfFile: "Sources/Nightforge/Engine.swift", encoding: .utf8)) ?? ""
        let body = engine.range(of: "static func installGameBundle(").map { String(engine[$0.lowerBound...].prefix(2600)) } ?? ""
        check(body.contains("GameBundle.lay(root: root"), "the engine lays its bundle piece by piece")
        let first = body.range(of: "changed = try lay()"), removal = body.range(of: "removeItem(at: bundle)")
        check(first != nil && removal != nil && first!.lowerBound < removal!.lowerBound, "and starts from nothing only when that fails")
    }
}
