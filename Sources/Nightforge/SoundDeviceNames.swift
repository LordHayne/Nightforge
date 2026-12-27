import Foundation

/// The names Wine keeps of sound devices that aren't connected. winecx reads each at every start of a program that opens
/// sound and puts "Speakers (…)" around it once more: after two months a headset's name was 775 levels deep, 10,000
/// characters (25.12.2026). God of War Ragnarök asks for these names, and Wine warns that a program may crash over them.
///
/// Remedy: the name goes. Wine leaves out a device without one, and writes the right name again once it's connected (tried in
/// a prefix of its own, 25.12.2026). The device's ID stays, so a choice of output keeps its device.
enum SoundDeviceNames {
    /// Levels a name may have before it's worth a regedit: a day's play adds about thirty.
    static let depthAllowed = 8

    private static let devices = "[Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\MMDevices\\\\Audio\\\\"
    /// "Speakers" or "Microphone" (PKEY_Device_DeviceDesc), what Wine puts around the name.
    private static let kind = "{A45C254E-DF1C-4EFD-8020-67D146A850E0},2"
    /// PKEY_Device_FriendlyName: what Wine reads back at the next start, and what a game is told.
    private static let fullName = "{A45C254E-DF1C-4EFD-8020-67D146A850E0},14"
    /// PKEY_DeviceInterface_FriendlyName: the same name, one level less.
    private static let plainName = "{026E516E-B814-414B-83CD-856D6FEF4822},2"

    /// The registry keys (below HKEY_LOCAL_MACHINE) whose name is nested deeper than `allowed`, from the prefix's system.reg.
    static func nested(in registry: String, allowed: Int = depthAllowed) -> [String] {
        var found: [String] = []
        var key: String?
        var kindHere: String?, nameHere: String?
        func close() {
            if let key, let kindHere, let nameHere, depth(of: nameHere, kind: kindHere) > allowed { found.append(key) }
            (key, kindHere, nameHere) = (nil, nil, nil)
        }
        for line in registry.utf8.split(separator: UInt8(ascii: "\n")) {
            if line.first == UInt8(ascii: "[") {
                close()
                guard line.starts(with: devices.utf8), let end = line.lastIndex(of: UInt8(ascii: "]")) else { continue }
                let name = String(line[line.index(after: line.startIndex)..<end]) ?? ""
                key = name.isEmpty ? nil : name.replacingOccurrences(of: "\\\\", with: "\\")
            } else if key != nil, let text = String(line) {
                if let value = value(kind, in: text) { kindHere = value }
                if let value = value(fullName, in: text) { nameHere = value }
            }
        }
        close()
        return found
    }

    /// How often `kind` stands around the name: 1 for "Speakers (AVR)", 3 for "Speakers (Speakers (Speakers (AVR)))".
    static func depth(of name: String, kind: String) -> Int {
        guard !kind.isEmpty else { return 0 }
        var rest = name[...], depth = 0
        while rest.hasPrefix(kind + " (") {
            depth += 1
            rest = rest.dropFirst(kind.count + 2)
        }
        return depth
    }

    /// What regedit takes to make Wine forget the names of `keys`.
    static func removal(of keys: [String]) -> String {
        keys.map { "[HKEY_LOCAL_MACHINE\\\($0)]\n\"\(fullName)\"=-\n\"\(plainName)\"=-" }.joined(separator: "\n\n")
    }

    /// Takes the grown names out of the prefix, in a session that runs: a regedit that began one would leave AVX out of it
    /// (WineSessionStart). Reads a file of a few MB and may wait for regedit: never on the main thread.
    static func tidy(registry: URL = Engine.prefix.appendingPathComponent("system.reg"), run: (String) -> Bool) {
        guard let text = try? String(contentsOf: registry, encoding: .utf8) else { return }
        let keys = nested(in: text)
        guard !keys.isEmpty else { return }
        GameLog.note(run(removal(of: keys))
            ? "Sound devices not connected: \(keys.count) names had grown with every start, Wine writes them anew when they come back"
            : "Sound devices not connected: \(keys.count) names have grown, and regedit didn't take them out")
    }

    private static func value(_ name: String, in line: String) -> String? {
        let start = "\"\(name)\"=\""
        guard line.hasPrefix(start), line.hasSuffix("\"") else { return nil }
        return String(line.dropFirst(start.count).dropLast())
    }
}
