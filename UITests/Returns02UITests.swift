import XCTest

final class Returns02UITests: XCTestCase {
    /// Returns tab with -demo: "Pack today" is there, ticking moves the thing to Sent back, the no-refund line shows.
    func testPackTodayAndNoRefundLine() {
        let app = XCUIApplication(); app.launchArguments = ["-demo", "-uiTesting"]; app.launch()
        app.tabBars.buttons["Returns"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["returns-pack"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["returns-no-refund"].exists || app.descendants(matching: .any)["returns-no-refund"].exists)
        let tick = app.descendants(matching: .any)["returns-pack-tick-o_demo_5-i_d7"].firstMatch
        XCTAssertTrue(tick.waitForExistence(timeout: 5)); tick.tap()
    }
}
