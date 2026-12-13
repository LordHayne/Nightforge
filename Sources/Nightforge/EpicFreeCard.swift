import AppKit
import SwiftUI

/// What the card on Home shows, and the one place that asks Epic. It asks when Home appears, not while a game
/// runs, not more often than `EpicFreeGames.refreshEvery`, and keeps the answer and the cover in the caches
/// folder. Offline, an error, a wrong answer: no card, no word about it.
@MainActor
final class EpicFreeModel: ObservableObject {
    static let shared = EpicFreeModel()

    @Published private(set) var deals = EpicFreeGames.Deals()
    @Published private(set) var covers: [String: NSImage] = [:]

    private var loaded = false
    private var fetching = false

    private static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Nightforge/EpicFree", isDirectory: true)
    }
    private static var answerFile: URL { folder.appendingPathComponent("freeGamesPromotions.json") }

    /// Shows the cached answer at once, then asks if it's time and no game is running.
    func refresh(gameRunning: Bool) async {
        guard EpicFreeGames.isOn else { deals = .init(); return }
        if !loaded {
            loaded = true
            if let data = try? Data(contentsOf: Self.answerFile) { show(data) }
        }
        let last = (try? Self.answerFile.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        guard !gameRunning, !fetching, EpicFreeGames.shouldFetch(lastFetch: last, shown: deals) else { return }
        fetching = true
        defer { fetching = false }
        guard let (data, response) = try? await URLSession(configuration: .ephemeral).data(for: EpicFreeGames.request()),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data), EpicFreeGames.deals(json) != nil
        else { return }
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try? data.write(to: Self.answerFile, options: .atomic)
        show(data)
    }

    private func show(_ data: Data) {
        deals = (try? JSONSerialization.jsonObject(with: data)).flatMap { EpicFreeGames.deals($0) } ?? .init()
        for offer in deals.now { Task { await loadCover(offer) } }
    }

    private func loadCover(_ offer: EpicFreeGames.Offer) async {
        guard covers[offer.id] == nil, let url = offer.image else { return }
        let file = Self.folder.appendingPathComponent("cover-" + String(offer.id.filter { $0.isLetter || $0.isNumber }.prefix(40)) + ".jpg")
        var data = try? Data(contentsOf: file)
        if data == nil {
            var request = URLRequest(url: url, timeoutInterval: EpicFreeGames.timeout)
            request.httpShouldHandleCookies = false
            if let (body, response) = try? await URLSession(configuration: .ephemeral).data(for: request),
               (response as? HTTPURLResponse)?.statusCode == 200 {
                try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
                if let small = ArtworkStore.decode(body, maxPixelSize: 360), let tiff = small.tiffRepresentation,
                   let jpeg = NSBitmapImageRep(data: tiff)?.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) {
                    try? jpeg.write(to: file, options: .atomic)
                    data = jpeg
                }
            }
        }
        if let data, let image = NSImage(data: data) { covers[offer.id] = image }
    }
}

/// A small card at the foot of Home: the week's free game, with its end and a button to its page. Not there
/// when there is no offer.
struct EpicFreeCard: View {
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var free = EpicFreeModel.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let offer = free.deals.now.first {
                card(offer)
            }
        }
        .frame(width: 330, alignment: .leading)
        .padZone(.extra)  // right from the game's buttons reaches it, left or up goes back (PadRules.homeSideways)
        .task { await free.refresh(gameRunning: !model.running.isEmpty) }
    }

    private func card(_ offer: EpicFreeGames.Offer) -> some View {
        HStack(spacing: 12) {
            Group {
                if let cover = free.covers[offer.id] {
                    Image(nsImage: cover).resizable().scaledToFill()
                } else {
                    Color.white.opacity(0.06)
                }
            }
            .frame(width: 54, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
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
                if let next = free.deals.next.first {
                    Text(L10n.t("Next: %@", next.title))
                        .font(size: 11, weight: .medium)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                Button(L10n.t("Open in Epic Store")) { NSWorkspace.shared.open(offer.page) }
                    .buttonStyle(GlassTextButtonStyle(small: true))
                    .padFocus("home.epicFree", cornerRadius: 17, activate: { NSWorkspace.shared.open(offer.page) })
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(GlassBackground(glass: .regular, shape: RoundedRectangle(cornerRadius: 16, style: .continuous)))
        .accessibilityElement(children: .contain)
    }

    /// "Thursday, 17 December", in the app's language.
    static func day(_ date: Date, german: Bool = AppLanguage.current.resolved == .german) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: german ? "de_DE" : "en_US")
        formatter.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        return formatter.string(from: date)
    }
}
