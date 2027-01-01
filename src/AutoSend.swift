import Cocoa
import ApplicationServices
import CoreGraphics

// MARK: - Clipboard Snapshot + Safe AutoSend State Machine

struct PasteboardSnapshot {
    let items: [[NSPasteboard.PasteboardType: Data]]

    static func capture(from pasteboard: NSPasteboard = .general) -> PasteboardSnapshot {
        let items = pasteboard.pasteboardItems?.map { item -> [NSPasteboard.PasteboardType: Data] in
            var payload: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    payload[type] = data
                }
            }
            return payload
        } ?? []
        return PasteboardSnapshot(items: items.filter { !$0.isEmpty })
    }

    func restore(to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }
        let restoredItems = items.map { payload -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for (type, data) in payload {
                item.setData(data, forType: type)
            }
            return item
        }
        pasteboard.writeObjects(restoredItems)
    }

    @discardableResult
    func restoreIfUnchanged(expectedChangeCount: Int, in pasteboard: NSPasteboard = .general) -> Bool {
        guard pasteboard.changeCount == expectedChangeCount else { return false }
        restore(to: pasteboard)
        return true
    }
}

enum AutoSendOutcome {
    case sent
    case pastedNeedsReview
    case targetNotReady
    case cancelled
}

private struct FocusedTextState {
    let identity: CFHashCode
    let value: String
}

private final class AutoSendController {
    private var generation = 0

    func cancel() {
        generation += 1
    }

    func run(
        target: AppRuntimeTarget,
        expectedPasteText: String,
        completion: @escaping (AutoSendOutcome) -> Void
    ) {
        generation += 1
        let token = generation

        waitForFrontmost(target: target, deadline: Date().addingTimeInterval(3.0)) { [weak self] ready in
            guard let self, self.isCurrent(token) else { return }
            guard ready else {
                completion(.targetNotReady)
                return
            }

            let before = target.allowsNewChatShortcut ? self.focusedTextState() : nil
            if target.allowsNewChatShortcut {
                self.sendKey(keyCode: 45, flags: .maskCommand) // ⌘N
            }

            let settleDelay = target.allowsNewChatShortcut ? 0.46 : 0.22
            DispatchQueue.main.asyncAfter(deadline: .now() + settleDelay) { [weak self] in
                guard let self, self.isCurrent(token) else { return }
                guard self.isFrontmost(target) else {
                    completion(.targetNotReady)
                    return
                }

                self.waitForFocusedText(
                    target: target,
                    deadline: Date().addingTimeInterval(1.4)
                ) { [weak self] after in
                    guard let self, self.isCurrent(token) else { return }
                    guard self.isFrontmost(target) else {
                        completion(.targetNotReady)
                        return
                    }

                    let hasNewChatEvidence: Bool
                    if !target.allowsNewChatShortcut {
                        hasNewChatEvidence = true
                    } else if let before, let after {
                        hasNewChatEvidence = before.identity != after.identity
                            || (before.value != after.value && after.value.isEmpty)
                    } else {
                        hasNewChatEvidence = false
                    }

                    self.sendKey(keyCode: 9, flags: .maskCommand) // ⌘V
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) { [weak self] in
                        guard let self, self.isCurrent(token) else { return }
                        guard self.isFrontmost(target) else {
                            completion(.pastedNeedsReview)
                            return
                        }

                        let focusedAfterPaste = self.focusedTextState()
                        let pasteVerified = PasteVerification.isExpectedPaste(
                            before: before?.value,
                            after: focusedAfterPaste?.value,
                            expected: expectedPasteText
                        )
                        if AutoSendPolicy.shouldPressReturn(
                            targetAllowsAutoSend: target.allowsAutoSend,
                            hasNewChatEvidence: hasNewChatEvidence,
                            pasteVerified: pasteVerified
                        ) {
                            self.sendKey(keyCode: 36) // Return only after verification
                            completion(.sent)
                        } else {
                            completion(.pastedNeedsReview)
                        }
                    }
                }
            }
        }
    }

    private func isCurrent(_ token: Int) -> Bool {
        token == generation
    }

    private func isFrontmost(_ target: AppRuntimeTarget) -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication else { return false }
        if let expected = target.bundleIdentifier, !expected.isEmpty {
            return front.bundleIdentifier == expected
        }
        return front.localizedName == target.name
    }

    private func waitForFrontmost(
        target: AppRuntimeTarget,
        deadline: Date,
        completion: @escaping (Bool) -> Void
    ) {
        if isFrontmost(target) {
            completion(true)
            return
        }
        if Date() >= deadline {
            completion(false)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) { [weak self] in
            self?.waitForFrontmost(target: target, deadline: deadline, completion: completion)
        }
    }

    private func waitForFocusedText(
        target: AppRuntimeTarget,
        deadline: Date,
        completion: @escaping (FocusedTextState?) -> Void
    ) {
        guard isFrontmost(target) else {
            completion(nil)
            return
        }
        let state = focusedTextState()
        if state != nil || Date() >= deadline {
            completion(state)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) { [weak self] in
            self?.waitForFocusedText(target: target, deadline: deadline, completion: completion)
        }
    }

    private func focusedTextState() -> FocusedTextState? {
        let systemWide = AXUIElementCreateSystemWide()
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focusedRef
        ) == .success, let focusedRef else {
            return nil
        }

        let element = focusedRef as! AXUIElement
        var roleRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef) == .success,
              let role = roleRef as? String else {
            return nil
        }
        let editableRoles: Set<String> = [
            kAXTextAreaRole as String,
            kAXTextFieldRole as String,
            kAXComboBoxRole as String
        ]
        guard editableRoles.contains(role) else { return nil }

        var valueRef: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef)
        let value = (valueRef as? String) ?? ""
        return FocusedTextState(identity: CFHash(element), value: value)
    }

    private func sendKey(keyCode: CGKeyCode, flags: CGEventFlags = []) {
        let source = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return
        }
        down.flags = flags
        up.flags = flags
        down.post(tap: .cghidEventTap)
        usleep(25_000)
        up.post(tap: .cghidEventTap)
    }
}

enum AutoSend {
    private static let controller = AutoSendController()

    static func hasAccessibility() -> Bool { AXIsProcessTrusted() }

    static func promptAccessibilityIfNeeded() -> Bool {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(opts)
    }

    static func run(
        target: AppRuntimeTarget,
        expectedPasteText: String,
        completion: @escaping (AutoSendOutcome) -> Void
    ) {
        controller.run(
            target: target,
            expectedPasteText: expectedPasteText,
            completion: completion
        )
    }

    static func cancelPending() {
        controller.cancel()
    }
}
