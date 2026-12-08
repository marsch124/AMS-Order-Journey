import XCTest

/// Picture walk for 0.2 (guide pictures). Writes PNGs to the folder in env SHOTS; STYLE = day or night.
final class Walk02UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    private func launch() -> XCUIApplication {
        let app = XCUIApplication(); app.launchArguments = ["-demo"]; app.launch(); return app
    }
    private func shot(_ app: XCUIApplication, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        let style = ProcessInfo.processInfo.environment["STYLE"] ?? "day"
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name)-\(style).png"))
    }
    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
    private func prefix(_ app: XCUIApplication, _ p: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", p)).firstMatch
    }
    /// Scrolls until the element is on screen (max 8 swipes).
    private func reveal(_ app: XCUIApplication, _ e: XCUIElement) {
        var n = 0
        while !(e.exists && e.isHittable) && n < 8 { app.swipeUp(); n += 1 }
    }
    private func orders(_ app: XCUIApplication) { app.tabBars.buttons["Orders"].tap(); sleep(1) }

    func testToday() {
        let app = launch()
        XCTAssertTrue(any(app, "today-screen").waitForExistence(timeout: 10)); sleep(2)
        shot(app, "guide-today")
    }

    func testSettingsPlacesAway() {
        let app = launch()
        XCTAssertTrue(any(app, "today-settings").waitForExistence(timeout: 10))
        any(app, "today-settings").tap(); sleep(1)
        shot(app, "x-settings")
        let pl = any(app, "settings-places"); reveal(app, pl); sleep(1); shot(app, "x-settings2")
        pl.tap(); sleep(1); shot(app, "x-places-list")
        prefix(app, "place-row-").tap(); sleep(1); shot(app, "guide-pickup-places")
        app.buttons["place-cancel"].tap(); sleep(1)
        app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        let aw = any(app, "settings-away"); reveal(app, aw); aw.tap(); sleep(1); shot(app, "x-away-list")
        prefix(app, "away-row-").tap(); sleep(1); shot(app, "guide-away")
    }

    func testMails() {
        let app = launch()
        orders(app)
        any(app, "orders-paste").tap(); sleep(1)
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = sb.buttons["Allow Paste"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        _ = any(app, "intake-headline").waitForExistence(timeout: 60); sleep(1); shot(app, "guide-mails-found")
    }

    func testMailOne() {
        let app = launch()
        orders(app)
        any(app, "orders-paste").tap(); sleep(1)
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if sb.buttons["Allow Paste"].waitForExistence(timeout: 3) { sb.buttons["Allow Paste"].tap() }
        sleep(25); shot(app, "x-mailone")
    }

    func testOrdersEnd() {
        let app = launch()
        orders(app)
        for _ in 0..<8 { app.swipeUp() }
        sleep(1); shot(app, "x-ordersend")
    }

    func testMailRule() {
        let app = launch()
        orders(app)
        app.buttons["orders-settings"].tap(); sleep(1)
        let c = any(app, "mailrule-card"); reveal(app, c); sleep(1); shot(app, "guide-mail-rule")
    }

    private func settings(_ app: XCUIApplication) {
        any(app, "today-settings").tap(); sleep(1)
    }

    private func setPaidWith(_ app: XCUIApplication, _ way: String) {
        any(app, "order-edit-top").tap(); sleep(1)
        let pw = any(app, "edit-paidwith"); reveal(app, pw); pw.tap(); sleep(1)
        app.buttons[way].tap(); sleep(1)
        app.buttons["edit-save"].tap(); sleep(6)
    }

    func testOrder02() {
        let app = launch()
        orders(app)
        any(app, "order-o_demo_t1").tap(); sleep(2)
        shot(app, "guide-order-02")
        app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        any(app, "order-o_demo_1").tap(); sleep(2)
        setPaidWith(app, "Klarna")
        for _ in 0..<3 { app.swipeUp() }
        sleep(1); shot(app, "guide-order-02b")
    }

    func testReturn02() {
        let app = launch()
        app.tabBars.buttons["Returns"].tap(); sleep(1)
        any(app, "return-o_demo_9-i_d11").tap(); sleep(2)
        let r = any(app, "item-i_d11"); reveal(app, r); r.tap(); sleep(2); shot(app, "guide-return-02")
        app.swipeUp(); sleep(1); shot(app, "guide-return-02b")
    }

    func testRefundChase() {
        let app = launch()
        app.tabBars.buttons["Returns"].tap(); sleep(1)
        any(app, "return-o_demo_8-i_d10").tap(); sleep(2)
        let r = any(app, "item-i_d10"); reveal(app, r); r.tap(); sleep(2); shot(app, "x-chase-a")
        app.swipeUp(); sleep(1); shot(app, "guide-return-02c")
        app.swipeUp(); app.swipeUp(); sleep(1); shot(app, "guide-return-02d")
    }

    func testShopYearEditor() {
        let app = launch()
        settings(app)
        let sh = any(app, "settings-shops"); reveal(app, sh); sh.tap(); sleep(1); shot(app, "x-shops")
        prefix(app, "shop-row-").tap(); sleep(1); shot(app, "guide-shop")
        app.buttons["shop-cancel"].tap(); sleep(1)
        app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        let y = any(app, "settings-year"); reveal(app, y); y.tap(); sleep(2); shot(app, "guide-year")
    }

    func testEditor02() {
        let app = launch()
        orders(app)
        any(app, "orders-add").tap(); sleep(1)
        let pre = any(app, "edit-preorder"); reveal(app, pre)
        shot(app, "guide-editor-02")
        let pw = any(app, "edit-paidwith"); reveal(app, pw); pw.tap(); sleep(1)
        app.buttons["Klarna"].tap(); sleep(1); app.swipeUp(); sleep(1)
        shot(app, "guide-editor-02b")
    }
}
