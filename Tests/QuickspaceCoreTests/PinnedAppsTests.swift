import QuickspaceCore
import XCTest

final class PinnedAppsTests: XCTestCase {
    func testPinsAreAssignedSlotsInOrder() {
        var pins = PinnedApps()
        XCTAssertEqual(pins.toggle("/A.app"), .pinned(slot: 1))
        XCTAssertEqual(pins.toggle("/B.app"), .pinned(slot: 2))
        XCTAssertEqual(pins.slot(of: "/B.app"), 2)
        XCTAssertEqual(pins.path(forSlot: 1), "/A.app")
        XCTAssertNil(pins.path(forSlot: 3))
        XCTAssertNil(pins.path(forSlot: 0))
        XCTAssertNil(pins.slot(of: "/C.app"))
    }

    func testUnpinShiftsLaterAppsUp() {
        var pins = PinnedApps(paths: ["/A.app", "/B.app", "/C.app"])
        XCTAssertEqual(pins.toggle("/A.app"), .unpinned)
        XCTAssertEqual(pins.slot(of: "/B.app"), 1)
        XCTAssertEqual(pins.slot(of: "/C.app"), 2)
    }

    func testLimitIsNine() {
        var pins = PinnedApps()
        for index in 1...9 { XCTAssertEqual(pins.toggle("/\(index).app"), .pinned(slot: index)) }
        XCTAssertEqual(pins.toggle("/10.app"), .full)
        XCTAssertEqual(pins.paths.count, 9)
        XCTAssertEqual(pins.toggle("/9.app"), .unpinned)
        XCTAssertEqual(pins.toggle("/10.app"), .pinned(slot: 9))
    }

    func testInitDedupesAndCaps() {
        let pins = PinnedApps(paths: ["/A.app", "/A.app"] + (1...12).map { "/\($0).app" })
        XCTAssertEqual(pins.paths.count, 9)
        XCTAssertEqual(pins.paths.first, "/A.app")
        XCTAssertEqual(Set(pins.paths).count, 9)
    }

    func testPruneKeepsOrderOfAvailableApps() {
        let pins = PinnedApps(paths: ["/A.app", "/B.app", "/C.app"])
        let pruned = pins.pruned(keeping: ["/A.app", "/C.app"])
        XCTAssertEqual(pruned.paths, ["/A.app", "/C.app"])
        XCTAssertEqual(pruned.slot(of: "/C.app"), 2)
    }
}
