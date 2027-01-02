import Cocoa
import CoreText
import CoreImage

// MARK: - Panel 2 Popover (PinPill Redesign)

private func isPointerFocusEvent(_ event: NSEvent?) -> Bool {
    guard let type = event?.type else { return false }
    switch type {
    case .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp:
        return true
    default:
        return false
    }
}

final class PermissionStatusButton: NSButton {
    enum Kind {
        case permission
        case autoSend
    }

    var kind: Kind = .permission {
        didSet { updateStyle() }
    }
    var isGranted = false {
        didSet { updateStyle() }
    }
    var permissionName = "" {
        didSet { updateStyle() }
    }
    private var isHovering = false
    private var isPressed = false
    private var trackingAreaRef: NSTrackingArea?
    private var keyboardFocusVisible = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isBordered = false
        title = ""
        setButtonType(.momentaryPushIn)
        focusRingType = .none
        setAccessibilityRole(.button)
        updateStyle()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize { NSSize(width: 64, height: 22) }

    override func becomeFirstResponder() -> Bool {
        keyboardFocusVisible = !isPointerFocusEvent(NSApp.currentEvent)
        needsDisplay = true
        return true
    }

    override func resignFirstResponder() -> Bool {
        keyboardFocusVisible = false
        needsDisplay = true
        return true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = trackingAreaRef { removeTrackingArea(old) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        needsDisplay = true
    }

    override func highlight(_ flag: Bool) {
        super.highlight(flag)
        isPressed = flag
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let pill = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(
            roundedRect: pill,
            xRadius: pill.height / 2,
            yRadius: pill.height / 2
        )

        let fill: NSColor
        let stroke: NSColor
        let textColor: NSColor
        let dotColor: NSColor
        if isGranted {
            fill = isPressed ? PinPillTheme.amberDeep : (isHovering ? PinPillTheme.amberBright : PinPillTheme.amber)
            stroke = NSColor.white.withAlphaComponent(0.20)
            textColor = .white
            dotColor = PinPillTheme.toastSuccess
        } else if kind == .permission {
            fill = isHovering ? PinPillTheme.amber.withAlphaComponent(0.07) : .clear
            stroke = PinPillTheme.amber
            textColor = PinPillTheme.amber
            dotColor = PinPillTheme.statusRed
        } else {
            if isPressed {
                fill = NSColor(srgbRed: 0.176, green: 0.196, blue: 0.235, alpha: 1)
            } else if isHovering {
                fill = NSColor(srgbRed: 0.157, green: 0.173, blue: 0.212, alpha: 1)
            } else {
                fill = NSColor(srgbRed: 0.133, green: 0.149, blue: 0.188, alpha: 1)
            }
            stroke = PinPillTheme.amber.withAlphaComponent(isHovering ? 0.72 : 0.55)
            textColor = PinPillTheme.amberBright
            dotColor = PinPillTheme.statusRed
        }

        fill.setFill()
        path.fill()
        stroke.setStroke()
        path.lineWidth = 1
        path.stroke()

        let text: String
        if kind == .permission {
            text = isGranted ? "已授权" : "去授权"
        } else {
            text = isGranted ? "已打开" : "已关闭"
        }
        let font = NSFont.systemFont(ofSize: 9.8, weight: .semibold)
        let textSize = (text as NSString).size(withAttributes: [.font: font])
        let groupWidth = 5 + 4 + textSize.width
        let startX = (bounds.width - groupWidth) / 2
        let dot = NSBezierPath(ovalIn: NSRect(
            x: startX,
            y: (bounds.height - 5) / 2,
            width: 5,
            height: 5
        ))
        dotColor.setFill()
        dot.fill()
        (text as NSString).draw(
            at: CGPoint(
                x: startX + 9,
                y: bounds.midY - textSize.height / 2
            ),
            withAttributes: [
                .font: font,
                .foregroundColor: textColor,
            ]
        )

        if keyboardFocusVisible {
            let ring = NSBezierPath(
                roundedRect: bounds.insetBy(dx: 2.5, dy: 2.5),
                xRadius: (bounds.height - 5) / 2,
                yRadius: (bounds.height - 5) / 2
            )
            NSColor.white.withAlphaComponent(0.92).setStroke()
            ring.lineWidth = 1.4
            ring.stroke()
        }
    }

    private func updateStyle() {
        let stateText: String
        if kind == .permission {
            stateText = isGranted ? "已授权，打开系统设置" : "去授权，打开系统设置"
            toolTip = "由 macOS 系统设置管理；点击打开对应权限页面"
        } else {
            stateText = isGranted ? "已打开" : "已关闭"
            toolTip = "开启后，仅当目标、新对话和粘贴校验全部通过时才自动按回车"
        }
        setAccessibilityLabel(permissionName.isEmpty ? stateText : "\(permissionName)，\(stateText)")
        needsDisplay = true
    }
}

private func confirmRGB(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
        green: CGFloat((hex >> 8) & 0xFF) / 255.0,
        blue: CGFloat(hex & 0xFF) / 255.0,
        alpha: alpha
    )
}

private enum ClearConfirmKind {
    case recent
    case inbox
    case favorites

    func copy(count: Int) -> (title: String, message: String) {
        switch self {
        case .recent:
            return (
                "清空最近截图？",
                "将删除 \(count) 条最近截图缓存及缩略图，\n不影响暂存箱和收藏夹。"
            )
        case .inbox:
            return (
                "清空暂存箱？",
                "将删除暂存箱中的 \(count) 条素材，\n不影响最近截图和收藏夹。"
            )
        case .favorites:
            return (
                "清空收藏夹？",
                "将删除收藏夹中的 \(count) 条素材，\n不影响最近截图和暂存箱。"
            )
        }
    }
}

final class ClearConfirmButton: NSButton {
    enum Style {
        case neutral
        case destructive
    }

    let style: Style
    private var isHovering = false
    private var isPressed = false
    private var trackingAreaRef: NSTrackingArea?
    private var keyboardFocusVisible = false

    init(style: Style, title: String) {
        self.style = style
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        setButtonType(.momentaryPushIn)
        focusRingType = .none
        setAccessibilityRole(.button)
        setAccessibilityLabel(title)
        wantsLayer = true
        layer?.cornerRadius = 9
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool {
        keyboardFocusVisible = !isPointerFocusEvent(NSApp.currentEvent)
        needsDisplay = true
        return true
    }

    override func resignFirstResponder() -> Bool {
        keyboardFocusVisible = false
        needsDisplay = true
        return true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = trackingAreaRef { removeTrackingArea(old) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        needsDisplay = true
    }

    override func highlight(_ flag: Bool) {
        super.highlight(flag)
        isPressed = flag
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let pill = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: pill, xRadius: 9, yRadius: 9)

        let fill: NSColor
        let stroke: NSColor
        let textColor: NSColor
        switch style {
        case .neutral:
            fill = isPressed
                ? confirmRGB(0x1F2329)
                : (isHovering ? confirmRGB(0x2C313A) : confirmRGB(0x252931))
            stroke = NSColor.white.withAlphaComponent(isPressed ? 0.06 : (isHovering ? 0.11 : 0.075))
            textColor = PinPillTheme.ink
        case .destructive:
            fill = isPressed
                ? confirmRGB(0x231618)
                : (isHovering ? confirmRGB(0x342023) : PinPillTheme.dangerSurface)
            stroke = isPressed
                ? PinPillTheme.danger.withAlphaComponent(0.42)
                : (isHovering ? PinPillTheme.danger.withAlphaComponent(0.55) : PinPillTheme.dangerBorder)
            textColor = isHovering ? confirmRGB(0xE08376) : PinPillTheme.danger
        }

        fill.setFill()
        path.fill()
        stroke.setStroke()
        path.lineWidth = 1
        path.stroke()

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.3, weight: .semibold),
            .foregroundColor: textColor,
            .paragraphStyle: paragraph
        ]
        let textSize = (title as NSString).size(withAttributes: attrs)
        let textRect = NSRect(
            x: 0,
            y: (bounds.height - textSize.height) / 2,
            width: bounds.width,
            height: textSize.height
        )
        (title as NSString).draw(in: textRect, withAttributes: attrs)

        if keyboardFocusVisible {
            let ring = NSBezierPath(
                roundedRect: bounds.insetBy(dx: 1.8, dy: 1.8),
                xRadius: 7.5,
                yRadius: 7.5
            )
            NSColor.white.withAlphaComponent(0.92).setStroke()
            ring.lineWidth = 1.6
            ring.stroke()
        }
    }
}

final class ClearConfirmCardView: NSView {
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let messageLabel = NSTextField(labelWithString: "")
    let cancelButton = ClearConfirmButton(style: .neutral, title: "取消")
    let destructiveButton = ClearConfirmButton(style: .destructive, title: "清空")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 14
        layer?.backgroundColor = PinPillTheme.panel.cgColor
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.white.withAlphaComponent(0.105).cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.56
        layer?.shadowRadius = 18
        layer?.shadowOffset = CGSize(width: 0, height: -10)
        layer?.masksToBounds = false

        setAccessibilityElement(true)
        setAccessibilityRole(.group)

        iconView.image = sfConfirmIcon("trash", size: 15, tint: PinPillTheme.danger)
        iconView.imageScaling = .scaleProportionallyDown
        iconView.imageAlignment = .alignCenter
        iconView.setAccessibilityElement(false)
        addSubview(iconView)

        titleLabel.font = NSFont.systemFont(ofSize: 13.2, weight: .semibold)
        titleLabel.textColor = PinPillTheme.ink
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        addSubview(titleLabel)

        messageLabel.font = NSFont.systemFont(ofSize: 10.4, weight: .regular)
        messageLabel.textColor = PinPillTheme.mutedInk
        messageLabel.maximumNumberOfLines = 2
        messageLabel.lineBreakMode = .byWordWrapping
        messageLabel.cell?.wraps = true
        messageLabel.cell?.isScrollable = false
        addSubview(messageLabel)

        addSubview(cancelButton)
        addSubview(destructiveButton)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, message: String) {
        titleLabel.stringValue = title
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = 4.2
        messageLabel.attributedStringValue = NSAttributedString(
            string: message,
            attributes: [
                .font: NSFont.systemFont(ofSize: 10.4, weight: .regular),
                .foregroundColor: PinPillTheme.mutedInk,
                .paragraphStyle: paragraph
            ]
        )
        setAccessibilityLabel(title)
    }

    override func layout() {
        super.layout()
        layer?.shadowPath = CGPath(
            roundedRect: bounds,
            cornerWidth: 14,
            cornerHeight: 14,
            transform: nil
        )
        iconView.frame = NSRect(x: 15, y: bounds.height - 34, width: 19, height: 19)
        titleLabel.frame = NSRect(x: 40, y: bounds.height - 34, width: bounds.width - 56, height: 18)
        messageLabel.frame = NSRect(x: 40, y: 63, width: bounds.width - 56, height: 33)
        let gap: CGFloat = 8
        let buttonW = (bounds.width - 32 - gap) / 2
        cancelButton.frame = NSRect(x: 16, y: 16, width: buttonW, height: 32)
        destructiveButton.frame = NSRect(x: 16 + buttonW + gap, y: 16, width: buttonW, height: 32)
    }

    override func mouseDown(with event: NSEvent) {
        // Swallow clicks on the card surface so they don't reach the dismiss scrim.
    }
}

private func sfConfirmIcon(_ name: String, size: CGFloat, tint: NSColor) -> NSImage {
    let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage()
    let cfg = NSImage.SymbolConfiguration(pointSize: size, weight: .medium)
        .applying(NSImage.SymbolConfiguration(hierarchicalColor: tint))
    let colored = base.withSymbolConfiguration(cfg) ?? base

    let padding: CGFloat = 2
    let canvas = NSSize(
        width: max(1, colored.size.width) + padding * 2,
        height: max(1, colored.size.height) + padding * 2
    )
    return NSImage(size: canvas, flipped: false) { rect in
        let glyphRect = rect.insetBy(dx: padding, dy: padding)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.65)
        shadow.shadowBlurRadius = 1.2
        shadow.shadowOffset = CGSize(width: 0.3, height: -1.0)
        NSGraphicsContext.saveGraphicsState()
        shadow.set()
        colored.draw(in: glyphRect)
        NSGraphicsContext.restoreGraphicsState()
        colored.draw(in: glyphRect)
        return true
    }
}

private final class ClearConfirmFogView: NSView {
    override var isOpaque: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.setFillColor(confirmRGB(0x32363E, alpha: 0.75).cgColor)
        ctx.fill(bounds)

        let colors = [
            confirmRGB(0x848994, alpha: 0.08).cgColor,
            confirmRGB(0x848994, alpha: 0).cgColor
        ] as CFArray
        let locations: [CGFloat] = [0, 0.64]
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: colors, locations: locations) else {
            return
        }
        let center = CGPoint(x: bounds.midX, y: bounds.height * 0.58)
        let radiusX = bounds.width * 1.25
        let radiusY = bounds.height * 0.95
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: 1, y: max(0.01, radiusY / max(1, radiusX)))
        ctx.drawRadialGradient(
            gradient,
            startCenter: .zero,
            startRadius: 0,
            endCenter: .zero,
            endRadius: radiusX,
            options: []
        )
        ctx.restoreGState()
    }
}

private final class ClearConfirmBackdropView: NSImageView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class ClearConfirmOverlayView: NSView {
    private let backdropView = ClearConfirmBackdropView()
    private let fogView = ClearConfirmFogView()
    let cardView = ClearConfirmCardView(frame: .zero)
    var onCancel: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        backdropView.imageScaling = .scaleAxesIndependently
        backdropView.imageAlignment = .alignCenter
        addSubview(backdropView)
        addSubview(fogView)
        addSubview(cardView)
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setBackdropImage(_ image: NSImage?) {
        backdropView.image = image
        needsLayout = true
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsLayout = true
    }

    override func layout() {
        super.layout()
        backdropView.frame = bounds
        fogView.frame = bounds
        let cardSize = NSSize(width: 284, height: 136)
        cardView.frame = NSRect(
            x: floor((bounds.width - cardSize.width) / 2),
            y: floor((bounds.height - cardSize.height) / 2),
            width: cardSize.width,
            height: cardSize.height
        )
        cardView.layer?.shadowPath = CGPath(
            roundedRect: cardView.bounds,
            cornerWidth: 14,
            cornerHeight: 14,
            transform: nil
        )
    }

    override func mouseDown(with event: NSEvent) {
        onCancel?()
    }
}

final class CountBadgeView: NSView {
    var countText = "" {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard !countText.isEmpty else { return }
        let badgePath = NSBezierPath(ovalIn: bounds)
        PinPillTheme.dangerFill.setFill()
        badgePath.fill()

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let fontSize = PinPillBadgeMetrics.fontSize(for: countText)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .bold),
            .foregroundColor: PinPillTheme.dangerOn,
            .paragraphStyle: paragraph
        ]
        let textSize = (countText as NSString).size(withAttributes: attributes)
        let textRect = NSRect(
            x: 0,
            y: (bounds.height - textSize.height) / 2 + 0.35,
            width: bounds.width,
            height: textSize.height
        )
        (countText as NSString).draw(in: textRect, withAttributes: attributes)
    }
}

final class ShortcutClusterView: NSView {
    private struct GlyphPath {
        let path: CGPath
        let width: CGFloat
    }

    private let glyphs: [GlyphPath]
    private let inkHeight: CGFloat
    private let gap: CGFloat
    private(set) var clusterWidth: CGFloat = 0

    init(symbols: [String], inkHeight: CGFloat = 8, gapRatio: CGFloat = 0.5) {
        self.inkHeight = inkHeight
        self.gap = inkHeight * gapRatio

        let pointSize: CGFloat = 10
        let nsFont = NSFont.systemFont(ofSize: pointSize, weight: .medium)
        let font = CTFontCreateWithName(nsFont.fontName as CFString, pointSize, nil)
        var normalized: [GlyphPath] = []

        for symbol in symbols {
            let units = Array(symbol.utf16)
            var characters = units
            var glyphIDs = [CGGlyph](repeating: 0, count: units.count)
            guard CTFontGetGlyphsForCharacters(font, &characters, &glyphIDs, units.count),
                  let glyphID = glyphIDs.first,
                  let rawPath = CTFontCreatePathForGlyph(font, glyphID, nil) else {
                continue
            }
            let bounds = rawPath.boundingBoxOfPath
            guard bounds.height > 0 else { continue }

            let scale = inkHeight / bounds.height
            var transform = CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY)
            guard let anchored = rawPath.copy(using: &transform) else { continue }
            transform = CGAffineTransform(scaleX: scale, y: scale)
            guard let scaled = anchored.copy(using: &transform) else { continue }
            normalized.append(
                GlyphPath(
                    path: scaled,
                    width: scaled.boundingBoxOfPath.width
                )
            )
        }

        self.glyphs = normalized
        let widths = normalized.reduce(CGFloat.zero) { $0 + $1.width }
        let gaps = CGFloat(max(0, normalized.count - 1)) * gap
        self.clusterWidth = widths + gaps
        super.init(frame: NSRect(x: 0, y: 0, width: clusterWidth, height: 18))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard !glyphs.isEmpty else { return }
        let baselineY = (bounds.height - inkHeight) / 2
        var cursorX: CGFloat = 0

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.48)
        shadow.shadowBlurRadius = 0.8
        shadow.shadowOffset = CGSize(width: 0, height: -0.65)
        shadow.set()
        NSColor.white.setFill()

        for glyph in glyphs {
            var transform = CGAffineTransform(translationX: cursorX, y: baselineY)
            guard let placed = glyph.path.copy(using: &transform) else { continue }
            NSBezierPath(cgPath: placed).fill()
            cursorX += glyph.width + gap
        }
        NSGraphicsContext.restoreGraphicsState()
    }
}

final class ColorHoverButton: NSButton {
    var normalBackground = NSColor.clear {
        didSet { updateBackground() }
    }
    var hoverBackground = NSColor.clear {
        didSet { updateBackground() }
    }
    var pressedBackground = NSColor.clear {
        didSet { updateBackground() }
    }

    private var isHovering = false
    private var isPressed = false
    private var trackingAreaRef: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = trackingAreaRef { removeTrackingArea(old) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        updateBackground()
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        updateBackground()
    }

    override func highlight(_ flag: Bool) {
        super.highlight(flag)
        isPressed = flag
        updateBackground()
    }

    private func updateBackground() {
        guard isEnabled, wantsLayer else { return }
        let color = isPressed ? pressedBackground : (isHovering ? hoverBackground : normalBackground)
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.12)
        layer?.backgroundColor = color.cgColor
        CATransaction.commit()
    }
}

final class PanelHoverRow: NSView {
    var hoverColor = PinPillTheme.groupHover.withAlphaComponent(0.72)
    var baseColor = NSColor.clear
    var onPress: (() -> Void)?
    private var trackingAreaRef: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = trackingAreaRef { removeTrackingArea(old) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        setHoverState(true)
    }

    override func mouseExited(with event: NSEvent) {
        setHoverState(false)
    }

    func setHoverState(_ hovered: Bool) {
        wantsLayer = true
        layer?.backgroundColor = (hovered ? hoverColor : baseColor).cgColor
    }

    func enableAccessibility(label: String, help: String? = nil, onPress: @escaping () -> Void) {
        self.onPress = onPress
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        focusRingType = .none
        setAccessibilityLabel(label)
        if let help { setAccessibilityHelp(help) }
    }

    override var acceptsFirstResponder: Bool { onPress != nil }

    override var focusRingMaskBounds: NSRect { bounds }

    override func drawFocusRingMask() {
        NSBezierPath(
            roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5),
            xRadius: 8,
            yRadius: 8
        ).fill()
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 || event.keyCode == 49, let onPress {
            onPress()
        } else {
            super.keyDown(with: event)
        }
    }

    override func accessibilityPerformPress() -> Bool {
        guard let onPress else { return false }
        onPress()
        return true
    }
}

private final class ScrollIndicatorView: NSView {
    var onDrag: ((CGFloat) -> Void)?
    private let thumbLayer = CALayer()
    private let thumbWidth: CGFloat = 3
    private var lastWindowY: CGFloat = 0
    private var isDragging = false
    private var isHovering = false
    private var trackingAreaRef: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        thumbLayer.cornerRadius = thumbWidth / 2
        thumbLayer.backgroundColor = NSColor.white.withAlphaComponent(0.24).cgColor
        layer?.addSublayer(thumbLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        thumbLayer.frame = NSRect(
            x: bounds.width - thumbWidth,
            y: 0,
            width: thumbWidth,
            height: bounds.height
        )
        CATransaction.commit()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = trackingAreaRef { removeTrackingArea(old) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        updateThumb()
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        updateThumb()
    }

    override func mouseDown(with event: NSEvent) {
        isDragging = true
        // Track window coordinates: this view moves with the scroll position,
        // so its local coordinate space would feed the knob movement back into
        // every subsequent drag delta.
        lastWindowY = event.locationInWindow.y
        NSCursor.closedHand.push()
        updateThumb()
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDragging else { return }
        let currentWindowY = event.locationInWindow.y
        let downwardDelta = lastWindowY - currentWindowY
        lastWindowY = currentWindowY
        onDrag?(downwardDelta)
    }

    override func mouseUp(with event: NSEvent) {
        isDragging = false
        NSCursor.pop()
        updateThumb()
    }

    private func updateThumb() {
        let alpha: CGFloat = isDragging ? 0.58 : (isHovering ? 0.40 : 0.24)
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.12)
        thumbLayer.backgroundColor = NSColor.white.withAlphaComponent(alpha).cgColor
        CATransaction.commit()
    }
}

final class SlimScrollView: NSScrollView {
    private let indicator = ScrollIndicatorView()
    private let indicatorHitWidth: CGFloat = 10
    private let indicatorInset: CGFloat = 4

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureIndicator()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureIndicator()
    }

    private func configureIndicator() {
        indicator.onDrag = { [weak self] downwardDelta in
            self?.dragIndicator(downwardDelta: downwardDelta)
        }
        indicator.isHidden = true
        addSubview(indicator)
    }

    private func dragIndicator(downwardDelta: CGFloat) {
        guard let documentView else { return }
        let viewportHeight = contentView.bounds.height
        let contentHeight = max(documentView.bounds.height, documentView.frame.height)
        let overflow = contentHeight - viewportHeight
        guard overflow > 0.5 else { return }
        let trackHeight = max(1, bounds.height - indicatorInset * 2)
        let nextOrigin = ScrollIndicatorMath.targetOrigin(
            currentOrigin: contentView.bounds.origin.y,
            downwardDelta: downwardDelta,
            trackHeight: trackHeight,
            viewportHeight: viewportHeight,
            contentHeight: contentHeight
        )
        contentView.scroll(to: NSPoint(x: contentView.bounds.origin.x, y: nextOrigin))
        reflectScrolledClipView(contentView)
    }

    override func layout() {
        super.layout()
        refreshSlimIndicator()
    }

    override func reflectScrolledClipView(_ cView: NSClipView) {
        super.reflectScrolledClipView(cView)
        refreshSlimIndicator()
        refreshRowHoverState()
    }

    override func scrollWheel(with event: NSEvent) {
        super.scrollWheel(with: event)
        refreshSlimIndicator()
        refreshRowHoverState()
    }

    private func refreshRowHoverState() {
        guard let documentView else { return }
        let rows = documentView.subviews.compactMap { $0 as? PanelHoverRow }
        guard !rows.isEmpty else { return }
        guard let window = window, window.isVisible else {
            rows.forEach { $0.setHoverState(false) }
            return
        }
        let screenPoint = window.mouseLocationOutsideOfEventStream
        let clipPoint = contentView.convert(screenPoint, from: nil)
        guard contentView.bounds.contains(clipPoint) else {
            rows.forEach { $0.setHoverState(false) }
            return
        }
        let documentPoint = documentView.convert(screenPoint, from: nil)
        var hoveredRow: PanelHoverRow?
        for row in rows where !row.isHidden && row.frame.contains(documentPoint) {
            hoveredRow = row
            break
        }
        for row in rows {
            row.setHoverState(row === hoveredRow)
        }
    }

    func refreshSlimIndicator() {
        guard !isHidden,
              let documentView else {
            indicator.isHidden = true
            return
        }
        let viewportHeight = contentView.bounds.height
        let contentHeight = max(documentView.bounds.height, documentView.frame.height)
        let overflow = contentHeight - viewportHeight
        guard overflow > 0.5, bounds.height > 0 else {
            indicator.isHidden = true
            return
        }

        let trackHeight = max(1, bounds.height - indicatorInset * 2)
        let knobHeight = ScrollIndicatorMath.knobHeight(
            trackHeight: trackHeight,
            viewportHeight: viewportHeight,
            contentHeight: contentHeight
        )
        let progress = max(0, min(1, contentView.bounds.origin.y / overflow))
        let travel = max(0, trackHeight - knobHeight)
        indicator.isHidden = false
        indicator.frame = NSRect(
            x: bounds.width - indicatorInset - indicatorHitWidth,
            y: indicatorInset + progress * travel,
            width: indicatorHitWidth,
            height: knobHeight
        )
        indicator.needsLayout = true
    }
}

final class PressableCardView: NSView {
    var onClick: (() -> Void)?
    var hoverTint = NSColor.white.withAlphaComponent(0.055)
    var pressedTint = NSColor.white.withAlphaComponent(0.10)
    var overlayCornerRadius: CGFloat = 0 {
        didSet { overlayLayer.cornerRadius = overlayCornerRadius }
    }
    var idleShadowOpacity: Float = 0
    var hoverShadowOpacity: Float?
    var pressedShadowOpacity: Float?
    private let overlayLayer = CALayer()
    private var trackingAreaRef: NSTrackingArea?
    private var isPressed = false
    private var keyboardFocusVisible = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        overlayLayer.frame = bounds
        overlayLayer.backgroundColor = NSColor.clear.cgColor
        overlayLayer.cornerRadius = overlayCornerRadius
        overlayLayer.masksToBounds = true
        layer?.addSublayer(overlayLayer)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        focusRingType = .none
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        overlayLayer.frame = bounds
        overlayLayer.cornerRadius = overlayCornerRadius
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = trackingAreaRef { removeTrackingArea(old) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        guard !isPressed else { return }
        setOverlay(hoverTint, duration: 0.14)
        setShadowOpacity(hoverShadowOpacity ?? idleShadowOpacity, duration: 0.14)
    }

    override func mouseExited(with event: NSEvent) {
        guard !isPressed else { return }
        setOverlay(.clear, duration: 0.16)
        setShadowOpacity(idleShadowOpacity, duration: 0.16)
    }

    override func mouseDown(with event: NSEvent) {
        isPressed = true
        setOverlay(pressedTint, duration: 0.05)
        setShadowOpacity(pressedShadowOpacity ?? idleShadowOpacity, duration: 0.05)
    }

    override func mouseUp(with event: NSEvent) {
        isPressed = false
        let point = convert(event.locationInWindow, from: nil)
        let inside = bounds.contains(point)
        setOverlay(inside ? hoverTint : .clear, duration: 0.12)
        setShadowOpacity(inside ? (hoverShadowOpacity ?? idleShadowOpacity) : idleShadowOpacity, duration: 0.12)
        if inside { onClick?() }
    }

    override var acceptsFirstResponder: Bool { onClick != nil }

    override func becomeFirstResponder() -> Bool {
        keyboardFocusVisible = !isPointerFocusEvent(NSApp.currentEvent)
        setFocusAppearance(keyboardFocusVisible)
        return true
    }

    override func resignFirstResponder() -> Bool {
        keyboardFocusVisible = false
        setFocusAppearance(false)
        return true
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 || event.keyCode == 49, let onClick {
            onClick()
        } else {
            super.keyDown(with: event)
        }
    }

    override func accessibilityPerformPress() -> Bool {
        guard let onClick else { return false }
        onClick()
        return true
    }

    private func setOverlay(_ color: NSColor, duration: CFTimeInterval) {
        CATransaction.begin()
        CATransaction.setAnimationDuration(duration)
        overlayLayer.backgroundColor = color.cgColor
        CATransaction.commit()
    }

    private func setShadowOpacity(_ opacity: Float, duration: CFTimeInterval) {
        guard let layer else { return }
        CATransaction.begin()
        CATransaction.setAnimationDuration(duration)
        layer.shadowOpacity = opacity
        CATransaction.commit()
    }

    private func setFocusAppearance(_ focused: Bool) {
        guard let layer else { return }
        layer.borderWidth = focused ? 1.5 : 0
        layer.borderColor = PinPillTheme.warmWhite.withAlphaComponent(0.92).cgColor
    }
}

final class FlippedContentView: NSView {
    override var isFlipped: Bool { true }
}

final class ClosureButton: NSButton {
    var handler: (() -> Void)?
    private var normalImage: NSImage?
    private var hoverImage: NSImage?
    private var normalBackground = NSColor.clear
    private var hoverBackground = NSColor.clear
    private var trackingAreaRef: NSTrackingArea?

    @objc private func invokeHandler() {
        handler?()
    }

    convenience init(image: NSImage, tooltip: String, handler: @escaping () -> Void) {
        self.init(image: image, target: nil, action: nil)
        self.handler = handler
        self.target = self
        self.action = #selector(invokeHandler)
        self.toolTip = tooltip
        self.setAccessibilityLabel(tooltip)
        self.isBordered = false
        self.imagePosition = .imageOnly
        self.focusRingType = .exterior
        self.wantsLayer = true
        self.layer?.cornerRadius = 6
        self.layer?.backgroundColor = NSColor.clear.cgColor
    }

    func configureHover(
        normalImage: NSImage,
        hoverImage: NSImage,
        normalBackground: NSColor,
        hoverBackground: NSColor
    ) {
        self.normalImage = normalImage
        self.hoverImage = hoverImage
        self.normalBackground = normalBackground
        self.hoverBackground = hoverBackground
        self.image = normalImage
        self.layer?.backgroundColor = normalBackground.cgColor
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = trackingAreaRef { removeTrackingArea(old) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        guard isEnabled else { return }
        if let hoverImage { image = hoverImage }
        layer?.backgroundColor = hoverBackground.cgColor
    }

    override func mouseExited(with event: NSEvent) {
        if let normalImage { image = normalImage }
        layer?.backgroundColor = normalBackground.cgColor
    }
}

private final class CompactOnboardingSceneView: NSView {
    private let lineWidths: [CGFloat] = [0.94, 0.82, 0.71, 0.58]
    private let symbols = [
        "clipboard",
        "paperplane",
        "bookmark",
        "tray",
        "slider.horizontal.3",
    ]

    override func draw(_ dirtyRect: NSRect) {
        let bounds = self.bounds
        let backgroundPath = NSBezierPath(
            roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
            xRadius: 8,
            yRadius: 8
        )
        NSColor(srgbRed: 0.067, green: 0.078, blue: 0.098, alpha: 1).setFill()
        backgroundPath.fill()
        NSColor.white.withAlphaComponent(0.055).setStroke()
        backgroundPath.lineWidth = 1
        backgroundPath.stroke()

        let pageLeft: CGFloat = 14
        let pageWidth: CGFloat = 132
        for index in 0..<16 {
            let width = pageWidth * lineWidths[index % lineWidths.count]
            let top = 12 + CGFloat(index) * 8
            let rect = NSRect(
                x: pageLeft,
                y: bounds.height - top - 4,
                width: width,
                height: 4
            )
            NSColor.white.withAlphaComponent(0.10).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 2, yRadius: 2).fill()
        }

        let selection = NSRect(
            x: 18,
            y: bounds.height - 34 - 70,
            width: 126,
            height: 70
        )
        NSColor(srgbRed: 0.02, green: 0.025, blue: 0.035, alpha: 0.22).setFill()
        NSBezierPath(rect: bounds).fill()
        // Restore the selected rows above the veil.
        NSGraphicsContext.saveGraphicsState()
        let clipPath = NSBezierPath(rect: selection)
        clipPath.addClip()
        NSColor(srgbRed: 0.067, green: 0.078, blue: 0.098, alpha: 1).setFill()
        NSBezierPath(rect: selection).fill()
        for index in 0..<16 {
            let width = pageWidth * lineWidths[index % lineWidths.count]
            let top = 12 + CGFloat(index) * 8
            let rect = NSRect(x: pageLeft, y: bounds.height - top - 4, width: width, height: 4)
            NSColor.white.withAlphaComponent(0.12).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 2, yRadius: 2).fill()
        }
        NSGraphicsContext.restoreGraphicsState()

        let selectionPath = NSBezierPath(rect: selection)
        selectionPath.lineWidth = 1.5
        PinPillTheme.amber.setStroke()
        selectionPath.stroke()
        PinPillTheme.amber.setFill()
        NSBezierPath(rect: NSRect(x: selection.minX - 3, y: selection.maxY - 4, width: 7, height: 7)).fill()
        let bottomHandle = NSRect(x: selection.maxX - 4, y: selection.minY - 3, width: 7, height: 7)
        NSBezierPath(rect: bottomHandle).fill()

        let keyRect = NSRect(x: bounds.maxX - 52, y: bounds.maxY - 28, width: 40, height: 16)
        let keyPath = NSBezierPath(roundedRect: keyRect, xRadius: 5, yRadius: 5)
        NSColor.black.withAlphaComponent(0.20).setFill()
        keyPath.fill()
        NSColor.white.withAlphaComponent(0.10).setStroke()
        keyPath.lineWidth = 1
        keyPath.stroke()
        let keyText = "⌘ ⇧ 2" as NSString
        let keyAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 8.2, weight: .semibold),
            .foregroundColor: NSColor(srgbRed: 0.62, green: 0.64, blue: 0.68, alpha: 1),
        ]
        let keySize = keyText.size(withAttributes: keyAttrs)
        keyText.draw(
            at: CGPoint(
                x: keyRect.midX - keySize.width / 2,
                y: keyRect.midY - keySize.height / 2
            ),
            withAttributes: keyAttrs
        )

        let dockWidth: CGFloat = 150
        let dockRect = NSRect(x: bounds.maxX - dockWidth - 12, y: 13, width: dockWidth, height: 34)
        let dockPath = NSBezierPath(roundedRect: dockRect, xRadius: 17, yRadius: 17)
        NSColor(srgbRed: 0.035, green: 0.043, blue: 0.055, alpha: 0.95).setFill()
        dockPath.fill()
        NSColor.white.withAlphaComponent(0.13).setStroke()
        dockPath.lineWidth = 1
        dockPath.stroke()

        let nodeSize: CGFloat = 22
        let nodeGap: CGFloat = 6
        var nodeX = dockRect.minX + 8
        for (index, symbolName) in symbols.enumerated() {
            let nodeRect = NSRect(
                x: nodeX,
                y: dockRect.midY - nodeSize / 2,
                width: nodeSize,
                height: nodeSize
            )
            let node = NSBezierPath(ovalIn: nodeRect)
            if index == 1 {
                PinPillTheme.amber.setFill()
            } else {
                NSColor(srgbRed: 0.137, green: 0.157, blue: 0.196, alpha: 1).setFill()
            }
            node.fill()
            let tint: NSColor = index == 1 ? PinPillTheme.amberInk : PinPillTheme.iconPearl
            let configured: NSImage
            if let glyphKind = PinPillGlyph.Kind(symbolName: symbolName) {
                configured = PinPillGlyph.image(glyphKind, size: 13, tint: tint)
            } else if let symbol = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) {
                let cfg = NSImage.SymbolConfiguration(pointSize: 10.5, weight: .semibold)
                    .applying(NSImage.SymbolConfiguration(hierarchicalColor: tint))
                configured = symbol.withSymbolConfiguration(cfg) ?? symbol
            } else {
                configured = NSImage(size: NSSize(width: 10.5, height: 10.5))
            }
            let symbolRect = NSRect(
                x: nodeRect.midX - configured.size.width / 2,
                y: nodeRect.midY - configured.size.height / 2,
                width: configured.size.width,
                height: configured.size.height
            )
            configured.draw(in: symbolRect)
            nodeX += nodeSize + nodeGap
        }
    }
}

final class DockActionCircleButton: NSButton {
    private var isHovering = false
    private var isPressed = false
    private var trackingAreaRef: NSTrackingArea?
    private let isSelected: Bool

    init(image: NSImage, tooltip: String, isSelected: Bool = false) {
        self.isSelected = isSelected
        super.init(frame: NSRect(x: 0, y: 0, width: 17, height: 17))
        self.image = image
        self.toolTip = tooltip
        self.isBordered = false
        self.imagePosition = .imageOnly
        self.imageScaling = .scaleNone
        self.contentTintColor = .white
        self.focusRingType = .exterior
        self.wantsLayer = true
        self.layer?.cornerRadius = 8.5
        self.layer?.backgroundColor = fillColor.cgColor
        self.layer?.borderWidth = 1
        self.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        self.setAccessibilityLabel(tooltip)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = trackingAreaRef { removeTrackingArea(old) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        updateFill()
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        updateFill()
    }

    override func highlight(_ flag: Bool) {
        super.highlight(flag)
        isPressed = flag
        updateFill()
    }

    private func updateFill() {
        layer?.backgroundColor = fillColor.cgColor
    }

    private var fillColor: NSColor {
        if isSelected {
            if isPressed { return PinPillTheme.successActionDeep }
            if isHovering { return PinPillTheme.successActionBright }
            return PinPillTheme.successAction
        }
        let color: NSColor
        if isPressed {
            color = PinPillTheme.amberDeep
        } else if isHovering {
            color = PinPillTheme.amberBright
        } else {
            color = PinPillTheme.amber
        }
        return color
    }
}

final class MenuPopoverController: NSViewController {
    var onAction: ((String) -> Void)?
    var onCopyRecent: ((CaptureBundle) -> Void)?
    var onCopySaved: ((VaultStore.SavedSlice) -> Void)?

    private let onboardingView = NSView()
    private let mainView = NSView()
    private let inboxView = NSView()
    private let settingsView = NSView()
    private let dockManagerView = NSView()
    private let allRecentView = NSView()
    private let favoritesView = NSView()
    private let allInboxView = NSView()
    private let allInboxCard = NSView()
    private var navigationStack: [NSView] = []

    // Header
    private let gearDot = NSView()
    private weak var onboardingPrimaryRef: NSButton?
    private weak var captureCardRef: PressableCardView?

    private let inboxBadge = CountBadgeView()
    private weak var inboxIconButton: NSButton?
    private let recentCard = NSView()
    private let recentEmptyLabel = NSTextField(labelWithString: "暂无最近截图")
    private let recentRecovery = NSView()
    private let viewAllRecentBtn = NSButton()

    // All-recent inline list
    private let allRecentCard = NSView()
    private let allRecentScroll = SlimScrollView()
    private let allRecentDoc = FlippedContentView()
    private let allRecentEmptyLabel = NSTextField(labelWithString: "还没有截图记录")
    private let allRecentRecovery = NSView()

    private let inboxGrid = FlippedContentView()
    private let inboxScroll = SlimScrollView()
    private let inboxEmptyLabel = NSTextField(labelWithString: "暂存箱是空的")
    private let inboxRecovery = NSView()
    private let inboxPackBtn = ColorHoverButton(frame: .zero)
    private let clearInboxBtn = NSButton()

    private let favoritesGrid = FlippedContentView()
    private let favoritesScroll = SlimScrollView()
    private let favoritesEmptyLabel = NSTextField(labelWithString: "收藏夹是空的")
    private let clearFavoritesBtn = NSButton()

    // In-panel clear confirmation
    private let clearConfirmOverlay = ClearConfirmOverlayView(frame: .zero)
    private weak var clearConfirmHiddenView: NSView?
    private weak var clearConfirmReturnTrigger: NSView?
    private var clearConfirmKind: ClearConfirmKind?
    private var clearConfirmKeyMonitor: Any?

    private let allInboxScroll = SlimScrollView()
    private let allInboxDoc = FlippedContentView()
    private let allInboxEmptyLabel = NSTextField(labelWithString: "暂存箱是空的")
    private let allInboxRecovery = NSView()

    // Settings rows
    private let scIcon = NSImageView()
    private let scSwitch = PermissionStatusButton(frame: .zero)
    private let axIcon = NSImageView()
    private let axSwitch = PermissionStatusButton(frame: .zero)
    private let autoSendIcon = NSImageView()
    private let autoSendSwitch = PermissionStatusButton(frame: .zero)

    // +/- Dock manager container
    private let dockListStack = FlippedContentView()

    private var pollTimer: Timer?
    private let amber = PinPillTheme.amber
    private let amberBright = PinPillTheme.amberBright
    private let amberDeep = PinPillTheme.amberDeep
    private let amberDarkInk = PinPillTheme.amberInk
    private let amberSurface = PinPillTheme.amberSurface
    private let amberBorder = PinPillTheme.amberBorder
    private let danger = PinPillTheme.danger
    private let dangerSurface = PinPillTheme.dangerSurface
    private let dangerBorder = PinPillTheme.dangerBorder
    private let panelBG = PinPillTheme.panel
    private let groupBG = PinPillTheme.group
    private let groupHover = PinPillTheme.groupHover
    private let listBG = PinPillTheme.list
    private let ink = PinPillTheme.ink
    private let mutedInk = PinPillTheme.mutedInk
    private let subtleInk = PinPillTheme.subtleInk
    private var opticalIconCache: [String: NSImage] = [:]

    private enum IconMetrics {
        static let panel: CGFloat = 12.5
        static let optical: CGFloat = 12
        static let gridMore: CGFloat = 18
        static let compact: CGFloat = 14
        static let micro: CGFloat = 8
        static let route: CGFloat = 20
        static let dockSystem: CGFloat = 18
    }

    private enum GridMetrics {
        static let columns = 3
        static let cellWidth: CGFloat = 96
        static let cellHeight: CGFloat = 72
        static let gap: CGFloat = 14
        static let outerPadding: CGFloat = 12
    }

    private func sfIcon(
        _ name: String,
        size: CGFloat = 14,
        tint: NSColor = .white,
        relief: Bool = false
    ) -> NSImage {
        let colored: NSImage
        if let glyphKind = PinPillGlyph.Kind(symbolName: name) {
            // The custom family fills its 24 pt source canvas more modestly than
            // SF Symbols. Match their optical bounds before applying relief.
            let glyphSize = glyphKind.usesBundledAsset ? size : size * 1.3
            colored = PinPillGlyph.image(glyphKind, size: glyphSize, tint: tint)
        } else {
            let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage()
            let cfg = NSImage.SymbolConfiguration(pointSize: size, weight: .medium)
                .applying(NSImage.SymbolConfiguration(hierarchicalColor: tint))
            colored = base.withSymbolConfiguration(cfg) ?? base
        }
        guard relief else { return colored }
        return addIconRelief(to: colored)
    }

    private func addIconRelief(to colored: NSImage) -> NSImage {

        let padding: CGFloat = 2
        let canvas = NSSize(
            width: max(1, colored.size.width) + padding * 2,
            height: max(1, colored.size.height) + padding * 2
        )
        return NSImage(size: canvas, flipped: false) { rect in
            let glyphRect = rect.insetBy(dx: padding, dy: padding)

            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.68)
            shadow.shadowBlurRadius = 1.25
            shadow.shadowOffset = CGSize(width: 0.35, height: -1.15)
            NSGraphicsContext.saveGraphicsState()
            shadow.set()
            colored.draw(in: glyphRect)
            NSGraphicsContext.restoreGraphicsState()

            colored.draw(in: glyphRect)

            if let ctx = NSGraphicsContext.current?.cgContext,
               let gradient = CGGradient(
                   colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                   colors: [
                       NSColor.white.withAlphaComponent(0.58).cgColor,
                       NSColor.white.withAlphaComponent(0.0).cgColor,
                       NSColor.black.withAlphaComponent(0.22).cgColor
                   ] as CFArray,
                   locations: [0.0, 0.48, 1.0]
               ) {
                ctx.saveGState()
                ctx.setBlendMode(.sourceAtop)
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: glyphRect.midX, y: glyphRect.maxY),
                    end: CGPoint(x: glyphRect.midX, y: glyphRect.minY),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
                ctx.restoreGState()
            }
            return true
        }
    }

    /// Normalize the visible alpha bounds rather than the nominal point size.
    /// A gear, a wide tray, and a narrow bookmark can then occupy the same
    /// optical box despite coming from different icon systems.
    private func opticalIcon(
        _ symbol: String,
        target: CGFloat,
        tint: NSColor = PinPillTheme.iconPearl,
        relief: Bool = true
    ) -> NSImage {
        let key = "\(symbol)|\(target)|\(tint.description)|\(relief)"
        if let cached = opticalIconCache[key] { return cached }

        let source: NSImage
        if let glyphKind = PinPillGlyph.Kind(symbolName: symbol) {
            source = PinPillGlyph.image(glyphKind, size: 72, tint: tint)
        } else {
            source = sfIcon(symbol, size: 72, tint: tint, relief: false)
        }

        guard let bounds = alphaBounds(of: source),
              bounds.width > 0,
              bounds.height > 0 else {
            return source
        }

        let raster: CGFloat = 72
        let targetVisible = max(1, target)
        let scale = targetVisible / max(bounds.width, bounds.height)
        let canvasSize = targetVisible + 2
        let fullSide = raster * scale
        let bboxWidth = bounds.width * scale
        let bboxHeight = bounds.height * scale
        let fullRect = NSRect(
            x: (canvasSize - bboxWidth) / 2 - bounds.minX * scale,
            y: (canvasSize - bboxHeight) / 2 - bounds.minY * scale,
            width: fullSide,
            height: fullSide
        )

        let normalized = NSImage(
            size: NSSize(width: canvasSize, height: canvasSize),
            flipped: false
        ) { _ in
            source.draw(in: fullRect, from: .zero, operation: .sourceOver, fraction: 1)
            return true
        }
        let result = relief ? addIconRelief(to: normalized) : normalized
        opticalIconCache[key] = result
        return result
    }

    private func alphaBounds(of image: NSImage) -> CGRect? {
        let raster = 72
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: raster,
            pixelsHigh: raster,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bitmapFormat: [],
            bytesPerRow: 0,
            bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: rep) else {
            return nil
        }
        rep.size = NSSize(width: raster, height: raster)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: raster, height: raster).fill()
        image.draw(
            in: NSRect(x: 0, y: 0, width: raster, height: raster),
            from: .zero,
            operation: .sourceOver,
            fraction: 1
        )
        context.flushGraphics()
        NSGraphicsContext.restoreGraphicsState()

        var minX = raster
        var minY = raster
        var maxX = -1
        var maxY = -1
        for y in 0..<raster {
            for x in 0..<raster {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
                      color.alphaComponent > 0.03 else {
                    continue
                }
                minX = min(minX, x)
                minY = min(minY, y)
                maxX = max(maxX, x)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return CGRect(
            x: minX,
            y: minY,
            width: maxX - minX + 1,
            height: maxY - minY + 1
        )
    }

    private func clipboardIcon(size: CGFloat, tint: NSColor, relief: Bool = true) -> NSImage {
        let symbol = NSImage(systemSymbolName: "clipboard.fill", accessibilityDescription: nil) != nil
            ? "clipboard.fill"
            : "clipboard"
        return sfIcon(symbol, size: size, tint: tint, relief: relief)
    }

    private func paperPlaneTrailIcon(size: CGFloat, tint: NSColor) -> NSImage {
        let scale = size / 24
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: x * scale, y: (24 - y) * scale)
        }

        return NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            tint.setStroke()

            let trail = NSBezierPath()
            trail.move(to: point(2.8, 19.6))
            trail.curve(
                to: point(8.1, 15.9),
                controlPoint1: point(5.1, 19.3),
                controlPoint2: point(6.9, 18.1)
            )
            trail.lineWidth = 1.55 * scale
            trail.lineCapStyle = .round
            trail.setLineDash([0.1 * scale, 2.8 * scale], count: 2, phase: 0)
            trail.stroke()

            let body = NSBezierPath()
            body.move(to: point(20.2, 4.1))
            body.line(to: point(7, 9.1))
            body.line(to: point(11.4, 11.3))
            body.line(to: point(14.8, 18.1))
            body.close()
            body.lineWidth = 1.65 * scale
            body.lineCapStyle = .round
            body.lineJoinStyle = .round
            body.stroke()

            let fold = NSBezierPath()
            fold.move(to: point(11.4, 11.3))
            fold.line(to: point(20.2, 4.1))
            fold.lineWidth = 1.65 * scale
            fold.lineCapStyle = .round
            fold.stroke()
            return true
        }
    }

    private func makeIconBtn(
        _ symbol: String,
        tooltip: String,
        x: CGFloat,
        y: CGFloat,
        size: CGFloat = 32,
        symbolSize: CGFloat = IconMetrics.panel,
        opticalSize: CGFloat? = nil,
        tint: NSColor? = nil,
        bg: NSColor = .clear,
        action: Selector
    ) -> NSButton {
        let resolvedTint = tint ?? PinPillTheme.iconPearl
        let image: NSImage
        if let opticalSize {
            image = opticalIcon(
                symbol,
                target: opticalSize,
                tint: resolvedTint,
                relief: true
            )
        } else {
            image = sfIcon(
                symbol,
                size: symbolSize,
                tint: resolvedTint,
                relief: true
            )
        }
        let b = NSButton(
            image: image,
            target: self,
            action: action
        )
        b.isBordered = false
        b.imagePosition = .imageOnly
        b.toolTip = tooltip
        b.setAccessibilityLabel(tooltip)
        b.wantsLayer = true
        b.focusRingType = .exterior
        b.layer?.cornerRadius = 7
        b.layer?.backgroundColor = bg.cgColor
        b.frame = NSRect(x: x, y: y, width: size, height: size)
        return b
    }

    private func makeBackButton(tooltip: String, y: CGFloat, action: Selector) -> NSButton {
        makeIconBtn(
            "chevron.left",
            tooltip: tooltip,
            x: 6,
            y: y,
            size: 26,
            symbolSize: 13,
            tint: PinPillTheme.iconPearl,
            bg: .clear,
            action: action
        )
    }

    private func makeMenuRow(_ symbol: String, title: String, y: CGFloat, width: CGFloat, tint: NSColor? = nil, action: Selector) -> NSButton {
        let b = NSButton(title: "  \(title)", target: self, action: action)
        b.image = sfIcon(symbol, size: IconMetrics.compact, tint: tint ?? mutedInk, relief: true)
        b.imagePosition = .imageLeft
        b.alignment = .left
        b.isBordered = false
        b.wantsLayer = true
        b.font = NSFont.systemFont(ofSize: 12.2, weight: .medium)
        b.contentTintColor = tint ?? ink.withAlphaComponent(0.88)
        b.layer?.cornerRadius = 8
        b.layer?.backgroundColor = groupBG.cgColor
        b.layer?.borderWidth = 1
        b.layer?.borderColor = NSColor.white.withAlphaComponent(0.055).cgColor
        b.frame = NSRect(x: 18, y: y, width: width, height: 38)
        return b
    }

    private func configureActionButton(_ b: NSButton, title: String, symbol: String, tint: NSColor, bg: NSColor, action: Selector) {
        b.title = "  \(title)"
        b.image = sfIcon(symbol, size: IconMetrics.compact, tint: tint, relief: true)
        b.imagePosition = .imageLeft
        b.imageHugsTitle = true
        b.alignment = .center
        b.isBordered = false
        b.wantsLayer = true
        b.font = NSFont.systemFont(ofSize: 11.4, weight: .medium)
        b.contentTintColor = tint
        b.focusRingType = .exterior
        b.layer?.cornerRadius = 7
        b.layer?.backgroundColor = bg.cgColor
        b.target = self
        b.action = action
    }

    private func makeRecoveryButton(title: String, symbol: String, action: Selector) -> NSButton {
        let b = NSButton(title: "  \(title)", target: self, action: action)
        b.image = sfIcon(symbol, size: 11.5, tint: PinPillTheme.iconPearl, relief: true)
        b.imagePosition = .imageLeft
        b.imageHugsTitle = true
        b.alignment = .center
        b.isBordered = false
        b.wantsLayer = true
        b.font = NSFont.systemFont(ofSize: 10.2, weight: .medium)
        b.contentTintColor = ink.withAlphaComponent(0.9)
        b.layer?.cornerRadius = 6
        b.layer?.backgroundColor = PinPillTheme.groupHover.cgColor
        b.layer?.borderWidth = 1
        b.layer?.borderColor = NSColor.white.withAlphaComponent(0.085).cgColor
        b.focusRingType = .exterior
        b.setAccessibilityLabel(title)
        return b
    }

    private func configureRecovery(
        _ container: NSView,
        folderTitle: String,
        folderAction: Selector
    ) {
        container.subviews.forEach { $0.removeFromSuperview() }
        let folder = makeRecoveryButton(title: folderTitle, symbol: "folder", action: folderAction)
        let log = makeRecoveryButton(title: "查看日志", symbol: "doc.text.magnifyingglass", action: #selector(tapOpenLog))
        let folderW: CGFloat = folderTitle.count > 5 ? 112 : 96
        let logW: CGFloat = 88
        let gap: CGFloat = 8
        let totalW = folderW + gap + logW
        let startX = max(0, (container.bounds.width - totalW) / 2)
        folder.frame = NSRect(x: startX, y: 0, width: folderW, height: 28)
        log.frame = NSRect(x: startX + folderW + gap, y: 0, width: logW, height: 28)
        container.addSubview(folder)
        container.addSubview(log)
    }

    private func makeActionButton(title: String, symbol: String, tint: NSColor, bg: NSColor, action: Selector) -> NSButton {
        let b = NSButton()
        configureActionButton(b, title: title, symbol: symbol, tint: tint, bg: bg, action: action)
        return b
    }

    private func makeBrandMark(x: CGFloat, y: CGFloat, size: CGFloat) -> NSView {
        let logo = NSImageView(frame: NSRect(x: x, y: y, width: size, height: size))
        if let p = Bundle.main.path(forResource: "macsky_logo_orange", ofType: "png"),
           let img = NSImage(contentsOfFile: p) {
            logo.image = img
            logo.imageScaling = .scaleProportionallyUpOrDown
        } else if let p = Bundle.main.path(forResource: "macsky_logo", ofType: "png"),
           let img = NSImage(contentsOfFile: p) {
            img.isTemplate = true
            logo.image = img
            logo.contentTintColor = amber
            logo.imageScaling = .scaleProportionallyUpOrDown
        }
        logo.setAccessibilityElement(false)
        return logo
    }

    private func makeIconTile(
        symbol: String,
        frame: NSRect,
        tint: NSColor,
        symbolSize: CGFloat = IconMetrics.panel,
        opticalSize: CGFloat? = nil
    ) -> NSView {
        let tile = NSView(frame: frame)
        let icon = NSImageView(frame: NSRect(x: 4, y: 4, width: 24, height: 24))
        if let opticalSize {
            icon.image = opticalIcon(
                symbol,
                target: opticalSize,
                tint: tint,
                relief: true
            )
        } else {
            icon.image = sfIcon(symbol, size: symbolSize, tint: tint, relief: true)
        }
        icon.imageScaling = .scaleProportionallyDown
        icon.imageAlignment = .alignCenter
        icon.setAccessibilityElement(false)
        tile.addSubview(icon)
        return tile
    }

    private func croppedImage(_ image: NSImage, aspectRatio: CGFloat) -> NSImage {
        var proposed = NSRect(origin: .zero, size: image.size)
        guard let cg = image.cgImage(forProposedRect: &proposed, context: nil, hints: nil), cg.width > 0, cg.height > 0 else {
            return image
        }
        let sourceRatio = CGFloat(cg.width) / CGFloat(cg.height)
        let crop: CGRect
        if sourceRatio > aspectRatio {
            let width = CGFloat(cg.height) * aspectRatio
            crop = CGRect(x: (CGFloat(cg.width) - width) / 2, y: 0, width: width, height: CGFloat(cg.height))
        } else {
            let height = CGFloat(cg.width) / aspectRatio
            crop = CGRect(x: 0, y: (CGFloat(cg.height) - height) / 2, width: CGFloat(cg.width), height: height)
        }
        guard let cropped = cg.cropping(to: crop.integral) else { return image }
        return NSImage(cgImage: cropped, size: NSSize(width: cropped.width, height: cropped.height))
    }

    private func gridHeight(forDisplayed displayed: Int) -> CGFloat {
        guard displayed > 0 else { return 80 }
        let rows = Int(ceil(Double(displayed) / Double(GridMetrics.columns)))
        let cellsHeight = CGFloat(rows) * GridMetrics.cellHeight
        let gapsHeight = CGFloat(max(0, rows - 1)) * GridMetrics.gap
        return GridMetrics.outerPadding * 2 + cellsHeight + gapsHeight
    }

    private func gridCellFrame(at index: Int, in width: CGFloat) -> NSRect {
        let columnsWidth = CGFloat(GridMetrics.columns) * GridMetrics.cellWidth
            + CGFloat(GridMetrics.columns - 1) * GridMetrics.gap
        let startX = max(GridMetrics.outerPadding, (width - columnsWidth) / 2)
        let column = index % GridMetrics.columns
        let row = index / GridMetrics.columns
        return NSRect(
            x: startX + CGFloat(column) * (GridMetrics.cellWidth + GridMetrics.gap),
            y: GridMetrics.outerPadding + CGFloat(row) * (GridMetrics.cellHeight + GridMetrics.gap),
            width: GridMetrics.cellWidth,
            height: GridMetrics.cellHeight
        )
    }

    private func mainHeight(for itemCount: Int, hasWarning: Bool) -> CGFloat {
        let visibleRows = max(0, min(itemCount, 3))
        let cardH: CGFloat
        if visibleRows > 0 {
            cardH = CGFloat(visibleRows) * rowPitch
        } else {
            cardH = hasWarning ? 72 : 36
        }
        return 104 + cardH
    }

    private func allRecentPanelHeight(for itemCount: Int, hasWarning: Bool) -> CGFloat {
        let visibleRows = max(0, min(itemCount, 6))
        let cardH: CGFloat
        if visibleRows > 0 {
            cardH = CGFloat(visibleRows) * rowPitch
        } else {
            cardH = hasWarning ? 72 : 36
        }
        return 54 + cardH
    }

    private func inboxPanelHeight(for itemCount: Int) -> CGFloat {
        inboxH
    }

    private func favoritesPanelHeight(for itemCount: Int) -> CGFloat {
        favoritesH
    }

    private func scrollingPanelHeight(for itemCount: Int) -> CGFloat {
        allInboxH
    }

    private let rowPitch: CGFloat = 36
    private let panelW: CGFloat = 328
    private let compactH: CGFloat = 212
    private let onboardingH: CGFloat = 256
    private let settingsH: CGFloat = 324
    private let inboxH: CGFloat = 282
    private let favoritesH: CGFloat = 272
    private let allInboxH: CGFloat = 272
    private let managerH: CGFloat = 346
    private let allRecentH: CGFloat = 270
    var onResize: ((NSSize) -> Void)?

    private func loadOrbIcon(for act: RouteAction) -> NSImage {
        if let url = AppRegistry.applicationURL(for: act) {
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = NSSize(width: 24, height: 24)
            return icon
        }
        let symbol: String
        let tint: NSColor
        switch act {
        case .antigravity: symbol = "sparkles"; tint = PinPillTheme.iconPearl
        case .codex: symbol = "bubble.left.and.text.bubble.right"; tint = PinPillTheme.iconPearl
        case .claude: symbol = "brain"; tint = PinPillTheme.iconPearl
        case .chrome: symbol = "globe"; tint = PinPillTheme.iconPearl
        case .obsidian: symbol = "bookmark.fill"; tint = PinPillTheme.iconPearl
        case .inbox: symbol = "tray.fill"; tint = PinPillTheme.iconPearl
        case .clipboard:
            return clipboardIcon(size: IconMetrics.dockSystem, tint: PinPillTheme.iconPearl)
        default: symbol = "square.grid.2x2"; tint = PinPillTheme.iconPearl
        }
        return sfIcon(symbol, size: IconMetrics.dockSystem, tint: tint, relief: true)
    }

    private func firstFocusable(in root: NSView) -> NSView? {
        if root.isHidden { return nil }
        if let button = root as? NSButton, button.isEnabled {
            return button
        }
        if let card = root as? PressableCardView, card.onClick != nil {
            return card
        }
        if let row = root as? PanelHoverRow, row.onPress != nil {
            return row
        }
        for child in root.subviews {
            if let match = firstFocusable(in: child) { return match }
        }
        return nil
    }

    private func initialFocusTarget(for target: NSView) -> NSView? {
        if target === onboardingView { return onboardingPrimaryRef }
        if target === mainView { return captureCardRef }
        if target === settingsView { return scSwitch }
        return firstFocusable(in: target)
    }

    private func showOnly(_ target: NSView) {
        dismissClearConfirmation(restoreFocus: false)
        let recentLoad = CacheStore.loadWithStatus()
        let recentHasWarning = recentLoad.warning != nil
        let newH: CGFloat
        if target === onboardingView { newH = onboardingH }
        else if target === dockManagerView { newH = managerH }
        else if target === settingsView { newH = settingsH }
        else if target === inboxView { newH = inboxPanelHeight(for: InboxStore.load().count) }
        else if target === favoritesView { newH = favoritesPanelHeight(for: VaultStore.savedSlices().count) }
        else if target === allInboxView { newH = scrollingPanelHeight(for: InboxStore.load().count) }
        else if target === allRecentView {
            newH = allRecentPanelHeight(
                for: recentLoad.items.count,
                hasWarning: recentHasWarning
            )
        } else {
            newH = mainHeight(
                for: min(recentLoad.items.count, 3),
                hasWarning: recentHasWarning
            )
        }
        let newSize = NSSize(width: panelW, height: newH)
        view.frame = NSRect(origin: .zero, size: newSize)
        preferredContentSize = newSize
        onResize?(newSize)

        if target === onboardingView {
            onboardingView.frame = NSRect(origin: .zero, size: newSize)
        } else if target === settingsView {
            settingsView.frame = NSRect(origin: .zero, size: newSize)
        } else if target === dockManagerView {
            dockManagerView.frame = NSRect(origin: .zero, size: newSize)
            dockListStack.frame = NSRect(x: 10, y: 10, width: panelW - 20, height: managerH - 52)
            rebuildDockManagerRows()
        } else if target === mainView {
            mainView.frame = NSRect(origin: .zero, size: newSize)
            rebuildRecentList()
        } else if target === inboxView {
            inboxView.frame = NSRect(origin: .zero, size: newSize)
            rebuildInboxGrid()
        } else if target === favoritesView {
            favoritesView.frame = NSRect(origin: .zero, size: newSize)
            rebuildFavoritesGrid()
        } else if target === allInboxView {
            allInboxView.frame = NSRect(origin: .zero, size: newSize)
            let cardW = panelW - 36
            let cardH = newH - 80
            allInboxCard.frame = NSRect(x: 18, y: 18, width: cardW, height: cardH)
            allInboxScroll.frame = allInboxCard.bounds
            allInboxEmptyLabel.frame = NSRect(x: 0, y: (cardH - 20) / 2, width: cardW, height: 20)
            allInboxRecovery.frame = NSRect(
                x: 0,
                y: (cardH - 20) / 2 - 38,
                width: cardW,
                height: 28
            )
            rebuildAllInboxList()
        } else if target === allRecentView {
            allRecentView.frame = NSRect(origin: .zero, size: newSize)
            let cardW = panelW - 20
            let cardH = newH - 54
            allRecentCard.frame = NSRect(x: 10, y: 12, width: cardW, height: cardH)
            allRecentScroll.frame = allRecentCard.bounds
            allRecentEmptyLabel.frame = NSRect(x: 0, y: (cardH - 20) / 2, width: cardW, height: 20)
            allRecentRecovery.frame = NSRect(
                x: 0,
                y: (cardH - 20) / 2 - 38,
                width: cardW,
                height: 28
            )
            rebuildAllRecentList()
        }

        onboardingView.isHidden = (target !== onboardingView)
        mainView.isHidden = (target !== mainView)
        inboxView.isHidden = (target !== inboxView)
        settingsView.isHidden = (target !== settingsView)
        dockManagerView.isHidden = (target !== dockManagerView)
        allRecentView.isHidden = (target !== allRecentView)
        favoritesView.isHidden = (target !== favoritesView)
        allInboxView.isHidden = (target !== allInboxView)

        if let window = view.window {
            window.autorecalculatesKeyViewLoop = true
            window.recalculateKeyViewLoop()
            if let focus = initialFocusTarget(for: target) {
                window.initialFirstResponder = focus
                #if PINPILL_PREVIEW_RENDERER
                window.makeFirstResponder(nil)
                #else
                if isPointerFocusEvent(NSApp.currentEvent)
                    && !(focus is PressableCardView)
                    && !(focus is PermissionStatusButton) {
                    window.makeFirstResponder(nil)
                } else {
                    window.makeFirstResponder(focus)
                }
                #endif
            }
        }
    }

    override func loadView() {
        let w = panelW
        let h = compactH
        let root = NSView(frame: NSRect(x: 0, y: 0, width: w, height: h))
        root.appearance = NSAppearance(named: .darkAqua)
        root.wantsLayer = true
        root.layer?.cornerRadius = 10
        root.layer?.masksToBounds = true
        root.layer?.backgroundColor = panelBG.cgColor
        root.layer?.borderWidth = 1
        root.layer?.borderColor = NSColor.white.withAlphaComponent(0.105).cgColor

        // ==================== 0. FIRST-RUN GUIDE ====================
        onboardingView.frame = NSRect(x: 0, y: 0, width: w, height: onboardingH)
        onboardingView.isHidden = true
        let guideMark = makeBrandMark(x: 10, y: onboardingH - 31, size: 18)
        onboardingView.addSubview(guideMark)
        let guideTitle = NSTextField(labelWithString: "开始使用 PinPill")
        guideTitle.font = NSFont.systemFont(ofSize: 14, weight: .semibold)
        guideTitle.textColor = ink
        guideTitle.frame = NSRect(x: 36, y: onboardingH - 31, width: 220, height: 18)
        onboardingView.addSubview(guideTitle)

        let guideScene = CompactOnboardingSceneView(
            frame: NSRect(x: 10, y: 60, width: w - 20, height: 150)
        )
        onboardingView.addSubview(guideScene)

        let guideStart = NSButton(title: "  开始划选", target: self, action: #selector(tapOnboardingStart))
        guideStart.image = sfIcon(
            "viewfinder",
            size: 15,
            tint: PinPillTheme.primaryActionForeground,
            relief: true
        )
        guideStart.imagePosition = .imageLeft
        guideStart.imageHugsTitle = true
        guideStart.alignment = .center
        guideStart.isBordered = false
        guideStart.wantsLayer = true
        let guideFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        guideStart.font = guideFont
        guideStart.attributedTitle = NSAttributedString(
            string: "  开始划选",
            attributes: [
                .font: guideFont,
                .foregroundColor: PinPillTheme.primaryActionForeground
            ]
        )
        guideStart.contentTintColor = PinPillTheme.primaryActionForeground
        guideStart.layer?.cornerRadius = 9
        guideStart.layer?.backgroundColor = amber.cgColor
        guideStart.focusRingType = .exterior
        guideStart.frame = NSRect(x: 10, y: 10, width: w - 116, height: 38)
        guideStart.setAccessibilityLabel("开始划选，Command Shift 2")
        guideStart.setAccessibilityHelp("关闭引导并立即定格当前屏幕")
        onboardingView.addSubview(guideStart)
        onboardingPrimaryRef = guideStart

        let guideLater = NSButton(title: "关闭", target: self, action: #selector(tapOnboardingDone))
        guideLater.isBordered = false
        guideLater.wantsLayer = true
        let laterFont = NSFont.systemFont(ofSize: 11.5, weight: .medium)
        guideLater.font = laterFont
        guideLater.attributedTitle = NSAttributedString(
            string: "关闭",
            attributes: [.font: laterFont, .foregroundColor: ink]
        )
        guideLater.contentTintColor = ink
        guideLater.layer?.cornerRadius = 9
        guideLater.layer?.backgroundColor = groupBG.cgColor
        guideLater.layer?.borderWidth = 1
        guideLater.layer?.borderColor = NSColor.white.withAlphaComponent(0.07).cgColor
        guideLater.focusRingType = .exterior
        guideLater.frame = NSRect(x: w - 98, y: 10, width: 88, height: 38)
        guideLater.setAccessibilityLabel("关闭，进入主面板")
        onboardingView.addSubview(guideLater)
        root.addSubview(onboardingView)

        // ==================== 1. MAIN VIEW ====================
        mainView.frame = NSRect(x: 0, y: 0, width: w, height: h)
        let brandMark = makeBrandMark(x: 10, y: h - 29, size: 16)
        mainView.addSubview(brandMark)

        let brand = NSTextField(labelWithString: "PinPill")
        brand.font = NSFont.systemFont(ofSize: 13.7, weight: .semibold)
        brand.textColor = ink
        brand.frame = NSRect(x: 33, y: h - 29, width: 140, height: 18)
        mainView.addSubview(brand)

        let settingsBtn = makeIconBtn(
            "gearshape",
            tooltip: "设置",
            x: w - 36,
            y: h - 34,
            size: 26,
            opticalSize: IconMetrics.optical,
            action: #selector(showSettings)
        )
        mainView.addSubview(settingsBtn)

        let favoritesBtn = makeIconBtn(
            "bookmark",
            tooltip: "收藏夹",
            x: w - 62,
            y: h - 34,
            size: 26,
            opticalSize: IconMetrics.optical,
            action: #selector(showFavorites)
        )
        mainView.addSubview(favoritesBtn)

        let inboxBtn = makeIconBtn(
            "tray",
            tooltip: "暂存箱",
            x: w - 88,
            y: h - 34,
            size: 26,
            opticalSize: IconMetrics.optical,
            action: #selector(showInboxSheet)
        )
        inboxIconButton = inboxBtn
        inboxBadge.frame = NSRect(
            x: inboxBtn.frame.maxX - 13,
            y: inboxBtn.frame.maxY - 13,
            width: 13,
            height: 13
        )
        inboxBadge.countText = "0"
        inboxBadge.setAccessibilityElement(true)
        inboxBadge.setAccessibilityRole(.staticText)
        mainView.addSubview(inboxBtn)
        mainView.addSubview(inboxBadge)

        let capture = PressableCardView(frame: NSRect(x: 10, y: h - 73, width: w - 20, height: 34))
        capture.wantsLayer = true
        capture.layer?.cornerRadius = 9
        capture.layer?.backgroundColor = amber.cgColor
        capture.layer?.shadowColor = NSColor.black.cgColor
        capture.layer?.shadowRadius = 3
        capture.layer?.shadowOffset = CGSize(width: 0, height: -1.5)
        capture.overlayCornerRadius = 9
        capture.idleShadowOpacity = 0.18
        capture.hoverShadowOpacity = 0.38
        capture.pressedShadowOpacity = 0.08
        capture.hoverTint = amberDeep
        capture.pressedTint = PinPillTheme.amberSwitch
        let capIcon = NSImageView(frame: NSRect(x: 9, y: 9.5, width: 15, height: 15))
        capIcon.image = sfIcon(
            "viewfinder",
            size: 14,
            tint: PinPillTheme.primaryActionForeground,
            relief: true
        )
        capture.addSubview(capIcon)
        let capLabel = NSTextField(labelWithString: "划选区域")
        capLabel.font = NSFont.systemFont(ofSize: 13.7, weight: .bold)
        capLabel.textColor = PinPillTheme.primaryActionForeground
        capLabel.frame = NSRect(x: 31, y: 8.5, width: 62, height: 17)
        capture.addSubview(capLabel)
        let capHint = NSTextField(labelWithString: "框选后发送给 AI")
        capHint.font = NSFont.systemFont(ofSize: 9.2, weight: .medium)
        capHint.textColor = PinPillTheme.primaryActionSecondaryForeground
        capHint.frame = NSRect(x: 99, y: 10.5, width: 92, height: 13)
        capture.addSubview(capHint)
        let capKey = ShortcutClusterView(
            symbols: ["⌘", "⇧", "2"],
            inkHeight: 7.2,
            gapRatio: 0.5
        )
        capKey.frame = NSRect(
            x: capture.bounds.width - 9 - capKey.clusterWidth,
            y: 8,
            width: capKey.clusterWidth,
            height: 18
        )
        capture.addSubview(capKey)
        capture.onClick = { [weak self] in self?.tapCapture() }
        capture.setAccessibilityLabel("划选区域，快捷键 Command Shift 2")
        capture.setAccessibilityHelp("定格当前屏幕并拖动选择要发送给 AI 的区域")
        mainView.addSubview(capture)
        captureCardRef = capture

        let recentTitle = NSTextField(labelWithString: "最近截图")
        recentTitle.font = NSFont.systemFont(ofSize: 9.2, weight: .semibold)
        recentTitle.textColor = mutedInk
        recentTitle.frame = NSRect(x: 11, y: h - 91, width: 90, height: 13)
        mainView.addSubview(recentTitle)

        viewAllRecentBtn.title = "更多"
        viewAllRecentBtn.target = self
        viewAllRecentBtn.action = #selector(showAllRecent)
        viewAllRecentBtn.isBordered = false
        viewAllRecentBtn.focusRingType = .exterior
        viewAllRecentBtn.alignment = .right
        viewAllRecentBtn.font = NSFont.systemFont(ofSize: 9.2, weight: .medium)
        viewAllRecentBtn.attributedTitle = NSAttributedString(
            string: "更多",
            attributes: [.font: NSFont.systemFont(ofSize: 9.2, weight: .medium), .foregroundColor: mutedInk]
        )
        viewAllRecentBtn.frame = NSRect(x: w - 48, y: h - 93, width: 38, height: 18)
        mainView.addSubview(viewAllRecentBtn)

        recentCard.frame = NSRect(x: 10, y: 12, width: w - 20, height: 108)
        recentCard.wantsLayer = true
        recentCard.layer?.cornerRadius = 0
        recentCard.layer?.masksToBounds = true
        recentCard.layer?.backgroundColor = NSColor.clear.cgColor
        recentCard.layer?.borderWidth = 0
        mainView.addSubview(recentCard)

        recentEmptyLabel.font = NSFont.systemFont(ofSize: 10.5, weight: .medium)
        recentEmptyLabel.textColor = subtleInk
        recentEmptyLabel.alignment = .center
        recentEmptyLabel.frame = NSRect(x: 0, y: 0, width: w - 20, height: 20)
        recentCard.addSubview(recentEmptyLabel)
        recentRecovery.frame = NSRect(x: 0, y: 0, width: w - 20, height: 28)
        recentRecovery.isHidden = true
        recentCard.addSubview(recentRecovery)
        [brandMark, brand, settingsBtn, favoritesBtn, inboxBtn, inboxBadge, capture, recentTitle, viewAllRecentBtn, recentCard].forEach {
            $0.autoresizingMask = [.minYMargin]
        }
        root.addSubview(mainView)

        // ==================== 2. INBOX COMPACT LIST ====================
        let ih = inboxH
        inboxView.frame = NSRect(x: 0, y: 0, width: w, height: ih)
        inboxView.isHidden = true

        let inboxBack = makeBackButton(tooltip: "返回", y: ih - 34, action: #selector(goBack))
        inboxView.addSubview(inboxBack)
        let inbHead = NSTextField(labelWithString: "暂存箱")
        inbHead.font = NSFont.systemFont(ofSize: 13.7, weight: .semibold)
        inbHead.textColor = ink
        inbHead.alignment = .center
        inbHead.frame = NSRect(x: 64, y: ih - 34, width: w - 128, height: 26)
        inboxView.addSubview(inbHead)
        inboxBack.autoresizingMask = [.minYMargin]
        inbHead.autoresizingMask = [.minYMargin]

        let inboxFolderBtn = makeIconBtn(
            "folder",
            tooltip: "打开暂存箱文件夹",
            x: w - 62,
            y: ih - 34,
            size: 26,
            symbolSize: 13,
            action: #selector(tapOpenInboxAssets)
        )
        inboxView.addSubview(inboxFolderBtn)

        inboxScroll.frame = NSRect(x: 10, y: 56, width: w - 20, height: 182)
        inboxScroll.drawsBackground = false
        inboxScroll.borderType = .noBorder
        inboxScroll.hasVerticalScroller = false
        inboxScroll.contentView.drawsBackground = false
        inboxScroll.documentView = inboxGrid
        inboxScroll.autoresizingMask = [.width, .height]
        inboxView.addSubview(inboxScroll)

        inboxEmptyLabel.font = NSFont.systemFont(ofSize: 10.5, weight: .medium)
        inboxEmptyLabel.textColor = subtleInk
        inboxEmptyLabel.alignment = .center
        inboxEmptyLabel.frame = NSRect(x: 10, y: 86, width: w - 20, height: 18)
        inboxView.addSubview(inboxEmptyLabel)
        inboxRecovery.frame = NSRect(x: 10, y: 52, width: w - 20, height: 28)
        inboxRecovery.isHidden = true
        inboxView.addSubview(inboxRecovery)

        inboxPackBtn.title = "  打包发给 AI"
        inboxPackBtn.image = paperPlaneTrailIcon(size: 15, tint: PinPillTheme.primaryActionForeground)
        inboxPackBtn.imagePosition = .imageLeft
        inboxPackBtn.imageHugsTitle = true
        inboxPackBtn.isBordered = false
        inboxPackBtn.focusRingType = .exterior
        inboxPackBtn.wantsLayer = true
        let packFont = NSFont.systemFont(ofSize: 11.5, weight: .bold)
        inboxPackBtn.font = packFont
        inboxPackBtn.attributedTitle = NSAttributedString(
            string: "  打包发给 AI",
            attributes: [
                .font: packFont,
                .foregroundColor: PinPillTheme.primaryActionForeground
            ]
        )
        inboxPackBtn.contentTintColor = PinPillTheme.primaryActionForeground
        inboxPackBtn.layer?.cornerRadius = 9
        inboxPackBtn.normalBackground = amber
        inboxPackBtn.hoverBackground = amberDeep
        inboxPackBtn.pressedBackground = PinPillTheme.amberSwitch
        inboxPackBtn.target = self
        inboxPackBtn.action = #selector(tapExportInbox)
        inboxPackBtn.frame = NSRect(
            x: 10,
            y: 10,
            width: w - 20,
            height: 36
        )
        inboxView.addSubview(inboxPackBtn)

        clearInboxBtn.title = ""
        clearInboxBtn.image = sfIcon("trash", size: 13, tint: danger, relief: true)
        clearInboxBtn.imagePosition = .imageOnly
        clearInboxBtn.imageHugsTitle = false
        clearInboxBtn.alignment = .center
        clearInboxBtn.isBordered = false
        clearInboxBtn.focusRingType = .exterior
        clearInboxBtn.wantsLayer = true
        clearInboxBtn.contentTintColor = danger
        clearInboxBtn.toolTip = "清空暂存箱"
        clearInboxBtn.setAccessibilityLabel("清空暂存箱")
        clearInboxBtn.layer?.cornerRadius = 6
        clearInboxBtn.layer?.backgroundColor = NSColor.clear.cgColor
        clearInboxBtn.frame = NSRect(x: w - 36, y: ih - 34, width: 26, height: 26)
        clearInboxBtn.target = self
        clearInboxBtn.action = #selector(tapClearInbox(_:))
        inboxView.addSubview(clearInboxBtn)
        root.addSubview(inboxView)

        // ==================== 3. SETTINGS VIEW ====================
        let sh = settingsH
        settingsView.frame = NSRect(x: 0, y: 0, width: w, height: sh)
        settingsView.isHidden = true

        settingsView.addSubview(makeBackButton(tooltip: "返回", y: sh - 34, action: #selector(goBack)))
        let setTitle = NSTextField(labelWithString: "设置")
        setTitle.font = NSFont.systemFont(ofSize: 13.7, weight: .semibold)
        setTitle.textColor = ink
        setTitle.alignment = .center
        setTitle.frame = NSRect(x: 64, y: sh - 34, width: w - 128, height: 26)
        settingsView.addSubview(setTitle)

        let settingsRowH: CGFloat = 37
        let groupW = w - 20
        let permCard = NSView(frame: NSRect(x: 10, y: 171, width: groupW, height: settingsRowH * 3))
        let navCard = NSView(frame: NSRect(x: 10, y: 60, width: groupW, height: settingsRowH * 3))
        let permissionActionW: CGFloat = 64
        let permW = permCard.bounds.width
        let navW = navCard.bounds.width

        func makeSettingsTile(y: CGFloat, icon: NSImageView) -> NSView {
            let tile = NSView(frame: NSRect(x: 4, y: y + (settingsRowH - 32) / 2, width: 32, height: 32))
            icon.frame = NSRect(x: 4, y: 4, width: 24, height: 24)
            icon.imageScaling = .scaleProportionallyDown
            icon.imageAlignment = .alignCenter
            tile.addSubview(icon)
            return tile
        }

        func makeSettingsCopy(
            title: String,
            detail: String,
            rowY: CGFloat,
            rightLeadingX: CGFloat,
            in container: NSView
        ) -> (NSTextField, NSTextField) {
            let titleLabel = NSTextField(labelWithString: title)
            titleLabel.font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
            titleLabel.textColor = ink
            titleLabel.frame = NSRect(x: 49, y: rowY + 11, width: 76, height: 15)
            container.addSubview(titleLabel)
            let titleWidth = ceil((title as NSString).size(withAttributes: [.font: titleLabel.font!]).width)
            let detailX = 49 + titleWidth + 8
            let detailLabel = NSTextField(labelWithString: detail)
            detailLabel.font = NSFont.systemFont(ofSize: 9.0, weight: .regular)
            detailLabel.textColor = mutedInk
            detailLabel.lineBreakMode = .byTruncatingTail
            detailLabel.frame = NSRect(
                x: detailX,
                y: rowY + 12,
                width: max(1, rightLeadingX - detailX - 6),
                height: 13
            )
            container.addSubview(detailLabel)
            return (titleLabel, detailLabel)
        }

        func addSettingsSeparator(y: CGFloat, width: CGFloat, in container: NSView) {
            let line = NSView(frame: NSRect(x: 8, y: y - 0.5, width: width - 16, height: 1))
            line.wantsLayer = true
            line.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
            container.addSubview(line)
        }

        let scRowY = settingsRowH * 2
        permCard.addSubview(makeSettingsTile(y: scRowY, icon: scIcon))
        _ = makeSettingsCopy(
            title: "屏幕录制",
            detail: "必须开启才能截图",
            rowY: scRowY,
            rightLeadingX: permW - 8 - permissionActionW,
            in: permCard
        )
        scSwitch.permissionName = "屏幕录制"
        scSwitch.target = self
        scSwitch.action = #selector(tapScreenSwitch)
        scSwitch.frame = NSRect(
            x: permW - 8 - permissionActionW,
            y: scRowY + (settingsRowH - 22) / 2,
            width: permissionActionW,
            height: 22
        )
        permCard.addSubview(scSwitch)
        addSettingsSeparator(y: scRowY, width: permW, in: permCard)

        let axRowY = settingsRowH
        permCard.addSubview(makeSettingsTile(y: axRowY, icon: axIcon))
        _ = makeSettingsCopy(
            title: "辅助功能",
            detail: "仅自动发送需要",
            rowY: axRowY,
            rightLeadingX: permW - 8 - permissionActionW,
            in: permCard
        )
        axSwitch.permissionName = "辅助功能"
        axSwitch.target = self
        axSwitch.action = #selector(tapAccessibilitySwitch)
        axSwitch.frame = NSRect(
            x: permW - 8 - permissionActionW,
            y: axRowY + (settingsRowH - 22) / 2,
            width: permissionActionW,
            height: 22
        )
        permCard.addSubview(axSwitch)
        addSettingsSeparator(y: axRowY, width: permW, in: permCard)

        permCard.addSubview(makeSettingsTile(y: 0, icon: autoSendIcon))
        _ = makeSettingsCopy(
            title: "自动发送",
            detail: "默认关闭 · 校验后自动回车",
            rowY: 0,
            rightLeadingX: permW - 8 - 39,
            in: permCard
        )
        autoSendSwitch.target = self
        autoSendSwitch.action = #selector(tapAutoSendSwitch)
        autoSendSwitch.kind = .autoSend
        autoSendSwitch.permissionName = "自动发送"
        autoSendSwitch.frame = NSRect(
            x: permW - 8 - permissionActionW,
            y: (settingsRowH - 22) / 2,
            width: permissionActionW,
            height: 22
        )
        permCard.addSubview(autoSendSwitch)
        settingsView.addSubview(permCard)
        settingsView.addSubview(navCard)

        func addNavRow(symbol: String, title: String, subtitle: String, y: CGFloat, action: Selector) {
            let hit = PanelHoverRow(frame: NSRect(x: 0, y: y, width: navW, height: settingsRowH))
            let tile = makeIconTile(
                symbol: symbol,
                frame: NSRect(x: 4, y: (settingsRowH - 32) / 2, width: 32, height: 32),
                tint: PinPillTheme.iconPearl,
                opticalSize: IconMetrics.optical
            )
            hit.addSubview(tile)
            let chevX = navW - 8 - 14
            let lbl = NSTextField(labelWithString: title)
            lbl.font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
            lbl.textColor = ink
            lbl.frame = NSRect(x: 49, y: 11, width: 76, height: 15)
            hit.addSubview(lbl)
            let titleWidth = ceil((title as NSString).size(withAttributes: [.font: lbl.font!]).width)
            let subX = 49 + titleWidth + 8
            let sub = NSTextField(labelWithString: subtitle)
            sub.font = NSFont.systemFont(ofSize: 9.0, weight: .regular)
            sub.textColor = mutedInk
            sub.lineBreakMode = .byTruncatingTail
            sub.frame = NSRect(x: subX, y: 12, width: max(1, chevX - subX - 6), height: 13)
            hit.addSubview(sub)
            let chev = NSImageView(frame: NSRect(x: chevX, y: (settingsRowH - 14) / 2, width: 14, height: 14))
            chev.image = sfIcon("chevron.right", size: 12, tint: PinPillTheme.iconPearl, relief: true)
            hit.addSubview(chev)
            let actionButton = NSButton(title: "", target: self, action: action)
            actionButton.isBordered = false
            actionButton.focusRingType = .exterior
            actionButton.imagePosition = .noImage
            actionButton.wantsLayer = true
            actionButton.layer?.backgroundColor = NSColor.clear.cgColor
            actionButton.setAccessibilityLabel(title)
            actionButton.frame = hit.bounds
            actionButton.autoresizingMask = [.width, .height]
            hit.addSubview(actionButton)
            navCard.addSubview(hit)
        }

        addNavRow(symbol: "tray", title: "暂存箱", subtitle: "本次任务 · 打包后清空", y: settingsRowH * 2, action: #selector(showInboxSheet))
        addSettingsSeparator(y: settingsRowH * 2, width: navW, in: navCard)
        addNavRow(symbol: "bookmark", title: "收藏夹", subtitle: "长期保存的切片", y: settingsRowH, action: #selector(showFavorites))
        addSettingsSeparator(y: settingsRowH, width: navW, in: navCard)
        addNavRow(symbol: "slider.horizontal.3", title: "自定义 Dock", subtitle: "添加、移除与排序", y: 0, action: #selector(showDockManager))

        // Two thin rules separate the permission group from navigation without inserting a gap.
        for seamY in [CGFloat(170), CGFloat(172)] {
            let seam = NSView(frame: NSRect(x: 18, y: seamY, width: w - 36, height: 1))
            seam.wantsLayer = true
            seam.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.075).cgColor
            settingsView.addSubview(seam)
        }

        let quitBtn = NSButton(title: "  退出", target: self, action: #selector(tapQuit))
        quitBtn.image = sfIcon("power", size: 13, tint: danger, relief: true)
        quitBtn.imagePosition = .imageLeft
        quitBtn.imageHugsTitle = true
        quitBtn.alignment = .center
        quitBtn.setAccessibilityLabel("退出")
        quitBtn.isBordered = false
        quitBtn.focusRingType = .exterior
        quitBtn.wantsLayer = true
        quitBtn.font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
        quitBtn.contentTintColor = danger
        quitBtn.layer?.cornerRadius = 9
        quitBtn.layer?.backgroundColor = dangerSurface.cgColor
        quitBtn.layer?.borderWidth = 1
        quitBtn.layer?.borderColor = dangerBorder.cgColor
        quitBtn.frame = NSRect(x: 10, y: 10, width: w - 20, height: 32)
        settingsView.addSubview(quitBtn)
        root.addSubview(settingsView)

        // ==================== 4. +/- DOCK MANAGER VIEW ====================
        dockManagerView.frame = NSRect(x: 0, y: 0, width: w, height: managerH)
        dockManagerView.isHidden = true

        dockManagerView.addSubview(makeBackButton(tooltip: "返回设置", y: managerH - 34, action: #selector(goBack)))
        let dmTitle = NSTextField(labelWithString: "自定义 Dock 工具")
        dmTitle.font = NSFont.systemFont(ofSize: 13.7, weight: .semibold)
        dmTitle.textColor = ink
        dmTitle.alignment = .center
        dmTitle.frame = NSRect(x: 64, y: managerH - 34, width: w - 128, height: 26)
        dockManagerView.addSubview(dmTitle)

        dockListStack.frame = NSRect(x: 10, y: 10, width: w - 20, height: managerH - 52)
        dockManagerView.addSubview(dockListStack)
        root.addSubview(dockManagerView)

        // ==================== 5. ALL RECENT SAVED VIEW ====================
        let ah = allRecentH
        allRecentView.frame = NSRect(x: 0, y: 0, width: w, height: ah)
        allRecentView.isHidden = true

        let allRecentBack = makeBackButton(tooltip: "返回", y: ah - 34, action: #selector(goBack))
        allRecentView.addSubview(allRecentBack)
        let allTitle = NSTextField(labelWithString: "最近截图")
        allTitle.font = NSFont.systemFont(ofSize: 13.7, weight: .semibold)
        allTitle.textColor = ink
        allTitle.alignment = .center
        allTitle.frame = NSRect(x: 64, y: ah - 34, width: w - 128, height: 26)
        allRecentView.addSubview(allTitle)
        let clearRecentBtn = makeIconBtn(
            "trash",
            tooltip: "清空最近截图",
            x: w - 36,
            y: ah - 34,
            size: 26,
            symbolSize: 13,
            tint: danger,
            action: #selector(tapClearRecent(_:))
        )
        allRecentView.addSubview(clearRecentBtn)
        allRecentBack.autoresizingMask = [.minYMargin]
        allTitle.autoresizingMask = [.minYMargin]
        clearRecentBtn.autoresizingMask = [.minYMargin]

        allRecentCard.frame = NSRect(x: 10, y: 12, width: w - 20, height: ah - 54)
        allRecentCard.wantsLayer = true
        allRecentCard.layer?.cornerRadius = 0
        allRecentCard.layer?.masksToBounds = true
        allRecentCard.layer?.backgroundColor = NSColor.clear.cgColor
        allRecentCard.layer?.borderWidth = 0
        allRecentView.addSubview(allRecentCard)

        allRecentScroll.frame = allRecentCard.bounds
        allRecentScroll.autoresizingMask = [.width, .height]
        allRecentScroll.drawsBackground = false
        allRecentScroll.borderType = .noBorder
        allRecentScroll.hasVerticalScroller = false
        allRecentScroll.contentView.drawsBackground = false
        allRecentScroll.documentView = allRecentDoc
        allRecentCard.addSubview(allRecentScroll)

        allRecentEmptyLabel.font = NSFont.systemFont(ofSize: 10.5, weight: .medium)
        allRecentEmptyLabel.textColor = subtleInk
        allRecentEmptyLabel.alignment = .center
        allRecentEmptyLabel.frame = NSRect(
            x: 0,
            y: (allRecentCard.bounds.height - 20) / 2,
            width: allRecentCard.bounds.width,
            height: 20
        )
        allRecentCard.addSubview(allRecentEmptyLabel)
        allRecentRecovery.frame = NSRect(x: 0, y: 0, width: allRecentCard.bounds.width, height: 28)
        allRecentRecovery.isHidden = true
        allRecentCard.addSubview(allRecentRecovery)
        root.addSubview(allRecentView)

        // ==================== 6. FAVORITES COMPACT LIST ====================
        let fh = favoritesH
        favoritesView.frame = NSRect(x: 0, y: 0, width: w, height: fh)
        favoritesView.isHidden = true
        let favoritesBack = makeBackButton(tooltip: "返回", y: fh - 34, action: #selector(goBack))
        favoritesView.addSubview(favoritesBack)
        let favHead = NSTextField(labelWithString: "收藏夹")
        favHead.font = NSFont.systemFont(ofSize: 13.7, weight: .semibold)
        favHead.textColor = ink
        favHead.alignment = .center
        favHead.frame = NSRect(x: 64, y: fh - 34, width: w - 128, height: 26)
        favoritesView.addSubview(favHead)
        favoritesBack.autoresizingMask = [.minYMargin]
        favHead.autoresizingMask = [.minYMargin]

        let favoritesFolderBtn = makeIconBtn(
            "folder",
            tooltip: "打开收藏夹文件夹",
            x: w - 62,
            y: fh - 34,
            size: 26,
            symbolSize: 13,
            action: #selector(tapOpenSaved)
        )
        favoritesView.addSubview(favoritesFolderBtn)

        clearFavoritesBtn.title = ""
        clearFavoritesBtn.image = sfIcon("trash", size: 13, tint: danger, relief: true)
        clearFavoritesBtn.imagePosition = .imageOnly
        clearFavoritesBtn.isBordered = false
        clearFavoritesBtn.focusRingType = .exterior
        clearFavoritesBtn.wantsLayer = true
        clearFavoritesBtn.contentTintColor = danger
        clearFavoritesBtn.toolTip = "清空收藏夹"
        clearFavoritesBtn.setAccessibilityLabel("清空收藏夹")
        clearFavoritesBtn.layer?.cornerRadius = 6
        clearFavoritesBtn.layer?.backgroundColor = NSColor.clear.cgColor
        clearFavoritesBtn.target = self
        clearFavoritesBtn.action = #selector(tapClearFavorites(_:))
        clearFavoritesBtn.frame = NSRect(x: w - 36, y: fh - 34, width: 26, height: 26)
        favoritesView.addSubview(clearFavoritesBtn)

        favoritesScroll.frame = NSRect(x: 10, y: 12, width: w - 20, height: 218)
        favoritesScroll.drawsBackground = false
        favoritesScroll.borderType = .noBorder
        favoritesScroll.hasVerticalScroller = false
        favoritesScroll.contentView.drawsBackground = false
        favoritesScroll.documentView = favoritesGrid
        favoritesScroll.autoresizingMask = [.width, .height]
        favoritesView.addSubview(favoritesScroll)

        favoritesEmptyLabel.font = NSFont.systemFont(ofSize: 10.5, weight: .medium)
        favoritesEmptyLabel.textColor = subtleInk
        favoritesEmptyLabel.alignment = .center
        favoritesEmptyLabel.frame = NSRect(x: 10, y: 118, width: w - 20, height: 18)
        favoritesView.addSubview(favoritesEmptyLabel)
        root.addSubview(favoritesView)

        // ==================== 7. ALL INBOX VIEW ====================
        let aih = allInboxH
        allInboxView.frame = NSRect(x: 0, y: 0, width: w, height: aih)
        allInboxView.isHidden = true
        let allInboxBack = makeBackButton(tooltip: "返回暂存箱", y: aih - 44, action: #selector(goBack))
        allInboxView.addSubview(allInboxBack)
        let aihTitle = NSTextField(labelWithString: "全部暂存")
        aihTitle.font = NSFont.systemFont(ofSize: 14.5, weight: .semibold)
        aihTitle.textColor = ink
        aihTitle.frame = NSRect(x: 56, y: aih - 44, width: 180, height: 20)
        allInboxView.addSubview(aihTitle)
        allInboxBack.autoresizingMask = [.minYMargin]
        aihTitle.autoresizingMask = [.minYMargin]

        allInboxCard.frame = NSRect(x: 18, y: 18, width: w - 36, height: aih - 80)
        allInboxCard.wantsLayer = true
        allInboxCard.layer?.cornerRadius = 8
        allInboxCard.layer?.masksToBounds = true
        allInboxCard.layer?.backgroundColor = groupBG.cgColor
        allInboxCard.layer?.borderWidth = 1
        allInboxCard.layer?.borderColor = NSColor.white.withAlphaComponent(0.055).cgColor
        allInboxView.addSubview(allInboxCard)

        allInboxScroll.frame = allInboxCard.bounds
        allInboxScroll.autoresizingMask = [.width, .height]
        allInboxScroll.drawsBackground = false
        allInboxScroll.borderType = .noBorder
        allInboxScroll.hasVerticalScroller = false
        allInboxScroll.contentView.drawsBackground = false
        allInboxScroll.documentView = allInboxDoc
        allInboxCard.addSubview(allInboxScroll)

        allInboxEmptyLabel.font = NSFont.systemFont(ofSize: 12.4, weight: .medium)
        allInboxEmptyLabel.textColor = subtleInk
        allInboxEmptyLabel.alignment = .center
        allInboxEmptyLabel.frame = NSRect(x: 0, y: (allInboxCard.bounds.height - 20) / 2, width: allInboxCard.bounds.width, height: 20)
        allInboxCard.addSubview(allInboxEmptyLabel)
        allInboxRecovery.frame = NSRect(x: 0, y: 0, width: allInboxCard.bounds.width, height: 28)
        allInboxRecovery.isHidden = true
        allInboxCard.addSubview(allInboxRecovery)
        root.addSubview(allInboxView)

        clearConfirmOverlay.frame = root.bounds
        clearConfirmOverlay.autoresizingMask = [.width, .height]
        clearConfirmOverlay.isHidden = true
        clearConfirmOverlay.onCancel = { [weak self] in self?.dismissClearConfirmation() }
        clearConfirmOverlay.cardView.cancelButton.target = self
        clearConfirmOverlay.cardView.cancelButton.action = #selector(tapClearConfirmCancel)
        clearConfirmOverlay.cardView.destructiveButton.target = self
        clearConfirmOverlay.cardView.destructiveButton.action = #selector(tapClearConfirmAccept)
        root.addSubview(clearConfirmOverlay)

        self.view = root
        self.preferredContentSize = NSSize(width: w, height: h)
        refresh()
    }

    private func makeSectionHeader(left: String, y: CGFloat, width: CGFloat) -> NSView {
        let hv = NSView(frame: NSRect(x: 0, y: y, width: width, height: 18))
        let lLbl = NSTextField(labelWithString: left)
        lLbl.font = NSFont.systemFont(ofSize: 9.2, weight: .semibold)
        lLbl.textColor = mutedInk
        lLbl.frame = NSRect(x: 2, y: 1, width: width - 4, height: 15)
        hv.addSubview(lLbl)
        return hv
    }

    private func makeOnboardingRow(
        symbol: String,
        title: String,
        detail: String,
        y: CGFloat,
        width: CGFloat
    ) -> NSView {
        let row = NSView(frame: NSRect(x: 0, y: y, width: width, height: 52))
        let tile = makeIconTile(
            symbol: symbol,
            frame: NSRect(x: 12, y: 10, width: 32, height: 32),
            tint: PinPillTheme.iconPearl
        )
        row.addSubview(tile)
        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = NSFont.systemFont(ofSize: 12.4, weight: .medium)
        titleLabel.textColor = ink
        titleLabel.frame = NSRect(x: 56, y: 17, width: 70, height: 18)
        row.addSubview(titleLabel)
        let detailLabel = NSTextField(labelWithString: detail)
        detailLabel.font = NSFont.systemFont(ofSize: 9.8, weight: .regular)
        detailLabel.textColor = mutedInk
        detailLabel.lineBreakMode = .byTruncatingTail
        detailLabel.frame = NSRect(x: 132, y: 19, width: max(1, width - 144), height: 15)
        row.addSubview(detailLabel)
        return row
    }

    private func makeGuideDivider(y: CGFloat, width: CGFloat) -> NSView {
        let divider = NSView(frame: NSRect(x: 56, y: y - 0.5, width: width - 68, height: 1))
        divider.wantsLayer = true
        divider.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        return divider
    }

    private func makeDockCardRow(act: RouteAction, idx: Int, isOn: Bool, y: CGFloat, width: CGFloat) -> NSView {
        let row = PanelHoverRow(frame: NSRect(x: 0, y: y, width: width, height: 34))
        row.wantsLayer = true
        row.layer?.cornerRadius = 0
        row.baseColor = .clear
        row.layer?.backgroundColor = row.baseColor.cgColor
        row.layer?.borderWidth = 0

        let iconWrap = NSView(frame: NSRect(x: 8, y: 6, width: 22, height: 22))
        iconWrap.alphaValue = 1.0

        let iv = NSImageView(frame: iconWrap.bounds)
        iv.image = loadOrbIcon(for: act)
        iv.imageScaling = .scaleProportionallyUpOrDown
        iconWrap.addSubview(iv)
        row.addSubview(iconWrap)

        let lbl = NSTextField(labelWithString: act.shortName)
        lbl.font = NSFont.systemFont(ofSize: 11.2, weight: isOn ? .medium : .regular)
        lbl.textColor = isOn ? ink : mutedInk
        lbl.frame = NSRect(x: 38, y: 9.5, width: width - 78, height: 15)
        row.addSubview(lbl)

        let symName = isOn ? "minus" : "plus"
        let btn = DockActionCircleButton(
            image: sfIcon(symName, size: 10, tint: .white, relief: false),
            tooltip: isOn ? "从 Dock 移除" : "加入 Dock",
            isSelected: isOn
        )
        btn.tag = UserMemory.defaultDockOrder.firstIndex(of: act) ?? idx
        btn.target = self
        btn.action = #selector(tapToggleDockItem(_:))
        btn.frame = NSRect(x: width - 25, y: 8.5, width: 17, height: 17)
        row.addSubview(btn)

        let separator = NSView(frame: NSRect(x: 38, y: 33.5, width: width - 46, height: 1))
        separator.wantsLayer = true
        separator.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        row.addSubview(separator)

        return row
    }

    private func rebuildDockManagerRows() {
        dockListStack.subviews.forEach { $0.removeFromSuperview() }
        let enabledSet = Set(UserMemory.enabledDockItems)
        let allItems = UserMemory.defaultDockOrder.filter { AppRegistry.isAvailable($0) }
        let inItems = allItems.enumerated().filter { enabledSet.contains($0.element) }
        let outItems = allItems.enumerated().filter { !enabledSet.contains($0.element) }

        let w = dockListStack.bounds.width
        var y: CGFloat = 0
        let dockRowH: CGFloat = 34

        dockListStack.addSubview(makeSectionHeader(left: "已加入 Dock（点 － 移除）", y: y, width: w))
        y += 22
        for (idx, act) in inItems {
            dockListStack.addSubview(makeDockCardRow(act: act, idx: idx, isOn: true, y: y, width: w))
            y += dockRowH
        }

        if !outItems.isEmpty {
            y += 10
            dockListStack.addSubview(makeSectionHeader(left: "可添加工具（点 ＋ 加入）", y: y, width: w))
            y += 22
            for (idx, act) in outItems {
                dockListStack.addSubview(makeDockCardRow(act: act, idx: idx, isOn: false, y: y, width: w))
                y += dockRowH
            }
        }
    }

    @objc private func tapToggleDockItem(_ sender: NSButton) {
        let items = UserMemory.defaultDockOrder
        guard sender.tag >= 0 && sender.tag < items.count else { return }
        UserMemory.toggleDockItem(items[sender.tag])
        rebuildDockManagerRows()
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        if OnboardingState.shouldPresent() {
            navigationStack = [onboardingView]
            showOnly(onboardingView)
        } else {
            navigationStack = [mainView]
            showOnly(mainView)
        }
        refresh()
        startPolling()
    }

    @objc private func showOnboardingForPreview() {
        navigationStack = [onboardingView]
        showOnly(onboardingView)
    }

    #if PINPILL_PREVIEW_RENDERER
    @objc private func showRecentClearConfirmForPreview() {
        navigationStack = [mainView, allRecentView]
        showOnly(allRecentView)
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        presentClearConfirmation(.recent, returnFocus: nil)
    }

    @objc private func showInboxClearConfirmForPreview() {
        navigationStack = [mainView, inboxView]
        showOnly(inboxView)
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        presentClearConfirmation(.inbox, returnFocus: nil)
    }

    @objc private func showFavoritesClearConfirmForPreview() {
        navigationStack = [mainView, favoritesView]
        showOnly(favoritesView)
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        presentClearConfirmation(.favorites, returnFocus: nil)
    }
    #endif

    @objc private func tapOnboardingStart() {
        OnboardingState.markCompleted()
        navigationStack = [mainView]
        showOnly(mainView)
        onAction?("capture")
    }

    @objc private func tapOnboardingDone() {
        OnboardingState.markCompleted()
        navigationStack = [mainView]
        refresh()
        showOnly(mainView)
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        dismissClearConfirmation(restoreFocus: false)
        stopPolling()
    }

    deinit {
        removeClearConfirmKeyMonitor()
    }

    private func startPolling() {
        stopPolling()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.refreshPermissionsOnly()
        }
    }

    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func makeRecentRow(
        for bundle: CaptureBundle,
        width: CGFloat,
        rowHeight: CGFloat,
        showDivider: Bool
    ) -> PanelHoverRow {
        let row = PanelHoverRow(frame: NSRect(x: 0, y: 0, width: width, height: rowHeight))
        row.wantsLayer = true
        row.layer?.backgroundColor = NSColor.clear.cgColor

        let thumbW: CGFloat = 26
        let thumbH: CGFloat = 20
        let thumb = NSImageView(frame: NSRect(
            x: 8,
            y: (rowHeight - thumbH) / 2,
            width: thumbW,
            height: thumbH
        ))
        thumb.wantsLayer = true
        thumb.layer?.cornerRadius = 5
        thumb.layer?.masksToBounds = true
        thumb.layer?.borderWidth = 1
        thumb.imageScaling = .scaleProportionallyUpOrDown
        thumb.imageAlignment = .alignCenter

        if let path = bundle.extraction.imagePath ?? bundle.extraction.thumbnailPath,
           let image = NSImage(contentsOfFile: path) {
            thumb.image = croppedImage(image, aspectRatio: thumbW / thumbH)
            thumb.layer?.backgroundColor = NSColor(srgbRed: 0.063, green: 0.071, blue: 0.086, alpha: 1.0).cgColor
            thumb.layer?.borderColor = NSColor.white.withAlphaComponent(0.09).cgColor
            thumb.setAccessibilityLabel("缩略图")
        } else {
            thumb.image = sfIcon("doc.text", size: 10.5, tint: NSColor(srgbRed: 0.76, green: 0.78, blue: 0.82, alpha: 1.0))
            thumb.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.045).cgColor
            thumb.layer?.borderColor = NSColor.white.withAlphaComponent(0.07).cgColor
            thumb.setAccessibilityLabel("文字缩略图")
        }
        row.addSubview(thumb)

        let destinationRaw = bundle.destination ?? (bundle.copiedToClipboard ? RouteAction.clipboard.rawValue : nil)
        let destination = destinationRaw.flatMap(RouteAction.init(rawValue:))
        let copyW: CGFloat = 22
        let metaText = recentMeta(for: bundle)
        let metaFont = NSFont.monospacedDigitSystemFont(ofSize: 9.8, weight: .semibold)
        let timeW = max(
            78,
            ceil((metaText as NSString).size(withAttributes: [.font: metaFont]).width) + 2
        )
        let titleX: CGFloat = 41
        let copyX = width - 8 - copyW
        let timeX = copyX - 4 - timeW
        let routeW: CGFloat = 42
        let routeX = timeX - 7 - routeW
        let textWidth = max(1, routeX - 7 - titleX)
        let displayTitle = recentDisplayTitle(for: bundle)
        let title = NSTextField(labelWithString: displayTitle)
        title.font = NSFont.systemFont(ofSize: 11.4, weight: .medium)
        title.textColor = ink.withAlphaComponent(0.94)
        title.lineBreakMode = .byTruncatingTail
        title.maximumNumberOfLines = 1
        title.cell?.wraps = false
        title.cell?.isScrollable = false
        title.cell?.truncatesLastVisibleLine = true
        title.frame = NSRect(x: titleX, y: (rowHeight - 15) / 2, width: textWidth, height: 15)
        row.addSubview(title)

        let meta = NSTextField(labelWithString: metaText)
        meta.font = metaFont
        meta.textColor = ink.withAlphaComponent(0.76)
        meta.alignment = .right
        meta.frame = NSRect(x: timeX, y: (rowHeight - 15) / 2, width: timeW, height: 15)
        row.addSubview(meta)

        let sourceIcon = NSImageView(frame: NSRect(x: routeX, y: (rowHeight - 15) / 2, width: 15, height: 15))
        sourceIcon.image = AppRegistry.sourceIcon(bundleId: bundle.source.bundleId, app: bundle.source.app)
        sourceIcon.imageScaling = .scaleProportionallyUpOrDown
        sourceIcon.imageAlignment = .alignCenter
        sourceIcon.toolTip = bundle.source.app
        sourceIcon.setAccessibilityElement(true)
        sourceIcon.setAccessibilityRole(.image)
        sourceIcon.setAccessibilityLabel("来源 \(bundle.source.app)")
        row.addSubview(sourceIcon)

        if let destination {
            let arrow = NSImageView(frame: NSRect(x: routeX + 18, y: (rowHeight - 7) / 2, width: 7, height: 7))
            arrow.image = sfIcon("chevron.right", size: 7, tint: subtleInk, relief: true)
            arrow.imageAlignment = .alignCenter
            arrow.setAccessibilityElement(true)
            arrow.setAccessibilityRole(.image)
            arrow.setAccessibilityLabel("发往")
            row.addSubview(arrow)

            let destinationIcon = NSImageView(frame: NSRect(x: routeX + 27, y: (rowHeight - 15) / 2, width: 15, height: 15))
            destinationIcon.image = recentDestinationIcon(for: destination)
            destinationIcon.imageScaling = .scaleProportionallyUpOrDown
            destinationIcon.imageAlignment = .alignCenter
            destinationIcon.toolTip = destination.shortName
            destinationIcon.setAccessibilityElement(true)
            destinationIcon.setAccessibilityRole(.image)
            destinationIcon.setAccessibilityLabel("去向 \(destination.shortName)")
            row.addSubview(destinationIcon)
        }

        let copyButton = ClosureButton(
            image: sfIcon("square.on.square", size: 12.5, tint: PinPillTheme.iconPearl, relief: true),
            tooltip: "复制 \(displayTitle)"
        ) { [weak self] in
            self?.onCopyRecent?(bundle)
        }
        copyButton.configureHover(
            normalImage: sfIcon("square.on.square", size: 12.5, tint: PinPillTheme.iconPearl, relief: true),
            hoverImage: sfIcon("square.on.square", size: 12.5, tint: amber, relief: true),
            normalBackground: NSColor.clear,
            hoverBackground: NSColor.clear
        )
        copyButton.frame = NSRect(x: copyX, y: (rowHeight - copyW) / 2, width: copyW, height: copyW)
        row.addSubview(copyButton)

        if showDivider {
            let divider = NSView(frame: NSRect(x: 8, y: rowHeight - 1, width: width - 16, height: 1))
            divider.wantsLayer = true
            divider.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
            row.addSubview(divider)
        }
        return row
    }

    private func makeFavoriteRow(
        for slice: VaultStore.SavedSlice,
        width: CGFloat,
        rowHeight: CGFloat,
        showDivider: Bool
    ) -> PanelHoverRow {
        let row = PanelHoverRow(frame: NSRect(x: 0, y: 0, width: width, height: rowHeight))
        row.wantsLayer = true
        row.layer?.backgroundColor = NSColor.clear.cgColor

        let thumbW: CGFloat = 26
        let thumbH: CGFloat = 20
        let thumb = NSImageView(frame: NSRect(
            x: 8,
            y: (rowHeight - thumbH) / 2,
            width: thumbW,
            height: thumbH
        ))
        thumb.wantsLayer = true
        thumb.layer?.cornerRadius = 5
        thumb.layer?.masksToBounds = true
        thumb.layer?.borderWidth = 1
        thumb.imageScaling = .scaleProportionallyUpOrDown
        thumb.imageAlignment = .alignCenter
        if let path = slice.imagePath, let image = NSImage(contentsOfFile: path) {
            thumb.image = croppedImage(image, aspectRatio: thumbW / thumbH)
            thumb.layer?.backgroundColor = NSColor(srgbRed: 0.063, green: 0.071, blue: 0.086, alpha: 1).cgColor
            thumb.layer?.borderColor = NSColor.white.withAlphaComponent(0.09).cgColor
            thumb.setAccessibilityLabel("缩略图")
        } else {
            thumb.image = sfIcon("doc.text", size: 10.5, tint: mutedInk)
            thumb.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.045).cgColor
            thumb.layer?.borderColor = NSColor.white.withAlphaComponent(0.07).cgColor
            thumb.setAccessibilityLabel("文字缩略图")
        }
        row.addSubview(thumb)

        let now = Date()
        let calendar = Calendar.current
        let format = DateFormatter()
        if calendar.isDate(slice.modifiedAt, inSameDayAs: now) {
            format.dateFormat = "HH:mm"
        } else if calendar.component(.year, from: slice.modifiedAt) == calendar.component(.year, from: now) {
            format.dateFormat = "MM-dd HH:mm"
        } else {
            format.dateFormat = "yy-MM-dd HH:mm"
        }
        let timeText = format.string(from: slice.modifiedAt)
        let metaFont = NSFont.monospacedDigitSystemFont(ofSize: 9.8, weight: .semibold)
        let timeW = max(
            78,
            ceil((timeText as NSString).size(withAttributes: [.font: metaFont]).width) + 2
        )
        let copyW: CGFloat = 22
        let copyX = width - 8 - copyW
        let timeX = copyX - 4 - timeW
        let titleX: CGFloat = 41

        let title = NSTextField(labelWithString: slice.title)
        title.font = NSFont.systemFont(ofSize: 11.4, weight: .medium)
        title.textColor = ink.withAlphaComponent(0.94)
        title.lineBreakMode = .byTruncatingTail
        title.maximumNumberOfLines = 1
        title.cell?.wraps = false
        title.cell?.isScrollable = false
        title.cell?.truncatesLastVisibleLine = true
        title.frame = NSRect(
            x: titleX,
            y: (rowHeight - 15) / 2,
            width: max(1, timeX - 7 - titleX),
            height: 15
        )
        row.addSubview(title)

        let meta = NSTextField(labelWithString: timeText)
        meta.font = metaFont
        meta.textColor = ink.withAlphaComponent(0.76)
        meta.alignment = .right
        meta.frame = NSRect(x: timeX, y: (rowHeight - 15) / 2, width: timeW, height: 15)
        row.addSubview(meta)

        let copyButton = ClosureButton(
            image: sfIcon("square.on.square", size: 12.5, tint: PinPillTheme.iconPearl, relief: true),
            tooltip: "复制 \(slice.title)"
        ) { [weak self] in
            self?.onCopySaved?(slice)
        }
        copyButton.configureHover(
            normalImage: sfIcon("square.on.square", size: 12.5, tint: PinPillTheme.iconPearl, relief: true),
            hoverImage: sfIcon("square.on.square", size: 12.5, tint: amber, relief: true),
            normalBackground: NSColor.clear,
            hoverBackground: NSColor.clear
        )
        copyButton.frame = NSRect(x: copyX, y: (rowHeight - copyW) / 2, width: copyW, height: copyW)
        row.addSubview(copyButton)

        if showDivider {
            let divider = NSView(frame: NSRect(x: 8, y: rowHeight - 1, width: width - 16, height: 1))
            divider.wantsLayer = true
            divider.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
            row.addSubview(divider)
        }
        return row
    }

    private func recentDisplayTitle(for bundle: CaptureBundle) -> String {
        let full = smartTitle(for: bundle)
        let sourcePrefix = "\(bundle.source.app) · "
        if !bundle.source.app.isEmpty, full.hasPrefix(sourcePrefix) {
            let stripped = String(full.dropFirst(sourcePrefix.count))
            return stripped.isEmpty ? full : stripped
        }
        return full
    }

    private func recentDestinationIcon(for action: RouteAction) -> NSImage {
        switch action {
        case .antigravity, .codex, .claude, .chrome:
            return AppRegistry.icon(for: action)
        case .obsidian:
            return sfIcon("bookmark.fill", size: IconMetrics.route, tint: PinPillTheme.iconPearl, relief: true)
        case .inbox:
            return sfIcon("tray.fill", size: IconMetrics.route, tint: PinPillTheme.iconPearl, relief: true)
        case .clipboard:
            return clipboardIcon(size: IconMetrics.route, tint: PinPillTheme.iconPearl)
        case .textOnly:
            return sfIcon("textformat", size: IconMetrics.route, tint: PinPillTheme.iconPearl, relief: true)
        case .hdImage:
            return sfIcon("photo", size: IconMetrics.route, tint: PinPillTheme.iconPearl, relief: true)
        }
    }

    private func makeGridThumbnail(
        imagePath: String?,
        fallbackSymbol: String,
        tooltip: String?,
        frame: NSRect
    ) -> NSView {
        let tile = NSView(frame: frame)
        tile.wantsLayer = true
        tile.layer?.cornerRadius = 7
        tile.layer?.masksToBounds = true
        tile.layer?.borderWidth = 1
        tile.toolTip = tooltip
        tile.setAccessibilityElement(true)
        tile.setAccessibilityRole(.image)
        tile.setAccessibilityLabel(tooltip ?? "缩略图")

        let img = NSImageView(frame: tile.bounds.insetBy(dx: 4, dy: 4))
        img.imageScaling = .scaleProportionallyUpOrDown
        img.imageAlignment = .alignCenter
        img.toolTip = tooltip
        if let path = imagePath, let image = NSImage(contentsOfFile: path) {
            img.image = image
            tile.layer?.backgroundColor = NSColor(srgbRed: 0.098, green: 0.108, blue: 0.128, alpha: 1.0).cgColor
            tile.layer?.borderColor = NSColor.white.withAlphaComponent(0.075).cgColor
        } else {
            img.image = sfIcon(fallbackSymbol, size: 16, tint: mutedInk)
            tile.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.04).cgColor
            tile.layer?.borderColor = NSColor.white.withAlphaComponent(0.065).cgColor
        }
        tile.addSubview(img)
        return tile
    }

    private func rebuildRecentList() {
        recentCard.subviews.forEach { $0.removeFromSuperview() }
        let loadResult = CacheStore.loadWithStatus()
        let items = Array(loadResult.items.prefix(3))
        let cardWidth = panelW - 20

        guard !items.isEmpty else {
            let emptyH: CGFloat = loadResult.warning == nil ? 36 : 72
            recentCard.frame = NSRect(
                x: 10,
                y: 12,
                width: cardWidth,
                height: emptyH
            )
            recentEmptyLabel.stringValue = loadResult.warning ?? "暂无最近截图"
            if loadResult.warning != nil {
                recentEmptyLabel.frame = NSRect(x: 8, y: 41, width: cardWidth - 16, height: 17)
                recentRecovery.frame = NSRect(x: 0, y: 8, width: cardWidth, height: 28)
                configureRecovery(recentRecovery, folderTitle: "打开缓存目录", folderAction: #selector(tapOpenCacheFolder))
                recentCard.addSubview(recentRecovery)
                recentRecovery.isHidden = false
            } else {
                recentEmptyLabel.frame = NSRect(x: 0, y: (emptyH - 20) / 2, width: cardWidth, height: 20)
            }
            recentCard.addSubview(recentEmptyLabel)
            return
        }

        let rowH: CGFloat = rowPitch
        let cardH = CGFloat(items.count) * rowH
        recentCard.frame = NSRect(
            x: 10,
            y: 12,
            width: cardWidth,
            height: cardH
        )

        for (index, item) in items.enumerated() {
            let row = makeRecentRow(
                for: item,
                width: cardWidth,
                rowHeight: rowH,
                showDivider: index > 0
            )
            row.frame = NSRect(
                x: 0,
                y: CGFloat(items.count - 1 - index) * rowH,
                width: cardWidth,
                height: rowH
            )
            recentCard.addSubview(row)
        }

    }

    private func rebuildAllRecentList() {
        allRecentDoc.subviews.forEach { $0.removeFromSuperview() }
        let loadResult = CacheStore.loadWithStatus()
        let items = loadResult.items
        let width = max(1, allRecentCard.bounds.width)

        guard !items.isEmpty else {
            allRecentScroll.isHidden = true
            allRecentEmptyLabel.isHidden = false
            allRecentEmptyLabel.stringValue = loadResult.warning ?? "还没有保存记录"
            if loadResult.warning != nil {
                allRecentEmptyLabel.frame = NSRect(
                    x: 8,
                    y: allRecentCard.bounds.midY + 8,
                    width: width - 16,
                    height: 18
                )
                allRecentRecovery.frame = NSRect(
                    x: 0,
                    y: allRecentCard.bounds.midY - 34,
                    width: allRecentCard.bounds.width,
                    height: 28
                )
                configureRecovery(
                    allRecentRecovery,
                    folderTitle: "打开缓存目录",
                    folderAction: #selector(tapOpenCacheFolder)
                )
                allRecentRecovery.isHidden = false
            } else {
                allRecentEmptyLabel.frame = NSRect(
                    x: 0,
                    y: (allRecentCard.bounds.height - 20) / 2,
                    width: width,
                    height: 20
                )
                allRecentRecovery.isHidden = true
            }
            allRecentDoc.frame = NSRect(x: 0, y: 0, width: width, height: 1)
            allRecentScroll.refreshSlimIndicator()
            return
        }

        allRecentScroll.isHidden = false
        allRecentEmptyLabel.isHidden = true
        allRecentRecovery.isHidden = true
        let rowH: CGFloat = rowPitch
        let contentH = max(CGFloat(items.count) * rowH, allRecentCard.bounds.height)
        allRecentDoc.frame = NSRect(x: 0, y: 0, width: width, height: contentH)

        for (index, item) in items.enumerated() {
            let row = makeRecentRow(
                for: item,
                width: width,
                rowHeight: rowH,
                showDivider: index > 0
            )
            row.frame = NSRect(x: 0, y: CGFloat(index) * rowH, width: width, height: rowH)
            allRecentDoc.addSubview(row)
        }
        allRecentScroll.refreshSlimIndicator()
    }

    private func rebuildInboxGrid() {
        inboxGrid.subviews.forEach { $0.removeFromSuperview() }
        let loadResult = InboxStore.loadNewestFirstWithStatus()
        let items = loadResult.items
        let width = panelW - 20
        if items.isEmpty {
            inboxScroll.isHidden = true
            inboxEmptyLabel.isHidden = false
            inboxEmptyLabel.stringValue = loadResult.warning ?? "暂存箱是空的"
            if loadResult.warning != nil {
                inboxEmptyLabel.frame = NSRect(x: 18, y: 94, width: width - 16, height: 17)
                inboxRecovery.frame = NSRect(x: 10, y: 56, width: width, height: 28)
                configureRecovery(
                    inboxRecovery,
                    folderTitle: "打开暂存箱目录",
                    folderAction: #selector(tapOpenInboxFolder)
                )
                inboxRecovery.isHidden = false
            } else {
                inboxEmptyLabel.frame = NSRect(x: 10, y: 86, width: width, height: 18)
                inboxRecovery.isHidden = true
            }
            inboxPackBtn.isHidden = true
            clearInboxBtn.isHidden = true
            inboxPackBtn.isEnabled = false
            clearInboxBtn.isEnabled = false
            inboxGrid.frame = NSRect(x: 0, y: 0, width: width, height: 1)
            inboxScroll.refreshSlimIndicator()
            return
        }
        inboxScroll.isHidden = false
        inboxPackBtn.isHidden = false
        clearInboxBtn.isHidden = false
        inboxEmptyLabel.isHidden = true
        inboxRecovery.isHidden = true
        inboxPackBtn.isEnabled = true
        clearInboxBtn.isEnabled = true
        let rowH = rowPitch
        let contentH = max(CGFloat(items.count) * rowH, inboxScroll.bounds.height)
        inboxGrid.frame = NSRect(x: 0, y: 0, width: width, height: contentH)
        for (index, item) in items.enumerated() {
            let row = makeRecentRow(
                for: item,
                width: width,
                rowHeight: rowH,
                showDivider: index > 0
            )
            row.frame = NSRect(x: 0, y: CGFloat(index) * rowH, width: width, height: rowH)
            inboxGrid.addSubview(row)
        }
        inboxScroll.refreshSlimIndicator()
    }

    private func rebuildAllInboxList() {
        allInboxDoc.subviews.forEach { $0.removeFromSuperview() }
        let loadResult = InboxStore.loadNewestFirstWithStatus()
        let items = loadResult.items
        let width = max(1, allInboxCard.bounds.width - 10)
        guard !items.isEmpty else {
            allInboxScroll.isHidden = true
            allInboxEmptyLabel.isHidden = false
            allInboxEmptyLabel.stringValue = loadResult.warning ?? "暂存箱是空的"
            if loadResult.warning != nil {
                allInboxEmptyLabel.frame = NSRect(
                    x: 8,
                    y: allInboxCard.bounds.midY + 8,
                    width: width - 16,
                    height: 18
                )
                allInboxRecovery.frame = NSRect(
                    x: 0,
                    y: allInboxCard.bounds.midY - 34,
                    width: allInboxCard.bounds.width,
                    height: 28
                )
                configureRecovery(
                    allInboxRecovery,
                    folderTitle: "打开暂存箱目录",
                    folderAction: #selector(tapOpenInboxFolder)
                )
                allInboxRecovery.isHidden = false
            } else {
                allInboxEmptyLabel.frame = NSRect(
                    x: 0,
                    y: (allInboxCard.bounds.height - 20) / 2,
                    width: width,
                    height: 20
                )
                allInboxRecovery.isHidden = true
            }
            allInboxDoc.frame = NSRect(x: 0, y: 0, width: width, height: 1)
            allInboxScroll.refreshSlimIndicator()
            return
        }
        allInboxScroll.isHidden = false
        allInboxEmptyLabel.isHidden = true
        allInboxRecovery.isHidden = true
        allInboxEmptyLabel.stringValue = "暂存箱是空的"
        let rowH: CGFloat = rowPitch
        let contentH = max(CGFloat(items.count) * rowH, allInboxCard.bounds.height)
        allInboxDoc.frame = NSRect(x: 0, y: 0, width: width, height: contentH)
        for (index, item) in items.enumerated() {
            let row = makeRecentRow(for: item, width: width, rowHeight: rowH, showDivider: index > 0)
            row.frame = NSRect(x: 0, y: CGFloat(index) * rowH, width: width, height: rowH)
            allInboxDoc.addSubview(row)
        }
        allInboxScroll.refreshSlimIndicator()
    }

    private func rebuildFavoritesGrid() {
        favoritesGrid.subviews.forEach { $0.removeFromSuperview() }
        let items = VaultStore.savedSlices()
        let width = panelW - 20
        if items.isEmpty {
            favoritesScroll.isHidden = true
            favoritesEmptyLabel.isHidden = false
            favoritesEmptyLabel.frame = NSRect(x: 10, y: 118, width: width, height: 18)
            clearFavoritesBtn.isHidden = true
            clearFavoritesBtn.isEnabled = false
            favoritesGrid.frame = NSRect(x: 0, y: 0, width: width, height: 1)
            favoritesScroll.refreshSlimIndicator()
            return
        }
        favoritesScroll.isHidden = false
        favoritesEmptyLabel.isHidden = true
        clearFavoritesBtn.isHidden = false
        clearFavoritesBtn.isEnabled = true
        let rowH = rowPitch
        let contentH = max(CGFloat(items.count) * rowH, favoritesScroll.bounds.height)
        favoritesGrid.frame = NSRect(x: 0, y: 0, width: width, height: contentH)
        for (index, item) in items.enumerated() {
            let row = makeFavoriteRow(
                for: item,
                width: width,
                rowHeight: rowH,
                showDivider: index > 0
            )
            row.frame = NSRect(x: 0, y: CGFloat(index) * rowH, width: width, height: rowH)
            favoritesGrid.addSubview(row)
        }
        favoritesScroll.refreshSlimIndicator()
    }

    private func refreshPermissionsOnly() {
        let scOK = CGPreflightScreenCaptureAccess()
        let axOK = AutoSend.hasAccessibility()
        gearDot.isHidden = (scOK && axOK)

        scIcon.image = opticalIcon("video", target: IconMetrics.optical, relief: true)
        scIcon.setAccessibilityElement(false)
        scSwitch.isGranted = scOK

        let axSym = NSImage(systemSymbolName: "accessibility", accessibilityDescription: nil) != nil ? "accessibility" : "figure.stand"
        axIcon.image = opticalIcon(axSym, target: IconMetrics.optical, relief: true)
        axIcon.setAccessibilityElement(false)
        axSwitch.isGranted = axOK

        autoSendIcon.image = opticalIcon(
            "paperplane",
            target: IconMetrics.optical,
            relief: true
        )
        autoSendIcon.setAccessibilityElement(false)
        let autoSendActions: [RouteAction] = [.antigravity, .codex, .claude]
        let autoSendApproved = autoSendActions.allSatisfy {
            AutoSendPolicy.isUserApproved(for: $0.rawValue)
        }
        autoSendSwitch.isGranted = autoSendApproved
    }

    func refresh() {
        refreshPermissionsOnly()

        let ic = InboxStore.load().count
        let badgeText = PinPillBadgeMetrics.displayText(for: ic)
        inboxBadge.countText = badgeText
        inboxBadge.setAccessibilityLabel("\(ic) 条暂存")
        inboxBadge.isHidden = (ic == 0)
        if let button = inboxIconButton {
            let badgeDiameter = PinPillBadgeMetrics.diameter(for: ic)
            let center = NSPoint(
                x: button.frame.maxX - 6.5,
                y: button.frame.maxY - 6.5
            )
            inboxBadge.frame = NSRect(
                x: center.x - badgeDiameter / 2,
                y: center.y - badgeDiameter / 2,
                width: badgeDiameter,
                height: badgeDiameter
            )
        }
        rebuildRecentList()
    }

    func dataDidChange() {
        refresh()
        guard let current = navigationStack.last else { return }
        if current === favoritesView
            || current === inboxView
            || current === allInboxView
            || current === allRecentView
            || current === mainView {
            showOnly(current)
        }
    }

    private func pushView(_ target: NSView) {
        if navigationStack.last !== target {
            navigationStack.append(target)
        }
        showOnly(target)
    }

    @objc private func goBack() {
        if navigationStack.count > 1 {
            navigationStack.removeLast()
        }
        let target = navigationStack.last ?? mainView
        if target === mainView {
            refresh()
        } else if target === settingsView {
            refreshPermissionsOnly()
        }
        showOnly(target)
    }

    @objc private func showInboxSheet() {
        pushView(inboxView)
    }

    @objc private func showSettings() {
        refreshPermissionsOnly()
        pushView(settingsView)
    }

    @objc private func showAllRecent() {
        pushView(allRecentView)
    }

    @objc private func showFavorites() {
        pushView(favoritesView)
    }

    @objc private func showAllInbox() {
        pushView(allInboxView)
    }

    @objc private func showDockManager() {
        rebuildDockManagerRows()
        pushView(dockManagerView)
    }

    @objc private func showMain() {
        navigationStack = [mainView]
        refresh()
        showOnly(mainView)
    }

    @objc private func tapScreenSwitch() {
        let scOK = CGPreflightScreenCaptureAccess()
        if !scOK { _ = CGRequestScreenCaptureAccess() }
        scSwitch.isGranted = scOK
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func tapAccessibilitySwitch() {
        let axOK = AutoSend.hasAccessibility()
        if !axOK { _ = AutoSend.promptAccessibilityIfNeeded() }
        axSwitch.isGranted = axOK
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func tapAutoSendSwitch() {
        let approved = !autoSendSwitch.isGranted
        for action in [RouteAction.antigravity, .codex, .claude] {
            AutoSendPolicy.setUserApproved(approved, for: action.rawValue)
        }
        autoSendSwitch.isGranted = approved
    }

    private func visiblePanelView() -> NSView? {
        let candidates = [
            onboardingView,
            mainView,
            inboxView,
            settingsView,
            dockManagerView,
            allRecentView,
            favoritesView,
            allInboxView
        ]
        if let visible = candidates.first(where: { !$0.isHidden }) {
            return visible
        }
        return navigationStack.last
    }

    private func frostedBackdropImage() -> NSImage? {
        let bounds = view.bounds
        guard bounds.width > 0, bounds.height > 0,
              let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else {
            return nil
        }
        view.cacheDisplay(in: bounds, to: rep)
        guard let input = CIImage(bitmapImageRep: rep) else { return nil }
        let extent = input.extent
        let scale = max(1, CGFloat(rep.pixelsWide) / bounds.width)

        guard let blur = CIFilter(name: "CIGaussianBlur") else { return nil }
        blur.setValue(input, forKey: kCIInputImageKey)
        blur.setValue(6.5 * scale, forKey: kCIInputRadiusKey)
        guard let blurred = blur.outputImage?.cropped(to: extent) else { return nil }

        let dimFilter = CIFilter(name: "CIColorMatrix")
        dimFilter?.setValue(blurred, forKey: kCIInputImageKey)
        dimFilter?.setValue(CIVector(x: 0.94, y: 0, z: 0, w: 0), forKey: "inputRVector")
        dimFilter?.setValue(CIVector(x: 0, y: 0.94, z: 0, w: 0), forKey: "inputGVector")
        dimFilter?.setValue(CIVector(x: 0, y: 0, z: 0.94, w: 0), forKey: "inputBVector")
        dimFilter?.setValue(CIVector(x: 0, y: 0, z: 0, w: 1), forKey: "inputAVector")
        dimFilter?.setValue(CIVector(x: 0, y: 0, z: 0, w: 0), forKey: "inputBiasVector")
        let filtered = (dimFilter?.outputImage ?? blurred).cropped(to: extent)

        let context = CIContext(options: nil)
        guard let cgImage = context.createCGImage(filtered, from: extent) else { return nil }
        return NSImage(cgImage: cgImage, size: bounds.size)
    }

    private func presentClearConfirmation(_ kind: ClearConfirmKind, returnFocus: NSView?) {
        guard clearConfirmKind == nil, let visible = visiblePanelView() else { return }
        let count: Int
        switch kind {
        case .recent:
            count = CacheStore.loadWithStatus().items.count
        case .inbox:
            count = InboxStore.load().count
        case .favorites:
            count = VaultStore.savedSlices().count
        }
        let copy = kind.copy(count: count)

        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        clearConfirmOverlay.setBackdropImage(frostedBackdropImage())
        clearConfirmOverlay.cardView.configure(title: copy.title, message: copy.message)
        clearConfirmOverlay.frame = view.bounds
        clearConfirmOverlay.needsLayout = true
        clearConfirmOverlay.layoutSubtreeIfNeeded()
        clearConfirmOverlay.isHidden = false

        clearConfirmHiddenView = visible
        visible.isHidden = true
        clearConfirmKind = kind
        clearConfirmReturnTrigger = returnFocus
        installClearConfirmKeyMonitor()

        if let window = view.window {
            window.recalculateKeyViewLoop()
            window.makeFirstResponder(clearConfirmOverlay.cardView.cancelButton)
        }
    }

    private func dismissClearConfirmation(restoreFocus: Bool = true) {
        guard clearConfirmKind != nil || !clearConfirmOverlay.isHidden else { return }
        clearConfirmKind = nil
        removeClearConfirmKeyMonitor()
        clearConfirmOverlay.isHidden = true
        clearConfirmOverlay.setBackdropImage(nil)
        if let hidden = clearConfirmHiddenView {
            hidden.isHidden = false
        }
        clearConfirmHiddenView = nil
        let trigger = clearConfirmReturnTrigger
        clearConfirmReturnTrigger = nil

        guard let window = view.window else { return }
        window.recalculateKeyViewLoop()
        if restoreFocus, let trigger, !trigger.isHidden, trigger.window != nil {
            window.makeFirstResponder(trigger)
        } else if !restoreFocus {
            window.makeFirstResponder(nil)
        }
    }

    private func installClearConfirmKeyMonitor() {
        removeClearConfirmKeyMonitor()
        clearConfirmKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.clearConfirmKind != nil, event.keyCode == 53 else { return event }
            self.dismissClearConfirmation()
            return nil
        }
    }

    private func removeClearConfirmKeyMonitor() {
        if let monitor = clearConfirmKeyMonitor {
            NSEvent.removeMonitor(monitor)
            clearConfirmKeyMonitor = nil
        }
    }

    @objc private func tapClearConfirmCancel() {
        dismissClearConfirmation()
    }

    @objc private func tapClearConfirmAccept() {
        guard let kind = clearConfirmKind else { return }
        dismissClearConfirmation(restoreFocus: false)
        switch kind {
        case .recent:
            onAction?("clearCache")
        case .inbox:
            onAction?("clearInbox")
        case .favorites:
            onAction?("clearSaved")
        }
    }

    @objc private func tapClearRecent(_ sender: NSButton) {
        presentClearConfirmation(.recent, returnFocus: sender)
    }

    @objc private func tapCapture() { onAction?("capture") }
    @objc private func tapOpenCacheFolder() { onAction?("openCache") }
    @objc private func tapOpenInboxFolder() { onAction?("openInbox") }
    @objc private func tapOpenInboxAssets() { onAction?("openInboxAssets") }
    @objc private func tapOpenLog() { onAction?("openLog") }
    @objc private func tapOpenInbox() { onAction?("openInbox") }
    @objc private func tapExportInbox() { onAction?("exportInbox") }
    @objc private func tapCopyMD() { onAction?("copyMD") }
    @objc private func tapClearInbox(_ sender: NSButton) {
        presentClearConfirmation(.inbox, returnFocus: sender)
    }

    @objc private func tapClearFavorites(_ sender: NSButton) {
        presentClearConfirmation(.favorites, returnFocus: sender)
    }
    @objc private func tapOpenSaved() { onAction?("openSaved") }
    @objc private func tapQuit() { onAction?("quit") }
}
