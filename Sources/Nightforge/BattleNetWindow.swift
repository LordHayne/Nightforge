import AppKit

/// Blizzard's windows (the client, its installer) on the screen, like SteamWindow does for Steam's: which one is
/// the player's to use, where it stands, and how that looks on Nightforge's stage. Windows of another app can't be
/// moved without Accessibility rights, so Nightforge frames where one stands and brings the pad's pointer into it.
///
/// The framing on the launch curtain (as for Steam's questions) is off until it's been seen on a Mac:
/// `defaults write <Nightforge's bundle ID> battleNetFrame -bool true`. On the stage of the setup and the install
/// it's always on; that stage is new with `battleNetSetup`.
enum BattleNetWindow {
    static let switchKey = "battleNetFrame"

    static var framesOnCurtain: Bool { UserDefaults.standard.bool(forKey: switchKey) }

    /// What the curtain does with Battle.net's window: it lies under it, as for Steam, or goes away (as it always did).
    nonisolated static func curtainFrames(switchOn: Bool) -> Bool { switchOn }

    /// The processes that show Blizzard's windows: the client's (its helpers included, which are inside its bundle)
    /// and the installer's. `commands`: every process's path as `ps` shows it.
    nonisolated static func windowOwners(in processes: [(pid: pid_t, command: String)], extra: Set<pid_t> = []) -> Set<pid_t> {
        var owners = extra
        for process in processes {
            let command = process.command
            if command.contains("/Battle.net.app/") || command.contains("/Battle.net-Setup.app/") { owners.insert(process.pid) }
        }
        return owners
    }

    /// The windows of these processes, front to back as CGWindowList has them: normal windows of a size a
    /// question or a sign-in has. Without Screen Recording only owner and size are readable, so that's what counts.
    nonisolated static func windows(_ list: [[String: Any]], owners: Set<pid_t>) -> [(number: Int, frame: CGRect)] {
        list.compactMap { window in
            guard (window[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let owner = (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value, owners.contains(owner),
                  (window[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1 > 0,
                  let number = (window[kCGWindowNumber as String] as? NSNumber)?.intValue,
                  let bounds = window[kCGWindowBounds as String] as? [String: Any],
                  let x = (bounds["X"] as? NSNumber)?.doubleValue, let y = (bounds["Y"] as? NSNumber)?.doubleValue,
                  let width = (bounds["Width"] as? NSNumber)?.doubleValue, let height = (bounds["Height"] as? NSNumber)?.doubleValue,
                  width >= 300, height >= 200
            else { return nil }
            return (number, CGRect(x: x, y: y, width: width, height: height))
        }
    }

    /// Where a window of the screen (y down from the top of the main display) lies on a stage that fills a
    /// Nightforge window (`windowFrame`, AppKit's y up), in the stage's own points, y down. `outset`: room for the frame.
    nonisolated static func stageRect(of screenFrame: CGRect, windowFrame: CGRect, mainDisplayHeight: CGFloat, outset: CGFloat = 10) -> CGRect {
        let top = mainDisplayHeight - windowFrame.maxY
        return CGRect(x: screenFrame.minX - windowFrame.minX, y: screenFrame.minY - top,
                      width: screenFrame.width, height: screenFrame.height).insetBy(dx: -outset, dy: -outset)
    }

    /// Blizzard's windows on screen now. Off the main thread: it asks the process list and the window server.
    nonisolated static func onScreen(extra: Set<pid_t> = []) -> [(number: Int, frame: CGRect)] {
        let owners = windowOwners(in: processes(), extra: extra.union(clientPIDs))
        guard !owners.isEmpty,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return [] }
        return windows(list, owners: owners)
    }

    /// Every process and the path of its program (what proc_pidpath says; the same call finds Steam's client, MacSteam.clientPID).
    nonisolated static func processes() -> [(pid: pid_t, command: String)] {
        var pids = [pid_t](repeating: 0, count: 4096)
        let count = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size)))
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        var found: [(pid: pid_t, command: String)] = []
        for pid in pids.prefix(max(count, 0)) where pid > 0 {
            guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { continue }
            found.append((pid, String(cString: buffer)))
        }
        return found
    }

    nonisolated static var clientPIDs: Set<pid_t> {
        Set(BattleNetClient.running.map(\.processIdentifier).filter { $0 > 0 })
    }

    /// The pad's pointer into the window, once per window (`brought`): the player reaches Blizzard's buttons with the stick.
    @MainActor
    static func bringPointer(to window: (number: Int, frame: CGRect), brought: inout Int?) {
        guard brought != window.number else { return }
        brought = window.number
        InputRouter.bringPointer(into: window.frame)
    }

    /// The window of Nightforge a stage fills: its main window.
    @MainActor
    static func stageWindow() -> NSWindow? {
        NSApp.windows.first { $0.isVisible && $0.canBecomeMain && $0.styleMask.contains(.titled) } ?? NSApp.mainWindow
    }
}
