import Foundation

// 0.2 "money" lane: delivery-time learning (5), pre-orders (8), kronor for foreign totals (34), how it was paid (36),
// the year in orders (37), the receipts folder names (38), buy-again days (42), orders older than a year (48),
// sharing one order (share with Anna) and the hand-over to AMS Packing. Rules only — no screens, nothing stored here
// except through the extra-backed typed properties below.

public extension Order {
    /// The total text the kronor figure was worked out from. When the total is edited it no longer matches, and the figure is made again.
    var totalKrFor: String { get { extra.text("totalKrFor") } set { extra.setText("totalKrFor", newValue) } }
}

public enum Money02 {
    // MARK: Currency (34)

    static let codes = ["SEK", "NOK", "DKK", "EUR", "USD", "GBP", "CHF", "PLN", "CZK", "CAD", "AUD", "JPY"]
    /// The currency of a written amount as a three-letter code: "€ 89,00" → EUR, "1 299 kr" → SEK, "" when none is written.
    public static func code(_ text: String) -> String {
        let up = text.uppercased()
        if let c = codes.first(where: { up.contains($0) }) { return c }
        if text.contains("€") { return "EUR" }
        if text.contains("£") { return "GBP" }
        if text.contains("$") { return "USD" }
        if up.contains("KR") || text.contains(":-") { return "SEK" }
        return ""
    }
    /// A total in another currency than kronor, with a number in it.
    public static func isForeign(_ total: String) -> Bool {
        let c = code(total)
        return !c.isEmpty && c != "SEK" && Rules.amount(total) != nil
    }
    /// "1 015 kr": whole kronor, thousands set apart.
    public static func kr(_ value: Double) -> String {
        let n = Int(value.rounded())
        let digits = String(abs(n))
        var out = "", count = 0
        for ch in digits.reversed() { if count > 0, count % 3 == 0 { out.append(" ") }; out.append(ch); count += 1 }
        return (n < 0 ? "-" : "") + String(out.reversed()) + " kr"
    }
    /// The total in kronor at this rate (kronor for one unit of the total's currency); nil when it is no foreign amount.
    public static func kronor(total: String, rate: Double) -> String? {
        guard isForeign(total), let v = Rules.amount(total), rate > 0 else { return nil }
        return kr(v * rate)
    }
    /// The rate from frankfurter.app's answer: {"rates":{"SEK":11.41}}.
    public static func parseRate(_ data: Data, to code: String = "SEK") -> Double? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let r = o["rates"] as? [String: Any], let v = r[code] as? Double, v > 0 else { return nil }
        return v
    }
    public static func rateURL(from code: String) -> URL? { URL(string: "https://api.frankfurter.app/latest?from=\(code)&to=SEK") }
    /// An order whose kronor figure is missing, or was made from another total.
    public static func needsKronor(_ o: Order) -> Bool {
        isForeign(o.total) && (o.totalKr.isEmpty || o.totalKrFor != o.total)
    }
    @discardableResult
    public static func setKronor(_ o: inout Order, rate: Double) -> Bool {
        guard let k = kronor(total: o.total, rate: rate) else { return false }
        o.totalKr = k; o.totalKrFor = o.total
        return true
    }
    /// "€ 89,00 · about 1 015 kr"; just the total when it is in kronor or not worked out yet.
    public static func totalWords(_ o: Order) -> String {
        guard !o.total.isEmpty else { return "" }
        return (o.totalKr.isEmpty || o.totalKrFor != o.total) ? o.total : o.total + " · about " + o.totalKr
    }

    // MARK: Delivery time learnt per shop (5)

    /// Working days after `a` up to and including `b` (0 when b is not after a).
    public static func workdays(from a: String, to b: String) -> Int {
        guard let n = Days.between(a, b), n > 0 else { return 0 }
        var day = a, k = 0
        for _ in 0..<min(n, 800) { day = Day.adding(day, days: 1) ?? day; if Days.isWorkday(day) { k += 1 } }
        return k
    }
    public struct Usual: Equatable, Sendable {
        public var days: Int; public var orders: Int
        /// "Nordhem usually takes 4 workdays (5 orders)"
        public func words(shop: String) -> String {
            "\(shop) usually takes \(days) workday\(days == 1 ? "" : "s") (\(orders) order\(orders == 1 ? "" : "s"))"
        }
    }
    /// The usual number of working days from ordering to the last thing coming, as the median over this shop's collected orders; needs 2.
    public static func usualDays(shop: String, in orders: [Order]) -> Usual? {
        let key = Rules.nameKey(shop)
        guard !key.isEmpty else { return nil }
        var spans: [Int] = []
        for o in orders where !o.isRemoved && !o.preorder && o.allIn && Rules.nameKey(o.shop) == key {
            guard let came = o.lastArrival, Day.date(o.ordered) != nil, Day.date(came) != nil, came >= o.ordered else { continue }
            spans.append(workdays(from: o.ordered, to: came))
        }
        guard spans.count >= 2 else { return nil }
        spans.sort()
        let m = spans.count % 2 == 1 ? spans[spans.count / 2] : (spans[spans.count / 2 - 1] + spans[spans.count / 2] + 1) / 2
        return Usual(days: m, orders: spans.count)
    }
    /// An order without an expected day gets one from what the shop usually takes, marked estimated. True when it did.
    @discardableResult
    public static func estimate(_ o: inout Order, among orders: [Order], today: String = Day.today) -> Bool {
        guard o.due.isEmpty, !o.preorder, !o.allIn, let u = usualDays(shop: o.shop, in: orders.filter { $0.id != o.id }) else { return false }
        o.due = Days.addWorkdays(Day.date(o.ordered) == nil ? today : o.ordered, u.days)
        o.dueTo = ""; o.estimated = true
        return true
    }

    // MARK: Pre-orders (8)

    /// "Release 14 Feb" in place of an expected day.
    public static func releaseWords(_ o: Order) -> String { o.due.isEmpty ? "Release day not known" : "Release " + Words.dayMonth(o.due) }

    // MARK: How it was paid (36)

    public static func payWords(_ o: Order) -> String {
        guard let w = PayWay(rawValue: o.paidWith) else { return "" }
        var s = "Paid with " + w.word
        if w.later, !o.payBy.isEmpty { s += " · pay by " + Words.dayMonth(o.payBy) }
        return s
    }

    // MARK: Buy again (42)

    public static func buyAgainDay(months: Int, from today: String = Day.today) -> String {
        guard let d = Day.date(today), let r = Calendar.current.date(byAdding: .month, value: months, to: d) else { return today }
        return Day.text(r)
    }
    public static func buyAgainWords(_ i: Item) -> String { i.buyAgainOn.isEmpty ? "" : "Buy again on " + Words.dayMonth(i.buyAgainOn) }
    public static func packingWords(_ i: Item) -> String { i.sentToPackingAt.isEmpty ? "" : "In AMS Packing since " + Words.dayMonth(i.sentToPackingAt) }

    // MARK: Older than a year (48)

    /// Fully collected or settled, nothing going back, and its last day more than a year ago.
    public static func isOlderThanYear(_ o: Order, today: String = Day.today) -> Bool {
        guard o.allIn, o.openReturns == 0 else { return false }
        let days = [o.lastArrival ?? "", o.items.compactMap { $0.ret?.doneAt }.max() ?? "",
                    o.ordered.isEmpty ? String(o.createdAt.prefix(10)) : o.ordered].filter { Day.date($0) != nil }
        guard let last = days.max(), let n = Days.between(last, today) else { return false }
        return n > 365
    }

    // MARK: The year in orders (37)

    public struct ShopSpend: Equatable, Sendable { public var shop: String; public var kr: Int; public var orders: Int }
    public struct YearSummary: Equatable, Sendable {
        public var year = 0
        public var orders = 0, things = 0
        public var spentKr = 0
        /// Orders in another currency that have no kronor figure yet (left out of the sum).
        public var unconverted = 0
        public var returned = 0
        public var refundedKr = 0
        public var topShops: [ShopSpend] = []
        public var onTime = 0, arrived = 0
        public var payWay: PayWay?
        public var payWayCount = 0
        public var onTimeShare: Double? { arrived == 0 ? nil : Double(onTime) / Double(arrived) }
    }
    static func orderYear(_ o: Order) -> Int? {
        let d = o.ordered.isEmpty ? String(o.createdAt.prefix(10)) : o.ordered
        return Int(d.prefix(4))
    }
    /// Kronor in a written amount; nil for another currency.
    static func krValue(_ text: String) -> Double? {
        let c = code(text)
        return (c.isEmpty || c == "SEK") ? Rules.amount(text) : nil
    }
    public static func orderKr(_ o: Order) -> Double? {
        if !o.totalKr.isEmpty, o.totalKrFor == o.total, let v = Rules.amount(o.totalKr) { return v }
        return krValue(o.total)
    }
    public static func years(_ orders: [Order]) -> [Int] { Array(Set(orders.filter { !$0.isRemoved }.compactMap(orderYear))).sorted(by: >) }
    public static func summary(_ orders: [Order], year: Int) -> YearSummary {
        var s = YearSummary(); s.year = year
        var perShop: [String: ShopSpend] = [:], ways: [String: Int] = [:]
        for o in orders where !o.isRemoved && orderYear(o) == year {
            s.orders += 1; s.things += max(1, o.items.count)
            if !o.total.isEmpty {
                if let v = orderKr(o) {
                    s.spentKr += Int(v.rounded())
                    let shop = o.shop.isEmpty ? "Order" : o.shop
                    var p = perShop[Rules.nameKey(shop)] ?? ShopSpend(shop: shop, kr: 0, orders: 0)
                    p.kr += Int(v.rounded()); p.orders += 1; perShop[Rules.nameKey(shop)] = p
                } else if Rules.amount(o.total) != nil { s.unconverted += 1 }
            }
            for i in o.items {
                guard let r = i.ret else { continue }
                s.returned += 1
                if r.phase == .done, r.moneyOwed, let v = krValue(r.refunded.isEmpty ? r.amount : r.refunded) { s.refundedKr += Int(v.rounded()) }
            }
            if !o.preorder, o.allIn, let came = o.lastArrival, !o.lastDue.isEmpty {
                s.arrived += 1
                if came <= o.lastDue { s.onTime += 1 }
            }
            if PayWay(rawValue: o.paidWith) != nil { ways[o.paidWith, default: 0] += 1 }
        }
        s.topShops = Array(perShop.values.sorted { $0.kr != $1.kr ? $0.kr > $1.kr : $0.shop < $1.shop }.prefix(5))
        if let best = ways.sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }).first {
            s.payWay = PayWay(rawValue: best.key); s.payWayCount = best.value
        }
        return s
    }

    // MARK: Receipts folder (38)

    public struct ReceiptFile: Equatable, Sendable { public var stored: String; public var name: String }
    static func clean(_ s: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?*\"<>|").union(.controlCharacters)
        return s.unicodeScalars.filter { !bad.contains($0) }.map(String.init).joined().trimmingCharacters(in: .whitespaces)
    }
    /// Every invoice and receipt of that year's orders, named "2026-03-14 Nordhem NH-55821.pdf" (a second one: "… (2).pdf").
    public static func receiptFiles(_ orders: [Order], year: Int) -> [ReceiptFile] {
        var out: [ReceiptFile] = [], used = Set<String>()
        for o in orders.sorted(by: { ($0.ordered, $0.id) < ($1.ordered, $1.id) }) where !o.isRemoved && orderYear(o) == year {
            let day = o.ordered.isEmpty ? String(o.createdAt.prefix(10)) : o.ordered
            let base = ([day, clean(o.shop.isEmpty ? "Order" : o.shop), clean(o.orderNo)]).filter { !$0.isEmpty }.joined(separator: " ")
            for a in o.files where a.kind == .invoice || a.kind == .receipt {
                let ext = (a.file as NSString).pathExtension.lowercased()
                var name = base + (ext.isEmpty ? "" : "." + ext), n = 2
                while used.contains(name.lowercased()) { name = base + " (\(n))" + (ext.isEmpty ? "" : "." + ext); n += 1 }
                used.insert(name.lowercased()); out.append(ReceiptFile(stored: a.file, name: name))
            }
        }
        return out
    }

    // MARK: Sharing one order

    public struct SharePack: Codable {
        public var kind = "orderjourney-order"
        public var format = 1
        public var order: Order
    }
    public enum Outcome: Equatable, Sendable { case added(String), updated(String), unreadable }

    /// Only what the other person needs: no papers, pictures, money, mail link, notes or follow-ups.
    static func lean(_ o: Order) -> Order {
        var n = Order(id: o.id, shop: o.shop)
        n.createdAt = o.createdAt; n.orderNo = o.orderNo; n.ordered = o.ordered; n.due = o.due; n.dueTo = o.dueTo
        n.carrier = o.carrier; n.tracking = o.tracking; n.trackUrl = o.trackUrl; n.pickup = o.pickup; n.pickupCode = o.pickupCode
        n.collectBy = o.collectBy; n.phase = o.phase; n.phaseAt = o.phaseAt; n.estimated = o.estimated; n.colour = o.colour
        n.preorder = o.preorder
        n.items = o.items.map { i in
            var c = Item(id: i.id, name: i.name, qty: i.qty, img: i.img.hasPrefix("http") ? i.img : "")
            c.due = i.due; c.phase = i.phase; c.got = i.got; c.gotAt = i.gotAt
            return c
        }
        return n
    }
    public static func shareFile(_ o: Order) -> Data? {
        try? JSONEncoder.app.encode(SharePack(order: lean(o)))
    }
    public static func shareFileName(_ o: Order) -> String {
        ([clean(o.shop.isEmpty ? "Order" : o.shop), clean(o.orderNo)].filter { !$0.isEmpty }.joined(separator: " ")) + ".orderjourney"
    }
    public static func shareText(_ o: Order) -> String {
        var l: [String] = [(o.shop.isEmpty ? "Order" : o.shop) + (o.orderNo.isEmpty ? "" : " · order " + o.orderNo)]
        let names = o.items.filter { !$0.name.isEmpty }.map { $0.name + ($0.qtyText.isEmpty ? "" : " " + $0.qtyText) }
        if !names.isEmpty { l.append(names.joined(separator: ", ")) }
        let r = o.dueRange
        if o.preorder { l.append(releaseWords(o)) }
        else if !r.a.isEmpty { l.append("Expected: " + (o.estimated ? "about " : "") + (r.b.isEmpty ? Words.short(r.a) : Words.range(r.a, r.b))) }
        if !o.pickup.isEmpty { l.append("Collect at: " + o.pickup + (o.pickupCode.isEmpty ? "" : ", code " + o.pickupCode) + (o.collectBy.isEmpty ? "" : ", by " + Words.short(o.collectBy))) }
        else if !o.pickupCode.isEmpty { l.append("Pickup code: " + o.pickupCode) }
        let t = o.trackUrl.isEmpty ? o.tracking : o.trackUrl
        if !t.isEmpty { l.append("Tracking: " + t) }
        return l.joined(separator: "\n")
    }
    /// Takes a shared order into the data: new → added; the same id already there → folded in through `Rules.merge`, never replaced.
    public static func receive(_ data: Data, into d: inout JourneyData, today: String = Day.today) -> Outcome {
        guard data.count < 2_000_000, let pack = try? JSONDecoder.app.decode(SharePack.self, from: data),
              pack.kind == "orderjourney-order", pack.format <= 1 else { return .unreadable }
        var inc = lean(pack.order)
        let name = inc.shop.isEmpty ? "Order" : inc.shop
        if let k = d.orders.firstIndex(where: { $0.id == inc.id && !$0.isRemoved }) {
            Rules.merge(&d.orders[k], with: inc, today: today)
            if inc.preorder { d.orders[k].preorder = true }
            d.orders[k].meta.modifiedAt = .stamp
            return .updated(name)
        }
        if d.orders.contains(where: { $0.id == inc.id }) { inc.id = newID("o") }   // it was removed here: a new order, not a revival
        inc.meta = Meta(); inc.createdAt = Moment.text(.stamp)
        d.orders.append(inc)
        return .added(name)
    }

    // MARK: Hand-over to AMS Packing

    public static let packingType = "com.schabbauer.packing.thing"
    public static let packingPasteboard = "com.schabbauer.handoff.packing"
    public static let packingURL = "amspacking://add-thing"
    public static let packingPhotoLimit = 300_000
    public static let packingReceiptLimit = 2_000_000

    /// {name, shop, price, currency, boughtOn, warrantyUntil, serial, orderNo, photo, receipt}: every key always there;
    /// price is a number or null, photo and receipt are base64 text or null.
    public static func packingJSON(order o: Order, item i: Item, photo: Data?, receipt: Data?) -> Data? {
        struct Hand: Encodable {
            var name, shop: String; var price: Double?; var currency, boughtOn, warrantyUntil, serial, orderNo: String
            var photo, receipt: String?
            enum K: String, CodingKey { case name, shop, price, currency, boughtOn, warrantyUntil, serial, orderNo, photo, receipt }
            func encode(to e: Encoder) throws {
                var c = e.container(keyedBy: K.self)
                try c.encode(name, forKey: .name); try c.encode(shop, forKey: .shop)
                if let price { try c.encode(price, forKey: .price) } else { try c.encodeNil(forKey: .price) }
                try c.encode(currency, forKey: .currency); try c.encode(boughtOn, forKey: .boughtOn)
                try c.encode(warrantyUntil, forKey: .warrantyUntil); try c.encode(serial, forKey: .serial); try c.encode(orderNo, forKey: .orderNo)
                if let photo { try c.encode(photo, forKey: .photo) } else { try c.encodeNil(forKey: .photo) }
                if let receipt { try c.encode(receipt, forKey: .receipt) } else { try c.encodeNil(forKey: .receipt) }
            }
        }
        let single = o.items.count == 1
        let h = Hand(name: i.name, shop: o.shop, price: single ? Rules.amount(o.total) : nil, currency: single ? code(o.total) : "",
                     boughtOn: o.ordered.isEmpty ? String(o.createdAt.prefix(10)) : o.ordered, warrantyUntil: i.warrantyUntil,
                     serial: i.serial, orderNo: o.orderNo,
                     photo: photo.flatMap { $0.count <= packingPhotoLimit ? $0.base64EncodedString() : nil },
                     receipt: receipt.flatMap { $0.count <= packingReceiptLimit ? $0.base64EncodedString() : nil })
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
        return try? e.encode(h)
    }
}

// MARK: - Demo data (invented)

extension Sample {
    /// A foreign order in kronor, a Klarna order with a pay-by day, a pre-order, a year-old order, two more collected
    /// Nordhem orders (so "Nordhem usually takes …" shows), a thing with a buy-again day.
    static func money02(_ d: inout JourneyData, today: String) {
        func day(_ n: Int) -> String { Day.adding(today, days: n) ?? today }
        var a = Order(id: "o_m02_1", shop: "Café Sol"); a.orderNo = "CS-1093"; a.ordered = day(-3); a.due = day(4)
        a.total = "€ 89,00"; a.totalKr = "1 015 kr"; a.totalKrFor = a.total; a.paidWith = PayWay.klarna.rawValue; a.payBy = day(12)
        a.items = [Item(id: "i_m02_1", name: "Ground coffee, 2 kg")]
        var b = Order(id: "o_m02_2", shop: "Bergfeld Sport"); b.ordered = day(-10); b.due = day(30); b.preorder = true; b.total = "1 990 kr"
        b.paidWith = PayWay.card.rawValue
        b.items = [Item(id: "i_m02_2", name: "Trail watch, limited edition")]
        var c = Order(id: "o_m02_3", shop: "Lindqvist Books"); c.orderNo = "LB-3301"; c.ordered = day(-420); c.due = day(-410); c.total = "320 kr"
        c.items = [Item(id: "i_m02_3", name: "Atlas of Lighthouses")]; c.items[0].got = true; c.items[0].gotAt = day(-408)
        var e = Order(id: "o_m02_4", shop: "Nordhem"); e.orderNo = "NH-55300"; e.ordered = day(-70); e.due = day(-62); e.total = "420 kr"; e.paidWith = PayWay.swish.rawValue
        e.items = [Item(id: "i_m02_4", name: "Wool socks", qty: "2")]; e.items[0].got = true; e.items[0].gotAt = day(-64)
        e.items[0].buyAgainOn = day(60)
        var f = Order(id: "o_m02_5", shop: "Nordhem"); f.orderNo = "NH-55411"; f.ordered = day(-55); f.due = day(-48); f.total = "159 kr"
        f.items = [Item(id: "i_m02_5", name: "Camp mug")]; f.items[0].got = true; f.items[0].gotAt = day(-49)
        f.items[0].sentToPackingAt = day(-30)
        let now = Date.stamp
        for (n, o) in [a, b, c, e, f].enumerated() {
            var o = o; o.createdAt = Moment.text(now.addingTimeInterval(Double(-20 - n) * 3600)); d.orders.append(o)
        }
    }
}
