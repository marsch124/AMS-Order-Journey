import SwiftUI
import PhotosUI
import JourneyCore

// 0.2 returns lane: Pack today (Returns tab), the "Write to the shop" card (late order), and the extra parts of a
// return: refund or exchange, the shop's address, the photo of the packed parcel, printing the label, "Ask about the refund".

/// "Pack today": returns still to send whose return-by day is within 3 days or past. Tick = Sent back.
struct PackToday02: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let pile = Returns02.packToday(store.data.live)
        if !pile.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "shippingbox.and.arrow.backward.fill", colour: Theme.returns, size: 30)
                    Text("Pack today").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.returns, scheme))
                    Text("\(pile.count)").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    Spacer()
                }
                .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                Text("Tick one when it is in the post: it moves to Sent back (Undo is offered).")
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(pile, id: \.itemID) { p in row(p) }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.wash(Theme.returns, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .accessibilityElement(children: .contain).accessibilityIdentifier("returns-pack")
        }
    }

    @ViewBuilder private func row(_ p: Returns02.Pile) -> some View {
        if let o = store.order(p.orderID), let i = o.items.first(where: { $0.id == p.itemID }) {
            let d = Days.between(Day.today, p.by) ?? 0
            Button { tick(o, i) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "circle").font(.title2).foregroundStyle(Theme.ink(Theme.returns, scheme))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(i.name.isEmpty ? "Thing" : i.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(o.shop.isEmpty ? "Order" : o.shop).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text(d < 0 ? "\(Words.days(-d)) late" : d == 0 ? "Last day today" : "by " + Words.dayMonth(p.by))
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(d < 0 ? Theme.ink(Theme.late, scheme) : Theme.ink(Theme.returns, scheme))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(i.name), \(o.shop). Tick when it is sent back.")
            .accessibilityIdentifier("returns-pack-tick-\(o.id)-\(i.id)")
        }
    }

    private func tick(_ o: Order, _ i: Item) {
        let before = o
        store.change(o.id) { Rules.stepReturn(&$0, itemID: i.id, to: .sent) }
        ui.say(String(i.name.prefix(22)) + " · Sent back", colour: Theme.returnStep(.sent)) { store.save(before) }
    }
}

/// On a late order: a ready-made mail to the shop; afterwards "Shop asked on 8 Dec".
struct LateChaseCard02: View {
    let orderID: String
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var draft: MailDraft02?
    @State private var shopPage = false

    var body: some View {
        if let o = store.order(orderID), o.status() == .late {
            let shop = store.data.shopInfo(o.shop)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    IconBadge(symbol: "exclamationmark.bubble.fill", colour: Theme.late, size: 30)
                    PartHeading(text: "Ask the shop", colour: Theme.late)
                }
                if !o.chasedAt.isEmpty {
                    Text("Shop asked on \(Words.dayMonth(o.chasedAt))").font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("order-chased")
                }
                Text(shop?.email.isEmpty == false
                     ? "A polite mail is ready for \(shop!.email). You read it before it goes."
                     : "A polite mail is ready. No mail address is kept for this shop yet — you can type it in the mail, or keep it on the shop's page.")
                    .font(.caption).foregroundStyle(.secondary)
                HStack {
                    Button { write(o, shop) } label: {
                        Label(o.chasedAt.isEmpty ? "Write to the shop" : "Write again", systemImage: "envelope.fill")
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.late).controlSize(.small).accessibilityIdentifier("order-write-shop")
                    if shop?.email.isEmpty != false, !o.shop.isEmpty {
                        Button { shopPage = true } label: { Label("Keep its mail address", systemImage: "building.2.fill") }
                            .buttonStyle(.bordered).tint(Theme.ink(Theme.late, scheme)).controlSize(.small).accessibilityIdentifier("order-shop-mail")
                    }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .returns02Mail($draft)
            .sheet(isPresented: $shopPage) { ShopSheet02(name: o.shop) }
            .accessibilityIdentifier("order-chase-card")
        }
    }

    private func write(_ o: Order, _ shop: ShopInfo?) {
        let m = Returns02.lateMail(shop: o.shop, orderNo: o.orderNo, ordered: o.ordered, expected: o.lastDue)
        let id = o.id
        draft = MailDraft02(to: shop?.email ?? "", subject: m.subject, body: m.body) {
            store.change(id) { $0.chasedAt = Day.today }
        }
    }
}

/// The first part of a return page: money back, or a replacement.
struct ReturnKind02: View {
    @Binding var r: ReturnInfo
    var body: some View {
        Section {
            Picker("What do you want?", selection: Binding(get: { r.exchange }, set: { r.exchange = $0 })) {
                Text("Refund").tag(false)
                Text("Exchange").tag(true)
            }
            .pickerStyle(.segmented).accessibilityIdentifier("return-kind")
            Text(r.exchange ? "Steps: Sending back → Sent back → Replacement here. No money is counted as owed."
                            : "Steps: Sending back → Sent back → Refunded. The money back counts as owed until then.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// The rest of a return page: where to send it, the label, the photo of the packed parcel, the refund mail.
struct ReturnExtras02: View {
    @Binding var r: ReturnInfo
    let orderID: String
    let itemID: String?
    let isNew: Bool
    @EnvironmentObject var store: Store
    @State private var photo: PhotosPickerItem?
    @State private var camera = false
    @State private var draft: MailDraft02?
    @State private var copied = false

    var body: some View {
        let o = store.order(orderID)
        let shop = o.flatMap { store.data.shopInfo($0.shop) }
        Group {
            if let a = shop?.returnAddress, !a.isEmpty {
                Section("Send it to") {
                    Text(a).font(.subheadline).textSelection(.enabled).accessibilityIdentifier("return-address")
                    HStack {
                        Button { returns02Copy(a); copied = true } label: {
                            Label(copied ? "Copied" : "Copy the address", systemImage: copied ? "checkmark" : "doc.on.doc.fill")
                        }.accessibilityIdentifier("return-copy-address")
                    }
                    if let rules = shop?.returnRules, !rules.isEmpty {
                        Text(rules).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Section("Label and proof") {
                if let u = labelURL {
                    Button { printLabel(u) } label: { Label("Print label", systemImage: "printer.fill") }
                        .accessibilityIdentifier("return-print-label")
                }
                HStack(spacing: 10) {
                    if !r.packedPhoto.isEmpty { KeptPhoto02(file: r.packedPhoto, identifier: "return-packed-photo") }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Photo of the packed parcel").font(.subheadline.weight(.semibold))
                        Text("Proof if the shop says the box was empty. Tap the small photo to see it big.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if CameraPicker02.available {
                    Button { camera = true } label: { Label(r.packedPhoto.isEmpty ? "Take a photo" : "Take another photo", systemImage: "camera.fill") }
                        .accessibilityIdentifier("return-packed-camera")
                }
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Choose from the library", systemImage: "photo.on.rectangle.angled")
                }.accessibilityIdentifier("return-packed-library")
            }
            if !isNew, let line = Returns02.noRefundLine(r) {
                Section("No refund yet") {
                    Text(line).font(.subheadline.weight(.bold)).foregroundStyle(Theme.returns).accessibilityIdentifier("return-no-refund")
                    if !r.chasedAt.isEmpty { Text("Shop asked on \(Words.dayMonth(r.chasedAt))").font(.subheadline) }
                    Button { ask(o, shop) } label: { Label("Ask about the refund", systemImage: "envelope.fill") }
                        .buttonStyle(.borderedProminent).tint(Theme.returns).accessibilityIdentifier("return-ask-refund")
                }
            }
        }
        .returns02Mail($draft)
        .sheet(isPresented: $camera) { CameraPicker02 { d in if let f = store.keepFile(d, ext: "jpg") { r.packedPhoto = f } }.ignoresSafeArea() }
        .onChange(of: photo) { _, p in
            Task { if let p, let d = try? await p.loadTransferable(type: Data.self), let f = store.keepFile(d, ext: "jpg") { r.packedPhoto = f } }
        }
    }

    private var labelURL: URL? {
        if let u = store.fileURL(r.labelFile) { return u }
        let l = r.url.trimmingCharacters(in: .whitespaces)
        return l.isEmpty ? nil : URL(string: l)
    }
    private func printLabel(_ u: URL) {
        let title = "Return label"
        if u.isFileURL { Print02.file(u, title: title) } else { Print02.link(u, title: title) }
    }
    private func ask(_ o: Order?, _ shop: ShopInfo?) {
        let m = Returns02.refundMail(shop: o?.shop ?? "", returnNo: r.no, sentAt: r.sentAt, tracking: r.tracking, amount: r.amount)
        let oid = orderID, iid = itemID
        draft = MailDraft02(to: shop?.email ?? "", subject: m.subject, body: m.body) {
            r.chasedAt = Day.today
            store.change(oid) { d in
                if let k = d.items.firstIndex(where: { $0.id == iid }) { d.items[k].ret?.chasedAt = Day.today }
            }
        }
    }
}
