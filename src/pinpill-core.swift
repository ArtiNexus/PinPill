import Foundation
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Vision

// MARK: - Frontmost Context Reader

func readFrontmostContext() -> SourceInfo {
    let frontApp = NSWorkspace.shared.frontmostApplication
    let appName = frontApp?.localizedName ?? "Unknown"
    let bundleId = frontApp?.bundleIdentifier
    let pid = frontApp?.processIdentifier
    var windowTitle: String? = nil

    if let pid = pid,
       let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
        for win in windowList {
            guard let ownerPID = win[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID == pid,
                  let layer = win[kCGWindowLayer as String] as? Int,
                  layer == 0 else { continue }
            if let name = win[kCGWindowName as String] as? String, !name.trimmingCharacters(in: .whitespaces).isEmpty {
                windowTitle = name
                break
            }
        }
    }
    return SourceInfo(app: appName, bundleId: bundleId, windowTitle: windowTitle, url: nil)
}

// MARK: - Vision OCR (Apple Native, Zero API Cost)

// MARK: - Image Utilities & Token Estimator

// MARK: - Universal Clipboard Formatting

// MARK: - Interactive Capture via macOS screencapture

func runInteractiveCapture(tempPath: String) -> Bool {
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    proc.arguments = ["-i", "-x", "-t", "png", tempPath]
    do {
        try proc.run()
        proc.waitUntilExit()
        return proc.terminationStatus == 0 && FileManager.default.fileExists(atPath: tempPath)
    } catch {
        return false
    }
}

// MARK: - JSON Output Helper

func printJSON<T: Encodable>(_ value: T) {
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    if let data = try? enc.encode(value), let str = String(data: data, encoding: .utf8) {
        print(str)
    }
}

func failJSON(_ message: String, code: Int32 = 1) -> Never {
    let payload: [String: String] = ["error": message]
    printJSON(payload)
    exit(code)
}

// MARK: - CLI Argument Helpers

func argValue(_ args: [String], flag: String) -> String? {
    if let idx = args.firstIndex(of: flag), idx + 1 < args.count {
        return args[idx + 1]
    }
    return nil
}

// MARK: - Main Entry

let args = Array(CommandLine.arguments.dropFirst())
let command = args.first ?? "help"

switch command {
case "context":
    printJSON(readFrontmostContext())

case "latest":
    guard let latest = CacheStore.load().first else {
        failJSON("no_captures_yet")
    }
    printJSON(latest)

case "list":
    let limit = Int(args.dropFirst().first ?? "10") ?? 10
    let items = Array(CacheStore.load().prefix(max(1, limit)))
    printJSON(items)

case "clear":
    if CacheStore.clear() {
        printJSON(["status": "cleared"])
    } else {
        failJSON("cache_clear_failed")
    }

case "copy":
    let fmt = argValue(args, flag: "--format") ?? "markdown"
    let items = CacheStore.load()
    guard !items.isEmpty else { failJSON("no_captures_yet") }
    let targetId = args.dropFirst().first.flatMap { $0.hasPrefix("--") ? nil : $0 }
    let found = targetId.flatMap { id in items.first(where: { $0.id == id }) } ?? items[0]
    let ok = pinCopyToClipboard(found, format: fmt)
    printJSON(["status": ok ? "copied" : "failed", "id": found.id, "format": fmt])

case "capture":
    let requestedMode = argValue(args, flag: "--mode") ?? "auto"
    let inputFile = argValue(args, flag: "--file")
    let clipFormat = argValue(args, flag: "--clipboard-format") ?? "markdown"
    let shouldCopy = !args.contains("--no-clipboard")

    let source = readFrontmostContext()
    let now = Date()
    let iso = ISO8601DateFormatter().string(from: now)
    let shortFmt = DateFormatter()
    shortFmt.dateFormat = "yyyyMMdd_HHmmss"
    let randSuffix = String(UUID().uuidString.prefix(4)).lowercased()
    let capId = "cap_\(shortFmt.string(from: now))_\(randSuffix)"

    let tempRawPath: String
    let isTemp: Bool
    if let f = inputFile {
        guard FileManager.default.fileExists(atPath: f) else {
            failJSON("input_file_not_found: \(f)")
        }
        tempRawPath = f
        isTemp = false
    } else {
        tempRawPath = CacheStore.imagesDir.appendingPathComponent("raw_\(capId).png").path
        isTemp = true
        guard runInteractiveCapture(tempPath: tempRawPath) else {
            failJSON("capture_cancelled")
        }
    }

    defer {
        if isTemp {
            try? FileManager.default.removeItem(atPath: tempRawPath)
        }
    }

    guard let rawCG = pinLoadCGImage(from: tempRawPath) else {
        failJSON("failed_to_decode_image")
    }

    let rawW = rawCG.width
    let rawH = rawCG.height
    let rawTokens = pinEstimateVisionTokens(width: rawW, height: rawH)
    let displayScale = Double(NSScreen.main?.backingScaleFactor ?? 2.0)

    // Level 0: Native Vision OCR + Secret Redaction
    let ocr = pinRunVisionOCR(rawCG)
    let (cleanText, redactedCount) = pinRedactSecrets(ocr.text)

    let trimmedLen = cleanText.trimmingCharacters(in: .whitespacesAndNewlines).count
    let effectiveMode = CapturePolicy.effectiveMode(
        requestedMode: requestedMode,
        confidence: ocr.confidence,
        textLength: trimmedLen
    )

    var savedPath: String? = nil
    var thumbnailPath: String? = nil
    var imageFormat: String? = nil
    var imageSizeKb: Double = 0.0
    var compactW = 0
    var compactH = 0
    var finalTokens = 0

    if effectiveMode == "hybrid" {
        let resized = pinResizeCGImage(rawCG, maxLongEdge: CapturePolicy.hybridMaxLongEdge)
        compactW = resized.width
        compactH = resized.height
        let outURL = CacheStore.imagesDir.appendingPathComponent("\(capId).jpg")
        imageSizeKb = pinWriteJPEG(resized, to: outURL, quality: CapturePolicy.hybridJPEGQuality)
        savedPath = outURL.path
        thumbnailPath = outURL.path
        imageFormat = "jpeg"
        finalTokens = pinEstimateVisionTokens(width: compactW, height: compactH)
    } else if effectiveMode == "hd_image" {
        let resized = pinResizeCGImage(rawCG, maxLongEdge: CapturePolicy.hdMaxLongEdge)
        compactW = resized.width
        compactH = resized.height
        let outURL = CacheStore.imagesDir.appendingPathComponent("\(capId).jpg")
        imageSizeKb = pinWriteJPEG(resized, to: outURL, quality: CapturePolicy.hdJPEGQuality)
        savedPath = outURL.path
        thumbnailPath = outURL.path
        imageFormat = "jpeg"
        finalTokens = pinEstimateVisionTokens(width: compactW, height: compactH)
    } else {
        // text_only: keep a small visual thumbnail for the UI without adding vision tokens
        let resized = pinResizeCGImage(rawCG, maxLongEdge: CapturePolicy.textThumbnailMaxLongEdge)
        let outURL = CacheStore.imagesDir.appendingPathComponent("\(capId)_thumb.jpg")
        _ = pinWriteJPEG(resized, to: outURL, quality: CapturePolicy.textThumbnailJPEGQuality)
        thumbnailPath = outURL.path
        finalTokens = 0
    }

    let savedTokens = max(0, rawTokens - finalTokens)

    var bundle = CaptureBundle(
        id: capId,
        timestamp: iso,
        source: source,
        region: RegionInfo(
            widthPx: rawW,
            heightPx: rawH,
            compactWidthPx: compactW,
            compactHeightPx: compactH,
            displayScale: displayScale
        ),
        extraction: ExtractionInfo(
            mode: effectiveMode,
            ocrText: cleanText,
            ocrConfidence: (ocr.confidence * 1000).rounded() / 1000,
            ocrLineCount: ocr.lineCount,
            imagePath: savedPath,
            imageFormat: imageFormat,
            imageSizeKb: (imageSizeKb * 10).rounded() / 10,
            rawEstimatedVisionTokens: rawTokens,
            estimatedVisionTokens: finalTokens,
            savedVisionTokens: savedTokens,
            redactedCount: redactedCount,
            thumbnailPath: thumbnailPath
        ),
        copiedToClipboard: false,
        clipboardFormat: nil
    )

    if shouldCopy {
        bundle.copiedToClipboard = pinCopyToClipboard(bundle, format: clipFormat)
        bundle.clipboardFormat = clipFormat
    }

    guard CacheStore.append(bundle) else {
        failJSON("cache_write_failed")
    }
    printJSON(bundle)

default:
    let usage = """
    PinPill Core CLI (M0)
    Usage:
      pinpill-core capture [--mode auto|text|hybrid|hd] [--file <path>] [--clipboard-format markdown|text|image] [--no-clipboard]
      pinpill-core latest
      pinpill-core list [limit]
      pinpill-core copy [id] [--format markdown|text|image]
      pinpill-core context
      pinpill-core clear
    """
    print(usage)
}
