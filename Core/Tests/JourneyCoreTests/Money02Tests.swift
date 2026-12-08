import XCTest
@testable import JourneyCore

final class Money02Tests: XCTestCase {
    private func collected(_ shop: String, ordered: String, came: String, id: String) -> Order {
        var o = Order(id: id, shop: shop); o.ordered = ordered
        o.items = [Item(id: id + "i", name: "Thing")]; o.items[0].got = true; o.items[0].gotAt = came
        return o
    }

    /// 5: median workdays per shop (needs 2), then an estimate; 8: pre-order never late; 34: kronor with an invented rate.
    func testUsualDaysPreorderAndKronor() {
        // Mon 2 Nov 2026 → Fri 6 Nov = 4 workdays; Mon 9 Nov → Fri 13 Nov = 4; Mon 16 → Wed 18 = 2.
        let a = collected("Nordhem", ordered: "2026-11-02", came: "2026-11-06", id: "a")
        let b = collected("Nordhem", ordered: "2026-11-09", came: "2026-11-13", id: "b")
        let c = collected("Nordhem", ordered: "2026-11-16", came: "2026-11-18", id: "c")
        XCTAssertNil(Money02.usualDays(shop: "Nordhem", in: [a]))
        let u = Money02.usualDays(shop: "nordhem", in: [a, b, c])!
        XCTAssertEqual(u, Money02.Usual(days: 4, orders: 3))
        XCTAssertEqual(u.words(shop: "Nordhem"), "Nordhem usually takes 4 workdays (3 orders)")
        var n = Order(id: "n", shop: "Nordhem"); n.ordered = "2026-11-23"
        n.items = [Item(id: "ni", name: "Jacket")]
        XCTAssertTrue(Money02.estimate(&n, among: [a, b, c]))
        XCTAssertEqual(n.due, "2026-11-27"); XCTAssertTrue(n.estimated)

        var p = Order(id: "p", shop: "Bergfeld Sport"); p.due = "2020-01-01"; p.items = [Item(id: "pi", name: "Watch")]
        XCTAssertEqual(p.status(today: "2026-12-08"), .late)
        p.preorder = true
        XCTAssertEqual(p.status(today: "2026-12-08"), .wait)
        XCTAssertEqual(Money02.releaseWords(p), "Release 1 Jan")

        var f = Order(id: "f", shop: "Café Sol"); f.total = "€ 89,00"; f.ordered = "2026-12-01"
        XCTAssertTrue(Money02.needsKronor(f))
        XCTAssertTrue(Money02.setKronor(&f, rate: 11.4))
        XCTAssertEqual(f.totalKr, "1 015 kr")
        XCTAssertEqual(Money02.totalWords(f), "€ 89,00 · about 1 015 kr")
        XCTAssertFalse(Money02.needsKronor(f))
        XCTAssertEqual(Rules.spendByShop([f]).first?.sum, 1015)
        XCTAssertEqual(Money02.parseRate(Data(#"{"amount":1.0,"base":"EUR","rates":{"SEK":11.4}}"#.utf8)), 11.4)
        f.total = "€ 90,00"; XCTAssertTrue(Money02.needsKronor(f))
    }

    /// 37 + 38 + 48 + 42: the year summary, receipt names, old orders, buy-again day.
    func testYearReceiptsOldAndBuyAgain() {
        var a = collected("Nordhem", ordered: "2026-03-14", came: "2026-03-18", id: "a"); a.due = "2026-03-20"; a.total = "1 000 kr"
        a.orderNo = "NH-55821"; a.paidWith = "klarna"; a.files = [Attachment(kind: .invoice, name: "inv", file: "x1.pdf"), Attachment(kind: .receipt, name: "r", file: "x2.pdf"), Attachment(kind: .manual, name: "m", file: "x3.pdf")]
        var b = collected("Nordhem", ordered: "2026-05-01", came: "2026-05-12", id: "b"); b.due = "2026-05-08"; b.total = "€ 100,00"
        b.paidWith = "klarna"
        var c = collected("Bergfeld Sport", ordered: "2026-06-01", came: "2026-06-03", id: "c"); c.due = "2026-06-05"; c.total = "500 kr"; c.paidWith = "card"
        var r = ReturnInfo(); r.phase = .done; r.amount = "500 kr"; r.refunded = "450 kr"; c.items[0].ret = r
        let other = collected("Nordhem", ordered: "2025-02-01", came: "2025-02-03", id: "o")
        let s = Money02.summary([a, b, c, other], year: 2026)
        XCTAssertEqual(s.orders, 3); XCTAssertEqual(s.things, 3)
        XCTAssertEqual(s.spentKr, 1500); XCTAssertEqual(s.unconverted, 1)
        XCTAssertEqual(s.returned, 1); XCTAssertEqual(s.refundedKr, 450)
        XCTAssertEqual(s.topShops.map(\.shop), ["Nordhem", "Bergfeld Sport"])
        XCTAssertEqual(s.onTime, 2); XCTAssertEqual(s.arrived, 3)
        XCTAssertEqual(s.payWay, .klarna); XCTAssertEqual(s.payWayCount, 2)
        XCTAssertEqual(Money02.receiptFiles([a, b], year: 2026).map(\.name), ["2026-03-14 Nordhem NH-55821.pdf", "2026-03-14 Nordhem NH-55821 (2).pdf"])
        XCTAssertTrue(Money02.isOlderThanYear(other, today: "2026-12-08"))
        XCTAssertFalse(Money02.isOlderThanYear(a, today: "2026-12-08"))
        XCTAssertEqual(Money02.buyAgainDay(months: 3, from: "2026-12-08"), "2027-03-08")
    }

    /// Sharing: the file holds one lean order; receiving adds it, or folds it into the same id without replacing.
    func testShareAndReceive() throws {
        var o = Order(id: "o1", shop: "Lindqvist Books"); o.orderNo = "LB-1"; o.due = "2026-12-12"; o.pickup = "ICA Kvantum, Norrköping"; o.pickupCode = "4417"
        o.total = "389 kr"; o.note = "private note"; o.paidWith = "klarna"; o.todos = [Todo(text: "Chase")]
        o.items = [Item(id: "i1", name: "The Quiet Coast", img: "data:image/jpeg;base64,AAAA")]
        let file = try XCTUnwrap(Money02.shareFile(o))
        XCTAssertFalse(String(decoding: file, as: UTF8.self).contains("private note"))
        XCTAssertTrue(Money02.shareText(o).contains("code 4417"))
        var d = JourneyData(); var mine = Order(id: "o1", shop: "Lindqvist Books"); mine.note = "keep me"; mine.total = "389 kr"
        mine.items = [Item(id: "x", name: "The Quiet Coast"), Item(id: "y", name: "My own extra")]
        d.orders = [mine]
        XCTAssertEqual(Money02.receive(file, into: &d), .updated("Lindqvist Books"))
        XCTAssertEqual(d.orders.count, 1); XCTAssertEqual(d.orders[0].note, "keep me"); XCTAssertEqual(d.orders[0].items.count, 2)
        XCTAssertEqual(d.orders[0].pickupCode, "4417")
        var empty = JourneyData()
        XCTAssertEqual(Money02.receive(file, into: &empty), .added("Lindqvist Books"))
        XCTAssertEqual(empty.orders[0].items[0].img, ""); XCTAssertTrue(empty.orders[0].todos.isEmpty)
        XCTAssertEqual(Money02.receive(Data("nope".utf8), into: &empty), .unreadable)
        // Packing hand-over keeps every key.
        let j = try XCTUnwrap(Money02.packingJSON(order: o, item: o.items[0], photo: nil, receipt: Data([1, 2, 3])))
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: j) as? [String: Any])
        XCTAssertEqual(Set(obj.keys), ["name", "shop", "price", "currency", "boughtOn", "warrantyUntil", "serial", "orderNo", "photo", "receipt"])
        XCTAssertEqual(obj["price"] as? Double, 389); XCTAssertEqual(obj["currency"] as? String, "SEK"); XCTAssertEqual(obj["receipt"] as? String, "AQID")
    }
}
