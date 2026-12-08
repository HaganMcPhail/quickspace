import Foundation
import QuickspaceCore
import XCTest

final class SearchTests: XCTestCase {
    func testModePrefixesDoNotCaptureOrdinaryAppNames() {
        let cases: [(String, SearchMode, String)] = [
            ("", .all, ""),
            ("  :tada: ", .emoji, "tada:"),
            (":", .emoji, ""),
            ("emoji heart hands", .emoji, "heart hands"),
            (" DOCS\tbudget Q4 ", .docs, "budget Q4"),
            ("docs ", .docs, ""),
            ("docs", .all, "docs"),
            ("Dock", .all, "Dock"),
            ("Emoji Studio", .emoji, "Studio"),
            ("App Store", .all, "App Store"),
            ("apps Xcode", .apps, "Xcode"),
            ("docsify", .all, "docsify")
        ]
        for (input, mode, text) in cases {
            let query = LauncherQuery(input)
            XCTAssertEqual(query.mode, mode, input)
            XCTAssertEqual(query.text, text, input)
        }
        XCTAssertEqual(LauncherQuery("Emoji Studio", mode: .apps).text, "Emoji Studio")
        XCTAssertEqual(LauncherQuery("docs budget", mode: .emoji).text, "docs budget")
    }

    func testRankingPrioritizesExactNamesThenPrefixesThenAliases() {
        struct Candidate { let name: String; let search: SearchText }
        let candidates = [
            Candidate(name: "Environment", search: SearchText("Environment", keywords: "code editor")),
            Candidate(name: "Editor", search: SearchText("Code Editor")),
            Candidate(name: "Code", search: SearchText("Code")),
            Candidate(name: "Color", search: SearchText("Color Picker")),
            Candidate(name: "Specialist", search: SearchText("Unicode"))
        ]
        func search(_ phrase: String, limit: Int = 10) -> [String] {
            rankedMatches(candidates, for: SearchPhrase(phrase), limit: limit, search: \.search).map(\.name)
        }
        XCTAssertEqual(search("coDE"), ["Code", "Editor", "Environment", "Specialist"])
        XCTAssertEqual(search("editor code"), ["Editor", "Environment"])
        XCTAssertEqual(search("code", limit: 2), ["Code", "Editor"])
        XCTAssertEqual(search("code missing"), [])
        XCTAssertEqual(search(""), candidates.map(\.name))
        XCTAssertEqual(search("🦄"), [])
        XCTAssertNotNil(SearchText("Résumé Q4").score(for: SearchPhrase("resume q4")))
        XCTAssertNotNil(SearchText("Visual Studio Code").score(for: SearchPhrase("vis stu")))
        XCTAssertNil(SearchText("Visual Studio Code").score(for: SearchPhrase("vis xcode")))
    }

    func testEmojiCatalogAndCommonQueries() throws {
        let entries = EmojiCatalog.entries
        XCTAssertEqual(entries.count, 3_773)
        XCTAssertEqual(Set(entries.map(\.glyph)).count, entries.count)
        for glyph in EmojiCatalog.favorites { XCTAssertNotNil(EmojiCatalog.entry(for: glyph)) }
        let cases = [
            ("tada", "🎉"), ("high five", "🙌"), ("red heart", "❤️"),
            ("melting face", "🫠"), ("thumbs up medium skin tone", "👍🏽"),
            ("+1", "👍"), ("-1", "👎"), ("🤷🏽‍♀️", "🤷🏽‍♀️"), ("flag japan", "🇯🇵")
        ]
        for (phrase, expected) in cases {
            let found = rankedMatches(entries, for: SearchPhrase(phrase), limit: 1, search: \.search)
            XCTAssertEqual(found.first?.glyph, expected, phrase)
        }
        XCTAssertTrue(rankedMatches(entries, for: SearchPhrase("unmatchable-no-result"), limit: 1, search: \.search).isEmpty)
    }

    func testDriveSearchEscapesReservedCharactersAndUnicode() throws {
        let search = LauncherQuery("docs q4 & rôle + 100% #high")
        let url = try XCTUnwrap(search.driveSearchURL)
        let parts = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(parts.scheme, "https")
        XCTAssertEqual(parts.host, "drive.google.com")
        XCTAssertEqual(parts.path, "/drive/search")
        XCTAssertEqual(parts.queryItems, [URLQueryItem(name: "q", value: "q4 & rôle + 100% #high")])
        XCTAssertTrue(url.absoluteString.contains("%2B"))
        XCTAssertNil(parts.fragment)
        XCTAssertEqual(LauncherQuery("", mode: .docs).driveSearchURL?.path, "/drive/my-drive")
    }
}
