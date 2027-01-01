import AppKit
import CoreGraphics
import Darwin
import Foundation
import ImageIO
import os
import UniformTypeIdentifiers
import Vision

// MARK: - Shared CaptureBundle Schema

struct SourceInfo: Codable {
    var app: String
    var bundleId: String?
    var windowTitle: String?
    var url: String?
}

struct RegionInfo: Codable {
    var widthPx: Int
    var heightPx: Int
    var compactWidthPx: Int
    var compactHeightPx: Int
    var displayScale: Double
}

struct ExtractionInfo: Codable {
    var mode: String
    var ocrText: String
    var ocrConfidence: Double
    var ocrLineCount: Int
    var imagePath: String?
    var imageFormat: String?
    var imageSizeKb: Double
    var rawEstimatedVisionTokens: Int
    var estimatedVisionTokens: Int
    var savedVisionTokens: Int
    var redactedCount: Int
    var thumbnailPath: String? = nil
}

struct CaptureBundle: Codable {
    var id: String
    var timestamp: String
    var source: SourceInfo
    var region: RegionInfo
    var extraction: ExtractionInfo
    var copiedToClipboard: Bool
    var clipboardFormat: String?
    var destination: String? = nil
}

// MARK: - Shared Capture Policy

enum CapturePolicy {
    static let autoMinConfidence = 0.88
    static let autoMinTextLength = 20
    static let hybridMaxLongEdge = 1024
    static let hybridJPEGQuality = 0.80
    static let textThumbnailMaxLongEdge = 512
    static let textThumbnailJPEGQuality = 0.72
    static let hdMaxLongEdge = 2048
    static let hdJPEGQuality = 0.90

    static func effectiveMode(requestedMode: String, confidence: Double, textLength: Int) -> String {
        switch requestedMode {
        case "text":
            return "text_only"
        case "hybrid":
            return "hybrid"
        case "hd":
            return "hd_image"
        default:
            return confidence >= autoMinConfidence && textLength >= autoMinTextLength
                ? "text_only"
                : "hybrid"
        }
    }
}

enum ScrollIndicatorMath {
    static func knobHeight(
        trackHeight: CGFloat,
        viewportHeight: CGFloat,
        contentHeight: CGFloat
    ) -> CGFloat {
        guard contentHeight > viewportHeight, trackHeight > 0 else { return 0 }
        return max(26, min(trackHeight, trackHeight * viewportHeight / contentHeight))
    }

    static func targetOrigin(
        currentOrigin: CGFloat,
        downwardDelta: CGFloat,
        trackHeight: CGFloat,
        viewportHeight: CGFloat,
        contentHeight: CGFloat
    ) -> CGFloat {
        let overflow = max(0, contentHeight - viewportHeight)
        guard overflow > 0.5 else { return 0 }
        let knob = knobHeight(
            trackHeight: trackHeight,
            viewportHeight: viewportHeight,
            contentHeight: contentHeight
        )
        let travel = max(1, trackHeight - knob)
        return min(max(0, currentOrigin + downwardDelta * overflow / travel), overflow)
    }
}

enum SelectionRectMath {
    enum Direction {
        case left
        case right
        case up
        case down
    }

    static func adjust(
        rect: CGRect,
        within bounds: CGRect,
        direction: Direction,
        resize: Bool,
        step: CGFloat
    ) -> CGRect {
        var next = rect
        switch direction {
        case .left:
            if resize {
                next.size.width = max(12, next.size.width - step)
            } else {
                next.origin.x -= step
            }
        case .right:
            if resize {
                next.size.width = min(bounds.maxX - next.minX, next.size.width + step)
            } else {
                next.origin.x += step
            }
        case .down:
            if resize {
                next.size.height = max(12, next.size.height - step)
            } else {
                next.origin.y -= step
            }
        case .up:
            if resize {
                next.size.height = min(bounds.maxY - next.minY, next.size.height + step)
            } else {
                next.origin.y += step
            }
        }
        next.origin.x = min(max(bounds.minX, next.origin.x), max(bounds.minX, bounds.maxX - next.width))
        next.origin.y = min(max(bounds.minY, next.origin.y), max(bounds.minY, bounds.maxY - next.height))
        return next
    }
}

enum AutoSendPolicy {
    private static let approvalPrefix = "pinpill.autoSendApproved."

    static func shouldPressReturn(
        targetAllowsAutoSend: Bool,
        hasNewChatEvidence: Bool,
        pasteVerified: Bool
    ) -> Bool {
        targetAllowsAutoSend && hasNewChatEvidence && pasteVerified
    }

    static func isUserApproved(for actionRawValue: String, defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: approvalPrefix + actionRawValue)
    }

    static func setUserApproved(
        _ approved: Bool,
        for actionRawValue: String,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(approved, forKey: approvalPrefix + actionRawValue)
    }
}

enum OnboardingState {
    static let completedKey = "pinpill.onboarding.v1.completed"

    static func shouldPresent(
        defaults: UserDefaults = .standard,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> Bool {
        if environment["PINPILL_FORCE_ONBOARDING"] == "1" {
            return true
        }
        return !defaults.bool(forKey: completedKey)
    }

    static func markCompleted(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: completedKey)
    }
}

enum FirstUseHints {
    static let textOnlyThumbnailKey = "pinpill.hint.textOnlyThumbnailShown"

    static func consumeTextOnlyThumbnailHint(defaults: UserDefaults = .standard) -> Bool {
        guard !defaults.bool(forKey: textOnlyThumbnailKey) else { return false }
        defaults.set(true, forKey: textOnlyThumbnailKey)
        return true
    }
}

enum PasteVerification {
    private static func compact(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\r\n", with: "\n")
            .filter { !$0.isWhitespace }
    }

    static func isExpectedPaste(before: String?, after: String?, expected: String) -> Bool {
        guard let after, after != (before ?? "") else { return false }
        let expected = expected.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !expected.isEmpty else { return true }

        let normalizedAfter = after.replacingOccurrences(of: "\r\n", with: "\n")
        if normalizedAfter.contains(expected) { return true }

        let compactAfter = compact(after)
        if expected.count > 24 {
            let head = String(expected.prefix(24))
            let tail = String(expected.suffix(24))
            return compactAfter.contains(compact(head))
                || compactAfter.contains(compact(tail))
        }
        return compactAfter.contains(compact(expected))
    }
}

// MARK: - Shared Rolling Cache Store

enum CoreLog {
    static let storage = Logger(subsystem: "com.pinpill.app", category: "storage")
    static let capture = Logger(subsystem: "com.pinpill.app", category: "capture")
}

enum CacheStore {
    static let maxEntries = 20
    static let rootDir: URL = {
        let base: URL
        if let override = ProcessInfo.processInfo.environment["PINPILL_CACHE_DIR"],
           !override.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            base = URL(fileURLWithPath: override, isDirectory: true)
        } else {
            base = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".cache/pinpill", isDirectory: true)
        }
        do {
            try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: base.path)
        } catch {
            CoreLog.storage.error("cache_root_create_failed path=\(base.path, privacy: .public) error=\(error.localizedDescription, privacy: .public)")
        }
        return base
    }()

    static let imagesDir: URL = {
        let dir = rootDir.appendingPathComponent("images", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
        } catch {
            CoreLog.storage.error("cache_images_create_failed error=\(error.localizedDescription, privacy: .public)")
        }
        return dir
    }()

    static let indexFile: URL = rootDir.appendingPathComponent("index.json")
    private static let lockFile: URL = rootDir.appendingPathComponent(".index.lock")

    struct LoadResult {
        let items: [CaptureBundle]
        let warning: String?
    }

    static func load() -> [CaptureBundle] {
        loadWithStatus().items
    }

    static func loadWithStatus() -> LoadResult {
        withFileLock(exclusive: false) {
            loadUnlockedResult()
        }
    }

    @discardableResult
    static func save(_ items: [CaptureBundle]) -> Bool {
        withFileLock(exclusive: true) {
            saveUnlocked(items)
        }
    }

    @discardableResult
    static func append(_ bundle: CaptureBundle) -> Bool {
        withFileLock(exclusive: true) {
            let loadResult = loadUnlockedResult()
            guard loadResult.warning == nil else {
                CoreLog.storage.error("cache_append_refused reason=corrupt_index")
                return false
            }
            var items = loadResult.items
            items.insert(bundle, at: 0)
            if items.count > maxEntries {
                for old in items.suffix(from: maxEntries) {
                    removeVisualFiles(for: old)
                }
                items = Array(items.prefix(maxEntries))
            }
            return saveUnlocked(items)
        }
    }

    @discardableResult
    static func remove(id: String) -> Bool {
        withFileLock(exclusive: true) {
            let loadResult = loadUnlockedResult()
            guard loadResult.warning == nil else {
                CoreLog.storage.error("cache_remove_refused reason=corrupt_index")
                return false
            }
            var items = loadResult.items
            guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
            let removed = items.remove(at: index)
            removeVisualFiles(for: removed)
            return saveUnlocked(items)
        }
    }

    private static func removeVisualFiles(for bundle: CaptureBundle) {
        let paths = Set([bundle.extraction.imagePath, bundle.extraction.thumbnailPath].compactMap { $0 })
        for path in paths {
            guard isManagedVisualPath(path) else {
                CoreLog.storage.error("cache_remove_refused_unmanaged_path path=\(path, privacy: .public)")
                continue
            }
            if FileManager.default.fileExists(atPath: path) {
                do {
                    try FileManager.default.removeItem(atPath: path)
                } catch CocoaError.fileNoSuchFile {
                    // Already removed: safe to ignore.
                } catch {
                    CoreLog.storage.error("cache_remove_image_failed path=\(path, privacy: .public) error=\(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    static func isManagedVisualPath(_ path: String) -> Bool {
        let candidate = URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath()
        let root = imagesDir.standardizedFileURL.resolvingSymlinksInPath()
        return candidate.path.hasPrefix(root.path + "/")
    }

    @discardableResult
    static func updateDestination(id: String, destination: String) -> Bool {
        withFileLock(exclusive: true) {
            let loadResult = loadUnlockedResult()
            guard loadResult.warning == nil,
                  let index = loadResult.items.firstIndex(where: { $0.id == id }) else {
                return false
            }
            var items = loadResult.items
            items[index].destination = destination
            return saveUnlocked(items)
        }
    }

    @discardableResult
    static func clear() -> Bool {
        withFileLock(exclusive: true) {
            let fileManager = FileManager.default
            var ok = true
            do {
                let files = try fileManager.contentsOfDirectory(at: imagesDir, includingPropertiesForKeys: nil)
                for file in files {
                    do {
                        try fileManager.removeItem(at: file)
                    } catch {
                        ok = false
                        CoreLog.storage.error("cache_clear_image_failed file=\(file.lastPathComponent, privacy: .public) error=\(error.localizedDescription, privacy: .public)")
                    }
                }
            } catch {
                ok = false
                CoreLog.storage.error("cache_clear_list_failed error=\(error.localizedDescription, privacy: .public)")
            }
            if fileManager.fileExists(atPath: indexFile.path) {
                do {
                    try fileManager.removeItem(at: indexFile)
                } catch {
                    ok = false
                    CoreLog.storage.error("cache_clear_index_failed error=\(error.localizedDescription, privacy: .public)")
                }
            }
            return ok
        }
    }

    private static func loadUnlocked() -> [CaptureBundle] {
        loadUnlockedResult().items
    }

    private static func loadUnlockedResult() -> LoadResult {
        guard FileManager.default.fileExists(atPath: indexFile.path) else {
            return LoadResult(items: [], warning: nil)
        }
        do {
            let data = try Data(contentsOf: indexFile)
            let items = try JSONDecoder().decode([CaptureBundle].self, from: data)
            return LoadResult(items: items, warning: nil)
        } catch {
            CoreLog.storage.error("cache_load_failed error=\(error.localizedDescription, privacy: .public)")
            return LoadResult(
                items: [],
                warning: "最近截图索引损坏，原文件已保留，请查看日志或手动恢复"
            )
        }
    }

    @discardableResult
    private static func saveUnlocked(_ items: [CaptureBundle]) -> Bool {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(items)
            try data.write(to: indexFile, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: indexFile.path)
            return true
        } catch {
            CoreLog.storage.error("cache_save_failed error=\(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private static func withFileLock<T>(exclusive: Bool, _ body: () -> T) -> T {
        let fd = lockFile.withUnsafeFileSystemRepresentation { path -> Int32 in
            guard let path else { return -1 }
            return open(path, O_CREAT | O_RDWR, 0o600)
        }
        guard fd >= 0 else {
            CoreLog.storage.error("cache_lock_open_failed")
            return body()
        }
        defer {
            _ = flock(fd, LOCK_UN)
            close(fd)
        }
        if flock(fd, exclusive ? LOCK_EX : LOCK_SH) != 0 {
            CoreLog.storage.error("cache_lock_acquire_failed errno=\(errno)")
        }
        return body()
    }
}

// MARK: - Shared Titles & Relative Time

func smartTitle(for bundle: CaptureBundle) -> String {
    let firstOCRLine = bundle.extraction.ocrText
        .split(whereSeparator: { $0.isNewline })
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .first(where: { !$0.isEmpty }) ?? ""

    let app = bundle.source.app.trimmingCharacters(in: .whitespacesAndNewlines)
    let isUnknown = app.isEmpty || app.lowercased() == "unknown"

    if !isUnknown {
        if let title = bundle.source.windowTitle, !title.trimmingCharacters(in: .whitespaces).isEmpty {
            return "\(app) · \(title)"
        }
        if !firstOCRLine.isEmpty {
            return "\(app) · \(String(firstOCRLine.prefix(24)))"
        }
        return app
    }
    if !firstOCRLine.isEmpty {
        return String(firstOCRLine.prefix(28))
    }
    return "划选切片 \(bundle.id.suffix(4))"
}

func relativeTimeLabel(for timestamp: String, now: Date = Date()) -> String {
    let parser = ISO8601DateFormatter()
    guard let date = parser.date(from: timestamp) else { return "刚刚" }
    let seconds = max(0, now.timeIntervalSince(date))
    if seconds < 60 { return "刚刚" }
    if seconds < 3600 { return "\(Int(seconds / 60)) 分钟前" }
    if seconds < 86400 { return "\(Int(seconds / 3600)) 小时前" }
    if seconds < 172800 { return "昨天" }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.dateFormat = "MM-dd"
    return formatter.string(from: date)
}

func recentMeta(for bundle: CaptureBundle, now: Date = Date(), calendar: Calendar = .current) -> String {
    let parser = ISO8601DateFormatter()
    guard let date = parser.date(from: bundle.timestamp) else { return "刚刚" }

    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.calendar = calendar
    formatter.timeZone = calendar.timeZone
    if calendar.isDate(date, inSameDayAs: now) {
        formatter.dateFormat = "HH:mm"
    } else if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
        formatter.dateFormat = "MM-dd HH:mm"
    } else {
        formatter.dateFormat = "yy-MM-dd HH:mm"
    }
    return formatter.string(from: date)
}

// MARK: - Shared Redaction & OCR

func pinRedactSecrets(_ text: String) -> (String, Int) {
    let patterns = [
        #"sk-[A-Za-z0-9_\-]{20,}"#,
        #"ghp_[A-Za-z0-9]{20,}"#,
        #"gho_[A-Za-z0-9]{20,}"#,
        #"AKIA[0-9A-Z]{16}"#,
        #"Bearer\s+[A-Za-z0-9\-._~+/]+=*"#,
        #"AIza[0-9A-Za-z_\-]{30,}"#
    ]
    var result = text
    var count = 0
    for pattern in patterns {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { continue }
        let range = NSRange(result.startIndex..., in: result)
        let matches = regex.numberOfMatches(in: result, options: [], range: range)
        if matches > 0 {
            count += matches
            result = regex.stringByReplacingMatches(
                in: result,
                options: [],
                range: range,
                withTemplate: "[REDACTED]"
            )
        }
    }
    return (result, count)
}

struct OCRResult {
    var text: String
    var confidence: Double
    var lineCount: Int
}

func pinRunVisionOCR(_ cgImage: CGImage) -> OCRResult {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]

    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
    do {
        try handler.perform([request])
    } catch {
        CoreLog.capture.error("ocr_failed error=\(error.localizedDescription, privacy: .public)")
        return OCRResult(text: "", confidence: 0, lineCount: 0)
    }
    guard let observations = request.results, !observations.isEmpty else {
        return OCRResult(text: "", confidence: 0, lineCount: 0)
    }

    var lines: [String] = []
    var confidenceSum = 0.0
    for observation in observations {
        if let candidate = observation.topCandidates(1).first {
            lines.append(candidate.string)
            confidenceSum += Double(candidate.confidence)
        }
    }
    let average = lines.isEmpty ? 0 : confidenceSum / Double(lines.count)
    return OCRResult(
        text: lines.joined(separator: "\n"),
        confidence: average,
        lineCount: lines.count
    )
}

// MARK: - Shared Image Utilities

func pinEstimateVisionTokens(width: Int, height: Int) -> Int {
    guard width > 0, height > 0 else { return 0 }
    let scale = min(1.0, 2048.0 / Double(max(width, height)))
    let scaledWidth = max(1, Int((Double(width) * scale).rounded()))
    let scaledHeight = max(1, Int((Double(height) * scale).rounded()))
    let tilesX = Int(ceil(Double(scaledWidth) / 512.0))
    let tilesY = Int(ceil(Double(scaledHeight) / 512.0))
    return (tilesX * tilesY * 170) + 85
}

func pinResizeCGImage(_ image: CGImage, maxLongEdge: Int) -> CGImage {
    let longEdge = max(image.width, image.height)
    guard longEdge > maxLongEdge else { return image }
    let ratio = Double(maxLongEdge) / Double(longEdge)
    let width = max(1, Int((Double(image.width) * ratio).rounded()))
    let height = max(1, Int((Double(image.height) * ratio).rounded()))
    let colorSpace = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        return image
    }
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage() ?? image
}

func pinWriteJPEG(_ image: CGImage, to url: URL, quality: Double) -> Double {
    guard let destination = CGImageDestinationCreateWithURL(
        url as CFURL,
        UTType.jpeg.identifier as CFString,
        1,
        nil
    ) else {
        CoreLog.capture.error("jpeg_destination_failed path=\(url.path, privacy: .public)")
        return 0
    }
    let options = [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
    CGImageDestinationAddImage(destination, image, options)
    guard CGImageDestinationFinalize(destination) else {
        CoreLog.capture.error("jpeg_finalize_failed path=\(url.path, privacy: .public)")
        return 0
    }
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    let bytes = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
    return Double(bytes) / 1024.0
}

func pinLoadCGImage(from path: String) -> CGImage? {
    let url = URL(fileURLWithPath: path)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
}

// MARK: - Shared Clipboard Formatting

func pinFormatClipboardMarkdown(_ bundle: CaptureBundle) -> String {
    var parts: [String] = []
    let titlePart = bundle.source.windowTitle.map { " · \($0)" } ?? ""
    parts.append("> **[PinPill 划选上下文]** `\(bundle.source.app)`\(titlePart) | 模式: `\(bundle.extraction.mode)` | 省视觉 Token: **\(bundle.extraction.savedVisionTokens)**")
    if !bundle.extraction.ocrText.isEmpty {
        parts.append("")
        parts.append("```text")
        parts.append(bundle.extraction.ocrText)
        parts.append("```")
    }
    if let imagePath = bundle.extraction.imagePath {
        parts.append("")
        parts.append("图像缓存: `\(URL(fileURLWithPath: imagePath).lastPathComponent)` (\(String(format: "%.1f", bundle.extraction.imageSizeKb)) KB, \(bundle.region.compactWidthPx)×\(bundle.region.compactHeightPx))")
    }
    if bundle.extraction.redactedCount > 0 {
        parts.append("安全脱敏: 已自动遮蔽 \(bundle.extraction.redactedCount) 处疑似密钥/Token 文字（图片未脱敏）")
    }
    return parts.joined(separator: "\n")
}

func pinCopyToClipboard(_ bundle: CaptureBundle, format: String) -> Bool {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    switch format {
    case "text":
        return pasteboard.setString(bundle.extraction.ocrText, forType: .string)
    case "image":
        if let path = bundle.extraction.imagePath ?? bundle.extraction.thumbnailPath,
           let image = NSImage(contentsOfFile: path) {
            return pasteboard.writeObjects([image])
        }
        return pasteboard.setString(pinFormatClipboardMarkdown(bundle), forType: .string)
    default:
        return pasteboard.setString(pinFormatClipboardMarkdown(bundle), forType: .string)
    }
}
