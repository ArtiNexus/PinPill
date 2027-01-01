import Cocoa
import CoreGraphics

// MARK: - Pipeline Utilities

enum Pipeline {
    struct ProcessResult {
        let bundle: CaptureBundle
        let cached: Bool
    }

    static func readFrontmostContext() -> SourceInfo {
        let myPID = ProcessInfo.processInfo.processIdentifier
        var app = NSWorkspace.shared.frontmostApplication
        if app?.processIdentifier == myPID {
            app = NSWorkspace.shared.runningApplications.first {
                $0.activationPolicy == .regular && $0.processIdentifier != myPID && $0.isActive
            }
        }
        var appName = app?.localizedName ?? ""
        var bundleId = app?.bundleIdentifier
        var windowTitle: String? = nil

        if let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
            // Try matching target PID first
            if let pid = app?.processIdentifier {
                for win in list {
                    guard let ownerPID = win[kCGWindowOwnerPID as String] as? pid_t,
                          ownerPID == pid,
                          let layer = win[kCGWindowLayer as String] as? Int,
                          layer == 0 else { continue }
                    if let name = win[kCGWindowName as String] as? String,
                       !name.trimmingCharacters(in: .whitespaces).isEmpty {
                        windowTitle = name
                        break
                    }
                }
            }
            // Fallback: topmost normal layer-0 window not owned by us
            if appName.isEmpty || appName == "Unknown" {
                let ignored = Set(["Window Server", "Dock", "Control Center", "Notification Center", "PinPill"])
                for win in list {
                    guard let ownerPID = win[kCGWindowOwnerPID as String] as? pid_t,
                          ownerPID != myPID,
                          let layer = win[kCGWindowLayer as String] as? Int,
                          layer == 0,
                          let owner = win[kCGWindowOwnerName as String] as? String,
                          !ignored.contains(owner) else { continue }
                    appName = owner
                    if let name = win[kCGWindowName as String] as? String, !name.trimmingCharacters(in: .whitespaces).isEmpty {
                        windowTitle = name
                    }
                    if let running = NSRunningApplication(processIdentifier: ownerPID) {
                        bundleId = running.bundleIdentifier
                    }
                    break
                }
            }
        }
        if appName.isEmpty { appName = "Unknown" }
        return SourceInfo(app: appName, bundleId: bundleId, windowTitle: windowTitle, url: nil)
    }

    static func redactSecrets(_ text: String) -> (String, Int) {
        pinRedactSecrets(text)
    }

    static func runVisionOCR(_ cgImage: CGImage) -> (text: String, confidence: Double, lineCount: Int) {
        let result = pinRunVisionOCR(cgImage)
        return (result.text, result.confidence, result.lineCount)
    }

    static func estimateVisionTokens(width: Int, height: Int) -> Int {
        pinEstimateVisionTokens(width: width, height: height)
    }

    static func resizeImage(_ image: CGImage, maxLongEdge: Int) -> CGImage {
        pinResizeCGImage(image, maxLongEdge: maxLongEdge)
    }

    static func writeJPEG(_ image: CGImage, to url: URL, quality: Double) -> Double {
        pinWriteJPEG(image, to: url, quality: quality)
    }

    static func formatMarkdown(_ b: CaptureBundle, userPrompt: String? = nil) -> String {
        var lines: [String] = []
        let title = smartTitle(for: b)
        let trimmedPrompt = userPrompt?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedPrompt.isEmpty {
            lines.append(trimmedPrompt)
            lines.append("")
            lines.append("— 附划选上下文（\(title) | 模式: `\(b.extraction.mode)`）：")
        } else {
            lines.append("请解读以下划选内容（\(title) | 模式: `\(b.extraction.mode)`）：")
        }
        if !b.extraction.ocrText.isEmpty {
            lines.append("")
            lines.append("```text")
            lines.append(b.extraction.ocrText)
            lines.append("```")
        }
        if let imgPath = b.extraction.imagePath {
            lines.append("")
            lines.append("图像缓存: `\(URL(fileURLWithPath: imgPath).lastPathComponent)` (\(String(format: "%.1f", b.extraction.imageSizeKb)) KB, \(b.region.compactWidthPx)×\(b.region.compactHeightPx))")
        }
        if b.extraction.redactedCount > 0 {
            lines.append("（已自动脱敏 \(b.extraction.redactedCount) 处疑似密钥文字；图片未脱敏）")
        }
        return lines.joined(separator: "\n")
    }

    static func copyToClipboard(_ b: CaptureBundle, format: String) -> Bool {
        pinCopyToClipboard(b, format: format)
    }

    static func process(cgImage: CGImage, source: SourceInfo, scale: Double, mode: String, clipFormat: String) -> ProcessResult {
        let now = Date()
        let iso = ISO8601DateFormatter().string(from: now)
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd_HHmmss"
        let capId = "cap_\(fmt.string(from: now))_\(String(UUID().uuidString.prefix(4)).lowercased())"

        let rawW = cgImage.width
        let rawH = cgImage.height
        let rawTokens = estimateVisionTokens(width: rawW, height: rawH)

        let ocr = runVisionOCR(cgImage)
        let (cleanText, redactedCount) = redactSecrets(ocr.text)

        let trimmedLen = cleanText.trimmingCharacters(in: .whitespacesAndNewlines).count
        let effectiveMode = CapturePolicy.effectiveMode(
            requestedMode: mode,
            confidence: ocr.confidence,
            textLength: trimmedLen
        )

        var savedPath: String? = nil
        var thumbnailPath: String? = nil
        var imageFormat: String? = nil
        var sizeKb: Double = 0
        var cW = 0, cH = 0
        var estTokens = 0

        if effectiveMode == "hybrid" {
            let resized = resizeImage(cgImage, maxLongEdge: CapturePolicy.hybridMaxLongEdge)
            cW = resized.width; cH = resized.height
            let url = CacheStore.imagesDir.appendingPathComponent("\(capId).jpg")
            sizeKb = writeJPEG(resized, to: url, quality: CapturePolicy.hybridJPEGQuality)
            savedPath = url.path; thumbnailPath = url.path; imageFormat = "jpeg"
            estTokens = estimateVisionTokens(width: cW, height: cH)
        } else if effectiveMode == "hd_image" {
            let resized = resizeImage(cgImage, maxLongEdge: CapturePolicy.hdMaxLongEdge)
            cW = resized.width; cH = resized.height
            let url = CacheStore.imagesDir.appendingPathComponent("\(capId).jpg")
            sizeKb = writeJPEG(resized, to: url, quality: CapturePolicy.hdJPEGQuality)
            savedPath = url.path; thumbnailPath = url.path; imageFormat = "jpeg"
            estTokens = estimateVisionTokens(width: cW, height: cH)
        } else {
            let resized = resizeImage(cgImage, maxLongEdge: CapturePolicy.textThumbnailMaxLongEdge)
            let url = CacheStore.imagesDir.appendingPathComponent("\(capId)_thumb.jpg")
            _ = writeJPEG(resized, to: url, quality: CapturePolicy.textThumbnailJPEGQuality)
            thumbnailPath = url.path
        }

        var bundle = CaptureBundle(
            id: capId,
            timestamp: iso,
            source: source,
            region: RegionInfo(widthPx: rawW, heightPx: rawH, compactWidthPx: cW, compactHeightPx: cH, displayScale: scale),
            extraction: ExtractionInfo(
                mode: effectiveMode,
                ocrText: cleanText,
                ocrConfidence: (ocr.confidence * 1000).rounded() / 1000,
                ocrLineCount: ocr.lineCount,
                imagePath: savedPath,
                imageFormat: imageFormat,
                imageSizeKb: (sizeKb * 10).rounded() / 10,
                rawEstimatedVisionTokens: rawTokens,
                estimatedVisionTokens: estTokens,
                savedVisionTokens: max(0, rawTokens - estTokens),
                redactedCount: redactedCount,
                thumbnailPath: thumbnailPath
            ),
            copiedToClipboard: false,
            clipboardFormat: nil
        )
        bundle.copiedToClipboard = copyToClipboard(bundle, format: clipFormat)
        bundle.clipboardFormat = clipFormat
        let cached = CacheStore.append(bundle)
        return ProcessResult(bundle: bundle, cached: cached)
    }
}
