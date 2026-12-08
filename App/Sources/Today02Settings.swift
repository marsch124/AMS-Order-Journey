import SwiftUI
import JourneyCore

// Settings for the Today lane: the two switches (Sunday summary, Lock Screen card), Pickup places, Away days.

extension SettingsScreen {
    /// Two switches, shown inside the Reminders card.
    @ViewBuilder var today02Switches: some View { Today02Switches() }
    /// Two rows that open Pickup places and Away days.
    @ViewBuilder var today02Section: some View { Today02Links() }
}

struct Today02Switches: View {
    @AppStorage("sundaySummary") private var sunday = true
    @AppStorage("lockCard") private var lockCard = true
    @EnvironmentObject var store: Store
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: "calendar.badge.clock", colour: Theme.follow, size: 36)
            Toggle("Sunday summary", isOn: $sunday).font(.body.weight(.semibold)).tint(Theme.follow)
                .accessibilityIdentifier("settings-sunday")
        }
        Text("Sundays at 18:00: how many parcels, pickups and returns the week holds. Tap it to open Today.")
            .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 8) {
            IconBadge(symbol: "lock.rectangle.fill", colour: Theme.collect, size: 36)
            Toggle("Lock Screen card", isOn: $lockCard).font(.body.weight(.semibold)).tint(Theme.collect)
                .accessibilityIdentifier("settings-lockcard")
        }
        Text("A card on the Lock Screen while a parcel is ready to collect or arrives today.")
            .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            .onChange(of: sunday) { _, _ in Today02.dataChanged(store.data) }
            .onChange(of: lockCard) { _, _ in Today02.dataChanged(store.data) }
    }
}

struct Today02Links: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        PartHeading(text: "Pickup places and away days", colour: Theme.collect).padding(.top, 4)
        link("Pickup places", "Opening hours for where parcels wait", "mappin.and.ellipse", Theme.collect, "settings-places") { PickupPlacesPage() }
        link("Away days", "Parcels due while you are gone get a flag", "airplane", Theme.timeline, "settings-away") { AwayDaysPage() }
    }
    private func link<D: View>(_ t: String, _ sub: String, _ symbol: String, _ c: Color, _ id: String, @ViewBuilder _ dest: @escaping () -> D) -> some View {
        NavigationLink { dest() } label: {
            HStack(spacing: 8) {
                IconBadge(symbol: symbol, colour: c, size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(t).font(.body.weight(.semibold)).foregroundStyle(.primary)
                    Text(sub).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }
}

// MARK: Pickup places

struct PickupPlacesPage: View {
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var editing: PlaceTarget?
    struct PlaceTarget: Identifiable { var id: String; var name: String }

    private var names: [String] {
        var seen = Set<String>(), out: [String] = []
        for n in store.data.live.map(\.pickup) + store.data.livePlaces.map(\.name) where !n.isEmpty {
            if seen.insert(Rules.nameKey(n)).inserted { out.append(n) }
        }
        return out
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gap) {
                Text("Places come from your orders. Tap one to set when it is open.").font(.footnote).foregroundStyle(.secondary)
                ForEach(names, id: \.self) { n in
                    let p = store.data.place(n)
                    Button { editing = PlaceTarget(id: n, name: n) } label: {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "mappin.and.ellipse", colour: Theme.collect, size: 32)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(n).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(2)
                                Text(p.flatMap { PlaceHours.state($0, now: Date()) } ?? "No opening hours yet").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        }
                        .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("place-row-\(n)")
                }
                Button { editing = PlaceTarget(id: "", name: "") } label: { Label("Add a place", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(colour: Theme.collect)).accessibilityIdentifier("place-add")
            }
            .padding(Theme.edge)
        }
        .background(Theme.page(scheme))
        .navigationTitle("Pickup places").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { t in PlaceEditor(name: t.name) }
    }
}

struct PlaceEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var name: String
    @State private var note = ""
    @State private var openOn = Array(repeating: false, count: 7)
    @State private var from = Array(repeating: 8 * 60, count: 7)
    @State private var to = Array(repeating: 20 * 60, count: 7)
    @State private var existing: String?
    private let days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    private let isNew: Bool
    init(name: String) { _name = State(initialValue: name); isNew = name.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    if isNew {
                        TextField("Name of the place", text: $name).textFieldStyle(.roundedBorder).accessibilityIdentifier("place-name")
                    } else {
                        Text(name).font(.headline)
                    }
                    ForEach(0..<7, id: \.self) { d in
                        HStack(spacing: 8) {
                            Toggle(days[d], isOn: $openOn[d]).font(.subheadline.weight(.semibold)).tint(Theme.collect)
                                .accessibilityIdentifier("place-open-\(d)")
                            if openOn[d] {
                                DatePicker("Opens", selection: time($from, d), displayedComponents: .hourAndMinute).labelsHidden()
                                    .accessibilityIdentifier("place-from-\(d)")
                                Text("–")
                                DatePicker("Closes", selection: time($to, d), displayedComponents: .hourAndMinute).labelsHidden()
                                    .accessibilityIdentifier("place-to-\(d)")
                            } else {
                                Spacer(); Text("Closed").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .padding(6).background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: 10))
                    }
                    Text("Note").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    TextField("e.g. parcel shelf by the checkouts", text: $note, axis: .vertical).lineLimit(2...4)
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("place-note")
                    if existing != nil {
                        Button("Remove this place", role: .destructive) { remove() }.accessibilityIdentifier("place-remove")
                    }
                }
                .padding(Theme.edge)
            }
            .background(Theme.page(scheme))
            .navigationTitle("Opening hours").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("place-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("place-save")
                }
            }
            .onAppear(perform: load)
        }
    }

    private func time(_ a: Binding<[Int]>, _ d: Int) -> Binding<Date> {
        Binding(get: { Calendar.current.date(byAdding: .minute, value: a.wrappedValue[d], to: Calendar.current.startOfDay(for: Date())) ?? Date() },
                set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); a.wrappedValue[d] = (c.hour ?? 0) * 60 + (c.minute ?? 0) })
    }
    private func load() {
        guard let p = store.data.place(name) else { return }
        existing = p.id; note = p.note
        for d in 0..<7 { if let h = PlaceHours.parse(p.hours[d]) { openOn[d] = true; from[d] = h.open; to[d] = h.close } }
    }
    private func save() {
        let hours = (0..<7).map { openOn[$0] && to[$0] > from[$0] ? PlaceHours.hours(from[$0], to[$0]) : "" }
        let n = name.trimmingCharacters(in: .whitespaces)
        store.update { d in
            if let i = d.places.firstIndex(where: { $0.id == existing || (existing == nil && Rules.nameKey($0.name) == Rules.nameKey(n) && !$0.isRemoved) }) {
                d.places[i].hours = hours; d.places[i].note = note; d.places[i].name = n; d.places[i].meta.modifiedAt = .stamp
                d.places[i].meta.deletedAt = nil
            } else {
                var p = PickupPlace(name: n); p.hours = hours; p.note = note; p.meta.modifiedAt = .stamp; d.places.append(p)
            }
        }
        dismiss()
    }
    private func remove() {
        store.update { d in
            if let i = d.places.firstIndex(where: { $0.id == existing }) { d.places[i].meta.deletedAt = .stamp; d.places[i].meta.modifiedAt = .stamp }
        }
        dismiss()
    }
}

// MARK: Away days

struct AwayDaysPage: View {
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var editing: AwayTarget?
    struct AwayTarget: Identifiable { var id: String }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gap) {
                Text("A parcel due, or to be collected, while you are away gets an airplane line on its card and page.")
                    .font(.footnote).foregroundStyle(.secondary)
                ForEach(store.data.liveAway.sorted { $0.from < $1.from }) { a in
                    Button { editing = AwayTarget(id: a.id) } label: {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "airplane", colour: Theme.timeline, size: 32)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(Words.dayMonth(a.from) + (a.to.isEmpty || a.to == a.from ? "" : " – " + Words.dayMonth(a.to)))
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                if !a.note.isEmpty { Text(a.note).font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        }
                        .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("away-row-\(a.id)")
                }
                Button { editing = AwayTarget(id: "") } label: { Label("Add away days", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(colour: Theme.timeline)).accessibilityIdentifier("away-add")
            }
            .padding(Theme.edge)
        }
        .background(Theme.page(scheme))
        .navigationTitle("Away days").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { t in AwayEditor(id: t.id) }
    }
}

struct AwayEditor: View {
    let id: String
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var from = Date()
    @State private var to = Date()
    @State private var note = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    DatePicker("From", selection: $from, displayedComponents: .date).font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("away-from")
                    DatePicker("To", selection: $to, in: from..., displayedComponents: .date).font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("away-to")
                    TextField("Note, e.g. Winter break", text: $note, axis: .vertical).lineLimit(1...3).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("away-note")
                    if !id.isEmpty { Button("Remove these days", role: .destructive) { remove() }.accessibilityIdentifier("away-remove") }
                }
                .padding(Theme.edge)
            }
            .background(Theme.page(scheme))
            .navigationTitle("Away days").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("away-cancel")
                }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.accessibilityIdentifier("away-save") }
            }
            .onAppear {
                if let a = store.data.away.first(where: { $0.id == id }) {
                    from = Day.date(a.from) ?? Date(); to = Day.date(a.to) ?? from; note = a.note
                }
            }
        }
    }
    private func save() {
        let f = Day.text(from), t = Day.text(max(to, from))
        store.update { d in
            if let i = d.away.firstIndex(where: { $0.id == id }) {
                d.away[i].from = f; d.away[i].to = t; d.away[i].note = note; d.away[i].meta.modifiedAt = .stamp
            } else {
                var a = AwayDays(from: f, to: t, note: note); a.meta.modifiedAt = .stamp; d.away.append(a)
            }
        }
        dismiss()
    }
    private func remove() {
        store.update { d in
            if let i = d.away.firstIndex(where: { $0.id == id }) { d.away[i].meta.deletedAt = .stamp; d.away[i].meta.modifiedAt = .stamp }
        }
        dismiss()
    }
}
