import SwiftUI

/// What becomes of a game while the overlay is up. The player's rule (8.11.): it gets no controller
/// input then. macOS can't take the pad from the app in front, so the game is stopped – all but a
/// Mac version that only runs online, which would lose its connection. There the overlay says so.
enum OverlayStillness: Equatable {
    case paused
    /// Not stopped, and the pad still reaches it.
    case hearsPad
    /// Not stopped, and our Wine driver keeps the pad from it (PadSilence).
    case silenced
}

/// What the overlay's blocks are given: looked up once as it opens, only values. What a block changes
/// (the volume, the frame limit, a picture taken) is written back here, so the block shows it.
struct OverlayContext: Equatable {
    var stillness: OverlayStillness?
    /// When the game's process started; nil where that can't be told.
    var startedAt: Date?
    var pads: [ControllerStatus] = []
    /// A Windows game: our Wine driver can keep the pad from it.
    var silencesPad = false
    /// A Windows game that only runs online: it isn't stopped if the driver answers.
    var runsOnIfSilent = false
    /// The game's platform; nil where no game is known.
    var platform: Platform?
    /// The graphics path the game was started with (a Windows game in Nightforge's Wine); nil where unknown.
    var graphics: GraphicsLayer?
    /// Started with nothing of Nightforge's in its process (an anti-cheat, NextStart.handsOff).
    var handsOff = false
    /// The game's graphics choice as its options sheet has it (GameOptions.preset): Automatic, Fastest, or
    /// something else (Custom, Most compatible), which the card shows and doesn't change.
    var preset = GraphicsPreset.automatic
    /// The Mac's volume; nil where the output has none in software (often HDMI).
    var volume: SystemVolume.State?
    /// Whether Screen Recording is given; nil where there is no game window to take.
    var screenRecording: Bool?
    /// What came of the last picture, for a few seconds.
    var shotNote: String?
    /// A download under way, to look at.
    var download: OverlayDownload?
    /// The performance HUD's switch (HUDSwitch); nil where it shows nothing.
    var hud: OverlayHUD?
}

/// A download, as the overlay shows it: only looked at, steered later.
struct OverlayDownload: Equatable {
    var name: String
    /// 0…1.
    var fraction: Double
    var secondsLeft: Double?
    /// Why it isn't getting on, instead of the time left: "Paused", "Preparing …".
    var note: String?
    /// Further downloads besides this one.
    var others = 0
}

/// Whether a block has something to offer for this game on this Mac. Never a question from macOS on
/// the sofa: what needs a permission says so in a sentence.
enum OverlayAvailability: Equatable {
    case ready
    /// Works from the game's next start.
    case nextStart(String)
    /// Needs a permission only a real mouse can give.
    case needsRight(String)
    /// Means nothing here: not shown at all.
    case hidden
}


/// Where a block goes in the glass leaf, top to bottom. The ways out (Continue Playing, Quit Game, Go to
/// Nightforge) aren't blocks: if a block fails, they are still there, at the bottom.
enum OverlayZone: Int, Comparable {
    /// The top line: the clock on the left, the controllers on the right.
    case corner
    /// Under the game's name.
    case head
    /// A card: something to know.
    case status
    /// A card: what changes something, with left and right.
    case control
    /// A card: what A does once.
    case tool

    static func < (a: OverlayZone, b: OverlayZone) -> Bool { a.rawValue < b.rawValue }

    /// The zones drawn as cards, one under the other.
    var isCard: Bool { self >= .status }
}

/// Who looks at the overlay, and from how far.
enum OverlaySeat: Equatable {
    /// A TV, read from three metres.
    case sofa
    /// The Mac's own screen or a monitor, an arm's length away.
    case desk
}

/// The overlay's measures, written in the board's 1080p points and sized for the seat: on a TV the
/// text stays at the board's size (24 at the least) and only the card around it shrinks, on a desk all
/// of it does. Sizes rather than a transformation, which PadFocus's frames couldn't follow.
///
/// By points, never pixels: a 4K TV that macOS runs at 1920×1080 points is a 1080p screen here. One
/// run at 3840×2160 points gets twice everything, so it fills the same share of the picture.
struct OverlayMetrics: Equatable {
    let seat: OverlaySeat
    let unit: CGFloat

    init(height: CGFloat, seat: OverlaySeat) {
        self.seat = seat
        switch seat {
        case .sofa:
            unit = min(max(height / 1080, 0.7), 2)
        case .desk:
            // A point on a desk is much the same size from one screen to the next, so more points
            // ask for less growth than on a TV: 1.5 times at 2160, a 4K monitor without Retina scaling.
            unit = min(max((height + 1080) / 2160, 1), 2)
        }
    }

    /// The card, its gaps and whatever is drawn.
    func callAsFunction(_ points: CGFloat) -> CGFloat { points * unit * (seat == .sofa ? 0.8 : 0.55) }
    /// What is read, and the focus ring, which has to be seen from as far.
    func text(_ points: CGFloat) -> CGFloat { points * unit * (seat == .sofa ? 1 : 0.55) }
    /// The game's name, the clock, a question: big on the board, so there is room to give on a TV.
    func heading(_ points: CGFloat) -> CGFloat { points * unit * (seat == .sofa ? 0.82 : 0.55) }

    /// From the screen's edge: the board's 5 % on a TV, whose picture can run past its frame.
    var top: CGFloat { (seat == .sofa ? 54 : 24) * unit }
    var trailing: CGFloat { (seat == .sofa ? 96 : 24) * unit }

    /// The glass leaf's width: about a third of the screen (the board of 23.11.), in the seat's sizes so the
    /// text keeps its room – 640 of 1920 points on a TV, 495 of a MacBook's 1512 – and never past 40 %. On a TV with
    /// "Larger text" (`textScale`) it grows with the words, or half of them would be squeezed.
    func bar(screenWidth: CGFloat, textScale: CGFloat = 1) -> CGFloat {
        let grown = seat == .sofa ? max(1, textScale / TextLevels.tv) : 1
        return min(self(seat == .sofa ? 800 : 900) * grown, screenWidth * 0.4)
    }
}

/// What the pad does on a block's card: up and down reach it, A does `activate`, left and right `adjust`.
/// The mouse does what A does, or left and right where `clickAdjusts` (`click`).
/// All of it is only called on the main thread, by PadFocus and the card.
struct OverlayFocus {
    /// Its `padFocus` id, "overlay.<block>".
    let id: String
    var activate: () -> Void
    var adjust: ((Int) -> Void)?
    /// A value the mouse changes: a click left of the card's middle is left, one right of it right – never A,
    /// which on the volume card mutes (audit 0.4, OV3).
    var clickAdjusts = false

    /// A click at `x` on a card `width` wide, from its left edge.
    func click(at x: CGFloat, width: CGFloat) {
        if clickAdjusts, let adjust { adjust(x < width / 2 ? -1 : 1) } else { activate() }
    }
}

/// One thing the overlay can show. A new one is a new type and an entry in `OverlayTiles.all`.
protocol OverlayTile {
    var id: String { get }
    var zone: OverlayZone { get }
    /// Its name, for the line that says why it can't be used now.
    var title: String { get }
    func availability(in context: OverlayContext) -> OverlayAvailability
    /// What the pad does on it; nil for one that is only looked at.
    func focus(in context: OverlayContext) -> OverlayFocus?
    @MainActor func view(in context: OverlayContext, metrics: OverlayMetrics) -> AnyView
}

extension OverlayTile {
    func focus(in context: OverlayContext) -> OverlayFocus? { nil }
}

enum OverlayTiles {
    static let all: [any OverlayTile] = [
        OverlayClockTile(), OverlayPadsTile(), OverlaySessionTile(),
        OverlayVolumeTile(), OverlayFramesTile(), OverlayHUDTile(), OverlayShotTile(), OverlayDownloadTile(),
    ]

    /// The blocks to show, by zone; within one in the order of `tiles`.
    static func visible(_ tiles: [any OverlayTile] = all, in context: OverlayContext) -> [any OverlayTile] {
        tiles.enumerated()
            .filter { $0.element.availability(in: context) != .hidden }
            .sorted { ($0.element.zone, $0.offset) < ($1.element.zone, $1.offset) }
            .map(\.element)
    }

    /// For wine.log as the overlay opens: which blocks show and how, and which mean nothing here.
    static func summary(_ tiles: [any OverlayTile] = all, in context: OverlayContext) -> String {
        var shown: [String] = [], gone: [String] = []
        for tile in tiles {
            switch tile.availability(in: context) {
            case .ready: shown.append(tile.id)
            case .nextStart: shown.append(tile.id + " (next start)")
            case .needsRight: shown.append(tile.id + " (needs a permission)")
            case .hidden: gone.append(tile.id)
            }
        }
        return shown.joined(separator: ", ") + (gone.isEmpty ? "" : "; not here: " + gone.joined(separator: ", "))
    }

    /// The pad's stops on the cards, top to bottom: a card that only says why it can't be used now has none.
    static func stops(_ tiles: [any OverlayTile] = all, in context: OverlayContext) -> [String] {
        visible(tiles, in: context).compactMap { tile in
            guard tile.zone.isCard else { return nil }
            switch tile.availability(in: context) {
            case .ready, .nextStart: return tile.focus(in: context)?.id
            case .needsRight, .hidden: return nil
            }
        }
    }
}

/// The overlay's rules that need no screen.
enum OverlayRules {
    /// How long a game stays stopped for the fingers to come off the pad, at most.
    nonisolated static let releaseLimit: TimeInterval = 1

    nonisolated static func stillness(platform: Platform, onlineOnly: Bool) -> OverlayStillness {
        platform == .mac && onlineOnly ? .hearsPad : .paused
    }

    /// What the overlay may say of it: "paused" only with a process to stop.
    nonisolated static func said(_ stillness: OverlayStillness?, processes: Int) -> OverlayStillness? {
        stillness == .paused && processes == 0 ? nil : stillness
    }

    /// A Windows game that only runs online would lose its connection if it stood: it runs on, if our
    /// Wine driver answers that it keeps the pad from it. Without an answer it's stopped like the rest.
    nonisolated static func runsOnIfSilent(platform: Platform, onlineOnly: Bool) -> Bool {
        platform == .windows && onlineOnly
    }

    /// Whether the panel goes when its game has ended. A game the overlay doesn't stop (one that only
    /// plays online) can end under it – thrown out by its server, crashed – and a stopped one can be
    /// ended from outside: the side bar then stood over Nightforge with "Continue Playing" and "Quit
    /// Game" for a game that was gone, and kept the pad. Not the question about a start (`openedFor`),
    /// which the curtain's watch takes away, nor a panel already on its way to Nightforge.
    nonisolated static func goesWithGame(open: Bool, openedFor: OverlayStep, leaving: Bool) -> Bool {
        open && openedFor == .menu && !leaving
    }

    /// Whether a stopped game may run on: nothing is held any more – or it has waited long enough,
    /// for a stick the player keeps pushed.
    nonisolated static func mayRunOn(padIdle: Bool, waited: TimeInterval) -> Bool {
        padIdle || waited >= releaseLimit
    }

    /// The ways out at the bottom, as the pad reaches them top to bottom: a restart first when a controller
    /// came late, then Continue Playing over the width, Quit Game and Go to Nightforge side by side.
    nonisolated static func ways(lateController: Bool) -> [String] {
        (lateController ? ["overlay.restart"] : []) + ["overlay.continue", "overlay.quit", "overlay.nightforge"]
    }

    /// "24 min", "1 h 24 min", "2 h".
    nonisolated static func sessionLength(seconds: TimeInterval) -> String {
        let minutes = max(1, Int(seconds) / 60)
        guard minutes >= 60 else { return "\(minutes) " + L10n.t("min") }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) " + L10n.t("min")
    }

    /// "Playing for 1 h 24 min · paused" – how long first, as the board has it.
    nonisolated static func sessionLine(_ stillness: OverlayStillness?, startedAt: Date?, now: Date) -> String {
        let state: String?
        switch stillness {
        case .paused: state = L10n.t("paused")
        case .hearsPad, .silenced: state = L10n.t("keeps running")
        case nil: state = nil
        }
        let length = startedAt.map { L10n.t("Playing for %@", sessionLength(seconds: now.timeIntervalSince($0))) }
        return [length, state].compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: Volume

    /// "60 %", or "Sound off" while muted.
    nonisolated static func volumeLabel(_ volume: SystemVolume.State) -> String {
        volume.muted ? L10n.t("Sound off") : Format.percent(Int((volume.volume * 100).rounded()))
    }

    /// The volume after one press left (-1) or right (1), a sixteenth as the Mac's keys go; nil when the
    /// press changes nothing: at the end of the scale, or left while muted, which stays muted.
    nonisolated static func volumeStep(_ volume: SystemVolume.State, dx: Int) -> Float? {
        guard dx != 0, !(volume.muted && dx < 0) else { return nil }
        let next = SystemVolume.step(volume.volume, up: dx > 0)
        return next == volume.volume && !volume.muted ? nil : next
    }

    // MARK: Graphics choice (the two stellungen of the options sheet)

    /// The two values the card switches between, as the options sheet has them (`GraphicsPreset.choices`).
    nonisolated static let modeChoices: [GraphicsPreset] = GraphicsPreset.choices

    /// Where the choice can be made. Not for a Mac version, whose frame rate is the game's own; not on
    /// WineD3D, which no limit reaches; not on D3DMetal in a game that starts with nothing of Nightforge's in
    /// it, where the limit is never set (D3DMetalPace). Everywhere else from the next start: DXVK and DXMT
    /// read it once, when the game makes its device. Live on D3DMetal waits for its probe.
    nonisolated static func frameAvailability(platform: Platform?, graphics: GraphicsLayer?, handsOff: Bool) -> OverlayAvailability {
        guard platform == .windows, graphics != .wined3d, !(graphics == .d3dmetal && handsOff) else { return .hidden }
        return .nextStart(L10n.t("Applies from the next start."))
    }

    /// Whether the card may change the choice: only from one of the two stellungen. Custom (the player's own
    /// expert values), Most compatible and a saved Balanced are shown and left alone; the options sheet changes them.
    nonisolated static func canSwitchMode(_ preset: GraphicsPreset) -> Bool { modeChoices.contains(preset) }

    /// One press: left and right go between the two and stop at the ends; `wrap` (A) turns it round. nil where the
    /// press changes nothing, and always for a choice the card doesn't switch.
    nonisolated static func nextMode(_ preset: GraphicsPreset, dx: Int, wrap: Bool = false) -> GraphicsPreset? {
        guard let at = modeChoices.firstIndex(of: preset) else { return nil }
        let index = wrap ? (at + 1) % modeChoices.count : at + (dx > 0 ? 1 : dx < 0 ? -1 : 0)
        guard modeChoices.indices.contains(index), index != at else { return nil }
        return modeChoices[index]
    }

    /// "Automatic", "Fastest", "Custom", "Most compatible": the name the options sheet gives it.
    nonisolated static func modeLabel(_ preset: GraphicsPreset) -> String { preset.label }

    /// The segment lit on the card: 0 or 1 along `modeChoices`; none for a choice the card doesn't switch.
    nonisolated static func modeSegment(_ preset: GraphicsPreset) -> Int? { modeChoices.firstIndex(of: preset) }

    /// The line under a choice the card leaves alone; nil for the two it switches.
    nonisolated static func modeNote(_ preset: GraphicsPreset) -> String? {
        canSwitchMode(preset) ? nil : L10n.t("Set in the game's options.")
    }

    /// The game's options with `preset` chosen in the overlay, as the options sheet does it (`GameOptions.choose`).
    /// nil for a game that stands on Custom or another choice: its own values are never overwritten here.
    nonisolated static func withMode(_ options: GameOptions, _ preset: GraphicsPreset) -> GameOptions? {
        guard canSwitchMode(options.preset), canSwitchMode(preset), options.preset != preset else { return nil }
        var next = options
        next.choose(preset)
        return next
    }

    // MARK: Screenshot

    /// Without Screen Recording a sentence, never macOS's question: it can only be answered with a mouse.
    nonisolated static func shotAvailability(_ screenRecording: Bool?) -> OverlayAvailability {
        switch screenRecording {
        case nil: return .hidden
        case true?: return .ready
        case false?: return .needsRight(L10n.t("Needs the Screen Recording permission, given in System Settings with a mouse."))
        }
    }

    /// The short line after a picture; nil where the card says it another way (no permission).
    nonisolated static func shotNote(_ outcome: GameScreenshot.Outcome, folderName: String) -> String? {
        switch outcome {
        case .saved: return L10n.t("Saved in “%@”", folderName)
        case .noWindow: return L10n.t("No picture of the game to take right now.")
        case .failed: return L10n.t("The screenshot didn't work.")
        case .needsPermission: return nil
        }
    }

    // MARK: Download

    /// The one to show of `downloads` (in the library's order): one that gets on before one that is paused or waits for room,
    /// which stood there with its percent as if it were loading. Its words are the downloads panel's.
    static func download(of downloads: [Game], rates: [GameID: DownloadRate], storeStopped: Bool) -> OverlayDownload? {
        func rests(_ game: Game) -> Bool { storeStopped || game.downloadPaused || game.downloadNeedsSpace != nil }
        func fraction(_ game: Game) -> Double? {
            if case .downloading(let fraction) = game.install { return fraction }
            return nil
        }
        let moving = downloads.filter { !rests($0) }
        guard let game = moving.first(where: { fraction($0) != nil }) ?? moving.first ?? downloads.first else { return nil }
        let note = game.downloadNeedsSpace != nil ? L10n.t("Paused – not enough space") : game.downloadPaused ? L10n.t("Paused")
            : storeStopped ? L10n.t("Stopped") : fraction(game) == nil ? L10n.t("Preparing …") : nil
        return OverlayDownload(name: game.name, fraction: fraction(game) ?? 0,
                               secondsLeft: note == nil ? rates[game.gameID]?.secondsLeft(total: Double(game.sizeOnDisk)) : nil,
                               note: note, others: downloads.count - 1)
    }

    /// "62 %" beside the card's title.
    nonisolated static func downloadPercent(_ download: OverlayDownload) -> String {
        Format.percent(Int((min(max(download.fraction, 0), 1) * 100).rounded(.down)))
    }

    /// "Valheim · 8 min left", and how many more.
    nonisolated static func downloadLine(_ download: OverlayDownload) -> String {
        var parts = [download.name]
        if let note = download.note { parts.append(note) }
        if let seconds = download.secondsLeft { parts.append(L10n.t("%@ left", DownloadRate.duration(seconds))) }
        if download.others > 0 { parts.append(L10n.t("%ld more", download.others)) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - The top line and the head

private struct OverlayClockTile: OverlayTile {
    let id = "clock"
    let zone = OverlayZone.corner
    var title: String { "" }

    func availability(in context: OverlayContext) -> OverlayAvailability { .ready }

    @MainActor func view(in context: OverlayContext, metrics m: OverlayMetrics) -> AnyView {
        AnyView(TimelineView(.everyMinute) { time in
            Text(time.date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(L10n.locale)))
                .font(size: m.text(26), weight: .semibold)
                .foregroundStyle(Theme.ink.opacity(0.85))
        })
    }
}

/// The controllers' batteries, side by side at the top right; their names for VoiceOver.
private struct OverlayPadsTile: OverlayTile {
    let id = "pads"
    let zone = OverlayZone.corner
    var title: String { L10n.t("Controller") }

    func availability(in context: OverlayContext) -> OverlayAvailability { context.pads.isEmpty ? .hidden : .ready }

    @MainActor func view(in context: OverlayContext, metrics m: OverlayMetrics) -> AnyView {
        // Three and more: the batteries alone, or they'd reach past the leaf.
        AnyView(ViewThatFits(in: .horizontal) {
            OverlayPadBadges(pads: context.pads, percent: true, metrics: m)
            OverlayPadBadges(pads: context.pads, percent: false, metrics: m)
        }
        .frame(maxWidth: .infinity, alignment: .trailing))
    }
}

private struct OverlaySessionTile: OverlayTile {
    let id = "session"
    let zone = OverlayZone.head
    var title: String { "" }

    func availability(in context: OverlayContext) -> OverlayAvailability { .ready }

    @MainActor func view(in context: OverlayContext, metrics m: OverlayMetrics) -> AnyView {
        AnyView(VStack(alignment: .leading, spacing: m(10)) {
            TimelineView(.everyMinute) { time in
                Text(OverlayRules.sessionLine(context.stillness, startedAt: context.startedAt, now: time.date))
                    .font(size: m.text(26))
                    .foregroundStyle(Theme.muted)
            }
            if context.stillness == .hearsPad {
                Text(L10n.t("This game still gets your controller input."))
                    .font(size: m.text(24), weight: .medium)
                    .foregroundStyle(Theme.sodium)
                    .fixedSize(horizontal: false, vertical: true)
            }
        })
    }
}

// MARK: - The cards

/// The Mac's volume: left and right in the steps of its own keys – a click on that half of the card as well –
/// and A on the pad mutes. Left out where the output has no volume in software.
private struct OverlayVolumeTile: OverlayTile {
    let id = "volume"
    let zone = OverlayZone.control
    var title: String { L10n.t("Volume") }

    func availability(in context: OverlayContext) -> OverlayAvailability { context.volume == nil ? .hidden : .ready }

    func focus(in context: OverlayContext) -> OverlayFocus? {
        OverlayFocus(id: "overlay.volume", activate: { MainActor.assumeIsolated { GameOverlay.toggleMute() } },
                     adjust: { dx in MainActor.assumeIsolated { GameOverlay.changeVolume(by: dx) } }, clickAdjusts: true)
    }

    @MainActor func view(in context: OverlayContext, metrics m: OverlayMetrics) -> AnyView {
        guard let volume = context.volume else { return AnyView(EmptyView()) }
        return AnyView(VStack(alignment: .leading, spacing: m(16)) {
            OverlayCardLine(title: title, value: OverlayRules.volumeLabel(volume), metrics: m)
            OverlayLevel(value: volume.muted ? 0 : CGFloat(volume.volume), metrics: m)
        })
    }
}

/// The graphics choice for the game's next start: the options sheet's two stellungen, Automatic and Fastest. A game
/// on Custom or another choice shows it and keeps it (its values are the player's own): nothing to press, so the pad goes past.
private struct OverlayFramesTile: OverlayTile {
    let id = "frames"
    let zone = OverlayZone.control
    var title: String { MenuNames.grafikWahl }

    func availability(in context: OverlayContext) -> OverlayAvailability {
        let availability = OverlayRules.frameAvailability(platform: context.platform, graphics: context.graphics, handsOff: context.handsOff)
        // "Applies from the next start" only where something can be chosen.
        if case .nextStart = availability, !OverlayRules.canSwitchMode(context.preset) { return .ready }
        return availability
    }

    func focus(in context: OverlayContext) -> OverlayFocus? {
        guard OverlayRules.canSwitchMode(context.preset) else { return nil }
        return OverlayFocus(id: "overlay.frames", activate: { MainActor.assumeIsolated { GameOverlay.chooseMode(by: 1, wrap: true) } },
                            adjust: { dx in MainActor.assumeIsolated { GameOverlay.chooseMode(by: dx) } })
    }

    @MainActor func view(in context: OverlayContext, metrics m: OverlayMetrics) -> AnyView {
        AnyView(VStack(alignment: .leading, spacing: m(14)) {
            if let note = OverlayRules.modeNote(context.preset) {
                // Nothing to switch here: its name and where it's set, no two fields of which none is lit.
                OverlayCardLine(title: title, value: OverlayRules.modeLabel(context.preset), metrics: m)
                Text(note)
                    .font(size: m.text(24))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                // The lit field says which: its name isn't written a second time.
                OverlayCardLine(title: title, value: nil, metrics: m)
                OverlaySegments(values: Array(OverlayRules.modeChoices.indices), chosen: OverlayRules.modeSegment(context.preset), metrics: m,
                                label: { OverlayRules.modeLabel(OverlayRules.modeChoices[$0]) })
            }
        })
    }
}

/// A picture of the game's window, where macOS keeps its screenshots. A says it once, the card then says
/// where it went.
private struct OverlayShotTile: OverlayTile {
    let id = "shot"
    let zone = OverlayZone.tool
    var title: String { L10n.t("Screenshot") }

    func availability(in context: OverlayContext) -> OverlayAvailability { OverlayRules.shotAvailability(context.screenRecording) }

    func focus(in context: OverlayContext) -> OverlayFocus? {
        OverlayFocus(id: "overlay.shot", activate: { MainActor.assumeIsolated { GameOverlay.takeScreenshot() } })
    }

    @MainActor func view(in context: OverlayContext, metrics m: OverlayMetrics) -> AnyView {
        AnyView(VStack(alignment: .leading, spacing: m(8)) {
            OverlayCardLine(title: title, value: context.shotNote == nil ? L10n.t("Take Now") : nil, metrics: m)
            if let note = context.shotNote {
                Text(note)
                    .font(size: m.text(24))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        })
    }
}

/// A download under way: how far, how long still. Only to look at; steering it comes later.
private struct OverlayDownloadTile: OverlayTile {
    let id = "download"
    let zone = OverlayZone.tool
    var title: String { L10n.t("Current download") }

    func availability(in context: OverlayContext) -> OverlayAvailability { context.download == nil ? .hidden : .ready }

    @MainActor func view(in context: OverlayContext, metrics m: OverlayMetrics) -> AnyView {
        guard let download = context.download else { return AnyView(EmptyView()) }
        return AnyView(VStack(alignment: .leading, spacing: m(12)) {
            OverlayCardLine(title: title, value: OverlayRules.downloadPercent(download), metrics: m)
            OverlayLevel(value: CGFloat(download.fraction), metrics: m, tint: NightforgeMark.seamColor, knob: false)
            // The time left stands last: never cut off behind a long name.
            Text(OverlayRules.downloadLine(download))
                .font(size: m.text(24))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        })
    }
}

// MARK: - Pieces

/// A card's title on the left, its value on the right – below it where the two don't fit one line.
struct OverlayCardLine: View {
    let title: String
    let value: String?
    let metrics: OverlayMetrics

    var body: some View {
        if let value {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: metrics(12)) {
                    name
                    Spacer(minLength: 0)
                    said(value)
                }
                VStack(alignment: .leading, spacing: metrics(6)) {
                    name
                    said(value).minimumScaleFactor(OverlaySegments.give)
                }
            }
        } else {
            name
        }
    }

    private var name: some View {
        Text(title)
            .font(size: metrics.text(24))
            .foregroundStyle(Theme.muted)
            .lineLimit(1)
    }

    private func said(_ value: String) -> some View {
        Text(value)
            .font(size: metrics.text(26), weight: .semibold)
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
    }
}

/// On or off, as Settings' switches look, only to look at: the whole card is what's pressed.
struct OverlaySwitch: View {
    let isOn: Bool
    let metrics: OverlayMetrics
    @Environment(\.textScale) private var textScale

    var body: some View {
        // As tall as the title beside it, in every text size.
        let unit = metrics.text(1) * textScale
        Capsule()
            .fill(isOn ? Theme.sodium : .white.opacity(0.16))
            .frame(width: unit * 46, height: unit * 26)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle().fill(.white).padding(unit * 3)
            }
            .accessibilityHidden(true)
    }
}

/// A level, drawn by hand rather than a Slider (the panel never takes the keys, ENTWURF-OVERLAY §4).
private struct OverlayLevel: View {
    let value: CGFloat
    let metrics: OverlayMetrics
    var tint = Theme.ink
    var knob = true

    var body: some View {
        let m = metrics
        let height = knob ? m(10) : m(8)
        GeometryReader { geo in
            let filled = geo.size.width * min(max(value, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.16))
                // Never narrower than the knob over it: at 0 a sliver looked out beside it.
                Capsule().fill(tint).frame(width: max(knob ? m(30) : height, filled))
                if knob {
                    Circle()
                        .fill(tint)
                        .overlay(Circle().strokeBorder(Theme.night.opacity(0.6), lineWidth: m(4)))
                        .frame(width: m(30), height: m(30))
                        .offset(x: min(max(filled - m(15), 0), geo.size.width - m(30)))
                }
            }
            .frame(height: geo.size.height)
        }
        .frame(height: knob ? m(30) : height)
        .accessibilityHidden(true)
    }
}

/// Automatic · Fastest, the one chosen lit.
struct OverlaySegments: View {
    /// Larger text may give back what it grew by, never more: 1.6 × 0.7 is still over the board's sizes.
    static let give: CGFloat = 0.7

    let values: [Int]
    let chosen: Int?
    let metrics: OverlayMetrics
    var label: (Int) -> String = { $0 == 0 ? L10n.t("no limit") : "\($0)" }

    var body: some View {
        let m = metrics
        HStack(spacing: m(8)) {
            ForEach(values, id: \.self) { value in
                let on = value == chosen
                Text(label(value))
                    .font(size: m.text(24), weight: on ? .bold : .regular)
                    .foregroundStyle(on ? Theme.night : Theme.ink.opacity(0.8))
                    .lineLimit(1)
                    .minimumScaleFactor(Self.give)
                    .padding(.horizontal, m(12))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, m(10))
                    .background(Capsule().fill(on ? Theme.ink.opacity(0.92) : .clear))
            }
        }
        .padding(m(6))
        .background(Capsule().fill(.white.opacity(0.08)))
        .accessibilityHidden(true)
    }
}

/// One controller symbol, then each battery beside it: without the symbol it read as the Mac's own.
struct OverlayPadBadges: View {
    let pads: [ControllerStatus]
    let percent: Bool
    let metrics: OverlayMetrics

    var body: some View {
        let m = metrics
        HStack(spacing: m(14)) {
            Image(systemName: "gamecontroller.fill")
                .font(size: m.text(22))
                .foregroundStyle(Theme.muted)
            // One on a cable may not say how full it is: then the symbol stands for it.
            ForEach(Array(pads.filter { $0.battery != nil }.enumerated()), id: \.offset) { _, pad in
                OverlayPadBadge(pad: pad, percent: percent, metrics: m)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pads.map(\.label).joined(separator: ", "))
    }
}

/// A controller's battery.
private struct OverlayPadBadge: View {
    let pad: ControllerStatus
    let percent: Bool
    let metrics: OverlayMetrics

    private var low: Bool { (pad.battery ?? 1) < 0.2 && !pad.charging }

    var body: some View {
        let m = metrics
        HStack(spacing: m(10)) {
            if let battery = pad.battery {
                if pad.charging {
                    Image(systemName: "bolt.fill")
                        .font(size: m.text(22))
                        .foregroundStyle(Theme.sodium)
                }
                OverlayBattery(level: CGFloat(battery), low: low, metrics: m)
                if percent {
                    Text(Format.percent(Int((battery * 100).rounded())))
                        .foregroundStyle(low ? Theme.sodium : Theme.ink.opacity(0.85))
                }
            }
        }
        .font(size: m.text(26), weight: .semibold)
        .lineLimit(1)
    }
}

private struct OverlayBattery: View {
    let level: CGFloat
    let low: Bool
    let metrics: OverlayMetrics

    var body: some View {
        let m = metrics
        let shape = RoundedRectangle(cornerRadius: m(7), style: .continuous)
        Color.clear
            .frame(width: m(62), height: m(26))
            .overlay(alignment: .leading) {
                (low ? Theme.sodium : Theme.ink)
                    .frame(width: m(62) * max(0, min(level, 1)))
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Theme.ink.opacity(0.55), lineWidth: m(2)))
            .accessibilityHidden(true)
    }
}
