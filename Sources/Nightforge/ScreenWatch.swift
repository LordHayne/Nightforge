import AppKit
import CoreGraphics

/// The one place that listens to macOS's word that the screens changed. It also comes with every step of a screen's range
/// of light (HDR, a MacBook's brightness following the room): 240 times within a few seconds, while no screen came, went,
/// moved or took another size (wine.log of 24.12.2026, 984 lines). Six places did all their work each time, asking Core
/// Audio for every output among them. They now listen to `changed`, which comes only when something they follow is new.
@MainActor
enum ScreenWatch {
    /// What Nightforge follows of a screen.
    struct Look: Equatable {
        var id: CGDirectDisplayID
        var name: String
        var frame: CGRect
        var visible: CGRect
        var scale: CGFloat
        var perSecond: Int
        var mirrors: CGDirectDisplayID
    }

    struct State: Equatable {
        var main: CGDirectDisplayID
        /// The mirrored ones, too: they aren't NSScreens of their own.
        var online: [CGDirectDisplayID]
        var screens: [Look]
    }

    /// Posted on the main thread, at once, like macOS's own.
    static var changed: Notification.Name {
        begin()
        return name
    }

    private static let name = Notification.Name("io.github.lordhayne.nightforge.screensChanged")
    private static var observer: NSObjectProtocol?
    private static var last: State?
    private static var idle = Burst()
    private static var telling: Task<Void, Never>?

    /// The messages that changed nothing, for one line in wine.log once they have stopped.
    struct Burst: Equatable {
        var count = 0
        /// The brightest a screen may show, against its white: from the first message to the last.
        var light: ClosedRange<Double>?

        mutating func add(_ value: Double) {
            count += 1
            light = light.map { min($0.lowerBound, value)...max($0.upperBound, value) } ?? value...value
        }

        /// A few are nothing to tell.
        var line: String? {
            guard count >= 20 else { return nil }
            let range = light.map { String(format: ", a screen's range of light went from %.1f to %.1f", $0.lowerBound, $0.upperBound) } ?? ""
            return "macOS said \(count) times that the screens changed, and they are the same\(range)"
        }
    }

    private static func begin() {
        guard observer == nil else { return }
        last = now()
        ScreenSteady.look()
        observer = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                          object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { look() }
        }
    }

    private static func look() {
        ScreenSteady.look()
        let state = now()
        guard state == last else {
            last = state
            NotificationCenter.default.post(name: name, object: nil)
            return
        }
        idle.add(NSScreen.screens.map { Double($0.maximumExtendedDynamicRangeColorComponentValue) }.max() ?? 1)
        guard telling == nil else { return }
        telling = Task {
            var seen = 0
            while seen != idle.count {
                seen = idle.count
                try? await Task.sleep(for: .seconds(3))
            }
            if let line = idle.line { GameLog.note(line) }
            idle = Burst()
            telling = nil
        }
    }

    /// Every display there is, mirrored ones too.
    static var online: [CGDirectDisplayID] {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        var online = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetOnlineDisplayList(count, &online, &count)
        return Array(online.prefix(Int(count)))
    }

    private static func now() -> State {
        State(main: CGMainDisplayID(), online: online, screens: NSScreen.screens.compactMap { screen in
            guard let id = GameDisplay.id(screen) else { return nil }
            return Look(id: id, name: screen.localizedName, frame: screen.frame, visible: screen.visibleFrame, scale: screen.backingScaleFactor,
                        perSecond: screen.maximumFramesPerSecond, mirrors: CGDisplayMirrorsDisplay(id))
        })
    }
}
