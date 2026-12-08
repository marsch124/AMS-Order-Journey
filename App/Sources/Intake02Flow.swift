import SwiftUI
import UniformTypeIdentifiers
import Combine
import JourneyCore

typealias IntakeRules = JourneyCore.Intake02

/// Several mails read at once, waiting for "Add all" (pick 1).
struct IntakeBatch: Identifiable {
    let id = UUID()
    var reads: [ReadResult]
    var unreadable = 0
}

/// 0.2 lane "intake": every way a mail, a label or a shop page gets in. One door: `commit` puts read mails into the
/// store — a new order, or a quiet merge into the order the mail belongs to (pick 3).
@MainActor
enum IntakeFlow {
    static weak var store: Store?
    static weak var ui: UIState?
    private static var watch: AnyCancellable?

    /// Called once from the root view.
    static func attach(store: Store, ui: UIState) {
        self.store = store; self.ui = ui
        if watch == nil {
            // One shop page at a time: when the editor closes, the next waiting page opens.
            watch = ui.$draft.sink { d in
                if d == nil { DispatchQueue.main.async { nextPage() } }
            }
        }
    }

    /// The app came to the front (or started): shop pages left by the Share extension, mails left in the Inbox.
    static func cameToFront() {
        takePages()
        Task { _ = await sweep(manual: false) }
    }

    // MARK: Reading

    typealias Source = (html: String?, text: String?, attachments: [MailFile.Part])

    static func read(_ sources: [Source]) async -> IntakeBatch {
        var batch = IntakeBatch(reads: [])
        for s in sources {
            guard (s.html?.count ?? 0) + (s.text?.count ?? 0) >= 20,
                  var r = await MailReader.shared.read(html: s.html, text: s.text), found(r.order) else { batch.unreadable += 1; continue }
            r.attachments = s.attachments
            batch.reads.append(r)
        }
        return batch
    }
    /// Did the reader find anything at all?
    private static func found(_ o: Order) -> Bool {
        !(o.shop.isEmpty && o.items.isEmpty && o.orderNo.isEmpty && o.tracking.isEmpty && o.due.isEmpty)
    }

    /// A pasted text with several mails in it. Returns true when it was handled here.
    static func pasteMany(_ c: (html: String?, text: String?), ui: UIState) async -> Bool {
        let parts = IntakeRules.splitMails(c.text ?? "")
        guard parts.count > 1 else { return false }
        ui.reading = true
        let batch = await read(parts.map { (nil, $0, []) })
        ui.reading = false
        deliver(batch, ui: ui)
        return true
    }

    /// Several things dropped on the app at once.
    static func dropMany(_ providers: [NSItemProvider], ui: UIState) {
        Task {
            ui.reading = true
            var sources: [Source] = []
            for p in providers { sources += await load(p) }
            let batch = await read(sources)
            ui.reading = false
            deliver(batch, ui: ui)
        }
    }

    /// Mail files picked in the file picker.
    static func filesPicked(_ urls: [URL], ui: UIState) {
        Task {
            ui.reading = true
            var sources: [Source] = []
            for u in urls { if let g = await MailInput.fromFile(u) { sources += split(g) } }
            let batch = await read(sources)
            ui.reading = false
            deliver(batch, ui: ui)
        }
    }

    /// A plain-text file or drop can hold several mails.
    private static func split(_ g: Source) -> [Source] {
        if g.html == nil, let t = g.text {
            let parts = IntakeRules.splitMails(t)
            if parts.count > 1 { return parts.map { (nil, $0, []) } }
        }
        return [g]
    }

    private static func load(_ p: NSItemProvider) async -> [Source] {
        for type in [UTType.emailMessage, .fileURL, .html, .plainText] where p.hasItemConformingToTypeIdentifier(type.identifier) {
            if type == .html || type == .plainText {
                let data: Data? = await withCheckedContinuation { c in _ = p.loadDataRepresentation(for: type) { d, _ in c.resume(returning: d) } }
                guard let data, let s = String(data: data, encoding: .utf8) else { return [] }
                return split((type == .html ? s : nil, type == .plainText ? s : nil, []))
            }
            let keep: URL? = await withCheckedContinuation { c in
                _ = p.loadFileRepresentation(for: type, openInPlace: false) { url, _, _ in
                    guard let url else { c.resume(returning: nil); return }
                    let k = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
                    try? FileManager.default.copyItem(at: url, to: k)
                    c.resume(returning: k)
                }
            }
            guard let keep, let got = await MailInput.fromFile(keep) else { return [] }
            return split(got)
        }
        return []
    }

    /// One mail → the editor (or a quiet update); several → the list.
    static func deliver(_ batch: IntakeBatch, ui: UIState) {
        if batch.reads.isEmpty { ui.say("No mail could be read there.", colour: Theme.warn); return }
        if batch.reads.count == 1, batch.unreadable == 0 { present(batch.reads[0], ui: ui) } else { ui.intake = batch }
    }

    /// A single read mail: when it belongs to an order you have, that order is updated quietly (pick 3); otherwise the
    /// editor opens with what was found, as before.
    static func present(_ r: ReadResult, ui: UIState) {
        guard let store, let t = IntakeRules.twin(of: r.order, in: store.data.orders) else {
            ui.draft = Draft(order: r.order, isNew: true, read: r); return
        }
        let before = t
        Task {
            let s = await commit([r])
            let note = store.order(t.id)?.mailUpdateNote ?? ""
            let line = s.updated > 0 ? "\(t.shop.isEmpty ? "Order" : t.shop) updated: \(note)" : "\(t.shop.isEmpty ? "Order" : t.shop): the mail said nothing new"
            ui.say(line, colour: t.colourKey.colour) { store.save(before) }
        }
    }

    // MARK: Putting in

    struct Summary: Equatable {
        var added = 0, updated = 0, same = 0
        var line: String {
            var bits: [String] = []
            if added > 0 { bits.append(added == 1 ? "1 new order" : "\(added) new orders") }
            if updated > 0 { bits.append(updated == 1 ? "1 order updated" : "\(updated) orders updated") }
            if same > 0 { bits.append("\(same) already known") }
            return bits.joined(separator: ", ")
        }
    }

    /// The only way in for read mails: new orders are added, a mail for an order you have is folded in quietly.
    @discardableResult
    static func commit(_ reads: [ReadResult]) async -> Summary {
        guard let store, !reads.isEmpty else { return Summary() }
        var orders: [Order] = reads.map(\.order)
        await withTaskGroup(of: (Int, Order).self) { g in
            for (n, o) in orders.enumerated() { g.addTask { (n, await Pictures.keepOffline(o)) } }
            for await (n, o) in g { orders[n] = o }
        }
        var outcomes: [IntakeRules.Outcome] = []
        store.update { d in for o in orders { outcomes.append(IntakeRules.apply(o, to: &d.orders)) } }
        var sum = Summary()
        for (n, out) in outcomes.enumerated() {
            switch out { case .added: sum.added += 1; case .updated: sum.updated += 1; case .same: sum.same += 1 }
            store.change(out.id) { _ in }   // stamps it, so it wins on every device
            // The same mail read again (the other device) brings nothing new: its papers are already kept.
            if case .same = out, reads[n].order.id == out.id { continue }
            for a in reads[n].attachments {
                let ext = (a.name as NSString).pathExtension
                let kind: Attachment.Kind = a.type.contains("pdf") ? .invoice : a.type.hasPrefix("image/") ? .photo : .other
                _ = store.attach(a.data, ext: ext.isEmpty ? (a.type.contains("pdf") ? "pdf" : "bin") : ext, kind: kind,
                                 name: (a.name as NSString).deletingPathExtension, to: out.id)
            }
        }
        return sum
    }

    /// What "Add all" would do, mail by mail, without doing it.
    struct Row: Identifiable {
        let id = UUID()
        var title: String
        var line: String
        var outcome: IntakeRules.Outcome
    }
    static func preview(_ reads: [ReadResult]) -> [Row] {
        var orders = store?.data.orders ?? []
        return reads.map { r in
            let out = IntakeRules.apply(r.order, to: &orders)
            let shop = r.order.shop.isEmpty ? "Unknown shop" : r.order.shop
            let title = shop + (r.order.orderNo.isEmpty ? "" : " · " + r.order.orderNo)
            switch out {
            case .added: return Row(title: title, line: "New order" + (r.order.items.isEmpty ? "" : " · " + (r.order.items.count == 1 ? "1 thing" : "\(r.order.items.count) things")), outcome: out)
            case .updated(_, let note): return Row(title: title, line: "Updates the order you have: " + note, outcome: out)
            case .same: return Row(title: title, line: "Already known, nothing new", outcome: out)
            }
        }
    }
}

/// "3 mails: 2 new orders, 1 update" with Add all / Cancel (pick 1).
struct IntakeListSheet: View {
    let batch: IntakeBatch
    @EnvironmentObject var ui: UIState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var rows: [IntakeFlow.Row] = []
    @State private var adding = false

    private var headline: String {
        let n = rows.count
        var added = 0, updated = 0, same = 0
        for r in rows { switch r.outcome { case .added: added += 1; case .updated: updated += 1; case .same: same += 1 } }
        var bits: [String] = []
        if added > 0 { bits.append(added == 1 ? "1 new order" : "\(added) new orders") }
        if updated > 0 { bits.append(updated == 1 ? "1 update" : "\(updated) updates") }
        if same > 0 { bits.append("\(same) already known") }
        if batch.unreadable > 0 { bits.append("\(batch.unreadable) not readable") }
        return "\(n) mail\(n == 1 ? "" : "s"): " + bits.joined(separator: ", ")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    Text(headline).font(.headline).foregroundStyle(Theme.ink(Theme.orders, scheme)).accessibilityIdentifier("intake-headline")
                    ForEach(Array(rows.enumerated()), id: \.element.id) { n, r in
                        HStack(spacing: 8) {
                            IconBadge(symbol: symbol(r.outcome), colour: colour(r.outcome), size: 32)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(r.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Text(r.line).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                        .accessibilityElement(children: .combine).accessibilityIdentifier("intake-row-\(n)")
                    }
                    Text("Add all puts the new orders in your list and folds each update into the order it belongs to, without asking.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(Theme.edge)
            }
            .background(Theme.page(scheme))
            .navigationTitle("Mails found").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.escape, modifiers: []).accessibilityIdentifier("intake-cancel")
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    adding = true
                    Task {
                        let s = await IntakeFlow.commit(batch.reads)
                        ui.say(s.line.isEmpty ? "Nothing new" : s.line, colour: Theme.orders)
                        dismiss()
                    }
                } label: {
                    if adding { ProgressView().tint(.white) } else { Label("Add all", systemImage: "tray.and.arrow.down.fill") }
                }
                .buttonStyle(MainButtonStyle(colour: Theme.orders)).disabled(adding)
                .padding(.horizontal, Theme.edge).padding(.vertical, 6).background(.bar)
                .accessibilityIdentifier("intake-add-all")
            }
            .onAppear { rows = IntakeFlow.preview(batch.reads) }
        }
    }
    private func symbol(_ o: IntakeRules.Outcome) -> String {
        switch o { case .added: "shippingbox.fill"; case .updated: "arrow.triangle.2.circlepath"; case .same: "equal.circle.fill" }
    }
    private func colour(_ o: IntakeRules.Outcome) -> Color {
        switch o { case .added: Theme.orders; case .updated: Theme.shipped; case .same: Theme.wait }
    }
}

/// A button beside the add bar: pick one or more mail files (.eml) and read each (pick 1).
struct IntakeFilesButton: View {
    @EnvironmentObject var ui: UIState
    @State private var pick = false
    var body: some View {
        Button { pick = true } label: { SmallAdd(symbol: "doc.on.doc.fill", word: "Files", colour: Theme.settings) }
            .accessibilityIdentifier("orders-mail-files")
            .fileImporter(isPresented: $pick, allowedContentTypes: [.emailMessage, .html, .plainText, .data], allowsMultipleSelection: true) { r in
                if case .success(let urls) = r, !urls.isEmpty { IntakeFlow.filesPicked(urls, ui: ui) }
            }
    }
}
