// Power menu probe (roadmap B4, part 2). Asks, never acts: no Apple Event is sent, the Mac is
// neither restarted, shut down nor put to sleep.
//
// 1. AEDeterminePermissionToAutomateTarget with askUserIfNeeded = false: would macOS let this app
//    send loginwindow (and, to compare, System Events) the restart / shut down / sleep events?
//    No dialog comes up, nothing is sent.
// 2. Sleep: whether the system allows sleep at all (IOPMSleepEnabled) and which assertions stand.
//    Registering for system power and letting go again (no sleep call).
import Foundation
import CoreServices
import IOKit.pwr_mgt

func fourCC(_ s: String) -> OSType { s.utf8.reduce(0) { ($0 << 8) | OSType($1) } }

func describe(_ status: OSStatus) -> String {
    switch status {
    case noErr: return "0 erlaubt"
    case -1743: return "-1743 errAEEventNotPermitted (abgelehnt bzw. nicht erlaubt)"
    case -1744: return "-1744 errAEEventWouldRequireUserConsent (macOS würde fragen)"
    case -600: return "-600 procNotFound (Ziel läuft nicht)"
    default: return "\(status)"
    }
}

func permission(bundleID: String, eventClass: String, eventID: String) -> OSStatus {
    var target = AEAddressDesc()
    let id = Array(bundleID.utf8)
    let made = id.withUnsafeBytes { AECreateDesc(DescType(typeApplicationBundleID), $0.baseAddress, id.count, &target) }
    guard made == noErr else { return OSStatus(made) }
    defer { AEDisposeDesc(&target) }
    return AEDeterminePermissionToAutomateTarget(&target, AEEventClass(fourCC(eventClass)), AEEventID(fourCC(eventID)), false)
}

setvbuf(stdout, nil, _IONBF, 0)
var lines: [String] = []
func say(_ s: String) { lines.append(s); print(s) }

say("Probe \(Date()) pid \(getpid()) bundle \(Bundle.main.bundleIdentifier ?? "(keins, Kommandozeile)")")
let events: [(String, String, String)] = [
    ("aevt", "rest", "kAERestart"), ("aevt", "shut", "kAEShutDown"), ("aevt", "slep", "kAESleep"),
    ("aevt", "rrst", "kAEShowRestartDialog"), ("aevt", "rsdn", "kAEShowShutdownDialog"),
]
for target in ["com.apple.loginwindow", "com.apple.systemevents"] {
    for (cls, id, name) in events {
        say("AE \(target) \(cls)/\(id) \(name): \(describe(permission(bundleID: target, eventClass: cls, eventID: id)))")
    }
}

say("IOPMSleepEnabled: \(IOPMSleepEnabled())")
var assertions: Unmanaged<CFDictionary>?
if IOPMCopyAssertionsStatus(&assertions) == kIOReturnSuccess, let dict = assertions?.takeRetainedValue() as? [String: Int] {
    for (key, value) in dict.sorted(by: { $0.key < $1.key }) where value != 0 { say("Assertion aktiv: \(key) = \(value)") }
}
var notifier: io_object_t = 0
var port: IONotificationPortRef?
let root = IORegisterForSystemPower(nil, &port, { _, _, _, _ in }, &notifier)
say("IORegisterForSystemPower (Rechte für IOPMSleepSystem, ohne Aufruf): \(root != 0 ? "Anschluss bekommen" : "kein Anschluss")")
if root != 0 { IODeregisterForSystemPower(&notifier); IOServiceClose(root) }
if let port { IONotificationPortDestroy(port) }

if let out = ProcessInfo.processInfo.environment["PROBE_OUT"] ?? CommandLine.arguments.dropFirst().first {
    try? lines.joined(separator: "\n").appending("\n").write(toFile: out, atomically: true, encoding: .utf8)
}
