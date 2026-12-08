import Foundation

// 0.2 lane "intake": the rules for getting orders in more ways — several mails at once (pick 1), a later mail that
// updates an order by itself (pick 3), a parcel label's barcode (pick 4) and a shop's web page (pick 6).
// All pure: the screens call these, the tests prove them.

public enum Intake02 {

    // MARK: Pick 1 — several mails in one pasted text

    /// Cuts a pasted text that holds several mails into one text per mail. A new mail starts at: a line of "="/"*"/"#"/"~"
    /// (8 or more) or "-"/"_" (24 or more); an mbox line "From name@host Mon Dec …"; or a header block ("From:" with a
    /// "Subject:" within the next 6 lines) once the mail before it has some words. Pieces under 20 letters are dropped.
    public static func splitMails(_ text: String) -> [String] {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var parts: [[String]] = [[]]
        func isRule(_ l: String) -> Bool {
            let t = l.trimmingCharacters(in: .whitespaces)
            if t.count >= 8, t.allSatisfy({ "=*#~".contains($0) }) { return true }
            return t.count >= 24 && t.allSatisfy { "-_".contains($0) }
        }
        func isMbox(_ l: String) -> Bool { l.range(of: #"^From \S+@\S+ .*\d{4}\s*$"#, options: .regularExpression) != nil }
        func header(_ l: String) -> Bool { ["From:", "Von:", "Från:", "De:"].contains { l.hasPrefix($0) } }
        func subject(_ l: String) -> Bool { ["Subject:", "Betreff:", "Ämne:", "Asunto:"].contains { l.hasPrefix($0) } }
        for (n, l) in lines.enumerated() {
            if isRule(l) { parts.append([]); continue }
            if isMbox(l) { parts.append([]); continue }
            if header(l), lines[(n + 1)..<min(lines.count, n + 7)].contains(where: subject) {
                let body = parts[parts.count - 1].filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                if body.count >= 3, !(parts.last ?? []).contains(where: header) || body.count >= 6 { parts.append([]) }
            }
            parts[parts.count - 1].append(l)
        }
        return parts.map { $0.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines) }.filter { $0.count >= 20 }
    }

    // MARK: Pick 3 — a mail finds its order

    /// The order a read mail belongs to: the same order number, or the same tracking number, and the same shop
    /// (when both name one). Removed orders never match.
    public static func twin(of s: Order, in orders: [Order]) -> Order? {
        let no = s.orderNo.filter { !$0.isWhitespace }.uppercased()
        let tr = s.tracking.filter { !$0.isWhitespace }.uppercased()
        let shop = Rules.nameKey(s.shop)
        return orders.first { o in
            guard !o.isRemoved, o.id != s.id else { return false }
            let sameShop = shop.isEmpty || Rules.nameKey(o.shop).isEmpty || Rules.nameKey(o.shop) == shop
            guard sameShop else { return false }
            if !no.isEmpty, o.orderNo.filter({ !$0.isWhitespace }).uppercased() == no { return true }
            if !tr.isEmpty, o.tracking.filter({ !$0.isWhitespace }).uppercased() == tr { return true }
            return false
        }
    }

    /// What a mail changed in a few words, "On its way · tracking added"; "" when it only repeated what was known.
    public static func changeNote(before a: Order, after b: Order) -> String {
        var bits: [String] = []
        if b.phaseOf.rank > a.phaseOf.rank { bits.append(b.phaseOf.word) }
        if a.tracking.isEmpty, !b.tracking.isEmpty { bits.append("tracking added") }
        else if a.tracking != b.tracking, !b.tracking.isEmpty { bits.append("tracking changed") }
        if a.due != b.due || a.dueTo != b.dueTo, !b.due.isEmpty { bits.append(a.due.isEmpty ? "delivery day added" : "delivery day changed") }
        if a.pickup != b.pickup, !b.pickup.isEmpty { bits.append("pickup place " + (a.pickup.isEmpty ? "added" : "changed")) }
        if a.pickupCode != b.pickupCode, !b.pickupCode.isEmpty { bits.append("pickup code added") }
        if a.collectBy != b.collectBy, !b.collectBy.isEmpty { bits.append("collect-by day added") }
        let more = b.items.count - a.items.count
        if more > 0 { bits.append(more == 1 ? "1 thing added" : "\(more) things added") }
        if a.total.isEmpty, !b.total.isEmpty { bits.append("total added") }
        guard let first = bits.first else { return "" }
        // Only the first word of the first bit is a capital ("On its way", "Tracking added").
        let head = first.prefix(1).uppercased() + first.dropFirst()
        return ([head] + bits.dropFirst()).joined(separator: " · ")
    }

    /// What happened to one read mail.
    public enum Outcome: Equatable, Sendable {
        case added(id: String)
        case updated(id: String, note: String)
        case same(id: String)
        public var id: String { switch self { case .added(let i), .updated(let i, _), .same(let i): i } }
    }

    /// Puts a read mail into the list: a new order, or folded quietly into the one it belongs to (`Rules.merge`),
    /// which then says "updated from a mail today" and what changed.
    @discardableResult
    public static func apply(_ s: Order, to orders: inout [Order], today: String = Day.today) -> Outcome {
        guard let t = twin(of: s, in: orders), let k = orders.firstIndex(where: { $0.id == t.id }) else {
            orders.append(s); return .added(id: s.id)
        }
        let before = orders[k]
        var o = before
        Rules.merge(&o, with: s, today: today)
        let note = changeNote(before: before, after: o)
        if note.isEmpty { orders[k] = o; return .same(id: o.id) }
        o.mailUpdatedAt = today; o.mailUpdateNote = note
        orders[k] = o
        return .updated(id: o.id, note: note)
    }

    // MARK: Pick 4 — which carrier a tracking number is

    /// The delivery service a number's shape points to, for the shapes the older guess does not know ("" when unsure).
    /// These are shapes seen on real labels as far as we know them — a guess, always shown as one and editable.
    public static func carrier(_ raw: String) -> String {
        let n = raw.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        func m(_ p: String) -> Bool { n.range(of: p, options: .regularExpression) != nil }
        if m("^1Z[0-9A-Z]{16}$") { return "UPS" }
        if m("^(00)?3[0-9]{17}$") && n.hasPrefix("37") || m("^[A-Z]{2}[0-9]{9}NO$") { return "Bring" }
        if m("^(00)?73[0-9]{14,16}$") || m("^[A-Z]{2}[0-9]{9}(SE|DK|FI)$") || m("^0037[0-9]{14,}$") { return "PostNord" }
        if m("^(IB|INS)[0-9A-Z]{8,}$") { return "Instabox" }
        if m("^(BB|BUD)[0-9A-Z]{8,}$") { return "Budbee" }
        if m("^(00)?340[0-9]{15,17}$") || m("^(JJD|JVGL|GM)[0-9A-Z]{10,}$") || m("^[0-9]{10}$") { return "DHL" }
        if m("^TBA[0-9]{9,}$") { return "Amazon" }
        return ""
    }

    // MARK: Pick 6 — a shop page becomes an order

    /// "1299.00" + "SEK" → "1 299 kr"; "49.9" + "EUR" → "€49.90"; unknown currency → the number and the code.
    public static func priceText(_ price: String, currency: String) -> String {
        let p = price.trimmingCharacters(in: .whitespaces)
        guard !p.isEmpty, let v = Rules.amount(p) else { return "" }
        let cur = currency.uppercased()
        let whole = v == v.rounded()
        func grouped(_ x: Double, decimals: Int) -> String {
            let s = String(format: "%.\(decimals)f", x)
            let parts = s.split(separator: ".", omittingEmptySubsequences: false)
            var int = String(parts[0]); var out = ""
            while int.count > 3 { out = " " + int.suffix(3) + out; int = String(int.dropLast(3)) }
            return int + out + (parts.count > 1 ? "." + parts[1] : "")
        }
        switch cur {
        case "SEK", "NOK", "DKK": return grouped(v, decimals: whole ? 0 : 2) + " " + (cur == "SEK" ? "kr" : cur == "NOK" ? "kr NOK" : "kr DKK")
        case "EUR": return "€" + grouped(v, decimals: 2)
        case "USD": return "$" + grouped(v, decimals: 2)
        case "GBP": return "£" + grouped(v, decimals: 2)
        case "": return grouped(v, decimals: whole ? 0 : 2)
        default: return grouped(v, decimals: whole ? 0 : 2) + " " + cur
        }
    }

    /// The shop's name from a page address: "https://www.nordhem.example/p/12" → "Nordhem".
    public static func shopName(fromURL url: String) -> String {
        guard let host = URL(string: url)?.host?.lowercased() else { return "" }
        var parts = host.split(separator: ".").map(String.init)
        if parts.first == "www" || parts.first == "shop" || parts.first == "m" { parts.removeFirst() }
        guard let name = parts.count > 1 ? parts[0] : parts.first, !name.isEmpty else { return "" }
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// A new order from what a shop page says: the shop, one thing (name, picture address) and the price as the total.
    public static func order(shop: String, name: String, price: String, currency: String, image: String, url: String,
                             today: String = Day.today) -> Order {
        var o = Order(shop: shop.isEmpty ? shopName(fromURL: url) : shop)
        o.ordered = today
        o.total = priceText(price, currency: currency)
        var i = Item(name: name.isEmpty ? "Thing" : name)
        i.img = image.hasPrefix("http") ? image : ""
        o.items = [i]
        if !url.isEmpty { o.note = "From the web page " + url }
        return o
    }
}

// MARK: Demo

public extension Sample {
    /// Pick 3 in the demo: one order was updated by a mail today.
    static func intake02(_ d: inout JourneyData, today: String) {
        guard let k = d.orders.firstIndex(where: { $0.id == "o_demo_1" }) else { return }
        d.orders[k].mailUpdatedAt = today
        d.orders[k].mailUpdateNote = "On its way · tracking added"
    }
}
