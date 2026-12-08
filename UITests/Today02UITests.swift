import XCTest

final class Today02UITests: XCTestCase {
    /// Today is the first tab; it shows the pickup group and opens an order.
    func testTodayPage() {
        let app = XCUIApplication(); app.launchArguments = ["-demo"]; app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["pickup-group-0"].firstMatch.exists)
        app.descendants(matching: .any)["today-arrives-0"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["order-screen"].firstMatch.waitForExistence(timeout: 5))
    }
}
