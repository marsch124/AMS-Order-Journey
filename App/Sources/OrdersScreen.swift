import SwiftUI
import PhotosUI
import JourneyCore

/// Home: every order as a full-colour card, grouped Late, Today, Almost here, Coming, Collected.
/// Tap a card to open it; hold it to move it one step along (Ordered → On its way → Ready to collect → Collected).
struct OrdersScreen: View {
    enum Filter: String, CaseIterable, Identifiable {
        case open, todo, ret, done, all
        var id: String { rawValue }
        var word: String { switch self { case .open: "Waiting"; case .todo: "Follow-ups"; case .ret: "Returns"; case .done: "Collected"; case .all: "Everything" } }
        var symbol: String { switch self { case .open: "hourglass"; case .todo: "checklist"; case .ret: "arrow.uturn.backward"; case .done: "checkmark"; case .all: "tray.full.fill" } }
    }
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme
    @State private var filter: Filter = .open
    @State private var search = ""
    @State private var path: [String] = []
    @State private var photo: PhotosPickerItem?
    @State private var trackingOnly = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.gap) {
                    chips
                    if store.data.live.isEmpty { empty } else { list }
                }
                .padding(.horizontal, Theme.edge).padding(.bottom, 90)
            }
            .background(Theme.page(scheme))
            .navigationTitle("Orders")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Find a thing, a shop, an order number")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("v\(Guide.appVersion)").font(.caption2).foregroundStyle(.secondary).accessibilityIdentifier("orders-version")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { ui.showSettings = true } label: { Image(systemName: "gearshape.fill") }
                        .accessibilityLabel("Settings").accessibilityIdentifier("orders-settings")
                }
            }
            .safeAreaInset(edge: .bottom) { addBar }
            .navigationDestination(for: String.self) { OrderScreen(orderID: $0) }
            .onChange(of: ui.openOrder) { _, id in if let id { path = [id]; ui.openOrder = nil } }
            .onChange(of: photo) { _, p in
                guard let p else { return }
                Task { if let d = try? await p.loadTransferable(type: Data.self), let img = UIImage(data: d) { await ui.readPhoto(img) }; photo = nil }
            }
            .sheet(isPresented: $trackingOnly) { TrackingOnlySheet() }
        }
    }

    // MARK: Chips

    private var chips: some View {
        let live = store.data.live
        let counts: [Filter: Int] = [
            .open: live.filter { !$0.allIn }.count,
            .todo: live.reduce(0) { $0 + $1.openTodos.count },
            .ret: live.reduce(0) { $0 + $1.openReturns },
            .done: live.filter(\.allIn).count,
            .all: live.count,
        ]
        let anyLate = live.contains { $0.status() == .late }
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Filter.allCases) { f in
                    if f != .ret || (counts[.ret] ?? 0) > 0 || filter == .ret {
                        let on = filter == f
                        let colour = f == .ret ? Theme.returns : f == .todo ? Theme.follow : f == .done ? Theme.done : (f == .open && anyLate ? Theme.late : Theme.orders)
                        Button { filter = f } label: {
                            HStack(spacing: 4) {
                                Image(systemName: f.symbol).font(.caption.weight(.bold))
                                Text(f.word).font(.subheadline.weight(.semibold))
                                if let n = counts[f], n > 0 { Text("\(n)").font(.caption.weight(.bold)).monospacedDigit() }
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .foregroundStyle(on ? .white : Theme.ink(colour, scheme))
                            .background(on ? colour : Theme.wash(colour, scheme), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("chip-\(f.rawValue)")
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: List

    private var pool: [Order] {
        var list = store.data.live
        switch filter {
        case .open: list = list.filter { !$0.allIn }
        case .todo: list = list.filter { !$0.openTodos.isEmpty }
        case .ret: list = list.filter { $0.openReturns > 0 }
        case .done: list = list.filter(\.allIn)
        case .all: break
        }
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty {
            list = store.data.live.filter { o in
                ([o.shop, o.orderNo, o.tracking, o.note, o.carrier, o.pickup] + o.items.flatMap { [$0.name, $0.serial, $0.evalNote] })
                    .contains { $0.lowercased().contains(q) }
            }
        }
        return list
    }

    @ViewBuilder private var list: some View {
        let all = pool
        let searching = !search.trimmingCharacters(in: .whitespaces).isEmpty
        let pre = all.filter { $0.preorder && !$0.allIn }                                        // pick 8: its own quiet group
        let old = searching ? [] : all.filter { !($0.preorder && !$0.allIn) && Money02.isOlderThanYear($0) }   // pick 48
        let oldIDs = Set(old.map(\.id))
        let groups = Rules.groups(all.filter { o in !(o.preorder && !o.allIn) && !oldIDs.contains(o.id) })
        if groups.isEmpty && pre.isEmpty && old.isEmpty {
            Text(emptyWords).font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 20).frame(maxWidth: .infinity)
                .accessibilityIdentifier("orders-empty-filter")
        }
        if filter == .open, search.isEmpty, !TodayPage.pickupGroups(store.data.live).isEmpty {
            PartHeading(text: "To collect", colour: Theme.collect).padding(.top, 6)
            PickupGroupsView { path.append($0) }
        }
        ForEach(groups, id: \.0) { status, orders in
            HStack(spacing: 6) {
                Circle().fill(Theme.status(status)).frame(width: 9, height: 9)
                Text(status.group).font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.status(status), scheme))
                Text("\(orders.count)").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
            .padding(.top, 6).accessibilityAddTraits(.isHeader)
            ForEach(orders) { orderRow($0) }
        }
        if !pre.isEmpty {
            HStack(spacing: 6) {
                Circle().fill(Theme.wait).frame(width: 9, height: 9)
                Text("Pre-orders").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.wait, scheme))
                Text("\(pre.count)").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
            .padding(.top, 6).accessibilityAddTraits(.isHeader).accessibilityIdentifier("orders-preorders")
            ForEach(pre.sorted { ($0.due.isEmpty ? "9" : $0.due) < ($1.due.isEmpty ? "9" : $1.due) }) { orderRow($0) }
        }
        if !old.isEmpty { Money02OlderGroup(orders: old) { orderRow($0) }.padding(.top, 6) }
    }

    private func orderRow(_ o: Order) -> some View {
        OrderCard(order: o)
            .onTapGesture { path.append(o.id) }
            .holdToStep(colour: Theme.phase(o.phaseOf.next) ?? o.colourKey.colour) { step(o) }
            .accessibilityIdentifier("order-\(o.id)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: "Move to \(o.phaseOf.next.word)") { step(o) }
    }

    private var emptyWords: String {
        switch filter {
        case .open: "Nothing is on its way right now."
        case .todo: "No open follow-ups — all clear."
        case .ret: "Nothing is going back."
        case .done: "Nothing collected yet."
        case .all: "No orders yet."
        }
    }

    private var empty: some View {
        VStack(spacing: 10) {
            IconBadge(symbol: "shippingbox.fill", colour: Theme.orders, size: 64)
            Text("Nothing on its way").font(.title3.weight(.bold))
            Text("In a shop's order mail: Select All, Copy. Then tap \"Paste mail\" below.\nOr bring in your PackTrack history in Settings.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button { ui.showSettings = true } label: { Label("Bring in my PackTrack history", systemImage: "square.and.arrow.down.fill") }
                .buttonStyle(MainButtonStyle(colour: Theme.settings)).padding(.top, 4)
                .accessibilityIdentifier("orders-bring-in")
        }
        .frame(maxWidth: .infinity).padding(.vertical, 30)
        .accessibilityElement(children: .contain).accessibilityIdentifier("orders-empty")
    }

    /// The bar at the bottom: the main button reads the copied mail; beside it a photo of a receipt or label, a
    /// tracking number alone, and an order by hand.
    private var addBar: some View {
        HStack(spacing: 6) {
            Button { Task { await ui.readClipboard() } } label: { Label("Paste mail", systemImage: "envelope.open.fill") }
                .buttonStyle(MainButtonStyle(colour: Theme.orders))
                .accessibilityIdentifier("orders-paste")
            PhotosPicker(selection: $photo, matching: .images) {
                SmallAdd(symbol: "camera.fill", word: "Photo", colour: Theme.things)
            }
            .accessibilityIdentifier("orders-photo")
            IntakeFilesButton()
            Button { trackingOnly = true } label: { SmallAdd(symbol: "barcode", word: "Number", colour: Theme.timeline) }
                .accessibilityIdentifier("orders-tracking")
            Button { ui.draft = Draft(order: Order(), isNew: true) } label: { SmallAdd(symbol: "plus", word: "Add", colour: Theme.follow) }
                .accessibilityIdentifier("orders-add")
        }
        .padding(.horizontal, Theme.edge).padding(.vertical, 6)
        .background(.bar)
    }

    private func step(_ o: Order) {
        let before = o
        let next = o.phaseOf.next
        store.change(o.id) { Rules.setPhase(&$0, next) }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        ui.say(next.word, colour: Theme.phase(next) ?? o.colourKey.colour) { store.save(before) }
    }
}

/// A small coloured button with a word under its symbol.
struct SmallAdd: View {
    var symbol: String
    var word: String
    var colour: Color
    var body: some View {
        VStack(spacing: 1) {
            Image(systemName: symbol).font(.system(size: 17, weight: .bold))
            Text(word).font(.caption2.weight(.semibold))
        }
        .foregroundStyle(.white)
        .frame(width: 54, height: 44)
        .background(colour, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// The order card (look 1): washed in the card's colour, picture at the left, the big day count at the right.
struct OrderCard: View {
    let order: Order
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let o = order
        let st = o.status()
        let colour = o.tileColour
        HStack(spacing: 8) {
            Thumb(src: o.firstPicture, colour: colour, badge: badgeSymbol, size: 52)
            VStack(alignment: .leading, spacing: 1) {
                Text(o.shop.isEmpty ? "Order" : o.shop).font(.subheadline.weight(.bold)).foregroundStyle(.white).lineLimit(1)
                Text(o.title).font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.95)).lineLimit(1)
                Text(subLine).font(.caption).foregroundStyle(.white.opacity(0.9)).lineLimit(1)
                if let r = o.leadReturn, let ret = r.ret {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.uturn.backward").font(.caption2.weight(.bold))
                        Text(ret.phaseWord).font(.caption.weight(.bold))
                        Text(returnTail(r)).font(.caption).lineLimit(1)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background((Rules.returnLate(r) ? Theme.late : Color.black.opacity(0.18)), in: Capsule())
                } else if o.phaseOf == .shipped || o.phaseOf == .collect {
                    HStack(spacing: 3) {
                        Text(o.phaseOf.word).font(.caption.weight(.bold))
                        if let s = o.phaseSplit { Text("· \(s.at) of \(s.n)").font(.caption) }
                    }.foregroundStyle(.white)
                }
                AwayLine(order: o, onColour: true)
                if !o.openTodos.isEmpty {
                    Text(o.openTodos.count == 1 ? "1 follow-up" : "\(o.openTodos.count) follow-ups")
                        .font(.caption2.weight(.bold)).foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(Theme.follow, in: Capsule())
                }
            }
            Spacer(minLength: 4)
            DayCount(order: o, status: st)
        }
        .padding(8)
        .background(colour, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .overlay(alignment: .leading) {
            if st == .late { RoundedRectangle(cornerRadius: 2).fill(Theme.late).frame(width: 5).padding(.vertical, 8).padding(.leading, 2) }
        }
        .contentShape(Rectangle())
    }

    private var badgeSymbol: String? {
        switch order.phaseOf { case .shipped: "truck.box.fill"; case .collect: "mappin.and.ellipse"; case .arrived: "checkmark"; case .ordered: nil }
    }
    private var subLine: String {
        let o = order
        var parts: [String] = []
        if o.phaseOf == .collect, !o.pickup.isEmpty { parts.append(o.pickup.components(separatedBy: ",")[0]) }
        let r = o.dueRange
        if o.preorder { parts.append(Money02.releaseWords(o)) }
        else if !r.a.isEmpty { parts.append((o.estimated ? "≈ " : "") + (r.b.isEmpty ? Words.short(r.a) : Words.range(r.a, r.b))) }
        if !o.carrier.isEmpty { parts.append(o.carrier) }
        if o.items.count > 1 { parts.append(o.hereLine ?? "\(o.items.count) things") }
        else if !o.total.isEmpty { parts.append(Money02.totalWords(o)) }
        return parts.isEmpty ? o.status().word : parts.joined(separator: " · ")
    }
    private func returnTail(_ i: Item) -> String {
        guard let r = i.ret, r.phase == .todo, !r.by.isEmpty, let d = Days.between(Day.today, r.by) else { return "" }
        if d < 0 { return "· \(Words.days(-d)) late" }
        if d == 0 { return "· today" }
        return "· by " + Words.dayMonth(r.by)
    }
}

/// The big number at the right of a card: days to go, days late, "Today", or a tick.
struct DayCount: View {
    let order: Order
    let status: Status
    var body: some View {
        VStack(spacing: 0) {
            switch status {
            case .done:
                Image(systemName: "checkmark.circle.fill").font(.system(size: 30, weight: .bold))
            case .late:
                let n = abs(Days.between(Day.today, order.lastDue) ?? 0)
                Text("\(n)").font(.system(size: 28, weight: .heavy)).monospacedDigit()
                Text(n == 1 ? "day late" : "days late").font(.caption2.weight(.bold))
            case .today:
                Text("Today").font(.headline.weight(.heavy))
            default:
                if let n = Days.between(Day.today, order.effDue.isEmpty ? order.lastDue : order.effDue) {
                    Text("\(n)").font(.system(size: 28, weight: .heavy)).monospacedDigit()
                    Text(n == 1 ? "day" : "days").font(.caption2.weight(.bold))
                } else {
                    Text("No date").font(.caption.weight(.bold)).opacity(0.85)
                }
            }
        }
        .foregroundStyle(.white)
        .frame(minWidth: 52)
    }
}

/// A thing's picture in a rounded square, the step's sign at its corner; a box symbol when there is no picture.
struct Thumb: View {
    var src: String?
    var colour: Color
    var badge: String?
    var size: CGFloat = 44

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let s = src, let img = Pictures.image(s) {
                    Image(uiImage: img).resizable().scaledToFill()
                } else if let s = src, s.hasPrefix("http"), let url = URL(string: s) {
                    AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { box }
                } else { box }
            }
            .frame(width: size, height: size)
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            if let badge {
                Image(systemName: badge).font(.system(size: 10, weight: .heavy)).foregroundStyle(.white)
                    .frame(width: 20, height: 20).background(colour, in: Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 1.5)).offset(x: 4, y: 4)
            }
        }
        .accessibilityHidden(true)
    }
    private var box: some View {
        Image(systemName: "shippingbox.fill").font(.system(size: size * 0.45, weight: .semibold)).foregroundStyle(colour)
            .frame(width: size, height: size).background(.white)
    }
}

/// Hold for half a second: the next step's colour sweeps across, then the action runs. Lifting early cancels.
struct HoldToStep: ViewModifier {
    var colour: Color
    var action: () -> Void
    @State private var progress: CGFloat = 0
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .leading) {
                GeometryReader { g in
                    RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                        .fill(colour.opacity(0.85))
                        .frame(width: g.size.width * progress)
                }
                .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .onLongPressGesture(minimumDuration: 0.52, maximumDistance: 10) {
                progress = 0
                action()
            } onPressingChanged: { pressing in
                if pressing { withAnimation(.linear(duration: 0.46)) { progress = 1 } }
                else { withAnimation(.easeOut(duration: 0.15)) { progress = 0 } }
            }
    }
}
extension View {
    func holdToStep(colour: Color, _ action: @escaping () -> Void) -> some View { modifier(HoldToStep(colour: colour, action: action)) }
}

/// "Number": an order from a tracking number alone; the delivery service is guessed from its shape.
struct TrackingOnlySheet: View {
    @EnvironmentObject var ui: UIState
    @Environment(\.dismiss) private var dismiss
    @State private var number = ""
    @State private var shop = ""
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Tracking number", text: $number).textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .accessibilityIdentifier("tracking-number")
                    TextField("Shop or sender (optional)", text: $shop).accessibilityIdentifier("tracking-shop")
                } footer: {
                    let g = Carriers.guess(number)
                    Text(number.isEmpty ? "Paste or type the number from the shipping mail or text message." :
                            (g.isEmpty ? "The delivery service could not be told from the number; you can set it in the next step." : "Looks like \(g)."))
                }
            }
            .navigationTitle("Tracking number").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.escape, modifiers: []) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Next") {
                        var o = Order(shop: shop.trimmingCharacters(in: .whitespaces))
                        o.tracking = number.filter { !$0.isWhitespace }
                        o.carrier = Carriers.guess(o.tracking)
                        o.trackUrl = Carriers.url(o.carrier, o.tracking)
                        o.phase = "shipped"; o.phaseAt = Day.today
                        dismiss()
                        ui.draft = Draft(order: o, isNew: true)
                    }
                    .disabled(number.filter { !$0.isWhitespace }.count < 6)
                    .accessibilityIdentifier("tracking-next")
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Delivery services: tell one from a tracking number's shape, and its tracking page (PackTrack's list).
enum Carriers {
    static let all = ["DHL", "Deutsche Post", "Post", "DPD", "GLS", "Hermes", "UPS", "FedEx", "PostNL", "PostNord", "Bring", "Budbee",
                      "Instabox", "Airmee", "Early Bird", "TNT", "GO!", "Schenker", "trans-o-flex", "Amazon"]
    static func guess(_ raw: String) -> String {
        let n = raw.uppercased().filter { !$0.isWhitespace }
        func m(_ p: String) -> Bool { n.range(of: p, options: .regularExpression) != nil }
        if m("^1Z[0-9A-Z]{16}$") { return "UPS" }
        if m("^00(340|344)[0-9]{15}$") || m("^JJD[0-9]{10,}$") || m("^JVGL[0-9]{10,}$") { return "DHL" }
        if m("^TBA[0-9]{9,}$") { return "Amazon" }
        if m("^[A-Z]{2}[0-9]{9}SE$") || m("^0037[0-9]{14,}$") { return "PostNord" }
        if m("^[A-Z]{2}[0-9]{9}DE$") { return "Deutsche Post" }
        if m("^[A-Z]{2}[0-9]{9}AT$") { return "Post" }
        if m("^3S[A-Z0-9]{11,}$") { return "PostNL" }
        if m("^[0-9]{14}$") { return "DPD" }
        if m("^[0-9]{12}$") || m("^[0-9]{15}$") { return "FedEx" }
        if m("^[0-9]{11}$") { return "GLS" }
        if m("^H[0-9]{19}$") || m("^[0-9]{16}$") { return "Hermes" }
        if m("^[0-9]{20}$") { return "Hermes" }
        return Intake02.carrier(n)
    }
    static func url(_ carrier: String, _ number: String) -> String {
        let n = number.filter { !$0.isWhitespace }.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? number
        switch carrier.lowercased() {
        case "amazon": return "https://www.amazon.de/gp/css/order-history"
        case "dhl": return "https://www.dhl.de/de/privatkunden/pakete-empfangen/verfolgen.html?piececode=\(n)"
        case "deutsche post": return "https://www.deutschepost.de/de/s/sendungsverfolgung.html?piececode=\(n)"
        case "post": return "https://www.post.at/s/sendungsdetails?snr=\(n)"
        case "dpd": return "https://tracking.dpd.de/status/de_DE/parcel/\(n)"
        case "gls": return "https://gls-group.com/AT/de/paketverfolgung?match=\(n)"
        case "hermes": return "https://www.myhermes.de/empfangen/sendungsverfolgung/sendungsinformation/#\(n)"
        case "ups": return "https://www.ups.com/track?tracknum=\(n)"
        case "fedex": return "https://www.fedex.com/fedextrack/?trknbr=\(n)"
        case "postnl": return "https://jouw.postnl.nl/track-and-trace/\(n)"
        case "postnord": return "https://www.postnord.se/vara-verktyg/spara-brev-paket-och-pall?shipmentId=\(n)"
        case "tnt": return "https://www.tnt.com/express/de_de/site/shipping-tools/tracking.html?searchType=con&cons=\(n)"
        default: return ""
        }
    }
}
