import Cocoa
import CoreText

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

final class PillToggleButton: NSButton {
    private let knob = NSView()
    private let onColor = PinPillTheme.amberSwitch
    private let offColor = NSColor(srgbRed: 0.212, green: 0.235, blue: 0.275, alpha: 1.0)
    private let onKnobColor = PinPillTheme.warmWhite
    private let offKnobColor = NSColor(srgbRed: 0.682, green: 0.706, blue: 0.741, alpha: 1.0)

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        title = ""
        isBordered = false
        setButtonType(.toggle)
        focusRingType = .exterior
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = false

        knob.wantsLayer = true
        knob.layer?.cornerRadius = 9
        knob.layer?.shadowColor = NSColor.black.cgColor
        knob.layer?.shadowOpacity = 0.28
        knob.layer?.shadowRadius = 3
        knob.layer?.shadowOffset = CGSize(width: 0, height: -1.5)
        addSubview(knob)
        updateStyle()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var state: NSControl.StateValue {
        didSet { updateStyle() }
    }

    override func layout() {
        super.layout()
        layer?.cornerRadius = bounds.height / 2
        let isOn = state == .on
        knob.frame = NSRect(
            x: isOn ? bounds.width - 21 : 3,
            y: (bounds.height - 18) / 2,
            width: 18,
            height: 18
        )
        knob.layer?.cornerRadius = knob.bounds.height / 2
    }

    private func updateStyle() {
        let isOn = state == .on
        layer?.backgroundColor = (isOn ? onColor : offColor).cgColor
        layer?.borderWidth = 1
        layer?.borderColor = (isOn
            ? PinPillTheme.warmWhite.withAlphaComponent(0.10)
            : NSColor.white.withAlphaComponent(0.055)).cgColor
        knob.layer?.backgroundColor = (isOn ? onKnobColor : offKnobColor).cgColor
        needsLayout = true
    }
}

final class PermissionStatusButton: NSButton {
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

    override var intrinsicContentSize: NSSize { NSSize(width: 72, height: 26) }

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

        if isGranted {
            let fill = isPressed ? PinPillTheme.group : PinPillTheme.groupHover
            fill.setFill()
            path.fill()
            PinPillTheme.toastSuccess.withAlphaComponent(isHovering ? 0.62 : 0.42).setStroke()
            path.lineWidth = 1
            path.stroke()

            let dot = NSBezierPath(ovalIn: NSRect(x: 11, y: (bounds.height - 6) / 2, width: 6, height: 6))
            PinPillTheme.toastSuccess.setFill()
            dot.fill()

            drawCentered(
                "已授权",
                in: NSRect(x: 7, y: 0, width: bounds.width - 7, height: bounds.height),
                color: PinPillTheme.ink
            )
        } else {
            let fill: NSColor
            if isPressed {
                fill = PinPillTheme.amberSwitch
            } else if isHovering {
                fill = PinPillTheme.amberDeep
            } else {
                fill = PinPillTheme.toastAmber
            }
            fill.setFill()
            path.fill()
            NSColor.white.withAlphaComponent(isHovering ? 0.28 : 0.18).setStroke()
            path.lineWidth = 1
            path.stroke()
            drawCentered(
                "去授权",
                in: bounds,
                color: PinPillTheme.amberInk
            )
        }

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

    private func drawCentered(_ text: String, in rect: NSRect, color: NSColor) {
        let font = NSFont.systemFont(ofSize: 10.6, weight: .semibold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color
        ]
        let size = (text as NSString).size(withAttributes: attrs)
        let target = NSRect(
            x: rect.midX - size.width / 2,
            y: rect.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
        (text as NSString).draw(in: target, withAttributes: attrs)
    }

    private func updateStyle() {
        let actionText = isGranted ? "已授权，打开系统设置" : "去授权，打开系统设置"
        setAccessibilityLabel(
            permissionName.isEmpty ? actionText : "\(permissionName)，\(actionText)"
        )
        toolTip = "由 macOS 系统设置管理；点击打开对应权限页面"
        needsDisplay = true
    }
}

final class CountBadgeView: NSView {
    var countText = "" {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard !countText.isEmpty else { return }
        let badgePath = NSBezierPath(
            roundedRect: bounds,
            xRadius: bounds.height / 2,
            yRadius: bounds.height / 2
        )
        PinPillTheme.dangerFill.setFill()
        badgePath.fill()

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let fontSize: CGFloat = countText.count > 1 ? 7.4 : 8.3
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
        wantsLayer = true
        layer?.backgroundColor = hoverColor.cgColor
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = baseColor.cgColor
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
    private var lastY: CGFloat = 0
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
        lastY = convert(event.locationInWindow, from: nil).y
        NSCursor.closedHand.push()
        updateThumb()
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDragging else { return }
        let currentY = convert(event.locationInWindow, from: nil).y
        let downwardDelta = lastY - currentY
        lastY = currentY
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

final class MenuPopoverController: NSViewController {
    var onAction: ((String) -> Void)?
    var onCopyRecent: ((CaptureBundle) -> Void)?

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
    private let inboxEmptyLabel = NSTextField(labelWithString: "暂存箱是空的")
    private let inboxRecovery = NSView()
    private let inboxPackBtn = ColorHoverButton(frame: .zero)
    private let clearInboxBtn = NSButton()

    private let favoritesGrid = FlippedContentView()
    private let favoritesEmptyLabel = NSTextField(labelWithString: "收藏夹是空的")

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
    private let autoSendSwitch = PillToggleButton(frame: .zero)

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

    private enum IconMetrics {
        static let panel: CGFloat = 12.5
        static let gridMore: CGFloat = 18
        static let compact: CGFloat = 14
        static let micro: CGFloat = 8
        static let route: CGFloat = 20
        static let dockSystem: CGFloat = 22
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
        let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage()
        let cfg = NSImage.SymbolConfiguration(pointSize: size, weight: .medium)
            .applying(NSImage.SymbolConfiguration(hierarchicalColor: tint))
        let colored = base.withSymbolConfiguration(cfg) ?? base
        guard relief else { return colored }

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
        tint: NSColor? = nil,
        bg: NSColor = .clear,
        action: Selector
    ) -> NSButton {
        let b = NSButton(
            image: sfIcon(symbol, size: symbolSize, tint: tint ?? PinPillTheme.iconPearl, relief: true),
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
            x: 18,
            y: y,
            size: 28,
            symbolSize: 13.5,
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

    private func makeIconTile(symbol: String, frame: NSRect, tint: NSColor) -> NSView {
        let tile = NSView(frame: frame)
        let icon = NSImageView(frame: NSRect(x: 4, y: 4, width: 24, height: 24))
        icon.image = sfIcon(symbol, size: IconMetrics.panel, tint: tint, relief: true)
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

    private func mainHeight(for itemCount: Int) -> CGFloat {
        let contentHeight: CGFloat = itemCount == 0 ? 72 : CGFloat(itemCount) * rowPitch
        return 132 + contentHeight + 18
    }

    private func inboxPanelHeight(for itemCount: Int) -> CGFloat {
        guard itemCount > 0 else { return 176 }
        let displayed = min(itemCount, 8) + (itemCount > 8 ? 1 : 0)
        let gridH = gridHeight(forDisplayed: displayed)
        return 62 + gridH + 12 + 40 + 18
    }

    private func favoritesPanelHeight(for itemCount: Int) -> CGFloat {
        guard itemCount > 0 else { return 176 }
        let gridH = gridHeight(forDisplayed: min(itemCount, 9))
        return 62 + gridH + 18
    }

    private func scrollingPanelHeight(for itemCount: Int) -> CGFloat {
        guard itemCount > 0 else { return 152 }
        return 62 + min(CGFloat(itemCount) * rowPitch, rowPitch * 6) + 18
    }

    private let rowPitch: CGFloat = 48
    private let panelW: CGFloat = 400
    private let compactH: CGFloat = 294
    private let onboardingH: CGFloat = 370
    private let settingsH: CGFloat = 448
    private let inboxH: CGFloat = 500
    private let favoritesH: CGFloat = 404
    private let allInboxH: CGFloat = 368
    private let managerH: CGFloat = 464
    private let allRecentH: CGFloat = 368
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
        let newH: CGFloat
        if target === onboardingView { newH = onboardingH }
        else if target === dockManagerView { newH = managerH }
        else if target === settingsView { newH = settingsH }
        else if target === inboxView { newH = inboxPanelHeight(for: InboxStore.load().count) }
        else if target === favoritesView { newH = favoritesPanelHeight(for: VaultStore.savedSlices().count) }
        else if target === allInboxView { newH = scrollingPanelHeight(for: InboxStore.load().count) }
        else if target === allRecentView { newH = scrollingPanelHeight(for: CacheStore.loadWithStatus().items.count) }
        else { newH = mainHeight(for: min(CacheStore.loadWithStatus().items.count, 3)) }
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
            dockListStack.frame = NSRect(x: 18, y: 16, width: panelW - 36, height: managerH - 68)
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
            let cardW = panelW - 36
            let cardH = newH - 80
            allRecentCard.frame = NSRect(x: 18, y: 18, width: cardW, height: cardH)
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
        root.layer?.cornerRadius = 12
        root.layer?.masksToBounds = true
        root.layer?.backgroundColor = panelBG.cgColor
        root.layer?.borderWidth = 1
        root.layer?.borderColor = NSColor.white.withAlphaComponent(0.105).cgColor

        // ==================== 0. FIRST-RUN GUIDE ====================
        onboardingView.frame = NSRect(x: 0, y: 0, width: w, height: onboardingH)
        onboardingView.isHidden = true
        let guideMark = makeBrandMark(x: 20, y: onboardingH - 51, size: 22)
        onboardingView.addSubview(guideMark)
        let guideTitle = NSTextField(labelWithString: "开始使用 PinPill")
        guideTitle.font = NSFont.systemFont(ofSize: 15.5, weight: .semibold)
        guideTitle.textColor = ink
        guideTitle.frame = NSRect(x: 50, y: onboardingH - 45, width: 220, height: 20)
        onboardingView.addSubview(guideTitle)
        let guideSub = NSTextField(labelWithString: "按 ⌘ ⇧ 2 定格屏幕，框选要留下的部分。")
        guideSub.font = NSFont.systemFont(ofSize: 11.2, weight: .regular)
        guideSub.textColor = mutedInk
        guideSub.frame = NSRect(x: 20, y: onboardingH - 78, width: w - 40, height: 17)
        onboardingView.addSubview(guideSub)

        let guideCard = NSView(frame: NSRect(x: 18, y: 104, width: w - 36, height: 156))
        guideCard.wantsLayer = true
        guideCard.layer?.cornerRadius = 8
        guideCard.layer?.masksToBounds = true
        guideCard.layer?.backgroundColor = groupBG.cgColor
        guideCard.layer?.borderWidth = 1
        guideCard.layer?.borderColor = NSColor.white.withAlphaComponent(0.055).cgColor
        onboardingView.addSubview(guideCard)

        guideCard.addSubview(
            makeOnboardingRow(
                symbol: "rectangle.stack",
                title: "最近截图",
                detail: "临时记录，自动滚动替换",
                y: 104,
                width: guideCard.bounds.width
            )
        )
        guideCard.addSubview(makeGuideDivider(y: 104, width: guideCard.bounds.width))
        guideCard.addSubview(
            makeOnboardingRow(
                symbol: "tray",
                title: "暂存箱",
                detail: "本次任务的多条素材，打包发给 AI",
                y: 52,
                width: guideCard.bounds.width
            )
        )
        guideCard.addSubview(makeGuideDivider(y: 52, width: guideCard.bounds.width))
        guideCard.addSubview(
            makeOnboardingRow(
                symbol: "bookmark",
                title: "收藏夹",
                detail: "值得长期保留的切片",
                y: 0,
                width: guideCard.bounds.width
            )
        )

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
        let guideFont = NSFont.systemFont(ofSize: 13, weight: .semibold)
        guideStart.font = guideFont
        guideStart.attributedTitle = NSAttributedString(
            string: "  开始划选",
            attributes: [
                .font: guideFont,
                .foregroundColor: PinPillTheme.primaryActionForeground
            ]
        )
        guideStart.contentTintColor = PinPillTheme.primaryActionForeground
        guideStart.layer?.cornerRadius = 8
        guideStart.layer?.backgroundColor = amber.cgColor
        guideStart.focusRingType = .exterior
        guideStart.frame = NSRect(x: 18, y: 26, width: 230, height: 40)
        guideStart.setAccessibilityLabel("开始划选，Command Shift 2")
        guideStart.setAccessibilityHelp("关闭引导并立即定格当前屏幕")
        onboardingView.addSubview(guideStart)
        onboardingPrimaryRef = guideStart

        let guideLater = NSButton(title: "稍后", target: self, action: #selector(tapOnboardingDone))
        guideLater.isBordered = false
        guideLater.wantsLayer = true
        guideLater.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)
        guideLater.contentTintColor = ink
        guideLater.layer?.cornerRadius = 8
        guideLater.layer?.backgroundColor = groupBG.cgColor
        guideLater.layer?.borderWidth = 1
        guideLater.layer?.borderColor = NSColor.white.withAlphaComponent(0.07).cgColor
        guideLater.focusRingType = .exterior
        guideLater.frame = NSRect(x: 254, y: 26, width: 128, height: 40)
        guideLater.setAccessibilityLabel("稍后，进入主面板")
        onboardingView.addSubview(guideLater)
        root.addSubview(onboardingView)

        // ==================== 1. MAIN VIEW ====================
        mainView.frame = NSRect(x: 0, y: 0, width: w, height: h)
        let brandMark = makeBrandMark(x: 18, y: h - 43, size: 20)
        mainView.addSubview(brandMark)

        let brand = NSTextField(labelWithString: "PinPill")
        brand.font = NSFont.systemFont(ofSize: 14.5, weight: .semibold)
        brand.textColor = ink
        brand.frame = NSRect(x: 45, y: h - 42, width: 140, height: 18)
        mainView.addSubview(brand)

        let settingsBtn = makeIconBtn("gearshape", tooltip: "设置", x: w - 50, y: h - 50, size: 32, action: #selector(showSettings))
        mainView.addSubview(settingsBtn)

        let favoritesBtn = makeIconBtn("bookmark", tooltip: "收藏夹", x: w - 88, y: h - 50, size: 32, action: #selector(showFavorites))
        mainView.addSubview(favoritesBtn)

        let inboxBtn = makeIconBtn("tray", tooltip: "暂存箱", x: w - 126, y: h - 50, size: 32, action: #selector(showInboxSheet))
        inboxIconButton = inboxBtn
        inboxBadge.frame = NSRect(
            x: inboxBtn.frame.maxX - 14,
            y: inboxBtn.frame.maxY - 14,
            width: 14,
            height: 14
        )
        inboxBadge.countText = "0"
        inboxBadge.setAccessibilityElement(true)
        inboxBadge.setAccessibilityRole(.staticText)
        mainView.addSubview(inboxBtn)
        mainView.addSubview(inboxBadge)

        let capture = PressableCardView(frame: NSRect(x: 18, y: h - 100, width: w - 36, height: 42))
        capture.wantsLayer = true
        capture.layer?.cornerRadius = 7
        capture.layer?.backgroundColor = amber.cgColor
        capture.layer?.shadowColor = NSColor.black.cgColor
        capture.layer?.shadowRadius = 4
        capture.layer?.shadowOffset = CGSize(width: 0, height: -2)
        capture.overlayCornerRadius = 7
        capture.idleShadowOpacity = 0.18
        capture.hoverShadowOpacity = 0.38
        capture.pressedShadowOpacity = 0.08
        capture.hoverTint = amberDeep
        capture.pressedTint = PinPillTheme.amberSwitch
        let capIcon = NSImageView(frame: NSRect(x: 14, y: 12, width: 18, height: 18))
        capIcon.image = sfIcon(
            "viewfinder",
            size: 17,
            tint: PinPillTheme.primaryActionForeground,
            relief: true
        )
        capture.addSubview(capIcon)
        let capLabel = NSTextField(labelWithString: "划选区域")
        capLabel.font = NSFont.systemFont(ofSize: 14, weight: .bold)
        capLabel.textColor = PinPillTheme.primaryActionForeground
        capLabel.frame = NSRect(x: 42, y: 12, width: 62, height: 18)
        capture.addSubview(capLabel)
        let capHint = NSTextField(labelWithString: "框选后发送给 AI")
        capHint.font = NSFont.systemFont(ofSize: 10.0, weight: .medium)
        capHint.textColor = PinPillTheme.primaryActionSecondaryForeground
        capHint.frame = NSRect(x: 110, y: 13.5, width: 84, height: 15)
        capture.addSubview(capHint)
        let capKey = ShortcutClusterView(
            symbols: ["⌘", "⇧", "2"],
            inkHeight: 8,
            gapRatio: 0.5
        )
        capKey.frame = NSRect(
            x: capture.bounds.width - 22 - capKey.clusterWidth,
            y: 12,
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
        recentTitle.font = NSFont.systemFont(ofSize: 10.8, weight: .semibold)
        recentTitle.textColor = mutedInk
        recentTitle.frame = NSRect(x: 20, y: h - 126, width: 100, height: 16)
        mainView.addSubview(recentTitle)

        viewAllRecentBtn.title = "更多"
        viewAllRecentBtn.target = self
        viewAllRecentBtn.action = #selector(showAllRecent)
        viewAllRecentBtn.isBordered = false
        viewAllRecentBtn.focusRingType = .exterior
        viewAllRecentBtn.alignment = .right
        viewAllRecentBtn.font = NSFont.systemFont(ofSize: 10.5, weight: .medium)
        viewAllRecentBtn.attributedTitle = NSAttributedString(
            string: "更多",
            attributes: [.font: NSFont.systemFont(ofSize: 10.5, weight: .medium), .foregroundColor: mutedInk]
        )
        viewAllRecentBtn.frame = NSRect(x: w - 62, y: h - 129, width: 44, height: 20)
        mainView.addSubview(viewAllRecentBtn)

        recentCard.frame = NSRect(x: 18, y: 18, width: w - 36, height: 147)
        recentCard.wantsLayer = true
        recentCard.layer?.cornerRadius = 8
        recentCard.layer?.masksToBounds = true
        recentCard.layer?.backgroundColor = listBG.cgColor
        recentCard.layer?.borderWidth = 1
        recentCard.layer?.borderColor = NSColor.white.withAlphaComponent(0.055).cgColor
        mainView.addSubview(recentCard)

        recentEmptyLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        recentEmptyLabel.textColor = subtleInk
        recentEmptyLabel.alignment = .center
        recentEmptyLabel.frame = NSRect(x: 0, y: 0, width: w - 36, height: 20)
        recentCard.addSubview(recentEmptyLabel)
        recentRecovery.frame = NSRect(x: 0, y: 0, width: w - 36, height: 28)
        recentRecovery.isHidden = true
        recentCard.addSubview(recentRecovery)
        [brandMark, brand, settingsBtn, favoritesBtn, inboxBtn, inboxBadge, capture, recentTitle, viewAllRecentBtn, recentCard].forEach {
            $0.autoresizingMask = [.minYMargin]
        }
        root.addSubview(mainView)

        // ==================== 2. INBOX NINE-GRID ====================
        let ih = inboxH
        inboxView.frame = NSRect(x: 0, y: 0, width: w, height: ih)
        inboxView.isHidden = true

        let inboxBack = makeBackButton(tooltip: "返回", y: ih - 44, action: #selector(goBack))
        inboxView.addSubview(inboxBack)
        let inbHead = NSTextField(labelWithString: "暂存箱")
        inbHead.font = NSFont.systemFont(ofSize: 14.5, weight: .semibold)
        inbHead.textColor = ink
        inbHead.frame = NSRect(x: 56, y: ih - 44, width: 190, height: 20)
        inboxView.addSubview(inbHead)
        inboxBack.autoresizingMask = [.minYMargin]
        inbHead.autoresizingMask = [.minYMargin]

        inboxGrid.frame = NSRect(x: 18, y: ih - 350, width: w - 36, height: 284)
        inboxGrid.wantsLayer = true
        inboxGrid.layer?.masksToBounds = false
        inboxGrid.layer?.backgroundColor = NSColor.clear.cgColor
        inboxGrid.layer?.borderWidth = 0
        inboxView.addSubview(inboxGrid)

        inboxEmptyLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        inboxEmptyLabel.textColor = subtleInk
        inboxEmptyLabel.alignment = .center
        inboxEmptyLabel.frame = NSRect(x: 0, y: 70, width: w - 36, height: 20)
        inboxGrid.addSubview(inboxEmptyLabel)
        inboxRecovery.frame = NSRect(x: 0, y: 42, width: w - 36, height: 28)
        inboxRecovery.isHidden = true
        inboxGrid.addSubview(inboxRecovery)

        inboxPackBtn.title = "  打包发给 AI"
        inboxPackBtn.image = paperPlaneTrailIcon(size: 18, tint: PinPillTheme.primaryActionForeground)
        inboxPackBtn.imagePosition = .imageLeft
        inboxPackBtn.imageHugsTitle = true
        inboxPackBtn.isBordered = false
        inboxPackBtn.focusRingType = .exterior
        inboxPackBtn.wantsLayer = true
        let packFont = NSFont.systemFont(ofSize: 12.5, weight: .bold)
        inboxPackBtn.font = packFont
        inboxPackBtn.attributedTitle = NSAttributedString(
            string: "  打包发给 AI",
            attributes: [
                .font: packFont,
                .foregroundColor: PinPillTheme.primaryActionForeground
            ]
        )
        inboxPackBtn.contentTintColor = PinPillTheme.primaryActionForeground
        inboxPackBtn.layer?.cornerRadius = 7
        inboxPackBtn.normalBackground = amber
        inboxPackBtn.hoverBackground = amberDeep
        inboxPackBtn.pressedBackground = PinPillTheme.amberSwitch
        inboxPackBtn.target = self
        inboxPackBtn.action = #selector(tapExportInbox)
        let gridWidth = CGFloat(GridMetrics.columns) * GridMetrics.cellWidth
            + CGFloat(GridMetrics.columns - 1) * GridMetrics.gap
        let actionX = (w - gridWidth) / 2
        clearInboxBtn.frame = NSRect(
            x: actionX,
            y: 18,
            width: GridMetrics.cellWidth,
            height: 40
        )
        inboxPackBtn.frame = NSRect(
            x: actionX + GridMetrics.cellWidth + GridMetrics.gap,
            y: 18,
            width: gridWidth - GridMetrics.cellWidth - GridMetrics.gap,
            height: 40
        )
        inboxView.addSubview(inboxPackBtn)

        clearInboxBtn.title = "  清空"
        clearInboxBtn.image = sfIcon("trash", size: IconMetrics.compact, tint: danger, relief: true)
        clearInboxBtn.imagePosition = .imageLeft
        clearInboxBtn.imageHugsTitle = true
        clearInboxBtn.isBordered = false
        clearInboxBtn.focusRingType = .exterior
        clearInboxBtn.wantsLayer = true
        clearInboxBtn.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        clearInboxBtn.contentTintColor = danger
        clearInboxBtn.layer?.cornerRadius = 7
        clearInboxBtn.layer?.backgroundColor = dangerSurface.cgColor
        clearInboxBtn.layer?.borderWidth = 1
        clearInboxBtn.layer?.borderColor = dangerBorder.cgColor
        clearInboxBtn.target = self
        clearInboxBtn.action = #selector(tapClearInbox)
        inboxView.addSubview(clearInboxBtn)
        root.addSubview(inboxView)

        // ==================== 3. SETTINGS VIEW ====================
        let sh = settingsH
        settingsView.frame = NSRect(x: 0, y: 0, width: w, height: sh)
        settingsView.isHidden = true

        settingsView.addSubview(makeBackButton(tooltip: "返回", y: sh - 44, action: #selector(goBack)))
        let setTitle = NSTextField(labelWithString: "设置")
        setTitle.font = NSFont.systemFont(ofSize: 14.5, weight: .semibold)
        setTitle.textColor = ink
        setTitle.frame = NSRect(x: 56, y: sh - 44, width: 120, height: 20)
        settingsView.addSubview(setTitle)

        func makeInsetCard(y: CGFloat, height: CGFloat) -> NSView {
            let v = NSView(frame: NSRect(x: 18, y: y, width: w - 36, height: height))
            v.wantsLayer = true
            v.layer?.cornerRadius = 8
            v.layer?.masksToBounds = true
            v.layer?.backgroundColor = groupBG.cgColor
            v.layer?.borderWidth = 1
            v.layer?.borderColor = NSColor.white.withAlphaComponent(0.055).cgColor
            return v
        }

        // Permissions: 屏幕录制 / 辅助功能 / 自动发送
        let permCard = makeInsetCard(y: sh - 210, height: rowPitch * 3)
        let permW = permCard.bounds.width
        let permissionActionW: CGFloat = 72
        let permissionSubX: CGFloat = 138
        let permSubW = permW - 14 - permissionActionW - 8 - permissionSubX

        let scRowY = rowPitch * 2
        let scTile = NSView(frame: NSRect(x: 12, y: scRowY + 8, width: 32, height: 32))
        scIcon.frame = NSRect(x: 4, y: 4, width: 24, height: 24)
        scIcon.imageScaling = .scaleProportionallyDown
        scIcon.imageAlignment = .alignCenter
        scTile.addSubview(scIcon)
        permCard.addSubview(scTile)
        let scLbl = NSTextField(labelWithString: "屏幕录制")
        scLbl.font = NSFont.systemFont(ofSize: 12.4, weight: .medium)
        scLbl.textColor = ink
        scLbl.frame = NSRect(x: 56, y: scRowY + 15, width: 76, height: 18)
        permCard.addSubview(scLbl)
        let scSub = NSTextField(labelWithString: "必须开启才能截图")
        scSub.font = NSFont.systemFont(ofSize: 9.8, weight: .regular)
        scSub.textColor = mutedInk
        scSub.frame = NSRect(x: permissionSubX, y: scRowY + 17, width: permSubW, height: 15)
        permCard.addSubview(scSub)
        scSwitch.permissionName = "屏幕录制"
        scSwitch.target = self
        scSwitch.action = #selector(tapScreenSwitch)
        scSwitch.frame = NSRect(
            x: permW - 14 - permissionActionW,
            y: scRowY + (rowPitch - 26) / 2,
            width: permissionActionW,
            height: 26
        )
        permCard.addSubview(scSwitch)

        let permDiv = NSView(frame: NSRect(x: 56, y: rowPitch * 2 - 0.5, width: permW - 70, height: 1))
        permDiv.wantsLayer = true
        permDiv.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        permCard.addSubview(permDiv)

        let axRowY = rowPitch
        let axTile = NSView(frame: NSRect(x: 12, y: axRowY + 8, width: 32, height: 32))
        axIcon.frame = NSRect(x: 4, y: 4, width: 24, height: 24)
        axIcon.imageScaling = .scaleProportionallyDown
        axIcon.imageAlignment = .alignCenter
        axTile.addSubview(axIcon)
        permCard.addSubview(axTile)
        let axLbl = NSTextField(labelWithString: "辅助功能")
        axLbl.font = NSFont.systemFont(ofSize: 12.4, weight: .medium)
        axLbl.textColor = ink
        axLbl.frame = NSRect(x: 56, y: axRowY + 15, width: 76, height: 18)
        permCard.addSubview(axLbl)
        let axSub = NSTextField(labelWithString: "仅自动发送需要")
        axSub.font = NSFont.systemFont(ofSize: 9.8, weight: .regular)
        axSub.textColor = mutedInk
        axSub.frame = NSRect(x: permissionSubX, y: axRowY + 17, width: permSubW, height: 15)
        permCard.addSubview(axSub)
        axSwitch.permissionName = "辅助功能"
        axSwitch.target = self
        axSwitch.action = #selector(tapAccessibilitySwitch)
        axSwitch.frame = NSRect(
            x: permW - 14 - permissionActionW,
            y: axRowY + (rowPitch - 26) / 2,
            width: permissionActionW,
            height: 26
        )
        permCard.addSubview(axSwitch)

        let axDiv = NSView(frame: NSRect(x: 56, y: rowPitch - 0.5, width: permW - 70, height: 1))
        axDiv.wantsLayer = true
        axDiv.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        permCard.addSubview(axDiv)

        let autoTile = NSView(frame: NSRect(x: 12, y: 8, width: 32, height: 32))
        autoSendIcon.frame = NSRect(x: 4, y: 4, width: 24, height: 24)
        autoSendIcon.imageScaling = .scaleProportionallyDown
        autoSendIcon.imageAlignment = .alignCenter
        autoTile.addSubview(autoSendIcon)
        permCard.addSubview(autoTile)
        let autoLbl = NSTextField(labelWithString: "自动发送")
        autoLbl.font = NSFont.systemFont(ofSize: 12.4, weight: .medium)
        autoLbl.textColor = ink
        autoLbl.frame = NSRect(x: 56, y: 15, width: 76, height: 18)
        permCard.addSubview(autoLbl)
        let autoSub = NSTextField(labelWithString: "默认关闭 · 校验后自动回车")
        autoSub.font = NSFont.systemFont(ofSize: 9.8, weight: .regular)
        autoSub.textColor = mutedInk
        autoSub.frame = NSRect(x: permissionSubX, y: 17, width: permSubW, height: 15)
        permCard.addSubview(autoSub)
        autoSendSwitch.target = self
        autoSendSwitch.action = #selector(tapAutoSendSwitch)
        autoSendSwitch.setAccessibilityLabel("自动发送")
        autoSendSwitch.toolTip = "默认关闭。开启后，仅当目标、新对话和粘贴校验全部通过时才自动按回车"
        autoSendSwitch.frame = NSRect(x: permW - 14 - 42, y: (rowPitch - 25) / 2, width: 42, height: 25)
        permCard.addSubview(autoSendSwitch)
        settingsView.addSubview(permCard)

        // Navigation: 暂存箱 / 收藏夹 / 自定义 Dock
        let navCard = makeInsetCard(y: 82, height: rowPitch * 3)
        let navW = navCard.bounds.width

        func addNavRow(to card: NSView, symbol: String, title: String, subtitle: String, y: CGFloat, action: Selector) {
            let hit = PanelHoverRow(frame: NSRect(x: 0, y: y, width: navW, height: rowPitch))
            let iconTile = makeIconTile(
                symbol: symbol,
                frame: NSRect(x: 12, y: 8, width: 32, height: 32),
                tint: PinPillTheme.iconPearl
            )
            hit.addSubview(iconTile)
            let lbl = NSTextField(labelWithString: title)
            lbl.font = NSFont.systemFont(ofSize: 12.4, weight: .medium)
            lbl.textColor = ink
            lbl.frame = NSRect(x: 56, y: 15, width: 92, height: 18)
            hit.addSubview(lbl)
            let sub = NSTextField(labelWithString: subtitle)
            sub.font = NSFont.systemFont(ofSize: 9.8, weight: .regular)
            sub.textColor = mutedInk
            sub.frame = NSRect(x: 152, y: 17, width: navW - 27 - 12 - 152, height: 15)
            hit.addSubview(sub)
            let chev = NSImageView(frame: NSRect(x: navW - 27, y: 17, width: 14, height: 14))
            chev.image = sfIcon("chevron.right", size: IconMetrics.compact, tint: PinPillTheme.iconPearl, relief: true)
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
            card.addSubview(hit)
        }

        addNavRow(to: navCard, symbol: "tray", title: "暂存箱", subtitle: "本次任务 · 打包后清空", y: rowPitch * 2, action: #selector(showInboxSheet))
        let navDiv1 = NSView(frame: NSRect(x: 56, y: rowPitch * 2 - 0.5, width: navW - 70, height: 1))
        navDiv1.wantsLayer = true
        navDiv1.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        navCard.addSubview(navDiv1)
        addNavRow(to: navCard, symbol: "bookmark", title: "收藏夹", subtitle: "长期保存的切片", y: rowPitch, action: #selector(showFavorites))
        let navDiv2 = NSView(frame: NSRect(x: 56, y: rowPitch - 0.5, width: navW - 70, height: 1))
        navDiv2.wantsLayer = true
        navDiv2.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        navCard.addSubview(navDiv2)
        addNavRow(to: navCard, symbol: "slider.horizontal.3", title: "自定义 Dock", subtitle: "添加、移除与排序", y: 0, action: #selector(showDockManager))
        settingsView.addSubview(navCard)

        let footerDiv = NSView(frame: NSRect(x: 18, y: 70, width: w - 36, height: 1))
        footerDiv.wantsLayer = true
        footerDiv.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.06).cgColor
        settingsView.addSubview(footerDiv)

        let quitBtn = NSButton(title: "  退出", target: self, action: #selector(tapQuit))
        quitBtn.image = sfIcon("power", size: IconMetrics.compact, tint: danger, relief: true)
        quitBtn.imagePosition = .imageLeft
        quitBtn.imageHugsTitle = true
        quitBtn.alignment = .center
        quitBtn.setAccessibilityLabel("退出")
        quitBtn.isBordered = false
        quitBtn.focusRingType = .exterior
        quitBtn.wantsLayer = true
        quitBtn.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        quitBtn.contentTintColor = danger
        quitBtn.layer?.cornerRadius = 7
        quitBtn.layer?.backgroundColor = dangerSurface.cgColor
        quitBtn.layer?.borderWidth = 1
        quitBtn.layer?.borderColor = dangerBorder.cgColor
        quitBtn.frame = NSRect(x: 18, y: 18, width: w - 36, height: 40)
        settingsView.addSubview(quitBtn)
        root.addSubview(settingsView)

        // ==================== 4. +/- DOCK MANAGER VIEW ====================
        dockManagerView.frame = NSRect(x: 0, y: 0, width: w, height: managerH)
        dockManagerView.isHidden = true

        dockManagerView.addSubview(makeBackButton(tooltip: "返回设置", y: managerH - 44, action: #selector(goBack)))
        let dmTitle = NSTextField(labelWithString: "自定义 Dock 工具")
        dmTitle.font = NSFont.systemFont(ofSize: 14.5, weight: .semibold)
        dmTitle.textColor = ink
        dmTitle.frame = NSRect(x: 56, y: managerH - 44, width: 230, height: 20)
        dockManagerView.addSubview(dmTitle)

        dockListStack.frame = NSRect(x: 18, y: 16, width: w - 36, height: managerH - 68)
        dockManagerView.addSubview(dockListStack)
        root.addSubview(dockManagerView)

        // ==================== 5. ALL RECENT SAVED VIEW ====================
        let ah = allRecentH
        allRecentView.frame = NSRect(x: 0, y: 0, width: w, height: ah)
        allRecentView.isHidden = true

        let allRecentBack = makeBackButton(tooltip: "返回", y: ah - 44, action: #selector(goBack))
        allRecentView.addSubview(allRecentBack)
        let allTitle = NSTextField(labelWithString: "最近截图")
        allTitle.font = NSFont.systemFont(ofSize: 14.5, weight: .semibold)
        allTitle.textColor = ink
        allTitle.frame = NSRect(x: 56, y: ah - 44, width: 220, height: 20)
        allRecentView.addSubview(allTitle)
        let clearRecentBtn = makeIconBtn(
            "trash",
            tooltip: "清空最近截图",
            x: w - 46,
            y: ah - 44,
            size: 28,
            symbolSize: 14,
            tint: danger,
            action: #selector(tapClearRecent)
        )
        allRecentView.addSubview(clearRecentBtn)
        allRecentBack.autoresizingMask = [.minYMargin]
        allTitle.autoresizingMask = [.minYMargin]
        clearRecentBtn.autoresizingMask = [.minYMargin]

        allRecentCard.frame = NSRect(x: 18, y: 18, width: w - 36, height: ah - 80)
        allRecentCard.wantsLayer = true
        allRecentCard.layer?.cornerRadius = 8
        allRecentCard.layer?.masksToBounds = true
        allRecentCard.layer?.backgroundColor = groupBG.cgColor
        allRecentCard.layer?.borderWidth = 1
        allRecentCard.layer?.borderColor = NSColor.white.withAlphaComponent(0.055).cgColor
        allRecentView.addSubview(allRecentCard)

        allRecentScroll.frame = allRecentCard.bounds
        allRecentScroll.autoresizingMask = [.width, .height]
        allRecentScroll.drawsBackground = false
        allRecentScroll.borderType = .noBorder
        allRecentScroll.hasVerticalScroller = false
        allRecentScroll.contentView.drawsBackground = false
        allRecentScroll.documentView = allRecentDoc
        allRecentCard.addSubview(allRecentScroll)

        allRecentEmptyLabel.font = NSFont.systemFont(ofSize: 12.4, weight: .medium)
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

        // ==================== 6. FAVORITES NINE-GRID ====================
        let fh = favoritesH
        favoritesView.frame = NSRect(x: 0, y: 0, width: w, height: fh)
        favoritesView.isHidden = true
        let favoritesBack = makeBackButton(tooltip: "返回", y: fh - 44, action: #selector(goBack))
        favoritesView.addSubview(favoritesBack)
        let favHead = NSTextField(labelWithString: "收藏夹")
        favHead.font = NSFont.systemFont(ofSize: 14.5, weight: .semibold)
        favHead.textColor = ink
        favHead.frame = NSRect(x: 56, y: fh - 44, width: 160, height: 20)
        favoritesView.addSubview(favHead)
        favoritesBack.autoresizingMask = [.minYMargin]
        favHead.autoresizingMask = [.minYMargin]

        favoritesGrid.frame = NSRect(x: 18, y: 18, width: w - 36, height: fh - 82)
        favoritesGrid.wantsLayer = true
        favoritesGrid.layer?.masksToBounds = false
        favoritesGrid.layer?.backgroundColor = NSColor.clear.cgColor
        favoritesGrid.layer?.borderWidth = 0
        favoritesView.addSubview(favoritesGrid)

        favoritesEmptyLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        favoritesEmptyLabel.textColor = subtleInk
        favoritesEmptyLabel.alignment = .center
        favoritesEmptyLabel.frame = NSRect(x: 0, y: 160, width: w - 36, height: 20)
        favoritesGrid.addSubview(favoritesEmptyLabel)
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

        self.view = root
        self.preferredContentSize = NSSize(width: w, height: h)
        refresh()
    }

    private func makeSectionHeader(left: String, right: String, y: CGFloat, width: CGFloat) -> NSView {
        let hv = NSView(frame: NSRect(x: 0, y: y, width: width, height: 18))
        let lLbl = NSTextField(labelWithString: left)
        lLbl.font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        lLbl.textColor = mutedInk
        lLbl.frame = NSRect(x: 2, y: 1, width: width - 36, height: 15)
        hv.addSubview(lLbl)

        let rLbl = NSTextField(labelWithString: right)
        rLbl.font = NSFont.monospacedDigitSystemFont(ofSize: 10.8, weight: .semibold)
        rLbl.alignment = .right
        rLbl.textColor = subtleInk
        rLbl.frame = NSRect(x: width - 34, y: 1, width: 32, height: 15)
        hv.addSubview(rLbl)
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
        let row = PanelHoverRow(frame: NSRect(x: 0, y: y, width: width, height: rowPitch - 4))
        row.wantsLayer = true
        row.layer?.cornerRadius = 8
        row.baseColor = isOn ? groupBG : listBG
        row.layer?.backgroundColor = row.baseColor.cgColor
        row.layer?.borderWidth = 1
        row.layer?.borderColor = NSColor.white.withAlphaComponent(isOn ? 0.068 : 0.045).cgColor

        let iconWrap = NSView(frame: NSRect(x: 7, y: 9, width: 26, height: 26))
        iconWrap.alphaValue = 1.0

        let iv = NSImageView(frame: NSRect(x: 1, y: 1, width: 24, height: 24))
        iv.image = loadOrbIcon(for: act)
        iv.imageScaling = .scaleProportionallyUpOrDown
        iconWrap.addSubview(iv)
        row.addSubview(iconWrap)

        let lbl = NSTextField(labelWithString: act.shortName)
        lbl.font = NSFont.systemFont(ofSize: 12.2, weight: isOn ? .medium : .regular)
        lbl.textColor = isOn ? ink : mutedInk
        lbl.frame = NSRect(x: 42, y: 13.5, width: width - 84, height: 17)
        row.addSubview(lbl)

        let symName = isOn ? "minus" : "plus"
        let btn = NSButton(
            image: sfIcon(symName, size: IconMetrics.compact, tint: PinPillTheme.iconPearl, relief: true),
            target: self,
            action: #selector(tapToggleDockItem(_:))
        )
        btn.tag = UserMemory.defaultDockOrder.firstIndex(of: act) ?? idx
        btn.isBordered = false
        btn.imagePosition = .imageOnly
        btn.wantsLayer = true
        btn.layer?.cornerRadius = 6
        btn.layer?.backgroundColor = NSColor.clear.cgColor
        btn.toolTip = isOn ? "从 Dock 移除" : "加入 Dock"
        btn.frame = NSRect(x: width - 34, y: 10, width: 24, height: 24)
        row.addSubview(btn)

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

        dockListStack.addSubview(makeSectionHeader(left: "已加入 Dock（点 － 移除）", right: "\(inItems.count)", y: y, width: w))
        y += 24
        for (idx, act) in inItems {
            dockListStack.addSubview(makeDockCardRow(act: act, idx: idx, isOn: true, y: y, width: w))
            y += rowPitch
        }

        if !outItems.isEmpty {
            y += 12
            dockListStack.addSubview(makeSectionHeader(left: "可添加工具（点 ＋ 加入）", right: "\(outItems.count)", y: y, width: w))
            y += 24
            for (idx, act) in outItems {
                dockListStack.addSubview(makeDockCardRow(act: act, idx: idx, isOn: false, y: y, width: w))
                y += rowPitch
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
        stopPolling()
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

        let thumbW: CGFloat = 34
        let thumbH: CGFloat = 28
        let thumb = NSImageView(frame: NSRect(
            x: 10,
            y: (rowHeight - thumbH) / 2,
            width: thumbW,
            height: thumbH
        ))
        thumb.wantsLayer = true
        thumb.layer?.cornerRadius = 7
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
            thumb.image = sfIcon("doc.text", size: 13, tint: NSColor(srgbRed: 0.76, green: 0.78, blue: 0.82, alpha: 1.0))
            thumb.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.045).cgColor
            thumb.layer?.borderColor = NSColor.white.withAlphaComponent(0.07).cgColor
            thumb.setAccessibilityLabel("文字缩略图")
        }
        row.addSubview(thumb)

        let destinationRaw = bundle.destination ?? (bundle.copiedToClipboard ? RouteAction.clipboard.rawValue : nil)
        let destination = destinationRaw.flatMap(RouteAction.init(rawValue:))
        let copyW: CGFloat = 20
        let metaText = recentMeta(for: bundle)
        let metaFont = NSFont.monospacedDigitSystemFont(ofSize: 10.8, weight: .semibold)
        let timeW = max(
            76,
            ceil((metaText as NSString).size(withAttributes: [.font: metaFont]).width) + 4
        )
        let titleX: CGFloat = 52
        let copyX = width - copyW - 4
        let timeX = copyX - 4 - timeW
        let routeW: CGFloat = destination == nil ? 0 : 57
        let routeX = timeX - 8 - routeW
        let textWidth = max(1, routeX - 6 - titleX)
        let displayTitle = recentDisplayTitle(for: bundle)
        let title = NSTextField(labelWithString: displayTitle)
        title.font = NSFont.systemFont(ofSize: 11.8, weight: .medium)
        title.textColor = ink.withAlphaComponent(0.94)
        title.lineBreakMode = .byTruncatingTail
        title.maximumNumberOfLines = 1
        title.cell?.wraps = false
        title.cell?.isScrollable = false
        title.cell?.truncatesLastVisibleLine = true
        title.frame = NSRect(x: titleX, y: (rowHeight - 16) / 2, width: textWidth, height: 16)
        row.addSubview(title)

        let meta = NSTextField(labelWithString: metaText)
        meta.font = metaFont
        meta.textColor = ink.withAlphaComponent(0.76)
        meta.alignment = .right
        meta.frame = NSRect(x: timeX, y: (rowHeight - 16) / 2, width: timeW, height: 16)
        row.addSubview(meta)

        let sourceIcon = NSImageView(frame: NSRect(x: routeX, y: (rowHeight - 20) / 2, width: 20, height: 20))
        sourceIcon.image = AppRegistry.sourceIcon(bundleId: bundle.source.bundleId, app: bundle.source.app)
        sourceIcon.imageScaling = .scaleProportionallyUpOrDown
        sourceIcon.imageAlignment = .alignCenter
        sourceIcon.toolTip = bundle.source.app
        sourceIcon.setAccessibilityElement(true)
        sourceIcon.setAccessibilityRole(.image)
        sourceIcon.setAccessibilityLabel("来源 \(bundle.source.app)")
        row.addSubview(sourceIcon)

        if let destination {
            let arrow = NSImageView(frame: NSRect(x: routeX + 24, y: (rowHeight - 9) / 2, width: 9, height: 9))
            arrow.image = sfIcon("chevron.right", size: IconMetrics.micro, tint: subtleInk, relief: true)
            arrow.imageAlignment = .alignCenter
            arrow.setAccessibilityElement(true)
            arrow.setAccessibilityRole(.image)
            arrow.setAccessibilityLabel("发往")
            row.addSubview(arrow)

            let destinationIcon = NSImageView(frame: NSRect(x: routeX + 37, y: (rowHeight - 20) / 2, width: 20, height: 20))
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
            image: sfIcon("square.on.square", size: IconMetrics.compact, tint: PinPillTheme.iconPearl, relief: true),
            tooltip: "复制 \(displayTitle)"
        ) { [weak self] in
            self?.onCopyRecent?(bundle)
        }
        copyButton.configureHover(
            normalImage: sfIcon("square.on.square", size: IconMetrics.compact, tint: PinPillTheme.iconPearl, relief: true),
            hoverImage: sfIcon("square.on.square", size: IconMetrics.compact, tint: amberBright, relief: true),
            normalBackground: NSColor.clear,
            hoverBackground: NSColor.clear
        )
        copyButton.frame = NSRect(x: copyX, y: (rowHeight - copyW) / 2, width: copyW, height: copyW)
        row.addSubview(copyButton)

        if showDivider {
            let divider = NSView(frame: NSRect(x: titleX, y: rowHeight - 1, width: width - titleX - 10, height: 1))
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
        let cardWidth = panelW - 36
        let viewHeight = mainView.bounds.height

        guard !items.isEmpty else {
            let emptyH: CGFloat = 72
            recentCard.frame = NSRect(
                x: 18,
                y: viewHeight - 132 - emptyH,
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
            x: 18,
            y: viewHeight - 132 - cardH,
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
        let width = max(1, allRecentCard.bounds.width - 10)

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
        let loadResult = InboxStore.loadWithStatus()
        let items = loadResult.items
        let cardWidth = panelW - 36
        if items.isEmpty {
            let emptyH: CGFloat = 80
            inboxGrid.frame = NSRect(
                x: 18,
                y: inboxView.bounds.height - 62 - emptyH,
                width: cardWidth,
                height: emptyH
            )
            inboxGrid.layer?.backgroundColor = NSColor.clear.cgColor
            inboxGrid.layer?.borderWidth = 0
            inboxEmptyLabel.isHidden = false
            inboxEmptyLabel.stringValue = loadResult.warning ?? "暂存箱是空的"
            if loadResult.warning != nil {
                inboxEmptyLabel.frame = NSRect(x: 8, y: 10, width: cardWidth - 16, height: 17)
                inboxRecovery.frame = NSRect(x: 0, y: 42, width: cardWidth, height: 28)
                configureRecovery(
                    inboxRecovery,
                    folderTitle: "打开暂存箱目录",
                    folderAction: #selector(tapOpenInboxFolder)
                )
                inboxGrid.addSubview(inboxRecovery)
                inboxRecovery.isHidden = false
            } else {
                inboxEmptyLabel.frame = NSRect(x: 0, y: (emptyH - 20) / 2, width: cardWidth, height: 20)
            }
            inboxGrid.addSubview(inboxEmptyLabel)
            inboxPackBtn.isHidden = true
            clearInboxBtn.isHidden = true
            inboxPackBtn.isEnabled = false
            clearInboxBtn.isEnabled = false
            return
        }
        inboxPackBtn.isHidden = false
        clearInboxBtn.isHidden = false
        inboxEmptyLabel.stringValue = "暂存箱是空的"
        inboxPackBtn.isEnabled = true
        clearInboxBtn.isEnabled = true
        let gridWidth = CGFloat(GridMetrics.columns) * GridMetrics.cellWidth
            + CGFloat(GridMetrics.columns - 1) * GridMetrics.gap
        let actionX = 18 + (cardWidth - gridWidth) / 2
        clearInboxBtn.frame = NSRect(
            x: actionX,
            y: 18,
            width: GridMetrics.cellWidth,
            height: 40
        )
        inboxPackBtn.frame = NSRect(
            x: actionX + GridMetrics.cellWidth + GridMetrics.gap,
            y: 18,
            width: gridWidth - GridMetrics.cellWidth - GridMetrics.gap,
            height: 40
        )
        inboxGrid.layer?.backgroundColor = NSColor.clear.cgColor
        inboxGrid.layer?.borderWidth = 0
        let displayed = min(items.count, 8) + (items.count > 8 ? 1 : 0)
        let gridH = gridHeight(forDisplayed: displayed)
        inboxGrid.frame = NSRect(
            x: 18,
            y: inboxView.bounds.height - 62 - gridH,
            width: cardWidth,
            height: gridH
        )
        for (index, item) in items.prefix(8).enumerated() {
            let img = makeGridThumbnail(
                imagePath: item.extraction.imagePath ?? item.extraction.thumbnailPath,
                fallbackSymbol: "doc.text",
                tooltip: smartTitle(for: item),
                frame: gridCellFrame(at: index, in: cardWidth)
            )
            inboxGrid.addSubview(img)
        }
        if items.count > 8 {
            let index = 8
            let more = ClosureButton(
                image: sfIcon("ellipsis", size: IconMetrics.gridMore, tint: amber, relief: true),
                tooltip: "还有 \(items.count - 8) 条，查看全部"
            ) { [weak self] in
                self?.showAllInbox()
            }
            more.frame = gridCellFrame(at: index, in: cardWidth)
            more.layer?.cornerRadius = 7
            more.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.04).cgColor
            more.layer?.borderWidth = 1
            more.layer?.borderColor = NSColor.white.withAlphaComponent(0.065).cgColor
            inboxGrid.addSubview(more)
        }
    }

    private func rebuildAllInboxList() {
        allInboxDoc.subviews.forEach { $0.removeFromSuperview() }
        let loadResult = InboxStore.loadWithStatus()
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
        let cardWidth = panelW - 36
        if items.isEmpty {
            let emptyH: CGFloat = 80
            favoritesGrid.frame = NSRect(
                x: 18,
                y: favoritesView.bounds.height - 62 - emptyH,
                width: cardWidth,
                height: emptyH
            )
            favoritesGrid.layer?.backgroundColor = NSColor.clear.cgColor
            favoritesGrid.layer?.borderWidth = 0
            favoritesEmptyLabel.isHidden = false
            favoritesEmptyLabel.frame = NSRect(x: 0, y: (emptyH - 20) / 2, width: cardWidth, height: 20)
            favoritesGrid.addSubview(favoritesEmptyLabel)
            return
        }
        favoritesEmptyLabel.isHidden = true
        favoritesGrid.layer?.backgroundColor = NSColor.clear.cgColor
        favoritesGrid.layer?.borderWidth = 0
        let shown = items.prefix(8)
        let displayed = shown.count + (items.count > 8 ? 1 : 0)
        let gridH = gridHeight(forDisplayed: displayed)
        favoritesGrid.frame = NSRect(
            x: 18,
            y: favoritesView.bounds.height - 62 - gridH,
            width: cardWidth,
            height: gridH
        )
        for (index, item) in shown.enumerated() {
            let img = makeGridThumbnail(
                imagePath: item.imagePath,
                fallbackSymbol: "doc.text",
                tooltip: item.title,
                frame: gridCellFrame(at: index, in: cardWidth)
            )
            favoritesGrid.addSubview(img)
        }
        if items.count > 8 {
            let index = 8
            let more = ClosureButton(
                image: sfIcon("ellipsis", size: IconMetrics.gridMore, tint: amber, relief: true),
                tooltip: "打开收藏夹文件夹"
            ) { [weak self] in
                self?.onAction?("openSaved")
            }
            more.frame = gridCellFrame(at: index, in: cardWidth)
            more.layer?.cornerRadius = 7
            more.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.04).cgColor
            more.layer?.borderWidth = 1
            more.layer?.borderColor = NSColor.white.withAlphaComponent(0.065).cgColor
            favoritesGrid.addSubview(more)
        }
    }

    private func refreshPermissionsOnly() {
        let scOK = CGPreflightScreenCaptureAccess()
        let axOK = AutoSend.hasAccessibility()
        gearDot.isHidden = (scOK && axOK)

        scIcon.image = sfIcon("video.fill", size: IconMetrics.panel, tint: PinPillTheme.iconPearl, relief: true)
        scIcon.setAccessibilityElement(false)
        scSwitch.isGranted = scOK

        let axSym = NSImage(systemSymbolName: "accessibility", accessibilityDescription: nil) != nil ? "accessibility" : "figure.stand"
        axIcon.image = sfIcon(axSym, size: IconMetrics.panel, tint: PinPillTheme.iconPearl, relief: true)
        axIcon.setAccessibilityElement(false)
        axSwitch.isGranted = axOK

        autoSendIcon.image = sfIcon(
            "paperplane.fill",
            size: IconMetrics.panel,
            tint: PinPillTheme.iconPearl,
            relief: true
        )
        autoSendIcon.setAccessibilityElement(false)
        let autoSendActions: [RouteAction] = [.antigravity, .codex, .claude]
        let autoSendApproved = autoSendActions.allSatisfy {
            AutoSendPolicy.isUserApproved(for: $0.rawValue)
        }
        autoSendSwitch.state = autoSendApproved ? .on : .off
    }

    func refresh() {
        refreshPermissionsOnly()

        let ic = InboxStore.load().count
        let badgeText = "\(ic)"
        inboxBadge.countText = badgeText
        inboxBadge.setAccessibilityLabel("\(ic) 条暂存")
        inboxBadge.isHidden = (ic == 0)
        if let button = inboxIconButton {
            let badgeWidth: CGFloat = badgeText.count > 1 ? max(20, CGFloat(12 + badgeText.count * 5)) : 14
            let badgeHeight: CGFloat = 14
            inboxBadge.frame = NSRect(
                x: button.frame.maxX - badgeWidth,
                y: button.frame.maxY - 14,
                width: badgeWidth,
                height: badgeHeight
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
        let approved = autoSendSwitch.state == .on
        for action in [RouteAction.antigravity, .codex, .claude] {
            AutoSendPolicy.setUserApproved(approved, for: action.rawValue)
        }
    }

    @objc private func tapClearRecent() {
        let alert = NSAlert()
        alert.messageText = "清空最近截图？"
        alert.informativeText = "会删除最近截图缓存及缩略图，暂存箱和收藏夹不受影响。"
        alert.addButton(withTitle: "清空")
        alert.addButton(withTitle: "取消")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn {
            onAction?("clearCache")
        }
    }

    @objc private func tapCapture() { onAction?("capture") }
    @objc private func tapOpenCacheFolder() { onAction?("openCache") }
    @objc private func tapOpenInboxFolder() { onAction?("openInbox") }
    @objc private func tapOpenLog() { onAction?("openLog") }
    @objc private func tapOpenInbox() { onAction?("openInbox") }
    @objc private func tapExportInbox() { onAction?("exportInbox") }
    @objc private func tapCopyMD() { onAction?("copyMD") }
    @objc private func tapClearInbox() {
        let count = InboxStore.load().count
        let alert = NSAlert()
        alert.messageText = "清空暂存箱？"
        alert.informativeText = "会删除暂存箱中的 \(count) 条素材，不影响最近截图和收藏夹。"
        alert.addButton(withTitle: "清空")
        alert.addButton(withTitle: "取消")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn {
            onAction?("clearInbox")
            refresh()
            showOnly(inboxView)
        }
    }
    @objc private func tapOpenSaved() { onAction?("openSaved") }
    @objc private func tapQuit() { onAction?("quit") }
}
