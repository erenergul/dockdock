import SwiftUI

/// A set of blades with similar wave phases can share one texture. Animate
/// the cached groups around their roots, keeping the background still.
struct KelpScene: NSViewRepresentable {
    func makeNSView(context: Context) -> Water { Water(frame: .zero) }
    func updateNSView(_ nsView: Water, context: Context) {}
    static func dismantleNSView(_ nsView: Water, coordinator: ()) { nsView.clear() }

    final class Water: NSView {
        override var isFlipped: Bool { true }
        private var rendered = CGSize.zero
        private var scale = 0.0
        private let base = CAGradientLayer()
        func clear() {
            base.sublayers = nil
            rendered = .zero
        }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window == nil { clear() } else { needsLayout = true }
        }
        override func viewDidChangeBackingProperties() {
            super.viewDidChangeBackingProperties()
            needsLayout = true
        }
        override func layout() {
            super.layout()
            guard let window, bounds.width > 0, bounds.height > 0,
                bounds.size != rendered || scale != window.backingScaleFactor
            else { return }
            wantsLayer = true
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            defer { CATransaction.commit() }
            if base.superlayer == nil { layer?.addSublayer(base) }
            clear()
            rendered = bounds.size
            scale = window.backingScaleFactor
            base.frame = bounds
            base.masksToBounds = true
            let palette = Theme.kelp.palette.map { NSColor($0) }
            base.colors = [
                NSColor.clear.cgColor, palette[1].withAlphaComponent(0.42).cgColor, palette[0].cgColor,
            ]
            base.startPoint = CGPoint(x: 0.5, y: 0)
            base.endPoint = CGPoint(x: 0.5, y: 1)
            let w = bounds.width
            let h = bounds.height
            let scene = SceneDrawing(width: w, height: h, time: 0)
            let phases = 6
            let period = 2 * Double.pi
            let paths = (0..<(2 * phases)).map { _ in CGMutablePath() }
            for i in 0..<Int(w / 7) {
                let x = w * scene.noise(i + 90)
                let length = h * (0.22 + scene.noise(i + 13) * 0.66)
                let group = Int((x * 0.04).truncatingRemainder(dividingBy: period) * Double(phases) / period)
                let path = paths[group * 2 + i % 2]
                path.move(to: CGPoint(x: x, y: h))
                path.addQuadCurve(
                    to: CGPoint(x: x, y: h - length), control: CGPoint(x: x - 8, y: h - length * 0.55))
                path.addQuadCurve(
                    to: CGPoint(x: x + 4, y: h), control: CGPoint(x: x + 4, y: h - length * 0.42))
                path.closeSubpath()
            }
            let start = CACurrentMediaTime()
            for (group, path) in paths.enumerated().reversed() where !path.isEmpty {
                let bank = CAGradientLayer()
                bank.anchorPoint = CGPoint(x: 0.5, y: 1)
                bank.frame = base.bounds
                bank.colors = [
                    palette[group % 2 == 0 ? 6 : 1].withAlphaComponent(0.83).cgColor, palette[0].cgColor,
                ]
                bank.startPoint = CGPoint(x: 0.5, y: 0.2)
                bank.endPoint = CGPoint(x: 0.5, y: 1)
                let mask = CAShapeLayer()
                mask.frame = base.bounds
                mask.path = path
                mask.contentsScale = scale
                bank.mask = mask
                bank.shouldRasterize = true
                bank.rasterizationScale = scale
                base.addSublayer(bank)
                let wave = CAKeyframeAnimation(keyPath: "transform")
                let phase = (Double(group / 2) + 0.5) * period / Double(phases)
                wave.values = (0...16).map { step in
                    var transform = CATransform3DIdentity
                    transform.m21 = -0.26 * sin(phase + period * Double(step) / 16)
                    return NSValue(caTransform3D: transform)
                }
                wave.duration = period / 0.88
                wave.beginTime = start
                wave.repeatCount = .infinity
                bank.add(wave, forKey: "wave")
            }
            for i in 0..<max(5, Int(w / 13)) {
                let bubble = CALayer()
                let r = scene.noise(i + 29) * 1.2 + 0.45
                bubble.bounds = CGRect(x: 0, y: 0, width: 2 * r, height: 2 * r)
                bubble.cornerRadius = r
                bubble.borderColor = NSColor.white.cgColor
                bubble.borderWidth = 0.7
                bubble.position = CGPoint(x: w * scene.noise(i + 91), y: h)
                bubble.opacity = 0
                base.addSublayer(bubble)
                let rise = CABasicAnimation(keyPath: "position.y")
                rise.fromValue = h
                rise.toValue = 0
                let fade = CAKeyframeAnimation(keyPath: "opacity")
                fade.values = [0, 0.46, 0.8, 0.54, 0]
                let group = CAAnimationGroup()
                group.duration = 1 / (0.11 + scene.noise(i + 111) * 0.15)
                rise.duration = group.duration
                fade.duration = group.duration
                group.animations = [rise, fade]
                group.beginTime = start - group.duration * scene.noise(i + 43)
                group.repeatCount = .infinity
                bubble.add(group, forKey: "bubble")
            }
        }
    }
}
