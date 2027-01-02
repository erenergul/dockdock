import SwiftUI

/// Keep repetitive motion in the compositor. Neither indicator needs a frame
/// clock in the view tree containing the agent, quota and window geometry.
struct ActivityMotion: NSViewRepresentable {
    enum Kind: Equatable {
        case ring
        case sweep(Double)
    }
    let kind: Kind
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduced
    init(_ kind: Kind, color: Color) {
        self.kind = kind
        self.color = color
    }

    func makeNSView(context: Context) -> Indicator { Indicator(frame: .zero) }
    func updateNSView(_ view: Indicator, context: Context) {
        view.apply(kind: kind, color: NSColor(color), reduced: reduced)
    }
    static func dismantleNSView(_ view: Indicator, coordinator: ()) { view.stop() }

    final class Indicator: NSView {
        private let track = CALayer()
        private let moving = CAGradientLayer()
        private var kind: Kind = .ring
        private var tint: NSColor?
        private var reduced = false
        private var size: CGSize = .zero
        private var invalid = true
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func apply(kind: Kind, color: NSColor, reduced: Bool) {
            guard self.kind != kind || tint != color || self.reduced != reduced else { return }
            self.kind = kind
            self.tint = color
            self.reduced = reduced
            invalid = true
            needsLayout = true
        }
        func stop() { moving.removeAllAnimations() }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            invalid = true
            if window == nil { stop() } else { needsLayout = true }
        }
        override func layout() {
            super.layout()
            guard let tint, bounds.width > 0, bounds.height > 0,
                invalid || size != bounds.size
            else { return }
            invalid = false
            size = bounds.size
            wantsLayer = true
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            defer { CATransaction.commit() }
            if track.superlayer == nil {
                layer?.addSublayer(track)
                track.addSublayer(moving)
            }
            stop()
            track.borderWidth = 0
            track.masksToBounds = false
            moving.mask = nil
            moving.locations = nil
            track.frame = bounds
            let rect = track.bounds
            let accent = tint.cgColor
            let dim = tint.withAlphaComponent(0.24).cgColor
            let clear = tint.withAlphaComponent(0).cgColor
            let white = NSColor.white.cgColor
            let animation: CABasicAnimation
            switch kind {
            case .ring:
                let ring = CAShapeLayer()
                ring.frame = rect
                ring.path = CGPath(ellipseIn: rect.insetBy(dx: 1, dy: 1), transform: nil)
                ring.lineWidth = 2
                ring.lineCap = .round
                ring.strokeEnd = 0.74
                ring.strokeColor = white
                ring.fillColor = nil
                track.cornerRadius = rect.height / 2
                track.borderWidth = 2
                track.borderColor = dim
                moving.frame = rect
                moving.type = .conic
                moving.startPoint = CGPoint(x: 0.5, y: 0.5)
                moving.endPoint = CGPoint(x: 1, y: 0.5)
                moving.colors = [tint.withAlphaComponent(0.3).cgColor, accent, white, clear]
                moving.locations = [0, 0.37, 0.74, 1]
                moving.mask = ring
                animation = CABasicAnimation(keyPath: "transform.rotation.z")
                animation.fromValue = 0
                animation.toValue = -2 * Double.pi
                animation.duration = 1
            case .sweep(let offset):
                track.cornerRadius = rect.height / 2
                track.backgroundColor = nil
                track.masksToBounds = true
                moving.frame = CGRect(
                    x: rect.width * 0.19, y: 0, width: rect.width * 0.62, height: rect.height)
                moving.type = .axial
                moving.startPoint = CGPoint(x: 0, y: 0.5)
                moving.endPoint = CGPoint(x: 1, y: 0.5)
                moving.colors = [clear, accent, white, accent, clear]
                animation = CABasicAnimation(keyPath: "position.x")
                animation.fromValue = -0.19 * rect.width
                animation.toValue = 1.19 * rect.width
                animation.duration = 1.65
                animation.timeOffset = offset
            }
            if !reduced && window != nil {
                animation.repeatCount = .infinity
                animation.timingFunction = CAMediaTimingFunction(name: .linear)
                moving.add(animation, forKey: "loop")
            }
        }
    }
}
