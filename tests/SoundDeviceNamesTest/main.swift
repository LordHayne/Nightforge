import Foundation

/// The rule for the names of sound devices that aren't connected (SoundDeviceNames), on a system.reg as Wine writes it.
@main
struct SoundDeviceNamesTest {
    nonisolated(unsafe) static var failures = 0

    static func check(_ what: String, _ ok: Bool) {
        print("\(ok ? "✓" : "✗") \(what)")
        if !ok { failures += 1 }
    }

    static let root = "Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\MMDevices\\\\Audio\\\\"

    static func wrapped(_ name: String, _ kind: String, _ times: Int) -> String {
        String(repeating: kind + " (", count: times) + name + String(repeating: ")", count: times)
    }

    static func device(_ flow: String, _ id: String, kind: String, name: String, times: Int, state: Int = 4) -> String {
        """
        [\(root)\(flow)\\\\{\(id)}] 1798171341
        #time=1dc7567a5e1f3a2
        "DeviceState"=dword:0000000\(state)

        [\(root)\(flow)\\\\{\(id)}\\\\Properties] 1798171341
        #time=1dc7567a5e1f3a2
        "{026E516E-B814-414B-83CD-856D6FEF4822},2"="\(wrapped(name, kind, times - 1))"
        "{1DA5D803-D492-4EDD-8C23-E0C0FFEE7F0E},0"=dword:00000001
        "{A45C254E-DF1C-4EFD-8020-67D146A850E0},14"="\(wrapped(name, kind, times))"
        "{A45C254E-DF1C-4EFD-8020-67D146A850E0},2"="\(kind)"


        """
    }

    static func main() {
        let registry = "WINE REGISTRY Version 2\n;; All keys relative to REGISTRY\\\\Machine\n\n"
            + device("Render", "AAAA", kind: "Speakers", name: "Wohnzimmer (Köln)", times: 775)
            + device("Render", "BBBB", kind: "Speakers", name: "MacBook Pro-Lautsprecher", times: 1, state: 1)
            + device("Render", "CCCC", kind: "Speakers", name: "AVR", times: 8)
            + device("Capture", "DDDD", kind: "Microphone", name: "Headset", times: 9)
            + "[Software\\\\Other\\\\Properties] 1798171341\n"
            + "\"{A45C254E-DF1C-4EFD-8020-67D146A850E0},14\"=\"\(wrapped("x", "Speakers", 40))\"\n"
            + "\"{A45C254E-DF1C-4EFD-8020-67D146A850E0},2\"=\"Speakers\"\n"

        let plain = root.replacingOccurrences(of: "\\\\", with: "\\")
        let keys = SoundDeviceNames.nested(in: registry)
        check("the grown names are found, of outputs and microphones", keys == [plain + "Render\\{AAAA}\\Properties", plain + "Capture\\{DDDD}\\Properties"])
        check("a connected device's right name and a short nesting stay", !keys.contains { $0.contains("BBBB") || $0.contains("CCCC") })
        check("nothing outside the sound devices", !keys.contains { $0.contains("Other") })
        check("an empty registry has none", SoundDeviceNames.nested(in: "").isEmpty)

        check("a right name is one level", SoundDeviceNames.depth(of: "Speakers (AVR)", kind: "Speakers") == 1)
        check("brackets of the name's own don't count", SoundDeviceNames.depth(of: "Speakers (TV (Speakers (2)))", kind: "Speakers") == 1)
        check("without a kind nothing counts", SoundDeviceNames.depth(of: " ( ( (", kind: "") == 0)

        let body = SoundDeviceNames.removal(of: [keys.first ?? ""])
        check("regedit is told to forget both names, and nothing else", body == """
            [HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows\\CurrentVersion\\MMDevices\\Audio\\Render\\{AAAA}\\Properties]
            "{A45C254E-DF1C-4EFD-8020-67D146A850E0},14"=-
            "{026E516E-B814-414B-83CD-856D6FEF4822},2"=-
            """)
        check("only ASCII, as a REGEDIT4 file needs it", body.utf8.allSatisfy { $0 < 128 })

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("sound-names-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("system.reg")
        var ran: [String] = []
        try? registry.write(to: file, atomically: true, encoding: .utf8)
        SoundDeviceNames.tidy(registry: file) { ran.append($0); return true }
        check("one regedit for all of them", ran.count == 1 && ran[0].components(separatedBy: "=-").count == 5)
        try? device("Render", "CCCC", kind: "Speakers", name: "AVR", times: 2).write(to: file, atomically: true, encoding: .utf8)
        SoundDeviceNames.tidy(registry: file) { ran.append($0); return true }
        check("no regedit without a grown name", ran.count == 1)
        SoundDeviceNames.tidy(registry: folder.appendingPathComponent("none")) { ran.append($0); return true }
        check("no regedit without a registry", ran.count == 1)

        // A real one has 100,000 lines: read at every start of Steam.
        let big = String(repeating: "\"Value\"=\"Some text that a registry holds, about this long\"\n", count: 100_000) + registry
        let began = Date()
        let found = SoundDeviceNames.nested(in: big).count
        let took = Date().timeIntervalSince(began)
        check("a big registry takes well under a second (\(Int(took * 1000)) ms)", found == 2 && took < 1)

        print(failures == 0 ? "All good" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
