import Cocoa

// MARK: - Route Actions & Last-Used Memory

enum RouteAction: String, CaseIterable {
    case antigravity
    case codex
    case claude
    case chrome
    case obsidian
    case inbox
    case clipboard
    case textOnly
    case hdImage

    var shortName: String {
        switch self {
        case .antigravity: return "Antigravity"
        case .codex: return "Codex"
        case .claude: return "Claude"
        case .chrome: return "Google 搜索"
        case .obsidian: return "收藏夹"
        case .inbox: return "暂存箱"
        case .clipboard: return "剪贴板"
        case .textOnly: return "纯文字"
        case .hdImage: return "高清图"
        }
    }

    var intentTag: String {
        switch self {
        case .antigravity, .codex, .claude: return "新对话直发"
        case .chrome: return "发送 OCR 文本到 Google"
        case .obsidian: return "长期保存"
        case .inbox: return "暂存后打包"
        case .clipboard: return "仅复制"
        case .textOnly: return "仅发送文字"
        case .hdImage: return "保留原画质"
        }
    }

    var ringColor: NSColor {
        switch self {
        case .antigravity: return NSColor(srgbRed: 0.40, green: 0.91, blue: 0.98, alpha: 1.0)
        case .codex:       return NSColor(srgbRed: 0.25, green: 0.88, blue: 0.60, alpha: 1.0)
        case .claude:      return NSColor(srgbRed: 0.96, green: 0.62, blue: 0.42, alpha: 1.0)
        case .chrome:      return NSColor(srgbRed: 0.42, green: 0.68, blue: 1.00, alpha: 1.0)
        case .obsidian:    return NSColor(srgbRed: 0.72, green: 0.56, blue: 0.98, alpha: 1.0)
        case .inbox:       return PinPillTheme.amber
        case .clipboard:   return NSColor(srgbRed: 0.82, green: 0.82, blue: 0.82, alpha: 1.0)
        default:           return NSColor(srgbRed: 0.40, green: 0.91, blue: 0.98, alpha: 1.0)
        }
    }

    var isDockItem: Bool {
        switch self {
        case .antigravity, .codex, .claude, .chrome, .obsidian, .inbox, .clipboard: return true
        default: return false
        }
    }
}

enum UserMemory {
    private static let key = "pinpill.lastUsedRoute"
    private static let enabledKey = "pinpill.enabledDockItems"
    static let defaultDockOrder: [RouteAction] = [.antigravity, .codex, .claude, .chrome, .obsidian, .inbox, .clipboard]

    static var lastUsed: RouteAction {
        get {
            if let raw = UserDefaults.standard.string(forKey: key),
               let act = RouteAction(rawValue: raw),
               act.isDockItem {
                return act
            }
            return .clipboard
        }
        set {
            if newValue.isDockItem {
                UserDefaults.standard.set(newValue.rawValue, forKey: key)
            }
        }
    }

    static var enabledDockItems: [RouteAction] {
        get {
            guard let arr = UserDefaults.standard.stringArray(forKey: enabledKey), !arr.isEmpty else {
                return defaultDockOrder
            }
            let parsed = arr.compactMap { RouteAction(rawValue: $0) }.filter { $0.isDockItem }
            return parsed.isEmpty ? defaultDockOrder : parsed
        }
        set {
            let valid = newValue.filter { $0.isDockItem }
            UserDefaults.standard.set((valid.isEmpty ? [.antigravity] : valid).map { $0.rawValue }, forKey: enabledKey)
        }
    }

    static func toggleDockItem(_ action: RouteAction) {
        var list = enabledDockItems
        if let idx = list.firstIndex(of: action) {
            if list.count > 1 { list.remove(at: idx) }
        } else {
            list.append(action)
        }
        enabledDockItems = list
    }
}

// MARK: - Application Discovery (Bundle ID first, path fallback)

struct AppRuntimeTarget {
    let action: RouteAction
    let name: String
    let url: URL
    let bundleIdentifier: String?
    let allowsAutoSend: Bool
    let allowsNewChatShortcut: Bool
}

enum AppRegistry {
    private struct Spec {
        let name: String
        let bundleIDs: [String]
        let candidatePaths: [String]
        let fallbackSymbol: String
        let allowsAutoSend: Bool
        let allowsNewChatShortcut: Bool
    }

    private static let specs: [RouteAction: Spec] = [
        .antigravity: Spec(
            name: "Antigravity",
            bundleIDs: ["com.google.antigravity"],
            candidatePaths: ["/Applications/Antigravity.app"],
            fallbackSymbol: "sparkles",
            allowsAutoSend: true,
            allowsNewChatShortcut: true
        ),
        .codex: Spec(
            name: "Codex",
            bundleIDs: ["com.openai.codex"],
            candidatePaths: ["/Applications/Codex.app"],
            fallbackSymbol: "bubble.left.and.text.bubble.right",
            allowsAutoSend: true,
            allowsNewChatShortcut: true
        ),
        .claude: Spec(
            name: "Claude",
            bundleIDs: ["com.anthropic.claudefordesktop", "com.anthropic.claude"],
            candidatePaths: ["/Applications/Claude.app"],
            fallbackSymbol: "brain",
            allowsAutoSend: true,
            allowsNewChatShortcut: true
        ),
        .chrome: Spec(
            name: "Chrome",
            bundleIDs: ["com.google.Chrome"],
            candidatePaths: ["/Applications/Google Chrome.app"],
            fallbackSymbol: "globe",
            allowsAutoSend: false,
            allowsNewChatShortcut: false
        )
    ]

    static func runtimeTarget(for action: RouteAction) -> AppRuntimeTarget? {
        guard let spec = specs[action], let url = applicationURL(for: spec) else { return nil }
        let bundleID = Bundle(url: url)?.bundleIdentifier
        return AppRuntimeTarget(
            action: action,
            name: spec.name,
            url: url,
            bundleIdentifier: bundleID,
            allowsAutoSend: spec.allowsAutoSend
                && AutoSendPolicy.isUserApproved(for: action.rawValue),
            allowsNewChatShortcut: spec.allowsNewChatShortcut
        )
    }

    static func applicationURL(for action: RouteAction) -> URL? {
        guard let spec = specs[action] else { return nil }
        return applicationURL(for: spec)
    }

    static func isAvailable(_ action: RouteAction) -> Bool {
        if specs[action] != nil {
            return applicationURL(for: action) != nil
        }
        return action.isDockItem
    }

    static func icon(for action: RouteAction, fallbackSymbol: String? = nil) -> NSImage {
        if let spec = specs[action] {
            if let url = applicationURL(for: spec) {
                let icon = NSWorkspace.shared.icon(forFile: url.path)
                icon.size = NSSize(width: 32, height: 32)
                return icon
            }
            let symbol = fallbackSymbol ?? spec.fallbackSymbol
            return NSImage(systemSymbolName: symbol, accessibilityDescription: spec.name)
                ?? NSImage(size: NSSize(width: 24, height: 24))
        }
        switch action {
        case .inbox:
            return PinPillGlyph.image(.tray, size: 22)
        case .obsidian:
            return PinPillGlyph.image(.bookmark, size: 22)
        case .clipboard:
            return PinPillGlyph.image(.clipboard, size: 22)
        default:
            let symbol = fallbackSymbol ?? "square.grid.2x2"
            return NSImage(systemSymbolName: symbol, accessibilityDescription: action.shortName)
                ?? NSImage(size: NSSize(width: 24, height: 24))
        }
    }

    static func sourceIcon(bundleId: String?, app: String) -> NSImage {
        let workspace = NSWorkspace.shared
        let normalizedBundleId = bundleId?.trimmingCharacters(in: .whitespacesAndNewlines)
        let mappedBundleId: String?
        switch app {
        case "访达", "Finder": mappedBundleId = "com.apple.finder"
        case "Google Chrome", "Chrome": mappedBundleId = "com.google.Chrome"
        case "Antigravity": mappedBundleId = specs[.antigravity]?.bundleIDs.first
        case "Codex": mappedBundleId = specs[.codex]?.bundleIDs.first
        case "Claude": mappedBundleId = specs[.claude]?.bundleIDs.first
        default: mappedBundleId = nil
        }
        if let bundleId = normalizedBundleId ?? mappedBundleId,
           let url = workspace.urlForApplication(withBundleIdentifier: bundleId) {
            let icon = workspace.icon(forFile: url.path)
            icon.size = NSSize(width: 18, height: 18)
            return icon
        }
        return NSImage(systemSymbolName: "macwindow", accessibilityDescription: app)
            ?? NSImage(size: NSSize(width: 16, height: 16))
    }

    private static func applicationURL(for spec: Spec) -> URL? {
        let workspace = NSWorkspace.shared
        for bundleID in spec.bundleIDs {
            if let url = workspace.urlForApplication(withBundleIdentifier: bundleID) {
                return url
            }
        }
        let homeApps = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        for path in spec.candidatePaths {
            if FileManager.default.fileExists(atPath: path) {
                return URL(fileURLWithPath: path)
            }
            let homePath = homeApps.appendingPathComponent(URL(fileURLWithPath: path).lastPathComponent).path
            if FileManager.default.fileExists(atPath: homePath) {
                return URL(fileURLWithPath: homePath)
            }
        }
        return nil
    }
}
