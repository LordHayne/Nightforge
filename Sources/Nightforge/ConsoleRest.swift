import SwiftUI

/// Console mode's rest picture (docs/PLAN-KONSOLENMODUS-0.4.md, H): nobody touched anything for five minutes, so the page
/// goes black but for the time and the N with its light, and they stand somewhere else every little while. It spares a TV's
/// OLED a picture that never changes. Nothing on it moves in between. The screen goes to sleep when macOS is set to.
enum ConsoleRestPlan {
    static let after: TimeInterval = 300
    /// How long the time stands in one place.
    static let stays: TimeInterval = 40
    static let fade: TimeInterval = 1.2
    /// A press that ends it does nothing else (as ConsoleOpeningPlan.pressBelongs).
    static let pressBelongs: TimeInterval = 0.35

    /// `idle`: seconds since anyone touched anything. `free`: since when the page stands with nothing going on – after an
    /// hour's game with the pad the hour doesn't count.
    static func rests(idle: TimeInterval, free: TimeInterval) -> Bool { min(idle, free) >= after }

    /// Where it stands at `step`, as parts of the room there is: spread over the whole screen, and never close to where it
    /// was before (steps of the golden ratio, and of its next of kin for the height).
    static func place(_ step: Int) -> CGPoint {
        func part(_ ratio: Double) -> Double { (0.5 + Double(step) * ratio).truncatingRemainder(dividingBy: 1) }
        return CGPoint(x: part(0.618_034), y: part(0.754_878))
    }
}

@MainActor
final class ConsoleRest: ObservableObject {
    static let shared = ConsoleRest()

    @Published private(set) var on = false
    private(set) var since = Date()
    private var free: TimeInterval?
    private var ended = -TimeInterval.infinity
    /// Told when someone ended it (InputRouter).
    var ends: () -> Void = {}

    var takesPresses: Bool { on || ProcessInfo.processInfo.systemUptime - ended < ConsoleRestPlan.pressBelongs }

    /// The model's look every few seconds. `free`: console mode's page is in front and nothing goes on there.
    func look(free nothingOn: Bool, idle: TimeInterval) {
        let now = ProcessInfo.processInfo.systemUptime
        guard nothingOn else {
            free = nil
            return end()
        }
        let begun = free ?? now
        free = begun
        let rests = ConsoleRestPlan.rests(idle: idle, free: now - begun)
        guard rests != on else { return }
        guard rests else { return end() }
        since = Date()
        on = true
        GameLog.note("Console mode: the page rests")
    }

    /// Someone is there again.
    func end() {
        guard on else { return }
        on = false
        ended = ProcessInfo.processInfo.systemUptime
        ends()
    }
}

struct ConsoleRestView: View {
    let metrics: ConsoleMetrics
    @ObservedObject private var rest = ConsoleRest.shared
    @Environment(\.reduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if rest.on {
                TimelineView(.periodic(from: rest.since, by: ConsoleRestPlan.stays)) { context in
                    let step = Int((context.date.timeIntervalSince(rest.since) / ConsoleRestPlan.stays).rounded())
                    ConsoleRestFace(step: step, metrics: metrics)
                        .animation(.easeInOut(duration: ConsoleRestPlan.fade), value: step)
                }
                .contentShape(Rectangle())
                .onTapGesture { rest.end() }
                // The hand's own movement, not the picture coming up under a pointer that lies still.
                .onContinuousHover { phase in
                    if case .active = phase, InputRouter.mouseIdle < 1 { rest.end() }
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: rest.on ? ConsoleRestPlan.fade : 0.25), value: rest.on)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The black page with the time at its place for `step`.
struct ConsoleRestFace: View {
    let step: Int
    let metrics: ConsoleMetrics

    var body: some View {
        let m = metrics
        GeometryReader { geo in
            let size = CGSize(width: m(420), height: m(260))
            let room = CGSize(width: max(0, geo.size.width - size.width - 2 * m(120)), height: max(0, geo.size.height - size.height - 2 * m(100)))
            let place = ConsoleRestPlan.place(step)
            ZStack(alignment: .topLeading) {
                Color.black
                VStack(spacing: m(34)) {
                    NightforgeMark()
                        .frame(width: m(72), height: m(96))
                    TimelineView(.everyMinute) { context in
                        Text(context.date, format: .dateTime.hour().minute().locale(L10n.locale))
                            .font(size: m.type(92), weight: .light, scales: false)
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                            .fixedSize()
                    }
                }
                .frame(width: size.width, height: size.height)
                .opacity(0.62)
                .offset(x: m(120) + room.width * place.x, y: m(100) + room.height * place.y)
                .id(step)
                .transition(.opacity)
            }
        }
    }
}
