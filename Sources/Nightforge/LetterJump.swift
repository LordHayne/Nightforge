import SwiftUI

/// The library by name, from one initial letter to the next with the pad: R3 held, then the d-pad or
/// the left stick (docs/ENTWURF-CONTROLLER.md). R3 alone had no job in Nightforge (only L3 + R3
/// together open the overlay), and holding it leaves the left thumb on the d-pad.
enum LetterIndex {
    /// The bar's marks, in the order the library shows them: digits and signs first.
    static let marks = ["#"] + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map(String.init)

    /// Letters Unicode doesn't take apart into a plain one, filed where the Mac's name order has them.
    private static let joined: [Character: String] = ["Ø": "O", "Æ": "A", "Œ": "O", "Ł": "L", "Đ": "D"]

    /// The mark a name stands under: its first letter without accents ("Ärger" is A), "#" for anything
    /// else. The whole name counts, "The Forest" is under T: the grid sorts it there too.
    static func mark(of name: String) -> String {
        guard let first = name.trimmingCharacters(in: .whitespacesAndNewlines).first else { return "#" }
        let plain = String(first).folding(options: [.diacriticInsensitive, .widthInsensitive], locale: nil).uppercased()
        guard let letter = plain.first else { return "#" }
        if let joined = joined[letter] { return joined }
        return letter.isASCII && letter.isLetter ? String(letter) : "#"
    }

    /// Where `delta` (-1 the letter before, 1 the one after) leads from `selected`: the first game
    /// under that letter. `order`: the games as the grid shows them. Letters without games are skipped,
    /// as only what's there has a place. Nil past the first or last letter.
    static func target(from selected: Int, delta: Int, order: [Int], name: (Int) -> String) -> Int? {
        // The grid's runs of one mark, each by its first game.
        var runs: [(mark: String, first: Int)] = []
        var current: Int?
        for index in order {
            let mark = mark(of: name(index))
            if runs.last?.mark != mark { runs.append((mark, index)) }
            if index == selected { current = runs.count - 1 }
        }
        guard let current else { return order.first }
        let next = current + delta.signum()
        return delta != 0 && runs.indices.contains(next) ? runs[next].first : nil
    }

    /// Letters make sense where the grid is in name order: not in another order, nor over a search's hits.
    static func offered(route: Route, sort: LibraryFilters.Sort, search: String) -> Bool {
        route == .library && sort == .name && Search.key(search).isEmpty
    }
}

/// Whose R3 is held for the letters, while it is.
@MainActor
final class LetterJump: ObservableObject {
    static let shared = LetterJump()

    @Published private(set) var holder: ObjectIdentifier?

    var isHeld: Bool { holder != nil }

    func press(_ pad: ObjectIdentifier) { holder = pad }

    /// `pad` let go of R3; another pad's release leaves the holder's alone.
    func release(_ pad: ObjectIdentifier) {
        if holder == pad { holder = nil }
    }

    func cancel() {
        if holder != nil { holder = nil }
    }
}

extension LibraryModel {
    var offersLetterJump: Bool {
        !showsFirstStart && LetterIndex.offered(route: route, sort: filters.sort, search: searchText)
    }

    /// The selection to the letter before or after. False where there's none that way.
    @discardableResult
    func jumpLetter(_ delta: Int) -> Bool {
        guard let next = LetterIndex.target(from: selectedIndex, delta: delta, order: gridLayout.order, name: { games[$0].name })
        else { return false }
        selectedIndex = next
        return true
    }
}

/// A narrow A–Z strip at the right edge, only while R3 is held: where you are in the accent colour,
/// letters without a game faint.
struct LetterBar: View {
    @EnvironmentObject private var model: LibraryModel
    @ObservedObject private var jump = LetterJump.shared
    @Environment(\.reduceMotion) private var reduceMotion
    @Environment(\.textScale) private var textScale

    var body: some View {
        let shows = jump.isHeld && model.offersLetterJump
        ZStack {
            if shows { strip.transition(.opacity) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        .padding(.trailing, max(8, Theme.gutter / 2 - 13))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: shows)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var strip: some View {
        let present = Set(model.gridLayout.order.map { LetterIndex.mark(of: model.games[$0].name) })
        let here = model.selected.map { LetterIndex.mark(of: $0.name) }
        return GeometryReader { geo in
            // As large as the texts are (a TV's, "Larger text"); a short window packs the letters closer rather than cutting
            // the alphabet off.
            let height = min(17 * textScale, max(9, (geo.size.height - 180) / CGFloat(LetterIndex.marks.count)))
            VStack(spacing: 0) {
                ForEach(LetterIndex.marks, id: \.self) { mark in
                    let selected = mark == here
                    Text(mark)
                        .font(size: min(11, height / textScale - 2), weight: selected ? .bold : .medium)
                        .foregroundStyle(selected ? Theme.night : Theme.ink.opacity(present.contains(mark) ? 0.85 : 0.25))
                        .frame(width: 20 * textScale, height: height)
                        .background { if selected { Capsule().fill(Theme.sodium) } }
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 3)
            .background(GlassBackground(glass: .regular, shape: Capsule()))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        }
        .frame(width: 20 * textScale + 6)
    }
}
