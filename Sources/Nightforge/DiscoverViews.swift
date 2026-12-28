import SwiftUI

/// The "Discover" tab, at the desk and in console mode alike: "Today" (up to five panels, the chosen one wide), under it the
/// ways to the full shelves, and a game's page. What is there and what's chosen is `DiscoverTab`'s; which key does what, the
/// InputRouter's. Nothing is bought here: every price leads to the store's own page in the browser.
struct DiscoverPages: View {
    let metrics: ConsoleMetrics
    let console: Bool
    @ObservedObject var tab: DiscoverTab
    @EnvironmentObject private var model: LibraryModel

    var body: some View {
        // The strips the desk has of its own (its bar, the hints) are outside of this page; console mode's hints lie over it.
        let measures = DiscoverMeasures(metrics: metrics, console: console)
        ZStack(alignment: .topLeading) {
            if case .shelf(let row) = model.route {
                DiscoverShelf(row: row, measures: measures, tab: tab)
                    .transition(.opacity)
            } else {
                DiscoverStage(open: opened, measures: measures, tab: tab)
                    .transition(.opacity)
            }
        }
        .padding(.top, console ? 0 : 18)  // below the desk's bar, as in the library
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(ConsoleText())  // the sizes have the player's text size in them already
    }

    private var opened: DiscoverCard? {
        guard case .storeGame(let id, let row) = model.route else { return nil }
        return tab.card(id, from: row)
    }
}

/// The drawing's measures on this page, and the margins around it.
struct DiscoverMeasures: Equatable {
    let metrics: ConsoleMetrics
    let console: Bool

    func callAsFunction(_ value: CGFloat) -> CGFloat { metrics(value) }
    func type(_ value: CGFloat) -> CGFloat { metrics.type(value) }

    @MainActor var side: CGFloat { console ? metrics.side : Theme.gutter }
    /// Under the words at the foot.
    var foot: CGFloat { console ? metrics(142) : metrics(20) }

    /// The chosen panel takes what the narrow ones leave.
    static func panels(_ count: Int, across: CGFloat, narrow: CGFloat, gap: CGFloat) -> (narrow: CGFloat, wide: CGFloat) {
        guard count > 1 else { return (across, across) }
        let slim = min(narrow, (across - CGFloat(count - 1) * gap) / CGFloat(count))
        return (slim, across - CGFloat(count - 1) * (slim + gap))
    }

    /// Covers in a row of a shelf: seven on the television, at the desk as many as stay large enough, never fewer than three.
    static func covers(across: CGFloat, console: Bool, gap: CGFloat) -> Int {
        console ? ConsoleSurface.columns : max(3, Int((across + gap) / (148 + gap)))
    }
}

// MARK: - Today, and a game's page

/// Up to five panels side by side. The chosen one is wide; opened, it is the game's page, the others beside it only slats.
private struct DiscoverStage: View {
    /// The game whose page shows; nil on "Today".
    let open: DiscoverCard?
    let measures: DiscoverMeasures
    @ObservedObject var tab: DiscoverTab
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var focus = PadFocus.shared
    @Environment(\.reduceMotion) private var reduceMotion

    private struct Panel: Identifiable {
        let id: String
        var pick: DiscoverToday.Pick?
        var card: DiscoverCard?
    }

    /// Today's, with the empty ones of the places still waiting. A page opened from a shelf stands alone.
    private var panels: [Panel] {
        if let open, !fromToday { return [Panel(id: "page", card: open)] }
        return DiscoverToday.Slot.allCases.compactMap { slot in
            if let pick = tab.today.first(where: { $0.slot == slot }) {
                return Panel(id: slot.rawValue, pick: pick, card: slot == tab.pick?.slot ? open ?? pick.card : pick.card)
            }
            return open == nil && tab.waiting.contains(slot) ? Panel(id: slot.rawValue) : nil
        }
    }

    private var fromToday: Bool {
        guard case .storeGame(let id, nil) = model.route else { return open == nil }
        return tab.today.contains { $0.card.id == id }
    }

    var body: some View {
        let m = measures
        VStack(alignment: .leading, spacing: 0) {
            if open == nil { heading }
            switch open != nil ? .games : tab.todayFace {
            case .games, .loading:
                panelRow.padding(.top, m(open == nil ? 30 : m.console ? 22 : 0))
                Group {
                    if let open { DiscoverFactsLine(card: open, measures: m) } else { words }
                }
                .padding(.horizontal, m.side)
                .padding(.top, m(26))
                .padding(.bottom, m.foot)
            case .empty, .filtered:
                note(L10n.t("Nothing for this Mac today"))
            case .unreachable:
                note(DiscoverWords.away(tab.away(nil)) ?? L10n.t("The stores don't answer"), browser: true)
            case .gameRunning:
                note(L10n.t("While a game runs, nothing is loaded here"))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var heading: some View {
        let m = measures
        return HStack(alignment: .firstTextBaseline, spacing: m(18)) {
            Text(L10n.t("Today for your Mac"))
                .displayFont(m.type(34))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            if m.console {
                Text(Date(), format: .dateTime.weekday(.wide).day().month(.wide).locale(L10n.locale))
                    .font(size: m.type(24), weight: .semibold)
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: m(20))
            if tab.todayFace == .games { DiscoverAway(stores: tab.away(nil), measures: m) }
        }
        .lineLimit(1)
        .padding(.horizontal, m.side)
        .padding(.top, m(m.console ? 22 : 0))
    }

    private var panelRow: some View {
        let m = measures
        let panels = panels
        let chosen = open != nil && !fromToday ? "page" : tab.pick?.slot.rawValue
        return GeometryReader { geo in
            let across = geo.size.width - 2 * m.side
            let gap = m(open == nil ? 22 : 14)
            let widths = DiscoverMeasures.panels(panels.count, across: across, narrow: m(open == nil ? 193 : 46), gap: gap)
            // Before the first game is there, all places are alike.
            let even = (across - CGFloat(max(panels.count - 1, 0)) * gap) / CGFloat(max(panels.count, 1))
            HStack(spacing: gap) {
                ForEach(panels) { panel in
                    let wide = panel.id == chosen
                    DiscoverPanel(card: panel.card, pick: panel.pick, page: open != nil, chosen: wide,
                                  ring: focus.focused == nil ? 1 : 0.35, width: chosen == nil ? even : wide ? widths.wide : widths.narrow,
                                  widest: widths.wide, height: geo.size.height, measures: m, owned: panel.card.flatMap(tab.owned))
                        .onTapGesture { press(panel, wide: wide) }
                        .accessibilityAction { if let card = panel.card { open == nil ? model.openStoreGame(card) : press(panel, wide: wide) } }
                }
            }
            .padding(.horizontal, m.side)
            .animation(reduceMotion ? nil : .smooth(duration: 0.34), value: chosen)
            .animation(reduceMotion ? nil : .smooth(duration: 0.34), value: open?.id)
        }
        .padZone(.game)
    }

    /// The first click chooses, the second opens, as on a cover; beside an open page the slats lead to theirs.
    private func press(_ panel: Panel, wide: Bool) {
        guard let pick = panel.pick else { return }
        tab.choose(pick.slot)
        if wide != (open != nil) { model.openStoreGame(pick.card) }
    }

    /// The ways to the shelves.
    private var words: some View {
        let m = measures
        return HStack(spacing: m(44)) {
            ForEach(DiscoverTab.shelves, id: \.self) { row in
                Button { model.openShelf(row) } label: {
                    Text(row.title)
                        .displayFont(m.type(28))
                        .foregroundStyle(focus.focused == Self.id(row) ? Theme.ink : Theme.ink.opacity(0.72))
                        .fixedSize()
                        .modifier(ConsoleRingRoom(metrics: m.metrics))
                }
                .buttonStyle(.plain)
                .padFocus(Self.id(row), cornerRadius: m(16), activate: { model.openShelf(row) })
                .padding(.horizontal, -m(ConsoleRingRoom.side))
                .padding(.vertical, -m(ConsoleRingRoom.above))
            }
        }
        .padZone(.game)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.t("Shelves"))
    }

    private static func id(_ row: DiscoverRow) -> String { "discover.to.\(row.rawValue)" }

    @ViewBuilder private func note(_ text: String, browser: Bool = false) -> some View {
        let m = measures
        DiscoverNote(text: text, measures: m) {
            if browser {
                DiscoverBrowserButtons(pages: DiscoverRow.popular.browserPages + DiscoverRow.freeToKeep.browserPages.filter { $0.store == .epic },
                                       tab: tab)
            }
        }
        words
            .padding(.horizontal, m.side)
            .padding(.bottom, m.foot)
    }
}

/// One of today's games: narrow a slat of its picture with name and sign, wide its large picture with all of it, and opened its
/// page. An empty one stands where a store hasn't answered yet.
private struct DiscoverPanel: View {
    let card: DiscoverCard?
    let pick: DiscoverToday.Pick?
    let page: Bool
    let chosen: Bool
    let ring: Double
    let width: CGFloat
    /// How wide the chosen one is: its picture and words are laid out for that, so nothing moves in them while it opens.
    let widest: CGFloat
    let height: CGFloat
    let measures: DiscoverMeasures
    let owned: GameID?
    @EnvironmentObject private var model: LibraryModel
    @State private var art: Art?
    @Environment(\.reduceMotion) private var reduceMotion

    /// A game's pictures. With its ID: a panel that gets another game never shows the last one's under the new name.
    private struct Art {
        let id: GameID
        var cover: NSImage?
        var wide: NSImage?
        var soft: CGImage?
        /// Where the eye goes in the wide one (`DiscoverArt.focus`).
        var focus: CGFloat = 0.5
    }

    var body: some View {
        let m = measures
        let shape = RoundedRectangle(cornerRadius: m(22), style: .continuous)
        ZStack {
            if let card {
                picture(card)
                shade
                words(card)
            } else {
                Color.white.opacity(0.05)
            }
        }
        .frame(width: max(width, 1), height: max(height, 1))
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.12)))
        .overlay {
            if chosen, !page, card != nil {
                RoundedRectangle(cornerRadius: m(26), style: .continuous)
                    .stroke(Theme.sodium, lineWidth: m(4))
                    .padding(-m(6))
                    .opacity(ring)
            }
        }
        .opacity(page && !chosen ? 0.55 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: page && chosen ? .contain : .ignore)
        .accessibilityLabel(card.map { DiscoverWords.spoken($0, kicker: pick.map { DiscoverWords.kicker($0) }, owned: owned != nil) } ?? L10n.t("Loading …"))
        .accessibilityAddTraits(page && chosen ? [] : chosen ? [.isButton, .isSelected] : .isButton)
        .task(id: card.map { "\($0.id.key) \(model.discoverMustWait)" }) { await load() }
    }

    private func load() async {
        guard let card else { return }
        let asks = !model.discoverMustWait
        async let small = DiscoverArt.image(card, .cover, asks: asks)
        async let large = DiscoverArt.image(card, .wide, asks: asks)
        var next = Art(id: card.id)
        (next.cover, next.wide) = await (small, large)
        // Without a wide picture the cover stands sharp before itself.
        if next.wide == nil { next.soft = await DiscoverArt.soft(next.cover, sigma: 14) }
        next.focus = await DiscoverArt.focus(card, in: next.wide)
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { art = next }
    }

    @ViewBuilder private func picture(_ card: DiscoverCard) -> some View {
        let m = measures
        let art = art?.id == card.id ? art : nil
        let (cover, wide, soft) = (art?.cover, art?.wide, art?.soft)
        if cover == nil, wide == nil { LinearGradient(colors: [TypoCover.top, Theme.night], startPoint: .top, endPoint: .bottom) }
        // The same wide picture narrow and wide, each around where the eye goes. The cover would show its lettering cut off.
        if let wide, let focus = art?.focus {
            filling(wide, width: width, focus: focus).opacity(chosen ? 0 : 1)
            // On a page the words stand at the left, so what's to be seen goes to the right of them.
            filling(wide, width: widest, focus: focus, at: page ? 0.66 : 0.5)
                .frame(width: max(width, 1))
                .opacity(chosen ? 1 : 0)
        } else if let cover {
            // No picture without lettering: the cover whole, before itself in soft.
            if let soft {
                Image(decorative: soft, scale: 1).resizable().scaledToFill()
                    .frame(width: max(widest, 1), height: max(height, 1))
                    .overlay(Theme.night.opacity(0.3))
                    .frame(width: max(width, 1))
            } else {
                Theme.night
            }
            whole(cover).frame(width: max(width - 2 * m(16), 1))
                .offset(y: -height * 0.06)
                .opacity(chosen || page ? 0 : 1)
            // At the right, above the name; on a page the name stands beside it.
            whole(cover).frame(height: height * (page ? 0.78 : 0.62))
                .offset(y: page ? 0 : -height * 0.07)
                .padding(.trailing, m(56))
                .frame(width: max(widest, 1), height: max(height, 1), alignment: .trailing)
                .frame(width: max(width, 1))
                .opacity(chosen ? 1 : 0)
        }
    }

    private func whole(_ cover: NSImage) -> some View {
        Image(nsImage: cover).resizable().scaledToFit()
            .clipShape(RoundedRectangle(cornerRadius: measures(14), style: .continuous))
            .shadow(color: .black.opacity(0.5), radius: measures(24), y: measures(12))
    }

    private func filling(_ picture: NSImage, width: CGFloat, focus: CGFloat, at: CGFloat = 0.5) -> some View {
        let frame = CGSize(width: max(width, 1), height: max(height, 1))
        let fill = DiscoverArt.fill(picture.size, frame: frame, focus: focus, at: at)
        return Image(nsImage: picture).resizable()
            .frame(width: fill.size.width, height: fill.size.height)
            .offset(x: fill.x)
            .frame(width: frame.width, height: frame.height)
    }

    /// The night at the head and the foot, under the words; on a page also from the left.
    private var shade: some View {
        ZStack {
            LinearGradient(stops: [.init(color: Theme.night.opacity(chosen ? 0.72 : 0.94), location: 0),
                                   .init(color: Theme.night.opacity(chosen ? 0.4 : 0.72), location: 0.09), .init(color: Theme.night.opacity(0), location: 0.24),
                                   .init(color: Theme.night.opacity(0), location: 0.46), .init(color: Theme.night.opacity(0.92), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            if page, chosen {
                LinearGradient(stops: [.init(color: Theme.night.opacity(0.94), location: 0), .init(color: Theme.night.opacity(0.78), location: 0.34),
                                       .init(color: Theme.night.opacity(0), location: 0.78)], startPoint: .leading, endPoint: .trailing)
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder private func words(_ card: DiscoverCard) -> some View {
        let m = measures
        let sign = DiscoverSign(card.verdict)
        if chosen {
            VStack(alignment: .leading, spacing: 0) {
                kicker(m(40), top: m(30))
                Spacer(minLength: 0)
                if page {
                    DiscoverPageWords(card: card, sign: sign, owned: owned, measures: m)
                        .padding(.leading, m(56))
                        .padding(.bottom, m(50))
                        .frame(maxWidth: min(widest * 0.72, m(1080)), alignment: .leading)
                } else {
                    VStack(alignment: .leading, spacing: m(12)) {
                        Text(card.title)
                            .displayFont(m.type(56))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                        DiscoverLine(card: card, owned: owned != nil, size: m.type(26), measures: m)
                    }
                    .padding(.horizontal, m(40))
                    .padding(.bottom, m(34))
                }
            }
            .frame(width: max(widest, 1), height: max(height, 1), alignment: .leading)
            .frame(width: max(width, 1), alignment: .leading)
            .transition(.opacity)
        } else if !page {
            VStack(alignment: .leading, spacing: m(10)) {
                kicker(m(22), top: m(24))
                Spacer(minLength: 0)
                Text(card.title)
                    .font(size: m.type(24), weight: .bold)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(4)
                    .minimumScaleFactor(0.55)  // a long word shrinks instead of breaking
                    .padding(.horizontal, m(22))
                Image(systemName: sign.symbol)
                    .font(size: m.type(26), weight: .semibold)
                    .foregroundStyle(sign.color)
                    .padding(.leading, m(22))
                    .padding(.bottom, m(24))
            }
            .frame(width: max(width, 1), height: max(height, 1), alignment: .leading)
            .transition(.opacity)
        }
    }

    /// What it's there for; narrow without the date or the other game's name.
    @ViewBuilder private func kicker(_ leading: CGFloat, top: CGFloat) -> some View {
        if let pick {
            Text(chosen ? DiscoverWords.kicker(pick, dated: !page) : pick.slot.title)
                .font(size: measures.type(23), weight: .bold)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .padding(.leading, leading)
                .padding(.trailing, measures(14))
                .padding(.top, top)
        }
    }
}

/// The sign and its word, the price, the store: one line under a name.
private struct DiscoverLine: View {
    let card: DiscoverCard
    var owned = false
    let size: CGFloat
    let measures: DiscoverMeasures

    var body: some View {
        let sign = DiscoverSign(card.verdict)
        let entry = card.lead.entry
        HStack(spacing: size * 0.4) {
            Image(systemName: sign.symbol).foregroundStyle(sign.color)
            Text(sign.word).foregroundStyle(Theme.ink)
            if owned {
                Text(verbatim: "·").foregroundStyle(Theme.muted)
                Text(L10n.t("In your library")).foregroundStyle(Theme.ink)
            } else if let price = DiscoverWords.price(entry) {
                Text(verbatim: "·").foregroundStyle(Theme.muted)
                Text(price).foregroundStyle(Theme.ink)
                if let before = DiscoverWords.before(entry) { Text(before).strikethrough().foregroundStyle(Theme.muted) }
                Text(entry.gameID.provider.label).foregroundStyle(Theme.muted)
            }
        }
        .font(size: size, weight: .semibold)
        .lineLimit(1)
    }
}

/// A game's page: the name, how it does here and why, what it costs in each store, and the way there.
private struct DiscoverPageWords: View {
    let card: DiscoverCard
    let sign: DiscoverSign
    let owned: GameID?
    let measures: DiscoverMeasures
    @EnvironmentObject private var model: LibraryModel

    var body: some View {
        let m = measures
        VStack(alignment: .leading, spacing: m(16)) {
            Text(card.title)
                .displayFont(m.type(62))
                .foregroundStyle(Theme.ink)
                .lineLimit(3)
                .minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline, spacing: m(12)) {
                Image(systemName: sign.symbol).foregroundStyle(sign.color)
                Text(sign.word).foregroundStyle(sign.color).fixedSize()
                if let reason = DiscoverWords.reason(card.verdict) {
                    Text(verbatim: "·").foregroundStyle(Theme.muted)
                    Text(reason).foregroundStyle(Theme.ink.opacity(0.86)).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(size: m.type(26), weight: .semibold)
            .accessibilityElement(children: .combine)
            if owned == nil {
                VStack(alignment: .leading, spacing: m(6)) {
                    ForEach(offers, id: \.entry.gameID) { price($0.entry) }
                }
            } else {
                Text(L10n.t("In your library")).font(size: m.type(28), weight: .bold).foregroundStyle(Theme.ink)
            }
            HStack(spacing: m(16)) {
                if let owned {
                    button(L10n.t("Show in your library"), id: "discover.owned", first: true) { model.openOwned(owned) }
                } else {
                    ForEach(offers, id: \.entry.gameID) { offer in
                        let store = offer.entry.gameID.provider
                        button(store.viewInStore, id: "discover.store.\(store.rawValue)", first: offer == card.lead) {
                            model.openInStore(offer.entry)
                        }
                    }
                }
            }
            .padding(.top, m(14))
        }
    }

    /// The one the page stands for first.
    private var offers: [DiscoverCard.Offer] { [card.lead] + card.offers.filter { $0 != card.lead } }

    @ViewBuilder private func price(_ entry: DiscoverEntry) -> some View {
        let m = measures
        if let price = DiscoverWords.price(entry) {
            HStack(alignment: .firstTextBaseline, spacing: m(12)) {
                Text(price).foregroundStyle(Theme.ink)
                if let before = DiscoverWords.before(entry) { Text(before).strikethrough().foregroundStyle(Theme.muted) }
                Text([entry.gameID.provider.label, DiscoverWords.until(entry)].compactMap { $0 }.joined(separator: " · "))
                    .font(size: m.type(22), weight: .semibold).foregroundStyle(Theme.muted)
            }
            .font(size: m.type(28), weight: .bold)
            .accessibilityElement(children: .combine)
        }
    }

    /// The first in gold – but for a game that doesn't run here: its store is a way there, nothing to go for.
    private func button(_ title: String, id: String, first: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(GlassTextButtonStyle(prominent: first && (card.verdict.runs || card.verdict.compatibility.level == .untested)))
            .padFocus(id, cornerRadius: 21, preferred: first, activate: action)
            .environment(\.textScale, measures.type(22) / 14)
    }
}

/// The stores' facts under a page, side by side.
private struct DiscoverFactsLine: View {
    let card: DiscoverCard
    let measures: DiscoverMeasures

    var body: some View {
        let m = measures
        HStack(alignment: .top, spacing: m(54)) {
            ForEach(DiscoverWords.facts(card), id: \.label) { fact in
                VStack(alignment: .leading, spacing: m(4)) {
                    Text(fact.label).font(size: m.type(18), weight: .semibold).foregroundStyle(Theme.muted)
                    Text(fact.text).font(size: m.type(22), weight: .semibold).foregroundStyle(Theme.ink.opacity(0.9))
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - A shelf

/// All of one row, built like the library: the names side by side (L2 and R2), under them the covers, the chosen one with its
/// name.
private struct DiscoverShelf: View {
    let row: DiscoverRow
    let measures: DiscoverMeasures
    @ObservedObject var tab: DiscoverTab
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var focus = PadFocus.shared
    @Environment(\.reduceMotion) private var reduceMotion

    var body: some View {
        let m = measures
        let cards = tab.cards(row)
        VStack(alignment: .leading, spacing: 0) {
            line(cards)
                .padding(.horizontal, m.side)
                .padding(.top, m(m.console ? 26 : 0))
            switch tab.face(row) {
            case .games: covers(cards)
            case .loading: loading
            case .empty: DiscoverNote(text: L10n.t("Nothing here right now"), measures: m) { EmptyView() }
            case .filtered:
                DiscoverNote(text: L10n.t("No games match these filters"), measures: m) {
                    DiscoverNoteButton(L10n.t("Clear Filters"), id: "discover.clear", first: true) { model.toggleDiscoverFilter() }
                }
            case .unreachable:
                DiscoverNote(text: DiscoverWords.away(tab.away(row)) ?? L10n.t("The stores don't answer"), measures: m) {
                    DiscoverBrowserButtons(pages: row.browserPages, tab: tab)
                }
            case .gameRunning: DiscoverNote(text: L10n.t("While a game runs, nothing is loaded here"), measures: m) { EmptyView() }
            }
        }
    }

    private func line(_ cards: [DiscoverCard]) -> some View {
        let m = measures
        let keys = model.controllerConnected
        return HStack(spacing: m(m.console ? 40 : 30)) {
            if keys { ConsoleShoulder(PadPart.l2.name(model.padSymbols.layout), metrics: m.metrics) }
            ForEach(DiscoverTab.shelves, id: \.self) { name($0, count: cards.count) }
            if keys { ConsoleShoulder(PadPart.r2.name(model.padSymbols.layout), metrics: m.metrics) }
            Spacer(minLength: 0)
            if tab.face(row) != .unreachable { DiscoverAway(stores: tab.away(row), measures: m) }
            filter
        }
        .frame(height: m(56), alignment: .leading)
        .padZone(.extra)
    }

    /// The names of the shelves. For VoiceOver the one shown is the page's title, the others are buttons.
    @ViewBuilder private func name(_ shelf: DiscoverRow, count: Int) -> some View {
        if shelf == row {
            nameButton(shelf, count: count).accessibilityRepresentation {
                Text(count > 0 ? "\(shelf.title), \(count)" : shelf.title).accessibilityAddTraits([.isHeader, .isSelected])
            }
        } else {
            nameButton(shelf, count: count)
        }
    }

    private func nameButton(_ shelf: DiscoverRow, count: Int) -> some View {
        let m = measures
        let on = shelf == row
        return Button { model.openShelf(shelf) } label: {
            HStack(alignment: .firstTextBaseline, spacing: m(12)) {
                Text(shelf.title).displayFont(m.type(34))
                    .foregroundStyle(on ? Theme.ink : Theme.mutedColor.opacity(0.75))
                if on, count > 0 {
                    Text("\(count)")
                        .font(size: m.type(24), weight: .semibold).monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }
            }
            .fixedSize()
            .modifier(ConsoleRingRoom(metrics: m.metrics))
        }
        .buttonStyle(.plain)
        .padFocus("discover.shelf.\(shelf.rawValue)", cornerRadius: m(16), preferred: on, activate: { model.openShelf(shelf) })
        .padding(.horizontal, -m(ConsoleRingRoom.side))
        .padding(.vertical, -m(ConsoleRingRoom.above))
    }

    /// "Runs on my Mac", with the button or key that switches it from anywhere on the shelf.
    private var filter: some View {
        let m = measures
        let on = tab.data.onlyRunning
        return Button { model.toggleDiscoverFilter() } label: {
            HStack(spacing: m(12)) {
                if model.controllerConnected {
                    PadGlyph(model.padSymbols.details, size: m(26))
                } else {
                    KeyChip("F", onLight: on).environment(\.textScale, m.type(18) / 13)
                }
                Text(L10n.t("Runs on my Mac"))
            }
            .font(size: m.type(21), weight: .semibold)
            .foregroundStyle(on ? Theme.night : Theme.ink.opacity(0.88))
            .padding(.horizontal, m(20))
            .frame(height: m(50))
        }
        .buttonStyle(GlassButtonStyle(glass: on ? .tinted(Theme.ink) : .regular, shape: Capsule()))
        .help(L10n.t("Only games tested here, with fixes, or with a Mac version"))
        .accessibilityAddTraits(on ? .isSelected : [])
        .padFocus("discover.filter", cornerRadius: m(25), activate: { model.toggleDiscoverFilter() })
        .fixedSize()
    }

    // MARK: The covers

    private var above: CGFloat { measures(42) }
    private var gap: CGFloat { measures(44) }

    private func covers(_ cards: [DiscoverCard]) -> some View {
        let m = measures
        return GeometryReader { geo in
            let across = geo.size.width - 2 * m.side
            let columns = DiscoverMeasures.covers(across: across, console: m.console, gap: gap)
            let width = m.console ? m(208) : (across - CGFloat(columns - 1) * gap) / CGFloat(columns)
            let height = width * 1.5 + m.type(104) + m(24)
            let rows = GridLayout(sections: [Array(cards.indices)], columns: columns).rows
            let chosen = tab.place(row, in: cards)
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { place, line in
                            HStack(alignment: .top, spacing: gap) {
                                ForEach(Array(line.enumerated()), id: \.element) { column, index in
                                    cover(cards[index], chosen: index == chosen, left: ConsoleSurface.nameRunsLeft(column: column, columns: columns), width: width)
                                }
                            }
                            .frame(height: height, alignment: .top)
                            .padding(.leading, m.side)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .zIndex(line.contains(chosen) ? 1 : 0)
                            .id(place)
                        }
                    }
                    .padding(.top, above)
                    .padding(.bottom, m.console ? m.metrics.foot : m(10))
                }
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: m(20))
                        Rectangle()
                    }
                }
                .onAppear { show(proxy, chosen / columns, height: height, list: geo.size.height, animated: false) }
                .onChange(of: chosen) { _, now in show(proxy, now / columns, height: height, list: geo.size.height, animated: true) }
                .onChange(of: row) { _, _ in show(proxy, chosen / columns, height: height, list: geo.size.height, animated: false) }
            }
            .onAppear { tab.columns = columns }
            .onChange(of: columns) { _, now in tab.columns = now }
        }
    }

    /// The chosen row comes to stand where the first one does, as in the library.
    private func show(_ proxy: ScrollViewProxy, _ place: Int, height: CGFloat, list: CGFloat, animated: Bool) {
        let anchor = UnitPoint(x: 0, y: ConsoleSurface.anchor(top: above, row: height, list: list))
        if animated, !reduceMotion {
            withAnimation(.timingCurve(0.2, 0.9, 0.25, 1, duration: 0.34)) { proxy.scrollTo(place, anchor: anchor) }
        } else {
            proxy.scrollTo(place, anchor: anchor)
        }
    }

    private func cover(_ card: DiscoverCard, chosen: Bool, left: Bool, width: CGFloat) -> some View {
        let m = measures
        let owned = tab.owned(card) != nil
        return DiscoverCover(card: card, width: width, chosen: chosen, ring: focus.focused == nil ? 1 : 0.35, owned: owned, measures: m)
            .scaleEffect(chosen && !reduceMotion ? 228 / 208 : 1)
            .modifier(ConsoleMove(value: chosen))
            .overlay(alignment: left ? .topTrailing : .topLeading) {
                if chosen {
                    VStack(alignment: left ? .trailing : .leading, spacing: m(6)) {
                        Text(card.title).font(size: m.type(25), weight: .bold).foregroundStyle(Theme.ink)
                        DiscoverLine(card: card, owned: owned, size: m.type(22), measures: m)
                    }
                    .lineLimit(1)
                    .fixedSize()
                    .offset(x: left ? m(8) : -m(8), y: width * 1.5 + m(31))
                    .transition(.opacity)
                    .accessibilityHidden(true)
                }
            }
            .animation(.easeOut(duration: 0.16), value: chosen)
            .onTapGesture { if chosen { model.openStoreGame(card) } else { tab.choose(card, on: row) } }
            .accessibilityAction { model.openStoreGame(card) }
            .help(card.title)
            .zIndex(chosen ? 1 : 0)
    }

    /// Before the first store's answer: where the covers will stand.
    private var loading: some View {
        let m = measures
        return GeometryReader { geo in
            let columns = DiscoverMeasures.covers(across: geo.size.width - 2 * m.side, console: m.console, gap: gap)
            let width = m.console ? m(208) : (geo.size.width - 2 * m.side - CGFloat(columns - 1) * gap) / CGFloat(columns)
            HStack(spacing: gap) {
                ForEach(0..<columns, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: m(14), style: .continuous)
                        .fill(.white.opacity(0.05))
                        .overlay(RoundedRectangle(cornerRadius: m(14), style: .continuous).strokeBorder(.white.opacity(0.1)))
                        .frame(width: width, height: width * 1.5)
                }
            }
            .padding(.leading, m.side)
            .padding(.top, above)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.t("Loading …"))
    }
}

/// A store's game on a shelf: the cover, its discount at the lower left, how it does here at the lower right.
private struct DiscoverCover: View {
    let card: DiscoverCard
    let width: CGFloat
    let chosen: Bool
    let ring: Double
    let owned: Bool
    let measures: DiscoverMeasures
    @EnvironmentObject private var model: LibraryModel
    /// With its game: on the next shelf this place holds another one, whose picture may take a moment.
    @State private var art: (id: GameID, cover: NSImage?)?
    @Environment(\.reduceMotion) private var reduceMotion

    private var cover: NSImage? { art?.id == card.id ? art?.cover : nil }

    var body: some View {
        let m = measures
        let shape = RoundedRectangle(cornerRadius: m(14), style: .continuous)
        let sign = DiscoverSign(card.verdict)
        ZStack {
            ConsoleShadow(width: width, metrics: m.metrics)
                .opacity(chosen ? 1 : 0.7)
            ZStack {
                if let cover {
                    Image(nsImage: cover).resizable().scaledToFill()
                } else {
                    TypoCover(name: card.title, line: nil, width: width, bottomRoom: m(44))
                }
            }
            .frame(width: width, height: width * 1.5)
            // What doesn't run here steps back, as what isn't on the Mac does in the library.
            .saturation(card.verdict.compatibility.level.stopsGame ? 0.3 : 1)
            .overlay(Color.black.opacity(chosen ? 0 : card.verdict.compatibility.level.stopsGame ? 0.34 : 0.14))
            .overlay(alignment: .bottom) {
                HStack(alignment: .bottom) {
                    if card.discount > 0, !owned {
                        Text(DiscoverWords.discount(card.discount))
                            .font(size: m.type(19), weight: .bold).monospacedDigit()
                            .foregroundStyle(Theme.ink)
                            .fixedSize()
                            .padding(.horizontal, m(11))
                            .padding(.vertical, m(5))
                            .coverBadge()
                    }
                    Spacer(minLength: 0)
                    Image(systemName: sign.symbol)
                        .font(size: m.type(21), weight: .semibold)
                        .foregroundStyle(sign.color)
                        .frame(width: m.type(36), height: m.type(36))
                        .background(Theme.night.opacity(0.78), in: Circle())
                }
                .padding(m(10))
            }
            .overlay(alignment: .topLeading) {
                if owned {
                    Text(L10n.t("In your library"))
                        .font(size: m.type(16), weight: .bold)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, m(11))
                        .padding(.vertical, m(6))
                        .coverBadge()
                        .padding(m(10))
                }
            }
            .clipShape(shape)
            .overlay {
                if chosen {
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
        .accessibilityLabel(DiscoverWords.spoken(card, owned: owned))
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
        .task(id: "\(card.id.key) \(model.discoverMustWait)") {
            let found = await DiscoverArt.image(card, .cover, asks: !model.discoverMustWait)
            guard !Task.isCancelled, cover == nil || cover != found else { return }
            withAnimation(cover == nil && !reduceMotion ? .easeOut(duration: 0.2) : nil) { art = (card.id, found) }
        }
    }
}

// MARK: - When there is nothing to show

/// One sentence and what can be done about it.
private struct DiscoverNote<Buttons: View>: View {
    let text: String
    let measures: DiscoverMeasures
    @ViewBuilder let buttons: Buttons

    var body: some View {
        let m = measures
        VStack(alignment: .leading, spacing: m(24)) {
            Text(text).displayFont(m.type(40)).foregroundStyle(Theme.ink)
            HStack(spacing: m(16)) { buttons }
                .environment(\.textScale, m.type(22) / 14)
                .padZone(.game)
        }
        .padding(.horizontal, m.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct DiscoverNoteButton: View {
    let title: String
    let id: String
    /// Where the highlight comes to first: else a step down went past the note to the words at the foot.
    let first: Bool
    let action: () -> Void

    init(_ title: String, id: String, first: Bool = false, action: @escaping () -> Void) {
        (self.title, self.id, self.first, self.action) = (title, id, first, action)
    }

    var body: some View {
        Button(title, action: action)
            .buttonStyle(GlassTextButtonStyle())
            .padFocus(id, cornerRadius: 21, preferred: first, activate: action)
    }
}

/// No store answered: once more, or their own pages in the browser.
private struct DiscoverBrowserButtons: View {
    let pages: [(store: Provider, page: URL)]
    let tab: DiscoverTab

    var body: some View {
        DiscoverNoteButton(L10n.t("Try Again"), id: "discover.again", first: true) { tab.open(again: true) }
        ForEach(pages, id: \.store) { page in
            DiscoverNoteButton(L10n.t("%@ in the browser", page.store.label), id: "discover.browser.\(page.store.rawValue)") { tab.openPage(page.page) }
        }
    }
}

/// Small, beside what the other stores have: who didn't answer.
private struct DiscoverAway: View {
    let stores: [Provider]
    let measures: DiscoverMeasures

    var body: some View {
        if let text = DiscoverWords.away(stores) {
            Label(text, systemImage: "icloud.slash")
                .font(size: measures.type(20), weight: .semibold)
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
        }
    }
}

// MARK: - Behind it

/// The chosen game's picture, soft and dark behind the page. It waits until the choice rests, as behind the library.
struct DiscoverBackdrop: View {
    @ObservedObject var tab: DiscoverTab
    let size: CGSize
    @EnvironmentObject private var model: LibraryModel
    @State private var shown: CGImage?
    @Environment(\.reduceMotion) private var reduceMotion

    private var card: DiscoverCard? {
        switch model.route {
        case .shelf(let row): return tab.chosenCard(row)
        case .storeGame(let id, let row): return tab.card(id, from: row)
        default: return tab.pick?.card
        }
    }

    var body: some View {
        ZStack {
            Theme.night
            if let shown {
                Image(decorative: shown, scale: 1).resizable().scaledToFill()
                    .id(ObjectIdentifier(shown))
                    .transition(.opacity)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: card.map { "\($0.id.key) \(Int(size.width))×\(Int(size.height))" }) {
            if shown != nil { try? await Task.sleep(for: .milliseconds(140)) }
            guard !Task.isCancelled else { return }
            var next: CGImage?
            if let card {
                let asks = !model.discoverMustWait
                var art = await DiscoverArt.image(card, .wide, asks: asks)
                if art == nil { art = await DiscoverArt.image(card, .cover, asks: asks) }
                let aspect = size.width / max(size.height, 1)
                next = await DiscoverArt.soft(art, sigma: 20).flatMap { ConsoleArt.whole($0, aspect: aspect, place: .library) }
            }
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: shown == nil ? 0.2 : 0.35)) { shown = next }
        }
    }
}
