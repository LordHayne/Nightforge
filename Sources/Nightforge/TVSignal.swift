import Foundation
import IOKit

/// What the Mac sends to the screen outside, which isn't the picture's size: macOS sends a TV 4K at 60 Hz for a 1080p
/// picture too and scales it up. When the signal is the same before and after a change of the picture, the TV can't go
/// dark over it, and there is nothing to ask (TVPicture; seen on 24.12.2026, when nobody answered and 4K was gone again).
///
/// Read from the display driver's entries in the I/O registry. Their names aren't documented: nil when one is missing or
/// more than one screen is connected, and then the player is asked as before.
/// Never while a game runs: a test script that read the screens every 10 s held up God of War's picture for 130 to 400 ms each
/// time (24.12.2026).
struct TVSignal: Equatable {
    /// The driver's number for the timing.
    var id: Int
    var width: Int, height: Int
    var hz: Double

    /// Whether the TV certainly shows the new picture: it got this very signal before, and that carries all of it.
    static func sure(before: TVSignal?, after: TVSignal?, picture: TVPicture.Mode) -> Bool {
        guard let before, let after, before == after else { return false }
        return after.width >= picture.pixelWidth && after.height >= picture.pixelHeight && after.hz >= picture.hz - 0.5
    }

    /// One screen's entries: the timing in use, looked up among all the driver has for it.
    static func read(_ entries: [String: Any]) -> TVSignal? {
        guard entries["external"] as? Bool == true, let id = entries["DPTimingModeId"] as? Int,
              let timings = entries["TimingElements"] as? [[String: Any]], let timing = timings.first(where: { $0["ID"] as? Int == id }),
              let width = (timing["HorizontalAttributes"] as? [String: Any])?["Active"] as? Int,
              let vertical = timing["VerticalAttributes"] as? [String: Any], let height = vertical["Active"] as? Int,
              let rate = vertical["PreciseSyncRate"] as? Int ?? vertical["SyncRate"] as? Int else { return nil }
        return TVSignal(id: id, width: width, height: height, hz: Double(rate) / 65536)
    }

    /// The signal to the one screen outside, now.
    static func now() -> TVSignal? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOMobileFramebufferShim"), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var found: [TVSignal] = []
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            func value(_ key: String) -> Any? { IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() }
            // The list of timings is large: only for a screen outside that is on.
            guard value("external") as? Bool == true, let id = value("DPTimingModeId") else { continue }
            guard let signal = read(["external": true, "DPTimingModeId": id, "TimingElements": value("TimingElements") as Any]) else { return nil }
            found.append(signal)
        }
        return found.count == 1 ? found[0] : nil
    }

    var name: String { "\(width)×\(height) at \(Int(hz.rounded())) Hz" }
}
