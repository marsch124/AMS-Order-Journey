import Foundation

// 0.2 groundwork: the new stored things every lane of the 0.2 round leans on.
// New fields of an order, a thing or a return live in their record's `extra` (kept and written back by every
// version, also 0.1), read and written through the typed properties below — so no coding change and no field can
// be lost by an older device. Three new lists (shops, pickup places, away days) sit beside the orders in the file;
// the file's format is 2 from 0.2 on, so a 0.1 device holds its writes until it is updated (it would drop them).

extension Dictionary where Key == String, Value == JSONValue {
    func text(_ k: String) -> String { if case .string(let s)? = self[k] { return s }; return "" }
    mutating func setText(_ k: String, _ v: String) { if v.isEmpty { removeValue(forKey: k) } else { self[k] = .string(v) } }
    func flag(_ k: String) -> Bool { if case .bool(let b)? = self[k] { return b }; return false }
    mutating func setFlag(_ k: String, _ v: Bool) { if v { self[k] = .bool(true) } else { removeValue(forKey: k) } }
}

public extension Order {
    /// A pre-order: never "late"; its day is a release day (pick 8).
    var preorder: Bool { get { extra.flag("preorder") } set { extra.setFlag("preorder", newValue) } }
    /// How it was paid: one of `PayWay` raw values, or "" (pick 36).
    var paidWith: String { get { extra.text("paidWith") } set { extra.setText("paidWith", newValue) } }
    /// Pay-by day for an invoice / pay-later (pick 36).
    var payBy: String { get { extra.text("payBy") } set { extra.setText("payBy", newValue) } }
    /// The invoice / pay-later is paid: no more pay-by row or reminder.
    var paid: Bool { get { extra.flag("paid") } set { extra.setFlag("paid", newValue) } }
    /// The total in kronor, worked out once when the total is in another currency ("1 234 kr") (pick 34).
    var totalKr: String { get { extra.text("totalKr") } set { extra.setText("totalKr", newValue) } }
    /// File id of the photo of where the courier left it (pick 15).
    var leftPhoto: String { get { extra.text("leftPhoto") } set { extra.setText("leftPhoto", newValue) } }
    /// Day the "it is late" message went to the shop (pick 14).
    var chasedAt: String { get { extra.text("chasedAt") } set { extra.setText("chasedAt", newValue) } }
    /// Day a later mail last updated this order by itself, and what it changed in a few words (pick 3).
    var mailUpdatedAt: String { get { extra.text("mailUpdatedAt") } set { extra.setText("mailUpdatedAt", newValue) } }
    var mailUpdateNote: String { get { extra.text("mailUpdateNote") } set { extra.setText("mailUpdateNote", newValue) } }
    /// Day this order was last shared with someone (share with Anna).
    var sharedAt: String { get { extra.text("sharedAt") } set { extra.setText("sharedAt", newValue) } }
}

public extension Item {
    /// Remind to buy this again on this day (pick 42).
    var buyAgainOn: String { get { extra.text("buyAgainOn") } set { extra.setText("buyAgainOn", newValue) } }
    /// Day it was handed to AMS Packing (the Add to Packing button).
    var sentToPackingAt: String { get { extra.text("sentToPackingAt") } set { extra.setText("sentToPackingAt", newValue) } }
}

public extension ReturnInfo {
    /// Exchange instead of refund (pick 30): the last step means "the replacement is here".
    var exchange: Bool { get { extra.flag("exchange") } set { extra.setFlag("exchange", newValue) } }
    /// File id of the photo of the packed return (pick 29).
    var packedPhoto: String { get { extra.text("packedPhoto") } set { extra.setText("packedPhoto", newValue) } }
    /// Day the "where is my refund" mail went out (pick 31).
    var chasedAt: String { get { extra.text("chasedAt") } set { extra.setText("chasedAt", newValue) } }
}

/// How an order was paid (pick 36).
public enum PayWay: String, CaseIterable, Sendable {
    case card, klarna, invoice, swish, paypal, applePay, giftCard, other
    public var word: String {
        switch self {
        case .card: "Card"; case .klarna: "Klarna"; case .invoice: "Invoice"; case .swish: "Swish"; case .paypal: "PayPal"
        case .applePay: "Apple Pay"; case .giftCard: "Gift card"; case .other: "Other"
        }
    }
    /// Ways that are paid later and so have a pay-by day.
    public var later: Bool { self == .klarna || self == .invoice }
}

/// What the owner keeps about a shop (pick 32; also its own delivery time, pick 5).
public struct ShopInfo: Record, Sendable {
    public static let kindName = "Shop"
    public var id: String
    public var meta = Meta()
    /// The shop's name as written on its orders; matched with `Rules.nameKey`.
    public var name = ""
    public var returnAddress = ""
    /// Days to send something back, as a number in text ("30"); "" = not known.
    public var returnDays = ""
    /// The shop's return rules in its own words (who pays, how).
    public var returnRules = ""
    /// The shop's mail address for questions (late parcel, missing refund).
    public var email = ""
    public var extra: [String: JSONValue] = [:]
    public init(id: String = newID("s"), name: String) { self.id = id; self.name = name }
    enum K: String, CodingKey, CaseIterable { case id, meta, name, returnAddress, returnDays, returnRules, email }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        id = try c.get(.id, newID("s")); meta = (try? c.decodeIfPresent(Meta.self, forKey: .meta)) ?? Meta()
        name = try c.get(.name, ""); returnAddress = try c.get(.returnAddress, ""); returnDays = try c.get(.returnDays, "")
        returnRules = try c.get(.returnRules, ""); email = try c.get(.email, "")
        extra = unknownFields(d, known: Set(K.allCases.map(\.rawValue)))
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        try c.encode(id, forKey: .id); try c.encode(meta, forKey: .meta)
        for (k, v) in [(K.name, name), (.returnAddress, returnAddress), (.returnDays, returnDays), (.returnRules, returnRules),
                       (.email, email)] { try c.encode(v, forKey: k) }
        try writeUnknown(extra, e)
    }
}

/// A pickup place with its opening hours (picks 10, 11).
public struct PickupPlace: Record, Sendable {
    public static let kindName = "Pickup place"
    public var id: String
    public var meta = Meta()
    /// As written on orders' `pickup` ("ICA Kvantum Hageby, Norrköping"); matched with `Rules.nameKey`.
    public var name = ""
    /// Seven entries, Monday first: "08:00-21:00", or "" = closed / not known.
    public var hours: [String] = Array(repeating: "", count: 7)
    public var note = ""
    public var extra: [String: JSONValue] = [:]
    public init(id: String = newID("p"), name: String) { self.id = id; self.name = name }
    enum K: String, CodingKey, CaseIterable { case id, meta, name, hours, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        id = try c.get(.id, newID("p")); meta = (try? c.decodeIfPresent(Meta.self, forKey: .meta)) ?? Meta()
        name = try c.get(.name, ""); note = try c.get(.note, "")
        let h = (try? c.decodeIfPresent([String].self, forKey: .hours)) ?? []
        hours = (h + Array(repeating: "", count: 7)).prefix(7).map { $0 }
        extra = unknownFields(d, known: Set(K.allCases.map(\.rawValue)))
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        try c.encode(id, forKey: .id); try c.encode(meta, forKey: .meta); try c.encode(name, forKey: .name)
        try c.encode(hours, forKey: .hours); try c.encode(note, forKey: .note)
        try writeUnknown(extra, e)
    }
}

/// Days the owner is away (pick 12).
public struct AwayDays: Record, Sendable {
    public static let kindName = "Away days"
    public var id: String
    public var meta = Meta()
    public var from = ""
    public var to = ""
    public var note = ""
    public var extra: [String: JSONValue] = [:]
    public init(id: String = newID("a"), from: String, to: String, note: String = "") {
        self.id = id; self.from = from; self.to = to; self.note = note
    }
    enum K: String, CodingKey, CaseIterable { case id, meta, from, to, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        id = try c.get(.id, newID("a")); meta = (try? c.decodeIfPresent(Meta.self, forKey: .meta)) ?? Meta()
        from = try c.get(.from, ""); to = try c.get(.to, ""); note = try c.get(.note, "")
        extra = unknownFields(d, known: Set(K.allCases.map(\.rawValue)))
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        try c.encode(id, forKey: .id); try c.encode(meta, forKey: .meta)
        for (k, v) in [(K.from, from), (.to, to), (.note, note)] { try c.encode(v, forKey: k) }
        try writeUnknown(extra, e)
    }
    /// Is this day inside the range (both ends counted)?
    public func covers(_ day: String) -> Bool { !from.isEmpty && day >= from && day <= (to.isEmpty ? from : to) }
}

public extension JourneyData {
    var liveShops: [ShopInfo] { shops.filter { !$0.isRemoved } }
    var livePlaces: [PickupPlace] { places.filter { !$0.isRemoved } }
    var liveAway: [AwayDays] { away.filter { !$0.isRemoved } }
    /// The shop's kept details, matched by name.
    func shopInfo(_ name: String) -> ShopInfo? {
        let k = Rules.nameKey(name); return k.isEmpty ? nil : liveShops.first { Rules.nameKey($0.name) == k }
    }
    func place(_ name: String) -> PickupPlace? {
        let k = Rules.nameKey(name); return k.isEmpty ? nil : livePlaces.first { Rules.nameKey($0.name) == k }
    }
}
