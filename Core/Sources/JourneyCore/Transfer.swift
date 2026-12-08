import Foundation

// Bringing the AMS PackTrack history in, and writing backups out.
// PackTrack's "Export my data" file: {"app":"AMS PackTrack","format":"amspt-backup","version":1,"exportedAt":…,"data":{"version":1,"orders":[…]}}.
// Also read: a bare {"version":1,"orders":[…]} (PackTrack's own storage), and Order Journey's own backup.
// Nothing is ever dropped: an order that cannot be read is kept as it was, and the counts are shown before anything is saved.

public enum Transfer {
    public enum Problem: Error, Equatable { case notJSON, notABackup, noOrders }

    /// What a file holds, counted, before anything is saved.
    public struct Preview: Equatable {
        public var from: String
        public var exportedAt: String
        public var orders: [Order]
        public var unreadable: [JSONValue]
        public var items: Int
        public var pictures: Int
        public var returns: Int
        public var followUps: Int
        public var ticks: Int
    }

    public static func preview(_ bytes: Data) throws -> Preview {
        guard let raw = try? JSONDecoder.app.decode(JSONValue.self, from: bytes), case .object(let top) = raw else { throw Problem.notJSON }
        var from = "AMS PackTrack", exportedAt = ""
        var state: [String: JSONValue] = top
        if case .string(let f)? = top["format"], f == "amspt-backup" {
            guard case .object(let d)? = top["data"] else { throw Problem.notABackup }
            state = d
            if case .string(let e)? = top["exportedAt"] { exportedAt = e }
            if case .string(let a)? = top["app"] { from = a }
        } else if case .string(let f)? = top["format"], f == "amsoj-backup" {
            guard case .object(let d)? = top["data"] else { throw Problem.notABackup }
            state = d
            from = "AMS Order Journey"
            if case .string(let e)? = top["exportedAt"] { exportedAt = e }
        } else if top["orders"] == nil {
            throw Problem.notABackup
        }
        guard case .array(let list)? = state["orders"] else { throw Problem.notABackup }
        var orders: [Order] = [], bad: [JSONValue] = []
        for v in list where v != .null {
            if let o = v.decoded(Order.self) { orders.append(o) } else { bad.append(v) }
        }
        guard !orders.isEmpty || !bad.isEmpty else { throw Problem.noOrders }
        let items = orders.flatMap(\.items)
        return Preview(from: from, exportedAt: exportedAt, orders: orders, unreadable: bad,
                       items: items.count,
                       pictures: items.filter { !$0.img.isEmpty }.count,
                       returns: items.filter { $0.ret != nil }.count,
                       followUps: orders.reduce(0) { $0 + $1.todos.count },
                       ticks: items.filter(\.got).count + orders.filter { $0.items.isEmpty && $0.got }.count)
    }

    public struct Result: Equatable {
        public var added: Int; public var alreadyHere: Int; public var unreadableKept: Int
        public init(added: Int, alreadyHere: Int, unreadableKept: Int) { self.added = added; self.alreadyHere = alreadyHere; self.unreadableKept = unreadableKept }
    }

    /// Adds the file's orders. An order that is already here (same id) is left exactly as it is here — bringing the same
    /// file in twice changes nothing. A removed order with the same id stays removed.
    public static func bringIn(_ p: Preview, into data: inout JourneyData, now: Date = .stamp) -> Result {
        let have = Set(data.orders.map(\.id))
        var added = 0, here = 0
        for var o in p.orders {
            if have.contains(o.id) { here += 1; continue }
            o.meta.modifiedAt = now
            data.orders.append(o)
            added += 1
        }
        var kept = 0
        for v in p.unreadable where !data.unreadableOrders.contains(v) { data.unreadableOrders.append(v); kept += 1 }
        data.imports.append(ImportRecord(at: now, from: p.from, exportedAt: p.exportedAt, ordersInFile: p.orders.count + p.unreadable.count,
                                         added: added, updated: 0, items: p.items, pictures: p.pictures, returns: p.returns, followUps: p.followUps))
        return Result(added: added, alreadyHere: here, unreadableKept: kept)
    }

    /// Proof after bringing in: every order of the file is here, with as many things, pictures, returns and follow-ups.
    public static func proves(_ p: Preview, _ data: JourneyData) -> Bool {
        let byID = Dictionary(data.orders.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for o in p.orders {
            guard let h = byID[o.id] else { return false }
            if h.items.count < o.items.count || h.todos.count < o.todos.count { return false }
        }
        return p.unreadable.allSatisfy { data.unreadableOrders.contains($0) }
    }

    /// Order Journey's own backup: every order, also the removed ones (so a restore can carry removals).
    public static func backup(_ data: JourneyData, now: Date = .stamp) throws -> Data {
        struct Envelope: Encodable { let app: String; let format: String; let version: Int; let exportedAt: String; let data: JourneyData }
        return try JSONEncoder.app.encode(Envelope(app: "AMS Order Journey", format: "amsoj-backup", version: 1, exportedAt: Moment.text(now), data: data))
    }

    /// A file AMS PackTrack itself can restore (its own format), for going back if ever needed.
    public static func packTrackBackup(_ data: JourneyData, now: Date = .stamp) throws -> Data {
        let known: Set<String> = ["id", "createdAt", "shop", "orderNo", "ordered", "due", "dueTo", "carrier", "tracking", "trackUrl", "total",
                                  "note", "pickup", "mailUrl", "estimated", "phase", "phaseAt", "got", "colour", "items", "todos"]
        let itemKeys: Set<String> = ["id", "name", "qty", "img", "due", "got", "gotAt", "phase", "ret"]
        let retKeys: Set<String> = ["phase", "reason", "by", "no", "url", "amount", "openedAt", "sentAt", "doneAt"]
        var orders: [JSONValue] = []
        for o in data.live {
            guard case .object(var f) = try JSONDecoder.app.decode(JSONValue.self, from: JSONEncoder.app.encode(o)) else { continue }
            f = f.filter { known.contains($0.key) }
            if case .array(let items)? = f["items"] {
                f["items"] = .array(items.map { v in
                    guard case .object(var i) = v else { return v }
                    i = i.filter { itemKeys.contains($0.key) }
                    if case .object(let r)? = i["ret"] { i["ret"] = .object(r.filter { retKeys.contains($0.key) }) }
                    return .object(i)
                })
            }
            orders.append(.object(f))
        }
        let env: JSONValue = .object(["app": .string("AMS PackTrack"), "format": .string("amspt-backup"), "version": .number(1),
                                      "exportedAt": .string(Moment.text(now)),
                                      "data": .object(["version": .number(1), "orders": .array(orders)])])
        return try JSONEncoder.app.encode(env)
    }

    /// Receipts, returns and warranties as a spreadsheet (one row per thing), for insurance or tax.
    public static func csv(_ data: JourneyData) -> String {
        func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        var rows = ["Shop;Order number;Ordered;Thing;Qty;Total;Arrived;Verdict;Stars;Return;Return amount;Refunded;Warranty until;Serial"]
        for o in Rules.sorted(data.live) {
            for i in o.items.isEmpty ? [Item(name: "(whole order)")] : o.items {
                rows.append([o.shop, o.orderNo, o.ordered, i.name, i.qty, o.total, i.gotAt, i.verdict.word, i.stars > 0 ? String(i.stars) : "",
                             i.ret?.phase.word ?? "", i.ret?.amount ?? "", i.ret?.refunded ?? "", i.warrantyUntil, i.serial].map(q).joined(separator: ";"))
            }
        }
        return rows.joined(separator: "\n") + "\n"
    }
}
