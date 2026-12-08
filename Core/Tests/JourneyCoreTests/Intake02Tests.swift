import XCTest
@testable import JourneyCore

final class Intake02Tests: XCTestCase {
    func testSplitMailsAndSingleMailStaysOne() {
        let one = "From: shop@nordhem.example\nSubject: Your order\nTo: martin\n\nHello Martin, your order NH-1 is confirmed.\nLine\nLine"
        let two = "From: ship@bergfeld.example\nSubject: Sent\nTo: martin\n\nYour parcel is on its way with PostNord.\nLine\nLine"
        XCTAssertEqual(Intake02.splitMails(one).count, 1)
        XCTAssertEqual(Intake02.splitMails(one + "\n\n" + two).count, 2)
        XCTAssertEqual(Intake02.splitMails(one + "\n\n" + two + "\n\n" + one).count, 3)
        // A divider line inside one mail does not cut it (plain-text order mails use them).
        XCTAssertEqual(Intake02.splitMails(one + "\n==========\nTracking: 0034 0434\nPickup: Kiosk Norr").count, 1)
    }

    func testLaterMailUpdatesTheOrderQuietly() {
        var a = Order(id: "o1", shop: "Nordhem"); a.orderNo = "NH-55821"; a.items = [Item(name: "Hiking jacket")]
        var mail = Order(id: "o2", shop: "Nordhem"); mail.orderNo = "NH-55821"; mail.tracking = "00340434161094042557"
        mail.phase = "shipped"; mail.items = [Item(name: "Hiking jacket")]
        var orders = [a]
        let r = Intake02.apply(mail, to: &orders, today: "2026-12-08")
        XCTAssertEqual(r, .updated(id: "o1", note: "On its way · tracking added"))
        XCTAssertEqual(orders.count, 1)
        XCTAssertEqual(orders[0].mailUpdatedAt, "2026-12-08")
        XCTAssertEqual(orders[0].mailUpdateNote, "On its way · tracking added")
        // The same mail again changes nothing; another shop's same number is a new order.
        XCTAssertEqual(Intake02.apply(mail, to: &orders, today: "2026-12-09"), .same(id: "o1"))
        XCTAssertEqual(orders[0].mailUpdatedAt, "2026-12-08")
        var other = mail; other.id = "o3"; other.shop = "Café Sol"
        XCTAssertEqual(Intake02.apply(other, to: &orders), .added(id: "o3"))
    }

    func testCarrierShapeAndPagePrice() {
        XCTAssertEqual(Intake02.carrier("1Z999AA10123456784"), "UPS")
        XCTAssertEqual(Intake02.carrier("370123456789012345"), "Bring")
        XCTAssertEqual(Intake02.carrier("73123456789012345"), "PostNord")
        XCTAssertEqual(Intake02.carrier("IB12345678SE"), "Instabox")
        XCTAssertEqual(Intake02.carrier("BB12345678"), "Budbee")
        XCTAssertEqual(Intake02.carrier("1234567890"), "DHL")
        XCTAssertEqual(Intake02.carrier("hello"), "")
        XCTAssertEqual(Intake02.priceText("1299.00", currency: "SEK"), "1 299 kr")
        XCTAssertEqual(Intake02.priceText("49.9", currency: "EUR"), "€49.90")
        XCTAssertEqual(Intake02.shopName(fromURL: "https://www.nordhem.example/p/12"), "Nordhem")
    }
}
