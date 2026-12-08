import Foundation

public struct EmojiEntry {
    public let glyph: String
    public let name: String
    public let search: SearchText
}

public enum EmojiCatalog {
    public static let entries: [EmojiEntry] = {
        let embedded = Bundle.main.url(forResource: "Quickspace_QuickspaceCore", withExtension: "bundle")
            .flatMap { Bundle(url: $0) }
        guard let url = (embedded ?? Bundle.module).url(forResource: "emoji", withExtension: "tsv"),
              let data = try? String(contentsOf: url, encoding: .utf8) else { return [] }

        return data.split(whereSeparator: \.isNewline).compactMap { row in
            let columns = row.split(separator: "\t", omittingEmptySubsequences: false)
            guard columns.count == 2, !columns[0].isEmpty, !columns[1].isEmpty else { return nil }
            let glyph = String(columns[0])
            let name = String(columns[1])
            let shortcuts = glyph == "👍" ? ["+1"] : (glyph == "👎" ? ["-1"] : [])
            return EmojiEntry(glyph: glyph, name: name,
                              search: SearchText(name, keywords: aliases[glyph] ?? "", exactMatches: [glyph] + shortcuts))
        }
    }()

    public static let favorites = ["😂", "❤️", "👍", "🔥", "🙌", "🎉", "😊", "🤔", "✅", "👀", "🙏", "💯"]
    private static let byGlyph = Dictionary(uniqueKeysWithValues: entries.map { ($0.glyph, $0) })

    public static func entry(for glyph: String) -> EmojiEntry? { byGlyph[glyph] }

    private static let aliases = [
        "😂": "lol laugh laughing cry tears joy",
        "🤣": "rofl lol laugh laughing rolling",
        "❤️": "love red heart",
        "👍": "yes okay ok approve like",
        "👎": "no dislike",
        "🙌": "hooray praise high five hands",
        "🎉": "tada party birthday celebrate confetti",
        "😊": "smile blush happy",
        "🤔": "hmm think thinking wonder",
        "✅": "check done complete correct yes tick",
        "🙏": "please thanks prayer pray high five",
        "💯": "100 hundred perfect",
        "🥲": "smile tear bittersweet",
        "💀": "dead skull lol",
        "🫠": "melt melting awkward",
        "🫡": "salute respect",
        "🚀": "launch ship rocket",
        "👀": "look watching eyes",
        "😭": "cry sob sad tears",
        "💅": "nails polish manicure",
        "🤷": "shrug dunno whatever",
        "💩": "poop poo shit",
        "🤝": "deal hand shake agreement",
        "🙈": "shy embarrassed monkey",
        "🫶": "heart hands love",
        "✨": "sparkle sparkles stars magic",
        "🧡": "orange heart love"
    ]
}
