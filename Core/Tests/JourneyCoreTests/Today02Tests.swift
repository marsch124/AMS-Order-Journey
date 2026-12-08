import XCTest
@testable import JourneyCore

final class Today02Tests: XCTestCase {
    /// Today's sections, pickup grouping, hours, away line, "here" line and the week text, on the demo data.
    func testTodayRules() {
        let today = "2026-12-08"
        let d = Sample.data(today: today)
        let s = TodayPage.sections(d, today: today)
        XCTAssertEqual(s.arrivesToday.map(\.orderID), ["o_demo_2"])
        XCTAssertEqual(s.collect.count, 1)
        XCTAssertEqual(s.collect[0].line, "ICA Kvantum Hageby · 2 parcels · codes 4417, 8820 · collect by 13 Dec")
        XCTAssertEqual(s.returnsSoon.count, 2)                       // Rain trousers by tomorrow + the returns demo exchange in 2 days
        XCTAssertEqual(s.followUps.map(\.line), ["Ask about the missing cup"])
        XCTAssertEqual(s.payBySoon.count, 1)
        XCTAssertEqual(s.buyAgain.count, 1)
        XCTAssertTrue(TodayPage.sections(JourneyData(), today: today).isEmpty)
        // hours: 2026-12-08 is a Tuesday
        let place = d.place("ICA Kvantum Hageby, Norrköping")
        let noon = Day.date(today)!.addingTimeInterval(12 * 3600)
        XCTAssertEqual(PlaceHours.state(place, now: noon), "Open now · closes 21:00")
        XCTAssertEqual(PlaceHours.state(place, now: noon.addingTimeInterval(10 * 3600)), "Closed now · opens tomorrow 08:00")
        XCTAssertNil(PlaceHours.state(PickupPlace(name: "x"), now: noon))
        // away + here
        let far = d.orders.first { $0.id == "o_demo_t2" }!
        XCTAssertEqual(AwayCheck.line(far, d), "Arrives while you are away (18 Dec – 1 Jan)")
        XCTAssertEqual(d.orders.first { $0.id == "o_demo_t1" }!.hereLine, "1 of 3 here")
        // week: 2 expected (today's DHL-less shoes + shoes... counted by rule), text words
        let w = TodayPage.week(d, start: today)
        XCTAssertEqual(TodayPage.weekText(TodayPage.Week(expected: 3, collect: 1, returns: 2)), "This week: 3 parcels expected, 1 to collect, 2 returns to send")
        XCTAssertEqual(w.collect, 2)
    }
}
