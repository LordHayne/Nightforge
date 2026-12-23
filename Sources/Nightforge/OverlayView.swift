import SwiftUI

/// The overlay over a game: the glass leaf on the right over the screen's whole height, about a third of its
/// width, the game left in view (the player's pick of 23.11., board „Overlay-Varianten“, 1 · Glasblatt-Leiste).
/// Tinted glass without a blur, a light seam along its edge, its blocks in cards one under the other, the ways
/// out at the bottom. A question about a start ("Not starting?", the way out of a curtain with no game under
/// it) has no picture to keep, so it stays in the middle.
struct OverlayView: View {
    @ObservedObject var state: GameOverlay.State
    @Environment(\.reduceMotion) private var reduceMotion
    @Environment(\.textScale) private var textScale

    var body: some View {
        GeometryReader { geometry in
            let m = OverlayMetrics(height: geometry.size.height, seat: state.seat)
            ZStack(alignment: .topTrailing) {
                if state.centered {
                    centered
                } else {
                    leaf(m, screenWidth: geometry.size.width)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .ignoresSafeArea()
    }

    // MARK: - The glass leaf

    private func leaf(_ m: OverlayMetrics, screenWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: m(20)) {
            switch state.step {
            case .confirmQuit:
                question(title: m.heading(36), detail: m.text(24), metrics: m)
                Spacer(minLength: 0)
                hints(m, back: L10n.t("Cancel"), opens: false)
            case .quitting:
                Text(L10n.t("Quitting %@ …", state.game)).font(size: m.heading(36), weight: .semibold)
                Spacer(minLength: 0)
            default:
                menu(m)
            }
        }
        .foregroundStyle(Theme.ink)
        // On a TV the board's 5 % at the top, bottom and right, where a picture can run past its frame.
        .padding(.top, m.top)
        .padding(.bottom, m.top)
        .padding(.leading, m(44))
        .padding(.trailing, m.trailing)
        .frame(width: m.bar(screenWidth: screenWidth, textScale: textScale), alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(GlassBackground(glass: .leaf, shape: Rectangle()))
        .overlay(alignment: .leading) {
            OverlaySeam(running: state.shown && !reduceMotion, line: max(2, m(3)))
                .frame(width: m(40))
                .offset(x: -m(20))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func menu(_ m: OverlayMetrics) -> some View {
        let tiles = OverlayTiles.visible(in: state.context)
        VStack(alignment: .leading, spacing: m(10)) {
            HStack(alignment: .center, spacing: m(16)) {
                zone(.corner, tiles, m)
            }
            Text(state.game)
                .displayFont(m.heading(44))
                .lineLimit(2)
                .minimumScaleFactor(0.7)  // a long name, and still 24 on a TV
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, m(8))
            zone(.head, tiles, m)
        }
        // Wine keeps the device it opened: a change in the menu bar reaches the game's next start.
        if let device = state.soundStaysOn {
            Text(L10n.t("The game plays its sound on %@ until it starts again.", device))
                .font(size: m.text(24))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        // A controller came after the start: many games only look for one then (Left 4 Dead 2, 7.11.).
        if state.lateController {
            VStack(alignment: .leading, spacing: m(6)) {
                Label(L10n.t("Controller connected after the start"), systemImage: "gamecontroller.fill")
                    .font(size: m.text(26), weight: .semibold)
                    .foregroundStyle(Theme.sodium)
                Text(L10n.t("Some games only look for controllers when they start. A restart takes about a minute; your progress stays where the game saves it."))
                    .font(size: m.text(24))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        OverlayCards(state: state, tiles: tiles.filter { $0.zone.isCard }, metrics: m)
        ways(m)
        hints(m, back: L10n.t("Continue Playing"), opens: true)
    }

    /// Continue Playing over the width, Quit Game and Go to Nightforge side by side under it (`OverlayPair`); a restart above
    /// them all when a controller came late (OverlayRules.ways).
    private func ways(_ m: OverlayMetrics) -> some View {
        VStack(spacing: m(16)) {
            if state.lateController {
                choice("overlay.restart", L10n.t("Restart Game"), tint: Theme.sodium, preferred: true, m) { GameOverlay.restart() }
            }
            choice("overlay.continue", L10n.t("Continue Playing"), tint: state.lateController ? nil : Theme.sodium,
                   preferred: !state.lateController, m) { GameOverlay.resume() }
            OverlayPair(spacing: m(16), padding: OverlayButtonStyle.padding(m)) {
                choice("overlay.quit", L10n.t("Quit Game"), m) { GameOverlay.askQuit() }
                choice("overlay.nightforge", L10n.t("Go to Nightforge"), m) { GameOverlay.toNightforge() }
            }
        }
    }

    /// What A and B do, and how the menu opens next time (`opens`) where that still fits the line: on a TV it took a line of
    /// its own from the cards, to say what the player has just done. Never shrunk to fit, which would take them under the
    /// size a TV needs.
    private func hints(_ m: OverlayMetrics, back: String, opens: Bool) -> some View {
        let select = HStack(spacing: m(8)) {
            Image(systemName: state.symbols.confirm)
            Text(L10n.t("Select"))
        }
        let close = HStack(spacing: m(8)) {
            Image(systemName: state.symbols.back)
            Text(back)
        }
        return ViewThatFits(in: .horizontal) {
            if opens {
                HStack(spacing: m(22)) {
                    select
                    close
                    Spacer(minLength: 0)
                    HStack(spacing: m(8)) {
                        OverlayChord(symbols: state.symbols)
                        Text(L10n.t("Hold: this menu"))
                    }
                }
            }
            HStack(spacing: m(22)) {
                select
                close
            }
            VStack(alignment: .leading, spacing: m(6)) {
                select
                close
            }
        }
        .font(size: m.text(24), weight: .medium)
        .foregroundStyle(Theme.muted)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The blocks of the top line or the head.
    @ViewBuilder private func zone(_ zone: OverlayZone, _ tiles: [any OverlayTile], _ m: OverlayMetrics) -> some View {
        ForEach(tiles.filter { $0.zone == zone }, id: \.id) { tile in
            tile.view(in: state.context, metrics: m)
        }
    }

    // MARK: - In the middle

    /// The game runs but has shown nothing for a minute (LibraryModel's curtain).
    private var centered: some View {
        ZStack {
            // Dimmed, not blurred: a live blur over the whole picture would cost the game frames.
            Color.black.opacity(0.62)
            VStack(spacing: 14) {
                switch state.step {
                case .notStarting: notStarting
                case .stuck: stuck
                case .trustRoot: rootQuestion
                case .confirmQuit: question(title: 22, detail: 14, metrics: nil)
                case .quitting: Text(L10n.t("Quitting %@ …", state.game)).font(size: 20, weight: .semibold)
                default: EmptyView()
                }
            }
            .foregroundStyle(Theme.ink)
            .multilineTextAlignment(.center)
            .padding(36)
            .scaledWidth(440)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [Theme.slate, Theme.night], startPoint: .top, endPoint: .bottom)))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.14)))
        }
    }

    @ViewBuilder private var notStarting: some View {
        Text(L10n.t("%@ isn't starting?", state.game))
            .font(size: 22, weight: .semibold)
        Text(L10n.t("Some games take long the first time."))
            .font(size: 14)
            .foregroundStyle(Theme.muted)
        VStack(spacing: 12) {
            choice("overlay.wait", L10n.t("Keep Waiting"), tint: Theme.sodium, preferred: true, nil) { GameOverlay.resume() }
            choice("overlay.nightforge", L10n.t("Go to Nightforge"), nil) { GameOverlay.toNightforge() }
            choice("overlay.quit", L10n.t("Quit Game"), nil) { GameOverlay.askQuit() }
        }
        .padding(.top, 10)
    }

    /// No game under the curtain yet: nothing to quit, so no Quit Game.
    @ViewBuilder private var stuck: some View {
        Text(state.stuck?.title ?? state.game)
            .font(size: 22, weight: .semibold)
        Text(state.stuck?.text ?? "")
            .font(size: 14)
            .foregroundStyle(Theme.muted)
        VStack(spacing: 12) {
            choice("overlay.wait", L10n.t("Keep Waiting"), tint: Theme.sodium, preferred: true, nil) { GameOverlay.resume() }
            choice("overlay.nightforge", L10n.t("Go to Nightforge"), nil) { GameOverlay.toNightforge() }
        }
        .padding(.top, 10)
    }

    /// A Windows root the game needs, known to Nightforge by its fingerprints (step E6): added for the
    /// Windows games only, on the player's yes. Board "Vorhang bei Fehlstart", the player's pick of 15.11.2026.
    @ViewBuilder private var rootQuestion: some View {
        Text(L10n.t("%@ needs an older certificate", state.game))
            .font(size: 22, weight: .semibold)
            .fixedSize(horizontal: false, vertical: true)
        Text(L10n.t("Nightforge adds it only for its Windows games, not to your Mac."))
            .font(size: 14)
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
        Text(verbatim: state.root ?? "")
            .font(size: 12)
            .foregroundStyle(Theme.muted.opacity(0.8))
        VStack(spacing: 12) {
            choice("overlay.trust", L10n.t("Add and Start"), tint: Theme.sodium, preferred: true, nil) { GameOverlay.trustRoot(true) }
            choice("overlay.dontTrust", L10n.t("Don't Add"), nil) { GameOverlay.trustRoot(false) }
        }
        .padding(.top, 10)
    }

    @ViewBuilder private func question(title: CGFloat, detail: CGFloat, metrics m: OverlayMetrics?) -> some View {
        Text(L10n.t("Quit %@?", state.game))
            .font(size: title, weight: .semibold)
            .fixedSize(horizontal: false, vertical: true)
        Text(L10n.t("What wasn't saved is lost. A game that no longer responds ends as well."))
            .font(size: detail)
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
        OverlayPair(spacing: m.map { $0(12) } ?? 12, padding: OverlayButtonStyle.padding(m)) {
            choice("overlay.cancel", L10n.t("Cancel"), preferred: true, m) { GameOverlay.back() }
            choice("overlay.confirmQuit", L10n.t("Quit Game"), tint: Theme.danger, m) { GameOverlay.quit() }
        }
        .padding(.top, m.map { $0(10) } ?? 10)
    }

    /// `metrics`: the side bar's sizes, nil for the question in the middle.
    private func choice(_ id: String, _ title: String, tint: Color? = nil, preferred: Bool = false, _ metrics: OverlayMetrics?,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title) }
            .buttonStyle(OverlayButtonStyle(tint: tint, metrics: metrics))
            .padFocus(id, preferred: preferred, ring: false, activate: action)
            .modifier(OverlayFocusRing(id: id, width: metrics.map { $0.text(6) } ?? 3, gap: metrics.map { $0(5) } ?? 5))
    }
}

/// The highlight, thicker than elsewhere: it has to be seen from the sofa. Round on a button, a card's
/// corners on a card (`cornerRadius`).
struct OverlayFocusRing: ViewModifier {
    let id: String
    let width: CGFloat
    let gap: CGFloat
    var cornerRadius: CGFloat?
    @ObservedObject private var focus = PadFocus.shared

    func body(content: Content) -> some View {
        content.overlay {
            if focus.focused == id {
                Group {
                    if let cornerRadius {
                        RoundedRectangle(cornerRadius: cornerRadius + gap, style: .continuous).stroke(Theme.sodium, lineWidth: width)
                    } else {
                        Capsule(style: .circular).stroke(Theme.sodium, lineWidth: width)
                    }
                }
                .padding(-gap)
                .shadow(color: Theme.sodium.opacity(0.5), radius: 8)
                .allowsHitTesting(false)
            }
        }
    }
}

/// The cards, one under the other in the room between the head and the ways out; where they don't all fit
/// (a small TV mode, a restart offered), they scroll, and the pad's highlight brings its card into view.
private struct OverlayCards: View {
    @ObservedObject var state: GameOverlay.State
    let tiles: [any OverlayTile]
    let metrics: OverlayMetrics
    @ObservedObject private var padFocus = PadFocus.shared

    var body: some View {
        let m = metrics
        let fade = m(36)
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: m(14)) {
                ForEach(tiles, id: \.id) { tile in
                    OverlayCard(tile: tile, context: state.context, metrics: m)
                }
            }
            // Room for the highlight, which reaches a little past each card.
            .padding(m(10))
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .modifier(OverlayFade(height: fade))
        .padding(-m(10))
        .frame(maxHeight: .infinity, alignment: .top)
        .onChange(of: padFocus.focused) { _, id in
            // Clear of the fade, or the highlighted card would stand half in it.
            if let id, tiles.contains(where: { $0.focus(in: state.context)?.id == id }) { padFocus.reveal(id, top: fade, bottom: fade) }
        }
    }
}

/// Where there is more above or below what shows, the cards fade out instead of being cut off. From macOS 15 on, which says
/// how far a list is scrolled; before, the edge is a plain one.
private struct OverlayFade: ViewModifier {
    let height: CGFloat
    @State private var more = More()

    struct More: Equatable {
        var above = false
        var below = false
    }

    func body(content: Content) -> some View {
        if #available(macOS 15, *) {
            content
                .onScrollGeometryChange(for: More.self) { geometry in
                    More(above: geometry.visibleRect.minY > 1, below: geometry.visibleRect.maxY < geometry.contentSize.height - 1)
                } action: { more = $1 }
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.black.opacity(more.above ? 0 : 1), .black], startPoint: .top, endPoint: .bottom)
                            .frame(height: height)
                        Color.black
                        LinearGradient(colors: [.black, .black.opacity(more.below ? 0 : 1)], startPoint: .top, endPoint: .bottom)
                            .frame(height: height)
                    }
                }
        } else {
            content
        }
    }
}

/// One block's card: its content, the sentence for one that works from the next start, or only its title and
/// why it can't be used now. The pad reaches the cards that do something.
struct OverlayCard: View {
    let tile: any OverlayTile
    let context: OverlayContext
    let metrics: OverlayMetrics
    /// As laid out, for which half a click lands in.
    @State private var width: CGFloat = 0

    var body: some View {
        let m = metrics
        let availability = tile.availability(in: context)
        let focus: OverlayFocus? = {
            switch availability {
            case .ready, .nextStart: return tile.focus(in: context)
            case .needsRight, .hidden: return nil
            }
        }()
        let radius = m(26)
        let card = VStack(alignment: .leading, spacing: m(12)) {
            switch availability {
            case .ready:
                tile.view(in: context, metrics: m)
            case .nextStart(let reason):
                tile.view(in: context, metrics: m)
                Text(reason)
                    .font(size: m.text(24))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            case .needsRight(let reason):
                Text(tile.title)
                    .font(size: m.text(24))
                    .foregroundStyle(Theme.muted)
                Text(reason)
                    .font(size: m.text(24))
                    .foregroundStyle(Theme.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            case .hidden:
                EmptyView()
            }
        }
        .padding(.horizontal, m(26))
        .padding(.vertical, m(22))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.white.opacity(0.055)))
        .accessibilityElement(children: .combine)
        if let focus {
            card
                .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
                .onTapGesture(coordinateSpace: .local) { focus.click(at: $0.x, width: width) }  // the mouse
                .padFocus(focus.id, ring: false, activate: focus.activate, adjust: focus.adjust)
                .modifier(OverlayFocusRing(id: focus.id, width: m.text(6), gap: m(5), cornerRadius: radius))
                .accessibilityAddTraits(.isButton)
        } else {
            card
        }
    }
}

/// Two buttons side by side, equally wide – or below each other where one's words don't fit its half: in a TV's
/// text sizes "Go to Nightforge" was cut off (audit of 23.12.).
struct OverlayPair: Layout {
    /// How much a button's words may give before the two go below each other.
    static let give: CGFloat = 0.86

    let spacing: CGFloat
    /// Beside a button's words, on each side: that part doesn't give.
    let padding: CGFloat

    static func sideBySide(_ ideal: [CGFloat], width: CGFloat, spacing: CGFloat, padding: CGFloat) -> Bool {
        let share = (width - spacing * CGFloat(max(ideal.count - 1, 0))) / CGFloat(max(ideal.count, 1))
        // A point to spare: the words shrink in steps.
        return ideal.allSatisfy { ($0 - 2 * padding) * give + 2 * padding + 1 <= share }
    }

    private func frames(_ subviews: Subviews, width: CGFloat?) -> [CGRect] {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        let count = CGFloat(max(ideal.count, 1))
        let width = width ?? (ideal.map(\.width).max() ?? 0) * count + spacing * (count - 1)
        if Self.sideBySide(ideal.map(\.width), width: width, spacing: spacing, padding: padding) {
            let share = (width - spacing * (count - 1)) / count
            return ideal.enumerated().map { CGRect(x: CGFloat($0) * (share + spacing), y: 0, width: share, height: $1.height) }
        }
        var y: CGFloat = 0
        return ideal.map { size in
            defer { y += size.height + spacing }
            return CGRect(x: 0, y: y, width: width, height: size.height)
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        frames(subviews, width: proposal.width).reduce(CGRect.zero) { $0.union($1) }.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(subviews, width: bounds.width)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }
}

/// Solid, without the glass's frosted backdrop, which would blur the game behind live.
private struct OverlayButtonStyle: ButtonStyle {
    var tint: Color?
    var metrics: OverlayMetrics?

    static func padding(_ metrics: OverlayMetrics?) -> CGFloat { metrics.map { $0(18) } ?? 16 }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(size: metrics.map { $0.text(28) } ?? 16, weight: .semibold)
            // Two side by side: a long word may give a little, never under a TV's 24.
            .lineLimit(1)
            .minimumScaleFactor(OverlayPair.give)
            .padding(.horizontal, Self.padding(metrics))
            .foregroundStyle(tint != nil ? Theme.night : Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: metrics.map { $0(72) } ?? 46)
            .background(Capsule(style: .circular).fill(tint ?? .white.opacity(0.1)))
            .overlay(Capsule(style: .circular).strokeBorder(.white.opacity(tint != nil ? 0.3 : 0.14)))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}
