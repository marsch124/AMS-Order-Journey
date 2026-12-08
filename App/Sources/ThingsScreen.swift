import SwiftUI
import UniformTypeIdentifiers
import CoreTransferable
import JourneyCore

/// My things: everything that came, with stars, verdict and warranty; also what was spent and how the shops did.
struct ThingsScreen: View {
    enum Scope: String, CaseIterable, Identifiable {
        case things, money, shops
        var id: String { rawValue }
        var word: String { switch self { case .things: "Things"; case .money: "Money"; case .shops: "Shops" } }
    }
    enum Filter: String, CaseIterable, Identifiable {
        case all, keepers, decide, warranty
        var id: String { rawValue }
        var word: String { switch self { case .all: "All"; case .keepers: "Keepers"; case .decide: "To decide"; case .warranty: "Warranty" } }
    }

    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var scope: Scope = .things
    @State private var filter: Filter = .all
    @State private var search = ""
    @State private var path: [String] = []

    private struct Entry: Identifiable {
        let order: Order
        let item: Item
        let toDecide: Bool
        var id: String { order.id + "/" + item.id }
    }

    private func entries() -> [Entry] {
        let today = Day.today
        var out: [Entry] = []
        for o in store.data.live {
            let need = Set(Rules.needsVerdict(o, today: today).map(\.id))
            for i in o.items where i.got { out.append(Entry(order: o, item: i, toDecide: need.contains(i.id))) }
        }
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty {
            out = out.filter { e in
                [e.item.name, e.order.shop, e.item.serial, e.item.evalNote, e.order.orderNo].contains { $0.lowercased().contains(q) }
            }
        }
        switch filter {
        case .all: break
        case .keepers: out = out.filter { $0.item.verdict == .keeper }
        case .decide: out = out.filter(\.toDecide)
        case .warranty: out = out.filter { !$0.item.warrantyUntil.isEmpty }
        }
        if filter == .warranty { return out.sorted { $0.item.warrantyUntil < $1.item.warrantyUntil } }
        return out.sorted { $0.item.gotAt > $1.item.gotAt }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.gap) {
                    Picker("Show", selection: $scope) { ForEach(Scope.allCases) { Text($0.word).tag($0) } }
                        .pickerStyle(.segmented).accessibilityIdentifier("things-scope")
                    switch scope {
                    case .things: thingsList
                    case .money: moneyView
                    case .shops: shopsView
                    }
                }
                .padding(.horizontal, Theme.edge).padding(.bottom, 20)
            }
            .background(Theme.page(scheme))
            .navigationTitle("My things")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Find a thing, a shop, a serial number")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: ThingsCSV(data: store.data), preview: SharePreview("AMS Order Journey things.csv")) {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("things-export")
                }
            }
            .navigationDestination(for: String.self) { OrderScreen(orderID: $0) }
        }
    }

    // MARK: Things

    @ViewBuilder private var thingsList: some View {
        Picker("Filter", selection: $filter) { ForEach(Filter.allCases) { Text($0.word).tag($0) } }
            .pickerStyle(.segmented).accessibilityIdentifier("things-filter")
        let list = entries()
        if list.isEmpty {
            VStack(spacing: 10) {
                IconBadge(symbol: "square.grid.2x2.fill", colour: Theme.things, size: 64)
                Text(emptyWords).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 30)
            .accessibilityIdentifier("things-empty")
        }
        ForEach(list) { e in row(e) }
    }

    private var emptyWords: String {
        if !search.isEmpty { return "Nothing found." }
        switch filter {
        case .all: return "No thing has come yet."
        case .keepers: return "No keepers yet."
        case .decide: return "Nothing waits for your decision."
        case .warranty: return "No warranty has been written down."
        }
    }

    private func row(_ e: Entry) -> some View {
        let i = e.item
        let wd = Days.between(Day.today, i.warrantyUntil)
        let soon = wd.map { $0 >= 0 && $0 <= 30 } ?? false
        return HStack(spacing: 8) {
            Thumb(src: i.img.isEmpty ? nil : i.img, colour: Theme.things, badge: nil, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(i.name.isEmpty ? "Thing" : i.name).font(.subheadline.weight(.bold)).lineLimit(2)
                Text([e.order.shop.isEmpty ? "Order" : e.order.shop, i.gotAt.isEmpty ? "" : Words.dayMonth(i.gotAt)]
                    .filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                HStack(spacing: 4) {
                    if i.stars > 0 {
                        Text(String(repeating: "★", count: i.stars)).font(.footnote).foregroundStyle(Theme.star)
                    }
                    verdictChip(e)
                    if !i.warrantyUntil.isEmpty, Day.date(i.warrantyUntil) != nil {
                        let over = (wd ?? 0) < 0
                        Text((over ? "ended " : "until ") + thingsDay(i.warrantyUntil))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(soon ? Color.white : over ? Color.secondary : Theme.ink(Theme.follow, scheme))
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(soon ? Theme.follow : Color.clear, in: Capsule())
                            .overlay(Capsule().stroke(over ? Color.secondary.opacity(0.5) : Theme.follow, lineWidth: soon ? 0 : 1))
                    }
                }
                .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(soon ? Theme.wash(Theme.follow, scheme) : Theme.wash(Theme.things, scheme),
                    in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { path.append(e.order.id) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("thing-\(e.order.id)-\(i.id)")
    }

    @ViewBuilder private func verdictChip(_ e: Entry) -> some View {
        let v = e.item.verdict
        if v != .none || e.toDecide {
            let word = v == .none ? "To decide" : v.word
            let colour: Color = v == .none ? Theme.follow : v == .keeper ? Theme.done : v == .returned ? Theme.returns : Theme.sent
            Text(word).font(.caption2.weight(.bold)).foregroundStyle(.white)
                .padding(.horizontal, 6).padding(.vertical, 1).background(colour, in: Capsule())
        }
    }

    // MARK: Money

    @ViewBuilder private var moneyView: some View {
        let live = store.data.live
        let months = Rules.spendByMonth(live)
        let shops = Rules.spendByShop(live)
        if months.isEmpty {
            Text("No order has a total yet.").font(.subheadline).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).padding(.vertical, 30).accessibilityIdentifier("money-empty")
        } else {
            heading("Spent per month", symbol: "calendar", colour: Theme.money)
            bars(months.map { ($0.key, $0) }, labelOf: { thingsMonth($0) }, id: "month")
            heading("Spent per shop", symbol: "storefront.fill", colour: Theme.money)
            bars(shops.map { ($0.key, $0) }, labelOf: { $0 }, id: "shop")
        }
    }

    private func bars(_ list: [(String, Rules.Spend)], labelOf: @escaping (String) -> String, id: String) -> some View {
        var top: [String: Double] = [:]
        for (_, s) in list { top[s.currency] = max(top[s.currency] ?? 0, s.sum) }
        return VStack(spacing: 3) {
            ForEach(Array(list.enumerated()), id: \.offset) { _, pair in
                let s = pair.1
                let frac = (top[s.currency] ?? 0) > 0 ? s.sum / (top[s.currency] ?? 1) : 0
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(labelOf(pair.0)).font(.footnote.weight(.semibold)).lineLimit(1)
                        Text(s.orders == 1 ? "1 order" : "\(s.orders) orders").font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(width: 104, alignment: .leading)
                    GeometryReader { g in
                        Capsule().fill(Theme.money).frame(width: max(8, g.size.width * frac), height: 12)
                            .frame(maxHeight: .infinity, alignment: .center)
                    }
                    .frame(height: 16)
                    Text(thingsMoney(s.sum, s.currency)).font(.footnote.weight(.bold)).monospacedDigit()
                        .frame(minWidth: 70, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("bar-\(id)-\(pair.0)-\(s.currency)")
            }
        }
        .padding(8)
        .background(Theme.wash(Theme.money, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    // MARK: Shops

    @ViewBuilder private var shopsView: some View {
        let list = Rules.scorecard(store.data.live)
        if list.isEmpty {
            Text("No shop yet.").font(.subheadline).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).padding(.vertical, 30).accessibilityIdentifier("shops-empty")
        } else {
            heading("How the shops did", symbol: "storefront.fill", colour: Theme.things)
            ForEach(list, id: \.shop) { s in
                HStack(spacing: 8) {
                    IconBadge(symbol: "storefront.fill", colour: Theme.things, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.shop).font(.subheadline.weight(.bold)).lineLimit(1)
                        HStack(spacing: 8) {
                            stat("\(s.orders)", s.orders == 1 ? "order" : "orders", Color.primary)
                            stat("\(s.onTime)", "on time", Theme.done)
                            stat("\(s.late)", "late", s.late > 0 ? Theme.late : Color.secondary)
                            stat("\(s.returned)", s.returned == 1 ? "returned" : "returned", s.returned > 0 ? Theme.returns : Color.secondary)
                        }
                    }
                    Spacer(minLength: 4)
                    if let st = s.stars {
                        VStack(spacing: 0) {
                            Text(String(format: "%.1f", st)).font(.headline.weight(.heavy)).monospacedDigit()
                            Text("★ average").font(.caption2).foregroundStyle(Theme.star)
                        }
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.wash(Theme.things, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("shop-\(s.shop)")
            }
        }
    }

    private func stat(_ n: String, _ word: String, _ colour: Color) -> some View {
        HStack(spacing: 2) {
            Text(n).font(.footnote.weight(.bold)).monospacedDigit().foregroundStyle(colour == .primary || colour == .secondary ? colour : Theme.ink(colour, scheme))
            Text(word).font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func heading(_ text: String, symbol: String, colour: Color) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 30)
            Text(text).font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(colour, scheme))
            Spacer()
        }
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - The spreadsheet

/// The things as a .csv file, written only when it is shared.
private struct ThingsCSV: Transferable, @unchecked Sendable {
    let data: JourneyData
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { x in
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent("AMS Order Journey things.csv")
            try Transfer.csv(x.data).write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

// MARK: - Words

private func thingsDay(_ day: String) -> String {
    guard let d = Day.date(day) else { return day }
    return d.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "en_GB")))
}
/// "2026-12" → "Dec 2026".
private func thingsMonth(_ key: String) -> String {
    guard let d = Day.date(key + "-01") else { return key }
    return d.formatted(.dateTime.month(.abbreviated).year().locale(Locale(identifier: "en_GB")))
}
private func thingsMoney(_ v: Double, _ currency: String) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.groupingSeparator = "\u{202F}"
    f.usesGroupingSeparator = true
    f.minimumFractionDigits = v.rounded() == v ? 0 : 2
    f.maximumFractionDigits = 2
    let n = f.string(from: NSNumber(value: v)) ?? String(v)
    switch currency {
    case "": return n
    case "kr": return n + " kr"
    default: return currency + n
    }
}
