import Foundation

// MARK: - Local Data Location, Permissions & One-Way Legacy Migration

enum PinPillLocalStorage {
    static let rootDir: URL = {
        let environment = ProcessInfo.processInfo.environment
        let fileManager = FileManager.default
        let usingOverride = environment["PINPILL_DATA_DIR"]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        let root: URL
        if usingOverride, let override = environment["PINPILL_DATA_DIR"] {
            root = URL(fileURLWithPath: override, isDirectory: true)
        } else {
            root = fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/PinPill", isDirectory: true)
        }

        do {
            try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
            try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: root.path)
        } catch {
            CoreLog.storage.error("local_root_create_failed error=\(error.localizedDescription, privacy: .public)")
        }

        if !usingOverride {
            migrateLegacyDocumentsIfNeeded(to: root)
        }
        secureDirectory(root)
        return root
    }()

    static func directory(_ name: String) -> URL {
        let url = rootDir.appendingPathComponent(name, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        } catch {
            CoreLog.storage.error("local_directory_create_failed name=\(name, privacy: .public) error=\(error.localizedDescription, privacy: .public)")
        }
        return url
    }

    static func secureFile(_ url: URL) {
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    private static func migrateLegacyDocumentsIfNeeded(to root: URL) {
        let fileManager = FileManager.default
        let legacy = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/PinPill", isDirectory: true)
        guard fileManager.fileExists(atPath: legacy.path) else { return }

        for name in ["Inbox", "Saved"] {
            let source = legacy.appendingPathComponent(name, isDirectory: true)
            let destination = root.appendingPathComponent(name, isDirectory: true)
            guard fileManager.fileExists(atPath: source.path),
                  !fileManager.fileExists(atPath: destination.path) else { continue }
            do {
                try fileManager.copyItem(at: source, to: destination)
                CoreLog.storage.info("local_legacy_data_copied name=\(name, privacy: .public)")
            } catch {
                CoreLog.storage.error("local_legacy_migration_failed name=\(name, privacy: .public) error=\(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private static func secureDirectory(_ root: URL) {
        let fileManager = FileManager.default
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey]
        ) else { return }
        for case let url as URL in enumerator {
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            try? fileManager.setAttributes(
                [.posixPermissions: isDirectory ? 0o700 : 0o600],
                ofItemAtPath: url.path
            )
        }
    }
}

// MARK: - Persistent Reading Inbox

enum InboxStore {
    static let rootDir: URL = {
        PinPillLocalStorage.directory("Inbox")
    }()
    static let imagesDir: URL = {
        let dir = rootDir.appendingPathComponent("images", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
        } catch {
            CoreLog.storage.error("inbox_images_create_failed error=\(error.localizedDescription, privacy: .public)")
        }
        return dir
    }()
    static let indexFile: URL = rootDir.appendingPathComponent("inbox.json")

    struct LoadResult {
        let items: [CaptureBundle]
        let warning: String?
    }

    static func load() -> [CaptureBundle] {
        loadWithStatus().items
    }

    /// Panel display order: newest capture first, independent of on-disk append order.
    static func loadNewestFirst() -> [CaptureBundle] {
        loadNewestFirstWithStatus().items
    }

    static func loadNewestFirstWithStatus() -> LoadResult {
        let result = loadWithStatus()
        return LoadResult(items: newestFirst(result.items), warning: result.warning)
    }

    static func newestFirst(_ items: [CaptureBundle]) -> [CaptureBundle] {
        let iso = ISO8601DateFormatter()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let dated = items.enumerated().map { index, item -> (item: CaptureBundle, date: Date, order: Int) in
            let date = iso.date(from: item.timestamp)
                ?? fractional.date(from: item.timestamp)
                ?? Date.distantPast
            return (item, date, index)
        }
        return dated.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            return lhs.order > rhs.order
        }.map(\.item)
    }

    static func loadWithStatus() -> LoadResult {
        guard FileManager.default.fileExists(atPath: indexFile.path) else {
            return LoadResult(items: [], warning: nil)
        }
        do {
            let data = try Data(contentsOf: indexFile)
            let items = try JSONDecoder().decode([CaptureBundle].self, from: data)
            return LoadResult(items: items, warning: nil)
        } catch {
            CoreLog.storage.error("inbox_load_failed error=\(error.localizedDescription, privacy: .public)")
            return LoadResult(
                items: [],
                warning: "暂存箱索引损坏，原文件已保留，请恢复或备份后重试"
            )
        }
    }

    @discardableResult
    static func save(_ items: [CaptureBundle]) -> Bool {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(items)
            try data.write(to: indexFile, options: .atomic)
            PinPillLocalStorage.secureFile(indexFile)
            return true
        } catch {
            CoreLog.storage.error("inbox_save_failed error=\(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    static func add(_ bundle: CaptureBundle) -> Int? {
        let loadResult = loadWithStatus()
        guard loadResult.warning == nil else {
            CoreLog.storage.error("inbox_append_refused reason=corrupt_index")
            return nil
        }
        var b = bundle
        let sourceImagePath = bundle.extraction.imagePath ?? bundle.extraction.thumbnailPath
        if let srcPath = sourceImagePath, FileManager.default.fileExists(atPath: srcPath) {
            let ext = (srcPath as NSString).pathExtension
            let destURL = imagesDir.appendingPathComponent("\(bundle.id).\(ext.isEmpty ? "jpg" : ext)")
            do {
                if FileManager.default.fileExists(atPath: destURL.path) {
                    try FileManager.default.removeItem(at: destURL)
                }
                try FileManager.default.copyItem(atPath: srcPath, toPath: destURL.path)
                PinPillLocalStorage.secureFile(destURL)
                if bundle.extraction.imagePath != nil {
                    b.extraction.imagePath = destURL.path
                } else {
                    b.extraction.thumbnailPath = destURL.path
                }
            } catch {
                CoreLog.storage.error("inbox_image_copy_failed error=\(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
        var items = loadResult.items
        items.append(b)
        guard save(items) else {
            let managedRoot = rootDir.standardizedFileURL.path + "/"
            for imagePath in [b.extraction.imagePath, b.extraction.thumbnailPath].compactMap({ $0 })
                where URL(fileURLWithPath: imagePath).standardizedFileURL.path.hasPrefix(managedRoot) {
                try? FileManager.default.removeItem(atPath: imagePath)
            }
            return nil
        }
        return items.count
    }

    static func exportBatchMarkdown() -> String {
        let items = load()
        guard !items.isEmpty else { return "" }
        var out: [String] = []
        out.append("# PinPill 剪报收集箱（共 \(items.count) 条素材）")
        out.append("")
        out.append("> **任务要求**：请不要只做零散解释。请把下方所有收集的碎片整合在一起，**生成一张完整的关联剪报大图（优先输出可预览的 SVG / HTML 剪报墙或 Mermaid 拓扑图）**，用线条标出它们之间的**时间线、因果关系或概念关联**，并附上简明通俗的总结解读。")
        out.append("")
        for (i, item) in items.enumerated() {
            out.append("## \(i + 1). \(smartTitle(for: item))（\(item.extraction.mode)）")
            if !item.extraction.ocrText.isEmpty {
                out.append("```text")
                out.append(item.extraction.ocrText)
                out.append("```")
            }
            if let p = item.extraction.imagePath ?? item.extraction.thumbnailPath {
                out.append("图像路径: `\(p)`")
            }
            out.append("")
        }
        return out.joined(separator: "\n")
    }

    @discardableResult
    static func clear() -> Bool {
        let fileManager = FileManager.default
        var ok = true
        do {
            let files = try fileManager.contentsOfDirectory(at: imagesDir, includingPropertiesForKeys: nil)
            for file in files {
                do {
                    try fileManager.removeItem(at: file)
                } catch {
                    ok = false
                    CoreLog.storage.error("inbox_clear_image_failed error=\(error.localizedDescription, privacy: .public)")
                }
            }
        } catch {
            ok = false
            CoreLog.storage.error("inbox_clear_list_failed error=\(error.localizedDescription, privacy: .public)")
        }
        if fileManager.fileExists(atPath: indexFile.path) {
            do {
                try fileManager.removeItem(at: indexFile)
            } catch {
                ok = false
                CoreLog.storage.error("inbox_clear_index_failed error=\(error.localizedDescription, privacy: .public)")
            }
        }
        return ok
    }
}

// MARK: - Permanent Saved Slice Store (Smart Title + Confidence Indicator)

enum VaultStore {
    static let rootDir: URL = {
        PinPillLocalStorage.directory("Saved")
    }()

    struct SavedSlice {
        let id: String
        let title: String
        let imagePath: String?
        let modifiedAt: Date
    }

    static func savedSlices() -> [SavedSlice] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: rootDir, includingPropertiesForKeys: [.contentModificationDateKey]) else {
            return []
        }
        var slices: [SavedSlice] = []
        for file in files where file.pathExtension.lowercased() == "md" {
            let id = file.deletingPathExtension().lastPathComponent
            var title = id
            if let text = try? String(contentsOf: file, encoding: .utf8) {
                let first = text.components(separatedBy: .newlines).first(where: { $0.hasPrefix("# ") }) ?? ""
                title = first.hasPrefix("# ") ? String(first.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines) : title
            }
            let imageURL = rootDir.appendingPathComponent("\(id).jpg")
            let imagePath = fm.fileExists(atPath: imageURL.path) ? imageURL.path : nil
            let modifiedAt = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
                ?? Date.distantPast
            slices.append(
                SavedSlice(
                    id: id,
                    title: title,
                    imagePath: imagePath,
                    modifiedAt: modifiedAt
                )
            )
        }
        slices.sort { $0.modifiedAt > $1.modifiedAt }
        return slices
    }

    /// OCR text for a text-only saved slice, mirroring the inbox copy action.
    static func plainText(for slice: SavedSlice) -> String {
        let fileURL = rootDir.appendingPathComponent("\(slice.id).md")
        guard let markdown = try? String(contentsOf: fileURL, encoding: .utf8) else {
            return ""
        }
        if let start = markdown.range(of: "```text\n") {
            let remainder = markdown[start.upperBound...]
            if let end = remainder.range(of: "\n```") {
                return String(remainder[..<end.lowerBound])
            }
        }
        return markdown.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func saveSlice(_ bundle: CaptureBundle) -> (URL, String)? {
        let title = smartTitle(for: bundle)
        let fileURL = rootDir.appendingPathComponent("\(bundle.id).md")
        let confPct = Int((bundle.extraction.ocrConfidence * 100).rounded())
        let confBadge = confPct >= 75 ? "\(confPct)%" : "\(confPct)% ⚠️ 建议核对原图"

        var md = "# \(title)\n\n"
        md += "- 时间: \(bundle.timestamp)\n"
        md += "- 来源: `\(bundle.source.app)` | 模式: `\(bundle.extraction.mode)`\n"
        md += "- OCR 置信度: `\(confBadge)` | 省视觉 Token: `\(bundle.extraction.savedVisionTokens)`\n\n"
        if !bundle.extraction.ocrText.isEmpty {
            md += "```text\n\(bundle.extraction.ocrText)\n```\n\n"
        }
        let sourceImagePath = bundle.extraction.imagePath ?? bundle.extraction.thumbnailPath
        if let srcPath = sourceImagePath, FileManager.default.fileExists(atPath: srcPath) {
            let destImg = rootDir.appendingPathComponent("\(bundle.id).jpg")
            do {
                if FileManager.default.fileExists(atPath: destImg.path) {
                    try FileManager.default.removeItem(at: destImg)
                }
                try FileManager.default.copyItem(atPath: srcPath, toPath: destImg.path)
                PinPillLocalStorage.secureFile(destImg)
                md += "![capture](\(destImg.lastPathComponent))\n"
            } catch {
                CoreLog.storage.error("vault_image_copy_failed error=\(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
        do {
            guard let data = md.data(using: .utf8) else { return nil }
            try data.write(to: fileURL, options: .atomic)
            PinPillLocalStorage.secureFile(fileURL)
            return (fileURL, title)
        } catch {
            CoreLog.storage.error("vault_save_failed error=\(error.localizedDescription, privacy: .public)")
            let copiedImage = rootDir.appendingPathComponent("\(bundle.id).jpg")
            if FileManager.default.fileExists(atPath: copiedImage.path) {
                try? FileManager.default.removeItem(at: copiedImage)
            }
            return nil
        }
    }

    @discardableResult
    static func clear() -> Bool {
        let fileManager = FileManager.default
        do {
            let files = try fileManager.contentsOfDirectory(
                at: rootDir,
                includingPropertiesForKeys: nil
            )
            var ok = true
            for file in files {
                do {
                    try fileManager.removeItem(at: file)
                } catch {
                    ok = false
                    CoreLog.storage.error(
                        "vault_clear_file_failed file=\(file.lastPathComponent, privacy: .public) error=\(error.localizedDescription, privacy: .public)"
                    )
                }
            }
            return ok
        } catch {
            CoreLog.storage.error(
                "vault_clear_list_failed error=\(error.localizedDescription, privacy: .public)"
            )
            return false
        }
    }
}
