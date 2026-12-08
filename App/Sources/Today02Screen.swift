import SwiftUI
import JourneyCore

/// The Today page (0.2, picks 9, 10): only the parts that have something. A row opens its order.
struct TodayScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme
    @State private var path: [String] = []

    var body: some View {
        let s = TodayPage.sections(store.data, today: Day.today)
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    if s.isEmpty {
                        VStack(spacing: 8) {
                            IconBadge(symbol: "sun.max.fill", colour: Theme.todayPart, size: 56)
                            Text("Nothing for today.").font(.title3.weight(.bold))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 40)
                        .accessibilityElement(children: .combine).accessibilityIdentifier("today-empty")
                    }
                    rows("Arrives today", "shippingbox.fill", Theme.today, s.arrivesToday, "arrives")
                    if !s.collect.isEmpty {
                        PartHeading(text: "Ready to collect", colour: Theme.collect)
                        PickupGroupsView { path.append($0) }
                    }
                    rows("Returns to send soon", "arrow.uturn.backward", Theme.returns, s.returnsSoon, "returns")
                    rows("Follow-ups due", "checklist", Theme.follow, s.followUps, "followups")
                    rows("Pay by soon", "creditcard.fill", Theme.soon, s.payBySoon, "payby")
                    rows("Buy again", "cart.fill", Theme.things, s.buyAgain, "buyagain")
                }
                .padding(.horizontal, Theme.edge).padding(.bottom, 20)
            }
            .background(Theme.page(scheme))
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { ui.showSettings = true } label: { Image(systemName: "gearshape.fill") }
                        .accessibilityLabel("Settings").accessibilityIdentifier("today-settings")
                }
            }
            .navigationDestination(for: String.self) { OrderScreen(orderID: $0) }
        }
        .accessibilityIdentifier("today-screen")
    }

    private func finish(_ key: String, _ id: String) {
        let today = Day.today
        store.change(id) { o in
            if key == "payby" { o.paid = true }
            else { for i in o.items.indices where !o.items[i].buyAgainOn.isEmpty && o.items[i].buyAgainOn <= today { o.items[i].buyAgainOn = "" } }
        }
    }

    @ViewBuilder private func rows(_ title: String, _ symbol: String, _ colour: Color, _ list: [TodayPage.Row], _ key: String) -> some View {
        if !list.isEmpty {
            PartHeading(text: title, colour: colour).padding(.top, 4)
            ForEach(Array(list.enumerated()), id: \.offset) { n, r in
                Button { path.append(r.orderID) } label: {
                    HStack(spacing: 8) {
                        IconBadge(symbol: symbol, colour: colour, size: 30)
                        VStack(alignment: .leading, spacing: 0) {
                            Text((r.shop.isEmpty ? "Order" : r.shop) + " · " + r.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(r.line).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                        Spacer(minLength: 4)
                        if key == "payby" || key == "buyagain" {
                            // Done here: the row leaves Today (paid / bought again).
                            Button(key == "payby" ? "Paid" : "Bought") { finish(key, r.orderID) }
                                .font(.caption.weight(.semibold)).buttonStyle(.borderedProminent).tint(colour).controlSize(.small)
                                .accessibilityIdentifier("today-\(key)-\(n)-done")
                        }
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    }
                    .padding(6).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("today-\(key)-\(n)")
            }
        }
    }
}

/// Parcels ready to collect, grouped by pickup place (pick 10): used on Today and on the Orders list.
struct PickupGroupsView: View {
    var onOpen: (String) -> Void
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ForEach(Array(TodayPage.pickupGroups(store.data.live).enumerated()), id: \.offset) { n, g in
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse").font(.subheadline.weight(.bold))
                    Text(g.line).font(.subheadline.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(.white)
                PlaceHoursLine(place: g.fullPlace, onColour: true)
                ForEach(g.orderIDs, id: \.self) { id in
                    if let o = store.order(id) {
                        Button { onOpen(id) } label: {
                            HStack(spacing: 6) {
                                Text((o.shop.isEmpty ? "Order" : o.shop) + " · " + o.title).lineLimit(1)
                                if let h = o.hereLine { Text("· " + h).lineLimit(1) }
                                Spacer(minLength: 4)
                                if !o.pickupCode.isEmpty { Text(o.pickupCode).font(.caption.weight(.heavy)).monospaced() }
                                Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                            }
                            .font(.caption.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("pickup-group-order-\(id)")
                    }
                }
            }
            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.collect, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .accessibilityElement(children: .contain).accessibilityIdentifier("pickup-group-\(n)")
        }
    }
}

/// "Open now · closes 21:00" / "Closed now · opens 08:00" for a pickup place whose hours are kept (pick 11).
struct PlaceHoursLine: View {
    let place: String
    var onColour = false
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        if let t = PlaceHours.state(store.data.place(place), now: Date()) {
            let open = t.hasPrefix("Open")
            Label(t, systemImage: open ? "clock.fill" : "moon.fill").font(.caption.weight(.semibold))
                .foregroundStyle(onColour ? Color.white : Theme.ink(Theme.collect, scheme))
                .accessibilityIdentifier("place-hours")
        }
    }
}

/// "Arrives while you are away (20 Dec – 5 Jan)" with the one away mark: the airplane in sky blue (pick 12).
struct AwayLine: View {
    let order: Order
    var onColour = false
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        if let t = AwayCheck.line(order, store.data) {
            Label(t, systemImage: "airplane").font(.caption.weight(.bold))
                .foregroundStyle(onColour ? Color.white : Theme.ink(Theme.timeline, scheme))
                .accessibilityIdentifier("away-line")
        }
    }
}
