import Foundation

// The pure rules behind "nothing is ever lost and a removal never comes back". No disk here: the Store calls
// these and they are tested. Removed orders keep their tombstone for good.

public extension JourneyData {
    struct Counts: Equatable {
        public var orders = 0, items = 0, unreadable = 0
    }
    var counts: Counts { Counts(orders: orders.count, items: orders.reduce(0) { $0 + $1.items.count }, unreadable: unreadableOrders.count) }
    /// A file that holds nothing is never written: it could only ever replace something.
    var holdsNothing: Bool { orders.isEmpty && unreadableOrders.isEmpty && imports.isEmpty }
    var isEmpty: Bool { orders.isEmpty }
}

public enum DataGuard {
    public struct Restored: Equatable {
        public var data: JourneyData
        public var removed: Int
        public var broughtBack: Int
    }

    /// Everything as it was in a safety copy, in a form that HOLDS on every device: each restored order is stamped
    /// "now"; what exists now but not in the copy is removed with a tombstone, never silently.
    public static func restored(copy: JourneyData, current: JourneyData, now: Date = .stamp) -> Restored {
        var out = copy
        var list = copy.orders
        var removed = 0, back = 0
        let inCopy = Set(list.map(\.id))
        for i in list.indices { list[i].meta.modifiedAt = now; if !list[i].isRemoved { back += 1 } }
        for var r in current.orders where !inCopy.contains(r.id) {
            if !r.isRemoved { removed += 1; r.meta.deletedAt = now }
            r.meta.modifiedAt = now
            list.append(r)
        }
        out.orders = list
        // The 0.2 lists come back the same way: the copy's records win, ones only in memory are removed.
        func keepCopy<T: Record>(_ c: [T], _ m: [T]) -> [T] {
            var l = c; let ids = Set(c.map(\.id))
            for i in l.indices { l[i].meta.modifiedAt = now }
            for var x in m where !ids.contains(x.id) { if !x.isRemoved { x.meta.deletedAt = now }; x.meta.modifiedAt = now; l.append(x) }
            return l
        }
        out.shops = keepCopy(copy.shops, current.shops); out.places = keepCopy(copy.places, current.places); out.away = keepCopy(copy.away, current.away)
        let both = JourneyData.merged(current, copy)
        out.unreadableOrders = both.unreadableOrders
        out.imports = both.imports
        out.format = max(copy.format, current.format)
        return Restored(data: out, removed: removed, broughtBack: back)
    }

    /// The proof before a file is written: the bytes decode again and hold as many orders and things as memory.
    public static func bytesHold(_ bytes: Data, _ data: JourneyData) -> Bool {
        guard let back = try? JSONDecoder.app.decode(JourneyData.self, from: bytes) else { return false }
        return back.counts == data.counts
    }
}
