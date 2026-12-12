import Foundation

/// When a newly plugged-in drive is pointed at "Prepare for Games", what that does, and what it never does –
/// pure, for the tests (tests/DrivePrepareTest). Nothing here formats, erases or renames: preparing a drive is
/// one folder, Nightforge's own (`DriveLibrary.folderName`), made on a drive that holds games.
enum DrivePrepareRules {
    /// How often the hint comes for one drive before it's left alone. Its toast has no way to be clicked away,
    /// so one that ended unused counts: twice, then only Settings › Storage offers it.
    static let maxHints = 2

    /// What a plugged-in volume is, as far as the hint cares.
    struct Candidate: Equatable {
        var check: DriveCheck
        /// Nightforge's folder is on it already: DriveTakeover looks at it, nothing to prepare.
        var hasLibrary: Bool
        /// A network share, a disk image someone opened, a Time Machine disk.
        var isNetwork = false
        var isImage = false
        var isBackup = false
        /// The drive's own id (the volume UUID), which the hint is remembered by – never its name, two sticks can share one.
        var identifier: String?
    }

    /// What Nightforge is in the middle of.
    struct Moment: Equatable {
        var gameUnderWay = false
        var firstStart = false
    }

    /// Whether Settings offers "Prepare for Games" at a drive: it holds games and has no folder of Nightforge's yet.
    /// A drive macOS only reads, or FAT32 (no files over 4 GB), doesn't get it – the row says why instead.
    static func canPrepare(_ check: DriveCheck, hasLibrary: Bool) -> Bool {
        check.allowed && !hasLibrary
    }

    /// Whether a drive just plugged in gets the toast: one that can be prepared, none of the kinds that aren't
    /// for games, nothing under way, and not past `maxHints` for this very drive.
    static func shouldHint(_ drive: Candidate, moment: Moment, shown: Int) -> Bool {
        guard canPrepare(drive.check, hasLibrary: drive.hasLibrary),
              !drive.isNetwork, !drive.isImage, !drive.isBackup,
              !moment.gameUnderWay, !moment.firstStart,
              drive.identifier != nil, shown < maxHints
        else { return false }
        return true
    }

    enum Result: Equatable {
        case created
        /// Something called "Nightforge Games" is there already – a folder or a file; it stays as it is.
        case alreadyThere
        /// Not plugged in any more.
        case gone
        /// Its format or a lock says no (read it fresh: it may have changed).
        case notAllowed(DriveCheck)
        case failed(String)
    }

    /// Makes the folder on `drive`. `current` is the drive as it is now (nil: unplugged). The folder is made
    /// without its parents (the drive is there or it isn't) and nothing is written but the folder itself.
    static func prepare(_ drive: ExternalDrive, current: ExternalDrive?) -> Result {
        guard let current else { return .gone }
        guard current.check.allowed else { return .notAllowed(current.check) }
        let folder = DriveLibrary.root(on: current.url)
        let fm = FileManager.default
        // fileExists follows links and also sees a file of that name: either way nothing is touched.
        if fm.fileExists(atPath: folder.path) || (try? fm.destinationOfSymbolicLink(atPath: folder.path)) != nil { return .alreadyThere }
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: false)
            return .created
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

/// Which hint was shown for which drive, in the settings – by the drive's id.
struct DriveHintMemory {
    static let key = "driveHintsShown"

    var defaults: UserDefaults = .standard

    func shown(_ identifier: String) -> Int {
        (defaults.dictionary(forKey: Self.key) as? [String: Int])?[identifier] ?? 0
    }

    func note(_ identifier: String, count: Int) {
        var all = (defaults.dictionary(forKey: Self.key) as? [String: Int]) ?? [:]
        all[identifier] = count
        defaults.set(all, forKey: Self.key)
    }
}

/// How a drive hangs on the Mac, when the Mac says so without a test: a USB 2 port or hub is slow for games.
enum DriveSpeedRules {
    /// What the Mac says of the way in: "USB", "Thunderbolt", "PCI-Express", "SATA" … (the medium's
    /// "Physical Interconnect"), and for USB the device's speed class (IOUSBHostDevice "Device Speed":
    /// 0 low, 1 full, 2 high = USB 2, 3 super = USB 3.0, 4 and up faster). nil: not told.
    static func isSlow(interconnect: String?, usbSpeed: Int?) -> Bool {
        guard interconnect?.uppercased() == "USB", let usbSpeed else { return false }
        return usbSpeed <= 2
    }
}
