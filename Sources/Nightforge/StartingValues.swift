import Foundation
import IOKit

/// A profile's starting values for a game's own settings file (GameProfile.IniSetting with `once`). Some games pick
/// their graphics level badly on a Mac – God of War Ragnarök, started as on a Steam Deck, began on "Low" on an M5 Pro
/// (23.12.2026) – and the player sees a worse picture than the Mac can draw without knowing why. The profile names the
/// level a Mac of a given size holds, and Nightforge writes it once, before the game's first start with Nightforge.
///
/// What a player chose is never written over: after that first start nothing is written again, whatever came of it; a
/// settings file that is there already stays as it is, unless the profile names what the game itself writes and every
/// one of those values still stands – then the file is copied to Nightforge's Backups folder first. In doubt, nothing.
enum StartingValues {
    /// What a Mac has for a game.
    struct Mac: Equatable {
        /// Apple's generation, 5 for "Apple M5 Pro"; nil where the name tells none.
        var chip: Int?
        var gpuCores: Int?
        var memoryGB: Int

        /// This Mac. Read once: none of it changes while Nightforge runs.
        static let current = Mac(chip: StartingValues.chip(named: ProblemReport.chip), gpuCores: StartingValues.readGPUCores(),
                                 memoryGB: Int(ProcessInfo.processInfo.physicalMemory >> 30))
    }

    /// "Apple M5 Pro" → 5; nil for anything else (an Intel Mac, a name not known yet).
    static func chip(named name: String) -> Int? {
        let words = name.split(separator: " ")
        guard words.count >= 2, words[0] == "Apple", words[1].hasPrefix("M") else { return nil }
        let digits = words[1].dropFirst()
        guard !digits.isEmpty, digits.count <= 2, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(digits)
    }

    /// The graphics cores of Apple's GPU, as its driver says (the IORegistry's "gpu-core-count"); nil where it doesn't.
    static func readGPUCores() -> Int? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AGXAccelerator"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        let value = IORegistryEntryCreateCFProperty(service, "gpu-core-count" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        return (value as? NSNumber)?.intValue
    }

    /// Whether `mac` is the Mac the values are meant for. Each need that is named has to be met; one the Mac doesn't
    /// tell isn't.
    static func fits(_ needs: GameProfile.IniSetting.MacNeeds?, _ mac: Mac) -> Bool {
        guard let needs else { return true }
        if let chip = needs.chip, (mac.chip ?? 0) < chip { return false }
        if let cores = needs.gpuCores, (mac.gpuCores ?? 0) < cores { return false }
        if let memory = needs.memoryGB, mac.memoryGB < memory { return false }
        return true
    }

    /// Whether the screen the game is about to play on is no larger than the one the values were measured at.
    /// `pixels`: the screen as the game sees it (GameResolution.mainScreen), nil where that can't be told.
    static func screenFits(_ needs: GameProfile.IniSetting.MacNeeds?, pixels: Int?) -> Bool {
        guard let most = needs?.maxScreenPixels else { return true }
        guard let pixels, pixels > 0 else { return false }
        return pixels <= most
    }

    /// The one of a profile's `steps` for a settings file that is for this Mac and screen: the first that fits, as the list
    /// has them, the largest Mac first. Without one that fits, the one whose reason goes to the log: the screen's, where a
    /// step is for this Mac but for a smaller screen, else the first step's.
    static func step(among steps: [GameProfile.IniSetting], mac: Mac, screenPixels: Int?) -> GameProfile.IniSetting? {
        let forThisMac = steps.filter { fits($0.mac, mac) }
        return forThisMac.first { screenFits($0.mac, pixels: screenPixels) } ?? forThisMac.first ?? steps.first
    }

    /// A value Nightforge fills in at the start: the frame limit it holds the game to itself (0: none).
    static let frameLimit = "{frameLimit}"

    /// The values with what this start knows filled in. nil when a value is a name in braces this Nightforge doesn't
    /// know (a newer list's): written as it stands it would be a broken line in the game's file.
    static func filled(_ values: [String: String], frameLimit limit: Int) -> [String: String]? {
        var result: [String: String] = [:]
        for (key, value) in values {
            if value == frameLimit {
                result[key] = String(max(limit, 0))
            } else if value.hasPrefix("{"), value.hasSuffix("}"), value.dropFirst().dropLast().allSatisfy({ $0.isASCII && $0.isLetter }) {
                return nil
            } else {
                result[key] = value
            }
        }
        return result
    }

    /// What `[section]` says for `key` in a settings file's text, without a remark the game put behind it
    /// ("Low    ; Values: Low, Medium, High"); nil where the key isn't there. The last one counts, as for the game.
    static func value(of key: String, section: String, in text: String) -> String? {
        var inSection = false
        var found: String?
        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("["), trimmed.hasSuffix("]") {
                inSection = Engine.iniName(String(trimmed.dropFirst().dropLast())).caseInsensitiveCompare(Engine.iniName(section)) == .orderedSame
                continue
            }
            guard inSection, !trimmed.hasPrefix(";"), !trimmed.hasPrefix("#"), let equals = trimmed.firstIndex(of: "=") else { continue }
            guard trimmed[..<equals].trimmingCharacters(in: .whitespaces) == key else { continue }
            let value = trimmed[trimmed.index(after: equals)...]
            found = String(value.prefix(while: { $0 != ";" })).trimmingCharacters(in: .whitespaces)
        }
        return found
    }

    /// A settings file of nothing but the section and its values, with the line ends of a Windows program's file.
    static func fresh(section: String, values: [String: String]) -> String {
        var lines = ["[\(Engine.iniName(section))]"]
        for key in values.keys.sorted() where !Engine.iniName(key).isEmpty {
            lines.append("\(Engine.iniName(key))=\(Engine.iniValue(values[key] ?? ""))")
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    enum Step: Equatable {
        /// `text` is the file from now on. `copyFirst`: a file is there, and goes to the Backups folder before.
        case write(text: String, copyFirst: Bool)
        case leave(Why)
    }

    enum Why: String, Equatable {
        /// Looked at once already: from then on the player decides.
        case done = "looked at before"
        case playedBefore = "the game has started with Nightforge before"
        case mac = "this Mac is smaller than the one they are meant for"
        case screen = "the screen is larger than the one they were measured at"
        case unknownValue = "a value this Nightforge doesn't know"
        case fileThere = "the game's settings file is there already"
        case changed = "the settings file no longer says what the game wrote"
        case unreadable = "the settings file can't be read"
        /// A remedy for slow play, and no session was slow yet: looked at again at every start.
        case notSlow = "the game has kept up so far"
        case nothingToSet = "the settings file says all of it already"
    }

    /// What to do with a `once` entry at this start. `file`: the settings file's text, nil where it can't be read;
    /// `fileThere`: whether there is one. Everything but `.leave(.done)` is this entry's one look: the caller notes it. A
    /// remedy for slow play (`whenSlow`) is looked at again after every slow session until it goes in, once.
    static func step(for setting: GameProfile.IniSetting, file: String?, fileThere: Bool, done: Bool, playedBefore: Bool,
                     slow: Bool = false, mac: Mac, screenPixels: Int?, frameLimit limit: Int) -> Step {
        if done { return .leave(.done) }
        if setting.whenSlow == true {
            guard slow else { return .leave(.notSlow) }
            guard fileThere, setting.untouched?.isEmpty == false else { return .leave(.fileThere) }
        } else if playedBefore {
            return .leave(.playedBefore)
        }
        guard fits(setting.mac, mac) else { return .leave(.mac) }
        guard screenFits(setting.mac, pixels: screenPixels) else { return .leave(.screen) }
        guard let values = filled(setting.values, frameLimit: limit) else { return .leave(.unknownValue) }
        guard !values.isEmpty, !Engine.iniName(setting.section).isEmpty else { return .leave(.nothingToSet) }
        guard fileThere else { return .write(text: fresh(section: setting.section, values: values), copyFirst: false) }
        guard let file else { return .leave(.unreadable) }
        // Whether "Low" is the game's pick or the player's can't be told from the value alone: only a profile that
        // names everything the game writes may say the file is untouched.
        guard let untouched = setting.untouched, !untouched.isEmpty else { return .leave(.fileThere) }
        for (key, value) in untouched where StartingValues.value(of: key, section: setting.section, in: file) != value {
            return .leave(.changed)
        }
        let merged = Engine.mergingIni(file, section: setting.section, values: values)
        return merged == file ? .leave(.nothingToSet) : .write(text: merged, copyFirst: true)
    }

    /// The key a look at `setting` is noted under. A profile may name several remedies for one file, each a step lighter
    /// than the one before: each has a key of its own, by its values.
    static func doneKey(game: String, setting: GameProfile.IniSetting) -> String {
        let place = "iniSetting.done.\(game).\(setting.root.lowercased())/\(setting.path)#\(setting.section)"
        guard setting.whenSlow == true else { return place }
        return place + "!slow:" + setting.values.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",")
    }

    /// Where a settings file is copied before its starting values go in: Nightforge's Backups folder, by game and time.
    static func backupFolder(game: String, now: Date = Date(), backups: URL) -> URL {
        backups.appendingPathComponent(CloudSaveBackup.safe(game, fallback: "Game") + "-settings-" + CloudSaveBackup.stamp(now), isDirectory: true)
    }

    /// Which file each copy of this run of Nightforge is of.
    private static let copies = LockedValue<[String: String]>([:])

    /// Where `file` is copied in `folder`: under its name, or "name 2.ini" where that one is another file's.
    private static func freeCopy(of file: URL, in folder: URL) -> URL {
        let of = copies.withLock { $0 }
        for number in 1... {
            let name = number == 1 ? file.lastPathComponent
                : "\(file.deletingPathExtension().lastPathComponent) \(number)" + (file.pathExtension.isEmpty ? "" : "." + file.pathExtension)
            let copy = folder.appendingPathComponent(name)
            if of[copy.path] == file.path || !FileManager.default.fileExists(atPath: copy.path) { return copy }
        }
        return folder.appendingPathComponent(file.lastPathComponent)
    }

    /// One `once` entry at a start: decides, copies a file that is there, writes, notes the look. `file`: the settings
    /// file, already found to lie in the game's own places. Returns what it did, for the log and the tests.
    @discardableResult
    static func apply(_ setting: GameProfile.IniSetting, file: URL, game: String, name: String, playedBefore: Bool, slow: Bool = false,
                      frameLimit limit: Int, mac: Mac = .current, screenPixels: Int?, defaults: UserDefaults = .standard,
                      backups: URL = Engine.supportDir.appendingPathComponent("Backups", isDirectory: true), now: Date = Date()) -> Step {
        let fm = FileManager.default
        let key = doneKey(game: game, setting: setting)
        // A link is never written through, and a folder of that name is no settings file.
        let kind = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        let fileThere = kind != nil || (try? fm.destinationOfSymbolicLink(atPath: file.path)) != nil
        let plain = kind?.isRegularFile == true && kind?.isSymbolicLink != true
        let text = plain ? try? String(contentsOf: file, encoding: .utf8) : nil
        let decided = step(for: setting, file: text, fileThere: fileThere, done: defaults.bool(forKey: key), playedBefore: playedBefore,
                           slow: slow, mac: mac, screenPixels: screenPixels, frameLimit: limit)
        guard decided != .leave(.done), decided != .leave(.notSlow) else { return decided }
        let remedy = setting.whenSlow == true
        if !remedy { defaults.set(true, forKey: key) }
        guard case .write(let new, let copyFirst) = decided else {
            if case .leave(let why) = decided {
                GameLog.note("\(name): no \(remedy ? "lighter settings" : "starting values") for \(file.lastPathComponent) – \(why.rawValue)")
            }
            return decided
        }
        do {
            if copyFirst {
                let folder = backupFolder(game: name, now: now, backups: backups)
                try fm.createDirectory(at: folder, withIntermediateDirectories: true)
                // Two writes in the same second: the copy that is there is the file from before both – if it is this file's,
                // and not that of one with the same name in another folder.
                let copy = freeCopy(of: file, in: folder)
                if !fm.fileExists(atPath: copy.path) { try fm.copyItem(at: file, to: copy) }
                copies.withLock { $0[copy.path] = file.path }
            }
            try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try new.write(to: file, atomically: true, encoding: .utf8)
        } catch {
            GameLog.note("\(name): no \(remedy ? "lighter settings" : "starting values") for \(file.lastPathComponent) – \(error.localizedDescription)")
            return .leave(.unreadable)
        }
        defaults.set(true, forKey: key)
        let said = (filled(setting.values, frameLimit: limit) ?? [:]).sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
        GameLog.note(remedy
            ? "\(name): lighter settings written to \(file.lastPathComponent) after a slow session (\(said))"
            : "\(name): starting values written to \(file.lastPathComponent) before its first start (\(said))\(setting.estimated == true ? ", estimated for a Mac like this, not measured" : "")")
        return decided
    }
}
