import Cocoa

enum PinPillNotificationTone {
    case success
    case warning
    case error
}

/// Shared compact capsule used by result toasts, processing toasts and the
/// frozen-screen "已定格" hint. Matches the approved HTML reference:
/// 27 pt height, 10.7 pt Medium black text, 16 pt semantic disc.
enum PinPillNotificationStyle {
    static let height: CGFloat = 27
    static let cornerRadius: CGFloat = height / 2
    static let fontSize: CGFloat = 10.7
    static let font = NSFont.systemFont(ofSize: fontSize, weight: .medium)
    static let iconSize: CGFloat = 16
    static let leftInset: CGFloat = 9
    static let iconTextGap: CGFloat = 6
    static let rightInset: CGFloat = 12
    static let spinnerSize: CGFloat = 14
    static let textColor = NSColor.black
    static let borderColor = NSColor.white.withAlphaComponent(0.22)

    static func statusIcon(for tone: PinPillNotificationTone) -> NSImage {
        let canvas = NSSize(width: iconSize, height: iconSize)
        return NSImage(size: canvas, flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let fillColor: NSColor
            switch tone {
            case .success: fillColor = PinPillTheme.toastSuccess
            case .warning: fillColor = PinPillTheme.toastWarning
            case .error: fillColor = PinPillTheme.toastError
            }

            let circleRect = rect.insetBy(dx: 0.35, dy: 0.35)
            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: 0.8),
                blur: 1.2,
                color: NSColor.black.withAlphaComponent(0.28).cgColor
            )
            ctx.setFillColor(fillColor.cgColor)
            ctx.fillEllipse(in: circleRect)
            ctx.restoreGState()

            ctx.saveGState()
            ctx.setStrokeColor(NSColor.white.cgColor)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.setLineWidth(1.9)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            switch tone {
            case .success:
                ctx.move(to: CGPoint(x: 4.1, y: 8.3))
                ctx.addLine(to: CGPoint(x: 6.7, y: 10.8))
                ctx.addLine(to: CGPoint(x: 11.9, y: 5.4))
                ctx.strokePath()
            case .warning:
                ctx.move(to: CGPoint(x: 8.0, y: 3.8))
                ctx.addLine(to: CGPoint(x: 8.0, y: 8.8))
                ctx.strokePath()
                ctx.fillEllipse(in: CGRect(x: 7.05, y: 10.85, width: 1.9, height: 1.9))
            case .error:
                ctx.move(to: CGPoint(x: 4.8, y: 4.8))
                ctx.addLine(to: CGPoint(x: 11.2, y: 11.2))
                ctx.move(to: CGPoint(x: 11.2, y: 4.8))
                ctx.addLine(to: CGPoint(x: 4.8, y: 11.2))
                ctx.strokePath()
            }
            ctx.restoreGState()
            return true
        }
    }
}
