import Foundation
import AppKit

private var passed = 0
private var failed = 0

private func expect(_ condition: @autoclosure () -> Bool, _ name: String) {
    if condition() {
        passed += 1
        print("PASS  \(name)")
    } else {
        failed += 1
        print("FAIL  \(name)")
    }
}

private func relativeLuminance(_ color: NSColor) -> CGFloat {
    let c = color.usingColorSpace(.sRGB)!
    func linear(_ value: CGFloat) -> CGFloat {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(c.redComponent) + 0.7152 * linear(c.greenComponent) + 0.0722 * linear(c.blueComponent)
}

private func contrastRatio(_ a: NSColor, _ b: NSColor) -> CGFloat {
    let la = relativeLuminance(a)
    let lb = relativeLuminance(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}

private func sampleBundle(
    id: String = "cap_test_abcd",
    timestamp: String = "2026-12-30T00:00:00Z",
    app: String = "PinPill",
    title: String? = "测试窗口",
    ocr: String = "第一行文字\n第二行",
    mode: String = "text_only"
) -> CaptureBundle {
    CaptureBundle(
        id: id,
        timestamp: timestamp,
        source: SourceInfo(app: app, bundleId: "test.bundle", windowTitle: title, url: nil),
        region: RegionInfo(
            widthPx: 100,
            heightPx: 80,
            compactWidthPx: 100,
            compactHeightPx: 80,
            displayScale: 2
        ),
        extraction: ExtractionInfo(
            mode: mode,
            ocrText: ocr,
            ocrConfidence: 0.95,
            ocrLineCount: 2,
            imagePath: nil,
            imageFormat: nil,
            imageSizeKb: 0,
            rawEstimatedVisionTokens: 255,
            estimatedVisionTokens: 0,
            savedVisionTokens: 255,
            redactedCount: 0
        ),
        copiedToClipboard: true,
        clipboardFormat: "markdown"
    )
}

// Redaction
let secretText = """
key sk-abcdefghijklmnopqrstuvwxyz123456
token ghp_abcdefghijklmnopqrstuvwxyz
auth Bearer abcdef123456._-+
"""
let redacted = pinRedactSecrets(secretText)
expect(redacted.0.contains("[REDACTED]"), "redaction replaces recognized secrets")
expect(!redacted.0.contains("sk-abcdefghijklmnopqrstuvwxyz123456"), "OpenAI-style key is removed")
expect(!redacted.0.contains("ghp_abcdefghijklmnopqrstuvwxyz"), "GitHub token is removed")
expect(redacted.1 == 3, "redaction reports exact match count")

// Smart title
expect(
    smartTitle(for: sampleBundle()) == "PinPill · 测试窗口",
    "smart title prefers app and window title"
)
expect(
    smartTitle(for: sampleBundle(title: nil, ocr: "仅有一行 OCR")) == "PinPill · 仅有一行 OCR",
    "smart title falls back to OCR"
)
expect(
    smartTitle(for: sampleBundle(app: "Unknown", title: nil, ocr: "未知来源标题")) == "未知来源标题",
    "smart title handles unknown app"
)
expect(
    smartTitle(for: sampleBundle(app: "Unknown", title: nil, ocr: "")) == "划选切片 abcd",
    "smart title has stable final fallback"
)

// Relative time
let relativeNow = ISO8601DateFormatter().date(from: "2026-12-30T12:00:00Z")!
expect(relativeTimeLabel(for: "2026-12-30T11:59:30Z", now: relativeNow) == "刚刚", "relative time: just now")
expect(relativeTimeLabel(for: "2026-12-30T11:55:00Z", now: relativeNow) == "5 分钟前", "relative time: minutes")
expect(relativeTimeLabel(for: "2026-12-30T09:00:00Z", now: relativeNow) == "3 小时前", "relative time: hours")
expect(relativeTimeLabel(for: "2026-12-29T11:00:00Z", now: relativeNow) == "昨天", "relative time: yesterday")

var timestampCalendar = Calendar(identifier: .gregorian)
timestampCalendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
expect(
    recentMeta(
        for: sampleBundle(timestamp: "2026-12-30T06:05:00Z"),
        now: relativeNow,
        calendar: timestampCalendar
    ) == "14:05",
    "recent timestamp shows hour and minute for today"
)
expect(
    recentMeta(
        for: sampleBundle(timestamp: "2026-12-29T01:08:00Z"),
        now: relativeNow,
        calendar: timestampCalendar
    ) == "12-29 09:08",
    "recent timestamp keeps hour and minute across days"
)
expect(
    recentMeta(
        for: sampleBundle(timestamp: "2025-12-29T01:08:00Z"),
        now: relativeNow,
        calendar: timestampCalendar
    ) == "25-12-29 09:08",
    "recent timestamp includes year when older than current year"
)

// Capture policy
expect(
    CapturePolicy.effectiveMode(requestedMode: "auto", confidence: 0.88, textLength: 20) == "text_only",
    "auto mode accepts exact confidence and length threshold"
)
expect(
    CapturePolicy.effectiveMode(requestedMode: "auto", confidence: 0.879, textLength: 20) == "hybrid",
    "auto mode falls back to hybrid below confidence threshold"
)
expect(
    CapturePolicy.effectiveMode(requestedMode: "hd", confidence: 1, textLength: 100) == "hd_image",
    "explicit HD mode overrides auto funnel"
)

// Scroll indicator and keyboard selection geometry
expect(
    ScrollIndicatorMath.knobHeight(trackHeight: 300, viewportHeight: 200, contentHeight: 800) == 75,
    "slim scrollbar knob scales with the visible fraction"
)
let draggedScrollOrigin = ScrollIndicatorMath.targetOrigin(
    currentOrigin: 0,
    downwardDelta: 100,
    trackHeight: 300,
    viewportHeight: 200,
    contentHeight: 800
)
expect(
    abs(draggedScrollOrigin - 266.667) < 0.01,
    "dragging the slim scrollbar moves the viewport proportionally"
)
expect(
    ScrollIndicatorMath.targetOrigin(
        currentOrigin: 0,
        downwardDelta: -100,
        trackHeight: 300,
        viewportHeight: 200,
        contentHeight: 800
    ) == 0,
    "dragging above the top clamps the viewport origin"
)
let selectionBounds = CGRect(x: 0, y: 0, width: 600, height: 400)
let movedSelection = SelectionRectMath.adjust(
    rect: CGRect(x: 10, y: 10, width: 120, height: 80),
    within: selectionBounds,
    direction: .left,
    resize: false,
    step: 20
)
expect(movedSelection.minX == 0, "keyboard selection cannot move outside the screen")
let resizedSelection = SelectionRectMath.adjust(
    rect: CGRect(x: 10, y: 10, width: 120, height: 80),
    within: selectionBounds,
    direction: .right,
    resize: true,
    step: 20
)
expect(resizedSelection.width == 140, "Shift plus arrow adjusts keyboard selection size")

// AutoSend safety invariant: Return is possible only when every guard passes
expect(
    AutoSendPolicy.shouldPressReturn(targetAllowsAutoSend: true, hasNewChatEvidence: true, pasteVerified: true),
    "auto-send presses Return only with target permission, new-chat evidence, and paste verification"
)
expect(
    !AutoSendPolicy.shouldPressReturn(targetAllowsAutoSend: true, hasNewChatEvidence: true, pasteVerified: false),
    "auto-send never presses Return when paste cannot be verified"
)
expect(
    !AutoSendPolicy.shouldPressReturn(targetAllowsAutoSend: true, hasNewChatEvidence: false, pasteVerified: true),
    "auto-send never presses Return without new-chat evidence"
)
expect(
    !AutoSendPolicy.shouldPressReturn(targetAllowsAutoSend: false, hasNewChatEvidence: true, pasteVerified: true),
    "targets without auto-send permission stop after paste"
)
let approvalDefaults = UserDefaults(suiteName: "pinpill-approval-tests-\(ProcessInfo.processInfo.processIdentifier)")!
approvalDefaults.removePersistentDomain(forName: "pinpill-approval-tests-\(ProcessInfo.processInfo.processIdentifier)")
expect(
    !AutoSendPolicy.isUserApproved(for: "codex", defaults: approvalDefaults),
    "auto-send is disabled by default for every target"
)
AutoSendPolicy.setUserApproved(true, for: "codex", defaults: approvalDefaults)
expect(
    AutoSendPolicy.isUserApproved(for: "codex", defaults: approvalDefaults),
    "auto-send approval is stored per target"
)
approvalDefaults.removePersistentDomain(forName: "pinpill-approval-tests-\(ProcessInfo.processInfo.processIdentifier)")
let onboardingDefaults = UserDefaults(suiteName: "pinpill-onboarding-tests-\(ProcessInfo.processInfo.processIdentifier)")!
onboardingDefaults.removePersistentDomain(forName: "pinpill-onboarding-tests-\(ProcessInfo.processInfo.processIdentifier)")
expect(
    OnboardingState.shouldPresent(defaults: onboardingDefaults, environment: [:]),
    "first-run guide is shown until completed"
)
OnboardingState.markCompleted(defaults: onboardingDefaults)
expect(
    !OnboardingState.shouldPresent(defaults: onboardingDefaults, environment: [:]),
    "first-run guide stays dismissed after completion"
)
expect(
    OnboardingState.shouldPresent(
        defaults: onboardingDefaults,
        environment: ["PINPILL_FORCE_ONBOARDING": "1"]
    ),
    "preview environment can force the first-run guide"
)
onboardingDefaults.removePersistentDomain(forName: "pinpill-onboarding-tests-\(ProcessInfo.processInfo.processIdentifier)")
let hintDefaults = UserDefaults(suiteName: "pinpill-first-hint-tests-\(ProcessInfo.processInfo.processIdentifier)")!
hintDefaults.removePersistentDomain(forName: "pinpill-first-hint-tests-\(ProcessInfo.processInfo.processIdentifier)")
expect(
    FirstUseHints.consumeTextOnlyThumbnailHint(defaults: hintDefaults),
    "text-only thumbnail explanation is shown on first use"
)
expect(
    !FirstUseHints.consumeTextOnlyThumbnailHint(defaults: hintDefaults),
    "text-only thumbnail explanation is not repeated on every capture"
)
hintDefaults.removePersistentDomain(forName: "pinpill-first-hint-tests-\(ProcessInfo.processInfo.processIdentifier)")
let pasteExpectation = "PinPill synthetic paste verification payload with unique ending"
expect(
    PasteVerification.isExpectedPaste(
        before: "",
        after: pasteExpectation,
        expected: pasteExpectation
    ),
    "paste verification accepts the expected pasted content"
)
expect(
    !PasteVerification.isExpectedPaste(
        before: pasteExpectation,
        after: pasteExpectation,
        expected: pasteExpectation
    ),
    "paste verification rejects unchanged input"
)
expect(
    !PasteVerification.isExpectedPaste(
        before: "old",
        after: "unrelated text",
        expected: pasteExpectation
    ),
    "paste verification rejects unrelated text"
)

// Theme: action, enabled and danger roles stay legible and semantically separate
expect(
    contrastRatio(PinPillTheme.amberInk, PinPillTheme.amber) >= 7.0,
    "theme primary action meets 7:1 contrast"
)
expect(
    contrastRatio(PinPillTheme.danger, PinPillTheme.panel) >= 5.0,
    "theme danger text meets 5:1 contrast on panel"
)
expect(
    contrastRatio(PinPillTheme.subtleInk, PinPillTheme.list) >= 4.5,
    "theme tertiary text meets 4.5:1 contrast on lists"
)
expect(
    contrastRatio(PinPillTheme.dangerFill, PinPillTheme.dangerOn) >= 5.0,
    "theme badge meets 5:1 contrast"
)
expect(
    contrastRatio(PinPillTheme.amberSwitch, PinPillTheme.warmWhite) >= 3.0,
    "theme enabled switch knob meets 3:1 contrast"
)
expect(
    !PinPillTheme.amberSwitch.isEqual(PinPillTheme.danger),
    "theme enabled and destructive roles use different colors"
)
expect(
    contrastRatio(PinPillTheme.iconPearl, PinPillTheme.group) >= 7.0,
    "theme pearl icons stand out on graphite surfaces"
)
expect(
    PinPillTheme.toastAmber.isEqual(PinPillTheme.amber),
    "task result toast uses the primary bright orange"
)
expect(
    contrastRatio(.black, PinPillTheme.toastAmber) >= 7.0,
    "regular black task result text meets 7:1 contrast on bright orange"
)
expect(
    PinPillTheme.primaryActionForeground(increaseContrast: false).isEqual(NSColor.white),
    "default primary action keeps the requested white label"
)
expect(
    contrastRatio(
        PinPillTheme.primaryActionForeground(increaseContrast: true),
        PinPillTheme.amber
    ) >= 7.0,
    "increased-contrast primary action switches to a 7:1 dark label"
)
expect(
    contrastRatio(.white, PinPillTheme.toastSuccess) >= 3.0,
    "success circle keeps the white check legible"
)
expect(
    contrastRatio(.white, PinPillTheme.toastWarning) >= 3.0,
    "warning circle keeps the white mark legible"
)
expect(
    contrastRatio(.white, PinPillTheme.toastError) >= 3.0,
    "error circle keeps the white cross legible"
)
expect(
    PinPillCursor.brandPointerImage.size == NSSize(width: 32, height: 32),
    "brand pointer cursor uses a 32 pt canvas"
)
expect(
    PinPillCursor.brandPointerImage.tiffRepresentation != nil,
    "brand pointer cursor renders"
)
expect(
    PinPillCursor.brandPointer.hotSpot == PinPillCursor.hotSpot,
    "brand pointer hotspot sits at the top-left tip"
)
expect(
    PinPillNotificationStyle.height == 27
        && PinPillNotificationStyle.cornerRadius == 13.5,
    "compact notification uses a 27 pt capsule"
)
expect(
    abs(PinPillNotificationStyle.font.pointSize - 10.7) < 0.01,
    "compact notification uses 10.7 pt text"
)
expect(
    PinPillNotificationStyle.iconSize == 16
        && PinPillNotificationStyle.leftInset == 9
        && PinPillNotificationStyle.iconTextGap == 6
        && PinPillNotificationStyle.rightInset == 12,
    "compact notification spacing matches the HTML reference"
)
expect(
    PinPillNotificationStyle.statusIcon(for: .success).tiffRepresentation != nil,
    "compact notification status icon renders"
)
expect(
    PinPillBadgeMetrics.displayText(for: 7) == "7"
        && PinPillBadgeMetrics.diameter(for: 7) == 13,
    "single-digit inbox badge stays a compact circle"
)
expect(
    PinPillBadgeMetrics.displayText(for: 42) == "42"
        && PinPillBadgeMetrics.diameter(for: 42) == 15,
    "two-digit inbox badge grows as a circle instead of a capsule"
)
expect(
    PinPillBadgeMetrics.displayText(for: 128) == "99+"
        && PinPillBadgeMetrics.diameter(for: 128) == 17,
    "large inbox counts cap at 99+ inside a circular badge"
)

// JSON round trip & markdown
let original = sampleBundle()
do {
    let data = try JSONEncoder().encode(original)
    let decoded = try JSONDecoder().decode(CaptureBundle.self, from: data)
    expect(decoded.id == original.id && decoded.extraction.ocrText == original.extraction.ocrText, "CaptureBundle JSON round trip")
    let markdown = pinFormatClipboardMarkdown(decoded)
    expect(markdown.contains("PinPill 划选上下文"), "clipboard markdown has product header")
    expect(markdown.contains("第一行文字"), "clipboard markdown contains OCR")
    expect(markdown.contains("255"), "clipboard markdown contains token savings")
} catch {
    expect(false, "CaptureBundle JSON round trip threw: \(error)")
}

// Local user-data stores: isolation, permissions, and basic persistence
let localDataRoot = FileManager.default.temporaryDirectory
    .appendingPathComponent("pinpill-local-tests-\(ProcessInfo.processInfo.processIdentifier)", isDirectory: true)
try? FileManager.default.removeItem(at: localDataRoot)
setenv("PINPILL_DATA_DIR", localDataRoot.path, 1)
expect(InboxStore.add(original) == 1, "inbox writes one capture")
expect(InboxStore.load().first?.id == original.id, "inbox reloads saved capture")
let newerInboxCapture = sampleBundle(
    id: "cap_inbox_newer",
    timestamp: "2026-12-31T12:00:00Z"
)
expect(InboxStore.add(newerInboxCapture) == 2, "inbox accepts a newer capture")
expect(
    InboxStore.loadNewestFirst().map(\.id) == [newerInboxCapture.id, original.id],
    "inbox displays newest capture first"
)
let inboxPermissions = (try? FileManager.default.attributesOfItem(atPath: InboxStore.indexFile.path)[.posixPermissions] as? NSNumber)?.intValue
expect(inboxPermissions == 0o600, "inbox index is written with owner-only permissions")
expect(VaultStore.saveSlice(original) != nil, "local vault writes markdown slice")
if let savedSlice = VaultStore.savedSlices().first {
    expect(
        VaultStore.plainText(for: savedSlice) == original.extraction.ocrText,
        "saved favorite copies its OCR text like the inbox"
    )
}
let savedMarkdown = VaultStore.rootDir.appendingPathComponent("\(original.id).md")
let savedPermissions = (try? FileManager.default.attributesOfItem(atPath: savedMarkdown.path)[.posixPermissions] as? NSNumber)?.intValue
expect(savedPermissions == 0o600, "saved slice is written with owner-only permissions")
expect(!VaultStore.savedSlices().isEmpty, "saved slices are visible to the list UI")
expect(VaultStore.clear(), "vault clear removes saved content")
expect(VaultStore.savedSlices().isEmpty, "vault is empty after clear")
expect(
    !FileManager.default.fileExists(atPath: savedMarkdown.path),
    "vault clear removes markdown slices"
)
try Data("corrupt-inbox".utf8).write(to: InboxStore.indexFile)
expect(
    InboxStore.loadWithStatus().warning != nil,
    "corrupt inbox index exposes a visible warning"
)
expect(
    InboxStore.add(original) == nil,
    "corrupt inbox refuses new writes"
)
expect(
    (try? String(contentsOf: InboxStore.indexFile, encoding: .utf8)) == "corrupt-inbox",
    "corrupt inbox original bytes are preserved"
)
expect(InboxStore.clear(), "inbox clears isolated test data")
try? FileManager.default.removeItem(at: localDataRoot)

// CacheStore creation, rolling limit, ordering, and corruption handling
let testRoot = FileManager.default.temporaryDirectory
    .appendingPathComponent("pinpill-core-tests-\(ProcessInfo.processInfo.processIdentifier)", isDirectory: true)
try? FileManager.default.removeItem(at: testRoot)
setenv("PINPILL_CACHE_DIR", testRoot.path, 1)

for index in 0..<25 {
    let item = sampleBundle(id: "cap_\(index)", ocr: "item \(index)")
    _ = CacheStore.append(item)
}
let stored = CacheStore.load()
expect(stored.count == CacheStore.maxEntries, "cache keeps rolling maximum")
expect(stored.first?.id == "cap_24", "cache stores newest entry first")
expect(stored.last?.id == "cap_5", "cache evicts oldest entries")
expect(CacheStore.remove(id: "cap_24"), "cache removes one item by id")
expect(CacheStore.load().count == CacheStore.maxEntries - 1, "cache count decreases after single removal")
expect(CacheStore.load().first?.id == "cap_23", "cache preserves order after single removal")
expect(!CacheStore.remove(id: "missing"), "cache reports missing id without corrupting state")

try Data("not-json".utf8).write(to: CacheStore.indexFile)
expect(CacheStore.load().isEmpty, "corrupt cache index returns empty instead of crashing")
expect(
    CacheStore.loadWithStatus().warning != nil,
    "corrupt cache index exposes a visible warning"
)
expect(
    !CacheStore.append(sampleBundle(id: "cap_should_not_write")),
    "corrupt cache refuses append instead of overwriting recoverable data"
)
expect(
    (try? String(contentsOf: CacheStore.indexFile, encoding: .utf8)) == "not-json",
    "corrupt cache original bytes are preserved"
)
expect(CacheStore.save([original]), "cache recovers by atomically saving valid JSON")
expect(CacheStore.load().first?.id == original.id, "cache reloads recovered JSON")
expect(
    CacheStore.updateDestination(id: original.id, destination: "obsidian"),
    "cache records the routed destination"
)
expect(
    CacheStore.load().first?.destination == "obsidian",
    "cache exposes the routed destination for the recent list"
)
let thumbnailURL = CacheStore.imagesDir.appendingPathComponent("thumbnail-cleanup-test.jpg")
try Data([0xFF, 0xD8, 0xFF, 0xD9]).write(to: thumbnailURL)
var thumbnailBundle = original
thumbnailBundle.id = "cap_thumbnail_cleanup"
thumbnailBundle.extraction.thumbnailPath = thumbnailURL.path
_ = CacheStore.append(thumbnailBundle)
expect(CacheStore.remove(id: thumbnailBundle.id), "cache removes an item with a text thumbnail")
expect(!FileManager.default.fileExists(atPath: thumbnailURL.path), "cache removes text thumbnails on eviction")
let outsideURL = FileManager.default.temporaryDirectory
    .appendingPathComponent("pinpill-outside-\(ProcessInfo.processInfo.processIdentifier).jpg")
try Data([0xFF, 0xD8, 0xFF, 0xD9]).write(to: outsideURL)
var outsideBundle = original
outsideBundle.id = "cap_outside_path"
outsideBundle.extraction.thumbnailPath = outsideURL.path
_ = CacheStore.save([outsideBundle])
expect(CacheStore.remove(id: outsideBundle.id), "cache can remove an item with an unmanaged path")
expect(
    FileManager.default.fileExists(atPath: outsideURL.path),
    "cache never deletes files outside its managed image directory"
)
try? FileManager.default.removeItem(at: outsideURL)
let cachePermissions = (try? FileManager.default.attributesOfItem(atPath: CacheStore.indexFile.path)[.posixPermissions] as? NSNumber)?.intValue
expect(cachePermissions == 0o600, "cache index is written with owner-only permissions")
expect(CacheStore.clear(), "cache clear reports success")
expect(CacheStore.load().isEmpty, "cache is empty after clear")

try? FileManager.default.removeItem(at: testRoot)

print("")
print("RESULT passed=\(passed) failed=\(failed)")
exit(failed == 0 ? 0 : 1)
