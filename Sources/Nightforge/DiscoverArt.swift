import AppKit
import Vision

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
        return await ArtworkStore.shared.remoteCover(url, key: key, maxPixelSize: kind == .cover ? 900 : 2560, asks: asks)
    }

    /// Where in a wide picture the eye goes, from 0 (left) to 1: a panel shows only a part of it, a narrow one a tenth, and the
    /// middle is often sky. Found on the Mac by Vision, in a few milliseconds, once per picture.
    @MainActor static func focus(_ card: DiscoverCard, in image: NSImage?) async -> CGFloat {
        guard let key = source(card, .wide)?.key, let picture = pixels(image) else { return 0.5 }
        if let known = found[key] { return known }
        let place = await Task.detached(priority: .userInitiated) { focus(of: picture) }.value
        found[key] = place
        return place
    }

    @MainActor private static var found: [String: CGFloat] = [:]

    /// The middle of the upright strip that draws the most attention.
    static func focus(of picture: CGImage) -> CGFloat {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        guard (try? VNImageRequestHandler(cgImage: picture).perform([request])) != nil,
              let map = (request.results?.first as? VNSaliencyImageObservation)?.pixelBuffer else { return 0.5 }
        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        guard CVPixelBufferGetPixelFormatType(map) == kCVPixelFormatType_OneComponent32Float, let base = CVPixelBufferGetBaseAddress(map) else { return 0.5 }
        let (width, height, row) = (CVPixelBufferGetWidth(map), CVPixelBufferGetHeight(map), CVPixelBufferGetBytesPerRow(map))
        var columns = [Float](repeating: 0, count: width)
        for y in 0..<height {
            let line = (base + y * row).assumingMemoryBound(to: Float.self)
            for x in 0..<width { columns[x] += line[x] }
        }
        return focus(columns, strip: CGFloat(picture.height) * slat / CGFloat(max(picture.width, 1)))
    }

    /// A narrow panel's width to its height.
    static let slat: CGFloat = 0.29

    /// `columns`: how much attention each upright line of the picture gets. `strip`: how much of its width a narrow panel shows.
    static func focus(_ columns: [Float], strip: CGFloat) -> CGFloat {
        let wide = min(max(Int((CGFloat(columns.count) * strip).rounded()), 1), columns.count)
        guard columns.contains(where: { $0 > 0 }) else { return 0.5 }
        let sums = (0...(columns.count - wide)).map { columns[$0..<($0 + wide)].reduce(0, +) }
        let best = sums.max()!
        // As good in several places: the one nearest the middle.
        let middle = CGFloat(sums.count - 1) / 2
        let place = sums.indices.filter { sums[$0] >= best * 0.999 }.min { abs(CGFloat($0) - middle) < abs(CGFloat($1) - middle) }!
        return (CGFloat(place) + CGFloat(wide) / 2) / CGFloat(columns.count)
    }

    /// The picture's size when it fills `frame`, and how far to move it from the middle so that `focus` comes to stand at `at` of
    /// the width – as far as the picture reaches.
    static func fill(_ picture: CGSize, frame: CGSize, focus: CGFloat, at: CGFloat = 0.5) -> (size: CGSize, x: CGFloat) {
        guard picture.width > 0, picture.height > 0 else { return (frame, 0) }
        let scale = max(frame.width / picture.width, frame.height / picture.height)
        let size = CGSize(width: picture.width * scale, height: picture.height * scale)
        let over = size.width - frame.width
        let left = min(max(focus * size.width - at * frame.width, 0), max(over, 0))
        return (size, over / 2 - left)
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
