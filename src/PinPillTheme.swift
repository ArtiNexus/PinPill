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
