import SwiftUI

/// A game's page in console mode: the first screen as on Home – the picture, the name, one line, the button – with the game's
/// pictures where the covers stand, and Options and More beside Play. What the page says besides comes further down:
/// what the game is, its numbers, its store and version, what is set for it. Something that stands in the game's way or
/// wants a decision stays on the first screen (GameDetail.asks).
struct ConsoleGamePage: View {
    let game: Game
    let metrics: ConsoleMetrics
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var focus = PadFocus.shared
    @Environment(\.reduceMotion) private var reduceMotion

    /// The header's and Home's own heights: the button stands on both pages at the same place.
    static func headHeight(_ m: ConsoleMetrics) -> CGFloat { m(484) }
    static func pictureHeight(_ m: ConsoleMetrics) -> CGFloat { m(180) }

    var body: some View {
        let m = metrics
        let info = model.info(for: game).flatMap { GameAboutSection.hasContent($0) ? $0 : nil }
        let reported = game.platform == .windows ? model.macSources.entry(for: game) : nil
        let sources = game.platform == .windows && (info != nil || reported != nil)
        // The rest of Nightforge's own texts, at the couch's size.
        let scale = m.type(20) / 13
        GeometryReader { geo in
            let slack = max(0, geo.size.height - m(970)) / 2
            ScrollViewReader { scroll in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        ConsoleHero(game: game, role: game.isInstalled && game.lastPlayed != nil ? .played : .next, metrics: m, onPage: true)
                            .frame(minHeight: Self.headHeight(m), alignment: .bottomLeading)
                            .padding(.top, slack)
                            .id("head")
                        VStack(alignment: .leading, spacing: m(36)) {
                            if let info, !info.screenshots.isEmpty {
                                ScreenshotStrip(game: game, screenshots: info.screenshots, height: Self.pictureHeight(m))
                                    .environment(\.textScale, scale)
                                    .padding(.top, m(84))
                            }
                            more(scroll, info: info)
                                .padding(.top, info?.screenshots.isEmpty == false ? 0 : m(84))
                        }
                        VStack(alignment: .leading, spacing: m(48)) {
                            if let info {
                                GameAboutSection(game: game, info: info, showsPictures: false)
                            }
                            HStack(alignment: .top, spacing: m(60)) {
                                GameDetail(game: game, compact: false, part: .rest)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if game.install != .inStore { ThisGameCard(game: game) }
                            }
                            if sources {
                                MacSourcesSection(game: game, entry: reported, narrow: false)
                            }
                        }
                        .environment(\.textScale, scale)
                        .padding(.top, m(30))
                        .id("about")
                    }
                    .padding(.horizontal, m.side)
                    .padding(.bottom, m.foot + m(40))
                    .background(alignment: .top) {
                        // The picture goes dark as the page comes up: a gradient that scrolls along, no blur.
                        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: Theme.night.opacity(0.92), location: 0.42),
                                               .init(color: Theme.night.opacity(0.96), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                            .padding(.top, geo.size.height * 0.62)
                            .padding(.bottom, -400)
                            .allowsHitTesting(false)
                    }
                }
                .mask {
                    VStack(spacing: 0) {
                        // What goes up fades out under the header rather than being cut there.
                        LinearGradient(stops: [.init(color: .clear, location: 0.4), .init(color: .black, location: 1)], startPoint: .top, endPoint: .bottom)
                            .frame(height: m(90))
                        Rectangle()
                        // And is gone before the hints: words under words can't be read.
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: m(50))
                        Color.clear.frame(height: m(80))
                    }
                }
                .onChange(of: focus.focused) { _, id in
                    // Back up on one of the first screen's buttons: all of it, not just as far as the button needs.
                    if let id, ConsoleSurface.onFirstScreen(id) {
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.34)) { scroll.scrollTo("head", anchor: .top) }
                    } else {
                        PadFocus.shared.reveal(id, top: m(80), bottom: m.foot + m(50))  // clear of the header and of the hints
                    }
                }
            }
        }
        .id(game.id)
        .task(id: game.id) { await model.askInfo(for: game) }
    }

    /// The first thing under the fold, its title still in sight: A (or a click) brings it up.
    private func more(_ scroll: ScrollViewProxy, info: GameInfo?) -> some View {
        let open = { withAnimation(reduceMotion ? nil : .smooth(duration: 0.4)) { scroll.scrollTo("about", anchor: .top) } }
        return Button(action: open) {
            HStack(spacing: metrics(14)) {
                Text(info == nil ? L10n.t("Details") : L10n.t("About the game"))
                    .font(size: metrics.type(24), weight: .bold)
                    .foregroundStyle(Theme.ink.opacity(0.88))
                Image(systemName: "chevron.down")
                    .font(size: metrics(18), weight: .bold, scales: false)
                    .foregroundStyle(Theme.muted)
            }
            .modifier(ConsoleRingRoom(metrics: metrics))
        }
        .buttonStyle(.plain)
        .padFocus("detail.below", cornerRadius: metrics(16), activate: open)
        .padding(.horizontal, -metrics(ConsoleRingRoom.side))
    }
}

/// A quiet button beside Play: a word on glass.
struct ConsoleSideButton: View {
    let title: String
    let id: String
    let metrics: ConsoleMetrics
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(size: metrics.type(25), weight: .semibold)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .padding(.horizontal, metrics(34))
                .frame(height: metrics(68))
        }
        .buttonStyle(GlassButtonStyle(shape: Capsule()))
        .fixedSize()
        .padFocus(id, cornerRadius: metrics(34), activate: action)
    }
}
