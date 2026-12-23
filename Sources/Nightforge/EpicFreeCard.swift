import AppKit
import SwiftUI

/// What the card on Home shows, and the one place that asks Epic. The library model calls `refresh` at the start, when
/// Nightforge comes forward and when Home is reached – never the card, which may not be on screen (a small window, no
/// offer yet). It asks not while a game runs and not more often than `EpicFreeGames.refreshEvery`, and keeps the answer
/// in the caches folder, the covers in the games' art store. Offline, an error, a wrong answer: no card; each outcome is one line in the log.
@MainActor
final class EpicFreeModel: ObservableObject {
    static let shared = EpicFreeModel()

    @Published private(set) var deals = EpicFreeGames.Deals()
    @Published private(set) var covers: [String: NSImage] = [:]

    private var loaded = false
    private var fetching = false
    /// The last line written, so a refresh that skips for the same reason again says nothing twice.
    private var lastLine = ""

    private static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Nightforge/EpicFree", isDirectory: true)
    }
    private static var answerFile: URL { folder.appendingPathComponent("freeGamesPromotions.json") }

    /// For the drawing in tests/EpicCardsRenderTest: cards without asking anyone.
    func showForTest(_ deals: EpicFreeGames.Deals, covers: [String: NSImage]) {
        self.deals = deals
        self.covers = covers
    }

    private func note(_ outcome: EpicFreeGames.Outcome) {
        let line = EpicFreeGames.logLine(outcome)
        guard line != lastLine else { return }
        lastLine = line
        GameLog.note(line)
    }

    /// Shows the cached answer at once, then asks if it's time and no game is running.
    func refresh(gameRunning: Bool) async {
        guard EpicFreeGames.isOn else { deals = .init(); note(.skipped(.switchedOff)); return }
        objectWillChange.send()  // the card is measured against the clock when it draws: coming back redraws it
        if !loaded {
            loaded = true
            if let data = try? Data(contentsOf: Self.answerFile) { show(data) }
        }
        let last = (try? Self.answerFile.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if let skip = EpicFreeGames.skip(on: true, gameRunning: gameRunning, fetching: fetching, lastFetch: last, shown: deals) {
            note(.skipped(skip))
            return
        }
        fetching = true
        defer { fetching = false }
        let request = EpicFreeGames.request()
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession(configuration: .ephemeral).data(for: request) } catch {
            note(.failed(EpicFreeGames.failureKind(error)))
            return
        }
        guard let status = (response as? HTTPURLResponse)?.statusCode, status == 200 else {
            note(.status((response as? HTTPURLResponse)?.statusCode ?? 0))
            return
        }
        guard let json = try? JSONSerialization.jsonObject(with: data), let found = EpicFreeGames.deals(json) else {
            note(.notUnderstood)
            return
        }
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try? data.write(to: Self.answerFile, options: .atomic)
        show(data)
        Self.removeOldCovers()
        lastLine = ""  // an answer is always said, even twice in a row
        note(.asked(country: EpicFreeGames.country(request), now: found.now.count, next: found.next.count))
    }

    private func show(_ data: Data) {
        deals = (try? JSONSerialization.jsonObject(with: data)).flatMap { EpicFreeGames.deals($0) } ?? .init()
        Task { await loadCovers() }
    }

    /// The covers live in the games' art store (ArtworkStore): small, on disk and in memory like theirs.
    nonisolated static let coverPrefix = "epicfree."
    nonisolated static func coverKey(_ offer: EpicFreeGames.Offer) -> String {
        coverPrefix + String(offer.id.filter { $0.isLetter || $0.isNumber }.prefix(40)) + "_cover"
    }

    /// Covers are asked for the offers free now and the one with its own card; whatever has run out leaves the store.
    private func loadCovers() async {
        let shown = deals.now + [EpicFreeGames.upcomingCard(deals)].compactMap { $0 }
        await ArtworkStore.shared.removeCovers(prefix: Self.coverPrefix, keeping: Set(shown.map(Self.coverKey)))
        for offer in shown { await loadCover(offer) }
    }

    private func loadCover(_ offer: EpicFreeGames.Offer) async {
        // The same hosts as before: https on Epic's own (EpicFreeGames.image already chose the address by that).
        guard covers[offer.id] == nil, let url = offer.image, url.scheme == "https", (url.host ?? "").hasSuffix(".epicgames.com") else { return }
        if let image = await ArtworkStore.shared.remoteCover(url, key: Self.coverKey(offer), maxPixelSize: 360, timeout: EpicFreeGames.timeout) {
            covers[offer.id] = image
        }
    }

    /// The first version kept its covers in its own folder; the file is named, nothing else is looked at.
    private static func removeOldCovers() {
        let fm = FileManager.default
        for name in (try? fm.contentsOfDirectory(atPath: folder.path)) ?? [] where name.hasPrefix("cover-") && name.hasSuffix(".jpg") {
            try? fm.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}

/// Where the cards may stand on Home, as plain functions of the window and the text size. The stage's covers end at
/// `top + height` (HomeStage), its title lies under them; the cards stand at the foot on the right and never run into them.
enum EpicFreeLayout {
    static let width: CGFloat = 330
    static let bottomMargin: CGFloat = 20
    static let spacing: CGFloat = 8
    /// Both cards with the gap between them are 218 pt high at text size 1 and grow by up to 290 pt per unit of text size
    /// (wrapped lines): measured at 1, 1.18, 1.35 and 1.6 with tests/EpicCardsRenderTest, which keeps this a ceiling.
    static func stackHeight(textScale: CGFloat) -> CGFloat { 218 + 290 * (max(textScale, 1) - 1) }
    /// The first card alone at its tallest: a title on two lines, the "Next:" line, and the date on two lines where the card is
    /// too narrow for "Free until Thursday, 24 December" (beside the cover: 86 pt less than the card). Measured by the same test.
    static func firstHeight(textScale: CGFloat, width: CGFloat) -> CGFloat {
        let scale = max(textScale, 1)
        return (width >= 86 + 212 * scale ? 146 : 161) + 125 * (scale - 1)
    }

    /// Where the stage's covers end, and its title (arrows and a label centred at 0.64 of the window).
    static func stageBottom(windowHeight: CGFloat) -> CGFloat {
        let height = max(240, min(480, windowHeight - 150))
        return max(16, (windowHeight - height - 110) / 2) + height
    }
    /// The line under the covers: arrows and a label, about 320 pt wide, 34 high, centred at 0.64 of the window, 62 pt under the covers.
    static func titleBottom(windowHeight: CGFloat) -> CGFloat { stageBottom(windowHeight: windowHeight) + 62 + 17 }

    /// Where the line under the covers ends on the right.
    static func titleRight(windowWidth: CGFloat) -> CGFloat { windowWidth * 0.64 + 160 }

    /// The first card gives up a little width where that keeps it clear of the arrow under the covers, as in an ordinary
    /// window on a 14-inch MacBook; its text still stands on the same lines.
    static let narrowest: CGFloat = 280
    static func firstWidth(window: CGSize, gutter: CGFloat = Theme.gutter) -> CGFloat {
        let room = window.width - gutter - titleRight(windowWidth: window.width) - 16
        return room >= narrowest ? min(width, room) : width
    }

    /// Whether the first card has room under the covers, and under their title where it reaches that far to the left. Decided by
    /// the room itself: a fixed least height of 720 hid the offer in every window that was not full screen (23.12.).
    static func showsFirst(window: CGSize, textScale: CGFloat, gutter: CGFloat = Theme.gutter) -> Bool {
        let width = firstWidth(window: window, gutter: gutter)
        let top = window.height - bottomMargin - firstHeight(textScale: textScale, width: width)
        // Beside the title the covers above the card are the far ones, which end well before the front one: no gap needed.
        guard titleRight(windowWidth: window.width) > window.width - gutter - width else { return top >= stageBottom(windowHeight: window.height) }
        return top >= titleBottom(windowHeight: window.height) + 8
    }

    /// No second card in a window lower than this.
    static let minimumWindowHeight: CGFloat = 720

    /// Whether the second card has room above the first. Not in a small window nor with large text (a TV's 1.35 / 1.6):
    /// then the first card alone stays, with its "Next:" line.
    static func showsSecond(window: CGSize, textScale: CGFloat, gutter: CGFloat = Theme.gutter) -> Bool {
        guard window.height >= minimumWindowHeight else { return false }
        let top = window.height - bottomMargin - stackHeight(textScale: textScale)
        // The title under the covers only matters where the cards reach under it.
        let cardLeft = window.width - gutter - width
        let limit = titleRight(windowWidth: window.width) > cardLeft ? titleBottom(windowHeight: window.height) : stageBottom(windowHeight: window.height)
        return top >= limit + 8
    }

    /// The pad's ids, from the top: the first card is where the highlight starts (`preferred`).
    static let firstID = "home.epicFree"
    static let nextID = "home.epicFree.next"
    static func padIDs(second: Bool) -> [String] { second ? [firstID, nextID] : [firstID] }
}

/// Small cards at the foot of Home: the week's free game with its end and a button to its page; under it, when there is
/// room, the next offer, quieter. Not there when there is no offer.
struct EpicFreeCard: View {
    @ObservedObject private var free = EpicFreeModel.shared
    @Environment(\.textScale) private var textScale
    var window: CGSize
    /// Only for the drawings in tests/EpicCardsRenderTest: decides instead of the rule.
    var forceSecond: Bool?

    var body: some View {
        // Against the clock at the time of drawing: an ended offer is not shown as free, a started one is.
        let deals = EpicFreeGames.current(free.deals)
        let upcoming = EpicFreeGames.upcomingCard(deals)
        let second = upcoming != nil && (forceSecond ?? EpicFreeLayout.showsSecond(window: window, textScale: textScale))
        VStack(alignment: .leading, spacing: EpicFreeLayout.spacing) {
            if let offer = deals.now.first {
                card(offer, next: EpicFreeGames.nextLine(deals, secondCardShown: second))
                if second, let upcoming { upcomingCard(upcoming) }
            }
        }
        .frame(width: second ? EpicFreeLayout.width : EpicFreeLayout.firstWidth(window: window), alignment: .leading)
        .padZone(.extra)  // right from the game's buttons reaches it, left or up goes back (PadRules.homeSideways)
    }

    private func cover(_ offer: EpicFreeGames.Offer, width: CGFloat, height: CGFloat) -> some View {
        Group {
            if let cover = free.covers[offer.id] {
                Image(nsImage: cover).resizable().scaledToFill()
            } else {
                Color.white.opacity(0.06)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func card(_ offer: EpicFreeGames.Offer, next: EpicFreeGames.Offer?) -> some View {
        HStack(spacing: 12) {
            cover(offer, width: 54, height: 72)
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.t("Free on Epic"))
                    .font(size: 11, weight: .semibold)
                    .foregroundStyle(Theme.muted)
                Text(offer.title)
                    .font(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                Text(L10n.t("Free until %@", Self.day(offer.end)))
                    .font(size: 12, weight: .medium)
                    .foregroundStyle(Theme.muted)
                if let next {
                    Text(L10n.t("Next: %@", next.label))
                        .font(size: 11, weight: .medium)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                if let page = offer.page {
                    Button(L10n.t("Open in Epic Store")) { NSWorkspace.shared.open(page) }
                        .buttonStyle(GlassTextButtonStyle(small: true))
                        .padFocus(EpicFreeLayout.firstID, cornerRadius: 17, preferred: true, activate: { NSWorkspace.shared.open(page) })
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(GlassBackground(glass: .regular, shape: RoundedRectangle(cornerRadius: 16, style: .continuous)))
        .accessibilityElement(children: .contain)
    }

    /// The next offer: the same look, quieter (a smaller cover, no price pressure), and always with the day it starts.
    private func upcomingCard(_ offer: EpicFreeGames.Offer) -> some View {
        HStack(spacing: 10) {
            cover(offer, width: 40, height: 54)
            VStack(alignment: .leading, spacing: 3) {
                Text(Self.heading(for: offer))
                    .font(size: 11, weight: .semibold)
                    .foregroundStyle(Theme.muted)
                Text(offer.title)
                    .font(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.ink.opacity(0.85))
                    .lineLimit(2)
                Text(L10n.t("Free from %@", Self.day(offer.start)))
                    .font(size: 11, weight: .medium)
                    .foregroundStyle(Theme.muted)
                if let page = offer.page {
                    Button(L10n.t("Open in Epic Store")) { NSWorkspace.shared.open(page) }
                        .buttonStyle(GlassTextButtonStyle(small: true))
                        .padFocus(EpicFreeLayout.nextID, cornerRadius: 17, activate: { NSWorkspace.shared.open(page) })
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(GlassBackground(glass: .regular, shape: RoundedRectangle(cornerRadius: 14, style: .continuous)))
        .opacity(0.92)
        .accessibilityElement(children: .contain)
    }

    static func heading(for offer: EpicFreeGames.Offer, now: Date = Date()) -> String {
        EpicFreeGames.upcomingHeading(start: offer.start, now: now) == .nextWeek ? L10n.t("Next week") : L10n.t("Free soon")
    }

    /// "Thursday, 17 December", in the app's language.
    static func day(_ date: Date, german: Bool = AppLanguage.current.resolved == .german) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: german ? "de_DE" : "en_US")
        formatter.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        return formatter.string(from: date)
    }
}
