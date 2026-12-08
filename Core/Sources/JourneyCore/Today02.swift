import Foundation

// 0.2 lane "today": the Today page rule (pick 9), pickup grouping (10), opening hours (11), away days (12),
// "3 of 4 here" (13) and the Sunday summary (50). Everything is worked out, never stored.

public enum TodayPage {
    /// One line on the Today page that opens an order.
    public struct Row: Equatable, Sendable {
        public var orderID: String
        public var shop: String
        public var title: String
        /// The words under the title ("due today", "by Fri 12 Dec", "Pay by …").
        public var line: String
    }
    /// Parcels ready to collect at one place (pick 10).
    public struct PickupGroup: Equatable, Sendable {
        public var place: String          // first part of the pickup text: "ICA Kvantum Hageby"
        public var fullPlace: String      // as written on the orders
        public var orderIDs: [String]
        public var codes: [String]
        public var collectBy: String      // earliest collect-by day, or ""
        public var parcels: Int { orderIDs.count }
        /// "ICA Kvantum Hageby · 2 parcels · codes 4417, 8820 · collect by 14 Dec"
        public var line: String {
            var p = [place.isEmpty ? "No place noted" : place, parcels == 1 ? "1 parcel" : "\(parcels) parcels"]
            if !codes.isEmpty { p.append((codes.count == 1 ? "code " : "codes ") + codes.joined(separator: ", ")) }
            if !collectBy.isEmpty { p.append("collect by " + Words.dayMonth(collectBy)) }
            return p.joined(separator: " · ")
        }
    }
    public struct Sections: Equatable, Sendable {
        public var arrivesToday: [Row] = []
        public var collect: [PickupGroup] = []
        public var returnsSoon: [Row] = []
        public var followUps: [Row] = []
        public var payBySoon: [Row] = []
        public var buyAgain: [Row] = []
        public var isEmpty: Bool {
            arrivesToday.isEmpty && collect.isEmpty && returnsSoon.isEmpty && followUps.isEmpty && payBySoon.isEmpty && buyAgain.isEmpty
        }
    }

    /// Parcels ready to collect (not yet all in), grouped by pickup place; earliest collect-by first.
    public static func pickupGroups(_ orders: [Order]) -> [PickupGroup] {
        var by: [String: PickupGroup] = [:], order: [String] = []
        for o in orders where !o.allIn && o.phaseOf == .collect {
            let key = Rules.nameKey(o.pickup)
            var g = by[key] ?? PickupGroup(place: o.pickup.components(separatedBy: ",")[0].trimmingCharacters(in: .whitespaces),
                                           fullPlace: o.pickup, orderIDs: [], codes: [], collectBy: "")
            if by[key] == nil { order.append(key) }
            g.orderIDs.append(o.id)
            if !o.pickupCode.isEmpty { g.codes.append(o.pickupCode) }
            if !o.collectBy.isEmpty, g.collectBy.isEmpty || o.collectBy < g.collectBy { g.collectBy = o.collectBy }
            by[key] = g
        }
        return order.compactMap { by[$0] }.sorted { a, b in
            if a.collectBy.isEmpty != b.collectBy.isEmpty { return !a.collectBy.isEmpty }
            return a.collectBy < b.collectBy
        }
    }

    public static func sections(_ data: JourneyData, today: String) -> Sections {
        var s = Sections()
        let live = data.live
        func row(_ o: Order, _ line: String) -> Row { Row(orderID: o.id, shop: o.shop, title: o.title, line: line) }
        for o in Rules.sorted(live, today: today) where !o.allIn && o.phaseOf != .collect && o.status(today: today) == .today {
            s.arrivesToday.append(row(o, o.effDue == today || o.effDue.isEmpty ? "Due today" : "Due by " + Words.dayMonth(o.lastDue)))
        }
        s.collect = pickupGroups(live)
        for o in live {
            for i in o.items {
                if let r = i.ret, r.phase == .todo, !r.by.isEmpty, let d = Days.between(today, r.by), d <= 3 {
                    s.returnsSoon.append(row(o, i.name + " · " + (d < 0 ? "send back, \(Words.days(-d)) late" : d == 0 ? "send back today" : "send back by " + Words.dayMonth(r.by))))
                }
                if !i.buyAgainOn.isEmpty, i.buyAgainOn <= today { s.buyAgain.append(row(o, "Buy " + (i.name.isEmpty ? "it" : i.name) + " again")) }
            }
            for t in o.todos where !t.done && !t.due.isEmpty && t.due <= today { s.followUps.append(row(o, t.text)) }
            if !o.payBy.isEmpty, !o.paid, let d = Days.between(today, o.payBy), d <= 7 {
                s.payBySoon.append(row(o, d < 0 ? "Pay by \(Words.dayMonth(o.payBy)) · \(Words.days(-d)) late" : d == 0 ? "Pay today" : "Pay by " + Words.dayMonth(o.payBy)))
            }
        }
        s.returnsSoon.sort { $0.line < $1.line }
        s.payBySoon.sort { $0.line < $1.line }
        return s
    }

    // MARK: Sunday summary (pick 50)

    public struct Week: Equatable, Sendable { public var expected = 0, collect = 0, returns = 0 }

    /// The coming 7 days from `start` (start counted).
    public static func week(_ data: JourneyData, start: String) -> Week {
        var w = Week()
        let end = Day.adding(start, days: 6) ?? start
        for o in data.live {
            // Returns come after arrival, so they are counted for every order (also those all in).
            for i in o.items { if let r = i.ret, r.phase == .todo, !r.by.isEmpty, r.by <= end { w.returns += 1 } }
            guard !o.allIn else { continue }
            if o.phaseOf == .collect { w.collect += 1 }
            // A pre-order never nags, also not in the Sunday summary.
            else if !o.preorder, !o.effDue.isEmpty, o.effDue >= start, o.effDue <= end { w.expected += 1 }
        }
        return w
    }
    public static func weekText(_ w: Week) -> String {
        var p: [String] = []
        if w.expected > 0 { p.append(w.expected == 1 ? "1 parcel expected" : "\(w.expected) parcels expected") }
        if w.collect > 0 { p.append("\(w.collect) to collect") }
        if w.returns > 0 { p.append(w.returns == 1 ? "1 return to send" : "\(w.returns) returns to send") }
        return p.isEmpty ? "This week: nothing expected." : "This week: " + p.joined(separator: ", ")
    }
}

// MARK: Pickup opening hours (pick 11)

public enum PlaceHours {
    /// "08:00-21:00" → minutes since midnight.
    public static func parse(_ s: String) -> (open: Int, close: Int)? {
        let p = s.split(separator: "-").map(String.init)
        guard p.count == 2, let a = minutes(p[0]), let b = minutes(p[1]) else { return nil }
        return (a, b)
    }
    public static func minutes(_ s: String) -> Int? {
        let t = s.split(separator: ":"); guard t.count == 2, let h = Int(t[0]), let m = Int(t[1]) else { return nil }
        return h * 60 + m
    }
    public static func text(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
    public static func hours(_ open: Int, _ close: Int) -> String { text(open) + "-" + text(close) }

    /// "Open now · closes 21:00" / "Closed now · opens 08:00" / "Closed now · opens Tue 08:00"; nil when no hours are kept.
    public static func state(_ place: PickupPlace?, now: Date, calendar: Calendar = .current) -> String? {
        guard let place, place.hours.contains(where: { parse($0) != nil }) else { return nil }
        let wd = (calendar.component(.weekday, from: now) + 5) % 7          // Monday = 0
        let nowMin = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        if let h = parse(place.hours[wd]), nowMin >= h.open, nowMin < h.close { return "Open now · closes " + text(h.close) }
        if let h = parse(place.hours[wd]), nowMin < h.open { return "Closed now · opens " + text(h.open) }
        for k in 1...7 {
            let d = (wd + k) % 7
            if let h = parse(place.hours[d]) {
                let name = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][d]
                return "Closed now · opens " + (k == 1 ? "tomorrow " : name + " ") + text(h.open)
            }
        }
        return nil
    }
}

// MARK: Away days (pick 12) and "3 of 4 here" (pick 13)

public extension Order {
    /// "3 of 4 here" when an order with several things has some in; nil otherwise.
    var hereLine: String? { items.count > 1 && gotCount > 0 ? "\(gotCount) of \(items.count) here" : nil }
}

public enum AwayCheck {
    /// The away range the order's expected day (or collect-by day) falls in, with the line to show; nil when none.
    public static func line(_ o: Order, _ data: JourneyData) -> String? {
        guard !o.allIn else { return nil }
        let collecting = o.phaseOf == .collect
        let days = collecting ? [o.collectBy, o.effDue] : [o.effDue, o.lastDue]
        for a in data.liveAway {
            guard days.contains(where: { !$0.isEmpty && a.covers($0) }) else { continue }
            let span = " (" + Words.dayMonth(a.from) + (a.to.isEmpty || a.to == a.from ? "" : " – " + Words.dayMonth(a.to)) + ")"
            return (collecting && !o.collectBy.isEmpty && a.covers(o.collectBy) ? "Collect-by day is while you are away" : "Arrives while you are away") + span
        }
        return nil
    }
}

// MARK: Demo data

public extension Sample {
    /// Today lane: a second parcel at the same pickup place, a place with hours, an away range, a pay-by, a buy-again.
    static func today02(_ d: inout JourneyData, today: String) {
        func day(_ n: Int) -> String { Day.adding(today, days: n) ?? today }
        var o = Order(id: "o_demo_t1", shop: "Café Sol"); o.ordered = day(-4); o.due = day(-1); o.collectBy = day(5)
        o.phase = "collect"; o.pickup = "ICA Kvantum Hageby, Norrköping"; o.pickupCode = "8820"; o.carrier = "Instabox"; o.total = "219 kr"
        o.items = [Item(id: "i_dt1", name: "Coffee beans"), Item(id: "i_dt2", name: "Cups"), Item(id: "i_dt3", name: "Filter papers")]
        o.items.indices.forEach { o.items[$0].phase = "collect" }
        o.items[2].got = true; o.items[2].gotAt = day(-1); o.items[2].phase = ""
        o.payBy = day(4); o.paidWith = PayWay.invoice.rawValue
        o.todos = [Todo(id: "t_dt1", text: "Ask about the missing cup", due: day(0))]
        o.items[0].buyAgainOn = day(0)
        o.createdAt = Moment.text(Date.stamp)
        var far = Order(id: "o_demo_t2", shop: "Bergfeld Sport"); far.ordered = day(-1); far.due = day(12); far.total = "420 kr"
        far.items = [Item(id: "i_dt4", name: "Ski gloves")]; far.createdAt = Moment.text(Date.stamp)
        d.orders += [o, far]
        var p = PickupPlace(name: "ICA Kvantum Hageby, Norrköping")
        p.hours = ["08:00-21:00", "08:00-21:00", "08:00-21:00", "08:00-21:00", "08:00-21:00", "09:00-20:00", ""]
        p.note = "Parcel shelf by the checkouts"
        d.places = [p]
        d.away = [AwayDays(from: day(10), to: day(24), note: "Winter break")]
    }
}
