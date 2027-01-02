import Cocoa

// MARK: - Lightweight Diagnostic Log

func lpLog(_ msg: String) {
    let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/PinPill.log")
    let line = "[\(ISO8601DateFormatter().string(from: Date()))] \(msg)\n"
    if let data = line.data(using: .utf8) {
        if FileManager.default.fileExists(atPath: url.path),
           let fh = try? FileHandle(forWritingTo: url) {
            fh.seekToEndOfFile(); fh.write(data); try? fh.close()
        } else {
            try? data.write(to: url)
        }
    }
}

// MARK: - Visual Result Card (Replaces Plain-Text Toast)

private final class ToastTitleView: NSView {
    private let title: String
    private let font: NSFont

    init(title: String, font: NSFont) {
        self.title = title
        self.font = font
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        NSAttributedString(
            string: title,
            attributes: [
                .font: font,
                .foregroundColor: PinPillNotificationStyle.textColor
            ]
        ).draw(in: bounds)
    }
}

private final class ToastSpinnerView: NSView {
    private let trackLayer = CAShapeLayer()
    private let arcLayer = CAShapeLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        trackLayer.fillColor = NSColor.clear.cgColor
        trackLayer.strokeColor = NSColor.black.withAlphaComponent(0.20).cgColor
        trackLayer.lineWidth = 1.5
        arcLayer.fillColor = NSColor.clear.cgColor
        arcLayer.strokeColor = NSColor.black.withAlphaComponent(0.82).cgColor
        arcLayer.lineWidth = 1.5
        arcLayer.lineCap = .round
        arcLayer.strokeStart = 0
        arcLayer.strokeEnd = 0.27
        layer?.addSublayer(trackLayer)
        layer?.addSublayer(arcLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let path = CGPath(
            ellipseIn: bounds.insetBy(dx: 0.75, dy: 0.75),
            transform: nil
        )
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        trackLayer.frame = bounds
        trackLayer.path = path
        arcLayer.frame = bounds
        arcLayer.path = path
        CATransaction.commit()
    }

    func startSpinning() {
        guard arcLayer.animation(forKey: "pinpill.toast.spin") == nil else { return }
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.fromValue = 0
        spin.toValue = Double.pi * 2
        spin.duration = 1.05
        spin.repeatCount = .infinity
        arcLayer.add(spin, forKey: "pinpill.toast.spin")
    }

    func stopSpinning() {
        arcLayer.removeAnimation(forKey: "pinpill.toast.spin")
    }
}

final class ToastHUD {
    static var currentWindow: NSWindow?
    private static var processingWindow: NSWindow?
    static var currentProcessingWindow: NSWindow? { processingWindow }

    static func show(_ text: String, on screen: NSScreen) {
        showResult(title: text, confidence: nil, savedTokens: nil, redacted: 0, accent: PinPillTheme.amber, on: screen)
    }

    static func showResult(title: String, confidence: Double?, savedTokens: Int?, redacted: Int, accent: NSColor, on screen: NSScreen) {
        DispatchQueue.main.async {
            dismissProcessingLocked()
            if let old = currentWindow { currentWindow = nil; old.orderOut(nil) }

            let tone = inferredTone(title: title, confidence: confidence)
            let font = PinPillNotificationStyle.font
            let textWidth = ceil((title as NSString).size(withAttributes: [.font: font]).width)
            let leftInset = PinPillNotificationStyle.leftInset
            let iconSize = PinPillNotificationStyle.iconSize
            let iconTextGap = PinPillNotificationStyle.iconTextGap
            let rightInset = PinPillNotificationStyle.rightInset
            let desiredWidth = leftInset + iconSize + iconTextGap + textWidth + rightInset
            let maxWidth = max(240, screen.frame.width - 80)
            let w = min(maxWidth, desiredWidth)
            let h = PinPillNotificationStyle.height
            let rect = NSRect(x: screen.frame.midX - w / 2, y: screen.frame.maxY - h - 42, width: w, height: h)
            let startRect = rect.offsetBy(dx: 0, dy: 6)

            let win = NSWindow(contentRect: startRect, styleMask: .borderless, backing: .buffered, defer: false)
            win.isReleasedWhenClosed = false
            win.level = .statusBar
            win.isOpaque = false
            win.backgroundColor = .clear
            win.alphaValue = 0
            win.hasShadow = true
            win.ignoresMouseEvents = true
            win.collectionBehavior = [.canJoinAllSpaces, .transient]

            let capsule = NSView(frame: NSRect(x: 0, y: 0, width: w, height: h))
            capsule.appearance = NSAppearance(named: .darkAqua)
            capsule.wantsLayer = true
            capsule.layer?.cornerRadius = h / 2
            capsule.layer?.masksToBounds = true
            capsule.layer?.backgroundColor = PinPillTheme.toastAmber.cgColor
            capsule.layer?.borderWidth = 1
            capsule.layer?.borderColor = PinPillNotificationStyle.borderColor.cgColor

            let icon = NSImageView(
                frame: NSRect(
                    x: leftInset,
                    y: (h - iconSize) / 2,
                    width: iconSize,
                    height: iconSize
                )
            )
            icon.image = PinPillNotificationStyle.statusIcon(for: tone)
            icon.imageAlignment = .alignCenter
            icon.imageScaling = .scaleNone
            capsule.addSubview(icon)

            let textSize = (title as NSString).size(withAttributes: [.font: font])
            let availableTextWidth = max(
                1,
                w - leftInset - iconSize - iconTextGap - rightInset
            )
            let titleView = ToastTitleView(title: title, font: font)
            titleView.frame = NSRect(
                x: leftInset + iconSize + iconTextGap,
                y: (h - textSize.height) / 2,
                width: min(textWidth, availableTextWidth),
                height: textSize.height
            )
            capsule.addSubview(titleView)

            win.contentView = capsule
            win.orderFrontRegardless()
            currentWindow = win
            NSAccessibility.post(
                element: win,
                notification: .announcementRequested,
                userInfo: [
                    .announcement: title,
                    .priority: NSAccessibilityPriorityLevel.high.rawValue
                ]
            )
            let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            if reduceMotion {
                win.alphaValue = 1
                win.setFrame(rect, display: true)
            } else {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.18
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    win.animator().alphaValue = 1
                    win.animator().setFrame(rect, display: true)
                }
            }

            let visibleDuration: TimeInterval
            switch tone {
            case .success: visibleDuration = 2.8
            case .warning: visibleDuration = 3.8
            case .error: visibleDuration = 4.2
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + visibleDuration) {
                if currentWindow === win {
                    let finish = {
                        win.orderOut(nil)
                        if currentWindow === win { currentWindow = nil }
                    }
                    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                        finish()
                    } else {
                        NSAnimationContext.runAnimationGroup({ ctx in
                            ctx.duration = 0.25
                            win.animator().alphaValue = 0
                        }, completionHandler: finish)
                    }
                }
            }
        }
    }

    static func showProcessing(_ text: String, on screen: NSScreen) {
        DispatchQueue.main.async {
            if let old = currentWindow { currentWindow = nil; old.orderOut(nil) }
            dismissProcessingLocked()

            let font = PinPillNotificationStyle.font
            let textWidth = ceil((text as NSString).size(withAttributes: [.font: font]).width)
            let leftInset = PinPillNotificationStyle.leftInset
            let spinnerSize = PinPillNotificationStyle.spinnerSize
            let iconTextGap = PinPillNotificationStyle.iconTextGap
            let rightInset = PinPillNotificationStyle.rightInset
            let desiredWidth = leftInset + spinnerSize + iconTextGap + textWidth + rightInset
            let maxWidth = max(220, screen.frame.width - 80)
            let w = min(maxWidth, desiredWidth)
            let h = PinPillNotificationStyle.height
            let rect = NSRect(x: screen.frame.midX - w / 2, y: screen.frame.maxY - h - 42, width: w, height: h)

            let win = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
            win.isReleasedWhenClosed = false
            win.level = .statusBar
            win.isOpaque = false
            win.backgroundColor = .clear
            win.hasShadow = true
            win.ignoresMouseEvents = true
            win.collectionBehavior = [.canJoinAllSpaces, .transient]

            let capsule = NSView(frame: NSRect(x: 0, y: 0, width: w, height: h))
            capsule.appearance = NSAppearance(named: .darkAqua)
            capsule.wantsLayer = true
            capsule.layer?.cornerRadius = h / 2
            capsule.layer?.masksToBounds = true
            capsule.layer?.backgroundColor = PinPillTheme.toastAmber.cgColor
            capsule.layer?.borderWidth = 1
            capsule.layer?.borderColor = PinPillNotificationStyle.borderColor.cgColor

            let spinner = ToastSpinnerView(
                frame: NSRect(
                    x: leftInset,
                    y: (h - spinnerSize) / 2,
                    width: spinnerSize,
                    height: spinnerSize
                )
            )
            capsule.addSubview(spinner)
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                spinner.startSpinning()
            }

            let textSize = (text as NSString).size(withAttributes: [.font: font])
            let titleView = ToastTitleView(title: text, font: font)
            titleView.frame = NSRect(
                x: leftInset + spinnerSize + iconTextGap,
                y: (h - textSize.height) / 2,
                width: min(textWidth, max(1, w - leftInset - spinnerSize - iconTextGap - rightInset)),
                height: textSize.height
            )
            capsule.addSubview(titleView)

            win.contentView = capsule
            win.orderFrontRegardless()
            processingWindow = win
            NSAccessibility.post(
                element: win,
                notification: .announcementRequested,
                userInfo: [
                    .announcement: text,
                    .priority: NSAccessibilityPriorityLevel.medium.rawValue
                ]
            )

            DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
                if processingWindow === win {
                    spinner.stopSpinning()
                    win.orderOut(nil)
                    processingWindow = nil
                }
            }
        }
    }

    static func dismissProcessing() {
        DispatchQueue.main.async {
            dismissProcessingLocked()
        }
    }

    private static func dismissProcessingLocked() {
        guard let window = processingWindow else { return }
        processingWindow = nil
        window.contentView?.subviews
            .compactMap { $0 as? ToastSpinnerView }
            .forEach { $0.stopSpinning() }
        window.orderOut(nil)
    }

    private static func inferredTone(title: String, confidence: Double?) -> PinPillNotificationTone {
        if title.contains("失败") || title.contains("无法打开") || title.contains("无法继续") || title.contains("无法生成") {
            return .error
        }
        let warningMarkers = ["请", "无法确认", "未确认", "未找到", "未识别", "暂无", "为空", "需核对"]
        if warningMarkers.contains(where: { title.contains($0) }) {
            return .warning
        }
        return .success
    }
}
