import AppKit

// Vector master for all ten sizes of the macOS icon.
let directory = URL(fileURLWithPath: CommandLine.arguments[1])
for side in [16, 32, 128, 256, 512] {
    for scale in 1...2 {
        let pixels = side * scale
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
        let square = NSBezierPath(
            roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 188, yRadius: 188)
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -16), blur: 30, color: NSColor.black.withAlphaComponent(0.32).cgColor)
        NSColor.black.setFill()
        square.fill()
        ctx.restoreGState()
        let top = NSColor(srgbRed: 0.65, green: 0.53, blue: 1, alpha: 1)
        let bottom = NSColor(srgbRed: 0.24, green: 0.13, blue: 0.7, alpha: 1)
        NSGradient(starting: top, ending: bottom)!.draw(in: square, angle: -70)
        NSColor.white.withAlphaComponent(0.35).setStroke()
        square.lineWidth = 5
        square.stroke()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -10), blur: 18, color: NSColor.black.withAlphaComponent(0.26).cgColor)
        for (x, color) in [
            (CGFloat(509), NSColor(srgbRed: 0.52, green: 1, blue: 0.9, alpha: 1)), (CGFloat(259), NSColor.white),
        ] {
            let path = NSBezierPath()
            path.move(to: NSPoint(x: x, y: 366))
            path.line(to: NSPoint(x: x, y: 694))
            path.line(to: NSPoint(x: x + 89, y: 694))
            path.appendArc(
                withCenter: NSPoint(x: x + 89, y: 530), radius: 164, startAngle: 90, endAngle: -90, clockwise: true)
            path.close()
            path.lineJoinStyle = .round
            path.lineWidth = 90
            color.setStroke()
            path.stroke()
        }
        let dot = NSBezierPath(roundedRect: NSRect(x: 414, y: 206, width: 196, height: 42), xRadius: 21, yRadius: 21)
        NSColor.white.setFill()
        dot.fill()
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(side)x\(side)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(filename))
    }
}
