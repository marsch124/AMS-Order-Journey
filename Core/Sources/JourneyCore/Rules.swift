import Foundation

// PackTrack's rules, carried over one for one (its spec, sections 1.5 and 5), plus the new ones.
// Everything here is worked out, never stored: arrival, lateness, the next date.

public enum Status: String, CaseIterable, Sendable {
    case late, today, soon, wait, done
    public var word: String {
        switch self { case .late: "Overdue"; case .today: "Due today"; case .soon: "Almost here"; case .wait: "Coming"; case .done: "All collected" }
    }
    public var group: String {
        switch self { case .late: "Late"; case .today: "Today"; case .soon: "Almost here"; case .wait: "Coming"; case .done: "Collected" }
    }
    public var rank: Int { Status.allCases.firstIndex(of: self)! }
}

public extension Order {
    /// PackTrack's colour hash, exactly: h = h*31 + code unit, kept to 32 bits, over the lower-cased shop name.
    static func hash(_ s: String) -> UInt32 {
        var h: UInt32 = 0
        for u in s.utf16 { h = h &* 31 &+ UInt32(u) }
        return h
    }
    var colourKey: ShopColour {
        if let c = ShopColour(rawValue: colour) { return c }
        let seed = (shop.isEmpty ? id : shop).lowercased()
        return ShopColour.allCases[Int(Order.hash(seed) % 8)]
    }

    var allIn: Bool { items.isEmpty ? got : items.allSatisfy(\.settled) }
    var gotCount: Int { items.filter(\.got).count }
    var hasItemDates: Bool { items.contains { !$0.due.isEmpty } }
    var hasItemPhases: Bool { items.contains { $0.phase == "shipped" || $0.phase == "collect" } }

    private func itemDues(pendingOnly: Bool) -> [String] {
        items.filter { !$0.due.isEmpty && (!pendingOnly || !$0.got) }.map(\.due).sorted()
    }
    /// The next day to wait for.
    var effDue: String { itemDues(pendingOnly: true).first ?? due }
    /// The last day it may come: after this it is late.
    var lastDue: String {
        let p = itemDues(pendingOnly: true)
        return p.isEmpty ? (dueTo.isEmpty ? due : dueTo) : p.last!
    }
    var dueRange: (a: String, b: String) {
        if hasItemDates { return (effDue, lastDue == effDue ? "" : lastDue) }
        return (due, (!dueTo.isEmpty && dueTo != due) ? dueTo : "")
    }

    func status(today: String = Day.today) -> Status {
        if allIn { return .done }
        if preorder { return .wait }   // 0.2: a pre-order is never late and never nags (it has its own quiet group)
        let last = lastDue
        guard let dLast = Days.between(today, last) else { return .wait }
        let dFirst = Days.between(today, effDue) ?? dLast
        if dLast < 0 { return .late }
        if dFirst == 0 || dLast == 0 { return .today }
        if dLast <= 2 { return .soon }
        return .wait
    }

    /// Where the order is: collected when every thing is in; with phases on the things, the furthest-on parcel.
    var phaseOf: Phase {
        if allIn { return .arrived }
        if hasItemPhases {
            return items.filter { !$0.got }.map { Phase.from(stored: $0.phase) }.max { $0.rank < $1.rank } ?? .ordered
        }
        return Phase.from(stored: phase)
    }
    /// "1 of 3" when the things are at different steps.
    var phaseSplit: (at: Int, n: Int)? {
        let p = phaseOf
        guard (p == .shipped || p == .collect), hasItemPhases else { return nil }
        let at = items.filter { !$0.got && $0.phase == p.stored }.count
        return at < items.count ? (at, items.count) : nil
    }

    var openTodos: [Todo] { todos.filter { !$0.done } }
    var openReturns: Int { items.filter(\.isReturning).count }
    var anyReturn: Bool { items.contains { $0.ret != nil } }
    /// The most urgent open return: overdue ones first, then the earliest return-by day.
    var leadReturn: Item? {
        items.filter(\.isReturning).sorted { a, b in
            let la = Rules.returnLate(a), lb = Rules.returnLate(b)
            if la != lb { return la }
            let ba = a.ret?.by ?? "", bb = b.ret?.by ?? ""
            if ba.isEmpty != bb.isEmpty { return !ba.isEmpty }
            return ba < bb
        }.first
    }
    var firstPicture: String? { items.first { !$0.img.isEmpty }?.img }
    /// The day the last thing came (latest tick day).
    var lastArrival: String? { items.map(\.gotAt).filter { !$0.isEmpty }.max() }
    /// A short name for lists: the single thing's name, or "3 things".
    var title: String {
        let named = items.filter { !$0.name.isEmpty }
        if named.count == 1 { return named[0].name }
        if named.isEmpty { return shop.isEmpty ? "Order" : shop }
        return "\(named.count) things"
    }
}

public enum Days {
    /// Whole days from `a` to `b` (negative = b is before a); nil when either is not a day.
    public static func between(_ a: String, _ b: String, calendar: Calendar = .current) -> Int? {
        guard let da = Day.date(a, calendar: calendar), let db = Day.date(b, calendar: calendar) else { return nil }
        return calendar.dateComponents([.day], from: da, to: db).day
    }
    /// Swedish working day: not Saturday, Sunday or a holiday PackTrack counted.
    public static func isWorkday(_ day: String, calendar: Calendar = .current) -> Bool {
        guard let d = Day.date(day, calendar: calendar) else { return false }
        let wd = calendar.component(.weekday, from: d)
        if wd == 1 || wd == 7 { return false }
        return !SwedishHolidays.isHoliday(d, calendar: calendar)
    }
    public static func addWorkdays(_ from: String, _ k: Int, calendar: Calendar = .current) -> String {
        var day = Day.date(from, calendar: calendar) == nil ? Day.today : from
        var left = max(0, k), guardN = 0
        while left > 0 && guardN < 400 {
            day = Day.adding(day, days: 1, calendar: calendar) ?? day
            if isWorkday(day, calendar: calendar) { left -= 1 }
            guardN += 1
        }
        return day
    }
}

public enum Rules {
    public static func returnLate(_ i: Item, today: String = Day.today) -> Bool {
        guard let r = i.ret, r.phase == .todo, let d = Days.between(today, r.by) else { return false }
        return d < 0
    }
    public static func todoLate(_ t: Todo, today: String = Day.today) -> Bool {
        guard !t.done, let d = Days.between(today, t.due) else { return false }
        return d < 0
    }

    /// Home list order: late, today, almost here, coming, collected; within a group by the last day, then newest.
    public static func sorted(_ orders: [Order], today: String = Day.today) -> [Order] {
        orders.sorted { a, b in
            let sa = a.status(today: today), sb = b.status(today: today)
            if sa != sb { return sa.rank < sb.rank }
            if sa == .done { return a.createdAt > b.createdAt }
            let la = a.lastDue, lb = b.lastDue
            if la.isEmpty != lb.isEmpty { return !la.isEmpty }
            if la != lb { return la < lb }
            return a.createdAt > b.createdAt
        }
    }
    public static func groups(_ orders: [Order], today: String = Day.today) -> [(Status, [Order])] {
        let s = sorted(orders, today: today)
        return Status.allCases.compactMap { st in
            let list = s.filter { $0.status(today: today) == st }
            return list.isEmpty ? nil : (st, list)
        }
    }

    // MARK: Moving along

    /// The whole order to a step (PackTrack's setPhase).
    public static func setPhase(_ o: inout Order, _ ph: Phase, today: String = Day.today) {
        if ph == .arrived {
            o.phase = ""
            if o.items.isEmpty { o.got = true }
            for i in o.items.indices {
                o.items[i].phase = ""
                if !o.items[i].got { o.items[i].got = true; o.items[i].gotAt = today }
            }
        } else {
            if o.allIn {
                if o.items.isEmpty { o.got = false }
                for i in o.items.indices { o.items[i].got = false; o.items[i].gotAt = "" }
            }
            o.phase = ph.stored
            for i in o.items.indices where !o.items[i].got { o.items[i].phase = o.phase }
        }
        o.phaseAt = today
    }
    /// One thing to a step.
    public static func setItemPhase(_ o: inout Order, itemID: String, _ ph: Phase, today: String = Day.today) {
        guard let i = o.items.firstIndex(where: { $0.id == itemID }) else { return }
        if ph == .arrived {
            o.items[i].phase = ""
            if !o.items[i].got { o.items[i].got = true; o.items[i].gotAt = today }
        } else {
            if o.items[i].got { o.items[i].got = false; o.items[i].gotAt = "" }
            o.items[i].phase = ph.stored
        }
        o.phaseAt = today
    }
    /// Tap on a thing: tick it in, or take the tick back.
    public static func toggleGot(_ o: inout Order, itemID: String, today: String = Day.today) {
        guard let i = o.items.firstIndex(where: { $0.id == itemID }) else { return }
        o.items[i].got.toggle()
        o.items[i].gotAt = o.items[i].got ? today : ""
        if o.items[i].got { o.items[i].phase = "" }
    }
    public static func stepReturn(_ o: inout Order, itemID: String, to step: ReturnInfo.Step, today: String = Day.today) {
        guard let i = o.items.firstIndex(where: { $0.id == itemID }), var r = o.items[i].ret else { return }
        r.phase = step
        if step == .sent, r.sentAt.isEmpty { r.sentAt = today }
        if step == .done, r.doneAt.isEmpty { r.doneAt = today }
        o.items[i].ret = r
    }

    // MARK: Suggestions

    public struct Suggestion: Equatable, Sendable { public let text: String; public let due: String; public let why: String }

    public static func nameKey(_ s: String) -> String {
        let low = s.lowercased()
        let kept = low.unicodeScalars.filter { ("a"..."z").contains($0) || ("0"..."9").contains($0) || "äöüß".unicodeScalars.contains($0) }
        return String(String.UnicodeScalarView(kept).prefix(40))
    }

    /// PackTrack's suggested follow-ups, at most 3, none that is already there.
    public static func suggestions(_ o: Order, today: String = Day.today) -> [Suggestion] {
        let arrived = o.allIn
        let arrival = o.lastArrival ?? (arrived ? today : nil)
        let ld = o.lastDue
        var out: [Suggestion] = []
        if !arrived, !ld.isEmpty, o.phaseOf == .collect {
            let place = o.pickup.split(separator: ",").first.map(String.init) ?? ""
            let soon = (Days.between(today, ld) ?? 0) <= 1
            out.append(.init(text: "Collect it" + (place.isEmpty ? "" : " from " + place),
                             due: soon ? today : (Day.adding(ld, days: -1) ?? ld),
                             why: soon ? "it goes back after \(Words.dayMonth(ld))" : "the day before it goes back"))
        } else if !arrived, !ld.isEmpty {
            let late = (Days.between(today, ld) ?? 0) < 0
            out.append(.init(text: "Chase " + (o.shop.isEmpty ? "the shop" : o.shop),
                             due: late ? today : (Day.adding(ld, days: 3) ?? ld),
                             why: late ? "it is already overdue" : "three days after the promised date"))
        }
        if let a = arrival, !o.anyReturn {
            out.append(.init(text: "Return window closes", due: Day.adding(a, days: 14) ?? a, why: "14 days from delivery to change your mind"))
        }
        if arrived {
            out.append(.init(text: "Register the warranty", due: Days.addWorkdays(arrival ?? today, 5), why: "while the receipt is still to hand"))
        }
        if o.items.contains(where: { $0.ret.map { Returns02.needsRefundChase($0, today: today) } ?? false }) {
            out.append(.init(text: "Ask about the refund", due: today, why: "no refund 14 days after sending it back"))
        }
        let have = Set(o.todos.map { nameKey($0.text) })
        return Array(out.filter { !have.contains(nameKey($0.text)) }.prefix(3))
    }

    /// "Most shops give you 14 days": the return-by day offered for a thing.
    public static func returnBySuggestion(_ o: Order, _ i: Item) -> String? {
        let from = [i.gotAt, o.lastArrival ?? "", i.due, o.due].first { !$0.isEmpty }
        return from.flatMap { Day.adding($0, days: 14) }
    }

    // MARK: A second mail for the same order

    /// Names match when equal, or when the longer one only has 1–3 digits more (a trimmed "× 4"). "Kabel" ≠ "Kabelbinder".
    public static func sameItemName(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let (s, l) = a.count <= b.count ? (a, b) : (b, a)
        guard s.count >= 4, l.hasPrefix(s) else { return false }
        let rest = l.dropFirst(s.count)
        return (1...3).contains(rest.count) && rest.allSatisfy(\.isNumber)
    }

    /// Folds what a newer mail says into the order already there (PackTrack's mergeInto). Phase only moves forward.
    public static func merge(_ t: inout Order, with s: Order, today: String = Day.today) {
        if t.shop.isEmpty { t.shop = s.shop }
        if t.orderNo.isEmpty { t.orderNo = s.orderNo }
        if t.ordered.isEmpty { t.ordered = s.ordered }
        if t.total.isEmpty { t.total = s.total }
        if !s.note.isEmpty, !t.note.contains(s.note) { t.note = t.note.isEmpty ? s.note : t.note + " · " + s.note }
        if !s.pickup.isEmpty { t.pickup = s.pickup }
        if !s.mailUrl.isEmpty { t.mailUrl = s.mailUrl }
        if !s.due.isEmpty { t.due = s.due; t.dueTo = s.dueTo }
        if !s.carrier.isEmpty { t.carrier = s.carrier }
        if !s.tracking.isEmpty { t.tracking = s.tracking }
        if !s.trackUrl.isEmpty { t.trackUrl = s.trackUrl }
        if !s.pickupCode.isEmpty { t.pickupCode = s.pickupCode }
        if !s.collectBy.isEmpty { t.collectBy = s.collectBy }
        let sp = Phase.from(stored: s.phase)
        if sp.rank > t.phaseOf.rank {
            t.phase = sp.stored; t.phaseAt = today
            for i in t.items.indices where !t.items[i].got && Phase.from(stored: t.items[i].phase).rank < sp.rank { t.items[i].phase = sp.stored }
        }
        for si in s.items {
            let k = nameKey(si.name)
            if let j = t.items.firstIndex(where: { nameKey($0.name) == k }) ?? t.items.firstIndex(where: { sameItemName(nameKey($0.name), k) }) {
                if t.items[j].img.isEmpty { t.items[j].img = si.img }
                if t.items[j].qty.isEmpty { t.items[j].qty = si.qty }
                if !si.name.isEmpty, si.name.count < t.items[j].name.count { t.items[j].name = si.name }
            } else { t.items.append(si) }
        }
        t.todos += s.todos
    }

    // MARK: Evaluation, warranty, money (new)

    /// Things that came at least `days` days ago and have no verdict yet: "Keep or return?"
    public static func needsVerdict(_ o: Order, today: String = Day.today, days: Int = 3) -> [Item] {
        o.items.filter { i in
            guard i.got, i.verdict == .none, i.ret == nil, let d = Days.between(i.gotAt, today) else { return false }
            return d >= days
        }
    }
    /// Keepers that came 30 days ago or more and were never asked "Used it?".
    public static func needsUsedCheck(_ o: Order, today: String = Day.today) -> [Item] {
        o.items.filter { i in
            guard i.verdict == .keeper, i.used.isEmpty, let d = Days.between(i.gotAt, today) else { return false }
            return d >= 30
        }
    }

    /// A written amount → a number, for adding up: "1 299 kr", "€ 129,00", "129.00", "1.299,50 €".
    public static func amount(_ text: String) -> Double? {
        var s = text.filter { $0.isNumber || $0 == "," || $0 == "." || $0 == "-" }
        guard s.contains(where: \.isNumber) else { return nil }
        if let lc = s.lastIndex(of: ","), let ld = s.lastIndex(of: ".") {
            if lc > ld { s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".") }
            else { s = s.replacingOccurrences(of: ",", with: "") }
        } else if s.contains(",") {
            let parts = s.split(separator: ",")
            s = (parts.last?.count == 3 && parts.count > 1) ? s.replacingOccurrences(of: ",", with: "") : s.replacingOccurrences(of: ",", with: ".")
        } else if s.filter({ $0 == "." }).count > 1 {
            s = s.replacingOccurrences(of: ".", with: "")
        }
        if s.hasSuffix("-") { s.removeLast() }
        return Double(s)
    }
    /// The currency sign or word in a written amount ("kr", "€", "SEK"), "" when none.
    public static func currency(_ text: String) -> String {
        let t = text.lowercased()
        if t.contains("€") || t.contains("eur") { return "€" }
        if t.contains("kr") || t.contains("sek") || t.contains(":-") { return "kr" }
        if t.contains("$") || t.contains("usd") { return "$" }
        if t.contains("£") || t.contains("gbp") { return "£" }
        return ""
    }
    /// Refunds still owed, added up per currency: [("kr", 1299.0), ("€", 129.0)].
    public static func owed(_ orders: [Order]) -> [(String, Double)] {
        var sums: [String: Double] = [:]
        for o in orders where !o.isRemoved {
            for i in o.items {
                guard let r = i.ret, r.phase != .done, r.moneyOwed, let v = amount(r.amount) else { continue }
                sums[currency(r.amount), default: 0] += v
            }
        }
        return sums.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
    /// Refunded but less came back than was owed.
    public static func shortRefund(_ r: ReturnInfo) -> Bool {
        guard r.phase == .done, r.moneyOwed, let a = amount(r.amount), let b = amount(r.refunded) else { return false }
        return b + 0.005 < a
    }
    /// Warranties ending within `days` days (and not yet over).
    public static func warrantyEnding(_ o: Order, today: String = Day.today, days: Int = 30) -> [Item] {
        o.items.filter { i in
            guard let d = Days.between(today, i.warrantyUntil) else { return false }
            return d >= 0 && d <= days
        }
    }

    /// Spending per shop and per month, from the totals (orders whose total can be read).
    public struct Spend: Equatable, Sendable { public var key: String; public var currency: String; public var sum: Double; public var orders: Int }
    public static func spendByShop(_ orders: [Order]) -> [Spend] {
        tally(orders) { $0.shop.isEmpty ? "Order" : $0.shop }.sorted { $0.sum > $1.sum }
    }
    public static func spendByMonth(_ orders: [Order]) -> [Spend] {
        tally(orders) { o in
            let d = !o.ordered.isEmpty ? o.ordered : String(o.createdAt.prefix(10))
            return String(d.prefix(7))
        }.sorted { $0.key > $1.key }
    }
    private static func tally(_ orders: [Order], key: (Order) -> String) -> [Spend] {
        var out: [String: Spend] = [:]
        for o in orders where !o.isRemoved {
            // 0.2: the kronor figure of a foreign total counts when there is one.
            let src = (!o.totalKr.isEmpty && o.totalKrFor == o.total) ? o.totalKr : o.total
            guard let v = amount(src) else { continue }
            let cur = currency(src), k = key(o)
            let id = k + "|" + cur
            out[id, default: Spend(key: k, currency: cur, sum: 0, orders: 0)].sum += v
            out[id]!.orders += 1
        }
        return Array(out.values)
    }

    /// Shop scorecard: on time, late, returned — from the orders that came.
    public struct Score: Equatable, Sendable { public var shop: String; public var orders: Int; public var onTime: Int; public var late: Int; public var returned: Int; public var stars: Double? }
    public static func scorecard(_ orders: [Order]) -> [Score] {
        var by: [String: Score] = [:]
        var starSum: [String: (Int, Int)] = [:]
        for o in orders where !o.isRemoved {
            let shop = o.shop.isEmpty ? "Order" : o.shop
            var s = by[shop] ?? Score(shop: shop, orders: 0, onTime: 0, late: 0, returned: 0, stars: nil)
            s.orders += 1
            if !o.preorder, let came = o.lastArrival, !o.lastDue.isEmpty, let d = Days.between(o.lastDue, came) {
                if d > 0 { s.late += 1 } else { s.onTime += 1 }
            }
            s.returned += o.items.filter { $0.ret != nil }.count
            for i in o.items where i.stars > 0 { starSum[shop, default: (0, 0)].0 += i.stars; starSum[shop, default: (0, 0)].1 += 1 }
            by[shop] = s
        }
        for (k, v) in starSum where v.1 > 0 { by[k]?.stars = Double(v.0) / Double(v.1) }
        return by.values.sorted { $0.orders > $1.orders }
    }
}

/// Day words in British English, as PackTrack wrote them: "Fri 5 Dec", "5–7 Dec", "30 Nov – 2 Dec".
public enum Words {
    static let gb = Locale(identifier: "en_GB")
    public static func dayMonth(_ day: String) -> String {
        guard let d = Day.date(day) else { return day }
        return d.formatted(.dateTime.day().month(.abbreviated).locale(gb))
    }
    public static func short(_ day: String) -> String {
        guard let d = Day.date(day) else { return day }
        return d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(gb))
    }
    public static func long(_ day: String) -> String {
        guard let d = Day.date(day) else { return day }
        return d.formatted(.dateTime.weekday(.abbreviated).day().month(.wide).year().locale(gb))
    }
    public static func range(_ a: String, _ b: String) -> String {
        guard !a.isEmpty else { return "" }
        guard !b.isEmpty, let da = Day.date(a), let db = Day.date(b) else { return short(a) }
        let cal = Calendar.current
        if cal.component(.month, from: da) == cal.component(.month, from: db) {
            return "\(cal.component(.day, from: da))–\(cal.component(.day, from: db)) " + db.formatted(.dateTime.month(.abbreviated).locale(gb))
        }
        return dayMonth(a) + " – " + dayMonth(b)
    }
    public static func days(_ n: Int) -> String { n == 1 ? "1 day" : "\(n) days" }
}
