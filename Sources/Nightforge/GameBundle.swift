import Foundation

/// "Nightforge Game.app", the bundle Wine's loader runs from (Engine.installGameBundle): laid down piece by piece, and what's
/// already right isn't touched.
///
/// That matters for the start of every game. Rosetta keeps its translation of a library, but knows it again only while the
/// file's metadata stay as they were, and a hard link made or removed changes them. The bundle used to be built anew each time
/// the engine was made ready – Direct3D's files in it are symbolic links, whose copies never have the original's number, so it
/// always counted as outdated – and the next game waited 5.5 s for winemetal.so to be translated again (22.12.2026: a copy
/// took 5.75 s to load, then 0.00 s, after a new hard link 5.53 s).
enum GameBundle {
    /// What belongs at a place in the bundle.
    enum Piece: Equatable {
        /// The same file as this one of the engine's.
        case hardLink(String)
        case symbolicLink(String)
    }

    /// Lays the bundle for the engine in `root` (…/Resources/wine). Returns what had to be changed, by path in the bundle.
    @discardableResult
    static func lay(root: URL, name: String, info: [String: Any], icon: URL?) throws -> [String] {
        let fm = FileManager.default
        let unix = root.appendingPathComponent("lib/wine/\(WineFolders.unix)", isDirectory: true)
        let bundle = root.appendingPathComponent(name, isDirectory: true)
        let macOS = bundle.appendingPathComponent("Contents/MacOS", isDirectory: true)
        let resources = bundle.appendingPathComponent("Contents/Resources", isDirectory: true)
        // Read before anything is touched: without the engine's files there's no bundle to lay.
        let loader = try loaderPieces(unix: unix)
        let outer = try outerPieces(lib: root.appendingPathComponent("lib", isDirectory: true))
        let vulkanDriver = resources.appendingPathComponent("vulkan/icd.d/MoltenVK_icd.json")
        try fm.createDirectory(at: macOS, withIntermediateDirectories: true)
        try fm.createDirectory(at: vulkanDriver.deletingLastPathComponent(), withIntermediateDirectories: true)

        var changed = try lay(loader, in: macOS, keeping: []).map { "Contents/MacOS/" + $0 }
        changed += try lay(outer, in: bundle, keeping: ["Contents"])
        // Inside an app bundle the Vulkan loader looks for drivers in Contents/Resources only.
        // Without MoltenVK there, Steam's browser loops on failing to draw and never takes
        // a game launch.
        let driver: [String: Any] = [
            "file_format_version": "1.0.0",
            "ICD": [
                "library_path": root.appendingPathComponent("lib/libMoltenVK.dylib").path,
                "api_version": "1.4.0",
                "is_portability_driver": true,
            ],
        ]
        if !same((try? Data(contentsOf: vulkanDriver)).flatMap { try? JSONSerialization.jsonObject(with: $0) }, driver) {
            try JSONSerialization.data(withJSONObject: driver, options: .prettyPrinted).write(to: vulkanDriver)
            changed.append("Contents/Resources/vulkan/icd.d/MoltenVK_icd.json")
        }
        let iconFile = resources.appendingPathComponent("AppIcon.icns")
        if let icon, !fm.contentsEqual(atPath: icon.path, andPath: iconFile.path) {
            try? fm.removeItem(at: iconFile)
            try fm.copyItem(at: icon, to: iconFile)
            changed.append("Contents/Resources/AppIcon.icns")
        }
        // Last: with it, macOS takes the folder for an app.
        let infoFile = bundle.appendingPathComponent("Contents/Info.plist")
        if !same((try? Data(contentsOf: infoFile)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) }, info) {
            try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: infoFile)
            changed.append("Contents/Info.plist")
        }
        return changed
    }

    /// The loader's folder, and Wine's other folders next to it, where it looks for them.
    private static func loaderPieces(unix: URL) throws -> [String: Piece] {
        var pieces: [String: Piece] = [WineFolders.unix: .symbolicLink(".")]
        for arch in [WineFolders.windows, WineFolders.windows32] { pieces[arch] = .symbolicLink("../../../lib/wine/\(arch)") }
        for name in try FileManager.default.contentsOfDirectory(atPath: unix.path) {
            let path = unix.appendingPathComponent(name).path
            switch kind(path) {
            // Direct3D's, "../../external/…": from the bundle's folder that leads to the same place (`outerPieces`).
            case .typeSymbolicLink?: pieces[name] = .symbolicLink(try FileManager.default.destinationOfSymbolicLink(atPath: path))
            case .typeDirectory?: pieces[name] = .symbolicLink("../../../lib/wine/\(WineFolders.unix)/\(name)")
            default: pieces[name] = .hardLink(path)
            }
        }
        return pieces
    }

    /// Libraries are found at @loader_path/../../, i.e. the bundle folder itself.
    private static func outerPieces(lib: URL) throws -> [String: Piece] {
        var pieces: [String: Piece] = ["bin": .symbolicLink("../bin"), "share": .symbolicLink("../share")]
        for name in try FileManager.default.contentsOfDirectory(atPath: lib.path) where name != "wine" { pieces[name] = .symbolicLink("../lib/\(name)") }
        return pieces
    }

    /// Makes `folder` hold exactly `pieces`, and `keeping` as it is. Returns the names it changed.
    private static func lay(_ pieces: [String: Piece], in folder: URL, keeping: Set<String>) throws -> [String] {
        let fm = FileManager.default
        var changed: [String] = []
        for name in try fm.contentsOfDirectory(atPath: folder.path) where pieces[name] == nil && !keeping.contains(name) {
            try fm.removeItem(at: folder.appendingPathComponent(name))
            changed.append(name)
        }
        for (name, piece) in pieces {
            let target = folder.appendingPathComponent(name).path
            guard !isLaid(piece, at: target) else { continue }
            if kind(target) != nil { try fm.removeItem(atPath: target) }
            switch piece {
            case .hardLink(let original): try fm.linkItem(atPath: original, toPath: target)
            case .symbolicLink(let destination): try fm.createSymbolicLink(atPath: target, withDestinationPath: destination)
            }
            changed.append(name)
        }
        return changed.sorted()
    }

    private static func isLaid(_ piece: Piece, at path: String) -> Bool {
        switch piece {
        case .hardLink(let original):
            guard let number = number(path) else { return false }
            return number == self.number(original)
        case .symbolicLink(let destination):
            return kind(path) == .typeSymbolicLink && (try? FileManager.default.destinationOfSymbolicLink(atPath: path)) == destination
        }
    }

    /// Of the item itself, also where it's a symbolic link; nil when there is none.
    private static func kind(_ path: String) -> FileAttributeType? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.type] as? FileAttributeType
    }

    private static func number(_ path: String) -> Int? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.systemFileNumber] as? Int
    }

    private static func same(_ found: Any?, _ wanted: [String: Any]) -> Bool {
        (found as? NSDictionary)?.isEqual(to: wanted) == true
    }
}
