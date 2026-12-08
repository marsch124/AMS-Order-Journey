import XCTest

/// Screen tests: each screen is found by its identifier, with invented demo orders (`-demo`).
/// `testPictures` also writes a picture of every screen when TEST_RUNNER_SHOTS names a folder
/// (TEST_RUNNER_STYLE = day or night goes into the file name).
final class OrderUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"] + extra
        app.launch()
        return app
    }
    private func shot(_ app: XCUIApplication, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        let style = ProcessInfo.processInfo.environment["STYLE"] ?? "day"
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("iphone-\(name)-\(style).png"))
    }
    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
    private func back(_ app: XCUIApplication) { app.navigationBars.buttons.element(boundBy: 0).tap() }

    func testEmptyStartOffersPackTrackHistory() {
        let app = launch(["-empty"])
        XCTAssertTrue(app.buttons["orders-bring-in"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["orders-paste"].exists)
    }

    func testHoldMovesAnOrderAlongAndUndoPutsItBack() {
        let app = launch()
        let card = any(app, "order-o_demo_4")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.press(forDuration: 0.9)
        XCTAssertTrue(any(app, "toast-undo").waitForExistence(timeout: 4))
        any(app, "toast-undo").tap()
    }

    func testOrderPageShowsPickupCode() {
        let app = launch()
        let card = any(app, "order-o_demo_3")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(app.buttons["pickup-code"].waitForExistence(timeout: 5))
        app.buttons["pickup-code"].tap()
        XCTAssertTrue(any(app, "code-big").waitForExistence(timeout: 5))
    }

    func testPictures() {
        let app = launch()
        XCTAssertTrue(any(app, "order-o_demo_1").waitForExistence(timeout: 10))
        sleep(1); shot(app, "orders")
        any(app, "order-o_demo_3").tap()
        XCTAssertTrue(any(app, "order-screen").waitForExistence(timeout: 5))
        sleep(2); shot(app, "order-collect")
        app.swipeUp(); sleep(1); shot(app, "order-collect-2")
        back(app)
        app.buttons["chip-all"].tap(); sleep(1)
        app.swipeUp(); sleep(1); shot(app, "orders-all")
        any(app, "order-o_demo_5").tap(); sleep(1); shot(app, "order-return")
        if app.buttons["item-info-i_d7"].exists { app.buttons["item-info-i_d7"].tap(); sleep(1); shot(app, "thing"); app.buttons["Cancel"].tap() }
        back(app)
        any(app, "order-o_demo_6").tap(); sleep(1); shot(app, "order-done")
        back(app)
        app.buttons["orders-add"].tap(); sleep(1); shot(app, "editor"); app.buttons["edit-cancel"].tap()
        app.tabBars.buttons["Timeline"].tap(); sleep(1); shot(app, "timeline")
        app.tabBars.buttons["Returns"].tap(); sleep(1); shot(app, "returns")
        app.tabBars.buttons["My things"].tap(); sleep(1); shot(app, "things")
        app.tabBars.buttons["Orders"].tap(); sleep(1)
        app.buttons["orders-settings"].tap(); sleep(1); shot(app, "settings")
    }
}
