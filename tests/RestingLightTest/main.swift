// The light on the page behind a game stands still once the game covers it: tests/RestingLightTest/run.sh.
// SwiftUI doesn't say whether an animation still runs, so this measures the main thread's own time: with the light on, and after it.
import AppKit
import SwiftUI

@MainActor final class Light: ObservableObject { @Published var moving = true }

struct Page<Mark: View>: View {
    @ObservedObject var light: Light
    @ViewBuilder let mark: (Bool) -> Mark
    var body: some View {
        mark(light.moving)
            .frame(width: 420, height: 380)
            .background(Theme.night)
    }
}

@MainActor func busy(for seconds: Double) async -> Double {
    func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1e9 }
    let start = now()
    try? await Task.sleep(for: .seconds(seconds))
    return (now() - start) / seconds
}

/// One light on a page of its own, on the screen (or nothing is drawn) and not to be seen.
@MainActor func measure<Mark: View>(_ name: String, @ViewBuilder mark: @escaping (Bool) -> Mark) async -> Bool {
    let light = Light()
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 420, height: 380), styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.ignoresMouseEvents = true
    window.alphaValue = 0.01
    window.contentView = NSHostingView(rootView: Page(light: light, mark: mark))
    window.orderFrontRegardless()
    try? await Task.sleep(for: .seconds(1.5))
    let on = await busy(for: 2)
    light.moving = false
    try? await Task.sleep(for: .seconds(1.2))  // the line's own fade is over
    let off = await busy(for: 2)
    window.orderOut(nil)
    let words = String(format: "%@: %.1f %% of a core with the light, %.1f %% at rest", name, on * 100, off * 100)
    guard on >= 0.005 else {
        print("✓ not judged, macOS drew nothing (display off?) – \(words)")
        return true
    }
    let rests = off < on * 0.25
    print((rests ? "✓ " : "✗ the light goes on behind the game – ") + words)
    return rests
}

@main struct RestingLightTest {
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in
            let seam = await measure("the N's seam") { BrandMark(moving: $0) }
            let line = await measure("the line under the name") { GlideLine(moving: $0) }
            exit(seam && line ? 0 : 1)
        }
        app.run()  // the app's own loop: without it SwiftUI draws as fast as it can, moving or not
    }
}
