import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import JourneyCore

/// "Send it back": the return of one thing — reason, return-by, money back, label, drop-off, its own tracking.
struct ReturnSheet: View {
    let orderID: String
    @State var itemID: String?
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var r = ReturnInfo()
    @State private var isNew = true
    @State private var byDate: Date?
    @State private var label = false
    @State private var receiptPhoto: PhotosPickerItem?
    @State private var dropTheReturn = false

    var body: some View {
        NavigationStack {
            Form {
                if let o = store.order(orderID) {
                    if isNew, o.items.filter({ $0.ret == nil }).count > 1 {
                        Section("Which thing?") {
                            Picker("Which thing?", selection: $itemID) {
                                ForEach(o.items.filter { $0.ret == nil }) { Text($0.name).tag(Optional($0.id)) }
                            }.labelsHidden().accessibilityIdentifier("return-which")
                        }
                    }
                    ReturnKind02(r: $r)
                    Section("What is wrong with it?") {
                        FlowChips(options: ReturnInfo.reasons, selected: $r.reason, colour: Theme.returns)
                        TextField("…or say it in your own words", text: $r.reason).accessibilityIdentifier("return-reason")
                    }
                    Section {
                        DayField(title: "Return by", symbol: "calendar.badge.clock", colour: Theme.returns, day: $r.by)
                        if r.by.isEmpty, let i = item(o), let s = Returns02.returnBy(store.data, o, i) {
                            HStack {
                                Text("\(Returns02.returnByWhy(store.data, o)): that is \(Words.short(s)).").font(.caption)
                                Spacer()
                                Button("Use it") { r.by = s }.buttonStyle(.bordered).controlSize(.small).tint(Theme.returns)
                                    .accessibilityIdentifier("return-use-by")
                            }
                        }
                        if !r.exchange { field("Money back", "creditcard.fill", Theme.money, $r.amount, "e.g. 799 kr") }
                        field("Return number", "number", Theme.returns, $r.no, "From the shop")
                        field("Return page or label link", "link", Theme.returns, $r.url, "https://…")
                    }
                    Section("Sending it") {
                        field("Handed in at", "mappin.and.ellipse", Theme.collect, $r.dropOff, "Parcel point or shop")
                        if !r.dropOff.isEmpty {
                            Button { Maps.directions(to: r.dropOff) } label: { Label("Navigate there", systemImage: "arrow.triangle.turn.up.right.diamond.fill") }
                        }
                        field("Return tracking number", "barcode", Theme.timeline, $r.tracking, "The return parcel's own number")
                        Button { label = true } label: {
                            Label(r.labelFile.isEmpty ? "Keep the return label (PDF or picture)" : "Return label kept · replace", systemImage: "tag.fill")
                        }.accessibilityIdentifier("return-label")
                        if let u = store.fileURL(r.labelFile) { ShareLink(item: u) { Label("Show or share the label", systemImage: "square.and.arrow.up") } }
                        PhotosPicker(selection: $receiptPhoto, matching: .images) {
                            Label(r.receiptFile.isEmpty ? "Photo of the drop-off receipt" : "Drop-off receipt kept · replace", systemImage: "camera.fill")
                        }
                    }
                    ReturnExtras02(r: $r, orderID: orderID, itemID: itemID, isNew: isNew)
                    Section("Where it has got to") {
                        Picker("Step", selection: $r.phase) {
                            ForEach(ReturnInfo.Step.allCases, id: \.self) { Text(r.tab(of: $0) == "Replacement here" ? "Replacement" : r.tab(of: $0)).tag($0) }
                        }.pickerStyle(.segmented).accessibilityIdentifier("return-step")
                        if r.phase == .done, !r.exchange {
                            field("Money that came back", "banknote.fill", Theme.money, $r.refunded, "Leave empty if all of it")
                            if Rules.shortRefund(r) { Label("Less came back than was owed.", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.late) }
                        }
                    }
                    if !isNew {
                        Section { Button("Not going back", role: .destructive) { dropTheReturn = true }.accessibilityIdentifier("return-drop") }
                    }
                }
            }
            .navigationTitle(isNew ? "Send it back" : "This return").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.escape, modifiers: []) }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(itemID == nil).accessibilityIdentifier("return-save") }
            }
            .onAppear(perform: start)
            .onChange(of: itemID) { _, _ in if isNew { prefill() } }
            .fileImporter(isPresented: $label, allowedContentTypes: [.pdf, .image]) { res in
                guard case .success(let url) = res else { return }
                let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
                if let d = try? Data(contentsOf: url), let f = store.keepFile(d, ext: url.pathExtension) { r.labelFile = f }
            }
            .onChange(of: receiptPhoto) { _, p in
                Task { if let p, let d = try? await p.loadTransferable(type: Data.self), let f = store.keepFile(d, ext: "jpg") { r.receiptFile = f } }
            }
            .confirmationDialog("Stop returning it? Everything filled in about the return is thrown away.", isPresented: $dropTheReturn, titleVisibility: .visible) {
                Button("Not going back", role: .destructive) {
                    store.change(orderID) { d in if let k = d.items.firstIndex(where: { $0.id == itemID }) { d.items[k].ret = nil } }
                    dismiss()
                }
            }
        }
    }

    private func item(_ o: Order) -> Item? { o.items.first { $0.id == itemID } }
    private func start() {
        guard let o = store.order(orderID) else { return }
        if itemID == nil { itemID = o.items.first { $0.ret == nil }?.id ?? o.items.first?.id }
        if let i = item(o), let have = i.ret { r = have; isNew = false } else { prefill() }
    }
    private func prefill() {
        guard let o = store.order(orderID), let i = item(o) else { return }
        r = ReturnInfo()
        r.openedAt = Day.today
        if o.items.count == 1 { r.amount = o.total }
        if let s = Returns02.returnBy(store.data, o, i) { r.by = s }
        if i.verdict == .none { r.reason = "" }
    }
    private func save() {
        guard let id = itemID else { return }
        var ret = r
        if ret.openedAt.isEmpty { ret.openedAt = Day.today }
        if ret.phase != .todo, ret.sentAt.isEmpty { ret.sentAt = Day.today }
        if ret.phase == .done, ret.doneAt.isEmpty { ret.doneAt = Day.today }
        let shop = store.order(orderID)?.shop ?? "the shop"
        store.change(orderID) { d in
            if let k = d.items.firstIndex(where: { $0.id == id }) {
                d.items[k].ret = ret
                if d.items[k].verdict == .none || d.items[k].verdict == .keeper { d.items[k].verdict = .returned; d.items[k].evalAt = Day.today }
            }
        }
        ui.say(isNew ? "Going back to \(shop)" : "Return updated", colour: Theme.returns)
        dismiss()
    }
    private func field(_ title: String, _ symbol: String, _ colour: Color, _ text: Binding<String>, _ hint: String) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                TextField(hint, text: text).font(.subheadline)
            }
        }
    }
}

/// One thing: your verdict, stars, note and photo; "used it?"; would buy again; warranty, serial and manual.
struct ThingSheet: View {
    let orderID: String
    let itemID: String
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var i = Item()
    @State private var photo: PhotosPickerItem?
    @State private var manual = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 10) {
                        Thumb(src: i.img.isEmpty ? nil : i.img, colour: Theme.things, badge: nil, size: 56)
                        Text(i.name).font(.headline)
                    }
                }
                Section("Your verdict") {
                    HStack(spacing: 4) {
                        ForEach(1...5, id: \.self) { n in
                            Button { i.stars = (i.stars == n ? 0 : n) } label: {
                                Image(systemName: n <= i.stars ? "star.fill" : "star").font(.title2).foregroundStyle(Theme.star)
                            }.buttonStyle(.plain).accessibilityIdentifier("star-\(n)")
                        }
                    }
                    Picker("Verdict", selection: $i.verdict) {
                        ForEach(Verdict.allCases, id: \.self) { Text($0.word).tag($0) }
                    }.accessibilityIdentifier("thing-verdict")
                    TextField("A few words: how it fits, what it is like", text: $i.evalNote, axis: .vertical).lineLimit(1...5)
                        .accessibilityIdentifier("thing-note")
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label(i.photoFile.isEmpty ? "Your own photo of it (as it came)" : "Your photo kept · replace", systemImage: "camera.fill")
                    }
                    if let u = store.fileURL(i.photoFile), let img = UIImage(contentsOfFile: u.path) {
                        Image(uiImage: img).resizable().scaledToFit().frame(maxHeight: 180).clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                Section("After a while") {
                    Picker("Used it?", selection: $i.used) {
                        Text("Not asked yet").tag(""); Text("Yes").tag("yes"); Text("Not really").tag("no")
                    }
                    Picker("Would buy again", selection: Binding(get: { i.again.map { $0 ? 1 : 2 } ?? 0 }, set: { i.again = $0 == 0 ? nil : $0 == 1 })) {
                        Text("Not said").tag(0); Text("Yes").tag(1); Text("No").tag(2)
                    }.accessibilityIdentifier("thing-again")
                }
                Section("Warranty and papers") {
                    DayField(title: "Warranty until", symbol: "checkmark.shield.fill", colour: Theme.done, day: $i.warrantyUntil)
                    if i.warrantyUntil.isEmpty, !i.gotAt.isEmpty {
                        HStack {
                            Button("2 years") { i.warrantyUntil = Day.adding(i.gotAt, days: 730) ?? "" }
                            Button("3 years") { i.warrantyUntil = Day.adding(i.gotAt, days: 1095) ?? "" }
                        }.buttonStyle(.bordered).controlSize(.small).tint(Theme.done)
                    }
                    TextField("Serial number", text: $i.serial).textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .accessibilityIdentifier("thing-serial")
                    ForEach(i.files, id: \.self) { f in
                        if let u = store.fileURL(f) { ShareLink(item: u) { Label(u.lastPathComponent, systemImage: "book.fill") } }
                    }
                    Button { manual = true } label: { Label("Keep the manual (PDF)", systemImage: "book.fill") }
                }
                Money02ThingSection(orderID: orderID, item: $i)
            }
            .navigationTitle("The thing").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.escape, modifiers: []) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var v = i
                        if v.verdict != .none, v.evalAt.isEmpty { v.evalAt = Day.today }
                        store.change(orderID) { d in if let k = d.items.firstIndex(where: { $0.id == itemID }) { d.items[k] = v } }
                        dismiss()
                    }.accessibilityIdentifier("thing-save")
                }
            }
            .onAppear { if let it = store.order(orderID)?.items.first(where: { $0.id == itemID }) { i = it } }
            .onChange(of: photo) { _, p in
                Task { if let p, let d = try? await p.loadTransferable(type: Data.self), let f = store.keepFile(d, ext: "jpg") { i.photoFile = f } }
            }
            .fileImporter(isPresented: $manual, allowedContentTypes: [.pdf, .image]) { res in
                guard case .success(let url) = res else { return }
                let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
                if let d = try? Data(contentsOf: url), let f = store.keepFile(d, ext: url.pathExtension) { i.files.append(f) }
            }
        }
    }
}

/// A day picked from a calendar, kept as "2026-12-08"; with a way to clear it.
struct DayField: View {
    var title: String
    var symbol: String
    var colour: Color
    @Binding var day: String
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 30)
            if let d = Day.date(day) {
                DatePicker(title, selection: Binding(get: { d }, set: { day = Day.text($0) }), displayedComponents: .date)
                    .font(.subheadline)
                Button { day = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }
                    .buttonStyle(.plain).accessibilityLabel("Clear \(title)")
            } else {
                Text(title).font(.subheadline)
                Spacer()
                Button("Set") { day = Day.today }.buttonStyle(.bordered).controlSize(.small).tint(colour)
            }
        }
    }
}

/// Tap-to-pick words in rows that wrap.
struct FlowChips: View {
    let options: [String]
    @Binding var selected: String
    var colour: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(options, id: \.self) { o in
                let on = selected == o
                Button { selected = on ? "" : o } label: {
                    Text(o).font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .foregroundStyle(on ? .white : Theme.ink(colour, scheme))
                        .background(on ? colour : Theme.wash(colour, scheme), in: Capsule())
                }.buttonStyle(.plain)
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x + z.width > w, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += z.width + spacing; row = max(row, z.height)
        }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x + z.width > b.maxX, x > b.minX { x = b.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += z.width + spacing; row = max(row, z.height)
        }
    }
}
