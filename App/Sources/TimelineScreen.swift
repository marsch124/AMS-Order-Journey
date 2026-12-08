import SwiftUI
import JourneyCore

/// Timeline: what is late, then day by day from today what comes, what to chase, what to send back, what to collect.
/// Tap a pill to open the order; hold an order pill to move that order one step along.
struct TimelineScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme
    @State private var path: [String] = []

    var body: some View {
        let today = Day.today
        let live = store.data.live
        let open = live.filter { !$0.allIn }
        let overdue = Rules.sorted(open.filter { $0.status(today: today) == .late }, today: today)
        let undated = open.filter { $0.lastDue.isEmpty || Day.date($0.lastDue) == nil }
        let rows = dayList(open, today: today)

        return NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.gap) {
                    if live.isEmpty { empty } else {
                        if !overdue.isEmpty {
                            band("Overdue", symbol: "exclamationmark.circle.fill", colour: Theme.late, count: overdue.count, id: "overdue")
                            ForEach(overdue) { o in card(o) }
                        }
                        band("Day by day", symbol: "calendar", colour: Theme.timeline, count: nil, id: "days")
                        VStack(spacing: 2) {
                            ForEach(rows, id: \.self) { d in TimelineDayRow(day: d, today: today, entries: entries(on: d, open: open),
                                                                            open: { path.append($0) }, step: stepOrder) }
                        }
                        if !undated.isEmpty {
                            band("No date yet", symbol: "questionmark.circle.fill", colour: Theme.wait, count: undated.count, id: "undated")
                            ForEach(undated) { o in card(o) }
                        }
                    }
                }
                .padding(.horizontal, Theme.edge).padding(.bottom, 20)
            }
            .background(Theme.page(scheme))
            .navigationTitle("Timeline")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: String.self) { OrderScreen(orderID: $0) }
        }
    }

    // MARK: Pieces

    private func band(_ title: String, symbol: String, colour: Color, count: Int?, id: String) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 30)
            Text(title).font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(colour, scheme))
            if let count { Text("\(count)").font(.caption.weight(.bold)).foregroundStyle(.secondary) }
            Spacer()
        }
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("timeline-band-\(id)")
    }

    private func card(_ o: Order) -> some View {
        OrderCard(order: o)
            .onTapGesture { path.append(o.id) }
            .holdToStep(colour: Theme.phase(o.phaseOf.next) ?? o.colourKey.colour) { stepOrder(o.id) }
            .accessibilityIdentifier("timeline-order-\(o.id)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: "Move to \(o.phaseOf.next.word)") { stepOrder(o.id) }
    }

    private var empty: some View {
        VStack(spacing: 10) {
            IconBadge(symbol: "calendar", colour: Theme.timeline, size: 64)
            Text("Nothing on the way").font(.title3.weight(.bold))
            Text("When an order has a day, it shows up here.").font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 30)
        .accessibilityIdentifier("timeline-empty")
    }

    // MARK: Which days, what on them

    /// From today to the last day anything is due: at least 7 days, at most 46.
    private func dayList(_ open: [Order], today: String) -> [String] {
        var last = today
        func see(_ d: String) { if !d.isEmpty, Day.date(d) != nil, d > last { last = d } }
        for o in open {
            see(o.lastDue)
            see(o.collectBy)
            o.openTodos.forEach { see($0.due) }
            for i in o.items { if let r = i.ret, r.phase == .todo { see(r.by) } }
        }
        let n = min(46, max(7, (Days.between(today, last) ?? 0) + 1))
        return (0..<n).compactMap { Day.adding(today, days: $0) }
    }

    private func entries(on d: String, open: [Order]) -> [TimelineEntry] {
        var out: [TimelineEntry] = []
        for o in open {
            let shop = o.shop.isEmpty ? "Order" : o.shop
            // The parcel itself.
            if o.hasItemDates {
                let here = o.items.filter { !$0.got && $0.due == d }
                if !here.isEmpty {
                    let what = here.count == 1 ? here[0].name : "\(here.count) things"
                    out.append(TimelineEntry(id: "o-\(o.id)", orderID: o.id, text: what.isEmpty ? shop : "\(shop) · \(what)",
                                             symbol: "shippingbox.fill", colour: o.tileColour, outlined: false, steps: true))
                }
            } else if !o.due.isEmpty {
                let end = o.dueTo.isEmpty ? o.due : o.dueTo
                if o.due <= d && d <= end {
                    out.append(TimelineEntry(id: "o-\(o.id)", orderID: o.id, text: "\(shop) · \(o.title)", symbol: "shippingbox.fill",
                                             colour: o.tileColour, outlined: end != o.due, steps: true))
                }
            }
            for t in o.openTodos where t.due == d {
                out.append(TimelineEntry(id: "t-\(t.id)", orderID: o.id, text: t.text.isEmpty ? "Follow-up" : t.text, symbol: "checklist",
                                         colour: Theme.follow, outlined: false, steps: false))
            }
            for i in o.items {
                if let r = i.ret, r.phase == .todo, r.by == d {
                    out.append(TimelineEntry(id: "r-\(i.id)", orderID: o.id, text: "Send back \(i.name.isEmpty ? shop : i.name)",
                                             symbol: "arrow.uturn.backward", colour: Theme.returns, outlined: false, steps: false))
                }
            }
            if !o.collectBy.isEmpty, o.collectBy == d {
                out.append(TimelineEntry(id: "c-\(o.id)", orderID: o.id, text: "Collect \(shop), last day",
                                         symbol: "mappin.and.ellipse", colour: Theme.collect, outlined: false, steps: false))
            }
        }
        return out
    }

    // MARK: Moving along (as on Orders)

    private func stepOrder(_ id: String) {
        guard let o = store.order(id) else { return }
        let before = o
        let next = o.phaseOf.next
        store.change(o.id) { Rules.setPhase(&$0, next) }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        ui.say(next.word, colour: Theme.phase(next) ?? o.colourKey.colour) { store.save(before) }
    }
}

// MARK: - Pieces of the strip

private struct TimelineEntry: Identifiable {
    let id: String
    let orderID: String
    let text: String
    let symbol: String
    let colour: Color
    let outlined: Bool
    /// An order pill: holding it moves the order one step.
    let steps: Bool
}

private struct TimelineDayRow: View {
    let day: String
    let today: String
    let entries: [TimelineEntry]
    let open: (String) -> Void
    let step: (String) -> Void
    @Environment(\.colorScheme) private var scheme

    private var isToday: Bool { day == today }
    private var weekend: Bool {
        guard let d = Day.date(day) else { return false }
        let w = Calendar.current.component(.weekday, from: d)
        return w == 1 || w == 7
    }
    private var label: String {
        if isToday { return "Today" }
        guard let d = Day.date(day) else { return day }
        return d.formatted(.dateTime.weekday(.abbreviated).day().locale(Locale(identifier: "en_GB")))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Text(label).font(.footnote.weight(isToday ? .heavy : .semibold))
                .foregroundStyle(isToday ? Theme.ink(Theme.timeline, scheme) : weekend ? Color.secondary : Color.primary)
                .frame(width: 58, alignment: .leading)
                .padding(.vertical, 3)
            if entries.isEmpty {
                Text("—").font(.footnote).foregroundStyle(.tertiary).padding(.vertical, 3)
            } else {
                TimelineFlow(spacing: 4) {
                    ForEach(entries) { e in pill(e) }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6).padding(.vertical, 1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isToday ? Theme.wash(Theme.timeline, scheme) : weekend ? Color.gray.opacity(0.12) : Theme.card(scheme).opacity(0.6),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityIdentifier("timeline-day-\(day)")
    }

    @ViewBuilder private func pill(_ e: TimelineEntry) -> some View {
        let p = HStack(spacing: 3) {
            Image(systemName: e.symbol).font(.caption2.weight(.bold))
            Text(e.text).font(.caption.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(e.outlined ? Theme.ink(e.colour, scheme) : Color.white)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(e.outlined ? Color.clear : e.colour, in: Capsule())
        .overlay(Capsule().stroke(e.colour, lineWidth: e.outlined ? 1.6 : 0))
        .contentShape(Capsule())
        .onTapGesture { open(e.orderID) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("timeline-pill-\(e.id)")
        if e.steps {
            p.onLongPressGesture(minimumDuration: 0.52) { step(e.orderID) }
                .accessibilityAction(named: "Move one step along") { step(e.orderID) }
        } else { p }
    }
}

/// Pills one after another, wrapping to the next line.
private struct TimelineFlow: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: width(proposal), subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let r = arrange(width: bounds.width, subviews)
        for (i, f) in r.frames.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(f.size))
        }
    }
    private func width(_ p: ProposedViewSize) -> CGFloat {
        guard let w = p.width, w.isFinite else { return 300 }
        return w
    }
    private func arrange(width: CGFloat, _ subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width { x = 0; y += rowH + spacing; rowH = 0 }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowH = max(rowH, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (CGSize(width: maxX, height: y + rowH), frames)
    }
}
