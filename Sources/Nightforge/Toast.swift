import AppKit
import SwiftUI

/// A short message at the bottom of the main window ("Library is up to date"), optionally with
/// one button ("Undo", "Play", "Show"). It goes away by itself: after 2.8 s, or 5 s with a button,
/// and not while the pointer or the pad's highlight is on it. A newer message replaces it. One can carry a note that is
/// still under way ("57 min played · Backing up your save …", AfterPlay): it stays until the note is settled.
@MainActor
final class Toasts: ObservableObject {
    static let shared = Toasts()

    struct Action {
        /// Already translated, like the message.
        let label: String
        let run: () -> Void
    }

    /// What stands beside the message, with its symbol; without one it's under way and has the spinner.
    struct Note: Equatable {
        let text: String
        let symbol: String?
        let good: Bool

        init(_ text: String, symbol: String? = nil, good: Bool = false) {
            (self.text, self.symbol, self.good) = (text, symbol, good)
        }
    }

    struct Toast: Identifiable {
        var id = UUID()
        let message: String
        let action: Action?
        var note: Note?
        /// It waits for its note's next word and doesn't go by itself.
        var stays = false
    }

    @Published private(set) var current: Toast?
    private var hideTask: Task<Void, Never>?
    /// The pointer is on it: it stays until the pointer leaves.
    private var hovering = false

    static let padID = "toast.action"

    func show(_ message: String, action: Action? = nil, note: Note? = nil, stays: Bool = false) {
        var toast = Toast(message: message, action: action, note: note, stays: stays)
        if let current, current.stays, current.message == message {
            toast.id = current.id  // the same line, its note went on: it changes where it stands
        } else {
            hovering = false  // a new message is a new view: the pointer says so again if it's on it
        }
        current = toast
        if stays { hideTask?.cancel() } else { scheduleHide(after: action == nil && note == nil ? 2.8 : 5) }
        // VoiceOver reads it out without moving the focus.
        if let window = NSApp.mainWindow {
            let words = [message, note?.text].compactMap { $0 }.joined(separator: ", ")
            NSAccessibility.post(element: window, notification: .announcementRequested,
                                 userInfo: [.announcement: words, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
    }

    /// Nobody tells a waiting message its note's end any more: it goes.
    func endWaiting() {
        if current?.stays == true { dismiss() }
    }

    /// The button: does its action and closes the message.
    func runAction() {
        guard let action = current?.action else { return }
        dismiss()
        action.run()
    }

    /// The pointer leaves with the message: a view taken away under it never says so, and "the pointer
    /// is on it" then held every later message for good (a click on Undo, then the next message stayed).
    func dismiss() {
        hideTask?.cancel()
        hovering = false
        if PadFocus.shared.focused == Self.padID { PadFocus.shared.clear() }
        current = nil
    }

    func setHovering(_ hovering: Bool) {
        self.hovering = hovering
        if !hovering, let current, !current.stays { scheduleHide(after: 2) }
    }

    private func scheduleHide(after seconds: Double) {
        hideTask?.cancel()
        let id = current?.id
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self, self.current?.id == id else { return }
            // Someone is about to press its button: wait for them.
            if self.hovering || PadFocus.shared.focused == Self.padID {
                self.scheduleHide(after: 1)
            } else {
                self.current = nil
            }
        }
    }
}

/// Where messages show: bottom centre, above the hint bar. Put it over the main window's content. On console mode's pages
/// (`consoleMetrics`) in the size of their hints and clear of their strip.
struct ToastHost: View {
    @ObservedObject private var toasts = Toasts.shared
    @Environment(\.reduceMotion) private var reduceMotion
    @Environment(\.consoleMetrics) private var console
    @Environment(\.textScale) private var textScale

    var body: some View {
        VStack {
            Spacer()
            if let toast = toasts.current {
                ToastView(toast: toast)
                    .environment(\.textScale, console.map { $0.type(21) / 13 } ?? textScale)
                    .id(toast.id)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .padding(.bottom, console.map { $0.foot + $0(18) } ?? 72)
        .frame(maxWidth: .infinity)
        .animation(.easeOut(duration: 0.2), value: toasts.current?.id)
    }
}

private struct ToastView: View {
    let toast: Toasts.Toast

    var body: some View {
        // As wide as the message, up to 560 pt; longer ones wrap onto a second line.
        ViewThatFits(in: .horizontal) {
            pill(oneLine: true)
            pill(oneLine: false)
        }
    }

    private func pill(oneLine: Bool) -> some View {
        HStack(spacing: 12) {
            Text(toast.message)
                .font(size: 13, weight: .medium)
                .foregroundStyle(Theme.ink)
                .lineLimit(oneLine ? 1 : 2)
                .fixedSize(horizontal: oneLine, vertical: true)
                .frame(maxWidth: oneLine || toast.note != nil ? nil : .infinity, alignment: .leading)
                .padding(.vertical, 2)
                .padding(.trailing, toast.action == nil && toast.note == nil ? 6 : 0)
            if let note = toast.note { noteView(note, oneLine: oneLine) }
            if let action = toast.action {
                Button(action: { Toasts.shared.runAction() }) {
                    Text(action.label)
                        .font(size: 12.5, weight: .semibold)
                        .foregroundStyle(Theme.night)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(Theme.ink, in: Capsule())
                }
                .buttonStyle(.plain)
                // ⌘↩ from the keyboard; Return alone stays Play.
                .keyboardShortcut(.return, modifiers: .command)
                .help(action.label + " (⌘↩)")
                .padFocus(Toasts.padID, cornerRadius: 14) { Toasts.shared.runAction() }
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, toast.action == nil ? 10 : 6)
        .padding(.vertical, 6)
        .frame(width: oneLine ? nil : 560)
        .background(GlassBackground(glass: .thick, shape: Capsule()))
        .environment(\.colorScheme, .dark)
        .onHover { Toasts.shared.setHovering($0) }
        .accessibilityElement(children: .contain)
    }

    private func noteView(_ note: Toasts.Note, oneLine: Bool) -> some View {
        HStack(spacing: 8) {
            if let symbol = note.symbol {
                Image(systemName: symbol)
                    .font(size: 13, weight: .semibold)
                    .foregroundStyle(note.good ? Theme.runsGreat : Theme.ink.opacity(0.85))
                    .accessibilityHidden(true)
            } else {
                GlassSpinner(size: 13)
            }
            Text(note.text)
                .font(size: 13, weight: .medium)
                .foregroundStyle(Theme.ink)
                .lineLimit(oneLine ? 1 : 2)
                .fixedSize(horizontal: oneLine, vertical: true)
                .frame(maxWidth: oneLine ? nil : .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
        .padding(.trailing, 6)
    }
}
