import AppKit

guard CommandLine.arguments.count == 2 else {
    fputs("usage: render_toast_icons <output-dir>\n", stderr)
    exit(2)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

func color(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

func reliefSymbol(_ name: String, tint: NSColor, pointSize: CGFloat = 24) -> NSImage {
    let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage()
    let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
        .applying(NSImage.SymbolConfiguration(hierarchicalColor: tint))
    let colored = base.withSymbolConfiguration(config) ?? base
    let padding: CGFloat = 3
    let canvas = NSSize(
        width: max(1, colored.size.width) + padding * 2,
        height: max(1, colored.size.height) + padding * 2
    )
    return NSImage(size: canvas, flipped: false) { rect in
        let glyph = rect.insetBy(dx: padding, dy: padding)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.72)
        shadow.shadowBlurRadius = 1.4
        shadow.shadowOffset = CGSize(width: 0.4, height: -1.2)
        NSGraphicsContext.saveGraphicsState()
        shadow.set()
        colored.draw(in: glyph)
        NSGraphicsContext.restoreGraphicsState()

        colored.draw(in: glyph)
        if let ctx = NSGraphicsContext.current?.cgContext,
           let gradient = CGGradient(
               colorsSpace: CGColorSpaceCreateDeviceRGB(),
               colors: [
                   NSColor.white.withAlphaComponent(0.58).cgColor,
                   NSColor.white.withAlphaComponent(0).cgColor,
                   NSColor.black.withAlphaComponent(0.22).cgColor
               ] as CFArray,
               locations: [0, 0.48, 1]
           ) {
            ctx.saveGState()
            ctx.setBlendMode(.sourceAtop)
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: glyph.midX, y: glyph.maxY),
                end: CGPoint(x: glyph.midX, y: glyph.minY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
            ctx.restoreGState()
        }
        return true
    }
}

func savePNG(_ image: NSImage, to url: URL) throws {
    let pixelSize = NSSize(width: 96, height: 96)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(pixelSize.width),
        pixelsHigh: Int(pixelSize.height),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { fatalError("Unable to create bitmap") }
    rep.size = NSSize(width: 32, height: 32)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(origin: .zero, size: rep.size))
    NSGraphicsContext.restoreGraphicsState()
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Unable to encode PNG")
    }
    try data.write(to: url)
}

let icons: [(String, String, NSColor)] = [
    ("status-check.png", "checkmark", color(0xE6E4DE)),
    ("status-warning.png", "exclamationmark.triangle.fill", color(0xF4C45B)),
    ("status-error.png", "xmark", color(0xD46F62)),
    ("ellipsis.png", "ellipsis", color(0xE6E4DE)),
    ("ellipsis-orange.png", "ellipsis", color(0xD95708)),
    ("copy-squares.png", "square.on.square", color(0x5D605B)),
    ("tray-route.png", "tray.fill", color(0x5D605B)),
    ("bookmark-route.png", "bookmark.fill", color(0x5D605B)),
    ("clipboard-route.png", "clipboard.fill", color(0x5D605B)),
    ("overlay-tray.png", "tray.fill", color(0xE6E4DE)),
    ("overlay-bookmark.png", "bookmark.fill", color(0xE6E4DE)),
    ("overlay-clipboard.png", "clipboard.fill", color(0xE6E4DE))
]

for (file, symbol, tint) in icons {
    try savePNG(reliefSymbol(symbol, tint: tint), to: outputDir.appendingPathComponent(file))
}
print("Rendered \(icons.count) toast status icons to \(outputDir.path)")
