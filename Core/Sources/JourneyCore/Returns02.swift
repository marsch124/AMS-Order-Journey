import Foundation

// 0.2 returns lane: step words that respect "exchange", the return pile for today, the ready-made mails to a shop
// (late parcel, missing refund), the return-by day from a shop's kept days, and what we know about a shop.

public extension ReturnInfo {
    /// The word for a step: for an exchange the last step reads "Replacement here" (stored steps stay todo / sent / done).
    func word(of step: Step) -> String {
        guard exchange, step == .done else { return step.word }
        return "Replacement here"
    }
    func tab(of step: Step) -> String {
        guard exchange, step == .done else { return step.tab }
        return "Replacement here"
    }
    /// The word of the step it is at now.
    var phaseWord: String { word(of: phase) }
    /// The word of the step after this one.
    var nextWord: String { word(of: phase.next) }
    /// Money is only owed back on a refund, never on an exchange.
    var moneyOwed: Bool { !exchange }
}

public enum Returns02 {
    // MARK: Return pile for today (pick 25)

    public struct Pile: Equatable, Sendable { public let orderID: String; public let itemID: String; public let by: String }

    /// Returns still to send whose return-by day is within `days` days or already past; the earliest first.
    public static func packToday(_ orders: [Order], today: String = Day.today, days: Int = 3) -> [Pile] {
        var out: [Pile] = []
        for o in orders where !o.isRemoved {
            for i in o.items {
                guard let r = i.ret, r.phase == .todo, let d = Days.between(today, r.by), d <= days else { continue }
                out.append(Pile(orderID: o.id, itemID: i.id, by: r.by))
            }
        }
        return out.sorted { $0.by < $1.by }
    }

    // MARK: No refund after 14 days (pick 31)

    /// Days since it was sent back; nil when not sent or no day.
    public static func daysSinceSent(_ r: ReturnInfo, today: String = Day.today) -> Int? {
        guard r.phase == .sent, !r.sentAt.isEmpty else { return nil }
        return Days.between(r.sentAt, today)
    }
    /// Sent back 14 or more days ago, not refunded yet (an exchange has no refund to wait for).
    public static func needsRefundChase(_ r: ReturnInfo, today: String = Day.today, days: Int = 14) -> Bool {
        guard r.moneyOwed, let d = daysSinceSent(r, today: today) else { return false }
        return d >= days
    }
    /// "No refund yet after 16 days".
    public static func noRefundLine(_ r: ReturnInfo, today: String = Day.today) -> String? {
        guard needsRefundChase(r, today: today), let d = daysSinceSent(r, today: today) else { return nil }
        return "No refund yet after \(Words.days(d))"
    }

    // MARK: Ready-made mails (picks 14, 31)

    public struct Mail: Equatable, Sendable { public let subject: String; public let body: String }

    /// The polite mail to a shop whose parcel is late.
    public static func lateMail(shop: String, orderNo: String, ordered: String, expected: String, today: String = Day.today) -> Mail {
        let no = orderNo.isEmpty ? "" : " " + orderNo
        var lines = ["Hello" + (shop.isEmpty ? "" : " " + shop) + ",", ""]
        lines.append("I am writing about my order\(no)" + (ordered.isEmpty ? "" : ", placed on \(Words.dayMonth(ordered))") + ".")
        if !expected.isEmpty, let d = Days.between(expected, today), d > 0 {
            lines.append("It was expected on \(Words.dayMonth(expected)), and it has not arrived yet (\(Words.days(d)) late).")
        } else if !expected.isEmpty {
            lines.append("It was expected on \(Words.dayMonth(expected)), and it has not arrived yet.")
        } else {
            lines.append("It has not arrived yet.")
        }
        lines += ["Could you please tell me where it is and when I can expect it?", "", "Thank you, and kind regards"]
        return Mail(subject: "Where is my order\(no)?", body: lines.joined(separator: "\n"))
    }

    /// The polite mail to a shop that has not paid back a return.
    public static func refundMail(shop: String, returnNo: String, sentAt: String, tracking: String, amount: String,
                                  today: String = Day.today) -> Mail {
        let no = returnNo.isEmpty ? "" : " " + returnNo
        var lines = ["Hello" + (shop.isEmpty ? "" : " " + shop) + ",", ""]
        var sent = "I sent back my return\(no)"
        if !sentAt.isEmpty { sent += " on \(Words.dayMonth(sentAt))" }
        if let d = Days.between(sentAt, today), d > 0 { sent += ", \(Words.days(d)) ago" }
        lines.append(sent + ", and I have not received my refund yet.")
        if !tracking.isEmpty { lines.append("The tracking number of the parcel is \(tracking).") }
        if !amount.isEmpty { lines.append("The amount to be paid back is \(amount).") }
        lines += ["Could you please check it and pay the money back?", "", "Thank you, and kind regards"]
        return Mail(subject: "Refund for my return\(no)", body: lines.joined(separator: "\n"))
    }

    // MARK: Shops (pick 32)

    /// The return-by day: from the shop's kept return days when known, else 14 days (as before).
    public static func returnBy(_ data: JourneyData, _ o: Order, _ i: Item) -> String? {
        guard let days = data.shopInfo(o.shop).flatMap({ Int($0.returnDays.trimmingCharacters(in: .whitespaces)) }), days > 0 else {
            return Rules.returnBySuggestion(o, i)
        }
        let from = [i.gotAt, o.lastArrival ?? "", i.due, o.due].first { !$0.isEmpty }
        return from.flatMap { Day.adding($0, days: days) }
    }
    /// "Nordhem gives you 30 days" / "Most shops give you 14 days".
    public static func returnByWhy(_ data: JourneyData, _ o: Order) -> String {
        if let s = data.shopInfo(o.shop), let n = Int(s.returnDays.trimmingCharacters(in: .whitespaces)), n > 0 {
            return "\(s.name) gives you \(Words.days(n))"
        }
        return "Most shops give you 14 days"
    }

    /// What we know from the orders: how many orders and how many returns.
    public static func shopFacts(_ data: JourneyData, shop: String) -> (orders: Int, returns: Int) {
        let k = Rules.nameKey(shop)
        guard !k.isEmpty else { return (0, 0) }
        let mine = data.live.filter { Rules.nameKey($0.shop) == k }
        return (mine.count, mine.reduce(0) { $0 + $1.items.filter { $0.ret != nil }.count })
    }
    /// Every shop worth a page: the kept ones, then shops only seen on orders (A–Z).
    public static func shopNames(_ data: JourneyData) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for s in data.liveShops.sorted(by: { $0.name.lowercased() < $1.name.lowercased() }) where seen.insert(Rules.nameKey(s.name)).inserted { out.append(s.name) }
        for n in data.live.map(\.shop).filter({ !$0.isEmpty }).sorted(by: { $0.lowercased() < $1.lowercased() }) where seen.insert(Rules.nameKey(n)).inserted { out.append(n) }
        return out
    }
}

public extension Sample {
    /// Demo for the returns lane: Nordhem's kept return details, a sent return waiting 16 days, an exchange, one to pack today.
    static func returns02(_ d: inout JourneyData, today: String) {
        func day(_ n: Int) -> String { Day.adding(today, days: n) ?? today }
        var s = ShopInfo(id: "s_demo_1", name: "Nordhem")
        s.returnAddress = "Nordhem Returer\nBox 114\n601 02 Norrköping"; s.returnDays = "30"
        s.returnRules = "Free return in the shop's own label. The thing must be unused, in its box."; s.email = "kundservice@nordhem.example"
        d.shops = [s]
        var k = Order(id: "o_demo_8", shop: "Nordhem")
        k.orderNo = "NH-55102"; k.ordered = day(-30); k.due = day(-24); k.total = "899 kr"
        k.items = [Item(id: "i_d10", name: "Wool blanket, grey")]
        k.items[0].got = true; k.items[0].gotAt = day(-23); k.items[0].verdict = .returned
        var r = ReturnInfo(); r.phase = .sent; r.reason = "Not as described"; r.by = day(-9); r.no = "RMA-30417"; r.amount = "899 kr"
        r.openedAt = day(-18); r.sentAt = day(-16); r.tracking = "UA123456785SE"; r.url = "https://nordhem.example/returns/30417"
        k.items[0].ret = r
        var x = Order(id: "o_demo_9", shop: "Café Sol")
        x.orderNo = "CS-7710"; x.ordered = day(-12); x.due = day(-8); x.total = "420 kr"
        x.items = [Item(id: "i_d11", name: "Ceramic mug set, size M")]
        x.items[0].got = true; x.items[0].gotAt = day(-7); x.items[0].verdict = .returned
        var e = ReturnInfo(); e.exchange = true; e.phase = .todo; e.reason = "Wrong item"; e.by = day(2); e.amount = "420 kr"; e.openedAt = day(-3)
        x.items[0].ret = e
        let now = Date.stamp
        for (n, o) in [k, x].enumerated() { var o = o; o.createdAt = Moment.text(now.addingTimeInterval(Double(-(10 + n)) * 3600)); d.orders.append(o) }
    }
}
