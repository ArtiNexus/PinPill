import Cocoa
import CoreGraphics
import ScreenCaptureKit
import UniformTypeIdentifiers

// MARK: - Refined 26px Graphite Bead (32px hit target, spring damped)

final class DockOrbButton: NSView {
    let action: RouteAction
    let iconImage: NSImage
    let isAppIcon: Bool
    let badgeCount: Int
    var isSelected: Bool {
        didSet { needsDisplay = true }
    }
    var isKeyboardHighlighted = false {
        didSet { needsDisplay = true }
    }
    private var currentScale: CGFloat = 1.0
    private var targetScale: CGFloat = 1.0
    private var velocity: CGFloat = 0.0
    private var onTap: (RouteAction) -> Void

    init(action: RouteAction, iconImage: NSImage, isAppIcon: Bool = true, badgeCount: Int = 0, isSelected: Bool = false, onTap: @escaping (RouteAction) -> Void) {
        self.action = action
        self.iconImage = iconImage
        self.isAppIcon = isAppIcon
        self.badgeCount = badgeCount
        self.isSelected = isSelected
        self.onTap = onTap
        super.init(frame: NSRect(x: 0, y: 0, width: 32, height: 32))
        wantsLayer = true
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(action.shortName)
        setAccessibilityHelp(action.intentTag)
    }

    required init?(coder: NSCoder) { fatalError() }
    func setTargetScale(_ s: CGFloat) {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            currentScale = s
            targetScale = s
            velocity = 0
            applyTransform()
        } else {
            targetScale = s
        }
    }

    /// Real spring-damped motion for buttery macOS Dock feel
    func stepAnimation() -> Bool {
        let force = (targetScale - currentScale) * 0.28
        velocity = (velocity + force) * 0.62
        currentScale += velocity
        if abs(targetScale - currentScale) < 0.002 && abs(velocity) < 0.002 {
            if currentScale != targetScale {
                currentScale = targetScale
                velocity = 0
                applyTransform()
            }
            return false
        }
        applyTransform()
        return true
    }

    private func applyTransform() {
        let w = bounds.width, h = bounds.height
        let lift = (currentScale - 1.0) * 10.0
        var t = CATransform3DIdentity
        t = CATransform3DTranslate(t, w / 2, h / 2 + lift, 0)
        t = CATransform3DScale(t, currentScale, currentScale, 1)
        t = CATransform3DTranslate(t, -w / 2, -h / 2, 0)
        layer?.transform = t
        layer?.zPosition = currentScale * 10
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let orbRect = bounds.insetBy(dx: 3, dy: 3)

        // 1. Tight contact shadow. The bead should sit on the shell, not float above it.
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1), blur: 2.5,
                      color: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.36).cgColor)
        ctx.setFillColor(NSColor(srgbRed: 0.13, green: 0.15, blue: 0.18, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: orbRect)
        ctx.restoreGState()

        // 2. Shared refined-graphite base. Every entry uses the same bead; brand
        //    marks keep their own colours and system actions stay pearl white.
        ctx.saveGState()
        ctx.addPath(CGPath(ellipseIn: orbRect, transform: nil))
        ctx.clip()

        if let beadGradient = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
            colors: [
                NSColor(srgbRed: 0.204, green: 0.227, blue: 0.267, alpha: 1.0).cgColor,
                NSColor(srgbRed: 0.169, green: 0.188, blue: 0.227, alpha: 1.0).cgColor,
                NSColor(srgbRed: 0.141, green: 0.161, blue: 0.200, alpha: 1.0).cgColor
            ] as CFArray,
            locations: [0.0, 0.48, 1.0]
        ) {
            ctx.drawLinearGradient(
                beadGradient,
                start: CGPoint(x: orbRect.midX, y: orbRect.maxY),
                end: CGPoint(x: orbRect.midX, y: orbRect.minY),
                options: []
            )
        }

        // Installed apps only expose their rounded-square icon through
        // NSWorkspace. Scale that artwork past the circular viewport and let the
        // bead clip it, so there is never a second squircle inside the bead.
        let iconRect = isAppIcon
            ? orbRect.insetBy(dx: -3.5, dy: -3.5)
            : orbRect.insetBy(dx: 2.5, dy: 2.5)
        iconImage.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1.0)

        // 3. Directional light only on the rim, so it reads as a tactile bead
        //    rather than a glossy toy or a bright grey button.
        let topEdge = CGRect(x: orbRect.minX + 2.5, y: orbRect.maxY - 3.5,
                             width: orbRect.width - 5, height: 3.5)
        if let topGradient = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
            colors: [
                NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.14).cgColor,
                NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0).cgColor
            ] as CFArray,
            locations: [0, 1]
        ) {
            ctx.saveGState()
            ctx.clip(to: topEdge)
            ctx.drawLinearGradient(
                topGradient,
                start: CGPoint(x: topEdge.midX, y: topEdge.maxY),
                end: CGPoint(x: topEdge.midX, y: topEdge.minY),
                options: []
            )
            ctx.restoreGState()
        }

        let bottomEdge = CGRect(x: orbRect.minX + 2.5, y: orbRect.minY,
                                width: orbRect.width - 5, height: 3.5)
        if let bottomGradient = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
            colors: [
                NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0).cgColor,
                NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.18).cgColor
            ] as CFArray,
            locations: [0, 1]
        ) {
            ctx.saveGState()
            ctx.clip(to: bottomEdge)
            ctx.drawLinearGradient(
                bottomGradient,
                start: CGPoint(x: bottomEdge.midX, y: bottomEdge.maxY),
                end: CGPoint(x: bottomEdge.midX, y: bottomEdge.minY),
                options: []
            )
            ctx.restoreGState()
        }
        ctx.restoreGState()

        // 4. Neutral 12% rim; orange is reserved for the active/selected item.
        ctx.saveGState()
        ctx.addPath(CGPath(ellipseIn: orbRect, transform: nil))
        if isSelected || isKeyboardHighlighted {
            ctx.setShadow(offset: .zero, blur: 5, color: PinPillTheme.amber.withAlphaComponent(0.52).cgColor)
            ctx.setStrokeColor(PinPillTheme.amber.cgColor)
            ctx.setLineWidth(isKeyboardHighlighted ? 1.9 : 1.7)
        } else {
            ctx.setStrokeColor(NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.12).cgColor)
            ctx.setLineWidth(1.0)
        }
        ctx.strokePath()
        ctx.restoreGState()

        // 5. WeChat-style RED circular numeric badge
        if badgeCount > 0 {
            let bRect = CGRect(
                x: orbRect.maxX - 10.5,
                y: orbRect.maxY - 10.5,
                width: 12.5,
                height: 12.5
            )
            ctx.saveGState()
            ctx.setFillColor(PinPillTheme.dangerFill.cgColor)
            ctx.fillEllipse(in: bRect)
            ctx.setStrokeColor(PinPillTheme.panel.cgColor)
            ctx.setLineWidth(1.2)
            ctx.strokeEllipse(in: bRect)
            let str = "\(min(99, badgeCount))" as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 7.2, weight: .bold),
                .foregroundColor: PinPillTheme.dangerOn
            ]
            let sz = str.size(withAttributes: attrs)
            str.draw(at: CGPoint(x: bRect.midX - sz.width / 2, y: bRect.midY - sz.height / 2), withAttributes: attrs)
            ctx.restoreGState()
        }
    }

    override func mouseDown(with event: NSEvent) { onTap(action) }

    override var acceptsFirstResponder: Bool { true }

    override func accessibilityPerformPress() -> Bool {
        onTap(action)
        return true
    }
}

// MARK: - Key-Capable Borderless Overlay Window

final class FreezeWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func cancelOperation(_ sender: Any?) {
        (contentView as? FreezeOverlayView)?.handleEscape()
    }
}

// MARK: - Frozen Screen Overlay (Shutter + Amber Crosshair + In-Place Morphing Dock)

final class FreezeOverlayView: NSView, NSTextFieldDelegate {
    let frozenImage: CGImage
    let onCommit: (CGRect, RouteAction, String?) -> Void
    let onCancel: () -> Void

    private var startPoint: CGPoint?
    private var lastMouseUpPoint: CGPoint = .zero
    private var selectionRect: CGRect = .zero
    private var isDragging = false
    private var isLocked = false
    private var keyboardSelectionActive = false
    private var selectionDimProgress: CGFloat = 0
    private var selectionDimTimer: Timer?
    private var selectionDimStartTime: CFTimeInterval = 0
    private var selectionDimFromProgress: CGFloat = 0
    private let selectionDimDuration: CFTimeInterval = 0.14
    private var keyboardOrbIndex = 0

    // Dock container that MORPHS IN PLACE into the AI input bar (zero second jump!)
    private let dockShell = NSVisualEffectView()
    private let dockBackdrop = NSView()
    private let orbRow = NSView()
    private var orbButtons: [DockOrbButton] = []
    private let semanticCard = NSView()
    private let semanticTitle = NSTextField(labelWithString: "")
    private let semanticSub = NSTextField(labelWithString: "")

    // Inline composer widgets inside the SAME dockShell
    private let composerRow = NSView()
    private let composerIconView = NSImageView()
    private let composerField = NSTextField()
    private let composerSendBtn = NSButton()
    private var pendingAIAction: RouteAction?

    private var animTimer: Timer?
    private var trackingArea: NSTrackingArea?

    private let orbSize: CGFloat = 32
    private let orbGap: CGFloat = 3
    private let orbInset: CGFloat = 6
    private let dockHeight: CGFloat = 38
    private var normalDockFrame: NSRect = .zero

    init(frame: NSRect, frozenImage: CGImage,
         onCommit: @escaping (CGRect, RouteAction, String?) -> Void,
         onCancel: @escaping () -> Void) {
        self.frozenImage = frozenImage
        self.onCommit = onCommit
        self.onCancel = onCancel
        super.init(frame: frame)
        setAccessibilityRole(.group)
        setAccessibilityLabel("PinPill 冻结屏幕划选")
        setAccessibilityHelp("拖动鼠标或用方向键建立选区；确认后用方向键切换目标，回车执行，Esc 取消")
        setupDockAndMorphComposer()
    }

    required init?(coder: NSCoder) { fatalError() }
    deinit {
        selectionDimTimer?.invalidate()
        animTimer?.invalidate()
    }
    override var acceptsFirstResponder: Bool { true }
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: PinPillCursor.brandPointer)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let ta = trackingArea { removeTrackingArea(ta) }
        let ta = NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(ta)
        trackingArea = ta
    }

    private func startSelectionDimAnimation() {
        if selectionDimProgress >= 0.999 {
            selectionDimProgress = 1
            needsDisplay = true
            return
        }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            stopSelectionDimAnimation()
            selectionDimProgress = 1
            needsDisplay = true
            return
        }
        guard selectionDimTimer == nil else { return }
        selectionDimFromProgress = selectionDimProgress
        selectionDimStartTime = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let elapsed = CACurrentMediaTime() - self.selectionDimStartTime
            let t = min(1, max(0, elapsed / self.selectionDimDuration))
            let eased = 1 - pow(1 - t, 3)
            self.selectionDimProgress = self.selectionDimFromProgress
                + (1 - self.selectionDimFromProgress) * CGFloat(eased)
            if t >= 1 {
                self.selectionDimProgress = 1
                self.stopSelectionDimAnimation()
            }
            self.needsDisplay = true
        }
        selectionDimTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopSelectionDimAnimation() {
        selectionDimTimer?.invalidate()
        selectionDimTimer = nil
    }

    private func loadDockIcon(for action: RouteAction, fallbackSymbol: String) -> NSImage {
        let image = AppRegistry.icon(for: action, fallbackSymbol: fallbackSymbol)
        if image.isTemplate {
            return makeSymbolIcon(fallbackSymbol, tint: PinPillTheme.iconPearl)
        }
        return image
    }

    private func makeSymbolIcon(_ name: String, tint: NSColor) -> NSImage {
        let img = NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage()
        let cfg = NSImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(hierarchicalColor: tint))
        return img.withSymbolConfiguration(cfg) ?? img
    }

    private func setupDockAndMorphComposer() {
        // Shared 38pt shell for the 26pt visual beads and compact composer.
        dockShell.appearance = NSAppearance(named: .darkAqua)
        dockShell.material = .hudWindow
        dockShell.blendingMode = .withinWindow
        dockShell.state = .active
        dockShell.wantsLayer = true
        dockShell.layer?.cornerRadius = 19
        dockShell.layer?.backgroundColor = NSColor(srgbRed: 0.039, green: 0.047, blue: 0.059, alpha: 0.90).cgColor
        dockShell.layer?.borderWidth = 1
        dockShell.layer?.borderColor = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.14).cgColor
        dockShell.layer?.shadowColor = NSColor.black.cgColor
        dockShell.layer?.shadowOpacity = 0.38
        dockShell.layer?.shadowRadius = 13
        dockShell.layer?.shadowOffset = CGSize(width: 0, height: -5)
        dockShell.isHidden = true

        // NSVisualEffectView's HUD material is deliberately airy. A restrained
        // smoke layer keeps the refined graphite beads legible on every frozen
        // backdrop without losing the blur beneath it.
        dockBackdrop.wantsLayer = true
        dockBackdrop.layer?.backgroundColor = NSColor(
            srgbRed: 0.039, green: 0.047, blue: 0.059, alpha: 0.78
        ).cgColor
        dockBackdrop.layer?.cornerRadius = 19
        dockBackdrop.layer?.masksToBounds = true
        dockBackdrop.layer?.borderWidth = 0.75
        dockBackdrop.layer?.borderColor = NSColor(
            srgbRed: 1, green: 1, blue: 1, alpha: 0.075
        ).cgColor
        dockBackdrop.autoresizingMask = [.width, .height]
        dockBackdrop.frame = dockShell.bounds
        dockShell.addSubview(dockBackdrop)

        // 1. Dynamically load ONLY user-enabled Dock tools from +/- Settings panel!
        let lastUsed = UserMemory.lastUsed
        let inboxCount = InboxStore.load().count
        let enabledSet = Set(UserMemory.enabledDockItems)
        let allDefs: [(RouteAction, NSImage, Bool, Int)] = [
            (.antigravity, loadDockIcon(for: .antigravity, fallbackSymbol: "sparkles"), true, 0),
            (.codex, loadDockIcon(for: .codex, fallbackSymbol: "bubble.left.and.text.bubble.right"), true, 0),
            (.claude, loadDockIcon(for: .claude, fallbackSymbol: "brain"), true, 0),
            (.chrome, loadDockIcon(for: .chrome, fallbackSymbol: "globe"), true, 0),
            (.obsidian, PinPillGlyph.image(.bookmark, size: 18), false, 0),
            (.inbox, PinPillGlyph.image(.tray, size: 18), false, inboxCount),
            (.clipboard, PinPillGlyph.image(.clipboard, size: 18), false, 0),
        ]
        let installedEnabled = allDefs.filter {
            enabledSet.contains($0.0) && AppRegistry.isAvailable($0.0)
        }
        let defs = installedEnabled.isEmpty
            ? allDefs.filter { $0.0 == .clipboard }
            : installedEnabled

        var x: CGFloat = orbInset
        for (act, img, isApp, badge) in defs {
            let orb = DockOrbButton(
                action: act, iconImage: img, isAppIcon: isApp,
                badgeCount: badge, isSelected: act == lastUsed,
                onTap: { [weak self] chosen in
                    guard let self = self else { return }
                    UserMemory.lastUsed = chosen
                    if chosen == .antigravity || chosen == .codex || chosen == .claude {
                        self.morphIntoComposer(for: chosen, icon: img)
                    } else {
                        self.stopAnimTimer()
                        self.onCommit(self.selectionRect, chosen, nil)
                    }
                }
            )
            orb.frame = NSRect(
                x: x,
                y: (dockHeight - orbSize) / 2,
                width: orbSize,
                height: orbSize
            )
            orbRow.addSubview(orb)
            orbButtons.append(orb)
            x += orbSize + orbGap
        }
        let dockW = max(90, x - orbGap + orbInset)
        orbRow.frame = NSRect(x: 0, y: 0, width: dockW, height: dockHeight)
        dockShell.addSubview(orbRow)

        // 2. Composer row inside the SAME dockShell (zero second jump!)
        composerRow.isHidden = true
        composerRow.frame = NSRect(x: 0, y: 0, width: 360, height: 38)

        composerIconView.wantsLayer = true
        composerIconView.layer?.cornerRadius = 11
        composerIconView.layer?.masksToBounds = true
        composerIconView.imageScaling = .scaleProportionallyUpOrDown
        composerIconView.frame = NSRect(x: 7, y: 8, width: 22, height: 22)

        composerField.isBordered = false
        composerField.drawsBackground = false
        composerField.focusRingType = .none
        composerField.font = NSFont.systemFont(ofSize: 10.8, weight: .regular)
        composerField.textColor = PinPillTheme.ink
        composerField.placeholderAttributedString = NSAttributedString(
            string: "补充问题，留空回车解读 · Esc 返回",
            attributes: [
                .foregroundColor: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.46),
                .font: NSFont.systemFont(ofSize: 10.5)
            ]
        )
        composerField.frame = NSRect(x: 36, y: 10, width: 284, height: 18)
        composerField.delegate = self

        composerSendBtn.title = ""
        composerSendBtn.isBordered = false
        composerSendBtn.wantsLayer = true
        let sendFont = NSFont.systemFont(ofSize: 11.5, weight: .bold)
        composerSendBtn.font = sendFont
        composerSendBtn.attributedTitle = NSAttributedString(
            string: "↵",
            attributes: [
                .font: sendFont,
                .foregroundColor: PinPillTheme.amberInk
            ]
        )
        composerSendBtn.layer?.cornerRadius = 12
        composerSendBtn.layer?.backgroundColor = PinPillTheme.amber.cgColor
        composerSendBtn.frame = NSRect(x: 327, y: 7, width: 26, height: 24)
        composerSendBtn.target = self
        composerSendBtn.action = #selector(submitComposer)

        composerRow.addSubview(composerIconView)
        composerRow.addSubview(composerField)
        composerRow.addSubview(composerSendBtn)
        dockShell.addSubview(composerRow)
        addSubview(dockShell)

        // 3. Semantic Hover Card ("Target · Intent")
        semanticCard.wantsLayer = true
        semanticCard.layer?.cornerRadius = 7
        semanticCard.layer?.backgroundColor = NSColor(srgbRed: 0.035, green: 0.043, blue: 0.055, alpha: 0.92).cgColor
        semanticCard.layer?.borderWidth = 1
        semanticCard.layer?.borderColor = PinPillTheme.amber.withAlphaComponent(0.42).cgColor
        semanticCard.isHidden = true

        semanticTitle.font = NSFont.systemFont(ofSize: 10.4, weight: .semibold)
        semanticTitle.textColor = PinPillTheme.ink
        semanticSub.font = NSFont.systemFont(ofSize: 9.0, weight: .medium)
        semanticSub.textColor = PinPillTheme.amber
        semanticCard.addSubview(semanticTitle)
        semanticCard.addSubview(semanticSub)
        addSubview(semanticCard)
    }

    private func positionDockAlignedToLastUsed(anchorPoint: CGPoint) {
        let lastUsed = UserMemory.lastUsed
        let dockW = orbRow.frame.width
        let dockH = dockHeight
        let targetIndex = orbButtons.firstIndex(where: { $0.action == lastUsed }) ?? 0
        keyboardOrbIndex = targetIndex
        let orbCenterInDock = orbInset + CGFloat(targetIndex) * (orbSize + orbGap) + orbSize / 2

        var dx = anchorPoint.x - orbCenterInDock
        var dy = anchorPoint.y - dockH - 12
        if dx < 14 { dx = 14 }
        if dx + dockW > bounds.width - 14 { dx = bounds.width - dockW - 14 }
        if dy < 18 { dy = min(bounds.height - dockH - 40, anchorPoint.y + 12) }

        normalDockFrame = NSRect(x: dx, y: dy, width: dockW, height: dockH)
        dockShell.frame = normalDockFrame
        dockShell.layer?.cornerRadius = 19
        orbRow.isHidden = false
        composerRow.isHidden = true
        dockShell.layer?.borderColor = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.14).cgColor
        dockShell.isHidden = false

        for (index, orb) in orbButtons.enumerated() {
            orb.isKeyboardHighlighted = index == targetIndex
            orb.isSelected = index == targetIndex
            orb.setTargetScale(1.0)
        }
        showSemanticCard(for: orbButtons[targetIndex])
        ensureAnimTimer()
    }

    private func showSemanticCard(for orb: DockOrbButton) {
        let tStr = orb.action.shortName
        let sStr = orb.action.intentTag
        semanticTitle.stringValue = tStr
        semanticSub.stringValue = sStr
        semanticSub.textColor = PinPillTheme.amber

        let tSz = (tStr as NSString).size(withAttributes: [.font: semanticTitle.font!])
        let sSz = (sStr as NSString).size(withAttributes: [.font: semanticSub.font!])
        let cw = tSz.width + sSz.width + 23
        let ch: CGFloat = 22
        semanticTitle.frame = NSRect(x: 8, y: 3.5, width: tSz.width + 2, height: 15)
        semanticSub.frame = NSRect(x: 15 + tSz.width, y: 3.5, width: sSz.width + 2, height: 15)

        let centerX = dockShell.frame.minX + orb.frame.midX
        let cy = dockShell.frame.maxY + 8
        semanticCard.frame = NSRect(x: max(12, min(bounds.width - cw - 12, centerX - cw / 2)), y: cy, width: cw, height: ch)
        semanticCard.layer?.borderColor = PinPillTheme.amber.withAlphaComponent(0.42).cgColor
        semanticCard.isHidden = false
    }

    private func updateKeyboardOrb(index: Int) {
        guard !orbButtons.isEmpty else { return }
        let normalized = (index % orbButtons.count + orbButtons.count) % orbButtons.count
        keyboardOrbIndex = normalized
        for (i, orb) in orbButtons.enumerated() {
            orb.isKeyboardHighlighted = i == normalized
            orb.isSelected = i == normalized
            orb.setTargetScale(1.0)
        }
        showSemanticCard(for: orbButtons[normalized])
        ensureAnimTimer()
    }

    private func moveKeyboardOrb(by delta: Int) {
        updateKeyboardOrb(index: keyboardOrbIndex + delta)
    }

    private func activateOrb(at index: Int) {
        guard orbButtons.indices.contains(index) else { return }
        let orb = orbButtons[index]
        let chosen = orb.action
        UserMemory.lastUsed = chosen
        if chosen == .antigravity || chosen == .codex || chosen == .claude {
            morphIntoComposer(for: chosen, icon: orb.iconImage)
        } else {
            stopAnimTimer()
            onCommit(selectionRect, chosen, nil)
        }
    }

    /// IN-PLACE MORPH: smoothly transforms the Dock shell itself into the prompt input bar!
    private func morphIntoComposer(for action: RouteAction, icon: NSImage) {
        pendingAIAction = action
        semanticCard.isHidden = true
        stopAnimTimer()
        composerIconView.image = icon
        composerField.stringValue = ""
        composerSendBtn.layer?.backgroundColor = PinPillTheme.amber.cgColor
        dockShell.layer?.borderColor = PinPillTheme.amber.withAlphaComponent(0.68).cgColor

        let cw: CGFloat = 360
        let cx = max(16, min(bounds.width - cw - 16, normalDockFrame.midX - cw / 2))
        let targetFrame = NSRect(x: cx, y: normalDockFrame.minY, width: cw, height: 38)
        dockShell.layer?.cornerRadius = 19

        orbRow.isHidden = true
        composerRow.isHidden = false
        composerRow.frame = NSRect(x: 0, y: 0, width: cw, height: 38)

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            dockShell.frame = targetFrame
            window?.makeFirstResponder(composerField)
        } else {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.20
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                dockShell.animator().frame = targetFrame
            }, completionHandler: { [weak self] in
                guard let self = self else { return }
                self.window?.makeFirstResponder(self.composerField)
            })
        }
    }

    func handleEscape() {
        if pendingAIAction != nil {
            let previousAction = pendingAIAction
            pendingAIAction = nil
            composerRow.isHidden = true
            orbRow.isHidden = false
            dockShell.layer?.borderColor = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.14).cgColor
            dockShell.layer?.cornerRadius = 19
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                dockShell.frame = normalDockFrame
                window?.makeFirstResponder(self)
            } else {
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = 0.18
                    dockShell.animator().frame = normalDockFrame
                }, completionHandler: { [weak self] in
                    self?.window?.makeFirstResponder(self)
                })
            }
            if let previousAction,
               let index = orbButtons.firstIndex(where: { $0.action == previousAction }) {
                updateKeyboardOrb(index: index)
            }
        } else {
            stopAnimTimer()
            onCancel()
        }
    }

    @objc private func submitComposer() {
        guard let act = pendingAIAction else { return }
        let note = composerField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        pendingAIAction = nil
        stopAnimTimer()
        onCommit(selectionRect, act, note.isEmpty ? nil : note)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            submitComposer()
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            handleEscape()
            return true
        }
        return false
    }

    private func ensureAnimTimer() {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
        if animTimer != nil { return }
        animTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            var stillMoving = false
            for orb in self.orbButtons { if orb.stepAnimation() { stillMoving = true } }
            if !stillMoving { self.stopAnimTimer() }
        }
    }

    private func stopAnimTimer() {
        animTimer?.invalidate()
        animTimer = nil
    }

    override func mouseMoved(with event: NSEvent) {
        guard isLocked, !dockShell.isHidden, pendingAIAction == nil else { return }
        let p = convert(event.locationInWindow, from: nil)
        let hovered = orbButtons.first { orb in
            let frame = NSRect(
                x: dockShell.frame.minX + orb.frame.minX,
                y: dockShell.frame.minY + orb.frame.minY,
                width: orb.frame.width,
                height: orb.frame.height
            ).insetBy(dx: -2, dy: -2)
            return frame.contains(p)
        }

        // Only the item directly under the pointer scales. Neighbours never
        // react, so a dense rail never behaves like the macOS Dock.
        for orb in orbButtons {
            orb.isKeyboardHighlighted = false
            orb.setTargetScale(orb === hovered ? 1.065 : 1.0)
        }
        if let hovered { showSemanticCard(for: hovered) }
        ensureAnimTimer()
    }

    private func drawShortcutLegend() {
        let items: [(String, String)] = [
            ("T", "文字"),
            ("H", "高清图"),
            ("S", "暂存"),
            ("G", "搜索"),
            ("C", "剪贴板"),
            ("↵", "确认"),
        ]
        let keyFont = NSFont.monospacedSystemFont(ofSize: 8.2, weight: .semibold)
        let labelFont = NSFont.systemFont(ofSize: 9.2, weight: .medium)
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: labelFont,
            .foregroundColor: PinPillTheme.ink.withAlphaComponent(0.88),
        ]
        let keyAttrs: [NSAttributedString.Key: Any] = [
            .font: keyFont,
            .foregroundColor: PinPillTheme.iconPearl,
        ]

        let keyGap: CGFloat = 3
        let itemGap: CGFloat = 6
        let padX: CGFloat = 8
        let keyHeight: CGFloat = 15
        let legendHeight: CGFloat = 24
        let metrics = items.map { key, label -> (CGFloat, CGFloat) in
            let keyW = max(14, ceil((key as NSString).size(withAttributes: keyAttrs).width + 6))
            let labelW = ceil((label as NSString).size(withAttributes: labelAttrs).width)
            return (keyW, labelW)
        }
        let contentWidth = metrics.reduce(CGFloat.zero) { $0 + $1.0 + keyGap + $1.1 }
            + CGFloat(items.count - 1) * itemGap
        let legendWidth = contentWidth + padX * 2
        let legendY = dockShell.frame.minY > 56
            ? bounds.minY + 15
            : bounds.maxY - legendHeight - 15
        let legendRect = CGRect(
            x: (bounds.width - legendWidth) / 2,
            y: legendY,
            width: legendWidth,
            height: legendHeight
        )
        let legendPath = NSBezierPath(
            roundedRect: legendRect,
            xRadius: 8,
            yRadius: 8
        )
        NSColor(srgbRed: 0.035, green: 0.043, blue: 0.055, alpha: 0.86).setFill()
        legendPath.fill()
        PinPillTheme.amber.withAlphaComponent(0.48).setStroke()
        legendPath.lineWidth = 1
        legendPath.stroke()

        var cursorX = legendRect.minX + padX
        for (index, item) in items.enumerated() {
            let (keyW, labelW) = metrics[index]
            let keyRect = CGRect(
                x: cursorX,
                y: legendRect.midY - keyHeight / 2,
                width: keyW,
                height: keyHeight
            )
            let keyPath = NSBezierPath(roundedRect: keyRect, xRadius: 4, yRadius: 4)
            NSColor.white.withAlphaComponent(0.055).setFill()
            keyPath.fill()
            NSColor.white.withAlphaComponent(0.16).setStroke()
            keyPath.lineWidth = 1
            keyPath.stroke()
            let keySize = (item.0 as NSString).size(withAttributes: keyAttrs)
            (item.0 as NSString).draw(
                at: CGPoint(
                    x: keyRect.midX - keySize.width / 2,
                    y: keyRect.midY - keySize.height / 2
                ),
                withAttributes: keyAttrs
            )
            let labelSize = (item.1 as NSString).size(withAttributes: labelAttrs)
            (item.1 as NSString).draw(
                at: CGPoint(
                    x: keyRect.maxX + keyGap,
                    y: legendRect.midY - labelSize.height / 2
                ),
                withAttributes: labelAttrs
            )
            cursorX += keyW + keyGap + labelW + itemGap
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        ctx.saveGState()
        ctx.draw(frozenImage, in: bounds)

        // No full-screen flash or initial darkening: the frozen frame starts at
        // 100% brightness. The outside veil fades in only once a selection begins.
        let hasSelection = selectionRect.width > 2 && selectionRect.height > 2
        let veilAlpha: CGFloat = 0.36 * selectionDimProgress
        if veilAlpha > 0.001 {
            ctx.setFillColor(
                NSColor(srgbRed: 0.02, green: 0.02, blue: 0.02, alpha: veilAlpha).cgColor
            )
            if hasSelection {
                let path = CGMutablePath()
                path.addRect(bounds)
                path.addRect(selectionRect)
                ctx.addPath(path)
                ctx.fillPath(using: .evenOdd)
            } else {
                ctx.fill(bounds)
            }
        }

        if hasSelection {

            // Selection: the same bright orange as the current PinPill logo.
            let r = selectionRect
            ctx.setStrokeColor(PinPillTheme.amber.withAlphaComponent(0.52).cgColor)
            ctx.setLineWidth(1.0)
            ctx.stroke(r.insetBy(dx: -0.5, dy: -0.5))

            let cLen: CGFloat = min(12, min(r.width, r.height) / 3)
            ctx.setStrokeColor(PinPillTheme.amber.cgColor)
            ctx.setLineWidth(2.0)
            let corners: [(CGPoint, CGPoint, CGPoint)] = [
                (CGPoint(x: r.minX, y: r.minY + cLen), CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.minX + cLen, y: r.minY)),
                (CGPoint(x: r.maxX - cLen, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.minY + cLen)),
                (CGPoint(x: r.minX, y: r.maxY - cLen), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX + cLen, y: r.maxY)),
                (CGPoint(x: r.maxX - cLen, y: r.maxY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.maxX, y: r.maxY - cLen)),
            ]
            for (a, b, c) in corners {
                ctx.move(to: a); ctx.addLine(to: b); ctx.addLine(to: c)
            }
            ctx.strokePath()

            // Live pixel dimension pill
            let scaleX = CGFloat(frozenImage.width) / max(1, bounds.width)
            let scaleY = CGFloat(frozenImage.height) / max(1, bounds.height)
            let pixelWidth = Int((r.width * scaleX).rounded())
            let pixelHeight = Int((r.height * scaleY).rounded())
            let dimStr = "\(pixelWidth) × \(pixelHeight) px" as NSString
            let dAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 9.2, weight: .semibold),
                .foregroundColor: PinPillTheme.amber
            ]
            let dSz = dimStr.size(withAttributes: dAttrs)
            let pillW = dSz.width + 12
            let pillH: CGFloat = 18
            var dy = r.maxY + 4
            if dy + pillH > bounds.height - 6 { dy = r.maxY - pillH - 4 }
            let dRect = CGRect(x: max(8, r.minX), y: dy, width: pillW, height: pillH)
            let dPath = NSBezierPath(roundedRect: dRect, xRadius: 6, yRadius: 6)
            NSColor(srgbRed: 0.05, green: 0.05, blue: 0.05, alpha: 0.82).setFill()
            dPath.fill()
            PinPillTheme.amber.withAlphaComponent(0.42).setStroke()
            dPath.lineWidth = 1
            dPath.stroke()
            dimStr.draw(
                at: CGPoint(x: dRect.minX + 6, y: dRect.midY - dSz.height / 2),
                withAttributes: dAttrs
            )
        } else {
            let hint = "已定格 · 左键划选，或按方向键框选 · Esc 取消"
            let attrs: [NSAttributedString.Key: Any] = [
                .font: PinPillNotificationStyle.font,
                .foregroundColor: PinPillNotificationStyle.textColor
            ]
            let sz = (hint as NSString).size(withAttributes: attrs)
            let badgeH = PinPillNotificationStyle.height
            let badgeW = PinPillNotificationStyle.leftInset
                + PinPillNotificationStyle.iconSize
                + PinPillNotificationStyle.iconTextGap
                + sz.width
                + PinPillNotificationStyle.rightInset
            let badgeRect = CGRect(
                x: (bounds.width - badgeW) / 2,
                y: bounds.height - 48,
                width: badgeW,
                height: badgeH
            )
            let badgePath = NSBezierPath(
                roundedRect: badgeRect,
                xRadius: PinPillNotificationStyle.cornerRadius,
                yRadius: PinPillNotificationStyle.cornerRadius
            )
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.24)
            shadow.shadowBlurRadius = 5
            shadow.shadowOffset = CGSize(width: 0, height: -2)
            shadow.set()
            PinPillTheme.toastAmber.setFill()
            badgePath.fill()
            NSGraphicsContext.restoreGraphicsState()
            PinPillNotificationStyle.borderColor.setStroke()
            badgePath.lineWidth = 1
            badgePath.stroke()
            let badgeIcon = PinPillNotificationStyle.statusIcon(for: .success)
            let iconRect = CGRect(
                x: badgeRect.minX + PinPillNotificationStyle.leftInset,
                y: badgeRect.midY - PinPillNotificationStyle.iconSize / 2,
                width: PinPillNotificationStyle.iconSize,
                height: PinPillNotificationStyle.iconSize
            )
            badgeIcon.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1.0)
            (hint as NSString).draw(
                at: CGPoint(
                    x: iconRect.maxX + PinPillNotificationStyle.iconTextGap,
                    y: badgeRect.midY - sz.height / 2
                ),
                withAttributes: attrs
            )
        }

        if isLocked && pendingAIAction == nil && !dockShell.isHidden {
            drawShortcutLegend()
        }
        ctx.restoreGState()
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if pendingAIAction != nil && dockShell.frame.contains(p) { return }
        if pendingAIAction != nil { handleEscape(); return }
        let replacingLockedSelection = isLocked
            && selectionRect.width >= 12
            && selectionRect.height >= 12
        startPoint = p
        selectionRect = CGRect(origin: p, size: .zero)
        isDragging = true
        isLocked = false
        keyboardSelectionActive = false
        if !replacingLockedSelection {
            stopSelectionDimAnimation()
            selectionDimProgress = 0
        }
        for orb in orbButtons { orb.isKeyboardHighlighted = false }
        dockShell.isHidden = true
        semanticCard.isHidden = true
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDragging, let s = startPoint else { return }
        let cur = convert(event.locationInWindow, from: nil)
        selectionRect = CGRect(x: min(s.x, cur.x), y: min(s.y, cur.y),
                               width: abs(cur.x - s.x), height: abs(cur.y - s.y))
        if selectionRect.width > 2 && selectionRect.height > 2 {
            startSelectionDimAnimation()
        }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard isDragging else { return }
        isDragging = false
        lastMouseUpPoint = convert(event.locationInWindow, from: nil)
        if selectionRect.width >= 12 && selectionRect.height >= 12 {
            isLocked = true
            positionDockAlignedToLastUsed(anchorPoint: lastMouseUpPoint)
        } else {
            selectionRect = .zero
            stopSelectionDimAnimation()
            selectionDimProgress = 0
            dockShell.isHidden = true
            semanticCard.isHidden = true
        }
        needsDisplay = true
    }

    override func rightMouseDown(with event: NSEvent) { handleEscape() }

    #if PINPILL_PREVIEW_RENDERER
    func preparePreviewSelection(rect: CGRect, selectedAction: RouteAction) {
        selectionRect = rect
        isLocked = true
        keyboardSelectionActive = false
        stopSelectionDimAnimation()
        selectionDimProgress = 1
        let targetIndex = orbButtons.firstIndex(where: { $0.action == selectedAction }) ?? 0
        keyboardOrbIndex = targetIndex
        let dockW = orbRow.frame.width
        let orbCenterInDock = orbInset + CGFloat(targetIndex) * (orbSize + orbGap) + orbSize / 2
        let anchorPoint = CGPoint(x: rect.maxX - 12, y: rect.minY)
        var dx = anchorPoint.x - orbCenterInDock
        var dy = anchorPoint.y - dockHeight - 12
        if dx < 14 { dx = 14 }
        if dx + dockW > bounds.width - 14 { dx = bounds.width - dockW - 14 }
        if dy < 18 { dy = min(bounds.height - dockHeight - 40, anchorPoint.y + 12) }
        normalDockFrame = NSRect(x: dx, y: dy, width: dockW, height: dockHeight)
        dockShell.frame = normalDockFrame
        dockShell.layer?.cornerRadius = 19
        dockShell.layer?.borderColor = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.14).cgColor
        dockShell.isHidden = false
        orbRow.isHidden = false
        composerRow.isHidden = true
        for (index, orb) in orbButtons.enumerated() {
            orb.isKeyboardHighlighted = index == targetIndex
            orb.isSelected = index == targetIndex
            orb.setTargetScale(1.0)
        }
        showSemanticCard(for: orbButtons[targetIndex])
        stopAnimTimer()
        for _ in 0..<48 {
            var moving = false
            for orb in orbButtons where orb.stepAnimation() {
                moving = true
            }
            if !moving { break }
        }
        needsDisplay = true
    }

    func preparePreviewComposer(rect: CGRect, action: RouteAction) {
        selectionRect = rect
        isLocked = true
        keyboardSelectionActive = false
        stopSelectionDimAnimation()
        selectionDimProgress = 1
        guard let orb = orbButtons.first(where: { $0.action == action }) else { return }
        pendingAIAction = action
        semanticCard.isHidden = true
        stopAnimTimer()
        composerIconView.image = orb.iconImage
        composerField.stringValue = ""
        composerSendBtn.layer?.backgroundColor = PinPillTheme.amber.cgColor
        dockShell.layer?.borderColor = PinPillTheme.amber.withAlphaComponent(0.68).cgColor

        let cw: CGFloat = 360
        let cx = max(16, min(bounds.width - cw - 16, normalDockFrame.midX - cw / 2))
        let targetFrame = NSRect(x: cx, y: normalDockFrame.minY, width: cw, height: 38)
        orbRow.isHidden = true
        composerRow.isHidden = false
        composerRow.frame = NSRect(x: 0, y: 0, width: cw, height: 38)
        dockShell.layer?.cornerRadius = 19
        dockShell.frame = targetFrame
        dockShell.isHidden = false
        needsDisplay = true
    }
    #endif

    private func ensureKeyboardSelection() {
        guard selectionRect.width < 12 || selectionRect.height < 12 else { return }
        let width = min(420, max(180, bounds.width * 0.32))
        let height = min(260, max(110, bounds.height * 0.24))
        selectionRect = CGRect(
            x: (bounds.width - width) / 2,
            y: (bounds.height - height) / 2,
            width: width,
            height: height
        )
    }

    private func adjustKeyboardSelection(keyCode: UInt16, resize: Bool) {
        ensureKeyboardSelection()
        keyboardSelectionActive = true
        let step: CGFloat = 12
        let direction: SelectionRectMath.Direction
        switch keyCode {
        case 123: direction = .left
        case 124: direction = .right
        case 125: direction = .down
        case 126: direction = .up
        default: return
        }
        selectionRect = SelectionRectMath.adjust(
            rect: selectionRect,
            within: bounds,
            direction: direction,
            resize: resize,
            step: step
        )
        startSelectionDimAnimation()
        needsDisplay = true
    }

    private func commitShortcut(_ action: RouteAction) {
        stopAnimTimer()
        UserMemory.lastUsed = action
        onCommit(selectionRect, action, nil)
    }

    override func keyDown(with event: NSEvent) {
        let arrows: [UInt16] = [123, 124, 125, 126]
        if !isLocked && arrows.contains(event.keyCode) {
            adjustKeyboardSelection(
                keyCode: event.keyCode,
                resize: event.modifierFlags.contains(.shift)
            )
            return
        }
        if event.keyCode == 48 && !isLocked {
            ensureKeyboardSelection()
            keyboardSelectionActive = true
            startSelectionDimAnimation()
            needsDisplay = true
            return
        }
        if isLocked && arrows.contains(event.keyCode) {
            let delta = (event.keyCode == 123 || event.keyCode == 126) ? -1 : 1
            moveKeyboardOrb(by: delta)
            return
        }
        if isLocked && event.keyCode == 48 {
            moveKeyboardOrb(by: 1)
            return
        }

        switch event.keyCode {
        case 53: handleEscape()
        case 36, 76:
            if isLocked {
                activateOrb(at: keyboardOrbIndex)
            } else if keyboardSelectionActive,
                      selectionRect.width >= 12,
                      selectionRect.height >= 12 {
                isLocked = true
                keyboardSelectionActive = false
                positionDockAlignedToLastUsed(
                    anchorPoint: CGPoint(x: selectionRect.midX, y: selectionRect.minY)
                )
                needsDisplay = true
            }
        case 17: if isLocked { commitShortcut(.textOnly) }
        case 4:  if isLocked { commitShortcut(.hdImage) }
        case 1:  if isLocked { commitShortcut(.inbox) }
        case 5:  if isLocked { commitShortcut(.chrome) }
        case 8:  if isLocked { commitShortcut(.clipboard) }
        case 49:
            if isLocked { activateOrb(at: keyboardOrbIndex) }
        default: break
        }
    }
}
