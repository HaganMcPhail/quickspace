import AppKit
import QuickspaceCore

@MainActor
final class Launcher: NSObject, NSTextFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate, NSMenuDelegate {
    let panel = LauncherPanel(contentRect: NSRect(x: 0, y: 0, width: 650, height: 465),
                              styleMask: [.borderless], backing: .buffered, defer: false)
    private let view = LauncherView()
    private let actions = WorkspaceActions()
    private let documentSearch = DocumentSearch()
    private var mode: SearchMode = .all
    private var rows: [LauncherRow] = []
    private var apps: [LauncherRow] = []
    private var pins = PinnedApps(paths: UserDefaults.standard.stringArray(forKey: Launcher.pinsKey) ?? [])
    private static let pinsKey = "pinnedApps"
    private var previousApp: NSRunningApplication?
    private var isDismissing = false
    private var pendingSearch: DispatchWorkItem?
    private var revision = 0

    override init() {
        super.init()
        panel.title = "Quickspace"
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.contentView = view
        panel.onCancel = { [weak self] in self?.dismiss(restoreFocus: true) }
        view.search.delegate = self
        view.table.delegate = self
        view.table.dataSource = self
        view.table.target = self
        view.table.doubleAction = #selector(openClickedRow)
        view.onMode = { [weak self] in self?.switchMode(to: $0) }
        view.onPinnedOpen = { [weak self] in self?.openPinned(slot: $0) }
        panel.onPinnedShortcut = { [weak self] in self?.openPinned(slot: $0) }
        panel.onTogglePin = { [weak self] in self?.togglePin(row: self?.view.table.selectedRow ?? -1) }
        let menu = NSMenu()
        menu.delegate = self
        view.table.menu = menu
    }

    func toggle() {
        if panel.isVisible {
            dismiss(restoreFocus: true)
        } else {
            show()
        }
    }

    func show() {
        guard !panel.isVisible else { return }
        actions.cancelPendingKeys()
        let front = NSWorkspace.shared.frontmostApplication
        previousApp = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
        apps = AppEntry.installed().map(LauncherRow.app)
        refreshPins()
        mode = .all
        view.search.stringValue = ""
        updateResults()

        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main {
            let bounds = screen.visibleFrame
            let size = panel.frame.size
            let x = bounds.midX - size.width / 2
            let y = max(bounds.minY, bounds.maxY - size.height - bounds.height * 0.13)
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(view.search)
    }

    private func dismiss(restoreFocus: Bool) {
        guard !isDismissing else { return }
        isDismissing = true
        defer { isDismissing = false }
        let target = previousApp
        previousApp = nil
        cancelSearch()
        panel.orderOut(nil)
        if restoreFocus, let target, !target.isTerminated {
            target.activate(options: [])
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        if panel.isVisible { dismiss(restoreFocus: false) }
    }

    func controlTextDidChange(_ notification: Notification) { updateResults() }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        // Let the input method finish composing before acting on Return or arrow keys.
        guard !textView.hasMarkedText() else { return false }
        switch command {
        case #selector(NSResponder.moveDown(_:)):
            moveSelection(by: 1)
        case #selector(NSResponder.moveUp(_:)):
            moveSelection(by: -1)
        case #selector(NSResponder.insertNewline(_:)), NSSelectorFromString("insertNewlineIgnoringFieldEditor:"):
            perform(row: view.table.selectedRow, copyOnly: NSEvent.modifierFlags.contains(.option))
        case #selector(NSResponder.cancelOperation(_:)):
            dismiss(restoreFocus: true)
        default:
            return false
        }
        return true
    }

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let row = rows[row]
        return LauncherCell(row: row, pinSlot: row.appURL.flatMap { pins.slot(of: $0.path) })
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updatePinHint()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        guard rows.indices.contains(view.table.clickedRow), let url = rows[view.table.clickedRow].appURL else { return }
        let title = pins.slot(of: url.path) == nil ? "Pin to Quickspace" : "Unpin from Quickspace"
        let item = NSMenuItem(title: title, action: #selector(togglePinFromMenu), keyEquivalent: "")
        item.target = self
        item.tag = view.table.clickedRow
        menu.addItem(item)
    }

    @objc private func togglePinFromMenu(_ sender: NSMenuItem) { togglePin(row: sender.tag) }

    private func updatePinHint() {
        let row = view.table.selectedRow
        view.setPinHint(rows.indices.contains(row) && rows[row].appURL != nil)
    }

    /// Drops pins for apps that are no longer installed, saves, and redraws the icon strip.
    private func refreshPins() {
        let names = Dictionary(apps.compactMap { row in row.appURL.map { ($0.path, row.title) } },
                               uniquingKeysWith: { first, _ in first })
        pins = pins.pruned(keeping: Set(names.keys))
        UserDefaults.standard.set(pins.paths, forKey: Launcher.pinsKey)
        view.setPinned(pins.paths.map { PinnedItem(url: URL(fileURLWithPath: $0), name: names[$0] ?? $0) })
    }

    private func openPinned(slot: Int) {
        guard let path = pins.path(forSlot: slot) else { return }
        dismiss(restoreFocus: false)
        actions.open(URL(fileURLWithPath: path, isDirectory: true))
    }

    private func togglePin(row index: Int) {
        guard rows.indices.contains(index), let url = rows[index].appURL else {
            view.setNotice("Select an app to pin it with ⌘P.")
            return
        }
        let name = rows[index].title
        switch pins.toggle(url.path) {
        case .pinned(let slot): view.setNotice("Pinned \(name) as ⌘\(slot).")
        case .unpinned: view.setNotice("Unpinned \(name).")
        case .full:
            view.setNotice("You can pin up to \(PinnedApps.limit) apps. Unpin one first.")
            return
        }
        refreshPins()
        let selected = view.table.selectedRow
        view.table.reloadData()
        if selected >= 0 { select(selected) }
    }

    @objc private func openClickedRow() { perform(row: view.table.clickedRow, copyOnly: false) }

    private func moveSelection(by offset: Int) {
        guard !rows.isEmpty else { return }
        let current = view.table.selectedRow
        let next = current == -1 ? (offset > 0 ? 0 : rows.count - 1) :
            (current + offset + rows.count) % rows.count
        select(next)
    }

    private func select(_ index: Int) {
        guard rows.indices.contains(index) else { return }
        view.table.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
        view.table.scrollRowToVisible(index)
    }

    private func switchMode(to newMode: SearchMode) {
        let current = LauncherQuery(view.search.stringValue, mode: mode)
        mode = newMode
        view.search.stringValue = current.text
        panel.makeFirstResponder(view.search)
        updateResults()
    }

    private func perform(row index: Int, copyOnly: Bool) {
        guard rows.indices.contains(index) else { return }
        switch rows[index].action {
        case .mode(let next):
            mode = next
            view.search.stringValue = ""
            panel.makeFirstResponder(view.search)
            updateResults()
        case .emoji(let glyph):
            guard actions.copy(glyph) else {
                view.setNotice("Couldn’t copy the emoji. Try again.")
                return
            }
            remember(glyph)
            if copyOnly {
                dismiss(restoreFocus: true)
            } else if let target = previousApp, !target.isTerminated, WorkspaceActions.canSendKeys {
                dismiss(restoreFocus: false)
                actions.paste(in: target)
            } else {
                let message = WorkspaceActions.canSendKeys ? "Copied \(glyph). Paste it with ⌘V." :
                    "Copied \(glyph). Enable Accessibility in the Quickspace menu for direct paste."
                view.setNotice(message)
            }
        case .open(let url):
            dismiss(restoreFocus: false)
            actions.open(url)
        case .browserTab:
            guard WorkspaceActions.canSendKeys else {
                view.setNotice("Enable Accessibility in the Quickspace menu to open a new tab.")
                return
            }
            dismiss(restoreFocus: false)
            actions.newBrowserTab()
        }
    }

    private func remember(_ glyph: String) {
        var recent = UserDefaults.standard.stringArray(forKey: "recentEmoji") ?? []
        recent.removeAll { $0 == glyph }
        recent.insert(glyph, at: 0)
        UserDefaults.standard.set(Array(recent.prefix(12)), forKey: "recentEmoji")
    }

    private func favoriteEmoji() -> [LauncherRow] {
        let recent = UserDefaults.standard.stringArray(forKey: "recentEmoji") ?? []
        var seen = Set<String>()
        return (recent + EmojiCatalog.favorites).filter { seen.insert($0).inserted }
            .compactMap { EmojiCatalog.entry(for: $0) }.map(LauncherRow.emoji)
    }

    private func cancelSearch() {
        revision += 1
        pendingSearch?.cancel()
        pendingSearch = nil
        documentSearch.stop()
    }

    private func updateResults() {
        cancelSearch()
        let query = LauncherQuery(view.search.stringValue, mode: mode)
        view.updateMode(query.mode, inputMode: mode)
        let phrase = SearchPhrase(query.text)
        switch query.mode {
        case .all:
            if query.text.isEmpty {
                populate(LauncherRow.commands + Array(favoriteEmoji().prefix(6)), label: "Quick actions")
            } else {
                let emoji = matchedEmoji(phrase, limit: 16)
                let candidates = LauncherRow.commands + apps + LauncherRow.settings + emoji
                populate(rankedMatches(candidates, for: phrase, limit: 60, search: \.search), label: "Results")
            }
        case .emoji:
            populate(query.text.isEmpty ? favoriteEmoji() : matchedEmoji(phrase, limit: 100),
                     label: query.text.isEmpty ? "Recent and popular" : "Emoji results")
        case .apps:
            populate(rankedMatches(apps, for: phrase, limit: query.text.isEmpty ? apps.count : 60, search: \.search),
                     label: "Applications")
        case .docs:
            updateDocuments(query)
        case .settings:
            let settings = LauncherRow.settings
            populate(rankedMatches(settings, for: phrase, limit: settings.count, search: \.search),
                     label: "System Settings")
        }
    }

    private func matchedEmoji(_ phrase: SearchPhrase, limit: Int) -> [LauncherRow] {
        rankedMatches(EmojiCatalog.entries, for: phrase, limit: limit, search: \.search).map(LauncherRow.emoji)
    }

    private func updateDocuments(_ input: LauncherQuery) {
        let drive = input.driveSearchURL.map {
            LauncherRow(input.text.isEmpty ? "Open Google Drive" : "Search Google Drive",
                        input.text.isEmpty ? "Open My Drive in your browser" : "Search for “\(input.text)” in your browser",
                        kind: "Web", icon: .symbol("globe"), action: .open($0))
        }
        let links = drive.map { [$0] } ?? []
        guard input.text.count >= 2 else {
            populate(links, label: "Documents", notice: "Type at least two characters to find local documents.")
            return
        }

        populate(links, label: "Searching local documents…", selectFirst: false)
        let request = revision
        let task = DispatchWorkItem { [weak self] in
            guard let self, self.revision == request else { return }
            self.documentSearch.start(input.text) { [weak self] urls in
                guard let self, self.revision == request else { return }
                let selectedDrive = self.view.table.selectedRow == 0 && !links.isEmpty
                let ordered = urls.sorted { ($0.lastPathComponent.localizedLowercase, $0.path) <
                    ($1.lastPathComponent.localizedLowercase, $1.path) }.map(LauncherRow.document)
                let phrase = SearchPhrase(input.text)
                let ranked = rankedMatches(ordered, for: phrase, limit: 60, search: \.search)
                let matches = ranked.isEmpty ? Array(ordered.prefix(60)) : ranked
                self.populate(matches + links, label: "Documents",
                              notice: matches.isEmpty ? "No local documents found." : nil)
                if selectedDrive { self.select(matches.count) }
            }
        }
        pendingSearch = task
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(150), execute: task)
    }

    private func populate(_ results: [LauncherRow], label: String, notice: String? = nil, selectFirst: Bool = true) {
        rows = results
        view.setResults(title: label, count: results.count)
        view.setNotice(notice)
        view.table.deselectAll(nil)
        view.table.reloadData()
        if selectFirst { select(0) }
    }
}
