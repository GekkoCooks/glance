import CoreGraphics
import XCTest
@testable import GlanceCore

final class PresentationTests: XCTestCase {
    func next(_ m: PanelMode, _ e: PresentationEvent, key: Bool = true) -> PanelMode {
        Presentation.next(m, e, panelIsKey: key)
    }

    func test_hotkey() {
        XCTAssertEqual(next(.expanded, .hotkey, key: true), .tucked)
        XCTAssertEqual(next(.expanded, .hotkey, key: false), .expanded) // focus instead
        XCTAssertEqual(next(.tucked, .hotkey), .expanded)
        XCTAssertEqual(next(.hidden, .hotkey), .expanded)
    }

    func test_escapeAndTuckButtonTuck() {
        XCTAssertEqual(next(.expanded, .escape), .tucked)
        XCTAssertEqual(next(.expanded, .tuckButton), .tucked)
        XCTAssertEqual(next(.tucked, .escape), .tucked)
    }

    func test_geckoClickAndMenuBar() {
        XCTAssertEqual(next(.tucked, .geckoClicked), .expanded)
        XCTAssertEqual(next(.expanded, .menuBarClicked, key: false), .tucked)
        XCTAssertEqual(next(.tucked, .menuBarClicked), .expanded)
        XCTAssertEqual(next(.hidden, .menuBarClicked), .expanded)
    }

    func test_hideAndShowGecko() {
        XCTAssertEqual(next(.expanded, .hideGecko), .hidden)
        XCTAssertEqual(next(.tucked, .hideGecko), .hidden)
        XCTAssertEqual(next(.hidden, .showGecko), .tucked)
        XCTAssertEqual(next(.expanded, .showGecko), .expanded)
    }
}

final class GeckoGeometryTests: XCTestCase {
    // A 1440×875 visible area starting at y = 0 (AppKit coordinates, origin bottom-left).
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 875)
    let size = CGSize(width: 340, height: 420)

    func test_panelOpensWithItsTopRightAtTheAnchor() {
        let f = GeckoGeometry.panelFrame(anchor: CGPoint(x: 1000, y: 800), size: size, in: screen)
        XCTAssertEqual(f, CGRect(x: 660, y: 380, width: 340, height: 420))
    }

    func test_panelIsPushedBackOnScreen() {
        // Gecko dragged to the bottom-left corner: the panel can't hang off the screen.
        let f = GeckoGeometry.panelFrame(anchor: CGPoint(x: 70, y: 70), size: size, in: screen)
        XCTAssertEqual(f, CGRect(x: 0, y: 0, width: 340, height: 420))
    }

    func test_geckoSitsInsideTheAnchorCorner() {
        let g = GeckoGeometry.geckoFrame(anchor: CGPoint(x: 1428, y: 863), in: screen)
        XCTAssertEqual(g, CGRect(x: 1368, y: 803, width: 60, height: 60))
    }

    func test_anchorOfPanelIsItsTopRight() {
        XCTAssertEqual(GeckoGeometry.anchor(ofPanel: CGRect(x: 660, y: 380, width: 340, height: 420)),
                       CGPoint(x: 1000, y: 800))
    }

    func test_bubbleGoesLeftOfGecko_orRightNearTheLeftEdge() {
        let bubble = CGSize(width: 120, height: 40)
        let right = GeckoGeometry.bubbleFrame(size: bubble, beside: CGRect(x: 1368, y: 803, width: 60, height: 60), in: screen)
        XCTAssertEqual(right, CGRect(x: 1242, y: 813, width: 120, height: 40))
        let left = GeckoGeometry.bubbleFrame(size: bubble, beside: CGRect(x: 10, y: 400, width: 60, height: 60), in: screen)
        XCTAssertEqual(left.minX, 76)
    }
}

@MainActor
final class GeckoStateTests: XCTestCase {
    func test_geckoAnchorPersists() {
        let d = UserDefaults(suiteName: "glance-tests-\(UUID().uuidString)")!
        let s = AppSettings(defaults: d)
        XCTAssertNil(s.geckoAnchor)
        s.geckoAnchor = CGPoint(x: 1000, y: 800)
        XCTAssertEqual(AppSettings(defaults: d).geckoAnchor, CGPoint(x: 1000, y: 800))
    }

    func test_bubbleText() {
        let f = Fixture(reminders: [
            T.item("a", "Late", due: T.day("2026-12-07")),
            T.item("b", "Today", due: T.at("2026-12-08 14:00")),
            T.item("c", "Later", due: T.day("2026-12-20")),
        ])
        XCTAssertEqual(f.vm.geckoHeadline, "2 left today")
        XCTAssertEqual(f.vm.geckoDetail, "1 overdue")
        XCTAssertTrue(f.vm.hasOverdue)
        f.vm.toggleCompleted(id: "a")
        f.vm.toggleCompleted(id: "b")
        XCTAssertEqual(f.vm.geckoHeadline, "All clear today")
        XCTAssertNil(f.vm.geckoDetail)
        XCTAssertFalse(f.vm.hasOverdue)
    }
}
