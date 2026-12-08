import AppKit

@main
@MainActor
enum QuickspaceApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let launcher = Launcher()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let primaryItem = NSMenuItem(title: "Use ⌘ Space", action: #selector(togglePrimary), keyEquivalent: "")
    private let shortcutStatus = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let accessibilityItem = NSMenuItem(title: "Enable Accessibility…", action: #selector(accessibility), keyEquivalent: "")
    private let defaultKey = "useCommandSpace"
    private var hotKey: GlobalShortcut?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installEditMenu()
        statusItem.button?.image = NSImage(systemSymbolName: "bolt.circle", accessibilityDescription: "Quickspace")
        statusItem.button?.toolTip = "Quickspace"
        hotKey = GlobalShortcut { [weak self] in
            DispatchQueue.main.async { self?.launcher.toggle() }
        }
        hotKey?.setPrimaryEnabled(UserDefaults.standard.object(forKey: defaultKey) as? Bool ?? true)

        let menu = NSMenu()
        menu.delegate = self
        let show = NSMenuItem(title: "Open Quickspace", action: #selector(openLauncher), keyEquivalent: "")
        let quit = NSMenuItem(title: "Quit Quickspace", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        for item in [show, primaryItem, accessibilityItem] { item.target = self }
        quit.target = NSApp
        menu.addItem(show)
        menu.addItem(.separator())
        menu.addItem(shortcutStatus)
        menu.addItem(primaryItem)
        menu.addItem(accessibilityItem)
        menu.addItem(.separator())
        menu.addItem(quit)
        statusItem.menu = menu
        launcher.show()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        launcher.show()
        return false
    }

    func menuWillOpen(_ menu: NSMenu) {
        primaryItem.state = hotKey?.primaryActive == true ? .on : .off
        shortcutStatus.title = hotKey?.alternateActive == true ? "Alternate shortcut: ⌥⌘ Space" : "Alternate shortcut unavailable"
        accessibilityItem.title = WorkspaceActions.canSendKeys ? "Accessibility Settings…" : "Enable Accessibility…"
    }

    @objc private func openLauncher() { launcher.show() }

    @objc private func togglePrimary() {
        let enabled = hotKey?.primaryActive != true
        UserDefaults.standard.set(enabled, forKey: defaultKey)
        hotKey?.setPrimaryEnabled(enabled)
        if enabled, hotKey?.primaryActive != true {
            let alert = NSAlert()
            alert.messageText = "⌘ Space is already in use"
            alert.informativeText = "Turn off “Show Spotlight search” in System Settings → Keyboard → Keyboard Shortcuts → Spotlight, then try again. You can also use ⌥⌘ Space."
            NSApp.activate()
            alert.runModal()
        }
    }

    @objc private func accessibility() {
        WorkspaceActions.openAccessibilitySettings()
    }

    private func installEditMenu() {
        let menu = NSMenu()
        let app = NSMenuItem()
        app.submenu = NSMenu(title: "Quickspace")
        app.submenu?.addItem(withTitle: "Quit Quickspace", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenuItem()
        edit.submenu = NSMenu(title: "Edit")
        for (title, selector, key) in [
            ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")
        ] {
            edit.submenu?.addItem(withTitle: title, action: NSSelectorFromString(selector), keyEquivalent: key)
        }
        menu.addItem(app)
        menu.addItem(edit)
        NSApp.mainMenu = menu
    }
}
