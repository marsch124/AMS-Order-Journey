import SwiftUI
import JourneyCore

/// Returns: what money is still owed, then every thing going back, by step.
struct ReturnsScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var path: [String] = []

    private struct Entry: Identifiable {
        let order: Order
        let item: Item
        var id: String { order.id + "/" + item.id }
        var ret: ReturnInfo { item.ret ?? ReturnInfo() }
    }

    private var entries: [Entry] {
        store.data.live.flatMap { o in o.items.filter { $0.ret != nil }.map { Entry(order: o, item: $0) } }
    }

    var body: some View {
        let all = entries
        let live = store.data.live
        let owed = Rules.owed(live)
        let short = all.filter { Rules.shortRefund($0.ret) }

        return NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.gap) {
                    if all.isEmpty { empty } else {
                        PackToday02()
                        moneyCard(owed: owed, short: short.count)
                        section("To send", .todo, symbol: "arrow.uturn.backward", colour: Theme.returns, all: all)
                        section("Sent back — waiting for the money or the replacement", .sent, symbol: "paperplane.fill", colour: Theme.sent, all: all)
                        section("Refunded · Replacement here", .done, symbol: "checkmark.circle.fill", colour: Theme.money, all: all)
                    }
                }
                .padding(.horizontal, Theme.edge).padding(.bottom, 20)
            }
            .background(Theme.page(scheme))
            .navigationTitle("Returns")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: String.self) { OrderScreen(orderID: $0) }
        }
    }

    // MARK: Money

    private func moneyCard(owed: [(String, Double)], short: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                IconBadge(symbol: "banknote.fill", colour: Theme.money, size: 40)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Still owed").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.money, scheme))
                    if owed.isEmpty {
                        Text("Nothing").font(.title2.weight(.heavy)).accessibilityIdentifier("returns-owed")
                    } else {
                        Text(owed.map { returnsMoney($0.1, $0.0) }.joined(separator: "  ·  "))
                            .font(.title2.weight(.heavy)).monospacedDigit().accessibilityIdentifier("returns-owed")
                    }
                }
                Spacer()
            }
            if short > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(short == 1 ? "1 refund came back as less than it should have."
                                    : "\(short) refunds came back as less than they should have.")
                        .font(.footnote.weight(.semibold))
                }
                .foregroundStyle(Theme.ink(Theme.late, scheme))
                .accessibilityIdentifier("returns-short")
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.wash(Theme.money, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("returns-money")
    }

    // MARK: Sections

    @ViewBuilder private func section(_ title: String, _ step: ReturnInfo.Step, symbol: String, colour: Color, all: [Entry]) -> some View {
        let list = all.filter { $0.ret.phase == step }.sorted { a, b in
            if step == .todo {
                let la = Rules.returnLate(a.item), lb = Rules.returnLate(b.item)
                if la != lb { return la }
                if a.ret.by.isEmpty != b.ret.by.isEmpty { return !a.ret.by.isEmpty }
                return a.ret.by < b.ret.by
            }
            return (step == .done ? a.ret.doneAt > b.ret.doneAt : a.ret.sentAt > b.ret.sentAt)
        }
        if !list.isEmpty {
            HStack(spacing: 8) {
                IconBadge(symbol: symbol, colour: colour, size: 30)
                Text(title).font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(colour, scheme))
                Text("\(list.count)").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.top, 6)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("returns-section-\(step.rawValue)")
            ForEach(list) { e in row(e, step: step, colour: colour) }
        }
    }

    private func row(_ e: Entry, step: ReturnInfo.Step, colour: Color) -> some View {
        let r = e.ret
        return HStack(spacing: 8) {
            Thumb(src: e.item.img.isEmpty ? nil : e.item.img, colour: colour, badge: nil, size: 44)
            VStack(alignment: .leading, spacing: 1) {
                Text(e.item.name.isEmpty ? "Thing" : e.item.name).font(.subheadline.weight(.bold)).lineLimit(2)
                Text(e.order.shop.isEmpty ? "Order" : e.order.shop).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                if !r.reason.isEmpty { Text(r.reason).font(.caption).foregroundStyle(Theme.ink(colour, scheme)).lineLimit(1) }
            }
            Spacer(minLength: 4)
            trailing(e, step: step)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.wash(colour, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { path.append(e.order.id) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("return-\(e.order.id)-\(e.item.id)")
    }

    @ViewBuilder private func trailing(_ e: Entry, step: ReturnInfo.Step) -> some View {
        let r = e.ret
        VStack(alignment: .trailing, spacing: 1) {
            switch step {
            case .todo:
                if let d = Days.between(Day.today, r.by) {
                    if d < 0 { Text("\(Words.days(-d)) late").font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(Theme.late, scheme)) }
                    else if d == 0 { Text("Last day today").font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(Theme.today, scheme)) }
                    else { Text("\(Words.days(d)) left").font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(Theme.returns, scheme)) }
                    Text("by " + Words.dayMonth(r.by)).font(.caption2).foregroundStyle(.secondary)
                } else {
                    Text("No day set").font(.caption).foregroundStyle(.secondary)
                }
                if !r.amount.isEmpty { Text(r.amount).font(.caption.weight(.semibold)) }
            case .sent:
                if !r.sentAt.isEmpty { Text("Sent " + Words.dayMonth(r.sentAt)).font(.footnote.weight(.semibold)) }
                if let line = Returns02.noRefundLine(r) {
                    Text(line).font(.caption.weight(.bold)).foregroundStyle(Theme.ink(Theme.returns, scheme))
                        .accessibilityIdentifier("returns-no-refund")
                }
                if !r.amount.isEmpty, r.moneyOwed { Text("Owed " + r.amount).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink(Theme.money, scheme)) }
            case .done where r.exchange:
                Text(r.word(of: .done)).font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(Theme.done, scheme))
                if !r.doneAt.isEmpty { Text(Words.dayMonth(r.doneAt)).font(.caption2).foregroundStyle(.secondary) }
            case .done:
                let isShort = Rules.shortRefund(r)
                if !r.refunded.isEmpty {
                    Text(r.refunded).font(.footnote.weight(.bold)).foregroundStyle(isShort ? Theme.ink(Theme.late, scheme) : Theme.ink(Theme.money, scheme))
                } else if !r.amount.isEmpty {
                    Text(r.amount).font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(Theme.money, scheme))
                }
                if isShort { Text("less than owed (\(r.amount))").font(.caption2.weight(.bold)).foregroundStyle(Theme.ink(Theme.late, scheme)) }
                else if r.refunded.isEmpty { Text("amount not checked").font(.caption2).foregroundStyle(.secondary) }
            }
        }
        .multilineTextAlignment(.trailing)
    }

    private var empty: some View {
        VStack(spacing: 10) {
            IconBadge(symbol: "arrow.uturn.backward", colour: Theme.returns, size: 64)
            Text("Nothing is going back.").font(.title3.weight(.bold))
            Text("Open an order and tap \"Send something back\" when a thing has to go.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 30)
        .accessibilityIdentifier("returns-empty")
    }
}

/// 1299 → "1 299 kr", 129.5 → "€129.50".
private func returnsMoney(_ v: Double, _ currency: String) -> String {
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
