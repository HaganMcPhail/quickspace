import QuickspaceCore
import XCTest

final class SystemSettingTests: XCTestCase {
    func testSettingsScope() {
        XCTAssertEqual(LauncherQuery("display settings").mode, .all)
        XCTAssertEqual(LauncherQuery("settings ").mode, .settings)
        XCTAssertEqual(LauncherQuery("SETTINGS screen resolution").mode, .settings)
        XCTAssertEqual(LauncherQuery("SETTINGS screen resolution").text, "screen resolution")
        XCTAssertEqual(LauncherQuery("Settings Utility", mode: .apps).text, "Settings Utility")
    }

    func testPaneSearchFindsNamesAndCommonTerms() {
        let cases = [
            ("display", "Displays"), ("display settings", "Displays"), ("screen resolution", "Displays"),
            ("settings monitor", "Displays"), ("wifi", "Wi-Fi"), ("dark mode", "Appearance"),
            ("audio output", "Sound"), ("camera permissions", "Privacy & Security"),
            ("disk space", "Storage"), ("software update", "Software Update")
        ]
        for (text, expected) in cases {
            let query = LauncherQuery(text)
            let results = rankedMatches(SystemSetting.panes, for: SearchPhrase(query.text), limit: 1, search: \.search)
            XCTAssertEqual(results.first?.name, expected, text)
        }
        XCTAssertTrue(rankedMatches(SystemSetting.panes, for: SearchPhrase("banana"), limit: 1, search: \.search).isEmpty)
    }

    func testDisplaysOpensItsPaneRatherThanTheSettingsHomePage() throws {
        let pane = try XCTUnwrap(SystemSetting.panes.first { $0.name == "Displays" })
        XCTAssertEqual(pane.url.absoluteString, "x-apple.systempreferences:com.apple.Displays-Settings.extension")
        XCTAssertEqual(Set(SystemSetting.panes.map(\.url)).count, SystemSetting.panes.count)
        XCTAssertTrue(SystemSetting.panes.allSatisfy { $0.url.scheme == "x-apple.systempreferences" })
    }
}
