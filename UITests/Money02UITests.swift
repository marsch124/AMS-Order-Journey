import XCTest

/// Money lane (0.2): the pre-orders group, the folded old orders, and the pay/share card, found by identifier with `-demo`.
final class Money02UITests: XCTestCase {
    func testPreordersOlderGroupAndPaidCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()
        app.tabBars.buttons["Orders"].tap()
        let any = { (id: String) in app.descendants(matching: .any)[id].firstMatch }
        XCTAssertTrue(any("orders-preorders").waitForExistence(timeout: 10))
        app.buttons["chip-all"].tap()
        var n = 0
        while !(any("orders-older").exists || app.staticTexts["Older than a year"].exists) && n < 8 { app.swipeUp(); n += 1 }
        XCTAssertTrue(any("orders-older").exists || app.staticTexts["Older than a year"].exists)
        any("order-o_m02_1").tap()
        XCTAssertTrue(any("order-paidwith").waitForExistence(timeout: 5))
        XCTAssertTrue(any("order-share").exists)
    }
}
