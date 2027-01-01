import AppKit

guard CommandLine.arguments.count == 2 else {
    fputs("usage: render_toast_preview <output-dir>\n", stderr)
    exit(2)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

struct PreviewCase {
    let file: String
    let title: String
    let confidence: Double?
    let isProcessing: Bool

    init(file: String, title: String, confidence: Double? = nil, isProcessing: Bool = false) {
        self.file = file
        self.title = title
        self.confidence = confidence
        self.isProcessing = isProcessing
    }
}

let cases = [
    PreviewCase(file: "toast-success.png", title: "已发送到 Codex", confidence: 0.92),
    PreviewCase(file: "toast-warning.png", title: "请核对后发送", confidence: 0.62),
    PreviewCase(file: "toast-error.png", title: "收藏失败 · 详情见日志", confidence: 0.92),
    PreviewCase(file: "toast-processing.png", title: "正在识别划选内容…", isProcessing: true)
]

func render(index: Int) {
    guard index < cases.count else { app.terminate(nil); return }
    let item = cases[index]
    if item.isProcessing {
        ToastHUD.showProcessing(item.title, on: NSScreen.main!)
    } else {
        ToastHUD.showResult(
            title: item.title,
            confidence: item.confidence,
            savedTokens: nil,
            redacted: 0,
            accent: PinPillTheme.amber,
            on: NSScreen.main!
        )
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
        let targetWindow = item.isProcessing
            ? ToastHUD.currentProcessingWindow
            : ToastHUD.currentWindow
        guard let view = targetWindow?.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            fputs("Unable to capture toast\n", stderr)
            exit(1)
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { exit(1) }
        try! data.write(to: outputDir.appendingPathComponent(item.file))
        render(index: index + 1)
    }
}

DispatchQueue.main.async { render(index: 0) }
app.run()
