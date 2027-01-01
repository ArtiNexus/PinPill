import Cocoa
import CoreGraphics

func trace(_ message: String) {
    FileHandle.standardError.write(Data("[overlay-preview] \(message)\n".utf8))
}

func makeFrozenImage(width: Int, height: Int) -> CGImage {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor(srgbRed: 0.11, green: 0.13, blue: 0.16, alpha: 1).setFill()
    NSRect(x: 0, y: 0, width: width, height: height).fill()
    NSColor(srgbRed: 0.16, green: 0.18, blue: 0.22, alpha: 1).setFill()
    NSRect(x: 0, y: 0, width: 92, height: height).fill()
    NSColor(srgbRed: 0.13, green: 0.15, blue: 0.18, alpha: 1).setFill()
    NSRect(x: 0, y: height - 28, width: width, height: 28).fill()

    let lines: [(CGFloat, CGFloat, CGFloat)] = [
        (0.42, 450, 8), (0.92, 720, 5), (0.84, 660, 5), (0.76, 600, 5),
        (0.90, 700, 5), (0.55, 430, 5), (0.88, 690, 5), (0.78, 610, 5),
        (0.86, 670, 5), (0.70, 550, 5), (0.44, 350, 5), (0.82, 640, 5),
        (0.74, 580, 5), (0.58, 460, 5), (0.90, 710, 5), (0.80, 620, 5),
    ]
    NSColor(srgbRed: 0.31, green: 0.34, blue: 0.40, alpha: 1).setFill()
    var y = CGFloat(height - 60)
    for (fraction, maxWidth, lineHeight) in lines {
        NSRect(x: 128, y: y, width: min(maxWidth, (CGFloat(width) - 180) * fraction), height: lineHeight).fill()
        y -= lineHeight == 8 ? 28 : 17
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.cgImage!
}

func capture(_ view: NSView, to url: URL) {
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
    guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
        fatalError("Unable to allocate preview bitmap")
    }
    view.cacheDisplay(in: view.bounds, to: rep)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Unable to encode preview PNG")
    }
    try! data.write(to: url)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.appearance = NSAppearance(named: .darkAqua)

let outputDir = URL(
    fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "/private/tmp/pinpill-overlay-previews",
    isDirectory: true
)
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let width: CGFloat = 1000
let height: CGFloat = 560
let frozen = makeFrozenImage(width: Int(width), height: Int(height))
let overlay = FreezeOverlayView(
    frame: NSRect(x: 0, y: 0, width: width, height: height),
    frozenImage: frozen,
    onCommit: { _, _, _ in },
    onCancel: {}
)
let window = NSWindow(
    contentRect: overlay.bounds,
    styleMask: .borderless,
    backing: .buffered,
    defer: false
)
window.appearance = NSAppearance(named: .darkAqua)
window.contentView = overlay
overlay.frame = NSRect(x: 0, y: 0, width: width, height: height)

let selection = CGRect(x: 170, y: 130, width: 440, height: 250)
trace("render selection")
overlay.preparePreviewSelection(rect: selection, selectedAction: .inbox)
capture(overlay, to: outputDir.appendingPathComponent("overlay-compact-selection.png"))

trace("render composer")
overlay.preparePreviewComposer(rect: selection, action: .codex)
capture(overlay, to: outputDir.appendingPathComponent("overlay-compact-composer.png"))

trace("done")
