// Draws a view off screen, for the series that check what a text size does to it (TextScaleRenderTest, MenuTextTest).
import AppKit
import SwiftUI

let screen = CGSize(width: 1920, height: 1080)

/// What a drawing found out about its dialog.
@MainActor final class Measure: ObservableObject {
    var dialog: CGRect = .zero
}

@MainActor func renderFolder() -> URL? {
    guard let path = ProcessInfo.processInfo.environment["NIGHTFORGE_RENDER_OUT"], !path.isEmpty else { return nil }
    let url = URL(fileURLWithPath: path, isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Draws `content` over the night colour in a 1920 × 1080 window off screen and returns the controls' frames
/// (top left origin) and the dialog's, as measured.
@MainActor func draw<V: View>(_ content: V, scale: CGFloat, dialog: Bool, picture: String,
                              size screen: CGSize = screen, bringing row: String? = nil,
                              focusing focus: String? = nil, then look: (@MainActor () -> Void)? = nil) async -> (controls: [String: CGRect], dialog: CGRect) {
    let measure = Measure()
    let root = ZStack {
        Theme.night
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("root")) } action: { measure.dialog = $0 }
    }
    .frame(width: screen.width, height: screen.height)
    .coordinateSpace(name: "root")
    .font(size: 13)
    .environment(\.textScale, scale)
    .environment(\.reduceMotion, true)
    .preferredColorScheme(.dark)

    let window = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: screen.width, height: screen.height),
                          styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: root)
    host.sizingOptions = []
    window.contentView = host
    window.orderFrontRegardless()
    defer {
        PadFocus.shared.clear()
        window.orderOut(nil)
        window.contentView = nil
    }
    for _ in 0..<12 {
        try? await Task.sleep(for: .milliseconds(40))
        host.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
    }
    // A list only knows the rows in sight: down it goes, as the pad would, until `row` is there.
    if let row, let scroll = scrollView(in: host), let document = scroll.documentView {
        let step = scroll.contentView.bounds.height * 0.45
        for _ in 0..<12 where PadFocus.shared.frames(in: window).keys.allSatisfy({ !$0.hasPrefix(row) }) {
            let y = scroll.contentView.bounds.origin.y + (scroll.contentView.isFlipped ? step : -step)
            scroll.contentView.scroll(to: NSPoint(x: 0, y: min(max(0, y), document.frame.height - scroll.contentView.bounds.height)))
            scroll.reflectScrolledClipView(scroll.contentView)
            try? await Task.sleep(for: .milliseconds(80))
            host.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
        }
    }
    // The pad's highlight on a control, as after a step there, and what `look` wants to read while it's on.
    if let focus {
        PadFocus.shared.focus(focus)
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(40))
            host.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
        }
    }
    look?()
    if let folder = renderFolder(), let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(picture + ".png"))
    }
    var controls: [String: CGRect] = [:]
    for (id, frame) in PadFocus.shared.frames(in: window) {
        controls[id] = CGRect(x: frame.minX, y: screen.height - frame.maxY, width: frame.width, height: frame.height)
    }
    return (controls, measure.dialog)
}

@MainActor private func scrollView(in view: NSView) -> NSScrollView? {
    if let scroll = view as? NSScrollView { return scroll }
    for sub in view.subviews { if let found = scrollView(in: sub) { return found } }
    return nil
}
