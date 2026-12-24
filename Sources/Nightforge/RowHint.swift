import AppKit
import SwiftUI

/// What a row does, in one fixed line at the foot of its sheet instead of under every title (the user, 24.12.2026): the rows show their title and
/// their value, and the one the pad's highlight or the mouse is on explains itself. In a place of its own, because a text that unfolded in the row
/// would push the rows below on every step. A warning, a state or something the player has to do is no hint: that stays in the row.

/// Which row speaks. The highlight and the mouse can both be on one; the one that moved last wins.
struct RowHintRule: Equatable {
    private(set) var row: String?
    /// Where the pointer lay when the highlight last moved. Rows scrolling past under it don't count as the mouse.
    private var rested: CGPoint?
    /// What the pointer is on: a row, and in it one of its choices. SwiftUI doesn't always say when a view that goes was left, so
    /// entering another row drops whatever doesn't belong to it.
    private var under: Set<String> = []

    mutating func focus(_ id: String?, pointer: CGPoint) {
        row = id
        rested = pointer
    }

    mutating func hover(_ id: String, inside: Bool, pointer: CGPoint, focused: String?) {
        if inside {
            guard pointer != rested else { return }
            under = under.filter { Self.nested($0, id) }
            under.insert(id)
            row = innermost
        } else {
            under.remove(id)
            if row == id { row = innermost ?? focused }
        }
    }

    /// One is the other, or a choice of it ("options.version.1" of "options.version").
    private static func nested(_ a: String, _ b: String) -> Bool { a == b || a.hasPrefix(b + ".") || b.hasPrefix(a + ".") }

    /// The choice before the row it is in: its id is the longer one.
    private var innermost: String? { under.max { $0.count < $1.count } }

    /// The text for the row: its own, or that of the row a control belongs to ("settings.language.2" is one of "settings.language").
    static func text(for id: String?, in texts: [String: String]) -> String? {
        guard var id else { return nil }
        while true {
            if let text = texts[id] { return text }
            guard let dot = id.lastIndex(of: ".") else { return nil }
            id = String(id[..<dot])
        }
    }
}

@MainActor
final class RowHints: ObservableObject {
    static let shared = RowHints()
    @Published private var rule = RowHintRule()
    @Published private(set) var texts: [String: String] = [:]

    var text: String? { RowHintRule.text(for: rule.row, in: texts) }

    func set(_ id: String, _ text: String?) {
        if texts[id] != text { texts[id] = text }
    }

    func focus(_ id: String?) { rule.focus(id, pointer: NSEvent.mouseLocation) }

    func hover(_ id: String, inside: Bool) {
        var next = rule
        next.hover(id, inside: inside, pointer: NSEvent.mouseLocation, focused: PadFocus.shared.focused)
        if next != rule { rule = next }
    }

    func clear() { rule = RowHintRule() }
}

extension View {
    /// What this row does, for the line at the foot of its sheet (`RowHintFoot`). `id` is the row's `padFocus`; the segments of a choice (`id.0` …)
    /// count as the row. VoiceOver reads it on the row itself. nil: nothing to explain now.
    func rowHint(_ id: String, _ text: String?) -> some View { modifier(RowHintModifier(id: id, text: text)) }

    /// One choice of a control that explains each of its choices. A control that doesn't leaves it to its row's hint.
    @ViewBuilder func rowHint<Value>(_ id: String, choice value: Value, explains: ((Value) -> String?)?) -> some View {
        if let explains { rowHint(id, explains(value)) } else { self }
    }
}

private struct RowHintModifier: ViewModifier {
    let id: String
    let text: String?

    func body(content: Content) -> some View {
        content
            .onContinuousHover { phase in
                if case .active = phase { RowHints.shared.hover(id, inside: true) } else { RowHints.shared.hover(id, inside: false) }
            }
            .onAppear { RowHints.shared.set(id, text) }
            .onChange(of: text) { _, now in RowHints.shared.set(id, now) }
            .accessibilityHint(text ?? "")
    }
}

/// The line at the foot of a sheet: two lines of room, always, so nothing moves when it comes, goes or changes.
struct RowHintFoot: View {
    /// Two lines of its text with the room around them, before the text's scale.
    static let height: CGFloat = 50
    /// How far a long text shrinks before it's cut off.
    static let give: CGFloat = 0.85
    @ObservedObject private var hints = RowHints.shared
    @ObservedObject private var padFocus = PadFocus.shared
    @Environment(\.textScale) private var textScale

    var body: some View {
        let text = hints.text
        ZStack(alignment: .leading) {
            if let text {
                HStack(spacing: 12) {
                    Capsule()
                        .fill(Color(nsColor: BrandArt.seamBlue))
                        .frame(width: 3, height: 26 * textScale)
                    Text(text)
                        .font(size: 12.5)
                        .foregroundStyle(Theme.ink.opacity(0.88))
                        .lineLimit(2)
                        .minimumScaleFactor(Self.give)
                }
                .id(text)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Self.height * textScale)
        .overlay(alignment: .top) {
            Rectangle().fill(.white.opacity(0.1)).frame(height: 1).opacity(text == nil ? 0 : 1)
        }
        .animation(.easeInOut(duration: 0.16), value: text)
        .accessibilityHidden(true)  // the row says it (rowHint)
        .onChange(of: padFocus.focused, initial: true) { _, id in hints.focus(id) }
        .onDisappear { hints.clear() }
    }
}
