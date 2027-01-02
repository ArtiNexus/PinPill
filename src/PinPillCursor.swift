import Cocoa

/// Brand pointer selected for frozen-screen selection.
/// Canvas: 32 × 32 pt. Visible mark: about 25.5 pt, just above the system arrow.
/// Hot spot: (4, 4) at the top-left tip.
enum PinPillCursor {
    static let hotSpot = NSPoint(x: 4, y: 4)

    static let brandPointerImage: NSImage = {
        NSImage(size: NSSize(width: 32, height: 32), flipped: true) { rect in
            drawBrandPointer(in: rect)
            return true
        }
    }()

    static let brandPointer: NSCursor = {
        NSCursor(image: brandPointerImage, hotSpot: hotSpot)
    }()

    static func drawBrandPointer(in rect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let base = rect.width / 32.0
        // Shrink the approved artwork to ~86.5% so its outer contour is ~25.5 pt.
        let scale = base * 0.865
        ctx.saveGState()
        ctx.translateBy(x: rect.minX + 1.96 * base, y: rect.minY + 2.19 * base)
        ctx.scaleBy(x: scale, y: scale)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)

        let outline = pointerPath()

        // White halo for contrast on dark or busy screenshots.
        ctx.addPath(outline)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.setStrokeColor(NSColor.white.cgColor)
        ctx.setLineWidth(5.6)
        ctx.drawPath(using: .fillStroke)

        // Graphite inner keyline matching the app panel surface.
        ctx.addPath(outline)
        ctx.setFillColor(PinPillTheme.panel.cgColor)
        ctx.setStrokeColor(PinPillTheme.panel.cgColor)
        ctx.setLineWidth(2.9)
        ctx.drawPath(using: .fillStroke)

        // Bright orange brand fill.
        ctx.addPath(outline)
        ctx.setFillColor(PinPillTheme.amber.cgColor)
        ctx.fillPath()

        // Subtle upper-edge highlight.
        let highlight = CGMutablePath()
        highlight.move(to: CGPoint(x: 7.6, y: 5.35))
        highlight.addCurve(
            to: CGPoint(x: 24.0, y: 11.1),
            control1: CGPoint(x: 11.2, y: 6.4),
            control2: CGPoint(x: 19.6, y: 9.5)
        )
        ctx.addPath(highlight)
        ctx.setStrokeColor(
            NSColor(srgbRed: 1.0, green: 177.0 / 255.0, blue: 111.0 / 255.0, alpha: 0.68).cgColor
        )
        ctx.setLineWidth(1.0)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func pointerPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 5.9, y: 4.55))
        path.addCurve(
            to: CGPoint(x: 13.0, y: 6.55),
            control1: CGPoint(x: 7.4, y: 4.55),
            control2: CGPoint(x: 10.2, y: 5.45)
        )
        path.addCurve(
            to: CGPoint(x: 25.8, y: 11.55),
            control1: CGPoint(x: 17.0, y: 8.15),
            control2: CGPoint(x: 21.6, y: 9.9)
        )
        path.addCurve(
            to: CGPoint(x: 28.55, y: 14.05),
            control1: CGPoint(x: 27.35, y: 12.15),
            control2: CGPoint(x: 28.55, y: 12.8)
        )
        path.addCurve(
            to: CGPoint(x: 26.85, y: 16.35),
            control1: CGPoint(x: 28.55, y: 15.1),
            control2: CGPoint(x: 28.05, y: 15.75)
        )
        path.addCurve(
            to: CGPoint(x: 20.6, y: 19.6),
            control1: CGPoint(x: 25.6, y: 17.0),
            control2: CGPoint(x: 22.4, y: 18.5)
        )
        path.addCurve(
            to: CGPoint(x: 19.05, y: 21.7),
            control1: CGPoint(x: 19.85, y: 20.0),
            control2: CGPoint(x: 19.4, y: 20.75)
        )
        path.addCurve(
            to: CGPoint(x: 16.45, y: 26.95),
            control1: CGPoint(x: 18.15, y: 23.1),
            control2: CGPoint(x: 17.2, y: 25.25)
        )
        path.addCurve(
            to: CGPoint(x: 14.1, y: 28.15),
            control1: CGPoint(x: 15.95, y: 28.05),
            control2: CGPoint(x: 14.95, y: 28.5)
        )
        path.addCurve(
            to: CGPoint(x: 12.7, y: 26.55),
            control1: CGPoint(x: 13.45, y: 27.9),
            control2: CGPoint(x: 13.05, y: 27.45)
        )
        path.addLine(to: CGPoint(x: 5.25, y: 7.25))
        path.addCurve(
            to: CGPoint(x: 5.5, y: 4.75),
            control1: CGPoint(x: 4.85, y: 6.2),
            control2: CGPoint(x: 4.9, y: 5.2)
        )
        path.addCurve(
            to: CGPoint(x: 5.9, y: 4.55),
            control1: CGPoint(x: 5.62, y: 4.66),
            control2: CGPoint(x: 5.75, y: 4.6)
        )
        path.closeSubpath()
        return path
    }
}
