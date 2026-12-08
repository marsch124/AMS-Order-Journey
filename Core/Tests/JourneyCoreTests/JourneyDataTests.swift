import XCTest
@testable import JourneyCore

// Lean data tests, invented values only (the repository is public). Days are fixed text, never the clock.
final class JourneyDataTests: XCTestCase {
    let today = "2026-12-08"

    func order(_ json: String) throws -> Order { try JSONDecoder.app.decode(Order.self, from: Data(json.utf8)) }
    func ord(shop: String = "Nordhem", due: String = "", items: [Item] = []) -> Order {
        var o = Order(id: "o_test", shop: shop); o.due = due; o.items = items; return o
    }

    let backupJSON = """
    {"app":"AMS PackTrack","format":"amspt-backup","version":1,"exportedAt":"2026-12-01T10:00:00.000Z",
     "data":{"version":1,"orders":[
      {"id":"o_aaa","createdAt":"2026-09-01T09:12:44.001Z","shop":"Nordhem","orderNo":"NH-1","due":"2026-09-05","phase":"shipped",
       "items":[
        {"id":"i_1","name":"Lamp","qty":"1","img":"data:image/jpeg;base64,AAAA","got":true,"gotAt":"2026-09-04","phase":""},
        {"id":"i_2","name":"Shelf","phase":"collect","ret":{"phase":"todo","reason":"Faulty","by":"2026-09-20","amount":"129,00 €"}}],
       "todos":[{"id":"t_1","text":"Chase Nordhem","due":"2026-09-08","done":false,"doneAt":""}]},
      {"id":"o_bbb","createdAt":"2026-09-02T09:00:00.000Z","shop":"Bergfeld","got":true,"items":[],"todos":[]}]}}
    """

    // 1
    func testPackTrackBackupComesAcrossAndTwiceAddsNothing() throws {
        let p = try Transfer.preview(Data(backupJSON.utf8))
        XCTAssertEqual(p.orders.count, 2)
        XCTAssertEqual([p.items, p.pictures, p.returns, p.followUps, p.ticks], [2, 1, 1, 1, 2])
        var data = JourneyData()
        let r = Transfer.bringIn(p, into: &data)
        XCTAssertEqual(r.added, 2)
        XCTAssertTrue(Transfer.proves(p, data))
        let again = Transfer.bringIn(try Transfer.preview(Data(backupJSON.utf8)), into: &data)
        XCTAssertEqual(again.added, 0)
        XCTAssertEqual(data.orders.count, 2)
    }

    // 2
    func testRoundTripKeepsUnknownFieldsAndStamps() throws {
        let json = """
        {"id":"o_x","createdAt":"2026-09-01T09:12:44.001Z","shop":"Nordhem","futureField":42,
         "items":[{"id":"i_x","name":"Lamp","got":true,"gotAt":"2026-09-04","itemFuture":"keep",
                   "ret":{"phase":"sent","sentAt":"2026-09-10"}}]}
        """
        let o = try order(json)
        let bytes = try JSONEncoder.app.encode(o)
        let back = try JSONDecoder.app.decode(Order.self, from: bytes)
        XCTAssertEqual(back.extra["futureField"], .number(42))
        XCTAssertEqual(back.items[0].extra["itemFuture"], .string("keep"))
        XCTAssertEqual(back.id, "o_x"); XCTAssertEqual(back.items[0].id, "i_x")
        XCTAssertEqual(back.createdAt, "2026-09-01T09:12:44.001Z")
        XCTAssertEqual(back.meta.createdAt, o.meta.createdAt)
        XCTAssertEqual(back.items[0].gotAt, "2026-09-04")
        XCTAssertEqual(back.items[0].ret?.sentAt, "2026-09-10")
        XCTAssertEqual(back, o)
    }

    // 3
    func testReturnAndPhaseReading() throws {
        let o = try order("""
        {"id":"o_p","items":[{"id":"a","ret":{"phase":""}},{"id":"b","ret":{"reason":"x"}},{"id":"c","phase":"arrived"},
                             {"id":"d","ret":{"phase":"done"}}]}
        """)
        XCTAssertNil(o.items[0].ret); XCTAssertNil(o.items[1].ret)
        XCTAssertEqual(o.items[2].phase, "")
        XCTAssertEqual(o.items[3].ret?.phase, .done)
    }

    // 4
    func testOrderWithoutIdIsKeptAsUnreadable() throws {
        XCTAssertThrowsError(try order(#"{"shop":"Nordhem"}"#))
        let d = try JSONDecoder.app.decode(JourneyData.self, from: Data(#"{"format":1,"orders":[{"shop":"Nordhem"},{"id":"o_ok"}]}"#.utf8))
        XCTAssertEqual(d.orders.count, 1)
        XCTAssertEqual(d.unreadableOrders.count, 1)
    }

    // 5
    func testAutomaticColourMatchesPackTrackHash() {
        var h: UInt32 = 0
        for u in "nordhem".utf16 { h = (h &* 31 &+ UInt32(u)) }   // mod 2^32 by overflow
        let expected = [ShopColour.coral, .sun, .mint, .sky, .lilac, .rose, .teal, .kraft][Int(h % 8)]
        var o = ord(shop: "Nordhem"); o.colour = ""
        XCTAssertEqual(o.colourKey, expected)
        o.colour = "kraft"; XCTAssertEqual(o.colourKey, .kraft)
    }

    // 6
    func testStatusAndDues() {
        func st(_ due: String, got: Bool = false) -> Status { var o = ord(due: due); o.got = got; return o.status(today: today) }
        XCTAssertEqual(st("2026-12-05"), .late)
        XCTAssertEqual(st("2026-12-08"), .today)
        XCTAssertEqual(st("2026-12-10"), .soon)
        XCTAssertEqual(st("2026-12-20"), .wait)
        XCTAssertEqual(st("2026-12-05", got: true), .done)
        var a = Item(id: "a", name: "A"), b = Item(id: "b", name: "B"), c = Item(id: "c", name: "C")
        a.due = "2026-12-09"; a.got = true; b.due = "2026-12-12"; c.due = "2026-12-10"
        let o = ord(due: "2026-12-01", items: [a, b, c])
        XCTAssertEqual(o.effDue, "2026-12-10")
        XCTAssertEqual(o.lastDue, "2026-12-12")
    }

    // 7
    func testMovingAlong() {
        var o = ord(items: [Item(id: "a", name: "A"), Item(id: "b", name: "B")])
        Rules.setPhase(&o, .arrived, today: today)
        XCTAssertTrue(o.items.allSatisfy { $0.got && $0.gotAt == today })
        Rules.setPhase(&o, .shipped, today: today)
        XCTAssertTrue(o.items.allSatisfy { !$0.got && $0.gotAt.isEmpty && $0.phase == "shipped" })
        Rules.setItemPhase(&o, itemID: "a", .collect, today: today)
        XCTAssertEqual(o.items[0].phase, "collect"); XCTAssertEqual(o.items[1].phase, "shipped")
        Rules.toggleGot(&o, itemID: "b", today: today)
        XCTAssertTrue(o.items[1].got); XCTAssertEqual(o.items[1].gotAt, today); XCTAssertEqual(o.items[1].phase, "")
        Rules.toggleGot(&o, itemID: "b", today: today)
        XCTAssertFalse(o.items[1].got); XCTAssertEqual(o.items[1].gotAt, "")
    }

    // 8
    func testMergeSecondMail() {
        var t = ord(items: [Item(id: "a", name: "Kabel 4"), Item(id: "b", name: "Kabelbinder")])
        t.phase = "shipped"
        var s = ord(items: [Item(id: "x", name: "Kabel", qty: "4"), Item(id: "y", name: "Lamp")])
        s.phase = "collect"
        Rules.merge(&t, with: s, today: today)
        XCTAssertEqual(t.items.map(\.name), ["Kabel", "Kabelbinder", "Lamp"])   // twin shortened, no false twin, new appended
        XCTAssertEqual(t.items[0].qty, "4")
        XCTAssertEqual(t.phase, "collect")
        var back = ord(); back.phase = ""
        Rules.merge(&t, with: back, today: today)
        XCTAssertEqual(t.phase, "collect")   // never backwards
        XCTAssertTrue(Rules.sameItemName("kabel4", "kabel"))
        XCTAssertFalse(Rules.sameItemName("kabel", "kabelbinder"))
    }

    // 9
    func testSuggestions() {
        let late = ord(due: "2026-12-01")
        let s = Rules.suggestions(late, today: today)
        XCTAssertEqual(s.first?.text, "Chase Nordhem")
        XCTAssertEqual(s.first?.due, today)
        var i = Item(id: "a", name: "Lamp"); i.got = true; i.gotAt = "2026-12-01"
        var arrived = ord(items: [i])
        let r = Rules.suggestions(arrived, today: today)
        XCTAssertEqual(r.first { $0.text == "Return window closes" }?.due, "2026-12-15")
        arrived.todos = [Todo(text: "Return window closes")]
        XCTAssertNil(Rules.suggestions(arrived, today: today).first { $0.text == "Return window closes" })
        var chasing = late; chasing.todos = [Todo(text: "chase Nordhem")]
        XCTAssertTrue(Rules.suggestions(chasing, today: today).isEmpty)
    }

    // 10
    func testMoney() {
        XCTAssertEqual(Rules.amount("1 299 kr"), 1299)
        XCTAssertEqual(Rules.amount("€ 129,00"), 129)
        XCTAssertEqual(Rules.amount("1.299,50 €"), 1299.5)
        func withReturn(_ amount: String, _ step: ReturnInfo.Step) -> Item {
            var i = Item(name: "T"); var r = ReturnInfo(); r.phase = step; r.amount = amount; i.ret = r; return i
        }
        let o = ord(items: [withReturn("1 299 kr", .todo), withReturn("100 kr", .sent), withReturn("129,00 €", .todo), withReturn("500 kr", .done)])
        let owed = Rules.owed([o])
        XCTAssertEqual(owed.map(\.0), ["kr", "€"].sorted())
        XCTAssertEqual(owed.first { $0.0 == "kr" }?.1, 1399)
        XCTAssertEqual(owed.first { $0.0 == "€" }?.1, 129)
        var r = ReturnInfo(); r.phase = .done; r.amount = "129,00 €"; r.refunded = "100,00 €"
        XCTAssertTrue(Rules.shortRefund(r))
        r.refunded = "129,00 €"; XCTAssertFalse(Rules.shortRefund(r))
    }

    // 11
    func testWorkdaysSkipWeekendAndChristmas() {
        XCTAssertEqual(Days.addWorkdays("2026-12-04", 1), "2026-12-07")   // Fri → Mon
        XCTAssertEqual(Days.addWorkdays("2026-12-23", 1), "2026-12-28")   // 24, 25, 26 and the weekend skipped
    }

    // 12
    func testPackTrackBackupOutputReadsAgainWithoutNewFields() throws {
        var data = JourneyData()
        _ = Transfer.bringIn(try Transfer.preview(Data(backupJSON.utf8)), into: &data)
        data.orders[0].items[0].stars = 4
        data.orders[0].pickupCode = "7421"
        let bytes = try Transfer.packTrackBackup(data)
        let text = String(decoding: bytes, as: UTF8.self)
        XCTAssertFalse(text.contains("\"stars\"")); XCTAssertFalse(text.contains("pickupCode"))
        let p = try Transfer.preview(bytes)
        XCTAssertEqual(p.orders.count, 2); XCTAssertEqual(p.items, 2); XCTAssertEqual(p.pictures, 1)
        guard case .object(let top) = try JSONDecoder.app.decode(JSONValue.self, from: bytes) else { return XCTFail() }
        XCTAssertEqual(top["format"], .string("amspt-backup"))
    }

    // 13
    func testMergedNewerWinsAndTombstoneStays() {
        var a = JourneyData(), b = JourneyData()
        var o1 = ord(shop: "Nordhem"); o1.id = "o_1"
        var o2 = ord(shop: "Bergfeld"); o2.id = "o_2"
        o1.meta.modifiedAt = Date(timeIntervalSince1970: 1000); o2.meta.modifiedAt = Date(timeIntervalSince1970: 1000)
        a.orders = [o1, o2]
        var n1 = o1; n1.note = "newer"; n1.meta.modifiedAt = Date(timeIntervalSince1970: 2000)
        var gone = o2; gone.meta.deletedAt = Date(timeIntervalSince1970: 3000); gone.meta.modifiedAt = Date(timeIntervalSince1970: 3000)
        b.orders = [n1, gone]
        for m in [JourneyData.merged(a, b), JourneyData.merged(b, a)] {
            XCTAssertEqual(m.orders.first { $0.id == "o_1" }?.note, "newer")
            XCTAssertEqual(m.live.map(\.id), ["o_1"])
            XCTAssertEqual(m.orders.count, 2)
        }
    }
}
