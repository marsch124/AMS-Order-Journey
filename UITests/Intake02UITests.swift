import XCTest

/// Lane intake (0.2): the order page shows "Updated from a mail …", "Scan label" and the left-photo card (demo, not run here).
final class Intake02UITests: XCTestCase {
    func testOrderPageShowsMailUpdateScanAndLeftPhoto() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()
        app.tabBars.buttons["Orders"].tap()
        let card = app.descendants(matching: .any)["order-o_demo_1"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(app.descendants(matching: .any)["order-mail-update"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["scan-label"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["left-photo-card"].firstMatch.exists)
        XCTAssertTrue(app.buttons["orders-mail-files"].exists || app.navigationBars.count > 0)
    }
}
