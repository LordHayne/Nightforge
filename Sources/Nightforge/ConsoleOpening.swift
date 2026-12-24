import AppKit
import SwiftUI

/// Console mode's opening (ConsoleOpeningPlan): the light draws through the dark, the N comes out of it and goes to its
/// place in the header, the page appears around it. It runs when console mode is switched on and when Nightforge starts in
/// it; any press ends it.
@MainActor
final class ConsoleOpening: ObservableObject {
    static let shared = ConsoleOpening()

    enum Phase: Equatable {
        case none
        /// The night stands before the page; the light and the N once `runs`.
        case showing
        /// The N is on its way to the header, the page comes in.
        case leaving
        /// The way back, before the Mac sleeps.
        case closing
    }

    @Published private(set) var phase = Phase.none
    /// The light has set out: not before the window is where it will be (the start goes into full screen first).
    @Published private(set) var runs = false
    private var ended = -TimeInterval.infinity
    private var closingSince = -TimeInterval.infinity
    private var task: Task<Void, Never>?

    /// The page behind it is there: false while the opening still hides it.
    var arrived: Bool { phase != .showing }

    /// A press belongs to the opening, and a moment longer to the one that ended it.
    var takesPresses: Bool {
        phase != .none || ProcessInfo.processInfo.systemUptime - ended < ConsoleOpeningPlan.pressBelongs
    }

    /// It stands in the dark, waiting for its screen.
    var waits: Bool { phase == .showing && !runs }

    /// `ready`: the window is in place, on a screen that shows its picture. `tvBusy`: that screen is changing it, or went over
    /// it and is about to come back (ScreenSteady). `libraryThere`: there is a page to go to. `stands`: the N is there, for the pad's motors.
    func play(still: Bool, ready: @escaping @MainActor () -> Bool, tvBusy: @escaping @MainActor () -> Bool = { false }, libraryThere: @escaping @MainActor () -> Bool,
              stands arrived: @escaping @MainActor () -> Void = {}, waited: @escaping @MainActor (TimeInterval) -> Void = { _ in }) {
        guard phase == .none else { return }
        phase = .showing
        runs = false
        task = Task {
            let asked = ProcessInfo.processInfo.systemUptime
            while !Task.isCancelled, ConsoleOpeningPlan.waits(for: ProcessInfo.processInfo.systemUptime - asked, ready: ready(), tvBusy: tvBusy()) {
                try? await Task.sleep(for: .milliseconds(50))
            }
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled else { return }
            runs = true
            let begun = ProcessInfo.processInfo.systemUptime
            waited(begun - asked)
            let stands = still ? ConsoleOpeningPlan.stillStands : ConsoleOpeningPlan.stands
            try? await Task.sleep(for: .seconds(min(ConsoleOpeningPlan.metal.to, stands)))
            guard !Task.isCancelled else { return }
            arrived()
            try? await Task.sleep(for: .seconds(max(0, stands - ConsoleOpeningPlan.metal.to)))
            while !Task.isCancelled, !ConsoleOpeningPlan.leaves(after: max(ConsoleOpeningPlan.stands, ProcessInfo.processInfo.systemUptime - begun),
                                                                libraryThere: libraryThere()) {
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard !Task.isCancelled else { return }
            phase = .leaving
            try? await Task.sleep(for: .seconds(still ? ConsoleOpeningPlan.stillOut : ConsoleOpeningPlan.end))
            guard !Task.isCancelled else { return }
            finish()
        }
    }

    /// The same way back, then `sleep` in the dark. A press before that calls it off.
    func close(still: Bool, then sleep: @escaping @MainActor () -> Void) {
        guard phase == .none else { return sleep() }
        phase = .closing
        closingSince = ProcessInfo.processInfo.systemUptime
        task = Task {
            try? await Task.sleep(for: .seconds(still ? ConsoleOpeningPlan.stillOut : ConsoleOpeningPlan.closed))
            guard !Task.isCancelled else { return }
            sleep()
            try? await Task.sleep(for: .seconds(ConsoleOpeningPlan.asleep))
            guard !Task.isCancelled else { return }
            finish()
        }
    }

    /// Any press: straight to the page.
    func skip() {
        guard phase != .none else { return }
        if phase == .closing, ProcessInfo.processInfo.systemUptime - closingSince < ConsoleOpeningPlan.closeHolds { return }
        task?.cancel()
        finish()
    }

    private func finish() {
        task = nil
        ended = ProcessInfo.processInfo.systemUptime
        phase = .none
        runs = false
    }
}

/// The opening over the page, in layers that only move, grow and fade: Core Animation plays them by itself, also while
/// Nightforge is busy reading the library at its start.
struct ConsoleOpeningView: View {
    let metrics: ConsoleMetrics
    @ObservedObject var opening: ConsoleOpening
    @Environment(\.reduceMotion) private var reduceMotion

    var body: some View {
        if opening.phase != .none {
            ZStack {
                Layers(metrics: metrics, phase: opening.phase, runs: opening.runs, still: reduceMotion)
                Color.clear.contentShape(Rectangle()).onTapGesture { opening.skip() }
            }
                .ignoresSafeArea()
                .accessibilityHidden(true)
                .transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: 0.18))))
        }
    }

    private struct Layers: NSViewRepresentable {
        let metrics: ConsoleMetrics
        let phase: ConsoleOpening.Phase
        let runs: Bool
        let still: Bool

        func makeNSView(context: Context) -> ConsoleOpeningLayers { ConsoleOpeningLayers(metrics: metrics) }

        func updateNSView(_ view: ConsoleOpeningLayers, context: Context) {
            view.show(metrics)
            if runs { view.come(still: still) }
            if phase == .leaving { view.leave(still: still) }
            if phase == .closing { view.goDark(still: still) }
        }
    }
}

/// The night, the beam, the seam and the metal N, each one picture. Its geometry is y up, as AppKit's.
final class ConsoleOpeningLayers: NSView {
    /// The N in the middle, in the drawing's units per unit of BrandArt's design (332 × 440).
    static let scale: CGFloat = 0.72
    private static let beamSize = CGSize(width: 1300, height: 90)

    private let night = CALayer()
    private let beam = CALayer()
    private let metal = CALayer()
    private let seam = CALayer()
    private let black = CALayer()
    private(set) var metrics: ConsoleMetrics
    private var came = false
    private var left = false

    init(metrics: ConsoleMetrics) {
        self.metrics = metrics
        super.init(frame: CGRect(origin: .zero, size: metrics.size))
        layer = CALayer()
        wantsLayer = true
        black.backgroundColor = .black
        for part in [night, beam, metal, seam, black] {
            part.actions = ["contents": NSNull(), "position": NSNull(), "bounds": NSNull(), "opacity": NSNull(), "transform": NSNull()]
            layer?.addSublayer(part)
        }
        beam.anchorPoint = CGPoint(x: 1, y: 0.5)
        [beam, metal, seam, black].forEach { $0.opacity = 0 }
        draw()
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ next: ConsoleMetrics) {
        guard next != metrics else { return }
        metrics = next
        draw()
    }

    override func layout() {
        super.layout()
        place()
    }

    private var units: CGFloat { Self.scale * metrics.unit }
    private var markSize: CGSize {
        CGSize(width: (BrandArt.glyphSize.width + 2 * BrandArt.reach) * units, height: (BrandArt.glyphSize.height + 2 * BrandArt.reach) * units)
    }

    private func draw() {
        let pixels = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let origin = CGPoint(x: BrandArt.reach * units, y: BrandArt.reach * units)
        metal.contents = GameBackdrop.picture("console.opening.metal", size: markSize, scale: pixels) {
            BrandArt.drawMark($0, origin: origin, scale: self.units, seam: false, glow: self.units * pixels)
        }
        seam.contents = GameBackdrop.picture("console.opening.seam", size: markSize, scale: pixels) {
            BrandArt.drawSeam($0, origin: origin, scale: self.units, glow: self.units * pixels)
        }
        let beamSize = CGSize(width: Self.beamSize.width * metrics.unit, height: Self.beamSize.height * metrics.unit)
        beam.contents = GameBackdrop.picture("console.opening.beam", size: beamSize, scale: pixels) { Self.drawBeam($0, size: beamSize, unit: self.metrics.unit) }
        night.contents = Self.night(height: (1920 * metrics.size.height / max(metrics.size.width, 1)).rounded())
        place()
    }

    /// Where everything rests, in the view's own points: the view may be a little larger than the page (the safe area).
    private func place() {
        let size = metrics.size
        let top = bounds.height > 0 ? bounds.height : size.height
        night.frame = CGRect(x: 0, y: 0, width: max(bounds.width, size.width), height: top)
        black.frame = night.frame
        let centre = CGPoint(x: size.width / 2, y: top - 520 / 1080 * size.height)
        for part in [metal, seam] {
            part.bounds = CGRect(origin: .zero, size: markSize)
            part.position = centre
        }
        // The seam's lower end, where the beam comes to stand.
        beam.bounds = CGRect(x: 0, y: 0, width: Self.beamSize.width * metrics.unit, height: Self.beamSize.height * metrics.unit)
        beam.position = CGPoint(x: centre.x + (BrandArt.seam.1.x - BrandArt.glyphSize.width / 2) * units,
                                y: centre.y - (BrandArt.seam.1.y - BrandArt.glyphSize.height / 2) * units)
    }

    // MARK: Motion

    private static let direction = CGVector(dx: BrandArt.seam.1.x - BrandArt.seam.0.x, dy: BrandArt.seam.1.y - BrandArt.seam.0.y)
    static var angle: CGFloat { atan2(direction.dy, direction.dx) }
    static var seamLength: CGFloat { hypot(direction.dx, direction.dy) }

    /// The beam at `progress` of its way: from far up at the left along the seam's line, drawing together to its length.
    private func beamTransform(_ progress: CGFloat) -> CATransform3D {
        let away = -1500 * metrics.unit * (1 - progress)
        let length = 1 + (Self.seamLength * units / (Self.beamSize.width * metrics.unit) - 1) * progress
        var transform = CATransform3DMakeTranslation(away * cos(Self.angle), -away * sin(Self.angle), 0)
        transform = CATransform3DRotate(transform, -Self.angle, 0, 0, 1)
        return CATransform3DScale(transform, length, 1, 1)
    }

    /// The N on its way into the header's place, `progress` of it.
    private func journeyTransform(_ progress: CGFloat) -> CATransform3D {
        let top = bounds.height > 0 ? bounds.height : metrics.size.height
        let target = CGPoint(x: metrics.mark.midX, y: top - metrics.mark.midY)
        let scale = 1 + (metrics.mark.height / (BrandArt.glyphSize.height * units) - 1) * progress
        let transform = CATransform3DMakeTranslation((target.x - metal.position.x) * progress, (target.y - metal.position.y) * progress, 0)
        return CATransform3DScale(transform, scale, scale, 1)
    }

    /// The light comes, the N stands.
    func come(still: Bool) {
        guard !came else { return }
        came = true
        let now = CACurrentMediaTime()
        if still {
            for part in [metal, seam] { fade(part, [(0, 0), (ConsoleOpeningPlan.stillIn, 1)], from: now) }
            return
        }
        let plan = ConsoleOpeningPlan.self
        fade(beam, [(plan.beam.from, 0), (plan.beam.from + 0.12, 1), (plan.beam.to - 0.25, 1), (plan.beam.to, 0)], from: now)
        move(beam, over: plan.beam, curve: CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1), from: now, to: beamTransform)
        fade(seam, [(plan.seam.from, 0), (plan.seam.to, 1)], from: now)
        fade(metal, [(plan.metal.from, 0), (plan.metal.to, 1)], from: now)
    }

    /// The N goes to its place, the night opens on the page.
    func leave(still: Bool) {
        guard !left else { return }
        left = true
        let now = CACurrentMediaTime()
        if still {
            for part in [night, metal, seam] { fade(part, [(0, 1), (ConsoleOpeningPlan.stillOut, 0)], from: now) }
            return
        }
        let plan = ConsoleOpeningPlan.self
        for part in [metal, seam] {
            move(part, over: plan.journey, curve: CAMediaTimingFunction(controlPoints: 0.6, 0, 0.1, 1), from: now, to: journeyTransform)
        }
        fade(seam, [(plan.seamOut.from, 1), (plan.seamOut.to, 0)], from: now)
        fade(metal, [(plan.metalOut.from, 1), (plan.metalOut.to, 0)], from: now)
        fade(night, [(plan.nightOut.from, 1), (plan.nightOut.to, 0)], from: now)
    }

    /// The opening the other way round, for the night: the page goes, the light leaves, black.
    func goDark(still: Bool) {
        guard !left else { return }
        left = true
        let now = CACurrentMediaTime()
        let plan = ConsoleOpeningPlan.self
        if still {
            for part in [night, black] { fade(part, [(0, 0), (plan.stillOut, 1)], from: now) }
            return
        }
        fade(night, [(plan.closeNight.from, 0), (plan.closeNight.to, 1)], from: now)
        fade(metal, [(plan.closeMark.from, 0), (plan.closeMark.to, 1), (plan.closeMetal.from, 1), (plan.closeMetal.to, 0)], from: now)
        fade(seam, [(plan.closeMark.from, 0), (plan.closeMark.to, 1), (plan.closeSeam.from, 1), (plan.closeSeam.to, 0)], from: now)
        fade(beam, [(plan.closeBeam.from, 0), (plan.closeBeam.from + 0.1, 1), (plan.closeBeam.to - 0.2, 1), (plan.closeBeam.to, 0)], from: now)
        move(beam, over: plan.closeBeam, curve: CAMediaTimingFunction(controlPoints: 0.7, 0, 0.84, 0), from: now) { self.beamTransform(1 - $0) }
        fade(black, [(plan.closeBlack.from, 0), (plan.closeBlack.to, 1)], from: now)
    }

    private func fade(_ part: CALayer, _ steps: [(TimeInterval, Float)], from begin: CFTimeInterval) {
        guard let last = steps.last, last.0 > 0 else { return }
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.duration = last.0
        animation.keyTimes = ([0] + steps.map { $0.0 / last.0 }).map { NSNumber(value: $0) }
        animation.values = [steps[0].1] + steps.map(\.1)
        animation.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: steps.count)
        animation.beginTime = part.convertTime(begin, from: nil)
        animation.fillMode = .both
        part.opacity = last.1
        part.add(animation, forKey: last.1 > 0 ? "in" : "out")
    }

    private func move(_ part: CALayer, over span: ConsoleOpeningPlan.Span, curve: CAMediaTimingFunction, from begin: CFTimeInterval,
                      to transform: (CGFloat) -> CATransform3D) {
        // Sampled: a rotation and a scale at once don't blend by themselves along a straight line.
        let steps = 24
        let animation = CAKeyframeAnimation(keyPath: "transform")
        animation.values = (0...steps).map { NSValue(caTransform3D: transform(CGFloat($0) / CGFloat(steps))) }
        animation.duration = span.length
        animation.timingFunction = curve
        animation.beginTime = part.convertTime(begin + span.from, from: nil)
        animation.fillMode = .both
        part.transform = transform(1)
        part.add(animation, forKey: "way")
    }

    /// Only for the drawings in tests/ConsoleRenderTest: everything stands as at that moment of its way.
    func stand(beam beamWay: CGFloat? = nil, seam seamShows: Float, metal metalShows: Float, night nightShows: Float, journey: CGFloat = 0) {
        beam.opacity = beamWay == nil ? 0 : 1
        if let beamWay { beam.transform = beamTransform(beamWay) }
        (seam.opacity, metal.opacity, night.opacity) = (seamShows, metalShows, nightShows)
        for part in [metal, seam] { part.transform = journeyTransform(journey) }
    }

    // MARK: Pictures

    /// A line of light, bright at its head on the right, its tail running out to the left.
    private static func drawBeam(_ context: CGContext, size: CGSize, unit: CGFloat) {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let blue = (r: CGFloat(0x2E) / 255, g: CGFloat(0x7A) / 255, b: CGFloat(1))
        for (height, alpha, white) in [(34, 0.10, 0), (18, 0.18, 0), (8, 0.4, 0.2), (3.4, 0.9, 0.6), (1.6, 1, 0.92)] as [(CGFloat, CGFloat, CGFloat)] {
            func colour(_ a: CGFloat) -> CGColor {
                CGColor(colorSpace: space, components: [blue.r + (1 - blue.r) * white, blue.g + (1 - blue.g) * white, 1, a])!
            }
            let gradient = CGGradient(colorsSpace: space, colors: [colour(0), colour(alpha * 0.35), colour(alpha)] as CFArray, locations: [0, 0.6, 1])!
            let thick = height * unit
            context.saveGState()
            // Drawn together at both ends, so the glow is round and not a bar.
            let shape = CGMutablePath()
            shape.move(to: CGPoint(x: 0, y: size.height / 2))
            shape.addQuadCurve(to: CGPoint(x: size.width, y: size.height / 2), control: CGPoint(x: size.width * 0.82, y: size.height / 2 - thick))
            shape.addQuadCurve(to: CGPoint(x: 0, y: size.height / 2), control: CGPoint(x: size.width * 0.82, y: size.height / 2 + thick))
            context.addPath(shape)
            context.clip()
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: 0), options: [])
            context.restoreGState()
        }
    }

    private static var nights: [CGFloat: CGImage] = [:]

    /// The dark behind the N, worked out per pixel: so few steps lie between its colours that a plain gradient shows
    /// rings on a big screen; a touch of noise (less than one step) takes them away.
    private static func night(height: CGFloat) -> CGImage? {
        if let made = nights[height] { return made }
        let wide = 1920, high = max(Int(height), 1)
        var pixels = [UInt8](repeating: 255, count: wide * high * 4)
        let stops: [(at: Float, colour: SIMD3<Float>)] = [(0, [23, 36, 63]), (0.34, [13, 18, 27]), (0.72, [7, 9, 13])]
        let centre = SIMD2<Float>(Float(wide) / 2, Float(high) * 520 / 1080), reach = Float(wide) * 0.62
        var seed: UInt32 = 0x9E37_79B9
        pixels.withUnsafeMutableBufferPointer { out in
            var i = 0
            for y in 0..<high {
                for x in 0..<wide {
                    let dx = Float(x) - centre.x, dy = Float(y) - centre.y
                    let way = (dx * dx + dy * dy).squareRoot() / reach
                    let (from, to) = way < stops[1].at ? (stops[0], stops[1]) : (stops[1], stops[2])
                    let share = min((way - from.at) / (to.at - from.at), 1)
                    seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5
                    let colour = from.colour + (to.colour - from.colour) * share + Float(seed >> 8) / Float(1 << 24)
                    out[i] = UInt8(colour.x); out[i + 1] = UInt8(colour.y); out[i + 2] = UInt8(colour.z)
                    i += 4
                }
            }
        }
        guard let data = CGDataProvider(data: Data(pixels) as CFData),
              let picture = CGImage(width: wide, height: high, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: wide * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                    provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        nights = [height: picture]
        return picture
    }
}
