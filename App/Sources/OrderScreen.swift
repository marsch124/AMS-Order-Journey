import SwiftUI
import MapKit
import PhotosUI
import UniformTypeIdentifiers
import CoreImage.CIFilterBuiltins
import JourneyCore

/// One order: where it is, what is in the box, how you liked it, returns, follow-ups, papers and the details.
struct OrderScreen: View {
    let orderID: String
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var returnFor: ReturnTarget?
    @State private var thing: String?
    @State private var addPaper = false
    @State private var paperKind: Attachment.Kind = .invoice
    @State private var newTodo = ""
    @State private var showCode = false
    @State private var claim = false

    struct ReturnTarget: Identifiable { var id: String { itemID ?? "new" }; var itemID: String? }

    var body: some View {
        if let o = store.order(orderID) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    hero(o)
                    AwayLine(order: o).padding(.horizontal, 4)
                    whereItIs(o)
                    IntakeOrderExtras(orderID: o.id)
                    if o.phaseOf == .collect || !o.pickup.isEmpty || !o.pickupCode.isEmpty { pickup(o) }
                    inTheBox(o)
                    let verdict = Rules.needsVerdict(o)
                    if !verdict.isEmpty { keepOrReturn(o, verdict) }
                    if !Rules.needsUsedCheck(o).isEmpty { usedCheck(o) }
                    Button { returnFor = ReturnTarget(itemID: o.items.first { $0.ret == nil }?.id) } label: {
                        Label(o.anyReturn ? "Send something else back" : "Send something back", systemImage: "arrow.uturn.backward.circle.fill")
                            .font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.returns, scheme))
                            .frame(maxWidth: .infinity).padding(.vertical, 9)
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.returns, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("order-send-back")
                    followUps(o)
                    papers(o)
                    if o.status() == .late || !o.claim.isEmpty { claimCard(o) }
                    LateChaseCard02(orderID: o.id)
                    ShopLink02(shop: o.shop)
                    details(o)
                    Money02OrderCard(orderID: o.id)
                    Button { ui.draft = Draft(order: o, isNew: false) } label: { Label("Edit this order", systemImage: "pencil") }
                        .buttonStyle(MainButtonStyle(colour: o.colourKey.colour)).accessibilityIdentifier("order-edit")
                }
                .padding(Theme.edge)
            }
            .background(Theme.wash(o.tileColour, scheme).background(Theme.page(scheme)))
            .navigationTitle(o.shop.isEmpty ? "Order" : o.shop)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { ui.draft = Draft(order: o, isNew: false) } label: { Image(systemName: "pencil") }
                        .accessibilityLabel("Edit").accessibilityIdentifier("order-edit-top")
                }
            }
            .sheet(item: $returnFor) { t in ReturnSheet(orderID: o.id, itemID: t.itemID) }
            .sheet(item: Binding(get: { thing.map { ThingRef(id: $0) } }, set: { thing = $0?.id })) { t in ThingSheet(orderID: o.id, itemID: t.id) }
            .sheet(isPresented: $showCode) { PickupCodeSheet(code: o.pickupCode, place: o.pickup) }
            .sheet(isPresented: $claim) { ClaimSheet(orderID: o.id) }
            .fileImporter(isPresented: $addPaper, allowedContentTypes: [.pdf, .image, .data]) { r in
                guard case .success(let url) = r else { return }
                let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
                if let d = try? Data(contentsOf: url) {
                    _ = store.attach(d, ext: url.pathExtension, kind: paperKind, name: url.deletingPathExtension().lastPathComponent, to: o.id)
                    ui.say("\(paperKind.word) kept with the order", colour: Theme.things)
                }
            }
            .accessibilityIdentifier("order-screen")
        } else {
            Text("This order is gone.").foregroundStyle(.secondary).onAppear { dismiss() }
        }
    }

    // MARK: Hero

    private func hero(_ o: Order) -> some View {
        let st = o.status()
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Thumb(src: o.firstPicture, colour: o.tileColour, badge: nil, size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(o.title).font(.headline).foregroundStyle(.white).lineLimit(2)
                    Text(statusLine(o)).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.95))
                }
                Spacer(minLength: 0)
                DayCount(order: o, status: st)
            }
            let r = o.dueRange
            if !r.a.isEmpty || !o.carrier.isEmpty {
                HStack(spacing: 10) {
                    if !r.a.isEmpty {
                        Label(o.preorder ? Money02.releaseWords(o) : (r.b.isEmpty ? Words.long(r.a) : Words.long(r.a) + " – " + Words.long(r.b)) + (o.estimated ? " (estimated)" : ""), systemImage: "calendar")
                    }
                    if !o.carrier.isEmpty { Label(o.carrier, systemImage: "truck.box.fill") }
                }
                .font(.footnote.weight(.semibold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
            }
            HStack(spacing: 6) {
                let track = o.trackUrl.isEmpty ? Carriers.url(o.carrier, o.tracking) : o.trackUrl
                if let u = URL(string: track), !track.isEmpty {
                    heroButton("Track this parcel", "location.fill") { openURL(u) }.accessibilityIdentifier("order-track")
                }
                if let u = URL(string: o.mailUrl), !o.mailUrl.isEmpty {
                    heroButton("Open the mail", "envelope.fill") { openURL(u) }.accessibilityIdentifier("order-mail")
                }
            }
        }
        .padding(10)
        .background(o.tileColour, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
    private func heroButton(_ t: String, _ s: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Label(t, systemImage: s).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 7)
                .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain)
    }
    private func statusLine(_ o: Order) -> String {
        let st = o.status()
        var base: String
        switch st {
        case .late: base = "Overdue by " + Words.days(abs(Days.between(Day.today, o.lastDue) ?? 0))
        case .wait: base = Days.between(Day.today, o.effDue.isEmpty ? o.lastDue : o.effDue).map { Words.days($0) + " to go" } ?? "No date given"
        case .done: base = o.items.count > 1 ? "All \(o.items.count) things collected" : "Collected"
        default: base = st.word
        }
        let p = o.phaseOf
        if p == .shipped || p == .collect {
            base = p.word + (o.phaseSplit.map { " (\($0.at) of \($0.n))" } ?? "") + " · " + base
        }
        if st != .done, let here = o.hereLine { base += " · " + here }
        return base
    }

    // MARK: Where it is

    private func whereItIs(_ o: Order) -> some View {
        let now = o.phaseOf
        return card("Where it is", "point.topleft.down.to.point.bottomright.curvepath.fill", Theme.timeline) {
            HStack(spacing: 4) {
                ForEach(Phase.allCases, id: \.self) { p in
                    let colour = Theme.phase(p) ?? o.colourKey.colour
                    Button {
                        let before = o
                        store.change(o.id) { Rules.setPhase(&$0, p) }
                        ui.say(p.word, colour: colour) { store.save(before) }
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: phaseSymbol(p)).font(.system(size: 16, weight: .bold))
                            Text(p.tab).font(.caption2.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(p == now ? .white : Theme.ink(colour, scheme))
                        .frame(maxWidth: .infinity).padding(.vertical, 7)
                        .background(p == now ? colour : (p.rank < now.rank ? Theme.wash(colour, scheme) : Color.clear),
                                    in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(colour.opacity(0.5), lineWidth: p == now ? 0 : 1))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("phase-\(p.rawValue)")
                    .accessibilityAddTraits(p == now ? .isSelected : [])
                }
            }
            Text(now == .arrived ? "All ticked off. Tap a step back to reopen it." : "Sets the whole order · or hold its card on the Orders page.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    private func phaseSymbol(_ p: Phase) -> String {
        switch p { case .ordered: "shippingbox.fill"; case .shipped: "truck.box.fill"; case .collect: "mappin.and.ellipse"; case .arrived: "checkmark.circle.fill" }
    }

    // MARK: Pickup

    private func pickup(_ o: Order) -> some View {
        card("Pickup", "mappin.and.ellipse", Theme.collect) {
            if !o.pickup.isEmpty {
                PickupMap(place: o.pickup)
                HStack(spacing: 6) {
                    Text(o.pickup).font(.subheadline.weight(.semibold)).lineLimit(2)
                    Spacer()
                    Button { Maps.directions(to: o.pickup) } label: { Label("Navigate", systemImage: "arrow.triangle.turn.up.right.diamond.fill") }
                        .buttonStyle(.borderedProminent).tint(Theme.collect).controlSize(.small)
                        .accessibilityIdentifier("pickup-navigate")
                }
            }
            PlaceHoursLine(place: o.pickup)
            if !o.collectBy.isEmpty, let d = Days.between(Day.today, o.collectBy) {
                Label(d < 0 ? "Was to be collected by \(Words.short(o.collectBy))" : "Collect by \(Words.short(o.collectBy)) · \(d == 0 ? "today" : Words.days(d) + " left")",
                      systemImage: "clock.badge.exclamationmark.fill")
                    .font(.subheadline.weight(.bold)).foregroundStyle(d <= 1 ? Theme.late : Theme.ink(Theme.collect, scheme))
            }
            if !o.pickupCode.isEmpty {
                Button { showCode = true } label: {
                    HStack {
                        Image(systemName: "qrcode").font(.title2)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Pickup code").font(.caption.weight(.semibold))
                            Text(o.pickupCode).font(.title3.weight(.heavy)).monospaced()
                        }
                        Spacer()
                        Text("Show big").font(.caption.weight(.bold))
                    }
                    .foregroundStyle(.white).padding(8).background(Theme.collect, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain).accessibilityIdentifier("pickup-code")
            }
        }
    }

    // MARK: In the box

    private func inTheBox(_ o: Order) -> some View {
        card("In the box", "shippingbox.fill", o.colourKey.colour) {
            if o.items.count > 1 { Text("Tap to tick off · hold to move one parcel along · ⓘ for your verdict").font(.caption).foregroundStyle(.secondary) }
            if o.items.isEmpty {
                Button { store.change(o.id) { $0.got.toggle() } } label: {
                    HStack {
                        Image(systemName: o.got ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(o.got ? Theme.done : .secondary)
                        Text("The whole order").font(.subheadline.weight(.semibold))
                        Spacer()
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("item-whole")
            }
            ForEach(o.items) { i in itemRow(o, i) }
        }
    }

    private func itemRow(_ o: Order, _ i: Item) -> some View {
        let retColour = i.ret.map { Theme.returnStep($0.phase) }
        return HStack(spacing: 8) {
            if let r = i.ret {
                Image(systemName: "arrow.uturn.backward.circle.fill").font(.title2).foregroundStyle(Theme.returnStep(r.phase))
            } else {
                Image(systemName: i.got ? "checkmark.circle.fill" : "circle").font(.title2)
                    .foregroundStyle(i.got ? Theme.done : (Theme.phase(i.itemPhase) ?? .secondary))
            }
            Thumb(src: i.img.isEmpty ? nil : i.img, colour: Theme.phase(i.itemPhase) ?? o.colourKey.colour,
                  badge: i.ret == nil && (i.phase == "shipped" || i.phase == "collect") ? (i.phase == "shipped" ? "truck.box.fill" : "mappin.and.ellipse") : nil, size: 42)
            VStack(alignment: .leading, spacing: 1) {
                Text(i.name.isEmpty ? "Thing" : i.name).font(.subheadline.weight(.semibold)).lineLimit(2)
                Text(itemSub(i)).font(.caption).foregroundStyle(retColour.map { Theme.ink($0, scheme) } ?? .secondary).lineLimit(2)
                if i.stars > 0 || i.verdict != .none {
                    HStack(spacing: 4) {
                        if i.stars > 0 { Text(String(repeating: "★", count: i.stars)).font(.caption).foregroundStyle(Theme.star) }
                        if i.verdict != .none { Text(i.verdict.word).font(.caption2.weight(.bold)).foregroundStyle(.white)
                            .padding(.horizontal, 5).padding(.vertical, 1).background(i.verdict == .keeper ? Theme.done : i.verdict == .returned ? Theme.returns : Theme.sent, in: Capsule()) }
                    }
                }
            }
            Spacer(minLength: 0)
            Button { thing = i.id } label: { Image(systemName: "info.circle.fill").font(.title2).foregroundStyle(Theme.things) }
                .buttonStyle(.plain).accessibilityLabel("Verdict, warranty and papers").accessibilityIdentifier("item-info-\(i.id)")
        }
        .padding(6)
        .background(retColour.map { Theme.wash($0, scheme) } ?? Theme.card(scheme), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        .onTapGesture {
            if i.ret != nil { returnFor = ReturnTarget(itemID: i.id); return }
            let before = o
            store.change(o.id) { Rules.toggleGot(&$0, itemID: i.id) }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            ui.say(i.got ? "Tick taken back" : "Ticked off", colour: Theme.done) { store.save(before) }
        }
        .holdToStep(colour: i.ret.map { Theme.returnStep($0.phase.next) } ?? (Theme.phase(i.itemPhase.next) ?? o.colourKey.colour)) {
            let before = o
            if let r = i.ret {
                store.change(o.id) { Rules.stepReturn(&$0, itemID: i.id, to: r.phase.next) }
                ui.say(String(i.name.prefix(22)) + " · " + r.nextWord, colour: Theme.returnStep(r.phase.next)) { store.save(before) }
            } else {
                let next = i.itemPhase.next
                store.change(o.id) { Rules.setItemPhase(&$0, itemID: i.id, next) }
                ui.say(String(i.name.prefix(22)) + " · " + next.word, colour: Theme.phase(next) ?? o.colourKey.colour) { store.save(before) }
            }
        }
        .accessibilityIdentifier("item-\(i.id)")
    }
    private func itemSub(_ i: Item) -> String {
        var parts: [String] = []
        if let r = i.ret {
            parts.append(r.phaseWord)
            if !r.reason.isEmpty { parts.append(r.reason) }
            if r.phase == .todo, !r.by.isEmpty {
                parts.append((Days.between(Day.today, r.by) ?? 0) < 0 ? "was due \(Words.dayMonth(r.by))" : "by \(Words.dayMonth(r.by))")
            }
            if r.phase == .done, !r.amount.isEmpty { parts.append(r.refunded.isEmpty ? r.amount : "\(r.refunded) back") }
            return parts.joined(separator: " · ")
        }
        if !i.qtyText.isEmpty { parts.append(i.qtyText) }
        if !i.got, !i.due.isEmpty { parts.append(Words.short(i.due)) }
        if i.got, !i.gotAt.isEmpty { parts.append("ticked " + Words.dayMonth(i.gotAt)) }
        if !i.got, i.phase == "shipped" || i.phase == "collect" { parts.append(Phase.from(stored: i.phase).word) }
        if !i.warrantyUntil.isEmpty { parts.append("warranty until " + Words.dayMonth(i.warrantyUntil)) }
        parts += [Money02.buyAgainWords(i), Money02.packingWords(i)].filter { !$0.isEmpty }
        return parts.joined(separator: " · ")
    }

    // MARK: Evaluation

    private func keepOrReturn(_ o: Order, _ items: [Item]) -> some View {
        card("Keep or return?", "hand.thumbsup.fill", Theme.things) {
            ForEach(items) { i in
                VStack(alignment: .leading, spacing: 4) {
                    Text(i.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    HStack(spacing: 6) {
                        Button { store.change(o.id) { d in if let k = d.items.firstIndex(where: { $0.id == i.id }) { d.items[k].verdict = .keeper; d.items[k].evalAt = Day.today } }
                            thing = i.id } label: { Label("Keep it", systemImage: "heart.fill") }
                            .buttonStyle(.borderedProminent).tint(Theme.done).accessibilityIdentifier("verdict-keep-\(i.id)")
                        Button { returnFor = ReturnTarget(itemID: i.id) } label: { Label("Send it back", systemImage: "arrow.uturn.backward") }
                            .buttonStyle(.borderedProminent).tint(Theme.returns).accessibilityIdentifier("verdict-return-\(i.id)")
                        Button { thing = i.id } label: { Text("Rate it") }.buttonStyle(.bordered).tint(Theme.things)
                    }.controlSize(.small)
                }
            }
            Text("Asked 3 days after a thing came, while you can still send it back.").font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityIdentifier("order-keep-or-return")
    }

    private func usedCheck(_ o: Order) -> some View {
        card("Used it?", "figure.walk.motion", Theme.things) {
            ForEach(Rules.needsUsedCheck(o)) { i in
                HStack {
                    Text(i.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Spacer()
                    Button("Yes") { setUsed(o, i, "yes") }.buttonStyle(.borderedProminent).tint(Theme.done)
                    Button("Not really") { setUsed(o, i, "no") }.buttonStyle(.bordered).tint(Theme.soon)
                }.controlSize(.small)
            }
            Text("A month after it came: is it earning its place?").font(.caption).foregroundStyle(.secondary)
        }
    }
    private func setUsed(_ o: Order, _ i: Item, _ v: String) {
        store.change(o.id) { d in if let k = d.items.firstIndex(where: { $0.id == i.id }) { d.items[k].used = v } }
    }

    // MARK: Follow-ups

    private func followUps(_ o: Order) -> some View {
        card("Follow-ups", "checklist", Theme.follow) {
            ForEach(o.todos) { t in
                HStack(spacing: 8) {
                    Button { store.change(o.id) { d in if let k = d.todos.firstIndex(where: { $0.id == t.id }) {
                        d.todos[k].done.toggle(); d.todos[k].doneAt = d.todos[k].done ? Day.today : "" } } } label: {
                        Image(systemName: t.done ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(t.done ? Theme.done : Theme.follow)
                    }.buttonStyle(.plain).accessibilityIdentifier("todo-\(t.id)")
                    VStack(alignment: .leading, spacing: 0) {
                        Text(t.text).font(.subheadline).strikethrough(t.done)
                        if !t.due.isEmpty {
                            Text(Rules.todoLate(t) ? "was due \(Words.dayMonth(t.due))" : "by \(Words.dayMonth(t.due))").font(.caption)
                                .foregroundStyle(Rules.todoLate(t) ? Theme.late : .secondary)
                        }
                    }
                    Spacer()
                    Button { store.change(o.id) { $0.todos.removeAll { $0.id == t.id } } } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }
                        .buttonStyle(.plain).accessibilityLabel("Remove the follow-up")
                }
            }
            ForEach(Rules.suggestions(o), id: \.text) { s in
                Button { store.change(o.id) { $0.todos.append(Todo(text: s.text, due: s.due)) } } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.follow)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("**\(s.text)** · \(Words.dayMonth(s.due))").font(.subheadline)
                            Text(s.why).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("suggest-\(Rules.nameKey(s.text))")
            }
            HStack {
                TextField("Add a follow-up", text: $newTodo).font(.subheadline).submitLabel(.done)
                    .onSubmit(addTodo).accessibilityIdentifier("todo-new")
                if !newTodo.isEmpty { Button("Add", action: addTodo).buttonStyle(.borderedProminent).tint(Theme.follow).controlSize(.small) }
            }
        }
    }
    private func addTodo() {
        let t = newTodo.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        store.change(orderID) { $0.todos.append(Todo(text: String(t.prefix(200)))) }
        newTodo = ""
    }

    // MARK: Papers

    private func papers(_ o: Order) -> some View {
        card("Papers", "doc.text.fill", Theme.things) {
            ForEach(o.files) { f in
                HStack(spacing: 8) {
                    IconBadge(symbol: paperSymbol(f.kind), colour: Theme.things, size: 30)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(f.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(f.kind.word + " · " + Words.dayMonth(f.addedAt)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let u = store.fileURL(f.file) { ShareLink(item: u) { Image(systemName: "square.and.arrow.up") } }
                }
                .contextMenu { Button(role: .destructive) { store.change(o.id) { $0.files.removeAll { $0.id == f.id } } } label: { Label("Remove", systemImage: "trash") } }
            }
            Menu {
                ForEach([Attachment.Kind.invoice, .receipt, .label, .manual, .other], id: \.self) { k in
                    Button(k.word) { paperKind = k; addPaper = true }
                }
            } label: {
                Label("Keep a paper with this order", systemImage: "plus.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.things, scheme))
            }
            .accessibilityIdentifier("papers-add")
        }
    }
    private func paperSymbol(_ k: Attachment.Kind) -> String {
        switch k { case .invoice: "doc.text.fill"; case .receipt: "receipt.fill"; case .label: "tag.fill"; case .manual: "book.fill"; case .photo: "photo.fill"; case .other: "paperclip" }
    }

    // MARK: Claim

    private func claimCard(_ o: Order) -> some View {
        card("Not here?", "exclamationmark.bubble.fill", Theme.late) {
            if o.claim.isEmpty {
                Text("Late, or marked delivered but not here? Note it, and write to the shop.").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("**\(o.claim)**" + (o.claimNote.isEmpty ? "" : " · " + o.claimNote)).font(.subheadline)
            }
            Button { claim = true } label: { Label(o.claim.isEmpty ? "Report a problem" : "Change it", systemImage: "square.and.pencil") }
                .buttonStyle(.bordered).tint(Theme.late).controlSize(.small).accessibilityIdentifier("order-claim")
        }
    }

    // MARK: Details

    private func details(_ o: Order) -> some View {
        let rows: [(String, String, String)] = [
            ("Order number", o.orderNo, "number"), ("Ordered on", o.ordered.isEmpty ? "" : Words.long(o.ordered), "cart.fill"),
            ("Total", Money02.totalWords(o), "creditcard.fill"), ("Tracking number", o.tracking, "barcode"), ("Note", o.note, "note.text"),
        ].filter { !$0.1.isEmpty }
        return Group {
            if !rows.isEmpty {
                card("Details", "list.bullet.rectangle.fill", Theme.settings) {
                    ForEach(rows, id: \.0) { r in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: r.2).font(.subheadline).foregroundStyle(Theme.ink(Theme.settings, scheme)).frame(width: 20)
                            Text(r.0).font(.subheadline).foregroundStyle(.secondary)
                            Spacer()
                            Text(r.1).font(.subheadline.weight(.semibold)).multilineTextAlignment(.trailing).textSelection(.enabled)
                        }
                    }
                }
            }
        }
    }

    // MARK: Card frame

    private func card<C: View>(_ title: String, _ symbol: String, _ colour: Color, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                IconBadge(symbol: symbol, colour: colour, size: 30)
                PartHeading(text: title, colour: colour)
            }
            content()
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

struct ThingRef: Identifiable { let id: String }

/// The pickup place on a small map (found by name with Apple Maps).
struct PickupMap: View {
    let place: String
    @State private var item: MKMapItem?
    var body: some View {
        Group {
            if let item {
                Map(initialPosition: .region(MKCoordinateRegion(center: item.location.coordinate, latitudinalMeters: 700, longitudinalMeters: 700))) {
                    Marker(item.name ?? place, coordinate: item.location.coordinate).tint(Theme.collect)
                }
                .frame(height: 120).clipShape(RoundedRectangle(cornerRadius: 10))
                .allowsHitTesting(false)
            }
        }
        .task(id: place) { item = await Maps.find(place) }
    }
}

enum Maps {
    static func find(_ place: String) async -> MKMapItem? {
        let r = MKLocalSearch.Request(); r.naturalLanguageQuery = place
        return try? await MKLocalSearch(request: r).start().mapItems.first
    }
    @MainActor static func directions(to place: String) {
        Task {
            if let item = await find(place) { item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking]) }
            else if let u = URL(string: "https://maps.apple.com/?q=" + (place.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")) { await UIApplication.shared.open(u) }
        }
    }
}

/// The pickup code, big, with a QR code to show at the counter.
struct PickupCodeSheet: View {
    let code: String
    let place: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text(code).font(.system(size: 56, weight: .heavy, design: .monospaced)).minimumScaleFactor(0.5).accessibilityIdentifier("code-big")
                if let img = QR.image(code) {
                    Image(uiImage: img).interpolation(.none).resizable().scaledToFit().frame(width: 220, height: 220)
                        .padding(12).background(.white, in: RoundedRectangle(cornerRadius: 16))
                }
                if !place.isEmpty { Text(place).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                Spacer()
            }
            .padding()
            .navigationTitle("Pickup code").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.keyboardShortcut(.escape, modifiers: []) } }
        }
    }
}

enum QR {
    static func image(_ text: String) -> UIImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// "Not received" or "Left at the wrong place", with a note and a ready mail to the shop.
struct ClaimSheet: View {
    let orderID: String
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var kind = ""
    @State private var note = ""
    static let kinds = ["Not received", "Marked delivered but not here", "Left at the wrong place", "Damaged on arrival"]
    var body: some View {
        NavigationStack {
            Form {
                Section("What happened?") {
                    Picker("What happened?", selection: $kind) {
                        Text("Nothing (no problem)").tag("")
                        ForEach(Self.kinds, id: \.self) { Text($0).tag($0) }
                    }.pickerStyle(.inline).labelsHidden()
                }
                Section("Note") { TextField("When you noticed, who you spoke to …", text: $note, axis: .vertical).lineLimit(2...6) }
                if let o = store.order(orderID), !kind.isEmpty {
                    Section {
                        let body = "Hello,\n\nmy order \(o.orderNo.isEmpty ? "" : o.orderNo + " ")\(o.ordered.isEmpty ? "" : "from " + Words.long(o.ordered) + " ")has a problem: \(kind.lowercased()).\(o.tracking.isEmpty ? "" : "\nTracking number: \(o.tracking)")\n\(note)\n\nPlease let me know how we go on.\n"
                        ShareLink(item: body) { Label("Write to the shop", systemImage: "envelope.fill") }
                    } footer: { Text("Opens a ready text you can send by mail or message.") }
                }
            }
            .navigationTitle("Report a problem").navigationBarTitleDisplayMode(.inline)
            .onAppear { if let o = store.order(orderID) { kind = o.claim; note = o.claimNote } }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.escape, modifiers: []) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { store.change(orderID) { $0.claim = kind; $0.claimNote = note }; dismiss() }.accessibilityIdentifier("claim-save")
                }
            }
        }
    }
}
