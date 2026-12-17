import AppKit
import QuickspaceCore

enum LauncherAction {
    case mode(SearchMode)
    case emoji(String)
    case open(URL)
    case browserTab
}

enum RowIcon {
    case symbol(String)
    case emoji(String)
    case app(URL)
}

struct LauncherRow {
    let title: String
    let subtitle: String
    let kind: String
    let icon: RowIcon
    let action: LauncherAction
    let search: SearchText

    /// The app bundle URL when this row launches an installed app.
    var appURL: URL? {
        if case .app(let url) = icon { return url }
        return nil
    }

    init(_ title: String, _ subtitle: String, kind: String, icon: RowIcon,
         action: LauncherAction, keywords: String = "") {
        self.init(title, subtitle, kind: kind, icon: icon, action: action, search: SearchText(title, keywords: keywords))
    }

    init(_ title: String, _ subtitle: String, kind: String, icon: RowIcon,
         action: LauncherAction, search: SearchText) {
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.icon = icon
        self.action = action
        self.search = search
    }

    static let commands: [LauncherRow] = [
        .init("Emoji Picker", "Find and insert an emoji", kind: "Command", icon: .symbol("face.smiling"),
              action: .mode(.emoji), keywords: "emoji smile insert paste emoticon"),
        .init("Open Application", "Search installed apps", kind: "Command", icon: .symbol("square.grid.2x2"),
              action: .mode(.apps), keywords: "apps applications launch"),
        .init("Search Documents", "Find local files or search Google Drive", kind: "Command", icon: .symbol("doc.text.magnifyingglass"),
              action: .mode(.docs), keywords: "docs documents files drive find"),
        .init("Search Settings", "Find a pane in macOS System Settings", kind: "Command", icon: .symbol("gearshape"),
              action: .mode(.settings), keywords: "preferences panes"),
        .init("New Browser Tab", "Open a fresh tab in your default browser", kind: "Command", icon: .symbol("plus.rectangle.on.rectangle"),
              action: .browserTab, keywords: "website internet chrome firefox safari arc edge new tab")
    ]

    static let settings = SystemSetting.panes.map {
        LauncherRow($0.name, "Open in System Settings", kind: "Setting", icon: .symbol($0.symbol),
                    action: .open($0.url), search: $0.search)
    }

    static func emoji(_ entry: EmojiEntry) -> LauncherRow {
        .init(entry.name, "Return to insert · ⌥ Return to copy", kind: "Emoji",
              icon: .emoji(entry.glyph), action: .emoji(entry.glyph), search: entry.search)
    }

    static func app(_ entry: AppEntry) -> LauncherRow {
        .init(entry.name, appSubtitle(for: entry.url),
              kind: "App", icon: .app(entry.url), action: .open(entry.url), search: entry.search)
    }

    /// Apps in a standard Applications folder (or a subfolder) need no path; others show where they live.
    private static func appSubtitle(for url: URL) -> String {
        let standardRoots = [
            "/Applications",
            "/System/Applications",
            (NSHomeDirectory() as NSString).appendingPathComponent("Applications")
        ]
        let path = url.standardizedFileURL.path
        if standardRoots.contains(where: { path.hasPrefix($0 + "/") }) { return "" }
        return (path as NSString).abbreviatingWithTildeInPath
    }

    static func document(_ url: URL) -> LauncherRow {
        let title = url.deletingPathExtension().lastPathComponent
        let folder = (url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
        return .init(title, folder, kind: url.pathExtension.uppercased(), icon: .symbol("doc.text"), action: .open(url),
                     keywords: url.pathExtension)
    }
}
