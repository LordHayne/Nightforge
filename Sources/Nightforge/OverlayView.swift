import SwiftUI

/// The overlay over a game: a card at the top right, about a quarter of the screen wide and only as tall as what's in it
/// (the player's pick of 23.12., docs/ENTWURF-OVERLAY.md section 10). The glass leaf before it stood over the whole height
/// and a third of the width: "far too large". One list: Continue Playing, what can be changed, the ways out. Tinted glass
/// without a blur, the game in view beside it. A question about a start ("Not starting?", the way out of a curtain with
/// no game under it) has no picture to keep, so it stays in the middle.
struct OverlayView: View {
    @ObservedObject var state: GameOverlay.State
    @Environment(\.textScale) private var textScale

    var body: some View {
        GeometryReader { geometry in
            let m = OverlayMetrics(height: geometry.size.height, seat: state.seat)
            ZStack(alignment: .topTrailing) {
                if state.centered {
                    centered
                } else {
                    card(m, screenWidth: geometry.size.width)
                        // The sizes are the sofa's already: a TV's text size on top of them made everything a third too large.
                        .environment(\.textScale, m.textScale(textScale))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .ignoresSafeArea()
    }

    // MARK: - The card

    private func card(_ m: OverlayMetrics, screenWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: m(16)) {
            switch state.step {
            case .confirmQuit: question(title: m.heading(32), detail: m.text(20), metrics: m)
            case .quitting: Text(L10n.t("Quitting %@ …", state.game)).font(size: m.heading(32), weight: .semibold)
            default: menu(m)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(m(28))
        .frame(width: m.bar(screenWidth: screenWidth, textScale: textScale), alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(GlassBackground(glass: .leaf, shape: RoundedRectangle(cornerRadius: m(40), style: .continuous)))
        .padding(.top, m.top)
        .padding(.trailing, m.trailing)
    }

    @ViewBuilder private func menu(_ m: OverlayMetrics) -> some View {
        let tiles = OverlayTiles.visible(in: state.context)
        VStack(alignment: .leading, spacing: m(8)) {
            HStack(alignment: .center, spacing: m(16)) {
                zone(.corner, tiles, m)
            }
            Text(state.game)
                .displayFont(m.heading(34))
                .lineLimit(2)
                .minimumScaleFactor(OverlayMetrics.give)  // a long name
                .fixedSize(horizontal: false, vertical: true)
            zone(.head, tiles, m)
            // Wine keeps the device it opened: a change in the menu bar reaches the game's next start.
            if let device = state.soundStaysOn {
                aside(L10n.t("The game plays its sound on %@ until it starts again.", device), m)
            }
            // A controller came after the start: many games only look for one then (Left 4 Dead 2, 7.11.).
            if state.lateController {
                Label(L10n.t("Controller connected after the start"), systemImage: "gamecontroller.fill")
                    .font(size: m.text(22), weight: .semibold)
                    .foregroundStyle(Theme.sodium)
                aside(L10n.t("Some games only look for controllers when they start. A restart takes about a minute; your progress stays where the game saves it."), m)
            }
        }
        .padding(.horizontal, OverlayRow.inset(m))  // in line with the rows' words
        VStack(spacing: m(10)) {
            if state.lateController {
                way("overlay.restart", L10n.t("Restart Game"), tint: Theme.sodium, preferred: true, m) { GameOverlay.restart() }
            }
            way("overlay.continue", L10n.t("Continue Playing"), tint: state.lateController ? nil : Theme.sodium,
                preferred: !state.lateController, m) { GameOverlay.resume() }
            ForEach(tiles.filter { $0.zone.isRow }, id: \.id) { tile in
                OverlayRow(tile: tile, context: state.context, metrics: m)
            }
            way("overlay.nightforge", L10n.t("Go to Nightforge"), m) { GameOverlay.toNightforge() }
            way("overlay.quit", L10n.t("Quit Game"), m) { GameOverlay.askQuit() }
        }
    }

    private func aside(_ text: String, _ m: OverlayMetrics) -> some View {
        Text(text)
            .font(size: m.text(20))
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The blocks of the top line or the head.
    @ViewBuilder private func zone(_ zone: OverlayZone, _ tiles: [any OverlayTile], _ m: OverlayMetrics) -> some View {
        ForEach(tiles.filter { $0.zone == zone }, id: \.id) { tile in
            tile.view(in: state.context, metrics: m)
        }
    }

    /// Continue Playing and the ways out: rows like the blocks', the one to press first lit.
    private func way(_ id: String, _ title: String, tint: Color? = nil, preferred: Bool = false, _ m: OverlayMetrics,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title) }
            .buttonStyle(OverlayRowStyle(tint: tint, metrics: m))
            .padFocus(id, preferred: preferred, ring: false, activate: action)
            .modifier(OverlayFocusRing(id: id, width: m.text(4), gap: m(3), cornerRadius: OverlayRow.radius(m)))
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

    /// `metrics`: the card's sizes, nil for the question in the middle.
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

/// One block's row: what it shows, and under it the sentence for something that works from the next start – only once the
/// player has changed it there (`OverlayContext.changed`). The pad reaches the rows that do something.
struct OverlayRow: View {
    let tile: any OverlayTile
    let context: OverlayContext
    let metrics: OverlayMetrics
    /// As laid out, for which half a click lands in.
    @State private var width: CGFloat = 0

    static func inset(_ m: OverlayMetrics) -> CGFloat { m(20) }
    static func radius(_ m: OverlayMetrics) -> CGFloat { m(20) }
    static func height(_ m: OverlayMetrics) -> CGFloat { m(62) }

    var body: some View {
        let m = metrics
        let row = VStack(alignment: .leading, spacing: m(4)) {
            tile.view(in: context, metrics: m)
            if let reason = OverlayRules.reason(tile, in: context) {
                Text(reason)
                    .font(size: m.text(20))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Self.inset(m))
        .padding(.vertical, m(10))
        .frame(maxWidth: .infinity, minHeight: Self.height(m), alignment: .leading)
        .accessibilityElement(children: .combine)
        if let focus = tile.focus(in: context) {
            row
                .contentShape(RoundedRectangle(cornerRadius: Self.radius(m), style: .continuous))
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
                .onTapGesture(coordinateSpace: .local) { focus.click(at: $0.x, width: width) }  // the mouse
                .padFocus(focus.id, ring: false, activate: focus.activate, adjust: focus.adjust)
                .modifier(OverlayFocusRing(id: focus.id, width: m.text(4), gap: m(3), cornerRadius: Self.radius(m)))
                .accessibilityAddTraits(.isButton)
        } else {
            row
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
            .font(size: metrics.map { $0.text(24) } ?? 16, weight: .semibold)
            // Two side by side: a long word may give a little, never under a TV's 24.
            .lineLimit(1)
            .minimumScaleFactor(OverlayPair.give)
            .padding(.horizontal, Self.padding(metrics))
            .foregroundStyle(tint != nil ? Theme.night : Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: metrics.map { $0(62) } ?? 46)
            .background(Capsule(style: .circular).fill(tint ?? .white.opacity(0.1)))
            .overlay(Capsule(style: .circular).strokeBorder(.white.opacity(tint != nil ? 0.3 : 0.14)))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// A way out as a row of the list. Solid, as OverlayButtonStyle.
private struct OverlayRowStyle: ButtonStyle {
    var tint: Color?
    let metrics: OverlayMetrics

    func makeBody(configuration: Configuration) -> some View {
        let m = metrics
        let shape = RoundedRectangle(cornerRadius: OverlayRow.radius(m), style: .continuous)
        configuration.label
            .font(size: m.text(24), weight: tint == nil ? .regular : .semibold)
            .lineLimit(1)
            .minimumScaleFactor(OverlayMetrics.give)
            .foregroundStyle(tint == nil ? Theme.ink : Theme.night)
            .padding(.horizontal, OverlayRow.inset(m))
            .frame(maxWidth: .infinity, minHeight: OverlayRow.height(m), alignment: .leading)
            .background(shape.fill(tint ?? .clear))
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
