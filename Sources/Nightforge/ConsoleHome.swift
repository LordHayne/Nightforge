import SwiftUI

/// Home in console mode: the chosen game's picture over the whole screen, its name, one line about it and the one button;
/// under them the games as a row of covers, the library as its last tile. Left and right change game and picture together,
/// ✕ plays. Version, size and everything else are on the game's page.
struct ConsoleHome: View {
    let metrics: ConsoleMetrics
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var focus = PadFocus.shared

    var body: some View {
        let m = metrics
        GeometryReader { geo in
            // A screen taller than 16:9 (a MacBook's): the page keeps its shape, a little lower.
            let slack = max(0, geo.size.height - m(970)) / 2
            ZStack(alignment: .topLeading) {
                notes
                    .padding(.leading, m.side)
                    .padding(.top, m(10))
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        if let game = model.heroGame {
                            ConsoleHero(game: game, role: model.homeRole(place: model.homePlace), metrics: m)
                                .id(game.id)
                                .transition(.opacity)
                        } else {
                            ConsoleAllGames(metrics: m)
                                .transition(.opacity)
                        }
                    }
                    .frame(height: m(484), alignment: .bottomLeading)
                    .padding(.leading, m.side)
                    .modifier(ConsoleArrival(rise: m(18), delay: 0.35, length: 0.55))
                    row
                        .padding(.top, m(66))
                        .modifier(ConsoleArrival(rise: m(34), delay: 0.4))
                }
                .offset(y: slack)
                .animation(.easeOut(duration: 0.24), value: model.heroGame?.id)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .modifier(SwipeArea(kind: .stage))
    }

    /// What asks for the player beside the games: little room on a disk, and at the library's tile Epic's free game.
    @ViewBuilder private var notes: some View {
        if model.lowSpace != nil {
            LowSpaceNote()
                .environment(\.textScale, metrics.type(20) / 13)
                .fixedSize()
                .padZone(.extra)
        }
    }

    private struct Place: Hashable {
        let place: Int
        let id: String
    }

    private var places: [Place] {
        let count = model.homeRail.count + 1
        return ConsoleSurface.rowPlaces(around: model.homePlace, count: count).map { place in
            Place(place: place, id: model.homeRail.indices.contains(place) ? model.games[model.homeRail[place]].id : "stage.allGames")
        }
    }

    private var row: some View {
        ZStack(alignment: .bottomLeading) {
            ForEach(places, id: \.id) { item in
                tile(item.place, distance: item.place - model.homePlace)
            }
        }
        .frame(height: metrics(294), alignment: .bottomLeading)
        .padding(.leading, metrics.side)
        .modifier(ConsoleMove(value: model.homePlace))
        .modifier(ConsoleGive(far: metrics(16)))
    }

    /// The chosen one's frame stands back while the pad's highlight is in the header: never two bright ones.
    private var ring: Double { focus.focused == nil ? 1 : 0.35 }

    @ViewBuilder private func tile(_ place: Int, distance: Int) -> some View {
        let front = distance == 0
        let width = metrics(196)
        let press = {
            if model.quickMenu != nil {
                // A long click that opened it, let go.
            } else if !front {
                model.selectOnHome(place: place)
            } else if place == model.homeRail.count {
                model.goLibrary()
            } else {
                model.openDetail()
            }
        }
        Group {
            if model.homeRail.indices.contains(place) {
                let index = model.homeRail[place]
                let game = model.games[index]
                ConsoleCover(game: game, width: width, selected: front, ring: ring, running: model.isRunning(game), dimmed: false,
                             facts: TypoCover.line(model.info(for: game)), updates: model.updatesBoard, metrics: metrics)
                    .modifier(CardMenuButton(shown: front) { model.openQuickMenu(at: index) })
                    .modifier(GameCardMenu(game: game))
                    .modifier(LongClick { model.openQuickMenu(at: index) })
            } else {
                ConsoleAllGamesTile(count: model.visibleCount, width: width, selected: front, ring: ring, metrics: metrics)
            }
        }
        .onTapGesture(perform: press)
        .accessibilityAction(.default, press)
        .scaleEffect(front ? 1 : 166 / 196, anchor: .bottomLeading)
        .offset(x: metrics(ConsoleSurface.rowOffset(distance)))
        .opacity(ConsoleSurface.rowOpacity(distance))
        .zIndex(front ? 1 : 0)
        .transition(.opacity)
    }
}

/// The row gives a little at its end and comes back: nothing more that way.
struct ConsoleGive: ViewModifier {
    let far: CGFloat
    @ObservedObject private var edge = ConsoleEdge.shared
    @Environment(\.reduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let way = reduceMotion ? 0 : -CGFloat(edge.way) * far
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: edge.pushes) { row, shift in
            row.offset(x: shift)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(way, duration: 0.09)
                SpringKeyframe(0, duration: 0.4, spring: .smooth(duration: 0.3))
            }
        }
    }
}

/// The covers' own motion: a soft spring without a bounce, only position, size and light. A step on the way takes its speed
/// along, so a held direction runs instead of jerking. Still with "Reduce motion".
struct ConsoleMove<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.reduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : .smooth(duration: 0.34), value: value)
    }
}

/// The chosen game's name, its line and its button; on the game's own page Options and More beside it, and above them what
/// stands in its way or asks for a decision.
struct ConsoleHero: View {
    let game: Game
    let role: LibraryModel.HomeRole
    let metrics: ConsoleMetrics
    var onPage = false
    @EnvironmentObject private var model: LibraryModel
    @State private var logo: NSImage?
    @State private var looked = false

    var body: some View {
        let m = metrics
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let logo {
                    Image(nsImage: logo)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: m(640), maxHeight: m(190), alignment: .bottomLeading)
                        .shadow(color: .black.opacity(0.55), radius: m(22), y: m(8))
                } else if looked {
                    Text(game.name)
                        .displayFont(m.type(68))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: m(820), maxHeight: m(190), alignment: .bottomLeading)
                        .shadow(color: .black.opacity(0.5), radius: m(18), y: m(6))
                }
            }
            .frame(height: m(190), alignment: .bottomLeading)
            .accessibilityLabel(game.name)
            if !onPage || game.antiCheatBlock == nil {  // said in full right below there
                ConsoleStatus(game: game, role: role, metrics: m)
                    .frame(maxWidth: m(900), alignment: .leading)
                    .padding(.top, m(16))
            }
            if onPage, GameDetail.asks(game, model) {
                GameDetail(game: game, compact: false, part: .asks)
                    .environment(\.textScale, m.type(20) / 13)
                    .padding(.top, m(26))
            }
            HStack(spacing: m(26)) {
                if onPage {
                    PlayButton.of(game, model: model, console: m)
                        .padFocus("play", cornerRadius: m(38), preferred: true, activate: { model.primaryAction() })
                        .tourPlaySpot()
                    if game.install != .inStore {
                        ConsoleSideButton(title: L10n.t("Options"), id: "detail.options", metrics: m) { model.showingOptions = true }
                        ConsoleSideButton(title: L10n.t("More"), id: "detail.more", metrics: m) {
                            guard let index = model.games.firstIndex(where: { $0.holds(game.id) }) else { return }
                            model.openQuickMenu(at: index, byPad: PadFocus.shared.focused == "detail.more")
                        }
                        .anchorPreference(key: GameMenuAnchor.self, value: .bounds) { model.quickMenu.map(game.holds) == true ? $0 : nil }
                    }
                } else {
                    PlayButton.of(game, model: model, console: m)
                        .tourPlaySpot()
                }
                PlayerUpdateNote(game: game, updater: model.playerUpdates)
                    .environment(\.textScale, m.type(22) / 13)
            }
            .padding(.top, m(26))
        }
        .task(id: game.id) {
            logo = await ArtworkStore.shared.image(for: game, kind: .logo)
            looked = true
        }
    }
}

/// The one line under the name (ConsoleSurface.Line): what is so right now, else what the game is to the player.
struct ConsoleStatus: View {
    let game: Game
    let role: LibraryModel.HomeRole
    let metrics: ConsoleMetrics
    @EnvironmentObject private var model: LibraryModel

    var body: some View {
        let words = words(ConsoleSurface.line(holds))
        (Text(words.lead).foregroundStyle(Theme.ink) + Text(words.rest.map { (words.lead.isEmpty ? "" : "  ·  ") + $0 } ?? "").foregroundStyle(Theme.mutedColor))
            .font(size: metrics.type(28), weight: .semibold)
            .lineLimit(2)
            .shadow(color: .black.opacity(0.5), radius: metrics(8))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.updatesFrequently)
    }

    private func holds(_ line: ConsoleSurface.Line) -> Bool {
        switch line {
        case .starting: return model.launchingID == game.id && model.launchHint != nil
        case .running: return model.isRunning(game)
        case .unplugged: return game.onUnpluggedDrive && game.missingDrive != nil
        case .noSpace: return game.downloadNeedsSpace != nil
        case .lowPower: return model.lowPowerMode
        case .charger: return model.chargerWarning != nil
        case .hot: return model.thermalHot
        case .battery: return model.power.onBattery && Prefs.saveBattery && game.isInstalled
        case .standing: return true
        }
    }

    private func words(_ line: ConsoleSurface.Line) -> (lead: String, rest: String?) {
        switch line {
        case .starting: return ("", model.launchHint)
        case .running: return (L10n.t("Running"), nil)
        case .unplugged: return (L10n.t("On %@", game.missingDrive ?? ""), game.sizeOnDisk > 0 ? Format.bytes(game.sizeOnDisk) : nil)
        case .noSpace:
            return ("", L10n.t("Not enough space: Steam needs %@ to download this game, %@ is free. Make some room, then continue.",
                               Format.bytes(game.downloadNeedsSpace ?? 0),
                               Format.room(LibraryModel.freeSpace(at: SpaceCheck.existingFolder(for: game.installDir)))))
        case .lowPower: return ("", L10n.t("Low Power Mode is on – games run much slower with it."))
        case .charger: return ("", model.chargerWarning.map(ChargerPill.note))
        case .hot: return ("", L10n.t("Your Mac is very warm right now. Games run slower then."))
        case .battery: return ("", L10n.t("On battery: games are capped at 30 FPS to last longer."))
        case .standing: return Self.standing(game, role: role)
        }
    }

    /// "Continue playing · 4 minutes ago · 57 min."
    static func standing(_ game: Game, role: LibraryModel.HomeRole) -> (lead: String, rest: String?) {
        if game.install == .inStore { return (game.storePrice ?? game.provider.label, game.metascore.map { "Metascore \($0)" }) }
        if game.isVROnly { return ("", L10n.t("VR game. Nightforge can't use a headset yet.")) }
        if let block = game.antiCheatBlock { return ("", CoverCard.blockHelp(block)) }
        let played = [game.lastPlayed.map(Format.relative), game.playtimeMinutes.flatMap { $0 > 0 ? Format.playtime($0) : nil }].compactMap { $0 }
        let size = game.isInstalled ? game.sizeOnDisk : game.downloadSize ?? game.sizeOnDisk
        let rest = !played.isEmpty ? played.joined(separator: "  ·  ") : size > 0 ? Format.bytes(size) : nil
        switch role {
        case .recommended: return (L10n.t("Recommended to start"), rest)
        case .upNext: return (L10n.t("Up next"), rest)
        case .starter: return (L10n.t("To start with"), rest)
        case .played, .next:
            return (HomeRail.continues(game) ? L10n.t("Continue playing") : game.isInstalled ? L10n.t("Installed") : L10n.t("In your library"), rest)
        }
    }
}

/// The row's last tile chosen: the whole library, and beside its button the week's free game on Epic.
private struct ConsoleAllGames: View {
    let metrics: ConsoleMetrics
    @EnvironmentObject private var model: LibraryModel

    var body: some View {
        let m = metrics
        HStack(alignment: .bottom, spacing: m(80)) {
            VStack(alignment: .leading, spacing: 0) {
                Text(model.visibleCount == 1 ? L10n.t("Your game") : L10n.t("All %ld games", model.visibleCount))
                    .displayFont(m.type(68))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Button { model.goLibrary() } label: {
                    ConsoleButtonLabel(title: L10n.t("Open Library"), symbol: "square.grid.2x2.fill",
                                       key: model.controllerConnected ? model.padSymbols.confirm : nil, metrics: m)
                }
                .buttonStyle(GlassButtonStyle(glass: .tinted(Theme.sodium, glows: true), shape: Capsule()))
                .padding(.top, m(30))
            }
            .fixedSize()
            // Epic's free game of the week: up from the row leads to it (PadRules.consoleHome).
            EpicFreeCard(window: CGSize(width: 1920, height: 1080), forceSecond: false)
                .environment(\.textScale, m.type(20) / 13)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: m(620), alignment: .leading)
        }
    }
}

/// What stands in the big button: the pad's key (or a symbol) and the word.
struct ConsoleButtonLabel: View {
    let title: String
    let symbol: String
    var key: String?
    let metrics: ConsoleMetrics

    var body: some View {
        HStack(spacing: metrics(16)) {
            if let key {
                PadGlyph(key, size: metrics(34))
            } else {
                Image(systemName: symbol).font(size: metrics(26), weight: .bold, scales: false)
            }
            Text(title)
                .displayFont(metrics.type(30))
                .monospacedDigit()
                .lineLimit(1)
        }
        .foregroundStyle(Theme.night)
        .padding(.leading, metrics(28))
        .padding(.trailing, metrics(40))
        .frame(height: metrics(76))
    }
}

/// The library as the row's last tile.
private struct ConsoleAllGamesTile: View {
    let count: Int
    let width: CGFloat
    let selected: Bool
    let ring: Double
    let metrics: ConsoleMetrics

    var body: some View {
        let m = metrics
        let shape = RoundedRectangle(cornerRadius: m(14), style: .continuous)
        VStack(spacing: m(18)) {
            Image(systemName: "square.grid.2x2.fill")
                .font(size: m(46), weight: .semibold, scales: false)
                .foregroundStyle(Theme.ink.opacity(0.9))
            Text(L10n.t("All games"))
                .font(size: m.type(22), weight: .bold)
                .foregroundStyle(Theme.ink)
            Text("\(count)")
                .font(size: m.type(20), weight: .semibold).monospacedDigit()
                .foregroundStyle(Theme.muted)
        }
        .frame(width: width, height: width * 1.5)
        .background(TypoCover.top.opacity(0.82), in: shape)
        .overlay(shape.strokeBorder(.white.opacity(0.16)))
        .overlay {
            if selected {
                RoundedRectangle(cornerRadius: m(18), style: .continuous)
                    .stroke(Theme.sodium, lineWidth: m(4))
                    .padding(-m(6))
                    .opacity(ring)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
