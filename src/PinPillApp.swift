import Cocoa
import Carbon
import ApplicationServices
import CoreGraphics
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers
import Vision

// MARK: - App Delegate

private var hotKeyRef: EventHotKeyRef?
private weak var sharedAppDelegate: AppDelegate?

private func carbonHotKeyHandler(nextHandler: EventHandlerCallRef?, event: EventRef?, userData: UnsafeMutableRawPointer?) -> OSStatus {
    lpLog("hotkey_fired cmd+shift+2")
    DispatchQueue.main.async { sharedAppDelegate?.triggerFreezeCapture() }
    return noErr
}

final class FloatingMenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var menuPanel: FloatingMenuPanel?
    private var outsideClickMonitor: Any?
    private let popoverVC = MenuPopoverController()
    private var overlayWindow: NSWindow?
    private var localKeyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        sharedAppDelegate = self
        setupMenuBarAndPopover()
        registerGlobalHotKey()

        if !CGPreflightScreenCaptureAccess() {
            promptScreenRecordingPermission()
        } else if let screen = NSScreen.main {
            ToastHUD.show("PinPill 已就绪 · ⌘⇧2 划选", on: screen)
        }
    }

    private func setupMenuBarAndPopover() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = statusItem.button {
            if let logoPath = Bundle.main.path(forResource: "macsky_logo", ofType: "png"),
               let logoImg = NSImage(contentsOfFile: logoPath) {
                logoImg.size = NSSize(width: 18, height: 18)
                logoImg.isTemplate = true
                btn.image = logoImg
            } else if let sym = NSImage(systemSymbolName: "viewfinder", accessibilityDescription: "PinPill") {
                sym.isTemplate = true
                btn.image = sym
            }
            btn.target = self
            btn.action = #selector(togglePopover)
        }

        let panel = FloatingMenuPanel(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 294),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .transient]
        panel.contentViewController = popoverVC
        menuPanel = panel

        popoverVC.onResize = { [weak self] newSize in
            self?.repositionMenuPanel(size: newSize, animate: true)
        }

        popoverVC.onAction = { [weak self] cmd in
            guard let self = self else { return }
            switch cmd {
            case "capture": self.hideMenuPanel(); self.triggerFreezeCapture()
            case "perm": self.hideMenuPanel(); self.checkPerm()
            case "copyMD": self.hideMenuPanel(); self.recopy("markdown")
            case "copyText": self.hideMenuPanel(); self.recopy("text")
            case "copyImg": self.hideMenuPanel(); self.recopy("image")
            case "exportInbox": self.hideMenuPanel(); self.exportInbox()
            case "openInbox": self.hideMenuPanel(); NSWorkspace.shared.open(InboxStore.rootDir)
            case "clearInbox":
                let cleared = InboxStore.clear()
                self.popoverVC.dataDidChange()
                if let s = NSScreen.main {
                    ToastHUD.show(
                        cleared ? "暂存箱已清空" : "清空失败 · 详情见日志",
                        on: s
                    )
                }
            case "openCache": self.hideMenuPanel(); NSWorkspace.shared.open(CacheStore.rootDir)
            case "openSaved": self.hideMenuPanel(); NSWorkspace.shared.open(VaultStore.rootDir)
            case "quit": NSApp.terminate(nil)
            default: break
            }
        }

        popoverVC.onCopyRecent = { [weak self] bundle in
            self?.copyRecent(bundle)
        }
    }

    private func repositionMenuPanel(size: NSSize, animate: Bool = false) {
        guard let panel = menuPanel, let btn = statusItem.button, let btnWin = btn.window else { return }
        let btnRect = btnWin.convertToScreen(btn.convert(btn.bounds, to: nil))
        let screenFrame = btnWin.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
        var x = btnRect.midX - size.width / 2
        x = max(screenFrame.minX + 8, min(screenFrame.maxX - size.width - 8, x))
        let y = btnRect.minY - size.height - 6
        let targetFrame = NSRect(x: x, y: y, width: size.width, height: size.height)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if animate && panel.isVisible && !reduceMotion {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(targetFrame, display: true)
            }
        } else {
            panel.setFrame(targetFrame, display: true, animate: false)
        }
    }

    private func hideMenuPanel() {
        if let m = outsideClickMonitor { NSEvent.removeMonitor(m); outsideClickMonitor = nil }
        menuPanel?.orderOut(nil)
    }

    @objc private func togglePopover() {
        guard let panel = menuPanel else { return }
        if panel.isVisible {
            hideMenuPanel()
        } else {
            popoverVC.viewDidAppear()
            repositionMenuPanel(size: popoverVC.preferredContentSize)
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                self?.hideMenuPanel()
            }
        }
    }

    private func registerGlobalHotKey() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let hStatus = InstallEventHandler(GetApplicationEventTarget(), carbonHotKeyHandler, 1, &eventType, nil, nil)
        let hotKeyID = EventHotKeyID(signature: OSType(0x4C50494C), id: 1)
        let rStatus = RegisterEventHotKey(UInt32(kVK_ANSI_2), UInt32(cmdKey | shiftKey), hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
        lpLog("startup perm=\(CGPreflightScreenCaptureAccess()) ax=\(AutoSend.hasAccessibility()) handlerStatus=\(hStatus) registerHotKeyStatus=\(rStatus)")
    }

    private func promptScreenRecordingPermission() {
        _ = CGRequestScreenCaptureAccess()
        let alert = NSAlert()
        alert.messageText = "需要「录屏与系统录音」权限"
        alert.informativeText = "在 macOS 15 下，未授权的截图工具会被系统静默只返回桌面壁纸。\n\n请在「系统设置 → 隐私与安全性 → 录屏与系统录音」中勾选 PinPill，然后重新打开即可。"
        alert.addButton(withTitle: "打开系统设置")
        alert.addButton(withTitle: "稍后再说")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func checkPerm() {
        if !CGPreflightScreenCaptureAccess() { promptScreenRecordingPermission(); return }
        if !AutoSend.hasAccessibility() {
            _ = AutoSend.promptAccessibilityIfNeeded()
            if let s = NSScreen.main {
                ToastHUD.show("请开启辅助功能权限", on: s)
            }
        } else if let s = NSScreen.main {
            ToastHUD.show("权限均已就绪", on: s)
        }
    }

    private func exportInbox() {
        let md = InboxStore.exportBatchMarkdown()
        guard !md.isEmpty else {
            if let s = NSScreen.main { ToastHUD.show("暂存箱为空", on: s) }
            return
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(md, forType: .string)
        let count = InboxStore.load().count
        if let s = NSScreen.main {
            ToastHUD.show("已打包 \(count) 条到剪贴板", on: s)
        }
    }

    private func recopy(_ format: String) {
        guard let latest = CacheStore.load().first else {
            if let s = NSScreen.main { ToastHUD.show("暂无最近截图", on: s) }
            return
        }
        _ = Pipeline.copyToClipboard(latest, format: format)
        let formatName: String
        switch format.lowercased() {
        case "markdown": formatName = "Markdown"
        case "text": formatName = "纯文本"
        case "image": formatName = "图片"
        default: formatName = format
        }
        if let s = NSScreen.main {
            ToastHUD.show("已复制为\(formatName)", on: s)
        }
    }

    private func copyRecent(_ bundle: CaptureBundle) {
        let hasVisual = bundle.extraction.imagePath != nil || bundle.extraction.thumbnailPath != nil
        _ = Pipeline.copyToClipboard(bundle, format: hasVisual ? "image" : "text")
        if let screen = NSScreen.main {
            ToastHUD.show(hasVisual ? "已复制该条截图" : "已复制该条文字", on: screen)
        }
    }

    func triggerFreezeCapture() {
        if overlayWindow != nil { return }
        AutoSend.cancelPending()
        guard CGPreflightScreenCaptureAccess() else {
            promptScreenRecordingPermission()
            return
        }

        let source = Pipeline.readFrontmostContext()
        let mouseLoc = NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first(where: { NSMouseInRect(mouseLoc, $0.frame, false) }) ?? NSScreen.main
        guard let screen = targetScreen else { return }

        Task { @MainActor in
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                let screenID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
                guard let display = content.displays.first(where: { $0.displayID == screenID }) ?? content.displays.first else {
                    ToastHUD.show("未检测到显示器", on: screen)
                    return
                }
                let excludedApps = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
                let filter = SCContentFilter(display: display, excludingApplications: excludedApps, exceptingWindows: [])
                let cfg = SCStreamConfiguration()
                let scale = screen.backingScaleFactor
                cfg.width = Int(screen.frame.width * scale)
                cfg.height = Int(screen.frame.height * scale)
                cfg.showsCursor = false
                cfg.capturesAudio = false

                let frozen = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg)
                self.showFreezeOverlay(frozenImage: frozen, screen: screen, source: source)
            } catch {
                lpLog("screencapturekit_error: \(error)")
                ToastHUD.show("截图失败 · 请检查录屏权限", on: screen)
            }
        }
    }

    private func showFreezeOverlay(frozenImage: CGImage, screen: NSScreen, source: SourceInfo) {
        let win = FreezeWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        win.isReleasedWhenClosed = false
        win.level = .screenSaver
        win.isOpaque = true
        win.backgroundColor = .black
        win.hasShadow = false
        win.acceptsMouseMovedEvents = true
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let view = FreezeOverlayView(
            frame: NSRect(origin: .zero, size: screen.frame.size),
            frozenImage: frozenImage,
            onCommit: { [weak self] rect, action, userPrompt in
                self?.closeOverlay()
                let scaleX = CGFloat(frozenImage.width) / screen.frame.width
                let scaleY = CGFloat(frozenImage.height) / screen.frame.height
                let cropRect = CGRect(
                    x: rect.minX * scaleX,
                    y: (screen.frame.height - rect.maxY) * scaleY,
                    width: rect.width * scaleX,
                    height: rect.height * scaleY
                ).integral
                guard let cropped = frozenImage.cropping(to: cropRect) else { return }

                let mode: String
                let clipFmt: String
                switch action {
                case .textOnly, .chrome: mode = "text"; clipFmt = "text"
                case .hdImage: mode = "hd"; clipFmt = "markdown"
                default: mode = "auto"; clipFmt = "markdown"
                }

                DispatchQueue.global(qos: .userInitiated).async {
                    let bundle = Pipeline.process(
                        cgImage: cropped, source: source,
                        scale: Double(screen.backingScaleFactor),
                        mode: mode, clipFormat: clipFmt
                    )
                    DispatchQueue.main.async {
                        self?.dispatchRouteAction(action, bundle: bundle, userPrompt: userPrompt, screen: screen)
                    }
                }
            },
            onCancel: { [weak self] in self?.closeOverlay() }
        )

        win.contentView = view
        win.makeKeyAndOrderFront(nil)
        win.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps: true)
        overlayWindow = win

        if let old = localKeyMonitor { NSEvent.removeMonitor(old) }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak view] event in
            if event.keyCode == 53, let v = view {
                v.handleEscape()
                return nil
            }
            return event
        }
    }

    private func launchAndAutoSend(
        target: AppRuntimeTarget,
        bundle: CaptureBundle,
        accent: NSColor,
        screen: NSScreen,
        clipboardSnapshot: PasteboardSnapshot,
        expectedPasteboardChangeCount: Int
    ) {
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = true
        NSWorkspace.shared.openApplication(at: target.url, configuration: cfg) { _, error in
            DispatchQueue.main.async {
                if let error {
                    ToastHUD.showResult(
                        title: "无法打开 \(target.name) · 内容仍在剪贴板",
                        confidence: bundle.extraction.ocrConfidence,
                        savedTokens: bundle.extraction.savedVisionTokens,
                        redacted: bundle.extraction.redactedCount,
                        accent: accent,
                        on: screen
                    )
                    lpLog("auto_send launch failed app=\(target.name) error=\(error.localizedDescription)")
                    return
                }

                guard AutoSend.hasAccessibility() else {
                    _ = AutoSend.promptAccessibilityIfNeeded()
                    ToastHUD.showResult(
                        title: "已打开 \(target.name) · 请手动粘贴发送",
                        confidence: bundle.extraction.ocrConfidence,
                        savedTokens: bundle.extraction.savedVisionTokens,
                        redacted: bundle.extraction.redactedCount,
                        accent: accent,
                        on: screen
                    )
                    return
                }

                AutoSend.run(target: target) { outcome in
                    switch outcome {
                    case .sent:
                        let restored = clipboardSnapshot.restoreIfUnchanged(
                            expectedChangeCount: expectedPasteboardChangeCount
                        )
                        if !restored {
                            lpLog("auto_send clipboard_restore skipped app=\(target.name) reason=clipboard_changed_by_user")
                        }
                        ToastHUD.showResult(
                            title: "已发送到 \(target.name)",
                            confidence: bundle.extraction.ocrConfidence,
                            savedTokens: bundle.extraction.savedVisionTokens,
                            redacted: bundle.extraction.redactedCount,
                            accent: accent,
                            on: screen
                        )
                    case .pastedNeedsReview:
                        ToastHUD.showResult(
                            title: "已粘贴到 \(target.name) · 请核对后发送",
                            confidence: bundle.extraction.ocrConfidence,
                            savedTokens: bundle.extraction.savedVisionTokens,
                            redacted: bundle.extraction.redactedCount,
                            accent: accent,
                            on: screen
                        )
                    case .targetNotReady:
                        ToastHUD.showResult(
                            title: "已打开 \(target.name) · 请手动粘贴发送",
                            confidence: bundle.extraction.ocrConfidence,
                            savedTokens: bundle.extraction.savedVisionTokens,
                            redacted: bundle.extraction.redactedCount,
                            accent: accent,
                            on: screen
                        )
                    case .cancelled:
                        break
                    }
                }
            }
        }
    }

    private func dispatchRouteAction(_ action: RouteAction, bundle: CaptureBundle, userPrompt: String?, screen: NSScreen) {
        var bundle = bundle
        bundle.destination = action.rawValue
        _ = CacheStore.updateDestination(id: bundle.id, destination: action.rawValue)
        popoverVC.dataDidChange()
        let accent = action.ringColor
        switch action {
        case .antigravity:
            let clipboardSnapshot = PasteboardSnapshot.capture()
            let pb = NSPasteboard.general
            pb.clearContents()
            let trimmed = userPrompt?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let msg = trimmed.isEmpty
                ? "请读取 PinPill 刚划选的隔离上下文 `\(bundle.id)` 并解读（调用 pinpill.get_latest_capture）。"
                : "\(trimmed)\n\n（请结合 PinPill 刚划选的隔离上下文 `\(bundle.id)`，调用 pinpill.get_latest_capture）"
            pb.setString(msg, forType: .string)
            let changeCount = pb.changeCount
            guard let target = AppRegistry.runtimeTarget(for: .antigravity) else {
                ToastHUD.showResult(title: "未找到 Antigravity · 已复制到剪贴板", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
                return
            }
            launchAndAutoSend(target: target, bundle: bundle, accent: accent, screen: screen, clipboardSnapshot: clipboardSnapshot, expectedPasteboardChangeCount: changeCount)
        case .codex:
            let clipboardSnapshot = PasteboardSnapshot.capture()
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(Pipeline.formatMarkdown(bundle, userPrompt: userPrompt), forType: .string)
            let changeCount = pb.changeCount
            guard let target = AppRegistry.runtimeTarget(for: .codex) else {
                ToastHUD.showResult(title: "未找到 Codex · 已复制到剪贴板", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
                return
            }
            launchAndAutoSend(target: target, bundle: bundle, accent: accent, screen: screen, clipboardSnapshot: clipboardSnapshot, expectedPasteboardChangeCount: changeCount)
        case .claude:
            let clipboardSnapshot = PasteboardSnapshot.capture()
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(Pipeline.formatMarkdown(bundle, userPrompt: userPrompt), forType: .string)
            let changeCount = pb.changeCount
            guard let target = AppRegistry.runtimeTarget(for: .claude) else {
                ToastHUD.showResult(title: "未找到 Claude · 已复制到剪贴板", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
                return
            }
            launchAndAutoSend(target: target, bundle: bundle, accent: accent, screen: screen, clipboardSnapshot: clipboardSnapshot, expectedPasteboardChangeCount: changeCount)
        case .chrome:
            let q = bundle.extraction.ocrText.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if !q.isEmpty, let enc = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let url = URL(string: "https://www.google.com/search?q=\(enc)") {
                if let chrome = AppRegistry.runtimeTarget(for: .chrome) {
                    NSWorkspace.shared.open([url], withApplicationAt: chrome.url, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
                } else {
                    NSWorkspace.shared.open(url)
                }
                ToastHUD.showResult(title: "已在 Chrome 搜索", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
            } else {
                ToastHUD.showResult(title: "未识别到文字 · 已复制原图", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
            }
        case .obsidian:
            if VaultStore.saveSlice(bundle) != nil {
                popoverVC.dataDidChange()
                ToastHUD.showResult(title: "已保存到收藏夹", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
            } else {
                ToastHUD.showResult(title: "收藏失败 · 详情见日志", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
            }
        case .inbox:
            if let total = InboxStore.add(bundle) {
                popoverVC.dataDidChange()
                ToastHUD.showResult(title: "已存入暂存箱 · 共 \(total) 条", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
            } else {
                ToastHUD.showResult(title: "存入暂存箱失败 · 详情见日志", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
            }
        case .clipboard:
            ToastHUD.showResult(title: "已复制到剪贴板", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
        case .textOnly:
            ToastHUD.showResult(title: "纯文字 OCR · 0 视觉 Token", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
        case .hdImage:
            ToastHUD.showResult(title: "高清图文包已就绪", confidence: bundle.extraction.ocrConfidence, savedTokens: bundle.extraction.savedVisionTokens, redacted: bundle.extraction.redactedCount, accent: accent, on: screen)
        }
    }

    private func closeOverlay() {
        if let m = localKeyMonitor { NSEvent.removeMonitor(m); localKeyMonitor = nil }
        let win = overlayWindow
        overlayWindow = nil
        win?.orderOut(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        AutoSend.cancelPending()
    }
}

// MARK: - Main Entry

#if !PINPILL_PREVIEW_RENDERER
@main
struct PinPillApplicationMain {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
#endif
