import SwiftUI

/// Where Home's Play button lies: it stays lit at its station.
struct TourPlaySpot: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

extension View {
    /// Marks Home's Play button for the tour.
    func tourPlaySpot() -> some View { anchorPreference(key: TourPlaySpot.self, value: .bounds) { $0 } }
}

/// The tour over the window, while it shows (LibraryModel.showsTour).
struct TourLayer: View {
    let spot: Anchor<CGRect>?
    @EnvironmentObject private var model: LibraryModel
    /// It waits for console mode's opening to end.
    @ObservedObject private var opening = ConsoleOpening.shared
    @Environment(\.reduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if model.showsTour, let station = model.tourStation {
                GeometryReader { geo in
                    TourOverlay(station: station, symbols: model.padSymbols, controller: model.controllerConnected, size: geo.size,
                                spot: station == .play ? spot.map { geo[$0] } : nil,
                                next: { model.tourPress(.next) }, skip: { model.tourPress(.skip) })
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: model.showsTour ? model.tourStation : nil)
    }
}

/// The dimmed page with the card on it. What it shows comes from outside: the station, the controller and where Play lies.
struct TourOverlay: View {
    let station: TourStation
    let symbols: PadSymbols
    let controller: Bool
    let size: CGSize
    /// Home's Play button, lit at its station.
    var spot: CGRect?
    let next: () -> Void
    let skip: () -> Void
    @Environment(\.textScale) private var textScale

    /// How far down the card stands, as a part of the window; nil for the one at the foot, by the hint line (the drawing 4-tour).
    private var top: CGFloat? {
        switch station {
        case .home, .play: return 0.42
        case .gameMenu, .automatic: return 0.37
        case .settings: return nil
        }
    }

    var body: some View {
        ZStack {
            // The page behind is out of reach: the tour never starts a game, and a click beside the card does nothing.
            Scrim(hole: spot)
                .fill(Color(red: 8 / 255, green: 11 / 255, blue: 16 / 255).opacity(0.6), style: FillStyle(eoFill: true))
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            card
                .id(station)
                .transition(.opacity)
        }
    }

    @ViewBuilder private var card: some View {
        let panel = TourCard(station: station, symbols: symbols, controller: controller, next: next, skip: skip)
            .scaledWidth(480)
        if let top {
            panel
                // Never off the foot of a low window.
                .padding(.top, min(size.height * top, max(0, size.height - 300 * textScale)))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
            panel
                .padding(.trailing, Theme.gutter)
                .padding(.bottom, 96)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
    }
}

/// The window but for the Play button.
private struct Scrim: Shape {
    var hole: CGRect?

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if let hole {
            let around = hole.insetBy(dx: -6, dy: -6)
            path.addPath(Capsule().path(in: around))
        }
        return path
    }
}

/// One station: its title, its line, the dots, and what goes on and what leaves.
struct TourCard: View {
    let station: TourStation
    let symbols: PadSymbols
    let controller: Bool
    let next: () -> Void
    let skip: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            Text(station.title)
                .displayFont(24)
                .accessibilityAddTraits(.isHeader)
            Text(station.text(symbols, controller: controller))
                .font(size: 19)
                .foregroundStyle(Theme.ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                dots
                Spacer(minLength: 16)
                answer(controller ? .pad(symbols.confirm) : .key("↵"), L10n.t("Continue"), press: next)
                    .padding(.trailing, 12)
                answer(controller ? .pad(symbols.back) : .key("esc"), L10n.t("Skip"), press: skip)
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .foregroundStyle(Theme.ink)
        // Glass without the blur: the page behind it is dimmed and still, and nothing redraws it.
        .background {
            GlassBackground(glass: .leaf, shape: shape)
                .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var dots: some View {
        HStack(spacing: 6) {
            ForEach(TourStation.allCases, id: \.self) { each in
                Capsule()
                    .fill(each == station ? Color(nsColor: BrandArt.seamBlue) : Color.white.opacity(0.25))
                    .frame(width: each == station ? 20 : 6, height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.t("Step %ld of %ld", station.rawValue + 1, TourStation.allCases.count))
    }

    private func answer(_ glyph: Hint.Glyph, _ text: String, press: @escaping () -> Void) -> some View {
        Button(action: press) {
            Hint(glyph, text: text)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
