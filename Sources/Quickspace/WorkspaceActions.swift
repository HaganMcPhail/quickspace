import AppKit
import ApplicationServices
import Carbon

@MainActor
final class WorkspaceActions {
    private let workspace = NSWorkspace.shared
    // Reopening Quickspace cancels any pending keystroke from the last session.
    private var generation = 0

    static var canSendKeys: Bool { AXIsProcessTrusted() }

    static func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    func cancelPendingKeys() { generation += 1 }

    @discardableResult
    func copy(_ glyph: String) -> Bool {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        return pasteboard.setString(glyph, forType: .string)
    }

    func paste(in target: NSRunningApplication) {
        let changeCount = NSPasteboard.general.changeCount
        sendKey(CGKeyCode(kVK_ANSI_V), to: target, activate: true) {
            NSPasteboard.general.changeCount == changeCount
        }
    }

    func newBrowserTab() {
        // Resolve the default HTTPS handler without opening a URL or making a request.
        guard let browserURL = workspace.urlForApplication(toOpen: URL(string: "https://example.com")!) else {
            report("No default browser found", "Set a default web browser in System Settings and try again.")
            return
        }
        let request = generation
        workspace.openApplication(at: browserURL, configuration: .init()) { [weak self] app, error in
            DispatchQueue.main.async {
                guard let self, self.generation == request else { return }
                if let app {
                    self.sendKey(CGKeyCode(kVK_ANSI_T), to: app, activate: false)
                } else {
                    self.report("Couldn’t open the browser", error?.localizedDescription ?? "Try opening your browser first.")
                }
            }
        }
    }

    func open(_ url: URL) {
        if !workspace.open(url) {
            report("Couldn’t open \(url.isFileURL ? url.lastPathComponent : "the link")",
                   "Check that it’s still available and try again.")
        }
    }

    private func sendKey(_ key: CGKeyCode, to target: NSRunningApplication, activate: Bool,
                         while canSend: @escaping () -> Bool = { true }) {
        let priorPID = workspace.frontmostApplication?.processIdentifier
        if activate && target.processIdentifier != priorPID {
            target.activate(options: [])
        }
        let request = generation
        Task { @MainActor in
            for _ in 0..<24 {
                guard request == generation, Self.canSendKeys, !target.isTerminated, canSend() else { return }
                let activePID = workspace.frontmostApplication?.processIdentifier
                if activePID == target.processIdentifier {
                    // Focus can settle just after the app becomes frontmost.
                    try? await Task.sleep(nanoseconds: 80_000_000)
                    guard request == generation, Self.canSendKeys, canSend(),
                          workspace.frontmostApplication?.processIdentifier == target.processIdentifier,
                          let down = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: true),
                          let up = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: false) else { return }
                    down.flags = .maskCommand
                    up.flags = .maskCommand
                    down.postToPid(target.processIdentifier)
                    up.postToPid(target.processIdentifier)
                    return
                }
                // Don’t send a key after the user deliberately switches elsewhere.
                guard activePID == nil || activePID == priorPID || activePID == ProcessInfo.processInfo.processIdentifier else { return }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
        }
    }

    private func report(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        NSApp.activate()
        alert.runModal()
    }
}
