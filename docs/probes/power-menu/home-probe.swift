// Home button probe (roadmap B4, part 2): does an app hear the PS / Xbox button held, while the
// system has its own long press? Only listens and writes down. It never sets
// preferredSystemGestureState (that is what makes macOS ask "… möchte das Systemverhalten
// überschreiben") and never opens System Settings.
//
// Run: open the bundle (run.sh), turn the pad on, press the button short and long, with
// different apps in front. The log names the front app at each press and every app switch.
import AppKit
import GameController

setvbuf(stdout, nil, _IONBF, 0)
let seconds = Double(CommandLine.arguments.dropFirst().first ?? "") ?? 300
let outPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : nil
var log: [String] = []
let start = ProcessInfo.processInfo.systemUptime
func say(_ s: String) {
    let line = String(format: "%7.3f  ", ProcessInfo.processInfo.systemUptime - start) + s
    log.append(line); print(line)
    if let outPath { try? (log.joined(separator: "\n") + "\n").write(toFile: outPath, atomically: true, encoding: .utf8) }
}
func front() -> String { NSWorkspace.shared.frontmostApplication.map { "\($0.localizedName ?? "?") (\($0.bundleIdentifier ?? "?"))" } ?? "keine" }

// GCControllerHomeButtonSettingsManager by name, as in Sources/Nightforge/HomeButtonSetup.swift.
func settings() -> String {
    guard let type = NSClassFromString("GCControllerHomeButtonSettingsManager") as? NSObject.Type else { return "Klasse fehlt" }
    let manager = type.init()
    typealias Read = @convention(c) (AnyObject, Selector, UnsafeMutablePointer<Int>?, UnsafeMutableRawPointer?) -> Int
    func read(_ name: String) -> String {
        let sel = NSSelectorFromString(name)
        guard manager.responds(to: sel) else { return "\(name) fehlt" }
        var custom = -9
        let value = unsafeBitCast(manager.method(for: sel), to: Read.self)(manager, sel, &custom, nil)
        let shown = value == Int.max ? "Disabled(max)" : "\(value)"
        return "\(shown) custom=\(custom)"
    }
    return "system=\(read("readControllerHomeButtonSystemAction:withError:")) inApp=\(read("readControllerHomeButtonInAppAction:withError:"))"
}

var downAt: [ObjectIdentifier: TimeInterval] = [:]
func attach(_ c: GCController) {
    say("Controller da: \(c.vendorName ?? "?") \(c.productCategory)")
    say("Einstellungen (aus Sicht dieser Probe): \(settings())")
    guard let home = c.physicalInputProfile.buttons[GCInputButtonHome] else { say("keine Home-Taste im Profil"); return }
    say("Home: boundToSystemGesture=\(home.isBoundToSystemGesture) preferred=\(home.preferredSystemGestureState.rawValue) (nur gelesen)")
    let id = ObjectIdentifier(c)
    home.pressedChangedHandler = { _, value, pressed in
        let now = ProcessInfo.processInfo.systemUptime
        if pressed { downAt[id] = now; say("HOME DOWN value=\(value) vorne: \(front())") }
        else {
            let held = downAt[id].map { String(format: "%.2f s", now - $0) } ?? "?"
            say("HOME UP gehalten \(held) vorne: \(front())"); downAt[id] = nil
        }
    }
    // Something to compare with: does the probe hear other buttons in the background at all?
    c.extendedGamepad?.buttonA.pressedChangedHandler = { _, _, pressed in if pressed { say("A gedrückt vorne: \(front())") } }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { n in
    // Like Nightforge (InputRouter.attach): background events only once a controller is there.
    if !GCController.shouldMonitorBackgroundEvents { GCController.shouldMonitorBackgroundEvents = true }
    if let c = n.object as? GCController { attach(c) }
}
NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { _ in say("Controller weg") }
NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { _ in
    say("App-Wechsel, vorne jetzt: \(front())")
}
say("Probe läuft \(Int(seconds)) s, vorne: \(front()), macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
for c in GCController.controllers() {
    if !GCController.shouldMonitorBackgroundEvents { GCController.shouldMonitorBackgroundEvents = true }
    attach(c)
}
DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { say("Ende"); exit(0) }
app.run()
