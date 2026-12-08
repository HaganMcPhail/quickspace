import AppKit
import QuickspaceCore

struct AppEntry {
    let url: URL
    let name: String
    let search: SearchText

    static func installed() -> [AppEntry] {
        let manager = FileManager.default
        let homeApps = manager.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        let folders = [homeApps, URL(fileURLWithPath: "/Applications", isDirectory: true),
                       URL(fileURLWithPath: "/System/Applications", isDirectory: true)]
        var urls = Set<URL>()
        let finder = URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app", isDirectory: true)
        if manager.fileExists(atPath: finder.path) { urls.insert(finder) }
        for folder in folders {
            guard let files = manager.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey, .localizedNameKey],
                                                 options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let url as URL in files where url.pathExtension.lowercased() == "app" {
                files.skipDescendants()
                let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                if values?.isDirectory == true || values?.isSymbolicLink == true {
                    urls.insert(url.standardizedFileURL)
                }
            }
        }

        return urls.filter { $0 != Bundle.main.bundleURL.standardizedFileURL }.map { url in
            let filename = url.deletingPathExtension().lastPathComponent
            let localized = (try? url.resourceValues(forKeys: [.localizedNameKey]))?.localizedName ?? filename
            let name = localized.lowercased().hasSuffix(".app") ? String(localized.dropLast(4)) : localized
            return AppEntry(url: url, name: name, search: SearchText(name, keywords: filename))
        }.sorted { ($0.name.localizedLowercase, $0.url.path) < ($1.name.localizedLowercase, $1.url.path) }
    }
}

@MainActor
final class DocumentSearch: NSObject {
    private var query: NSMetadataQuery?
    private var completion: (([URL]) -> Void)?

    func start(_ text: String, completion: @escaping ([URL]) -> Void) {
        stop()
        let terms = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !terms.isEmpty else { completion([]); return }
        let extensions = ["pdf", "doc", "docx", "pages", "rtf", "rtfd", "txt", "md", "markdown", "odt", "csv",
                          "xls", "xlsx", "numbers", "ppt", "pptx", "key", "odp", "ods", "epub", "gdoc", "gsheet", "gslides"]
        let nameFilters = terms.map { NSPredicate(format: "%K CONTAINS[cd] %@", NSMetadataItemFSNameKey, $0) }
        let extensionFilters = extensions.map { NSPredicate(format: "%K ENDSWITH[cd] %@", NSMetadataItemFSNameKey, "." + $0) }
        let query = NSMetadataQuery()
        query.searchScopes = [NSMetadataQueryUserHomeScope]
        query.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSCompoundPredicate(andPredicateWithSubpredicates: nameFilters),
            NSCompoundPredicate(orPredicateWithSubpredicates: extensionFilters)
        ])
        self.query = query
        self.completion = completion
        NotificationCenter.default.addObserver(self, selector: #selector(didGather(_:)),
                                               name: .NSMetadataQueryDidFinishGathering, object: query)
        if !query.start() {
            stop()
            completion([])
        }
    }

    func stop() {
        if let query {
            NotificationCenter.default.removeObserver(self, name: .NSMetadataQueryDidFinishGathering, object: query)
            query.stop()
        }
        query = nil
        completion = nil
    }

    @objc private func didGather(_ notification: Notification) {
        guard let query, let source = notification.object as? NSMetadataQuery, query === source else { return }
        query.disableUpdates()
        let documents = query.results.compactMap { ($0 as? NSMetadataItem)?.value(forAttribute: NSMetadataItemURLKey) as? URL }
        let completion = self.completion
        stop()
        completion?(documents)
    }
}
