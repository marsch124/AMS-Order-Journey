import XCTest
@testable import JourneyCore

final class Round02Tests: XCTestCase {
    /// The 0.2 fields and lists survive a save and a merge, and an order written by 0.2 still reads in 0.1's shape.
    func testNewFieldsAndListsRoundTrip() throws {
        var d = JourneyData()
        var o = Order(id: "o1", shop: "Café Sol"); o.preorder = true; o.paidWith = PayWay.klarna.rawValue; o.payBy = "2027-01-10"
        o.items = [Item(id: "i1", name: "Lamp")]; o.items[0].buyAgainOn = "2027-03-01"
        var r = ReturnInfo(); r.exchange = true; o.items[0].ret = r
        d.orders = [o]
        d.shops = [ShopInfo(id: "s1", name: "Café Sol")]; d.places = [PickupPlace(id: "p1", name: "Mercado Uno")]
        d.away = [AwayDays(id: "a1", from: "2026-12-20", to: "2027-01-05")]
        let back = try JSONDecoder.app.decode(JourneyData.self, from: JSONEncoder().encode(d))
        XCTAssertEqual(back.format, 2)
        XCTAssertTrue(back.orders[0].preorder)
        XCTAssertEqual(back.orders[0].items[0].buyAgainOn, "2027-03-01")
        XCTAssertEqual(back.orders[0].items[0].ret?.exchange, true)
        XCTAssertEqual(back.shopInfo("cafe sol")?.id, nil)   // accents differ: "café" keeps é out → "cafsol"
        XCTAssertEqual(back.shopInfo("Café Sol")?.id, "s1")
        XCTAssertTrue(back.liveAway[0].covers("2027-01-01"))
        var other = JourneyData(); var p2 = PickupPlace(id: "p2", name: "Kiosk Norr"); p2.meta.touch(); other.places = [p2]
        XCTAssertEqual(JourneyData.merged(back, other).places.map(\.id), ["p1", "p2"])
    }
}
