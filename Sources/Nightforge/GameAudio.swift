import CoreAudio
import Foundation

/// The TV's sound with the TV's picture. macOS remembers the output per device and leaves it on
/// the MacBook's speakers when a TV or an AV receiver comes in over HDMI. So while a TV shows
/// Nightforge (GameDisplay), the default output goes to that screen's HDMI or DisplayPort device –
/// only away from the Mac's own speakers, never from headphones, AirPods or an interface the
/// player chose – and back when Nightforge leaves the TV, if it switched and nobody changed it
/// since. Wine's games take the output when they start (winecoreaudio doesn't listen for a new
/// default while it plays), and the switch comes with the TV, before any game. Any output the
/// player picks meanwhile stays, also across Nightforge's restarts, until the next TV comes.
@MainActor
enum GameAudio {
    struct Device: Equatable {
        enum Transport: Equatable { case builtIn, hdmi, displayPort, bluetooth, usb, airPlay, other }

        var uid: String
        var name: String
        var transport: Transport
        /// The Mac's own speakers (not its headphone jack).
        var speakers = false
    }

    /// What Nightforge did with the output, kept across starts.
    enum Switched: Equatable {
        case none
        /// Switched from the speakers (`from`) to the TV (`to`), by their unique IDs.
        case moved(from: String, to: String)
        /// The player picked another output while on the TV: left alone until the TV goes.
        case declined
    }

    enum Action: Equatable {
        case none
        case switchTo(Device)
        case restore(uid: String)
    }

    /// Why the output is looked at. It's switched at two moments only – a TV comes, a game starts
    /// on it (Wine takes the output when it opens it) – never because Nightforge comes to the front
    /// or its window moves between Spaces: the player's own choice stays until the next TV.
    /// In console mode any moment will do while nothing was switched or picked yet (`decide`).
    enum Moment: Equatable {
        /// A TV or receiver came: its picture, or its HDMI sound a moment later – not one back
        /// after a moment away (`plugged(_:before:gone:at:)`).
        case plugged
        case gameStarts
        /// Nightforge's window went to a screen that's no TV, or the TV went.
        case left
        /// The default output changed, not by Nightforge: the player picked one in the menu bar,
        /// or macOS moved the sound as the TV came or went.
        case chosen
        /// Anything else: outside console mode nothing switches, the player's choice is noted.
        case look
        /// Console mode went on: on a TV the sound goes to the TV's output at once, from whatever it played on (headphones too).
        case consoleOn
        /// Console mode went off: the output from before comes back, if Nightforge's switch is still what plays.
        case consoleOff
    }

    /// What to do with the output. `tv`: the TV showing Nightforge, by its screen's name ("" when
    /// only a mirror shows it, nil without one). `current`: the default output's ID. `wantsTV`:
    /// what the player chose for this TV before (TVSettings) – false keeps the sound off it.
    /// `console`: console mode is on and its sound switch too (ConsoleMode.soundOnTV): the sound then goes to the TV
    /// from any output, and what the player chose for that TV before (`wantsTV`) doesn't count.
    static func decide(_ moment: Moment, tv: String?, devices: [Device], current: String?, switched: Switched,
                       wantsTV: Bool? = nil, console: Bool = false) -> (Action, Switched) {
        var state = switched
        // A new TV, or console mode starting: what the player chose before is over.
        if moment == .plugged || moment == .consoleOn, state == .declined { state = .none }
        // The sound left where Nightforge put it: the player chose another output – or the receiver
        // went off and macOS moved the sound back.
        if case .moved(_, let to) = state, current != to {
            state = devices.contains { $0.uid == to } && moment != .consoleOn ? .declined : .none
        }
        switch moment {
        case .look where !console:
            return (.none, state)
        // Console mode at any look too (Thomas' DENON, 29.12.2026): its picture's change to 4K takes the TV away for a
        // moment, and the window with it. The mode's start found no TV then, and one back within `backWithin` isn't
        // plugged in anew, so the sound stayed on the headphones. What the player picks is `.declined` and stays.
        case .plugged, .gameStarts, .consoleOn, .look:
            guard state == .none, console || wantsTV != false, let tv, let now = devices.first(where: { $0.uid == current }),
                  console || now.speakers, let target = output(for: tv, in: devices), now.uid != target.uid
            else { return (.none, state) }
            return (.switchTo(target), .moved(from: now.uid, to: target.uid))
        case .consoleOff:
            // Back to what played before – but not from the speakers when the TV's sound is what it would be without
            // console mode too (the player wants it there): that goes when the window leaves the TV.
            if case .moved(let from, let to) = state, current == to, let before = devices.first(where: { $0.uid == from }) {
                if before.speakers, wantsTV != false { return (.none, state) }
                return (.restore(uid: from), .none)
            }
            return (.none, state == .declined ? .declined : .none)
        case .left:
            // Off the TV: back to the speakers, if the sound is still where Nightforge put it.
            if case .moved(let from, let to) = state, current == to, devices.contains(where: { $0.uid == from }) {
                return (.restore(uid: from), .none)
            }
            return (.none, state == .declined ? .declined : .none)
        case .chosen:
            // The sound is still where Nightforge put it; otherwise what was picked stays while a
            // TV is there – also a game starting with the speakers on the 1.11. leaves them.
            if case .moved(_, let to) = state, current == to { return (.none, state) }
            let screens = devices.contains { $0.transport == .hdmi || $0.transport == .displayPort }
            return (.none, screens ? .declined : .none)
        }
    }

    /// What a change of the default output says about the player's wish for this TV's sound: true
    /// for its own output, false for another one (the speakers to compare). Nil for anything else –
    /// a look, Nightforge's own switch, no TV or no output of its own.
    static func remembered(_ moment: Moment, tv: String?, devices: [Device], current: String?, switched: Switched) -> Bool? {
        guard moment == .chosen, let tv, let current, let target = output(for: tv, in: devices) else { return nil }
        if case .moved(_, let to) = switched, current == to { return nil }
        return current == target.uid
    }

    /// How long an output (or a screen) may be away and still count as the same when it's back: an
    /// HDMI device goes for a moment when the TV or receiver changes its picture's mode.
    nonisolated static let backWithin: TimeInterval = 30

    /// Whether `now` brings an output or screen (by ID) that's new – not one back after under
    /// `backWithin`. `gone`: when each went, kept up to date.
    nonisolated static func plugged(_ now: Set<String>, before: Set<String>, gone: inout [String: Date], at time: Date) -> Bool {
        for id in before.subtracting(now) { gone[id] = time }
        let new = now.subtracting(before).contains { id in gone[id].map { time.timeIntervalSince($0) > backWithin } ?? true }
        for id in now { gone[id] = nil }
        return new
    }

    /// The overlay's line while a game runs whose output isn't the default any more: Wine keeps
    /// the device it opened (`gameOutput`) until the game starts again. Nil when nothing changed.
    nonisolated static func inGameHint(gameOutput: String?, current: String?, devices: [Device]) -> String? {
        guard let gameOutput, let current, gameOutput != current,
              let name = devices.first(where: { $0.uid == gameOutput })?.name, !name.isEmpty
        else { return nil }
        return name
    }

    /// The TV's own output: the only HDMI or DisplayPort device, or of several the one named like
    /// the screen. None when that leaves a choice.
    static func output(for tv: String, in devices: [Device]) -> Device? {
        let screens = devices.filter { $0.transport == .hdmi || $0.transport == .displayPort }
        if screens.count == 1 { return screens[0] }
        let screen = tv.lowercased()
        guard !screen.isEmpty else { return nil }
        let named = screens.filter { device in
            let name = device.name.lowercased()
            return !name.isEmpty && (name.contains(screen) || screen.contains(name))
        }
        return named.count == 1 ? named[0] : nil
    }

    // MARK: - CoreAudio

    private static var tv: String?
    /// The TV's own ID (GameDisplay.screenKey), for what's kept per TV.
    private static var tvKey: String?
    /// When outputs or screens last came or went: macOS moves the default itself then, which is
    /// no choice of the player's.
    private static var settling = Date.distantPast
    private static var listening = false
    /// The HDMI and DisplayPort outputs seen last: a new one is a TV's sound arriving.
    private static var screenOutputs: Set<String> = []
    private static var screenOutputsGone: [String: Date] = [:]
    /// The output Nightforge just set: its own change coming back isn't the player's choice.
    private static var ownChange: String?
    /// The output a running game opened (`.gameStarts`), for the overlay's line.
    private static var gameOutput: String?

    /// Where the output should be with `tv` showing Nightforge (GameDisplay). Also when outputs
    /// come and go: a TV's HDMI sound shows up a moment after its picture, and counts as it coming.
    static func follow(_ moment: Moment, tv: String?, tvKey: String? = nil) {
        self.tv = tv
        self.tvKey = tv == nil ? nil : tvKey
        if moment == .plugged || moment == .left { settling = Date() }
        if !listening {
            listening = true
            screenOutputs = Set(outputDevices().map(\.device).filter { $0.transport == .hdmi || $0.transport == .displayPort }.map(\.uid))
            var address = propertyAddress(kAudioHardwarePropertyDevices)
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { _, _ in
                MainActor.assumeIsolated {
                    let now = Set(outputDevices().map(\.device).filter { $0.transport == .hdmi || $0.transport == .displayPort }.map(\.uid))
                    let arrived = plugged(now, before: screenOutputs, gone: &screenOutputsGone, at: Date())
                    if now != screenOutputs { settling = Date() }
                    screenOutputs = now
                    apply(arrived ? .plugged : .look)
                }
            }
            // The player's pick in the menu bar is seen when it's made, not at the next game.
            var chosen = propertyAddress(kAudioHardwarePropertyDefaultOutputDevice)
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &chosen, .main) { _, _ in
                MainActor.assumeIsolated {
                    let current = deviceUID(defaultOutput())
                    if let own = ownChange {
                        ownChange = nil
                        if current == own { return }
                    }
                    apply(Date().timeIntervalSince(settling) < 3 ? .look : .chosen)
                }
            }
        }
        apply(moment)
    }

    /// The game ended: the overlay has nothing to say any more.
    static func gameEnded() { gameOutput = nil }

    /// The overlay's line (`inGameHint`): the device the running game still plays to.
    static var gameStillOn: String? {
        inGameHint(gameOutput: gameOutput, current: deviceUID(defaultOutput()), devices: outputDevices().map(\.device))
    }

    private static func apply(_ moment: Moment) {
        let outputs = outputDevices()
        let current = deviceUID(defaultOutput())
        let devices = outputs.map(\.device)
        let wants = tvKey.flatMap { TVSettings.soundOnTV($0) }
        let console = ConsoleMode.soundOnTV() && ConsoleMode.isOn()
        if !console, let tvKey, let wish = remembered(moment, tv: tv, devices: devices, current: current, switched: stored) {
            TVSettings.setSoundOnTV(wish, for: tvKey)
        }
        let (action, switched) = decide(moment, tv: tv, devices: devices, current: current, switched: stored, wantsTV: wants,
                                        console: console)
        switch action {
        case .none:
            break
        case .switchTo(let device):
            guard let id = outputs.first(where: { $0.device.uid == device.uid })?.id, set(id, device.uid) else { return }
            Toasts.shared.show(L10n.t("Sound now comes from %@", device.name))
            if console { GameLog.note("Console mode: sound to the TV's output (\(device.name)), was \(outputs.first { $0.device.uid == current }?.device.name ?? "none")") }
        case .restore(let uid):
            guard let id = outputs.first(where: { $0.device.uid == uid })?.id, set(id, uid) else { return }
            if moment == .consoleOff { GameLog.note("Console mode off: sound back to \(outputs.first { $0.device.uid == uid }?.device.name ?? "")") }
        }
        stored = switched
        if moment == .gameStarts { gameOutput = deviceUID(defaultOutput()) }
    }

    private static func set(_ id: AudioObjectID, _ uid: String) -> Bool {
        ownChange = uid
        guard setDefaultOutput(id) else {
            ownChange = nil
            return false
        }
        return true
    }

    private static var stored: Switched {
        get {
            let defaults = UserDefaults.standard
            if defaults.bool(forKey: "soundDeclined") { return .declined }
            guard let from = defaults.string(forKey: "soundMovedFrom"), let to = defaults.string(forKey: "soundMovedTo")
            else { return .none }
            return .moved(from: from, to: to)
        }
        set {
            let defaults = UserDefaults.standard
            defaults.set(newValue == .declined, forKey: "soundDeclined")
            if case .moved(let from, let to) = newValue {
                defaults.set(from, forKey: "soundMovedFrom")
                defaults.set(to, forKey: "soundMovedTo")
            } else {
                defaults.removeObject(forKey: "soundMovedFrom")
                defaults.removeObject(forKey: "soundMovedTo")
            }
        }
    }

    private static func propertyAddress(_ selector: AudioObjectPropertySelector,
                                        _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func value<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                                 _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal, empty: T) -> T? {
        var address = propertyAddress(selector, scope)
        var result = empty
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result) == noErr ? result : nil
    }

    private static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = propertyAddress(selector)
        var result: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result) == noErr, let result else { return nil }
        return result.takeRetainedValue() as String
    }

    private static func defaultOutput() -> AudioObjectID {
        value(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, empty: AudioObjectID(0)) ?? 0
    }

    private static func deviceUID(_ device: AudioObjectID) -> String? {
        device == 0 ? nil : string(device, kAudioDevicePropertyDeviceUID)
    }

    /// The devices that play sound.
    static func outputDevices() -> [(id: AudioObjectID, device: Device)] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var devices = propertyAddress(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &devices, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &devices, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            var streams = propertyAddress(kAudioDevicePropertyStreams, kAudioDevicePropertyScopeOutput)
            var streamSize: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &streamSize) == noErr, streamSize > 0,
                  let uid = string(id, kAudioDevicePropertyDeviceUID)
            else { return nil }
            let transport: Device.Transport
            switch value(id, kAudioDevicePropertyTransportType, empty: UInt32(0)) ?? 0 {
            case kAudioDeviceTransportTypeBuiltIn: transport = .builtIn
            case kAudioDeviceTransportTypeHDMI: transport = .hdmi
            case kAudioDeviceTransportTypeDisplayPort: transport = .displayPort
            case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: transport = .bluetooth
            case kAudioDeviceTransportTypeUSB: transport = .usb
            case kAudioDeviceTransportTypeAirPlay: transport = .airPlay
            default: transport = .other
            }
            // The built-in output's source says speakers ('ispk') or headphones ('hdpn'); on
            // Apple silicon they are devices of their own, "BuiltInSpeakerDevice" the speakers.
            let source = value(id, kAudioDevicePropertyDataSource, kAudioDevicePropertyScopeOutput, empty: UInt32(0))
            let speakers = transport == .builtIn && (source == 0x6973_706B || uid.localizedCaseInsensitiveContains("speaker"))
            return (id, Device(uid: uid, name: string(id, kAudioObjectPropertyName) ?? "", transport: transport, speakers: speakers))
        }
    }

    /// Makes `device` the default output, for every app that plays to the default.
    private static func setDefaultOutput(_ device: AudioObjectID) -> Bool {
        var address = propertyAddress(kAudioHardwarePropertyDefaultOutputDevice)
        var id = device
        return AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil,
                                          UInt32(MemoryLayout<AudioObjectID>.size), &id) == noErr
    }
}

/// What Nightforge keeps per external screen, TV or monitor, by its own ID (GameDisplay.screenKey).
/// In UserDefaults like the other settings.
enum TVSettings {
    private static let key = "tvSettings"

    /// Whether its sound should come from it: a TV the player listens to through the Mac's
    /// speakers stays so, also after unplugging it, a restart or the screens changing as a game starts.
    static func soundOnTV(_ tv: String, in defaults: UserDefaults = .standard) -> Bool? { flag("soundOnTV", tv, defaults) }

    static func setSoundOnTV(_ on: Bool, for tv: String, in defaults: UserDefaults = .standard) {
        setFlag("soundOnTV", on, tv, defaults)
    }

    /// Whether Nightforge's window goes full screen on it, as the player last had it there. Nil
    /// before that: a TV does, a monitor not (one might only want to try something quickly).
    static func fullScreen(_ screen: String, in defaults: UserDefaults = .standard) -> Bool? { flag("fullScreen", screen, defaults) }

    static func setFullScreen(_ on: Bool, for screen: String, in defaults: UserDefaults = .standard) {
        setFlag("fullScreen", on, screen, defaults)
    }

    /// Whether console mode was asked about for this TV, answered either way: once per TV, not at every plug-in.
    static func consoleAsked(_ screen: String, in defaults: UserDefaults = .standard) -> Bool { flag("consoleAsked", screen, defaults) == true }

    static func setConsoleAsked(for screen: String, in defaults: UserDefaults = .standard) {
        setFlag("consoleAsked", true, screen, defaults)
    }

    /// Whether the player saw this picture on it (TVPicture.Mode.name); one they didn't see isn't tried again.
    static func pictureSeen(_ picture: String, _ screen: String, in defaults: UserDefaults = .standard) -> Bool {
        flag("picture " + picture, screen, defaults) == true
    }

    static func setPicture(_ picture: String, seen: Bool, for screen: String, in defaults: UserDefaults = .standard) {
        setFlag("picture " + picture, seen, screen, defaults)
    }

    static func refusedPictures(_ screen: String, in defaults: UserDefaults = .standard) -> Set<String> {
        let settings = defaults.dictionary(forKey: key)?[screen] as? [String: Any] ?? [:]
        return Set(settings.filter { $0.key.hasPrefix("picture ") && $0.value as? Bool == false }.map { String($0.key.dropFirst("picture ".count)) })
    }

    /// What was measured of its changes (SteadyPlan).
    static func times(_ screen: String, in defaults: UserDefaults = .standard) -> SteadyPlan.Times {
        let settings = defaults.dictionary(forKey: key)?[screen] as? [String: Any]
        return SteadyPlan.Times(away: settings?["secondsAway"] as? [Double] ?? [], pauses: settings?["secondsBetween"] as? [Double] ?? [])
    }

    static func setTimes(_ times: SteadyPlan.Times, for screen: String, in defaults: UserDefaults = .standard) {
        set("secondsAway", times.away, screen, defaults)
        set("secondsBetween", times.pauses, screen, defaults)
    }

    private static func flag(_ name: String, _ screen: String, _ defaults: UserDefaults) -> Bool? {
        (defaults.dictionary(forKey: key)?[screen] as? [String: Any])?[name] as? Bool
    }

    private static func setFlag(_ name: String, _ on: Bool, _ screen: String, _ defaults: UserDefaults) { set(name, on, screen, defaults) }

    private static func set(_ name: String, _ value: Any, _ screen: String, _ defaults: UserDefaults) {
        var all = defaults.dictionary(forKey: key) ?? [:]
        var settings = all[screen] as? [String: Any] ?? [:]
        settings[name] = value
        all[screen] = settings
        defaults.set(all, forKey: key)
    }
}
