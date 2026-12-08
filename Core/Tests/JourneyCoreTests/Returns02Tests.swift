import XCTest
@testable import JourneyCore

final class Returns02Tests: XCTestCase {
    func testReturnsRules() {
        let today = "2026-12-08"
        var r = ReturnInfo(); r.phase = .sent; r.sentAt = "2026-11-22"; r.no = "RMA-1"; r.amount = "899 kr"; r.tracking = "T1"
        XCTAssertEqual(Returns02.noRefundLine(r, today: today), "No refund yet after 16 days")
        let m = Returns02.refundMail(shop: "Nordhem", returnNo: "RMA-1", sentAt: r.sentAt, tracking: "T1", amount: "899 kr", today: today)
        XCTAssertTrue(m.body.contains("RMA-1") && m.body.contains("T1") && m.body.contains("899 kr") && m.body.contains("22 Nov"))
        r.exchange = true
        XCTAssertNil(Returns02.noRefundLine(r, today: today))
        XCTAssertEqual(r.word(of: .done), "Replacement here"); XCTAssertEqual(r.word(of: .todo), "Sending back")
        let l = Returns02.lateMail(shop: "Nordhem", orderNo: "NH-1", ordered: "2026-12-01", expected: "2026-12-06", today: today)
        XCTAssertTrue(l.body.contains("NH-1") && l.body.contains("1 Dec") && l.body.contains("6 Dec"))
        var o = Order(id: "o", shop: "Nordhem"); o.items = [Item(id: "i", name: "Lamp")]
        o.items[0].ret = { var x = ReturnInfo(); x.by = "2026-12-10"; x.amount = "100 kr"; return x }()
        XCTAssertEqual(Returns02.packToday([o], today: today).count, 1)
        o.items[0].ret?.exchange = true
        XCTAssertTrue(Rules.owed([o]).isEmpty)
        var d = JourneyData(); var s = ShopInfo(name: "Nordhem"); s.returnDays = "30"; d.shops = [s]
        o.items[0].gotAt = "2026-12-01"
        XCTAssertEqual(Returns02.returnBy(d, o, o.items[0]), "2026-12-31")
    }
}
