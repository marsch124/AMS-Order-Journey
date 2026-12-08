import SwiftUI
import UniformTypeIdentifiers
import JourneyCore

// 0.2 "money" lane screens: rates for foreign totals, the editor's pay fields, the order page's pay/share card, the
// thing's buy-again and AMS Packing buttons, the year in orders with the receipts folder, opening a shared order.

// MARK: - Kronor for foreign totals (34)

/// Works out the kronor figure of an order in another currency once, from the day's exchange rate (frankfurter.app),
/// kept per day on the device. Offline: nothing is changed and it tries again at the next start or save.
@MainActor
enum Money02Rates {
    private static func rate(_ code: String) async -> Double? {
        let key = "rate02-\(code)-\(Day.today)"
        let have = UserDefaults.standard.double(forKey: key)
        if have > 0 { return have }
        guard let url = Money02.rateURL(from: code) else { return nil }
        var req = URLRequest(url: url); req.timeoutInterval = 10
        guard let (data, resp) = try? await URLSession.shared.data(for: req), (resp as? HTTPURLResponse)?.statusCode == 200,
              let r = Money02.parseRate(data) else { return nil }
        UserDefaults.standard.set(r, forKey: key)
        return r
    }
    static func sweep(_ store: Store) async {
        let todo = store.data.live.filter(Money02.needsKronor)
        guard !todo.isEmpty else { return }
        var rates: [String: Double] = [:]
        for code in Set(todo.map { Money02.code($0.total) }) { if let r = await rate(code) { rates[code] = r } }
        for o in todo {
            guard let r = rates[Money02.code(o.total)] else { continue }
            let total = o.total
            store.change(o.id) { if $0.total == total { Money02.setKronor(&$0, rate: r) } }
        }
    }
}

// MARK: - Editor: how it was paid (36)

struct Money02EditorFields: View {
    @Binding var o: Order
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: "wallet.bifold.fill", colour: Theme.settings, size: 30)
            Picker("Paid with", selection: $o.paidWith) {
                Text("Not said").tag("")
                ForEach(PayWay.allCases, id: \.rawValue) { Text($0.word).tag($0.rawValue) }
            }
            .font(.subheadline).accessibilityIdentifier("edit-paidwith")
        }
        if PayWay(rawValue: o.paidWith)?.later == true {
            DayField(title: "Pay by", symbol: "calendar.badge.clock", colour: Theme.settings, day: $o.payBy)
                .accessibilityIdentifier("edit-payby")
            Toggle("Paid", isOn: $o.paid).font(.subheadline).tint(Theme.settings).accessibilityIdentifier("edit-paid")
            Text(o.paid ? "Paid: no more reminder." : "You get a reminder the day before.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// The switch for a pre-order (8), in the Delivery section.
struct Money02PreorderToggle: View {
    @Binding var o: Order
    var body: some View {
        Toggle(isOn: $o.preorder) {
            HStack(spacing: 8) {
                IconBadge(symbol: "calendar.badge.clock", colour: Theme.timeline, size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Pre-order").font(.subheadline)
                    Text("Shows its release day, is never late and never reminds you.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .tint(Theme.timeline).accessibilityIdentifier("edit-preorder")
    }
}

// MARK: - Order page: paid, learnt delivery time, share

struct Money02OrderCard: View {
    let orderID: String
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme
    @State private var sharing: [Any]?

    var body: some View {
        if let o = store.order(orderID) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    IconBadge(symbol: "wallet.bifold.fill", colour: Theme.settings, size: 30)
                    PartHeading(text: "Paid, shop and sharing", colour: Theme.settings)
                }
                let pay = Money02.payWords(o)
                row("creditcard.fill", pay.isEmpty ? "Not said how it was paid. Set it with Edit." : pay, "order-paidwith")
                if let u = Money02.usualDays(shop: o.shop, in: store.data.live) {
                    row("clock.arrow.2.circlepath", u.words(shop: o.shop), "order-usual")
                }
                if o.preorder { row("calendar.badge.clock", Money02.releaseWords(o) + " · a pre-order is never late", "order-preorder") }
                if !o.sharedAt.isEmpty { row("person.2.fill", "Shared on " + Words.dayMonth(o.sharedAt), "order-sharedat") }
                Button { share(o) } label: { Label("Share…", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.borderedProminent).tint(Theme.orders).controlSize(.small).accessibilityIdentifier("order-share")
                Text("Sends a short text and a small file; opened in Order Journey it adds this order (or updates it) without your pictures or papers.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .sheet(isPresented: Binding(get: { sharing != nil }, set: { if !$0 { sharing = nil } })) {
                if let sharing { Money02ActivityView(items: sharing) { done in
                    if done { store.change(orderID) { $0.sharedAt = Day.today }; ui.say("Shared", colour: Theme.orders) }
                } }
            }
        }
    }
    private func row(_ symbol: String, _ text: String, _ id: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol).font(.subheadline).foregroundStyle(Theme.ink(Theme.settings, scheme)).frame(width: 20)
            Text(text).font(.subheadline)
            Spacer(minLength: 0)
        }.accessibilityIdentifier(id)
    }
    private func share(_ o: Order) {
        var items: [Any] = [Money02.shareText(o)]
        if let data = Money02.shareFile(o) {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(Money02.shareFileName(o))
            if (try? data.write(to: url, options: .atomic)) != nil { items.append(url) }
        }
        sharing = items
    }
}

struct Money02ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    var done: (Bool) -> Void
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let c = UIActivityViewController(activityItems: items, applicationActivities: nil)
        c.completionWithItemsHandler = { _, completed, _, _ in done(completed) }
        return c
    }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}

// MARK: - Opening a shared order

enum Money02Share {
    static func isFile(_ url: URL) -> Bool { url.pathExtension.lowercased() == "orderjourney" }
    @MainActor static func open(_ url: URL, store: Store, ui: UIState) {
        let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { ui.say("That file could not be opened.", colour: Theme.warn); return }
        var d = store.data
        switch Money02.receive(data, into: &d) {
        case .unreadable: ui.say("That is not an Order Journey order.", colour: Theme.warn)
        case .added(let shop):
            store.update { $0 = d }
            ui.say("Added the \(shop) order that was shared with you", colour: Theme.orders)
        case .updated(let shop):
            store.update { $0 = d }
            ui.say("Updated your \(shop) order from the shared one", colour: Theme.orders)
        }
    }
}

// MARK: - A thing: buy again (42) and AMS Packing

struct Money02ThingSection: View {
    let orderID: String
    @Binding var item: Item
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Section("Buy again") {
            if item.buyAgainOn.isEmpty {
                FlowLayout(spacing: 6) {
                    pick("In 1 month", 1); pick("3 months", 3); pick("6 months", 6); pick("1 year", 12)
                    Button { item.buyAgainOn = Money02.buyAgainDay(months: 1) } label: { chip("Pick a day") }
                        .buttonStyle(.plain).accessibilityIdentifier("thing-buyagain-day")
                }
                Text("Remind me to buy this again: you get a notice that day.").font(.caption).foregroundStyle(.secondary)
            } else {
                HStack {
                    Label(Money02.buyAgainWords(item), systemImage: "arrow.triangle.2.circlepath").font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink(Theme.things, scheme)).accessibilityIdentifier("thing-buyagain-on")
                    Spacer()
                    Button("Clear") { item.buyAgainOn = "" }.buttonStyle(.bordered).tint(Theme.things).controlSize(.small)
                        .accessibilityIdentifier("thing-buyagain-clear")
                }
                DayField(title: "Remind me on", symbol: "calendar", colour: Theme.things, day: $item.buyAgainOn)
            }
        }
        if item.got {
            Section("AMS Packing") {
                if !item.sentToPackingAt.isEmpty {
                    Label(Money02.packingWords(item), systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink(Theme.things, scheme)).accessibilityIdentifier("thing-in-packing")
                }
                Button { Task { await send() } } label: { Label("Add to AMS Packing", systemImage: "suitcase.fill") }
                    .buttonStyle(.borderedProminent).tint(Theme.things).accessibilityIdentifier("thing-to-packing")
                Text("Hands over its name, shop, price, warranty, serial, photo and receipt, and opens AMS Packing.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    private func pick(_ title: String, _ months: Int) -> some View {
        Button { item.buyAgainOn = Money02.buyAgainDay(months: months) } label: { chip(title) }
            .buttonStyle(.plain).accessibilityIdentifier("thing-buyagain-\(months)")
    }
    private func chip(_ t: String) -> some View {
        Text(t).font(.subheadline.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 5)
            .foregroundStyle(Theme.ink(Theme.things, scheme)).background(Theme.wash(Theme.things, scheme), in: Capsule())
    }

    @MainActor private func send() async {
        guard let o = store.order(orderID) else { return }
        let photoData = photo()
        var receipt: Data?
        if let a = o.files.first(where: { $0.kind == .invoice || $0.kind == .receipt }), let u = store.fileURL(a.file) { receipt = try? Data(contentsOf: u) }
        guard let json = Money02.packingJSON(order: o, item: item, photo: photoData, receipt: receipt),
              let url = URL(string: Money02.packingURL),
              let pb = UIPasteboard(name: UIPasteboard.Name(Money02.packingPasteboard), create: true) else { fail(); return }
        pb.setItems([[Money02.packingType: json]], options: [.expirationDate: Date().addingTimeInterval(300)])
        if await UIApplication.shared.open(url) {
            let day = Day.today
            item.sentToPackingAt = day
            let id = item.id
            store.change(orderID) { d in if let k = d.items.firstIndex(where: { $0.id == id }) { d.items[k].sentToPackingAt = day } }
            ui.say("Sent to AMS Packing", colour: Theme.things)
        } else { pb.items = []; fail() }
    }
    private func fail() { ui.say("AMS Packing could not take it yet — its next version will", colour: Theme.warn) }

    /// Your own photo of the thing, else the shop's picture; as a JPEG of at most 300 KB.
    private func photo() -> Data? {
        var img: UIImage?
        if let u = store.fileURL(item.photoFile), !item.photoFile.isEmpty { img = UIImage(contentsOfFile: u.path) }
        if img == nil, !item.img.isEmpty { img = Pictures.image(item.img) }
        guard var image = img else { return nil }
        for side in [1200.0, 800, 500, 300] {
            let scale = min(1, side / max(image.size.width, image.size.height))
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1; fmt.opaque = true
            image = UIGraphicsImageRenderer(size: size, format: fmt).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
            for q in [0.8, 0.6, 0.4] { if let d = image.jpegData(compressionQuality: q), d.count <= Money02.packingPhotoLimit { return d } }
        }
        return nil
    }
}

// MARK: - The year in orders (37, 38)

struct Money02SettingsRow: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        NavigationLink { Money02YearView() } label: {
            HStack(spacing: 8) {
                IconBadge(symbol: "chart.bar.doc.horizontal.fill", colour: Theme.timeline, size: 36)
                Text("Year in orders").font(.body.weight(.semibold)).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(.tertiary)
            }
            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("settings-year")
    }
}

/// A folder of receipts handed to the file exporter.
struct ReceiptsFolder: FileDocument {
    static var readableContentTypes: [UTType] { [.folder] }
    var wrapper: FileWrapper
    init(wrapper: FileWrapper) { self.wrapper = wrapper }
    init(configuration: ReadConfiguration) throws { wrapper = configuration.file }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { wrapper }
}

struct Money02YearView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme
    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var folder: ReceiptsFolder?
    @State private var exporting = false

    var body: some View {
        let years = Money02.years(store.data.live)
        let s = Money02.summary(store.data.live, year: year)
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gap) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "calendar", colour: Theme.timeline, size: 30)
                    Picker("Year", selection: $year) {
                        ForEach(years.contains(year) ? years : ([year] + years).sorted(by: >), id: \.self) { Text(String($0)).tag($0) }
                    }.pickerStyle(.menu).accessibilityIdentifier("year-picker")
                    Spacer()
                }
                if s.orders == 0 {
                    Text("No orders in \(String(year)).").font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("year-empty")
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        stat("shippingbox.fill", Theme.orders, "Orders", "\(s.orders)", "year-orders")
                        stat("square.grid.2x2.fill", Theme.things, "Things", "\(s.things)", "year-things")
                        stat("creditcard.fill", Theme.settings, "Spent", Money02.kr(Double(s.spentKr)) + (s.unconverted > 0 ? " (\(s.unconverted) not in kronor yet)" : ""), "year-spent")
                        stat("arrow.uturn.backward", Theme.returns, "Returned", "\(s.returned) thing\(s.returned == 1 ? "" : "s")", "year-returned")
                        stat("banknote.fill", Theme.money, "Refunded", Money02.kr(Double(s.refundedKr)), "year-refunded")
                        stat("clock.badge.checkmark.fill", Theme.timeline, "On time", s.onTimeShare.map { "\(Int(($0 * 100).rounded())) % of \(s.arrived)" } ?? "No collected orders yet", "year-ontime")
                        stat("wallet.bifold.fill", Theme.settings, "Paid most with", s.payWay.map { "\($0.word) (\(s.payWayCount))" } ?? "Not said", "year-payway")
                    }
                    .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    if !s.topShops.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            PartHeading(text: "Top shops by spend", colour: Theme.settings)
                            ForEach(Array(s.topShops.enumerated()), id: \.offset) { n, p in
                                HStack {
                                    Text("\(n + 1)").font(.caption.weight(.bold)).frame(width: 20)
                                    Text(p.shop).font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text(Money02.kr(Double(p.kr))).font(.subheadline.weight(.bold)).monospacedDigit()
                                }
                            }
                        }
                        .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                        .accessibilityIdentifier("year-top-shops")
                    }
                    let n = Money02.receiptFiles(store.data.live, year: year).count
                    Button { makeFolder() } label: { Label("Save receipts folder…", systemImage: "folder.fill.badge.plus") }
                        .buttonStyle(MainButtonStyle(colour: Theme.settings)).disabled(n == 0).opacity(n == 0 ? 0.5 : 1)
                        .accessibilityIdentifier("year-save-receipts")
                    Text(n == 0 ? "No invoices or receipts are kept with \(String(year))'s orders." :
                            "Saves \(n) invoice\(n == 1 ? "" : "s") and receipt\(n == 1 ? "" : "s") in a folder, named by day, shop and order number.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(Theme.edge)
        }
        .background(Theme.page(scheme))
        .navigationTitle("Year in orders").navigationBarTitleDisplayMode(.inline)
        .onAppear { if let y = years.first, !years.contains(year) { year = y } }
        .fileExporter(isPresented: $exporting, document: folder ?? ReceiptsFolder(wrapper: FileWrapper(directoryWithFileWrappers: [:])),
                      contentType: .folder, defaultFilename: "Order Journey receipts \(year)") { r in
            if case .success = r { ui.say("Receipts folder saved", colour: Theme.settings) }
            else if case .failure = r { ui.say("The folder could not be saved.", colour: Theme.warn) }
        }
    }

    private func stat(_ symbol: String, _ colour: Color, _ title: String, _ value: String, _ id: String) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 26)
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.weight(.bold)).multilineTextAlignment(.trailing)
        }.accessibilityElement(children: .combine).accessibilityIdentifier(id)
    }

    private func makeFolder() {
        var files: [String: FileWrapper] = [:]
        for f in Money02.receiptFiles(store.data.live, year: year) {
            guard let u = store.fileURL(f.stored), let d = try? Data(contentsOf: u) else { continue }
            let w = FileWrapper(regularFileWithContents: d); w.preferredFilename = f.name; files[f.name] = w
        }
        guard !files.isEmpty else { ui.say("The receipt files are not on this device yet.", colour: Theme.warn); return }
        folder = ReceiptsFolder(wrapper: FileWrapper(directoryWithFileWrappers: files))
        exporting = true
    }
}

// MARK: - Orders list: pre-orders and older than a year (8, 48)

struct Money02OlderGroup<Row: View>: View {
    let orders: [Order]
    @ViewBuilder var row: (Order) -> Row
    @State private var open = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(spacing: Theme.gap) { ForEach(orders) { row($0) } }.padding(.top, 4)
        } label: {
            HStack(spacing: 6) {
                Circle().fill(Theme.wait).frame(width: 9, height: 9)
                Text("Older than a year").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.wait, scheme))
                Text("(\(orders.count))").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
        }
        .tint(Theme.wait).accessibilityIdentifier("orders-older")
    }
}
