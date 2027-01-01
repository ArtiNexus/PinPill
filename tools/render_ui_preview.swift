import Cocoa

func trace(_ message: String) {
    FileHandle.standardError.write(Data("[preview] \(message)\n".utf8))
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.appearance = NSAppearance(named: .darkAqua)
trace("application ready")

let outputDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "/tmp/pinpill-ui-previews", isDirectory: true)
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let controller = MenuPopoverController()
let window = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 400, height: 294),
    styleMask: [.borderless],
    backing: .buffered,
    defer: false
)
window.appearance = NSAppearance(named: .darkAqua)
window.isOpaque = false
window.backgroundColor = .clear
window.contentViewController = controller
trace("controller loaded")
controller.viewDidAppear()
trace("view appeared")

func invoke(_ selectorName: String) {
    trace("invoke \(selectorName)")
    _ = controller.perform(Selector((selectorName)))
}

func render(_ fileName: String, invoke selectorName: String) {
    trace("render \(fileName)")
    invoke(selectorName)
    let size = controller.view.bounds.size
    window.setContentSize(size)
    controller.view.frame = NSRect(origin: .zero, size: size)
    controller.view.layoutSubtreeIfNeeded()
    controller.view.displayIfNeeded()

    guard let rep = controller.view.bitmapImageRepForCachingDisplay(in: controller.view.bounds) else {
        fputs("Unable to create bitmap for \(fileName)\n", stderr)
        exit(1)
    }
    controller.view.cacheDisplay(in: controller.view.bounds, to: rep)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fputs("Unable to encode \(fileName)\n", stderr)
        exit(1)
    }
    let url = outputDir.appendingPathComponent(fileName)
    try! data.write(to: url)
    print("\(fileName) \(Int(size.width))x\(Int(size.height))")
}

trace("start snapshots")
if ProcessInfo.processInfo.environment["PINPILL_PREVIEW_RECOVERY"] == "1" {
    render("recovery-main.png", invoke: "showMain")
    render("recovery-all-recent.png", invoke: "showAllRecent")
    render("recovery-inbox.png", invoke: "showInboxSheet")
} else {
    render("00-onboarding.png", invoke: "showOnboardingForPreview")
    render("01-main.png", invoke: "showMain")
    render("02-settings.png", invoke: "showSettings")
    render("03-all-recent.png", invoke: "showAllRecent")
    render("04-inbox.png", invoke: "showInboxSheet")
    render("06-favorites.png", invoke: "showFavorites")
    render("07-dock-manager.png", invoke: "showDockManager")
    render("08-clear-recent.png", invoke: "showRecentClearConfirmForPreview")
    render("09-clear-inbox.png", invoke: "showInboxClearConfirmForPreview")
    render("10-clear-favorites.png", invoke: "showFavoritesClearConfirmForPreview")
}

controller.viewDidDisappear()
