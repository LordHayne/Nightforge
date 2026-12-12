// Checks when a plugged-in drive gets the "Prepare for Games" hint, that preparing makes one folder and nothing
// else, and what the connection says about speed: tests/DrivePrepareTest/run.sh
// Everything happens in a temporary folder: no real drive, no mounted image, nothing in /Volumes.
import Foundation

@main
struct DrivePrepareTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func listing(_ url: URL) -> [String] {
        let walker = FileManager.default.enumerator(atPath: url.path)
        return (walker?.allObjects as? [String] ?? []).sorted()
    }

    static func main() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("drive-prepare-\(UUID().uuidString)", isDirectory: true)
        defer {
            // A folder made read-only below must be writable again to go.
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.appendingPathComponent("Locked").path)
            try? FileManager.default.removeItem(at: root)
        }
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        typealias Rules = DrivePrepareRules

        // The hint: who gets it.
        let apfs = Rules.Candidate(check: DriveCheck(format: "apfs", readOnly: false), hasLibrary: false, identifier: "A-1")
        let idle = Rules.Moment()
        check(Rules.shouldHint(apfs, moment: idle, shown: 0), "an empty APFS drive: the hint")
        var exfat = apfs
        exfat.check = DriveCheck(format: "exfat", readOnly: false)
        check(Rules.shouldHint(exfat, moment: idle, shown: 0), "exFAT is allowed for games (with its note), so it can be prepared and hinted")
        var fat = apfs
        fat.check = DriveCheck(format: "msdos", readOnly: false)
        check(!Rules.canPrepare(fat.check, hasLibrary: false) && !Rules.shouldHint(fat, moment: idle, shown: 0), "FAT32: nothing is offered, no hint")
        var ntfs = apfs
        ntfs.check = DriveCheck(format: "ntfs", readOnly: true)
        check(!Rules.canPrepare(ntfs.check, hasLibrary: false) && !Rules.shouldHint(ntfs, moment: idle, shown: 0), "NTFS (read-only): nothing is offered, no hint")
        var locked = apfs
        locked.check = DriveCheck(format: "apfs", readOnly: true)
        check(!Rules.shouldHint(locked, moment: idle, shown: 0), "a locked APFS drive: no hint")
        var library = apfs
        library.hasLibrary = true
        check(!Rules.shouldHint(library, moment: idle, shown: 0) && !Rules.canPrepare(library.check, hasLibrary: true),
              "a drive with Nightforge's folder is DriveTakeover's: no hint, nothing to prepare")
        for (name, change) in [("network share", { (c: inout Rules.Candidate) in c.isNetwork = true }),
                               ("disk image", { (c: inout Rules.Candidate) in c.isImage = true }),
                               ("Time Machine disk", { (c: inout Rules.Candidate) in c.isBackup = true }),
                               ("drive without an id", { (c: inout Rules.Candidate) in c.identifier = nil })] {
            var other = apfs
            change(&other)
            check(!Rules.shouldHint(other, moment: idle, shown: 0), "\(name): no hint")
        }
        check(!Rules.shouldHint(apfs, moment: Rules.Moment(gameUnderWay: true), shown: 0), "a game running or starting: no hint")
        check(!Rules.shouldHint(apfs, moment: Rules.Moment(firstStart: true), shown: 0), "the first setup: no hint")
        check(Rules.shouldHint(apfs, moment: idle, shown: Rules.maxHints - 1) && !Rules.shouldHint(apfs, moment: idle, shown: Rules.maxHints),
              "at most \(Rules.maxHints) hints per drive")

        // What's remembered: by the drive's id, not its name.
        let defaults = TestDefaults.suite("drive-hints")
        let memory = DriveHintMemory(defaults: defaults)
        check(memory.shown("A-1") == 0, "nothing shown yet")
        memory.note("A-1", count: 1)
        check(memory.shown("A-1") == 1 && memory.shown("B-2") == 0, "one drive's count isn't another's")
        memory.note("B-2", count: 2)
        check(memory.shown("A-1") == 1 && memory.shown("B-2") == 2, "both kept")

        // Preparing: one folder.
        func drive(_ name: String, format: String = "apfs", readOnly: Bool = false) -> ExternalDrive {
            let url = root.appendingPathComponent("Volumes/\(name)", isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return ExternalDrive(name: name, url: url, format: format, readOnly: readOnly, free: 100 << 30, total: 200 << 30)
        }
        let stick = drive("Stick")
        let own = stick.url.appendingPathComponent("Holiday.txt")
        try? Data("keep".utf8).write(to: own)
        try? FileManager.default.createDirectory(at: stick.url.appendingPathComponent("Photos"), withIntermediateDirectories: true)
        let before = listing(stick.url)
        check(Rules.prepare(stick, current: stick) == .created, "an empty drive is prepared")
        check(listing(stick.url) == (before + [DriveLibrary.folderName]).sorted(), "exactly one new entry on the drive: \(listing(stick.url))")
        check(stick.hasLibrary && (try? String(contentsOf: own, encoding: .utf8)) == "keep", "Nightforge's folder is there, the player's file is untouched")
        check(listing(DriveLibrary.root(on: stick.url)).isEmpty, "the folder is empty")
        check(Rules.prepare(stick, current: stick) == .alreadyThere, "again: already there, nothing changes")

        let withFile = drive("FileNamed")
        try? Data("not a folder".utf8).write(to: DriveLibrary.root(on: withFile.url))
        check(Rules.prepare(withFile, current: withFile) == .alreadyThere
              && (try? String(contentsOf: DriveLibrary.root(on: withFile.url), encoding: .utf8)) == "not a folder",
              "a file of that name stays as it is")

        let gone = drive("Gone")
        check(Rules.prepare(gone, current: nil) == .gone, "unplugged meanwhile: gone")
        let unmounted = ExternalDrive(name: "Nowhere", url: root.appendingPathComponent("Volumes/Nowhere", isDirectory: true), format: "apfs",
                                      readOnly: false, free: 1, total: 2)
        if case .failed = Rules.prepare(unmounted, current: unmounted) {} else { check(false, "a drive folder that isn't there fails") }
        check(!FileManager.default.fileExists(atPath: unmounted.url.path), "… and its parents are not made")

        let fatDrive = drive("Fat", format: "msdos")
        check(Rules.prepare(fatDrive, current: fatDrive) == .notAllowed(.fat) && !fatDrive.hasLibrary, "FAT32 is refused, nothing made")
        let readOnly = drive("Read", format: "ntfs", readOnly: true)
        check(Rules.prepare(readOnly, current: readOnly) == .notAllowed(.readOnly) && !readOnly.hasLibrary, "read-only is refused, nothing made")
        // Plugged in as APFS, locked since: the fresh state decides.
        let later = ExternalDrive(name: stick.name, url: gone.url, format: "apfs", readOnly: true, free: 1, total: 2)
        check(Rules.prepare(gone, current: later) == .notAllowed(.readOnly) && !gone.hasLibrary, "a drive locked meanwhile is refused")

        let lockedDrive = drive("Locked")
        try? FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: lockedDrive.url.path)
        if case .failed = Rules.prepare(lockedDrive, current: lockedDrive) {} else if getuid() != 0 { check(false, "a folder that can't be written to fails") }

        // Speed: only USB, and only up to USB 2.
        check(DriveSpeedRules.isSlow(interconnect: "USB", usbSpeed: 2), "USB at high speed (USB 2) is slow")
        check(DriveSpeedRules.isSlow(interconnect: "USB", usbSpeed: 1) && DriveSpeedRules.isSlow(interconnect: "usb", usbSpeed: 0), "USB full and low speed are slow")
        check(!DriveSpeedRules.isSlow(interconnect: "USB", usbSpeed: 3) && !DriveSpeedRules.isSlow(interconnect: "USB", usbSpeed: 4), "USB 3 and faster are not")
        check(!DriveSpeedRules.isSlow(interconnect: "USB", usbSpeed: nil), "USB without a speed: not said, so not claimed")
        check(!DriveSpeedRules.isSlow(interconnect: nil, usbSpeed: 2), "no interconnect: not claimed")
        check(!DriveSpeedRules.isSlow(interconnect: "PCI-Express", usbSpeed: 2) && !DriveSpeedRules.isSlow(interconnect: "Thunderbolt", usbSpeed: nil),
              "other connections are not claimed slow")
        // The reader on what is here: the Mac's own disk is no USB drive, a plain folder is no volume. (Read-only.)
        check(!DriveSpeed.read(URL(fileURLWithPath: "/")).slow, "the Mac's own disk isn't slow")
        check(DriveSpeed.read(root) == DriveSpeed.read(URL(fileURLWithPath: "/")) || !DriveSpeed.read(root).slow, "a folder in a temporary place isn't claimed slow")

        if failures == 0 { print("✓ DrivePrepare") } else { print("\(failures) failure(s)"); exit(1) }
    }
}
