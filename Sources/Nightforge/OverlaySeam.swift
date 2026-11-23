import AppKit
import QuartzCore
import SwiftUI

/// The light seam along the glass leaf's left edge (board „Overlay-Varianten“, 1 · Glasblatt-Leiste): a thin
/// blue line that breathes, and a light running slowly down it. Within the overlay's power budget
/// (docs/ENTWURF-OVERLAY.md, „Das Spiel darf keine Bilder verlieren“): a layer of its own a few points wide,
/// moved by Core Animation in the window server – nothing in the app draws per frame and the rest of the leaf
/// isn't drawn again. It runs only while `running` (the side bar up, Reduce Motion off) and stands still
/// otherwise: the line stays, the light goes.
struct OverlaySeam: NSViewRepresentable {
    var running: Bool
    /// The line's width; the view is wider, for the light and the glow around it.
    var line: CGFloat

    func makeNSView(context: Context) -> OverlaySeamView { OverlaySeamView() }

    func updateNSView(_ view: OverlaySeamView, context: Context) {
        view.lineWidth = line
        view.run(running)
    }
}

final class OverlaySeamView: NSView {
    /// The board's pace: once down the edge in 4.4 s, the line breathing in 2.6.
    static let runSeconds: CFTimeInterval = 4.4
    static let breatheSeconds: CFTimeInterval = 2.6

    private let lineLayer = CALayer()
    private let lightLayer = CAGradientLayer()
    private(set) var running = false
    var lineWidth: CGFloat = 3 {
        didSet { if lineWidth != oldValue { needsLayout = true } }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        let seam = NSColor(red: 0.18, green: 0.48, blue: 1, alpha: 1).cgColor  // NightforgeMark.seamColor
        lineLayer.backgroundColor = seam
        lineLayer.shadowColor = seam
        lineLayer.shadowOpacity = 0.9
        lineLayer.shadowRadius = 5
        lineLayer.shadowOffset = .zero
        lineLayer.opacity = 0.8
        lightLayer.type = .radial
        lightLayer.colors = [NSColor(red: 0.92, green: 0.95, blue: 1, alpha: 1).cgColor,
                             NSColor(red: 0.18, green: 0.48, blue: 1, alpha: 0.6).cgColor,
                             NSColor(red: 0.18, green: 0.48, blue: 1, alpha: 0).cgColor]
        lightLayer.locations = [0, 0.4, 1]
        lightLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        lightLayer.endPoint = CGPoint(x: 1, y: 1)
        lightLayer.isHidden = true
        layer?.addSublayer(lineLayer)
        layer?.addSublayer(lightLayer)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        lineLayer.frame = CGRect(x: (bounds.width - lineWidth) / 2, y: 0, width: lineWidth, height: bounds.height)
        // The glow's shape given, not read from the layer at every frame of its breathing.
        lineLayer.shadowPath = CGPath(rect: lineLayer.bounds, transform: nil)
        lightLayer.bounds = CGRect(x: 0, y: 0, width: bounds.width, height: lightHeight)
        lightLayer.position = CGPoint(x: bounds.midX, y: bounds.height + lightHeight / 2)
        CATransaction.commit()
        if running { start() }  // a new height: the run starts over at its length
    }

    private var lightHeight: CGFloat { max(bounds.height * 0.18, 1) }

    /// On while the side bar is up; off when it goes, so nothing runs behind a closed panel.
    func run(_ on: Bool) {
        guard on != running else { return }
        running = on
        if on { start() } else { stop() }
    }

    private func start() {
        lightLayer.removeAllAnimations()
        lineLayer.removeAllAnimations()
        guard bounds.height > 0 else { return }
        lightLayer.isHidden = false
        let run = CABasicAnimation(keyPath: "position.y")
        run.fromValue = bounds.height + lightHeight / 2  // in from above the top (the view's y grows upward)
        run.toValue = -lightHeight / 2
        run.duration = Self.runSeconds
        run.repeatCount = .infinity
        lightLayer.add(run, forKey: "run")
        let breathe = CABasicAnimation(keyPath: "opacity")
        breathe.fromValue = 0.55
        breathe.toValue = 1
        breathe.duration = Self.breatheSeconds / 2
        breathe.autoreverses = true
        breathe.repeatCount = .infinity
        breathe.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        lineLayer.add(breathe, forKey: "breathe")
    }

    private func stop() {
        lightLayer.removeAllAnimations()
        lineLayer.removeAllAnimations()
        lightLayer.isHidden = true
    }

    /// For the tests: whether anything is moving.
    var animating: Bool { !(lightLayer.animationKeys() ?? []).isEmpty || !(lineLayer.animationKeys() ?? []).isEmpty }
}
