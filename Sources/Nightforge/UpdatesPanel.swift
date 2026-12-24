import Combine
import SwiftUI

/// The updates' ring and list on the real library.
extension LibraryModel {
    /// From here on the list follows the player's updates and the background's; the library's scans bring the rest.
    func followUpdates() {
        updatesFollowed = Publishers.Merge3(playerUpdates.$updates.map { _ in () }, backgroundUpdates.$updating.map { _ in () },
                                            backgroundUpdates.$percent.map { _ in () })
            .receive(on: DispatchQueue.main)  // they say so before the new value is in
            .sink { [weak self] in self?.refreshUpdates() }
    }

    func refreshUpdates() {
        let games = allGames.filter(\.isInstalled).map { game in
            UpdatesRules.Known(id: game.gameID, name: game.name, update: game.pendingUpdate, whole: game.updateSize,
                               quiet: game.antiCheatBlock != nil || game.isVROnly || hiddenGames.contains(game.gameID))
        }
        var loads = updatesBoard.steam
        if let updating = backgroundUpdates.updating { loads[updating.id] = .some(backgroundUpdates.percent) }
        updatesBoard.show(UpdatesRules.list(games, player: playerUpdates.updates, loads: loads, before: updatesBoard.list))
        if updatesBoard.list.open == 0, showingUpdates { showingUpdates = false }  // it goes with its ring
    }

    /// Looks for as long as Nightforge is open.
    func watchSteamLoads() {
        Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await lookAtSteamLoads()
                let pause = UpdatesRules.pause(loading: !updatesBoard.list.loading.isEmpty, gameOn: gameOnScreen,
                                               nobodyThere: IdleRest.nobodyThere(idle: InputRouter.secondsSinceUse))
                try? await Task.sleep(for: .seconds(pause))
            }
        }
    }

    /// Only the manifests of Steam's games with an update open, a few small files; the player's own are looked at by their
    /// update (PlayerUpdater). Whether Steam runs is asked only when one of them says it loads.
    func lookAtSteamLoads(now: Date = Date()) async {
        let games = allGames.filter { $0.provider == .steam && $0.isInstalled && $0.pendingUpdate != nil && playerUpdates.update(of: $0.gameID) == nil }
        guard !games.isEmpty else {
            (updatesBoard.steam, updatesBoard.steamLoads, updatesBoard.through) = ([:], SteamLoads(), [])
            return
        }
        let seen = await Engine.offMain { () -> (states: [GameID: UpdateState], windows: Bool) in
            let states = Dictionary(games.compactMap { game in LibraryScanner.updateState(of: game).map { (game.gameID, Self.macProgress(game, $0)) } },
                                    uniquingKeysWith: { first, _ in first })
            return (states, states.values.contains(where: \.isRunning) && Engine.isSteamRunning)
        }
        let mac = Set(games.filter { $0.platform == .mac }.map(\.gameID))
        updatesBoard.steam = updatesBoard.steamLoads.look(seen.states, running: { mac.contains($0) ? MacSteam.isRunning : seen.windows }, now: now)
        // Steam is through with one: the library looks again, and the button says "Play".
        let over = Set(seen.states.filter { !$0.value.isPending && !$0.value.isRunning }.keys)
        if !over.isSubset(of: updatesBoard.through) { reload(quiet: true) }
        updatesBoard.through = over
        refreshUpdates()
    }

    /// Steam for Mac writes how far it is only when it pauses or ends: by the manifest alone its update stood still, and after
    /// five minutes the list said it waits (SteamLoads.stall). What it has received says it, as for its downloads.
    nonisolated static func macProgress(_ game: Game, _ state: UpdateState,
                                        fraction: (Int) -> Double? = { MacSteamProgress.fraction(appID: $0) }) -> UpdateState {
        guard game.platform == .mac, state.isRunning, state.toDownload > 0, let done = fraction(game.appID) else { return state }
        var state = state
        (state.toStage, state.staged) = (state.toDownload, done * state.toDownload)
        return state
    }

    /// The ring: a click, or A with the pad, whose highlight then goes into the list.
    func toggleUpdates(byPad: Bool = false) {
        guard !showingUpdates else { return closeUpdates() }
        showingUpdates = true
        if byPad, let first = (updatesBoard.list.loading + updatesBoard.list.waiting).first { PadFocus.shared.focus(UpdatesPanel.rowID(first.id)) }
    }

    /// B or the ring again: the list closes, and the pad's highlight goes back to the ring.
    func closeUpdates() {
        showingUpdates = false
        if PadFocus.shared.focused != nil, updatesBoard.list.open > 0 { PadFocus.shared.focus(UpdatesButton.id) }
    }

    /// The downloads or the updates under the top bar: one of them at a time.
    var topPanelOpen: Bool { showingDownloads || showingUpdates }

    func closeTopPanel() { showingUpdates ? closeUpdates() : closeDownloads() }

    /// A row of the list: the game's page, where its button brings a waiting update forward.
    func openUpdate(_ id: GameID) {
        showingUpdates = false
        guard let game = allGames.first(where: { $0.gameID == id }) else { return }
        if route.isDetail {
            if selected?.holds(game.id) == true { return }
            route.level == .library ? goLibrary() : goHome()
        } else if route == .launchers {
            goHome()
        }
        if reveal(game) { openDetail() }
    }
}

/// The ring in the top bar: how far the updates that load have got, and how many are open, loading and waiting. Nothing
/// open, nothing there.
struct UpdatesButton: View {
    static let id = "top.updates"
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject var board: UpdatesBoard
    @Environment(\.barScale) private var bar

    var body: some View {
        let list = board.list
        let open = model.showingUpdates
        if list.open > 0 {
            let spoken = L10n.t("Updates – loading: %ld, waiting: %ld", list.loading.count, list.waiting.count)
            Button { model.toggleUpdates() } label: {
                HStack(spacing: 7) {
                    UpdateRing(fraction: list.fraction, arrow: true, onSodium: open)
                    Text("\(list.open)")
                        .font(size: 13, weight: .semibold).monospacedDigit()
                        .foregroundStyle(open ? Theme.night : Theme.ink)
                        .lineLimit(1)
                        .fixedSize()
                }
                .padding(.leading, 8)
                .padding(.trailing, 13)
                .frame(height: 38 * bar)
            }
            // Lit while its list is open, as the launchers' pill.
            .buttonStyle(GlassButtonStyle(glass: open ? .tinted(Theme.sodium) : .regular, shape: Capsule()))
            .padFocus(Self.id, cornerRadius: 19 * bar, activate: { model.toggleUpdates(byPad: true) })
            .help(spoken)
            .accessibilityLabel(spoken)
        }
    }
}

/// Sodium on a faint circle. It stands still between two whole percent.
private struct UpdateRing: View {
    let fraction: Double
    var arrow = false
    /// On its button while that is lit.
    var onSodium = false
    @Environment(\.barScale) private var bar

    var body: some View {
        ZStack {
            Circle().stroke(onSodium ? Theme.night.opacity(0.25) : Color.white.opacity(0.2), lineWidth: 2.5)
            if fraction > 0 {
                Circle()
                    .trim(from: 0, to: min(fraction, 1))
                    .stroke(onSodium ? Theme.night : Theme.sodium, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            if arrow {
                Image(systemName: "arrow.down")
                    .font(size: TextLevels.barSymbol(9.5, bar: bar), weight: .bold, scales: false)
                    .foregroundStyle(onSodium ? Theme.night : Theme.ink)
            }
        }
        .padding(1.25)
        .frame(width: TextLevels.barSymbol(22, bar: bar), height: TextLevels.barSymbol(22, bar: bar))
        .accessibilityHidden(true)
    }
}

/// The list under the ring: what loads, what waits and what came in since. A row leads to its game's page.
struct UpdatesPanel: View {
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject var board: UpdatesBoard

    static func rowID(_ id: GameID) -> String { "updates.\(id.key)" }

    var body: some View {
        let list = board.list
        VStack(alignment: .leading, spacing: 12) {
            // Beside each other, or the note below the title where the text is large.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    title
                    Spacer(minLength: 0)
                    if list.steamQueues { note.fixedSize() }
                }
                VStack(alignment: .leading, spacing: 4) {
                    title
                    if list.steamQueues { note }
                }
            }
            DialogScroll(spacing: 4) {
                ForEach(list.loading) { row($0, .loading) }
                if !list.waiting.isEmpty {
                    heading(L10n.t("Waiting"))
                    ForEach(list.waiting) { row($0, .waiting) }
                }
                if !list.done.isEmpty {
                    heading(L10n.t("Done"))
                    ForEach(list.done) { row($0, .done) }
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(16)
        .scaledWidth(380)
        // Never past the window: many of them scroll.
        .frame(maxHeight: Self.maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background(GlassBackground(glass: .thick, shape: RoundedRectangle(cornerRadius: 24, style: .continuous)))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.t("Updates"))
    }

    /// From under the top bar to above the hint bar.
    private static var maxHeight: CGFloat { max(200, DialogRoom.height - Theme.margins.top - Theme.margins.bottom - 80) }

    private var title: some View {
        Text(L10n.t("Updates"))
            .displayFont(16)
            .accessibilityAddTraits(.isHeader)
    }

    private var note: some View {
        Text(L10n.t("Steam loads one after the other"))
            .font(size: 12)
            .foregroundStyle(Theme.muted)
    }

    private func heading(_ text: String) -> some View {
        SectionTitle(text).padding(.top, 8).padding(.horizontal, 8)
    }

    private enum Kind { case loading, waiting, done }

    private func row(_ row: UpdatesList.Row, _ kind: Kind) -> some View {
        HStack(spacing: 8) {
            Button { model.openUpdate(row.id) } label: {
                HStack(spacing: 10) {
                    mark(row, kind)
                        .frame(width: 22, height: 22)
                    // The name wraps rather than lose its end.
                    Text(row.name)
                        .font(size: 13.5, weight: kind == .loading ? .semibold : .regular)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let state = Self.state(row, waiting: kind == .waiting) {
                        Text(state)
                            .font(size: 12).monospacedDigit()
                            .foregroundStyle(Theme.muted)
                            .fixedSize()
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if row.canCancel, kind != .done {
                Button(L10n.t("Cancel")) { cancel(row) }
                    .buttonStyle(GlassTextButtonStyle(small: true))
                    .fixedSize()
                    .accessibilityLabel([L10n.t("Cancel"), row.name].joined(separator: ", "))
                    .padFocus("\(Self.rowID(row.id)).cancel", cornerRadius: 15, activate: { cancel(row) })
            }
        }
        // The whole row, "Cancel" too: as wide as the others, or the pad's way down would go past it. "Cancel" is to its right.
        .padFocus(Self.rowID(row.id), cornerRadius: 12, activate: { model.openUpdate(row.id) })
    }

    @ViewBuilder private func mark(_ row: UpdatesList.Row, _ kind: Kind) -> some View {
        switch kind {
        case .loading:
            UpdateRing(fraction: Double(row.percent ?? 0) / 100)
        case .waiting:
            Circle().strokeBorder(Theme.muted, lineWidth: 1.5).frame(width: 12, height: 12).accessibilityHidden(true)
        case .done:
            Image(systemName: "checkmark").font(size: 12, weight: .bold, scales: false).accessibilityHidden(true)
        }
    }

    private func cancel(_ row: UpdatesList.Row) {
        // The button goes with the player's update; the highlight stays on the game's row.
        if PadFocus.shared.focused != nil { PadFocus.shared.focus(Self.rowID(row.id)) }
        Task { await model.playerUpdates.callOff(row.id) }
    }

    /// "4.56 GB · 38 %", as much as is known.
    static func state(_ row: UpdatesList.Row, waiting: Bool) -> String? {
        if waiting { return L10n.t("waiting") }
        let parts = [row.size > 0 ? Format.bytes(row.size) : nil, row.percent.map(Format.percent)].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// A card with an update open: the bar at its foot while it loads, as for a download, else the sign that one waits.
struct UpdateBadge: View {
    let id: GameID
    @ObservedObject var board: UpdatesBoard

    var body: some View {
        if let row = board.list.loading(id) {
            CoverBar(fraction: Double(row.percent ?? 0) / 100)
        } else {
            HStack {
                Spacer()
                Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                    .font(size: 20, weight: .semibold, scales: false)
                    .foregroundStyle(Theme.ink, Theme.night.opacity(0.7))
                    .padding(8)
                    .help(L10n.t("An update is waiting"))
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}

/// Only that bar, for Home's front cover.
struct UpdateCoverBar: View {
    let id: GameID
    @ObservedObject var board: UpdatesBoard

    var body: some View {
        if let row = board.list.loading(id) { CoverBar(fraction: Double(row.percent ?? 0) / 100, height: 8) }
    }
}

/// The thin bar at a cover's foot: a download, or an update that loads.
struct CoverBar: View {
    let fraction: Double
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().fill(Theme.night.opacity(0.75))
                Rectangle().fill(Theme.sodium).frame(width: geo.size.width * fraction)
            }
        }
        .frame(height: height)
    }
}
