import SwiftUI
import PhotosUI
import JourneyCore

/// "Here's what I found" (a read mail), "New order" (by hand) or "Edit order". Cancel and Save; Escape is Cancel.
struct EditorScreen: View {
    let draft: Draft
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var o = Order()
    @State private var perItemDates = false
    @State private var saving = false
    @State private var twin: Order?
    @State private var askDelete = false
    @State private var photoFor: String?
    @State private var photo: PhotosPickerItem?
    @State private var more = false

    var body: some View {
        NavigationStack {
            Form {
                if let r = draft.read { foundNote(r) }
                Section {
                    row("Shop", "storefront.fill", o.colourKey.colour) { TextField("Shop", text: $o.shop).accessibilityIdentifier("edit-shop") }
                    colours
                }
                Section("Delivery") {
                    Money02PreorderToggle(o: $o)
                    DayField(title: o.preorder ? "Release day" : o.phase == "collect" ? "Last day to collect" : "Delivery expected", symbol: "calendar", colour: Theme.timeline, day: $o.due)
                    DayField(title: "…or up to", symbol: "calendar.badge.plus", colour: Theme.timeline, day: $o.dueTo)
                    if let lead = draft.read?.lead, o.due.isEmpty {
                        HStack {
                            Text("The mail says \(lead.words): about \(Words.range(lead.from, lead.to)).").font(.caption)
                            Spacer()
                            Button("Use it") { o.due = lead.from; o.dueTo = lead.to == lead.from ? "" : lead.to; o.estimated = true }
                                .buttonStyle(.bordered).controlSize(.small).tint(Theme.timeline).accessibilityIdentifier("edit-use-lead")
                        }
                    }
                    row("Delivery service", "truck.box.fill", Theme.shipped) {
                        TextField("DHL, PostNord …", text: $o.carrier).accessibilityIdentifier("edit-carrier")
                    }
                    row("Tracking number", "barcode", Theme.shipped) {
                        TextField("Tracking number", text: $o.tracking).textInputAutocapitalization(.characters).autocorrectionDisabled()
                            .onChange(of: o.tracking) { _, n in if o.carrier.isEmpty { o.carrier = Carriers.guess(n) } }
                        ScanLabelButton { code in o.tracking = code.filter { !$0.isWhitespace } }
                    }
                    row("Tracking link", "link", Theme.shipped) { TextField("https://…", text: $o.trackUrl).keyboardType(.URL).textInputAutocapitalization(.never) }
                    row("Pickup place", "mappin.and.ellipse", Theme.collect) { TextField("Parcel point, shop, locker", text: $o.pickup) }
                    row("Pickup code", "qrcode", Theme.collect) { TextField("Code or PIN", text: $o.pickupCode).textInputAutocapitalization(.characters) }
                    DayField(title: "Collect by", symbol: "clock.badge.exclamationmark.fill", colour: Theme.collect, day: $o.collectBy)
                    row("Link to the mail", "envelope.fill", Theme.orders) { TextField("message:// or Spark link", text: $o.mailUrl).textInputAutocapitalization(.never) }
                }
                Section("What's in the order") {
                    Toggle("Each thing has its own delivery date", isOn: $perItemDates).font(.subheadline)
                    ForEach($o.items) { $i in
                        HStack(spacing: 8) {
                            Button { photoFor = i.id } label: {
                                Thumb(src: i.img.isEmpty ? nil : i.img, colour: o.colourKey.colour, badge: i.img.isEmpty ? "camera.fill" : nil, size: 44)
                            }.buttonStyle(.plain).accessibilityLabel("Picture")
                            VStack(spacing: 2) {
                                TextField("What is it?", text: $i.name).font(.subheadline)
                                HStack {
                                    TextField("Qty", text: $i.qty).keyboardType(.numberPad).frame(width: 50).font(.subheadline)
                                    if perItemDates { DayField(title: "Arrives", symbol: "calendar", colour: Theme.timeline, day: $i.due) }
                                }
                            }
                        }
                    }
                    .onDelete { o.items.remove(atOffsets: $0) }
                    Button { o.items.append(Item()) } label: { Label("Add a thing", systemImage: "plus.circle.fill") }
                        .accessibilityIdentifier("edit-add-item")
                }
                Section("Follow-ups") {
                    ForEach($o.todos) { $t in
                        VStack(spacing: 2) {
                            TextField("What to do", text: $t.text).font(.subheadline)
                            DayField(title: "By", symbol: "calendar", colour: Theme.follow, day: $t.due)
                        }
                    }
                    .onDelete { o.todos.remove(atOffsets: $0) }
                    Button { o.todos.append(Todo(text: "")) } label: { Label("Add a follow-up", systemImage: "plus.circle.fill") }
                }
                Section("More details") {
                    row("Order number", "number", Theme.settings) { TextField("Order number", text: $o.orderNo).autocorrectionDisabled() }
                    DayField(title: "Ordered on", symbol: "cart.fill", colour: Theme.settings, day: $o.ordered)
                    row("Total", "creditcard.fill", Theme.money) { TextField("e.g. 1 299 kr", text: $o.total) }
                    Money02EditorFields(o: $o)
                    row("Note", "note.text", Theme.settings) { TextField("Note", text: $o.note, axis: .vertical).lineLimit(1...5) }
                }
                if !draft.isNew {
                    Section { Button("Remove this order", role: .destructive) { askDelete = true }.accessibilityIdentifier("edit-remove") }
                }
            }
            .navigationTitle(draft.read != nil ? "Here's what I found" : draft.isNew ? "New order" : "Edit order")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.escape, modifiers: []).accessibilityIdentifier("edit-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    if saving { ProgressView() } else { Button("Save") { Task { await save() } }.accessibilityIdentifier("edit-save") }
                }
            }
            .onAppear {
                o = draft.order
                perItemDates = o.hasItemDates
            }
            .photosPicker(isPresented: Binding(get: { photoFor != nil }, set: { if !$0 { photoFor = nil } }), selection: $photo, matching: .images)
            .onChange(of: photo) { _, p in
                guard let p, let id = photoFor else { return }
                Task {
                    if let d = try? await p.loadTransferable(type: Data.self), let img = UIImage(data: d), let url = Pictures.dataURL(img, side: 300),
                       let k = o.items.firstIndex(where: { $0.id == id }) { o.items[k].img = url }
                    photo = nil; photoFor = nil
                }
            }
            .confirmationDialog("You already have an order \(twin?.orderNo ?? "") from \(twin?.shop ?? "this shop").", isPresented: Binding(get: { twin != nil }, set: { if !$0 { twin = nil } }), titleVisibility: .visible) {
                Button("Update that order with this mail") { Task { await fold() } }
                Button("Keep this as a second order") { Task { await keep(tidy()) } }
                Button("Cancel", role: .cancel) { saving = false }
            }
            .confirmationDialog("Remove the order from \(o.shop.isEmpty ? "this shop" : o.shop)? Today's safety copy in Settings still has it.", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Remove", role: .destructive) { store.remove(orderID: o.id); ui.say("Order removed", colour: Theme.late); dismiss() }
            }
        }
    }

    private func foundNote(_ r: ReadResult) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text(.init(r.note)).font(.subheadline)
                if !r.missed.isEmpty { Text(r.missed).font(.subheadline).foregroundStyle(Theme.late) }
                if !r.attachments.isEmpty {
                    Label("\(r.attachments.count) attached file\(r.attachments.count == 1 ? "" : "s") (\(r.attachments.map(\.name).joined(separator: ", "))) will be kept with the order.", systemImage: "paperclip")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .accessibilityIdentifier("edit-found")
        }
        .listRowBackground(Theme.wash(Theme.orders, scheme))
    }

    private var colours: some View {
        HStack(spacing: 6) {
            ForEach(ShopColour.allCases, id: \.self) { c in
                let on = o.colourKey == c
                Button { o.colour = c.rawValue } label: {
                    Circle().fill(c.colour).frame(width: 30, height: 30)
                        .overlay { if on { Image(systemName: "checkmark").font(.caption.weight(.heavy)).foregroundStyle(.white) } }
                }
                .buttonStyle(.plain).accessibilityLabel(c.word + (on ? ", chosen" : "")).accessibilityIdentifier("colour-\(c.rawValue)")
            }
        }
    }

    private func row<C: View>(_ title: String, _ symbol: String, _ colour: Color, @ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                content().font(.subheadline)
            }
        }
    }

    // MARK: Save

    private func tidy() -> Order {
        var v = o
        v.shop = v.shop.trimmingCharacters(in: .whitespaces)
        if v.shop.isEmpty { v.shop = "Order" }
        for k in [\Order.carrier, \.pickup, \.tracking, \.trackUrl, \.mailUrl, \.orderNo, \.pickupCode] { v[keyPath: k] = v[keyPath: k].trimmingCharacters(in: .whitespacesAndNewlines) }
        if !v.dueTo.isEmpty {
            if v.due.isEmpty { v.due = v.dueTo; v.dueTo = "" }
            else if v.dueTo == v.due { v.dueTo = "" }
            else if v.dueTo < v.due { swap(&v.due, &v.dueTo) }
        }
        if v.due.isEmpty { v.estimated = false } else if v.due != draft.order.due || v.dueTo != draft.order.dueTo { if draft.read?.lead == nil { v.estimated = false } }
        if !perItemDates { for k in v.items.indices { v.items[k].due = "" } }
        v.items = v.items.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty || !$0.img.isEmpty }
        for k in v.items.indices where v.items[k].name.isEmpty { v.items[k].name = "Thing" }
        v.todos = v.todos.filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
        if v.trackUrl.isEmpty { v.trackUrl = Carriers.url(v.carrier, v.tracking) }
        if !v.phase.isEmpty, v.phaseAt.isEmpty { v.phaseAt = Day.today }
        if draft.isNew { Money02.estimate(&v, among: store.data.live) }   // pick 5: what this shop usually takes
        return v
    }

    private func save() async {
        saving = true
        let v = tidy()
        if draft.isNew, !v.orderNo.isEmpty, let t = store.data.live.first(where: { $0.orderNo == v.orderNo && $0.id != v.id }) {
            twin = t; return
        }
        await keep(v)
    }
    private func keep(_ v: Order) async {
        var v = await Pictures.keepOffline(tidy())
        v.meta.modifiedAt = .stamp
        store.save(v)
        keepAttachments(v.id)
        Task { await Money02Rates.sweep(store) }
        ui.say(draft.isNew ? "Saved" : "Changes saved", colour: v.colourKey.colour)
        saving = false
        dismiss()
        if draft.isNew { ui.tab = .orders; ui.openOrder = v.id }
    }
    private func fold() async {
        guard let t = twin else { return }
        let src = await Pictures.keepOffline(tidy())
        store.change(t.id) { Rules.merge(&$0, with: src) }
        keepAttachments(t.id)
        ui.say("Folded into the order you already had", colour: t.colourKey.colour)
        saving = false
        dismiss()
        ui.tab = .orders; ui.openOrder = t.id
    }
    /// Files that came with the mail (an invoice PDF) are kept with the order.
    private func keepAttachments(_ id: String) {
        for a in draft.read?.attachments ?? [] {
            let ext = (a.name as NSString).pathExtension
            let kind: Attachment.Kind = a.type.contains("pdf") ? .invoice : a.type.hasPrefix("image/") ? .photo : .other
            _ = store.attach(a.data, ext: ext.isEmpty ? (a.type.contains("pdf") ? "pdf" : "bin") : ext, kind: kind,
                             name: (a.name as NSString).deletingPathExtension, to: id)
        }
    }
}
