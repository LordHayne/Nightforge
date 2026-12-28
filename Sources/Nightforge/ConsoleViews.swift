import SwiftUI

private struct ConsoleMetricsKey: EnvironmentKey { static let defaultValue: ConsoleMetrics? = nil }
private struct ConsoleArrivedKey: EnvironmentKey { static let defaultValue = true }

extension EnvironmentValues {
    /// Set where console mode's own pages show; nil at the desk. The hints and the play button take their looks from it.
    var consoleMetrics: ConsoleMetrics? {
        get { self[ConsoleMetricsKey.self] }
        set { self[ConsoleMetricsKey.self] = newValue }
    }
    /// False while the opening still stands before the page (ConsoleOpening).
    var consoleArrived: Bool {
        get { self[ConsoleArrivedKey.self] }
        set { self[ConsoleArrivedKey.self] = newValue }
    }
}

/// A part of the page that comes in as the opening ends: it fades in and settles from a little lower.
struct ConsoleArrival: ViewModifier {
    var rise: CGFloat = 0
    let delay: TimeInterval
    var length: TimeInterval = 0.6
    @Environment(\.consoleArrived) private var arrived
    @Environment(\.reduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(arrived ? 1 : 0)
            .offset(y: arrived || reduceMotion ? 0 : rise)
            .animation(arrived ? .timingCurve(0.16, 1, 0.3, 1, duration: length).delay(reduceMotion ? 0 : delay) : nil, value: arrived)
    }
}

/// Console mode's text: the drawing's sizes, which "Larger text" already steps up (ConsoleMetrics.type), so the text scale
/// of the rest of Nightforge doesn't come on top.
struct ConsoleText: ViewModifier {
    func body(content: Content) -> some View { content.environment(\.textScale, 1).environment(\.barScale, 1) }
}

/// A shoulder button's name on a small key, beside what it switches: L1 and R1 at the sections, L2 and R2 at the shelves.
struct ConsoleShoulder: View {
    let name: String
    let metrics: ConsoleMetrics

    init(_ name: String, metrics: ConsoleMetrics) {
        self.name = name
        self.metrics = metrics
    }

    var body: some View {
        Text(name)
            .font(size: metrics.type(18), weight: .bold)
            .fixedSize()
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, metrics(10))
            .frame(height: metrics(32))
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: metrics(9), style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: metrics(9), style: .continuous).strokeBorder(.white.opacity(0.23)))
            .accessibilityHidden(true)
    }
}

// MARK: - Header

/// The strip at the top: the N and the name, the three sections, and at the right what the clock and the batteries say.
/// Updates and downloads stand there only while there are any. Settings and power stand there faintly, whole with the
/// pad's highlight (or the mouse); ⧉ has both in one press.
struct ConsoleHeader: View {
    let metrics: ConsoleMetrics
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var focus = PadFocus.shared
    @Environment(\.consoleArrived) private var arrived
    @Environment(\.reduceMotion) private var reduceMotion

    var body: some View {
        let m = metrics
        let tools = ConsoleSurface.tools(controller: model.controllerConnected, highlightThere: focus.focused?.hasPrefix("top.") == true)
        HStack(spacing: 0) {
            NightforgeMark()
                .frame(width: m.mark.width, height: m.mark.height)
                .opacity(arrived ? 1 : 0)
                .animation(arrived ? .linear(duration: ConsoleOpeningPlan.markIn.length).delay(reduceMotion ? 0 : ConsoleOpeningPlan.markIn.from) : nil,
                           value: arrived)
                .padding(.leading, m.mark.minX - m.side)
            HStack(spacing: 0) {
                Text("Nightforge")
                    .displayFont(m.type(32))
                    .foregroundStyle(Theme.ink)
                    .fixedSize()
                    .padding(.leading, m(26))
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: m(34)) {
                    // With a controller: L1 one to the left, R1 one to the right, as at the desk (SectionSwitch). They give
                    // way to what asks for the player on the right.
                    let keys = model.controllerConnected && model.availableUpdate == nil && model.chargerWarning == nil
                    if keys { ConsoleShoulder(model.padSymbols.shoulders[0], metrics: m) }
                    tab(.home, L10n.t("Home")) { model.goHome() }
                    tab(.library, L10n.t("Library")) { model.goLibrary() }
                    tab(.discover, L10n.t("Discover")) { model.goDiscover() }
                    if keys { ConsoleShoulder(model.padSymbols.shoulders[1], metrics: m) }
                }
                .padding(.leading, m(64))
                .accessibilityElement(children: .contain)
                .accessibilityLabel(L10n.t("Sections"))
                Spacer(minLength: m(20))
                HStack(spacing: m(14)) {
                    HStack(spacing: m(14)) {
                        tool("gearshape", id: "top.settings", L10n.t("Settings")) { model.openSettings() }
                        if model.route != .launchers, !model.gameOnScreen {
                            tool("power", id: "top.power", L10n.t("Power")) { model.openPowerMenu(byPad: PadFocus.shared.focused == "top.power") }
                        }
                    }
                    .opacity(tools)
                    .animation(.easeOut(duration: 0.18), value: tools)
                    waiting
                    status
                }
            }
            .modifier(ConsoleArrival(delay: 0.5, length: 0.4))
        }
        .padding(.horizontal, m.side)
        .padding(.top, m.mark.minY)
        .frame(height: m.header, alignment: .top)
        .frame(maxWidth: .infinity)
    }

    private func tab(_ level: Route.Level, _ title: String, action: @escaping () -> Void) -> some View {
        let on = model.route.level == level
        return Button(action: action) {
            Text(title)
                .font(size: metrics.type(26), weight: .bold)
                .foregroundStyle(on ? Theme.ink : Theme.mutedColor)
                .fixedSize()
                .modifier(ConsoleRingRoom(metrics: metrics))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .padFocus(level.highlight, cornerRadius: metrics(16), activate: action)
        .padding(.horizontal, -metrics(ConsoleRingRoom.side))
        .padding(.vertical, -metrics(ConsoleRingRoom.above))
        .animation(.easeOut(duration: 0.2), value: on)
    }

    private func tool(_ symbol: String, id: String, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(size: metrics(22), weight: .semibold, scales: false)
                .foregroundStyle(Theme.ink)
                .frame(width: metrics(48), height: metrics(48))
        }
        .buttonStyle(GlassButtonStyle(shape: Circle()))
        .help(name)
        .accessibilityLabel(name)
        .padFocus(id, cornerRadius: metrics(24), activate: action)
    }

    /// What asks for the player: a new Nightforge, open updates, downloads.
    @ViewBuilder private var waiting: some View {
        if let update = model.availableUpdate {
            Button { model.installUpdate() } label: {
                HStack(spacing: metrics(10)) {
                    if model.updating { GlassSpinner(size: metrics(18)) } else { Image(systemName: "arrow.down.circle") }
                    Text(model.updating ? L10n.t("Updating …") : L10n.t("Update to %@", update.version)).lineLimit(1).fixedSize()
                }
                .font(size: metrics.type(20), weight: .semibold)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, metrics(22))
                .frame(height: metrics(48))
            }
            .buttonStyle(GlassButtonStyle(shape: Capsule(), fadesWhenDisabled: false))
            .disabled(model.updating)
            .padFocus("top.update", enabled: !model.updating, cornerRadius: metrics(24), activate: { model.installUpdate() })
            .help(L10n.t("Installs the new version and restarts Nightforge. Your games and settings stay."))
        }
        if let warning = model.chargerWarning { ChargerPill(warning: warning, power: model.power).environment(\.barScale, metrics(48) / 38) }
        UpdatesButton(board: model.updatesBoard)
            .environment(\.barScale, metrics(48) / 38)
            .environment(\.textScale, metrics.type(20) / 13)
        if !model.downloads.isEmpty || model.move != nil {
            DownloadsButton()
                .padding(.horizontal, metrics(5))
                .frame(height: metrics(48))
                .background(GlassBackground(glass: .regular, shape: Capsule()))
                .environment(\.barScale, metrics(48) / 38)
                .environment(\.textScale, metrics.type(20) / 13)
        }
    }

    /// The controllers' batteries, the Mac's while it runs on its own, and the time.
    private var status: some View {
        let pads = Array(model.controllerStatuses.prefix(4))
        return HStack(spacing: metrics(14)) {
            ForEach(Array(pads.enumerated()), id: \.offset) { _, pad in
                HStack(spacing: metrics(6)) {
                    if pads.count > 1, let player = pad.player { Text("\(player)").foregroundStyle(Theme.muted) }
                    Image(systemName: pad.symbol)
                        .foregroundStyle(pad.isLow ? Theme.sodium : Theme.ink.opacity(0.88))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(pad.label)
                .help(L10n.t("Controller battery"))
            }
            if model.power.onBattery, let level = model.power.level {
                Label(Format.percent(Int((level * 100).rounded())), systemImage: "laptopcomputer")
                    .foregroundStyle(level < 0.2 ? Theme.sodium : Theme.ink.opacity(0.88))
            }
            TimelineView(.everyMinute) { context in
                Text(context.date, format: .dateTime.hour().minute().locale(L10n.locale))
                    .foregroundStyle(Theme.ink)
            }
        }
        .font(size: metrics.type(24), weight: .semibold)
        .monospacedDigit()
        .padding(.horizontal, metrics(22))
        .frame(height: metrics(48))
        .background(Color(red: 0x14 / 255, green: 0x1A / 255, blue: 0x24 / 255).opacity(0.66), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.17)))
    }
}

// MARK: - A cover

/// Room for the pad's frame around a word; the word itself stays where it stood (the caller takes the room back).
struct ConsoleRingRoom: ViewModifier {
    static let side: CGFloat = 14
    static let above: CGFloat = 6
    let metrics: ConsoleMetrics

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, metrics(Self.side))
            .padding(.vertical, metrics(Self.above))
            .contentShape(Rectangle())
    }
}

/// A game's cover on console mode's pages. At rest it is only the picture; what it says besides is said where it counts:
/// a line of light while something loads, a sign when the game isn't on this Mac, "Running".
struct ConsoleCover: View {
    let game: Game
    /// How large it is drawn, and at which size it was laid out (the chosen one grows by `scaleEffect`, not by layout).
    let width: CGFloat
    let selected: Bool
    /// The chosen one's frame; fainter while the pad's highlight is somewhere else.
    var ring: Double = 1
    var running = false
    /// Darker than the chosen one at rest.
    var dimmed = true
    var facts: String?
    let updates: UpdatesBoard
    let metrics: ConsoleMetrics
    @State private var cover: NSImage?
    @Environment(\.reduceMotion) private var reduceMotion

    var body: some View {
        let m = metrics
        let shape = RoundedRectangle(cornerRadius: m(14), style: .continuous)
        let away = Self.isAway(game)
        ZStack {
            ConsoleShadow(width: width, metrics: m)
                .opacity(selected ? 1 : 0.7)
            ZStack {
                if let cover {
                    Image(nsImage: cover).resizable().scaledToFill()
                } else {
                    TypoCover(name: game.name, line: facts, width: width)
                }
            }
            .frame(width: width, height: width * 1.5)
            .saturation(away ? 0.3 : 1)
            .overlay(Color.black.opacity(selected || !dimmed ? 0 : away ? 0.34 : 0.14))
            .overlay(alignment: .bottomTrailing) {
                if let sign = Self.sign(game) {
                    Image(systemName: sign)
                        .font(size: m(24), weight: .semibold, scales: false)
                        .foregroundStyle(Theme.ink, Theme.night.opacity(0.7))
                        .shadow(color: .black.opacity(0.5), radius: m(4))
                        .padding(m(12))
                }
            }
            .overlay(alignment: .bottom) {
                ConsoleLoadLine(game: game, board: updates, metrics: m)
                    .padding(.horizontal, m(14))
                    .padding(.bottom, m(12))
            }
            .overlay(alignment: .topLeading) {
                if running {
                    HStack(spacing: m(8)) {
                        Circle().fill(Theme.runsGreat).frame(width: m(9), height: m(9))
                        Text(L10n.t("Running")).font(size: m.type(17), weight: .bold)
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, m(12))
                    .padding(.vertical, m(6))
                    .coverBadge()
                    .padding(m(10))
                }
            }
            .clipShape(shape)
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: m(18), style: .continuous)
                        .stroke(Theme.sodium, lineWidth: m(4))
                        .padding(-m(6))
                        .opacity(ring)
                        .transition(.opacity)
                }
            }
        }
        .frame(width: width, height: width * 1.5)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CoverCard.spoken(game, running: running, updating: updates.list.loading(game.gameID) != nil))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .task(id: game.id) {
            let art = await ArtworkStore.shared.image(for: game, kind: .cover)
            guard cover != art else { return }
            if cover == nil, !reduceMotion { withAnimation(.easeOut(duration: 0.2)) { cover = art } } else { cover = art }
        }
    }

    /// Not on this Mac: a little drained of its colour, so what can be played stands out.
    static func isAway(_ game: Game) -> Bool {
        switch game.shown.install {
        case .notInstalled, .inStore: return true
        case .installed, .downloading: return false
        }
    }

    /// The sign on a game that isn't here to play: to download, in a store, on a drive that's away, or not for this Mac.
    static func sign(_ game: Game) -> String? {
        switch game.shown.install {
        case .installed, .downloading: return nil
        case .notInstalled where game.shown.onUnpluggedDrive: return "externaldrive.badge.xmark"
        case .notInstalled, .inStore:
            if let block = game.antiCheatBlock {
                return block.geforceNow != nil ? "cloud.fill" : block.otherLauncher != nil ? "arrow.up.forward.app.fill"
                    : block.notYet != nil ? "hourglass" : "shield.slash.fill"
            }
            return game.install == .inStore ? "cart.circle.fill" : "arrow.down.circle.fill"
        }
    }
}

/// The shadow under a cover, one picture for all of them: a live shadow per cover would be drawn anew with every step.
struct ConsoleShadow: View {
    let width: CGFloat
    let metrics: ConsoleMetrics

    var body: some View {
        let reach = metrics(56)
        let size = CGSize(width: width + 2 * reach, height: width * 1.5 + 2 * reach)
        if let picture = GameBackdrop.picture("console.shadow", size: size, scale: 1, draw: { context in
            let cover = CGRect(x: reach, y: reach, width: width, height: width * 1.5)
            context.setShadow(offset: CGSize(width: 0, height: -metrics(16)), blur: metrics(38), color: NSColor.black.withAlphaComponent(0.8).cgColor)
            context.addPath(CGPath(roundedRect: cover, cornerWidth: metrics(14), cornerHeight: metrics(14), transform: nil))
            context.setFillColor(NSColor(Theme.night).cgColor)
            context.fillPath()
        }) {
            Image(decorative: picture, scale: 1)
                .frame(width: size.width, height: size.height)
                .padding(-reach)
                .allowsHitTesting(false)
        }
    }
}

/// The line of light at a cover's foot while the game or its update loads.
struct ConsoleLoadLine: View {
    let game: Game
    @ObservedObject var board: UpdatesBoard
    let metrics: ConsoleMetrics
    static let light = Color(red: 0x5B / 255, green: 0x9B / 255, blue: 1)

    /// How far it is, 0…1; nil: nothing loads.
    static func fraction(_ game: Game, updating percent: Int??) -> Double? {
        if case .downloading(let fraction) = game.shown.install { return min(max(fraction ?? 0, 0), 1) }
        guard let percent else { return nil }
        return Double(percent ?? 0) / 100
    }

    var body: some View {
        if let fraction = Self.fraction(game, updating: board.list.loading(game.gameID).map(\.percent)) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.24))
                    Capsule().fill(Self.light)
                        .frame(width: max(geo.size.height, geo.size.width * fraction))
                        .shadow(color: NightforgeMark.seamColor, radius: metrics(6))
                }
            }
            .frame(height: metrics(5))
        }
    }
}
