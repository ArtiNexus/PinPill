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
                .foregroundColor: NSColor.black
            ]
        ).draw(in: bounds)
    }
}

final class ToastHUD {
    static var currentWindow: NSWindow?
    private static var processingWindow: NSWindow?
    static var currentProcessingWindow: NSWindow? { processingWindow }

    private enum Tone {
        case success
        case warning
        case error
    }

    static func show(_ text: String, on screen: NSScreen) {
        showResult(title: text, confidence: nil, savedTokens: nil, redacted: 0, accent: PinPillTheme.amber, on: screen)
    }

    static func showResult(title: String, confidence: Double?, savedTokens: Int?, redacted: Int, accent: NSColor, on screen: NSScreen) {
        DispatchQueue.main.async {
            dismissProcessingLocked()
            if let old = currentWindow { currentWindow = nil; old.orderOut(nil) }

            let tone = inferredTone(title: title, confidence: confidence)
            let font = NSFont.systemFont(ofSize: 14, weight: .regular)
            let textWidth = ceil((title as NSString).size(withAttributes: [.font: font]).width)
            let leftInset: CGFloat = 14
            let iconSize: CGFloat = 22
            let iconTextGap: CGFloat = 10
            let rightInset: CGFloat = 16
            let desiredWidth = leftInset + iconSize + iconTextGap + textWidth + rightInset
            let maxWidth = max(240, screen.frame.width - 80)
            let w = min(maxWidth, desiredWidth)
            let h: CGFloat = 36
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
            capsule.layer?.borderColor = NSColor.white.withAlphaComponent(0.22).cgColor

            let icon = NSImageView(
                frame: NSRect(
                    x: leftInset,
                    y: (h - iconSize) / 2,
                    width: iconSize,
                    height: iconSize
                )
            )
            icon.image = statusIcon(for: tone)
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

            let font = NSFont.systemFont(ofSize: 13.5, weight: .regular)
            let textWidth = ceil((text as NSString).size(withAttributes: [.font: font]).width)
            let leftInset: CGFloat = 14
            let spinnerSize: CGFloat = 16
            let iconTextGap: CGFloat = 9
            let rightInset: CGFloat = 16
            let desiredWidth = leftInset + spinnerSize + iconTextGap + textWidth + rightInset
            let maxWidth = max(220, screen.frame.width - 80)
            let w = min(maxWidth, desiredWidth)
            let h: CGFloat = 36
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
            capsule.layer?.borderColor = NSColor.white.withAlphaComponent(0.22).cgColor

            let spinner = NSProgressIndicator(
                frame: NSRect(
                    x: leftInset,
                    y: (h - spinnerSize) / 2,
                    width: spinnerSize,
                    height: spinnerSize
                )
            )
            spinner.style = .spinning
            spinner.controlSize = .small
            spinner.isIndeterminate = true
            spinner.isDisplayedWhenStopped = true
            spinner.appearance = NSAppearance(named: .aqua)
            capsule.addSubview(spinner)
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                spinner.startAnimation(nil)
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
                    spinner.stopAnimation(nil)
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
        window.orderOut(nil)
    }

    private static func inferredTone(title: String, confidence: Double?) -> Tone {
        if title.contains("失败") || title.contains("无法打开") || title.contains("无法继续") || title.contains("无法生成") {
            return .error
        }
        let warningMarkers = ["请", "无法确认", "未确认", "未找到", "未识别", "暂无", "为空", "需核对"]
        if warningMarkers.contains(where: { title.contains($0) }) {
            return .warning
        }
        return .success
    }

    private static func statusIcon(for tone: Tone) -> NSImage {
        let canvas = NSSize(width: 22, height: 22)
        return NSImage(size: canvas, flipped: false) { rect in
            let circleRect = rect.insetBy(dx: 1.5, dy: 1.5)
            let fillColor: NSColor
            switch tone {
            case .success: fillColor = PinPillTheme.toastSuccess
            case .warning: fillColor = PinPillTheme.toastWarning
            case .error: fillColor = PinPillTheme.toastError
            }
            let circle = NSBezierPath(ovalIn: circleRect)
            let discShadow = NSShadow()
            discShadow.shadowColor = NSColor.black.withAlphaComponent(0.30)
            discShadow.shadowBlurRadius = 1.2
            discShadow.shadowOffset = CGSize(width: 0, height: -0.8)
            NSGraphicsContext.saveGraphicsState()
            discShadow.set()
            fillColor.setFill()
            circle.fill()
            NSGraphicsContext.restoreGraphicsState()

            if tone == .success {
                NSGraphicsContext.saveGraphicsState()
                let check = NSBezierPath()
                check.move(to: NSPoint(x: 7.0, y: 10.8))
                check.line(to: NSPoint(x: 9.8, y: 8.2))
                check.line(to: NSPoint(x: 15.0, y: 13.8))
                check.lineWidth = 1.7
                check.lineCapStyle = .round
                check.lineJoinStyle = .round
                NSColor.white.setStroke()
                check.stroke()
                NSGraphicsContext.restoreGraphicsState()
                return true
            }

            let symbolName: String
            switch tone {
            case .success: symbolName = "checkmark"
            case .warning: symbolName = "exclamationmark"
            case .error: symbolName = "xmark"
            }
            let base = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) ?? NSImage()
            let config = NSImage.SymbolConfiguration(pointSize: 10.5, weight: .bold)
                .applying(NSImage.SymbolConfiguration(hierarchicalColor: NSColor.white))
            let symbol = base.withSymbolConfiguration(config) ?? base
            let symbolRect = NSRect(
                x: (canvas.width - symbol.size.width) / 2,
                y: (canvas.height - symbol.size.height) / 2,
                width: symbol.size.width,
                height: symbol.size.height
            )
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.42)
            shadow.shadowBlurRadius = 0.9
            shadow.shadowOffset = CGSize(width: 0, height: -0.8)
            NSGraphicsContext.saveGraphicsState()
            shadow.set()
            symbol.draw(in: symbolRect)
            NSGraphicsContext.restoreGraphicsState()
            return true
        }
    }
}
