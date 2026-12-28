import AppKit

/// The pictures of the stores' games, small and kept like the library's own (`ArtworkStore.remoteCover`). They come from the
/// stores' own picture servers and nowhere else, and none is loaded while a game runs.
enum DiscoverArt {
    enum Kind: String { case cover, wide }

    /// The servers the three stores' answers name.
    static let hosts = ["steamstatic.com", "gog-statics.com", "epicgames.com"]
    static let prefix = "discover."

    static func allowed(_ url: URL) -> Bool {
        guard url.scheme == "https", let host = url.host()?.lowercased() else { return false }
        return hosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// The offer the card stands for, else another store's of the same game.
    static func source(_ card: DiscoverCard, _ kind: Kind) -> (url: URL, key: String)? {
        for offer in [card.lead] + card.offers {
            if let url = kind == .cover ? offer.entry.cover : offer.entry.wide, allowed(url) {
                return (url, prefix + offer.entry.gameID.key + "." + kind.rawValue)
            }
        }
        return nil
    }

    /// `asks`: it may be fetched; else only what's on the Mac.
    static func image(_ card: DiscoverCard, _ kind: Kind, asks: Bool) async -> NSImage? {
        guard let (url, key) = source(card, kind) else { return nil }
        return await ArtworkStore.shared.remoteCover(url, key: key, maxPixelSize: kind == .cover ? 900 : 1600, asks: asks)
    }

    static func pixels(_ image: NSImage?) -> CGImage? { image?.cgImage(forProposedRect: nil, context: nil, hints: nil) }

    /// The same picture soft: behind a sharp cover where a game has no wide one, and behind the page.
    static func soft(_ image: NSImage?, sigma: Double) async -> CGImage? {
        guard let picture = pixels(image) else { return nil }
        return await Task.detached(priority: .userInitiated) { ArtworkStore.blurred(picture, width: 640, sigma: sigma) }.value
    }

    /// What is on the Mac of games no list has any more goes.
    static func keepOnly(_ cards: [DiscoverCard]) {
        let keys = Set(cards.flatMap { card in [Kind.cover, .wide].compactMap { source(card, $0)?.key } })
        Task { await ArtworkStore.shared.removeCovers(prefix: prefix, keeping: keys) }
    }
}
