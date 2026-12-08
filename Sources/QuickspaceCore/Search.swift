import Foundation

public enum SearchMode: String, CaseIterable {
    case all = "All"
    case emoji = "Emoji"
    case apps = "Apps"
    case docs = "Docs"
    case settings = "Settings"

    fileprivate static let prefixes = Dictionary(uniqueKeysWithValues:
        allCases.filter { $0 != .all }.map { ($0.rawValue.lowercased(), $0) }
    )
}

public struct LauncherQuery: Equatable {
    public let mode: SearchMode
    public let text: String

    public init(_ input: String, mode: SearchMode = .all) {
        let trimmed = String(input.drop(while: \.isWhitespace))
        if mode == .all && trimmed.hasPrefix(":") {
            self.mode = .emoji
            text = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
        } else if mode == .all,
                  let split = trimmed.firstIndex(where: \.isWhitespace),
                  let prefix = SearchMode.prefixes[trimmed[..<split].lowercased()] {
            self.mode = prefix
            text = String(trimmed[split...]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            self.mode = mode
            text = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    public var driveSearchURL: URL? {
        if text.isEmpty { return URL(string: "https://drive.google.com/drive/my-drive") }
        var url = URLComponents()
        url.scheme = "https"
        url.host = "drive.google.com"
        url.path = "/drive/search"
        url.queryItems = [URLQueryItem(name: "q", value: text)]
        // Drive uses form-style query parsing, where an unescaped plus means a space.
        url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return url.url
    }
}

public struct SearchText {
    private let title: String
    private let words: [Substring]
    private let keywords: [Substring]
    private let exactMatches: [String]

    public init(_ title: String, keywords: String = "", exactMatches: [String] = []) {
        self.title = Self.normalize(title)
        words = self.title.split(separator: " ")
        self.keywords = Self.normalize(keywords).split(separator: " ")
        self.exactMatches = exactMatches
    }

    public func score(for query: SearchPhrase) -> Int? {
        if query.raw.isEmpty { return 0 }
        if exactMatches.contains(query.raw) { return 1_000 }
        guard !query.terms.isEmpty else { return nil }
        if title == query.normalized { return 500 }
        if title.hasPrefix(query.normalized) { return 300 }
        var score = 0
        for term in query.terms {
            if words.contains(term) { score += 12 }
            else if words.contains(where: { $0.hasPrefix(term) }) { score += 9 }
            else if keywords.contains(term) { score += 6 }
            else if words.contains(where: { $0.contains(term) }) { score += 4 }
            else if keywords.contains(where: { $0.hasPrefix(term) }) { score += 2 }
            else { return nil }
        }
        return min(score, 299)
    }

    fileprivate static func normalize(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ")
    }
}

public struct SearchPhrase {
    fileprivate let raw: String
    fileprivate let normalized: String
    fileprivate let terms: [Substring]

    public init(_ text: String) {
        raw = text
        normalized = SearchText.normalize(text)
        terms = normalized.split(separator: " ")
    }
}

public func rankedMatches<Candidate>(_ candidates: [Candidate], for phrase: SearchPhrase,
                                     limit: Int, search: KeyPath<Candidate, SearchText>) -> [Candidate] {
    let results = candidates.enumerated().compactMap { index, candidate in
        candidate[keyPath: search].score(for: phrase).map { (index, $0, candidate) }
    }.sorted { ($0.1, -$0.0) > ($1.1, -$1.0) }
    return results.prefix(limit).map { $0.2 }
}
