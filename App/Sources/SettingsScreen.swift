import SwiftUI
import UniformTypeIdentifiers
import CoreTransferable
import JourneyCore

/// Settings (a sheet): the guide, what's new, bringing in the PackTrack history, backups, iCloud, reminders.
struct SettingsScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @AppStorage("reminders") private var reminders = true

    @State private var showImporter = false
    @State private var pending: Transfer.Preview?
    @State private var proof: Proof?
    @State private var problem: String?

    private struct Proof { var good: Bool; var text: String }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    Text("AMS Order Journey \(Guide.appVersion)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        .padding(.horizontal, 4).accessibilityIdentifier("settings-version")
                    guideRows
                    Money02SettingsRow()
                    historySection
                    ShopsLink02()
                    backupsSection
                    cloudSection
                    intake02Section
                    remindersSection
                    today02Section
                }
                .padding(Theme.edge)
            }
            .background(Theme.page(scheme))
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.keyboardShortcut(.escape, modifiers: []).accessibilityIdentifier("settings-done")
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url): load(url)
                case .failure: problem = "The file could not be opened."
                }
            }
            .onAppear { store.refreshCopies(); store.refreshCloudState(); takePendingBackup() }
            .onChange(of: ui.pendingBackup) { _, _ in takePendingBackup() }
        }
    }

    // MARK: Card

    private func card<C: View>(_ colour: Color, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) { content() }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
    private func heading(_ text: String, _ symbol: String, _ colour: Color) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 30)
            Text(text).font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(colour, scheme))
            Spacer()
        }
        .padding(.top, 6).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
    private func linkRow(_ title: String, _ symbol: String, _ colour: Color, id: String) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 36)
            Text(title).font(.body.weight(.semibold)).foregroundStyle(.primary).multilineTextAlignment(.leading)
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(.tertiary)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityIdentifier(id)
    }

    // MARK: Guide

    private var guideRows: some View {
        VStack(spacing: Theme.gap) {
            NavigationLink { GuideView() } label: { linkRow("How it works", "questionmark.circle.fill", Theme.timeline, id: "settings-guide") }
                .buttonStyle(.plain)
            NavigationLink { WhatsNewView() } label: { linkRow("What's new", "sparkles", Theme.follow, id: "settings-whatsnew") }
                .buttonStyle(.plain)
            NavigationLink { SettingsPackTrackHistoryView() } label: {
                linkRow("Before the native app — PackTrack 1.0–1.16", "clock.arrow.circlepath", Theme.things, id: "settings-packtrack-history")
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: PackTrack history

    @ViewBuilder private var historySection: some View {
        heading("Your PackTrack history", "square.and.arrow.down.fill", Theme.settings)
        card(Theme.settings) {
            Text("In PackTrack: Settings → Your data → Export my data. Save the file, then tap below.")
                .font(.subheadline).fixedSize(horizontal: false, vertical: true)
            if pending == nil {
                Button { proof = nil; problem = nil; showImporter = true } label: { Label("Bring in my PackTrack history", systemImage: "square.and.arrow.down.fill") }
                    .buttonStyle(MainButtonStyle(colour: Theme.settings)).accessibilityIdentifier("settings-bring-in")
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill").font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink(Theme.late, scheme)).accessibilityIdentifier("settings-problem")
            }
            if let p = pending { confirmCard(p) }
            if let proof {
                Label(proof.text, systemImage: proof.good ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink(proof.good ? Theme.done : Theme.late, scheme))
                    .accessibilityIdentifier(proof.good ? "settings-proof-good" : "settings-proof-bad")
            }
        }
        if !store.data.imports.isEmpty {
            card(Theme.settings) {
                Text("Brought in before").font(.footnote.weight(.bold)).foregroundStyle(.secondary)
                ForEach(Array(store.data.imports.reversed().enumerated()), id: \.offset) { n, r in
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(r.at.formatted(date: .abbreviated, time: .shortened)) · from \(r.from)").font(.subheadline.weight(.semibold))
                        Text("\(r.ordersInFile) orders in the file, \(r.added) new · \(r.items) things, \(r.pictures) pictures, \(r.returns) returns, \(r.followUps) follow-ups")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("settings-import-\(n)")
                }
            }
        }
    }

    /// What is in the file next to what is here now, before anything is saved.
    private func confirmCard(_ p: Transfer.Preview) -> some View {
        let live = store.data.live
        let items = live.flatMap(\.items)
        let here: [Int] = [live.count, items.count, items.filter { !$0.img.isEmpty }.count, items.filter { $0.ret != nil }.count,
                           live.reduce(0) { $0 + $1.todos.count },
                           items.filter(\.got).count + live.filter { $0.items.isEmpty && $0.got }.count]
        let file: [Int] = [p.orders.count + p.unreadable.count, p.items, p.pictures, p.returns, p.followUps, p.ticks]
        let names = ["Orders", "Things", "Pictures", "Returns", "Follow-ups", "Ticks"]
        let have = Set(store.data.orders.map(\.id))
        let already = p.orders.filter { have.contains($0.id) }.count
        let fresh = p.orders.count - already
        return VStack(alignment: .leading, spacing: 6) {
            Text("In the file: \(p.orders.count + p.unreadable.count) orders, \(p.items) things, \(p.pictures) pictures, \(p.returns) returns, \(p.followUps) follow-ups, \(p.ticks) ticks")
                .font(.subheadline.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("settings-preview-line")
            Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 2) {
                GridRow {
                    Text("").gridColumnAlignment(.leading)
                    Text("In the file").font(.caption.weight(.bold)).foregroundStyle(Theme.ink(Theme.settings, scheme))
                    Text("Here now").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                }
                ForEach(0..<names.count, id: \.self) { n in
                    GridRow {
                        Text(names[n]).font(.subheadline).gridColumnAlignment(.leading)
                        Text("\(file[n])").font(.subheadline.weight(.bold)).monospacedDigit()
                        Text("\(here[n])").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
            Text("\(fresh) of the orders are new here. \(already) are already here and stay exactly as they are." +
                 (p.unreadable.isEmpty ? "" : " \(p.unreadable.count) could not be read; they are kept as they were."))
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text("A safety copy of what is here now is made first.").font(.footnote).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                Button { pending = nil } label: { Text("Cancel") }
                    .buttonStyle(MainButtonStyle(colour: Theme.wait)).keyboardShortcut(.escape, modifiers: [])
                    .accessibilityIdentifier("settings-import-cancel")
                Button { bringIn(p) } label: { Text("Bring them in") }
                    .buttonStyle(MainButtonStyle(colour: Theme.settings)).accessibilityIdentifier("settings-import-confirm")
            }
        }
        .padding(8)
        .background(Theme.wash(Theme.settings, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityIdentifier("settings-import-card")
    }

    // MARK: The import steps

    private func takePendingBackup() {
        guard let url = ui.pendingBackup else { return }
        ui.pendingBackup = nil
        load(url)
    }

    private func load(_ url: URL) {
        problem = nil; proof = nil; pending = nil
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let bytes = try? Data(contentsOf: url) else { problem = "The file could not be opened."; return }
        do { pending = try Transfer.preview(bytes) }
        catch let e as Transfer.Problem {
            switch e {
            case .notJSON: problem = "That file is not a backup. Its words could not be read."
            case .notABackup: problem = "That file is not a PackTrack or Order Journey backup."
            case .noOrders: problem = "That file has no orders in it."
            }
        } catch { problem = "The file could not be read." }
    }

    private func bringIn(_ p: Transfer.Preview) {
        if !store.data.orders.isEmpty, !store.writeCopy(named: "Before bringing in") {
            pending = nil
            proof = Proof(good: false, text: "A safety copy could not be made first, so nothing was brought in.")
            return
        }
        var result = Transfer.Result(added: 0, alreadyHere: 0, unreadableKept: 0)
        store.update { result = Transfer.bringIn(p, into: &$0) }
        let ok = Transfer.proves(p, store.data)
        let n = p.orders.count
        if ok {
            var t = "All \(n) orders are here — \(result.added) new, \(result.alreadyHere) were already here"
            if result.unreadableKept > 0 { t += ". \(result.unreadableKept) that could not be read are kept as they were" }
            proof = Proof(good: true, text: t)
        } else {
            proof = Proof(good: false, text: "Not every order of the file is here. Nothing was removed; the safety copy \"Before bringing in\" holds what was here before.")
        }
        pending = nil
    }

    // MARK: Backups

    @ViewBuilder private var backupsSection: some View {
        heading("Backups", "externaldrive.fill", Theme.money)
        let day = Day.today
        card(Theme.money) {
            ShareLink(item: SettingsExport(data: store.data, name: "AMS Order Journey backup \(day).json", forPackTrack: false),
                      preview: SharePreview("AMS Order Journey backup \(day).json")) {
                Label("Save a backup of everything", systemImage: "square.and.arrow.up.fill")
            }
            .buttonStyle(MainButtonStyle(colour: Theme.money)).accessibilityIdentifier("settings-backup")
            ShareLink(item: SettingsExport(data: store.data, name: "AMS Order Journey for PackTrack \(day).json", forPackTrack: true),
                      preview: SharePreview("AMS Order Journey for PackTrack \(day).json")) {
                Label("Backup for PackTrack", systemImage: "arrow.uturn.backward.circle.fill")
            }
            .buttonStyle(MainButtonStyle(colour: Theme.timeline)).accessibilityIdentifier("settings-backup-packtrack")
            Text("The second file can be read by the old web app PackTrack, in case you ever want to go back.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        card(Theme.money) {
            Text("Safety copies on this device").font(.footnote.weight(.bold)).foregroundStyle(.secondary)
            if store.safetyCopies.isEmpty {
                Text("None yet. One is made every day.").font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityIdentifier("settings-copies-empty")
            }
            ForEach(store.safetyCopies, id: \.self) { SettingsCopyRow(url: $0) }
        }
    }

    // MARK: iCloud

    @ViewBuilder private var cloudSection: some View {
        heading("iCloud", "icloud.fill", Theme.timeline)
        card(Theme.timeline) {
            HStack(spacing: 8) {
                IconBadge(symbol: store.iCloudOn ? "icloud.fill" : "icloud.slash.fill", colour: store.iCloudOn ? Theme.timeline : Theme.late, size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(store.iCloudOn ? "Your orders are in iCloud" : "Your orders are only on this device").font(.subheadline.weight(.bold))
                    if !store.cloudState.isEmpty { Text(store.cloudState).font(.footnote).foregroundStyle(.secondary) }
                    Text(store.lastSynced.map { "Last synced " + $0.formatted(date: .abbreviated, time: .shortened) } ?? "Not synced yet")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .accessibilityElement(children: .combine).accessibilityIdentifier("settings-icloud")
            if store.iCloudOn {
                Button { store.syncNow() } label: { Label("Check iCloud now", systemImage: "arrow.triangle.2.circlepath") }
                    .buttonStyle(MainButtonStyle(colour: Theme.timeline)).accessibilityIdentifier("settings-sync-now")
            }
        }
    }

    // MARK: Reminders

    @ViewBuilder private var remindersSection: some View {
        heading("Reminders", "bell.fill", Theme.follow)
        card(Theme.follow) {
            HStack(spacing: 8) {
                IconBadge(symbol: "bell.badge.fill", colour: Theme.follow, size: 36)
                Toggle("Remind me", isOn: $reminders).font(.body.weight(.semibold)).tint(Theme.follow)
                    .accessibilityIdentifier("settings-reminders")
            }
            Text("Delivery day, late parcels, pickup and return deadlines, keep-or-return, warranty")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            today02Switches
        }
    }
}

// MARK: - A safety copy

private struct SettingsCopyRow: View {
    let url: URL
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme
    @State private var summary = "Reading …"
    @State private var ask = false

    var body: some View {
        let name = url.deletingPathExtension().lastPathComponent
        HStack(spacing: 8) {
            IconBadge(symbol: "clock.arrow.circlepath", colour: Theme.money, size: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 4)
            Button("Restore") { ask = true }
                .font(.subheadline.weight(.bold)).buttonStyle(.borderedProminent).tint(Theme.money)
                .accessibilityIdentifier("copy-restore-\(name)")
        }
        .task(id: url) {
            let when = store.modified(url).map { $0.formatted(date: .abbreviated, time: .shortened) } ?? ""
            if let d = store.peek(url) {
                let items = d.live.flatMap(\.items).count
                summary = "\(when) · \(d.live.count) orders, \(items) things"
            } else { summary = "\(when) · could not be read" }
        }
        .confirmationDialog("Put everything back as in this copy?", isPresented: $ask, titleVisibility: .visible) {
            Button("Restore \(name)", role: .destructive) {
                if store.restore(from: url) { ui.say("Restored from \(name)", colour: Theme.money) }
                else { ui.say("That copy could not be restored.", colour: Theme.warn) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("A copy of what is here now is kept first, so you can come back.")
        }
        .accessibilityIdentifier("copy-\(name)")
    }
}

// MARK: - PackTrack's history

private struct SettingsPackTrackHistoryView: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.gap) {
                Text("AMS PackTrack, the web app this app grew out of, version by version.")
                    .font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 4)
                    .accessibilityIdentifier("packtrack-history-screen")
                ForEach(PackTrackHistory.versions) { v in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "clock.arrow.circlepath", colour: Theme.things, size: 36)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("PackTrack \(v.version)").font(.headline)
                                Text(v.date).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        ForEach(Array(v.paragraphs.enumerated()), id: \.offset) { _, p in
                            Text(Self.styled(p)).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    .accessibilityIdentifier("packtrack-\(v.version)")
                }
            }
            .padding(Theme.edge)
        }
        .background(Theme.page(scheme))
        .navigationTitle("PackTrack 1.0–1.16")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// **bold** shows as bold.
    static func styled(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    }
}

// MARK: - Backup files

/// A backup written as a file, only when it is shared; its name is the file's name.
private struct SettingsExport: Transferable, @unchecked Sendable {
    let data: JourneyData
    let name: String
    let forPackTrack: Bool
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { x in
            let bytes = x.forPackTrack ? try Transfer.packTrackBackup(x.data) : try Transfer.backup(x.data)
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent(x.name)
            try bytes.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
