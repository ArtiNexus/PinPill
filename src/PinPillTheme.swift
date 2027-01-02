import AppKit

enum PinPillTheme {
    private static func rgb(_ hex: UInt32) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }

    // Brand, primary action, focus, selection and enabled state.
    static let amber = rgb(0xFF8528)
    static let amberBright = rgb(0xFFA45C)
    static let amberDeep = rgb(0xE45F08)
    static let amberSwitch = rgb(0xD95708)
    static let amberInk = rgb(0x2B1607)
    static let amberSurface = rgb(0x331A0C)
    static let amberBorder = rgb(0x80401A)
    static let warmWhite = rgb(0xFFF7E8)

    // Destructive, remove and urgent notification state.
    static let danger = rgb(0xD46F62)
    static let dangerSurface = rgb(0x2B1C1D)
    static let dangerBorder = rgb(0x6B3A38)
    static let dangerFill = rgb(0xB93F43)
    static let dangerOn = rgb(0xFFF7F0)
    static let toastAmber = amber
    static let toastSuccess = rgb(0x22A568)
    static let toastWarning = rgb(0xBF8B13)
    static let toastError = rgb(0xA63848)
    static let statusRed = rgb(0xDC4A4F)

    static func primaryActionForeground(increaseContrast: Bool) -> NSColor {
        increaseContrast ? amberInk : .white
    }

    static func primaryActionSecondaryForeground(increaseContrast: Bool) -> NSColor {
        let base = primaryActionForeground(increaseContrast: increaseContrast)
        return base.withAlphaComponent(0.78)
    }

    static var primaryActionForeground: NSColor {
        primaryActionForeground(
            increaseContrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        )
    }

    static var primaryActionSecondaryForeground: NSColor {
        primaryActionSecondaryForeground(
            increaseContrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        )
    }

    // Cool graphite surfaces and text hierarchy.
    static let panel = rgb(0x17191D)
    static let group = rgb(0x202329)
    static let groupHover = rgb(0x252931)
    static let list = rgb(0x1C1F24)
    static let ink = rgb(0xF2F0EB)
    static let mutedInk = rgb(0x979CA6)
    static let subtleInk = rgb(0x858A96)

    // Shared tactile material for interface icons.
    static let iconPearl = rgb(0xE6E4DE)
}

/// Circular inbox badge metrics. Multi-digit counts grow the circle in small
/// steps instead of stretching it into a capsule; 100+ is capped at "99+".
enum PinPillBadgeMetrics {
    static func displayText(for count: Int) -> String {
        count > 99 ? "99+" : "\(max(0, count))"
    }

    static func diameter(for count: Int) -> CGFloat {
        if count > 99 { return 17 }
        if count >= 10 { return 15 }
        return 13
    }

    static func fontSize(for text: String) -> CGFloat {
        if text.count >= 3 { return 6.5 }
        if text.count == 2 { return 7.6 }
        return 8.3
    }
}

/// One shared outline family for PinPill's own destinations. SF Symbols mixes
/// filled trays, bookmarks and clipboards, which makes the glyphs look like
/// unrelated objects once they sit inside the same graphite rail.
enum PinPillGlyph {
    enum Kind {
        case tray
        case bookmark
        case clipboard
        case folder
        case video
        case accessibility
        case paperplane
        case sliders
        case power

        init?(symbolName: String) {
            switch symbolName {
            case "tray", "tray.fill", "tray.and.arrow.down",
                 "tray.and.arrow.down.fill":
                self = .tray
            case "bookmark", "bookmark.fill":
                self = .bookmark
            case "clipboard", "clipboard.fill":
                self = .clipboard
            case "folder", "folder.fill":
                self = .folder
            case "video", "video.fill":
                self = .video
            case "accessibility":
                self = .accessibility
            case "paperplane", "paperplane.fill":
                self = .paperplane
            case "slider.horizontal.3":
                self = .sliders
            case "power":
                self = .power
            default:
                return nil
            }
        }
    }

    static func image(
        _ kind: Kind,
        size: CGFloat,
        tint: NSColor = PinPillTheme.iconPearl
    ) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            let scale = (size / 24.0) * 1.3
            let center = size / 2.0
            func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
                NSPoint(
                    x: center + (x - 12.0) * scale,
                    y: center - (y - 12.0) * scale
                )
            }
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
                let origin = p(x, y + h)
                return NSRect(x: origin.x, y: origin.y,
                              width: w * scale, height: h * scale)
            }
            func stroke(_ path: NSBezierPath) {
                path.lineWidth = max(1.15, size * 0.08)
                path.lineCapStyle = .round
                path.lineJoinStyle = .round
                tint.setStroke()
                path.stroke()
            }

            switch kind {
            case .tray:
                let body = NSBezierPath()
                body.move(to: p(4.0, 5.5))
                body.line(to: p(20.0, 5.5))
                body.line(to: p(21.3, 14.8))
                body.curve(
                    to: p(18.5, 18.0),
                    controlPoint1: p(21.5, 16.5),
                    controlPoint2: p(20.2, 18.0)
                )
                body.line(to: p(5.7, 18.0))
                body.curve(
                    to: p(2.9, 14.8),
                    controlPoint1: p(4.0, 18.0),
                    controlPoint2: p(2.7, 16.5)
                )
                body.close()
                stroke(body)

                let shelf = NSBezierPath()
                shelf.move(to: p(3.2, 13.5))
                shelf.line(to: p(8.4, 13.5))
                shelf.line(to: p(9.6, 15.5))
                shelf.line(to: p(14.4, 15.5))
                shelf.line(to: p(15.6, 13.5))
                shelf.line(to: p(20.8, 13.5))
                stroke(shelf)

            case .bookmark:
                let path = NSBezierPath()
                path.move(to: p(6.5, 4.5))
                path.line(to: p(17.5, 4.5))
                path.line(to: p(17.5, 19.5))
                path.line(to: p(12.0, 16.1))
                path.line(to: p(6.5, 19.5))
                path.close()
                stroke(path)

            case .clipboard:
                let boardOrigin = p(6.0, 20.0)
                let board = NSBezierPath(
                    roundedRect: NSRect(x: boardOrigin.x, y: boardOrigin.y,
                                        width: 12.0 * scale, height: 15.0 * scale),
                    xRadius: 2.0 * scale,
                    yRadius: 2.0 * scale
                )
                stroke(board)

                let clip = NSBezierPath()
                clip.move(to: p(9.0, 5.5))
                clip.line(to: p(9.0, 4.7))
                clip.curve(
                    to: p(10.7, 3.0),
                    controlPoint1: p(9.0, 3.8),
                    controlPoint2: p(9.8, 3.0)
                )
                clip.line(to: p(13.3, 3.0))
                clip.curve(
                    to: p(15.0, 4.7),
                    controlPoint1: p(14.2, 3.0),
                    controlPoint2: p(15.0, 3.8)
                )
                clip.line(to: p(15.0, 5.5))
                stroke(clip)

                let lineOne = NSBezierPath()
                lineOne.move(to: p(9.0, 10.0))
                lineOne.line(to: p(15.0, 10.0))
                stroke(lineOne)

                let lineTwo = NSBezierPath()
                lineTwo.move(to: p(9.0, 14.0))
                lineTwo.line(to: p(13.0, 14.0))
                stroke(lineTwo)

            case .folder:
                let path = NSBezierPath()
                path.move(to: p(3.0, 6.5))
                path.line(to: p(9.0, 6.5))
                path.line(to: p(11.2, 8.7))
                path.line(to: p(21.0, 8.7))
                path.line(to: p(21.0, 19.0))
                path.line(to: p(3.0, 19.0))
                path.close()
                stroke(path)

            case .video:
                let body = NSBezierPath(
                    roundedRect: r(2.8, 6.4, 12.2, 11.2),
                    xRadius: 2.6 * scale,
                    yRadius: 2.6 * scale
                )
                stroke(body)

                let lens = NSBezierPath()
                lens.move(to: p(15.0, 10.4))
                lens.line(to: p(21.0, 7.1))
                lens.line(to: p(21.0, 16.9))
                lens.line(to: p(15.0, 13.6))
                lens.close()
                stroke(lens)

            case .accessibility:
                let ring = NSBezierPath(ovalIn: r(2.8, 2.8, 18.4, 18.4))
                stroke(ring)

                let head = NSBezierPath(ovalIn: r(10.7, 6.4, 2.6, 2.6))
                stroke(head)

                let arms = NSBezierPath()
                arms.move(to: p(6.7, 11.2))
                arms.line(to: p(17.3, 11.2))
                stroke(arms)

                let torso = NSBezierPath()
                torso.move(to: p(12.0, 10.2))
                torso.line(to: p(12.0, 14.8))
                stroke(torso)

                let leftLeg = NSBezierPath()
                leftLeg.move(to: p(12.0, 14.8))
                leftLeg.line(to: p(8.8, 19.1))
                stroke(leftLeg)

                let rightLeg = NSBezierPath()
                rightLeg.move(to: p(12.0, 14.8))
                rightLeg.line(to: p(15.2, 19.1))
                stroke(rightLeg)

            case .paperplane:
                let body = NSBezierPath()
                body.move(to: p(21.0, 3.5))
                body.line(to: p(3.3, 10.4))
                body.line(to: p(9.6, 13.0))
                body.line(to: p(12.5, 19.8))
                body.line(to: p(15.4, 13.6))
                body.close()
                stroke(body)

                let fold = NSBezierPath()
                fold.move(to: p(9.6, 13.0))
                fold.line(to: p(21.0, 3.5))
                stroke(fold)

            case .sliders:
                let rows: [(CGFloat, CGFloat, CGFloat)] = [
                    (6.3, 8.8, 11.2),
                    (12.0, 15.1, 17.5),
                    (17.7, 10.2, 12.6)
                ]
                for (y, knobX, rightStart) in rows {
                    let left = NSBezierPath()
                    left.move(to: p(3.2, y))
                    left.line(to: p(knobX - 2.7, y))
                    stroke(left)

                    let knob = NSBezierPath(ovalIn: r(knobX - 2.2, y - 2.2, 4.4, 4.4))
                    stroke(knob)

                    let right = NSBezierPath()
                    right.move(to: p(rightStart, y))
                    right.line(to: p(20.8, y))
                    stroke(right)
                }

            case .power:
                let arc = NSBezierPath()
                arc.appendArc(
                    withCenter: p(12.0, 13.0),
                    radius: 7.2 * scale,
                    startAngle: 48,
                    endAngle: -228,
                    clockwise: true
                )
                stroke(arc)

                let stem = NSBezierPath()
                stem.move(to: p(12.0, 3.0))
                stem.line(to: p(12.0, 11.6))
                stroke(stem)
            }
            return true
        }
    }
}
