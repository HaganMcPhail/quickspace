import AppKit
import QuickspaceCore

final class LauncherPanel: NSPanel {
    var onCancel: (() -> Void)?
    var onPinnedShortcut: ((Int) -> Void)?
    var onTogglePin: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func cancelOperation(_ sender: Any?) { onCancel?() }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, let key = event.charactersIgnoringModifiers {
            if key == "p" {
                onTogglePin?()
                return true
            }
            if let slot = Int(key), (1...PinnedApps.limit).contains(slot) {
                onPinnedShortcut?(slot)
                return true
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

struct PinnedItem {
    let url: URL
    let name: String
}

/// Compact app icons with ⌘N captions, shown at the right end of the search line.
private final class PinnedStrip: NSStackView {
    var onOpen: ((Int) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        orientation = .horizontal
        alignment = .top
        spacing = 6
        setHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    required init?(coder: NSCoder) { return nil }

    func set(_ items: [PinnedItem]) {
        for view in arrangedSubviews {
            removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        for (index, item) in items.enumerated() {
            let slot = index + 1
            let button = NSButton(image: NSWorkspace.shared.icon(forFile: item.url.path), target: self,
                                  action: #selector(open(_:)))
            button.isBordered = false
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleProportionallyUpOrDown
            button.tag = slot
            button.toolTip = "\(item.name) (⌘\(slot))"
            button.setAccessibilityLabel("\(item.name), pinned app \(slot)")
            button.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: 24),
                button.heightAnchor.constraint(equalToConstant: 24)
            ])
            let caption = NSTextField(labelWithString: "⌘\(slot)")
            style(caption, size: 9, weight: .medium, color: .secondaryLabelColor)
            let item = NSStackView(views: [button, caption])
            item.orientation = .vertical
            item.alignment = .centerX
            item.spacing = 1
            addArrangedSubview(item)
        }
        isHidden = items.isEmpty
    }

    @objc private func open(_ sender: NSButton) { onOpen?(sender.tag) }
}

private final class ResultsTable: NSTableView {
    override var acceptsFirstResponder: Bool { false }
}

final class LauncherView: NSView {
    let search = NSTextField()
    let table: NSTableView = ResultsTable()
    var onMode: ((SearchMode) -> Void)?
    var onPinnedOpen: ((Int) -> Void)? {
        get { pinnedStrip.onOpen }
        set { pinnedStrip.onOpen = newValue }
    }

    private let section = NSTextField(labelWithString: "")
    private let count = NSTextField(labelWithString: "")
    private let footer = NSTextField(labelWithString: "")
    private static let defaultHint = "↑ ↓  Navigate      ↩  Run      esc  Close"
    private static let appHint = "↑ ↓  Navigate      ↩  Run      ⌘P  Pin      esc  Close"
    private let shortcutHint = NSTextField(labelWithString: LauncherView.defaultHint)
    private let pinnedStrip = PinnedStrip()
    private let empty = NSTextField(labelWithString: "No matches")
    private var modeButtons: [NSButton] = []

    init() {
        super.init(frame: .zero)
        appearance = NSAppearance(named: .darkAqua)
        wantsLayer = true
        layer?.cornerRadius = 17
        layer?.masksToBounds = true

        let material = NSVisualEffectView()
        material.material = .hudWindow
        material.blendingMode = .behindWindow
        material.state = .active
        let border = NSView()
        border.wantsLayer = true
        border.layer?.cornerRadius = 17
        border.layer?.borderWidth = 1
        border.layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor
        addSubview(material)
        addSubview(border)
        for background in [material, border] {
            background.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                background.leadingAnchor.constraint(equalTo: leadingAnchor),
                background.trailingAnchor.constraint(equalTo: trailingAnchor),
                background.topAnchor.constraint(equalTo: topAnchor),
                background.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
        }

        let brandIcon = NSImageView(image: NSImage(systemSymbolName: "bolt.circle.fill", accessibilityDescription: nil) ?? NSImage())
        brandIcon.symbolConfiguration = .init(pointSize: 17, weight: .semibold)
        brandIcon.contentTintColor = NSColor(calibratedRed: 0.65, green: 0.89, blue: 1, alpha: 1)
        let brand = NSTextField(labelWithString: "QUICKSPACE")
        style(brand, size: 12, weight: .bold, color: .labelColor)
        let header = stack([brandIcon, brand], spacing: 7)

        let magnifier = NSImageView(image: NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil) ?? NSImage())
        magnifier.symbolConfiguration = .init(pointSize: 18, weight: .medium)
        magnifier.contentTintColor = .secondaryLabelColor
        search.font = .systemFont(ofSize: 23, weight: .regular)
        search.isBordered = false
        search.drawsBackground = false
        search.focusRingType = .none
        search.lineBreakMode = .byTruncatingTail
        search.setAccessibilityLabel("Search Quickspace")
        search.setContentHuggingPriority(.init(1), for: .horizontal)
        search.setContentCompressionResistancePriority(.init(1), for: .horizontal)
        pinnedStrip.isHidden = true
        let searchLine = stack([magnifier, search, pinnedStrip], spacing: 13)
        searchLine.distribution = .fill

        modeButtons = SearchMode.allCases.enumerated().map { index, mode in
            let button = NSButton(title: mode.rawValue, target: self, action: #selector(chooseMode(_:)))
            button.tag = index
            button.setButtonType(.pushOnPushOff)
            button.bezelStyle = .roundRect
            return button
        }
        let filters = stack(modeButtons, spacing: 7)
        let topRule = makeRule()
        let bottomRule = makeRule()
        style(section, size: 11, weight: .semibold, color: .secondaryLabelColor)
        style(count, size: 11, weight: .medium, color: .secondaryLabelColor)
        style(footer, size: 11, weight: .medium, color: .secondaryLabelColor)
        style(shortcutHint, size: 11, weight: .medium, color: .secondaryLabelColor)
        style(empty, size: 15, weight: .medium, color: .secondaryLabelColor)
        empty.setAccessibilityElement(true)

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = table
        table.frame = NSRect(x: 0, y: 0, width: 610, height: 1)
        table.autoresizingMask = [.width]
        table.backgroundColor = .clear
        table.headerView = nil
        table.rowHeight = 48
        table.intercellSpacing = NSSize(width: 0, height: 4)
        table.selectionHighlightStyle = .regular
        table.allowsEmptySelection = true
        table.setAccessibilityLabel("Launcher results")
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("result"))
        column.width = 610
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)

        let content: [NSView] = [header, searchLine, filters, topRule, section, count, scroll, empty, bottomRule, footer, shortcutHint]
        for view in content {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 23),
            header.topAnchor.constraint(equalTo: topAnchor, constant: 17),
            searchLine.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            searchLine.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -23),
            searchLine.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 13),
            searchLine.heightAnchor.constraint(equalToConstant: 38),
            search.widthAnchor.constraint(greaterThanOrEqualToConstant: 200),
            magnifier.widthAnchor.constraint(equalToConstant: 22),
            filters.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            filters.topAnchor.constraint(equalTo: searchLine.bottomAnchor, constant: 7),
            topRule.topAnchor.constraint(equalTo: filters.bottomAnchor, constant: 11),
            topRule.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            topRule.trailingAnchor.constraint(equalTo: searchLine.trailingAnchor),
            topRule.heightAnchor.constraint(equalToConstant: 1),
            section.topAnchor.constraint(equalTo: topRule.bottomAnchor, constant: 9),
            section.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            count.centerYAnchor.constraint(equalTo: section.centerYAnchor),
            count.trailingAnchor.constraint(equalTo: searchLine.trailingAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            scroll.topAnchor.constraint(equalTo: section.bottomAnchor, constant: 6),
            scroll.bottomAnchor.constraint(equalTo: bottomRule.topAnchor, constant: -5),
            empty.centerXAnchor.constraint(equalTo: scroll.centerXAnchor),
            empty.centerYAnchor.constraint(equalTo: scroll.centerYAnchor),
            bottomRule.leadingAnchor.constraint(equalTo: topRule.leadingAnchor),
            bottomRule.trailingAnchor.constraint(equalTo: topRule.trailingAnchor),
            bottomRule.heightAnchor.constraint(equalToConstant: 1),
            bottomRule.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -40),
            footer.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            footer.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -23),
            footer.centerYAnchor.constraint(equalTo: bottomRule.bottomAnchor, constant: 20),
            shortcutHint.trailingAnchor.constraint(equalTo: searchLine.trailingAnchor),
            shortcutHint.centerYAnchor.constraint(equalTo: footer.centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) { return nil }

    func updateMode(_ mode: SearchMode, inputMode: SearchMode) {
        for (button, item) in zip(modeButtons, SearchMode.allCases) {
            button.state = mode == item ? .on : .off
        }
        switch inputMode {
        case .all: search.placeholderString = "Search apps, emoji, settings, and commands…"
        case .emoji: search.placeholderString = "Search emoji…"
        case .apps: search.placeholderString = "Search installed apps…"
        case .docs: search.placeholderString = "Search document names…"
        case .settings: search.placeholderString = "Search System Settings…"
        }
    }

    func setResults(title: String, count resultCount: Int) {
        section.stringValue = title
        count.stringValue = resultCount == 1 ? "1 result" : "\(resultCount) results"
        empty.isHidden = resultCount != 0
    }

    func setPinned(_ items: [PinnedItem]) {
        pinnedStrip.set(items)
        // Keep the full placeholder readable as the pinned strip takes more of the search line.
        let size: CGFloat = switch items.count {
        case ...3: 23
        case 4...6: 19
        case 7...8: 16
        default: 14
        }
        search.font = .systemFont(ofSize: size, weight: .regular)
    }

    func setPinHint(_ visible: Bool) {
        shortcutHint.stringValue = visible ? Self.appHint : Self.defaultHint
    }

    func setNotice(_ notice: String?) {
        footer.stringValue = notice ?? "Try :party for emoji or docs budget for files"
        shortcutHint.isHidden = notice != nil
    }

    @objc private func chooseMode(_ sender: NSButton) {
        onMode?(SearchMode.allCases[sender.tag])
    }

    private func makeRule() -> NSView {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.13).cgColor
        return view
    }
}

final class LauncherCell: NSTableCellView {
    init(row: LauncherRow, pinSlot: Int? = nil) {
        super.init(frame: .zero)
        let tile = NSView()
        tile.wantsLayer = true
        tile.layer?.cornerRadius = 8
        tile.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.10).cgColor
        let icon: NSView
        switch row.icon {
        case .symbol(let name):
            let image = NSImageView(image: NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage())
            image.symbolConfiguration = .init(pointSize: 16, weight: .medium)
            image.contentTintColor = .labelColor
            icon = image
        case .emoji(let glyph):
            let label = NSTextField(labelWithString: glyph)
            label.font = .systemFont(ofSize: 21)
            icon = label
        case .app(let url):
            let image = NSImageView(image: NSWorkspace.shared.icon(forFile: url.path))
            image.imageScaling = .scaleProportionallyDown
            image.translatesAutoresizingMaskIntoConstraints = false
            image.widthAnchor.constraint(equalToConstant: 27).isActive = true
            image.heightAnchor.constraint(equalToConstant: 27).isActive = true
            icon = image
        }

        let title = NSTextField(labelWithString: row.title)
        let subtitle = NSTextField(labelWithString: row.subtitle)
        let kind = NSTextField(labelWithString: pinSlot.map { "⌘\($0)" } ?? row.kind)
        style(title, size: 13, weight: .semibold, color: .labelColor)
        style(subtitle, size: 11, weight: .regular, color: .secondaryLabelColor)
        style(kind, size: 10, weight: .medium, color: .secondaryLabelColor)
        title.lineBreakMode = .byTruncatingTail
        subtitle.lineBreakMode = .byTruncatingTail
        kind.setContentCompressionResistancePriority(.required, for: .horizontal)
        textField = title
        let hasSubtitle = !row.subtitle.isEmpty
        subtitle.isHidden = !hasSubtitle

        addSubview(tile)
        tile.addSubview(icon)
        for view in [title, subtitle, kind] { addSubview(view) }
        for view in [tile, icon, title, subtitle, kind] as [NSView] { view.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([
            tile.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            tile.centerYAnchor.constraint(equalTo: centerYAnchor),
            tile.widthAnchor.constraint(equalToConstant: 34),
            tile.heightAnchor.constraint(equalToConstant: 34),
            icon.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
            title.leadingAnchor.constraint(equalTo: tile.trailingAnchor, constant: 11),
            hasSubtitle
                ? title.bottomAnchor.constraint(equalTo: centerYAnchor, constant: 1)
                : title.centerYAnchor.constraint(equalTo: centerYAnchor),
            subtitle.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            subtitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 2),
            kind.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -13),
            kind.centerYAnchor.constraint(equalTo: centerYAnchor),
            title.trailingAnchor.constraint(lessThanOrEqualTo: kind.leadingAnchor, constant: -12),
            subtitle.trailingAnchor.constraint(lessThanOrEqualTo: kind.leadingAnchor, constant: -12)
        ])
    }

    required init?(coder: NSCoder) { return nil }
}

@MainActor
private func stack(_ views: [NSView], spacing: CGFloat) -> NSStackView {
    let stack = NSStackView(views: views)
    stack.orientation = .horizontal
    stack.alignment = .centerY
    stack.spacing = spacing
    return stack
}

@MainActor
private func style(_ label: NSTextField, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
    label.font = .systemFont(ofSize: size, weight: weight)
    label.textColor = color
}
