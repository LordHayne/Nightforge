import DiskArbitration
import Foundation
import IOKit

/// What the Mac knows of how a drive is connected, read from the registry – no test run, nothing written to the drive.
enum DriveSpeed {
    struct Facts: Equatable {
        var interconnect: String?
        var usbSpeed: Int?
        var slow: Bool { DriveSpeedRules.isSlow(interconnect: interconnect, usbSpeed: usbSpeed) }
    }

    /// The connection of the volume at `url`; empty facts when the Mac doesn't say (or it isn't a plain disk).
    static func read(_ url: URL) -> Facts {
        guard let session = DASessionCreate(kCFAllocatorDefault),
              let disk = DADiskCreateFromVolumePath(kCFAllocatorDefault, session, url as CFURL)
        else { return Facts() }
        let media = DADiskCopyIOMedia(disk)
        guard media != 0 else { return Facts() }
        defer { IOObjectRelease(media) }
        func search(_ key: String) -> Any? {
            IORegistryEntrySearchCFProperty(media, kIOServicePlane, key as CFString, kCFAllocatorDefault,
                                            IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents))
        }
        let characteristics = search("Protocol Characteristics") as? [String: Any]
        let interconnect = characteristics?["Physical Interconnect"] as? String
        let speed = (search("Device Speed") as? NSNumber)?.intValue
        return Facts(interconnect: interconnect, usbSpeed: speed)
    }
}
