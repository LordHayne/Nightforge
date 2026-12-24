import SwiftUI

/// The library in console mode: shelves side by side at the top (L2 and R2), under them seven large covers in a row. Only
/// the chosen one says its name. Store, order, filters and the search stay out of sight until the pad's highlight goes up to
/// them, the mouse is in use, or a search runs.
struct ConsoleLibrary: View {
    let metrics: ConsoleMetrics
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var focus = PadFocus.shared
    @Environment(\.reduceMotion) private var reduceMotion

    var body: some View {
        let m = metrics
        VStack(alignment: .leading, spacing: 0) {
            shelfLine
                .padding(.horizontal, m.side)
                .padding(.top, m(26))
            if !model.showingHidden, model.searchText.isEmpty {
                VStack(alignment: .leading, spacing: m(8)) {
                    StoreSyncBanner(store: model.epic, connect: model.connectEpic)
                    StoreSyncBanner(store: model.gog, connect: model.connectGOG)
                }
                .environment(\.textScale, m.type(20) / 13)
                .padding(.horizontal, m.side)
            }
            if model.games.isEmpty {
                empty
                    .padding(.horizontal, m.side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            } else {
                covers
            }
        }
        .modifier(ConsoleArrival(rise: m(24), delay: 0.35, length: 0.55))
    }

    // MARK: The shelves

    /// How wide the shelves' names and the chips are here: the search takes what is left.
    @State private var shelvesWide: CGFloat = 0
    @State private var chipsWide: CGFloat = 0

    private var searching: Bool { !model.searchText.isEmpty || model.padKeyboard != nil }

    private var shelfLine: some View {
        let m = metrics
        let highlighted = focus.focused.map { $0.hasPrefix("library.") || $0.hasPrefix("console.shelf") } == true
        let tools = ConsoleSurface.toolsShow(controller: model.controllerConnected, highlightThere: highlighted,
                                             inUse: model.libraryMenu != nil || searching || model.showingHidden || model.filters.narrowsShelf)
        let scale = max(1, m.type(19) / 13)
        let search = ConsoleSurface.searchWidth(page: m.size.width - 2 * m.side, shelves: shelvesWide, chips: chipsWide, gap: m(40), wanted: 300 * scale)
        return HStack(spacing: 0) {
            HStack(spacing: m(40)) {
                if model.showingHidden || searching {
                    HStack(alignment: .firstTextBaseline, spacing: m(14)) {
                        Text(model.showingHidden ? L10n.t("Hidden games") : L10n.t("Search")).displayFont(m.type(34))
                        Text("\(model.games.filter(\.counted).count)")
                            .font(size: m.type(24), weight: .semibold).monospacedDigit().foregroundStyle(Theme.muted)
                    }
                    .foregroundStyle(Theme.ink)
                } else {
                    let shelves = model.consoleShelves
                    if model.controllerConnected, shelves.count > 1 { shoulder("L2") }
                    ForEach(shelves, id: \.self) { shelf($0) }
                    if model.controllerConnected, shelves.count > 1 { shoulder("R2") }
                }
            }
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { shelvesWide = $0 }
            Spacer(minLength: 0)
            HStack(spacing: m(14)) {
                HStack(spacing: m(14)) {
                    if !searching, !model.showingHidden { LibraryChips() }
                    if model.showingHidden {
                        FilterToggle(title: L10n.t("Hidden"), symbol: "eye.slash", count: model.hiddenCount, on: true, id: "library.hidden",
                                     help: L10n.t("Games you hid from your library")) { model.toggleShowingHidden() }
                    }
                }
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { chipsWide = $0 }
                // Without room for it △ (or ⌘F) still searches: the words go, and the field comes in their place.
                if let search { LibrarySearchField().frame(width: search) }
            }
            .environment(\.textScale, scale)
            .opacity(tools ? 1 : 0)
            .allowsHitTesting(tools)
            .animation(.easeOut(duration: 0.18), value: tools)
        }
        .frame(width: m.size.width - 2 * m.side, height: m(56), alignment: .leading)
    }

    private func shoulder(_ name: String) -> some View {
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

    private func shelf(_ shelf: ConsoleShelf) -> some View {
        let on = model.consoleShelf == shelf
        return Button { model.showShelf(shelf) } label: {
            HStack(alignment: .firstTextBaseline, spacing: metrics(12)) {
                Text(shelf.title).displayFont(metrics.type(34))
                    .foregroundStyle(on ? Theme.ink : Theme.muted.opacity(0.75))
                if on {
                    Text("\(model.shelfCount(model.filters))")
                        .font(size: metrics.type(24), weight: .semibold).monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }
            }
            .fixedSize()
            .modifier(ConsoleRingRoom(metrics: metrics))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        // Up from the covers comes to the shelf they stand on, not to the first one.
        .padFocus("console.shelf.\(shelf)", cornerRadius: metrics(16), preferred: on, activate: { model.showShelf(shelf) })
        .padding(.horizontal, -metrics(ConsoleRingRoom.side))
        .padding(.vertical, -metrics(ConsoleRingRoom.above))
        .animation(.easeOut(duration: 0.18), value: on)
    }

    // MARK: The covers

    /// Room over a row at rest: from the list's upper edge to the covers.
    private var above: CGFloat { metrics(42) }

    private var covers: some View {
        let m = metrics
        let sections = model.librarySections
        let titled = sections.count > 1
        let rows = model.gridLayout.rows
        let titles = titled ? Self.titles(sections, rows: rows) : [:]
        return GeometryReader { geo in
            let keyboardRoom = model.padKeyboard == nil || model.searchBarTarget == .zero ? 0
                : PadKeyboardGeometry.gridRoom(gridBottom: geo.frame(in: .named(PadSearchBar.space)).maxY, barTop: model.searchBarTarget.minY)
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { place, row in
                            VStack(alignment: .leading, spacing: 0) {
                                if let title = titles[place] {
                                    Text(title)
                                        .displayFont(m.type(26))
                                        .foregroundStyle(Theme.muted)
                                        .padding(.top, place == 0 ? 0 : m(20))
                                        .padding(.bottom, m(24))
                                }
                                HStack(alignment: .top, spacing: m(44)) {
                                    ForEach(Array(row.enumerated()), id: \.element) { column, index in
                                        if model.games.indices.contains(index) { card(index, column: column) }
                                    }
                                }
                                .frame(height: m(412), alignment: .top)
                            }
                            .padding(.leading, m.side)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .zIndex(row.contains(model.selectedIndex) ? 1 : 0)
                            .id(place)
                        }
                        EpicSearchLink()
                            .padReachable(false)
                            .environment(\.textScale, m.type(20) / 13)
                            .padding(.leading, m.side)
                    }
                    .padding(.top, above)
                    .padding(.bottom, m.foot)
                }
                .safeAreaPadding(.bottom, keyboardRoom)
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: m(20))
                        Rectangle()
                    }
                }
                .onAppear { show(proxy, rows: rows, list: geo.size.height, animated: false) }
                .onChange(of: model.selectedIndex) { _, _ in show(proxy, rows: model.gridLayout.rows, list: geo.size.height, animated: true) }
                .onChange(of: model.consoleShelf) { _, _ in show(proxy, rows: model.gridLayout.rows, list: geo.size.height, animated: false) }
                .onChange(of: keyboardRoom) { _, _ in show(proxy, rows: model.gridLayout.rows, list: geo.size.height, animated: true) }
            }
        }
    }

    /// The chosen row comes to stand where the first one does, under the shelves; the next ones follow below.
    private func show(_ proxy: ScrollViewProxy, rows: [[Int]], list: CGFloat, animated: Bool) {
        guard let place = rows.firstIndex(where: { $0.contains(model.selectedIndex) }) else { return }
        let anchor = UnitPoint(x: 0, y: ConsoleSurface.anchor(top: above, row: metrics(412), list: list))
        if animated, !reduceMotion {
            withAnimation(.timingCurve(0.2, 0.9, 0.25, 1, duration: 0.34)) { proxy.scrollTo(place, anchor: anchor) }
        } else {
            proxy.scrollTo(place, anchor: anchor)
        }
    }

    /// Where each group starts, by row: only where there is more than one (a search with hits in the stores).
    static func titles(_ sections: [LibrarySection], rows: [[Int]]) -> [Int: String] {
        var titles: [Int: String] = [:]
        for section in sections {
            if let first = section.items.first, let row = rows.firstIndex(where: { $0.first == first }) { titles[row] = section.title }
        }
        return titles
    }

    private func card(_ index: Int, column: Int) -> some View {
        let m = metrics
        let game = model.games[index]
        let selected = index == model.selectedIndex
        let left = ConsoleSurface.nameRunsLeft(column: column)
        let width = m(208)
        return ConsoleCover(game: game, width: width, selected: selected, ring: focus.focused == nil ? 1 : 0.35, running: model.isRunning(game),
                            facts: TypoCover.line(model.info(for: game)), updates: model.updatesBoard, metrics: m)
            .modifier(CardMenuButton { model.openQuickMenu(at: index) })
            .scaleEffect(selected && !reduceMotion ? 228 / 208 : 1)
            .modifier(ConsoleMove(value: selected))
            .overlay(alignment: left ? .topTrailing : .topLeading) {
                if selected {
                    Text(game.name)
                        .font(size: m.type(25), weight: .bold)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .fixedSize()
                        .offset(x: left ? m(8) : -m(8), y: width * 1.5 + m(31))
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
            .animation(.easeOut(duration: 0.16), value: selected)
            .modifier(GameCardMenu(game: game))
            .onTapGesture {
                guard model.quickMenu == nil else { return }  // a long click that opened it, let go
                if selected { model.openDetail() } else { model.selectedIndex = index }
            }
            .modifier(LongClick { model.openQuickMenu(at: index) })
            .zIndex(selected ? 1 : 0)
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: metrics(20)) {
            if model.isScanning {
                EmptyView()
            } else if searching {
                NoResults().environment(\.textScale, metrics.type(22) / 13)
            } else {
                Text(L10n.t("No games match these filters")).displayFont(metrics.type(40)).foregroundStyle(Theme.ink)
                Button(L10n.t("Clear Filters")) { model.filters = model.filters.cleared }
                    .buttonStyle(GlassTextButtonStyle())
                    .environment(\.textScale, metrics.type(22) / 13)
                    .padFocus("noResults.clearFilters", activate: { model.filters = model.filters.cleared })
            }
        }
    }
}

extension ConsoleShelf {
    var title: String {
        switch self {
        case .installed: return L10n.t("Installed")
        case .all: return L10n.t("All games")
        case .later: return L10n.t("Play Later")
        }
    }
}

extension LibraryModel {
    /// Console mode's own pages show (ConsoleSurface.shows).
    var consoleSurface: Bool { ConsoleSurface.shows(consoleMode: consoleMode, firstStart: showsFirstStart, empty: allGames.isEmpty) }

    /// The shelf the library stands on: nothing but its filters, seen from the couch.
    var consoleShelf: ConsoleShelf { filters.shelf }

    /// The shelves there are: those with games (of the store chosen, if one is).
    var consoleShelves: [ConsoleShelf] {
        ConsoleShelf.offered(installed: shelfCount(LibraryFilters(store: filters.store, on: [.onMac])), later: laterCount)
    }

    func showShelf(_ shelf: ConsoleShelf) {
        shelvedByConsole = true
        filters = filters.standing(on: shelf)
    }

    /// The shelf the library stands on has emptied (its last game uninstalled, or a store chosen that has none on it): every
    /// game instead. Without it no shelf would be the chosen one, and L2 and R2 had nothing to go from. True: it changed.
    func leaveEmptyShelf() -> Bool {
        guard consoleSurface, searchText.isEmpty, !showingHidden else { return false }
        let shelf = ConsoleShelf.shown(consoleShelf, offered: consoleShelves)
        guard shelf != consoleShelf else { return false }
        showShelf(shelf)
        return true
    }

    /// L2 and R2: the shelf beside this one. False at either end, and while a search or the hidden games show.
    @discardableResult
    func stepShelf(_ delta: Int) -> Bool {
        guard searchText.isEmpty, !showingHidden,
              let next = ConsoleShelf.step(delta, from: consoleShelf, offered: consoleShelves) else { return false }
        showShelf(next)
        return true
    }

    /// The library opens on what can be played now – unless the chosen game isn't among it, or the player's filters stand.
    func shelveForConsole() {
        guard consoleSurface, !shelvedByConsole, !filters.narrows else { return }
        let chosen = route == .library ? selected : nil
        if let chosen, !LibraryFilters(on: [.onMac]).admits(chosen, level: { _ in .great }) { return }
        if ConsoleShelf.offered(installed: shelfCount(LibraryFilters(on: [.onMac])), later: 0).contains(.installed) { showShelf(.installed) }
    }

    /// Back at the desk: the shelf isn't a filter the player set there.
    func unshelve() {
        guard shelvedByConsole else { return }
        shelvedByConsole = false
        filters = filters.standing(on: .all)
    }
}
