import Foundation

// What AMS Order Journey knows. The order, item, return and follow-up fields carry EXACTLY the names the web app
// AMS PackTrack (1.0–1.16) wrote, so a PackTrack backup reads in field for field and nothing of the history is lost.
// New things (evaluation, warranty, files, pickup code …) are extra fields beside them. A field this version does
// not know is kept as it was (`extra`) and written back, so an older device never throws a newer field away.
// Days are text "2026-12-08" (a calendar day, never a moment), as in PackTrack.

/// The stamps every record carries for merging between devices.
public struct Meta: Codable, Equatable, Sendable {
    public var createdAt: Date
    public var modifiedAt: Date
    /// Removed records stay as a tombstone so the removal reaches the other devices.
    public var deletedAt: Date?
    public init(now: Date = .stamp) { createdAt = now; modifiedAt = now; deletedAt = nil }
    enum CodingKeys: String, CodingKey { case createdAt, modifiedAt, deletedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        createdAt = try c.get(.createdAt, Date(timeIntervalSince1970: 0))
        modifiedAt = try c.get(.modifiedAt, createdAt)
        deletedAt = try c.opt(.deletedAt)
    }
    public mutating func touch(_ now: Date = .stamp) { modifiedAt = now }
}

/// Any key, for reading and keeping fields this version does not know.
struct AnyKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init(_ s: String) { stringValue = s }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

/// Every key of the record that is not in `known`, exactly as it was.
func unknownFields(_ d: Decoder, known: Set<String>) -> [String: JSONValue] {
    guard let c = try? d.container(keyedBy: AnyKey.self) else { return [:] }
    var out: [String: JSONValue] = [:]
    for k in c.allKeys where !known.contains(k.stringValue) {
        if let v = try? c.decode(JSONValue.self, forKey: k) { out[k.stringValue] = v }
    }
    return out
}
func writeUnknown(_ extra: [String: JSONValue], _ e: Encoder) throws {
    guard !extra.isEmpty else { return }
    var c = e.container(keyedBy: AnyKey.self)
    for (k, v) in extra { try c.encode(v, forKey: AnyKey(k)) }
}
private extension KeyedDecodingContainer {
    /// PackTrack wrote booleans as true/false, but a hand-made file may hold 0/1 or "": read all of them.
    func flag(_ key: Key) -> Bool {
        if let v = try? decodeIfPresent(Bool.self, forKey: key) { return v }
        if let v = try? decodeIfPresent(Int.self, forKey: key) { return v != 0 }
        if let v = try? decodeIfPresent(String.self, forKey: key) { return !v.isEmpty && v != "false" && v != "0" }
        return false
    }
    /// Text, also when the file holds a number there (a quantity written as 2).
    func text(_ key: Key) -> String {
        if let v = try? decodeIfPresent(String.self, forKey: key) { return v }
        if let v = try? decodeIfPresent(Int.self, forKey: key) { return String(v) }
        if let v = try? decodeIfPresent(Double.self, forKey: key) { return String(v) }
        return ""
    }
}

// MARK: - The delivery journey

/// Where a parcel is. Only the two middle steps are ever stored (PackTrack's rule): "ordered" is the empty value and
/// "collected" is worked out from the ticks, so a tick and a phase can never disagree.
public enum Phase: String, CaseIterable, Codable, Sendable {
    case ordered, shipped, collect, arrived
    public var rank: Int { Phase.allCases.firstIndex(of: self)! }
    public var next: Phase { Phase.allCases[(rank + 1) % 4] }
    /// The stored form: "" for ordered, the word for the two middle steps.
    public var stored: String { (self == .shipped || self == .collect) ? rawValue : "" }
    public static func from(stored s: String) -> Phase { s == "shipped" ? .shipped : s == "collect" ? .collect : .ordered }
    public var word: String {
        switch self { case .ordered: "Ordered"; case .shipped: "On its way"; case .collect: "Ready to collect"; case .arrived: "Collected" }
    }
    public var tab: String {
        switch self { case .ordered: "Ordered"; case .shipped: "On its way"; case .collect: "To collect"; case .arrived: "Collected" }
    }
}

/// A return: Sending back → Sent back → Refunded. PackTrack's 9 fields plus the new ones.
public struct ReturnInfo: Codable, Equatable, Sendable {
    public enum Step: String, CaseIterable, Codable, Sendable {
        case todo, sent, done
        public var word: String { switch self { case .todo: "Sending back"; case .sent: "Sent back"; case .done: "Refunded" } }
        public var tab: String { switch self { case .todo: "To send"; case .sent: "Sent"; case .done: "Refunded" } }
        public var next: Step { switch self { case .todo: .sent; case .sent: .done; case .done: .todo } }
    }
    public var phase: Step = .todo
    public var reason = ""
    /// Return-by day.
    public var by = ""
    /// The shop's return number (RMA).
    public var no = ""
    /// The return page or label link.
    public var url = ""
    /// Money owed back, as written ("129,00 €").
    public var amount = ""
    public var openedAt = ""
    public var sentAt = ""
    public var doneAt = ""
    // New in Order Journey
    /// Where it was handed in (a shop, a parcel point).
    public var dropOff = ""
    /// The return parcel's own tracking number.
    public var tracking = ""
    /// What actually came back, as written; "" = not checked yet.
    public var refunded = ""
    /// File id of the return label (PDF or picture) and of the drop-off receipt photo.
    public var labelFile = ""
    public var receiptFile = ""
    public var extra: [String: JSONValue] = [:]

    public init() {}
    public static let reasons = ["Damaged", "Faulty", "Wrong item", "Doesn't fit", "Not as described", "Never arrived", "Changed my mind"]

    enum K: String, CodingKey, CaseIterable {
        case phase, reason, by, no, url, amount, openedAt, sentAt, doneAt, dropOff, tracking, refunded, labelFile, receiptFile
    }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        phase = Step(rawValue: c.text(.phase)) ?? .todo
        reason = c.text(.reason); by = c.text(.by); no = c.text(.no); url = c.text(.url); amount = c.text(.amount)
        openedAt = c.text(.openedAt); sentAt = c.text(.sentAt); doneAt = c.text(.doneAt)
        dropOff = c.text(.dropOff); tracking = c.text(.tracking); refunded = c.text(.refunded)
        labelFile = c.text(.labelFile); receiptFile = c.text(.receiptFile)
        extra = unknownFields(d, known: Set(K.allCases.map(\.rawValue)))
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        try c.encode(phase.rawValue, forKey: .phase)
        for (k, v) in [(K.reason, reason), (.by, by), (.no, no), (.url, url), (.amount, amount), (.openedAt, openedAt),
                       (.sentAt, sentAt), (.doneAt, doneAt)] { try c.encode(v, forKey: k) }
        for (k, v) in [(K.dropOff, dropOff), (.tracking, tracking), (.refunded, refunded), (.labelFile, labelFile),
                       (.receiptFile, receiptFile)] where !v.isEmpty { try c.encode(v, forKey: k) }
        try writeUnknown(extra, e)
    }
    /// Is the return valid at all? PackTrack: a return without one of the three steps is no return.
    static func read(_ c: KeyedDecodingContainer<Item.K>) -> ReturnInfo? {
        guard let raw = try? c.decodeIfPresent(JSONValue.self, forKey: .ret),
              case .object(let fields) = raw, case .string(let p)? = fields["phase"], Step(rawValue: p) != nil else { return nil }
        return raw.decoded(ReturnInfo.self)
    }
}

/// What the owner thinks of a thing once it is here (new in Order Journey).
public enum Verdict: String, CaseIterable, Codable, Sendable {
    case none = "", keeper, returned, given
    public var word: String { switch self { case .none: "Not decided"; case .keeper: "Keeper"; case .returned: "Returned"; case .given: "Given away" } }
}

/// One thing in an order.
public struct Item: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name = ""
    public var qty = ""
    /// The picture: a web address or an "data:image/jpeg;base64,…" picture held in the file (as PackTrack did).
    public var img = ""
    public var due = ""
    public var got = false
    public var gotAt = ""
    /// "" (ordered, or collected when ticked), "shipped" or "collect".
    public var phase = ""
    public var ret: ReturnInfo?
    // New in Order Journey: the evaluation, the warranty and the papers.
    /// 0 = not rated, 1…5 stars.
    public var stars = 0
    public var verdict: Verdict = .none
    public var evalNote = ""
    public var evalAt = ""
    /// "Used it?" after 30 days: "" not asked yet, "yes", "no".
    public var used = ""
    /// nil = not said; true/false = would / would not buy again.
    public var again: Bool?
    /// Your own photo of the thing as it came (proof of damage): a file id.
    public var photoFile = ""
    public var warrantyUntil = ""
    public var serial = ""
    /// File ids of the manual and other papers for this one thing.
    public var files: [String] = []
    public var extra: [String: JSONValue] = [:]

    public init(id: String = newID("i"), name: String = "", qty: String = "", img: String = "") {
        self.id = id; self.name = name; self.qty = qty; self.img = img
    }

    enum K: String, CodingKey, CaseIterable {
        case id, name, qty, img, due, got, gotAt, phase, ret, stars, verdict, evalNote, evalAt, used, again, photoFile,
             warrantyUntil, serial, files
    }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        let given = c.text(.id)
        id = given.isEmpty ? newID("i") : given
        name = c.text(.name); qty = c.text(.qty); img = c.text(.img); due = c.text(.due)
        got = c.flag(.got); gotAt = c.text(.gotAt)
        phase = Phase.from(stored: c.text(.phase)).stored
        ret = ReturnInfo.read(c)
        stars = min(5, max(0, (try? c.decodeIfPresent(Int.self, forKey: .stars)) ?? 0))
        verdict = Verdict(rawValue: c.text(.verdict)) ?? .none
        evalNote = c.text(.evalNote); evalAt = c.text(.evalAt); used = c.text(.used)
        again = try? c.decodeIfPresent(Bool.self, forKey: .again)
        photoFile = c.text(.photoFile); warrantyUntil = c.text(.warrantyUntil); serial = c.text(.serial)
        files = (try? c.decodeIfPresent([String].self, forKey: .files)) ?? []
        extra = unknownFields(d, known: Set(K.allCases.map(\.rawValue)))
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        for (k, v) in [(K.id, id), (.name, name), (.qty, qty), (.img, img), (.due, due), (.gotAt, gotAt), (.phase, phase)] {
            try c.encode(v, forKey: k)
        }
        try c.encode(got, forKey: .got)
        if let ret { try c.encode(ret, forKey: .ret) } else { try c.encodeNil(forKey: .ret) }
        if stars > 0 { try c.encode(stars, forKey: .stars) }
        if verdict != .none { try c.encode(verdict.rawValue, forKey: .verdict) }
        for (k, v) in [(K.evalNote, evalNote), (.evalAt, evalAt), (.used, used), (.photoFile, photoFile),
                       (.warrantyUntil, warrantyUntil), (.serial, serial)] where !v.isEmpty { try c.encode(v, forKey: k) }
        if let again { try c.encode(again, forKey: .again) }
        if !files.isEmpty { try c.encode(files, forKey: .files) }
        try writeUnknown(extra, e)
    }

    public var itemPhase: Phase { got ? .arrived : Phase.from(stored: phase) }
    /// In, or refunded: nothing more to wait for.
    public var settled: Bool { got || ret?.phase == .done }
    public var isReturning: Bool { ret.map { $0.phase != .done } ?? false }
    /// "×4" when there is more than one.
    public var qtyText: String { (qty.isEmpty || qty == "1") ? "" : "×" + qty }
}

/// A follow-up ("Chase the shop", "Register the warranty").
public struct Todo: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var text = ""
    public var due = ""
    public var done = false
    public var doneAt = ""
    public var extra: [String: JSONValue] = [:]
    public init(id: String = newID("t"), text: String, due: String = "") { self.id = id; self.text = text; self.due = due }
    enum K: String, CodingKey, CaseIterable { case id, text, due, done, doneAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        let given = c.text(.id)
        id = given.isEmpty ? newID("t") : given
        text = c.text(.text); due = c.text(.due); done = c.flag(.done); doneAt = c.text(.doneAt)
        extra = unknownFields(d, known: Set(K.allCases.map(\.rawValue)))
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        try c.encode(id, forKey: .id); try c.encode(text, forKey: .text); try c.encode(due, forKey: .due)
        try c.encode(done, forKey: .done); try c.encode(doneAt, forKey: .doneAt)
        try writeUnknown(extra, e)
    }
}

/// A paper kept with an order or a thing: invoice, receipt, return label, manual, photo. The bytes are a file of its
/// own in the app's iCloud folder "Files"; the record holds what it is.
public struct Attachment: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, CaseIterable, Codable, Sendable {
        case invoice, receipt, label, manual, photo, other
        public var word: String {
            switch self { case .invoice: "Invoice"; case .receipt: "Receipt"; case .label: "Return label"; case .manual: "Manual"; case .photo: "Photo"; case .other: "Paper" }
        }
    }
    public var id: String
    public var kind: Kind
    public var name: String
    /// The file's name inside "Files".
    public var file: String
    public var addedAt: String
    public init(id: String = newID("f"), kind: Kind, name: String, file: String, addedAt: String = Day.today) {
        self.id = id; self.kind = kind; self.name = name; self.file = file; self.addedAt = addedAt
    }
}

/// One order: PackTrack's 21 fields plus the new ones.
public struct Order: Record, Sendable {
    public static let kindName = "Order"
    public var id: String
    public var meta = Meta()
    /// PackTrack's own creation moment, as it wrote it ("2026-09-01T09:12:44.001Z"). Sorting uses it.
    public var createdAt = ""
    public var shop = ""
    public var orderNo = ""
    public var ordered = ""
    public var due = ""
    public var dueTo = ""
    public var carrier = ""
    public var tracking = ""
    public var trackUrl = ""
    public var total = ""
    public var note = ""
    public var pickup = ""
    public var mailUrl = ""
    public var estimated = false
    public var phase = ""
    public var phaseAt = ""
    /// Collected tick for an order without items.
    public var got = false
    /// One of the eight shop colours, or "" = chosen by itself from the shop name.
    public var colour = ""
    public var items: [Item] = []
    public var todos: [Todo] = []
    // New in Order Journey
    public var pickupCode = ""
    /// Last day to collect it at the pickup place.
    public var collectBy = ""
    /// "Not received" / "Wrong place" claim, with a note.
    public var claim = ""
    public var claimNote = ""
    public var files: [Attachment] = []
    public var extra: [String: JSONValue] = [:]

    public init(id: String = newID("o"), shop: String = "") {
        self.id = id; self.shop = shop
        createdAt = Moment.text(.stamp)
    }

    enum K: String, CodingKey, CaseIterable {
        case id, meta, createdAt, shop, orderNo, ordered, due, dueTo, carrier, tracking, trackUrl, total, note, pickup, mailUrl,
             estimated, phase, phaseAt, got, colour, items, todos, pickupCode, collectBy, claim, claimNote, files
    }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        id = c.text(.id)
        if id.isEmpty { throw DecodingError.dataCorrupted(.init(codingPath: d.codingPath, debugDescription: "order without id")) }
        createdAt = c.text(.createdAt)
        if let m = try? c.decodeIfPresent(Meta.self, forKey: .meta) { meta = m } else {
            // A PackTrack order: its creation moment is the record's first stamp.
            let born = (try? Date(createdAt, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
                ?? (try? Date(createdAt, strategy: Date.ISO8601FormatStyle())) ?? Date(timeIntervalSince1970: 0)
            meta = Meta(now: born.toMillisecond)
        }
        if createdAt.isEmpty { createdAt = Moment.text(meta.createdAt) }
        shop = c.text(.shop); orderNo = c.text(.orderNo); ordered = c.text(.ordered); due = c.text(.due); dueTo = c.text(.dueTo)
        carrier = c.text(.carrier); tracking = c.text(.tracking); trackUrl = c.text(.trackUrl); total = c.text(.total)
        note = c.text(.note); pickup = c.text(.pickup); mailUrl = c.text(.mailUrl); estimated = c.flag(.estimated)
        phase = Phase.from(stored: c.text(.phase)).stored
        phaseAt = c.text(.phaseAt); got = c.flag(.got)
        colour = ShopColour(rawValue: c.text(.colour)) == nil ? "" : c.text(.colour)
        // Lossless: an item or follow-up that cannot be read is kept as it was in `extra`, never dropped.
        var items: [Item] = [], badItems: [JSONValue] = []
        if let list = try? c.decodeIfPresent([JSONValue].self, forKey: .items) {
            for raw in list where raw != .null { if let i = raw.decoded(Item.self) { items.append(i) } else { badItems.append(raw) } }
        }
        var todos: [Todo] = [], badTodos: [JSONValue] = []
        if let list = try? c.decodeIfPresent([JSONValue].self, forKey: .todos) {
            for raw in list where raw != .null { if let t = raw.decoded(Todo.self) { todos.append(t) } else { badTodos.append(raw) } }
        }
        self.items = items; self.todos = todos
        pickupCode = c.text(.pickupCode); collectBy = c.text(.collectBy); claim = c.text(.claim); claimNote = c.text(.claimNote)
        files = (try? c.decodeIfPresent([Attachment].self, forKey: .files)) ?? []
        extra = unknownFields(d, known: Set(K.allCases.map(\.rawValue)))
        if !badItems.isEmpty { extra["unreadableItems"] = .array(badItems) }
        if !badTodos.isEmpty { extra["unreadableTodos"] = .array(badTodos) }
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        try c.encode(id, forKey: .id)
        try c.encode(meta, forKey: .meta)
        for (k, v) in [(K.createdAt, createdAt), (.shop, shop), (.orderNo, orderNo), (.ordered, ordered), (.due, due),
                       (.dueTo, dueTo), (.carrier, carrier), (.tracking, tracking), (.trackUrl, trackUrl), (.total, total),
                       (.note, note), (.pickup, pickup), (.mailUrl, mailUrl), (.phase, phase), (.phaseAt, phaseAt),
                       (.colour, colour)] { try c.encode(v, forKey: k) }
        try c.encode(estimated, forKey: .estimated)
        try c.encode(got, forKey: .got)
        try c.encode(items, forKey: .items)
        try c.encode(todos, forKey: .todos)
        for (k, v) in [(K.pickupCode, pickupCode), (.collectBy, collectBy), (.claim, claim), (.claimNote, claimNote)] where !v.isEmpty {
            try c.encode(v, forKey: k)
        }
        if !files.isEmpty { try c.encode(files, forKey: .files) }
        try writeUnknown(extra, e)
    }
}

/// The eight shop colours, in PackTrack's order — the order matters: the automatic colour is picked by position.
public enum ShopColour: String, CaseIterable, Sendable {
    case coral, sun, mint, sky, lilac, rose, teal, kraft
    /// Full colour, light wash.
    public var hex: (dot: String, tint: String) {
        switch self {
        case .coral: ("E0492C", "FBC9BC"); case .sun: ("D38F06", "FCE09A"); case .mint: ("1F9A6E", "BFEAD5")
        case .sky: ("2F7FD0", "C3DBF8"); case .lilac: ("7D55D0", "D9CCF8"); case .rose: ("D33F83", "F9C6DB")
        // "teal" is kept as a NAME so PackTrack orders keep their colour, but it is drawn as a deep plum-blue (no teal).
        case .teal: ("3D4FA8", "C9CFF0"); case .kraft: ("B8652A", "F3D7BB")
        }
    }
    public var word: String { self == .teal ? "Ink" : rawValue.capitalized }
}

/// The whole file.
public struct JourneyData: Codable, Equatable {
    /// 2 from 0.2 on (shops, pickup places, away days): a 0.1 device holds its writes until it is updated.
    public static let currentFormat = 2
    public var format: Int
    public var orders: [Order] = []
    /// Orders this version could not read, kept exactly as they were.
    public var unreadableOrders: [JSONValue] = []
    /// When the PackTrack history was brought in, and how many (proof shown in Settings).
    public var imports: [ImportRecord] = []
    /// New in 0.2: what is kept about shops, pickup places and away days (see Round02.swift).
    public var shops: [ShopInfo] = []
    public var places: [PickupPlace] = []
    public var away: [AwayDays] = []

    public init() { format = JourneyData.currentFormat }
    enum CodingKeys: String, CodingKey { case format, orders, unreadableOrders, imports, shops, places, away }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        format = try c.get(.format, 1)
        let o: (items: [Order], unreadable: [JSONValue]) = try c.lossy(.orders)
        orders = o.items
        unreadableOrders = o.unreadable + ((try? c.decodeIfPresent([JSONValue].self, forKey: .unreadableOrders)) ?? [])
        imports = (try? c.decodeIfPresent([ImportRecord].self, forKey: .imports)) ?? []
        shops = (try? c.lossy(.shops))?.items ?? []
        places = (try? c.lossy(.places))?.items ?? []
        away = (try? c.lossy(.away))?.items ?? []
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(max(format, JourneyData.currentFormat), forKey: .format)
        try c.encode(orders, forKey: .orders)
        if !unreadableOrders.isEmpty { try c.encode(unreadableOrders, forKey: .unreadableOrders) }
        if !imports.isEmpty { try c.encode(imports, forKey: .imports) }
        if !shops.isEmpty { try c.encode(shops, forKey: .shops) }
        if !places.isEmpty { try c.encode(places, forKey: .places) }
        if !away.isEmpty { try c.encode(away, forKey: .away) }
    }
    public var isFromNewerVersion: Bool { format > JourneyData.currentFormat }
    /// The orders that are not removed.
    public var live: [Order] { orders.filter { !$0.isRemoved } }

    public static func merged(_ a: JourneyData, _ b: JourneyData) -> JourneyData {
        var out = a
        out.format = max(a.format, b.format)
        out.orders = mergeRecords(a.orders, b.orders)
        var bad = a.unreadableOrders
        for v in b.unreadableOrders where !bad.contains(v) { bad.append(v) }
        out.unreadableOrders = bad
        var imp = a.imports
        for r in b.imports where !imp.contains(r) { imp.append(r) }
        out.imports = imp.sorted { $0.at < $1.at }
        out.shops = mergeRecords(a.shops, b.shops)
        out.places = mergeRecords(a.places, b.places)
        out.away = mergeRecords(a.away, b.away)
        return out
    }
}

public struct ImportRecord: Codable, Equatable, Sendable {
    public var at: Date
    public var from: String
    public var exportedAt: String
    public var ordersInFile: Int
    public var added: Int
    public var updated: Int
    public var items: Int
    public var pictures: Int
    public var returns: Int
    public var followUps: Int
}
