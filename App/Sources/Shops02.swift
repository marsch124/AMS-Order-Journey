import SwiftUI
import JourneyCore

// 0.2 returns lane (pick 32): what the owner keeps about a shop — return address, days to return, return rules,
// mail address — plus what the orders already tell (orders, returns). Settings → Shops, and from an order page.

/// Settings row → the list of shops.
struct ShopsLink02: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        NavigationLink { ShopsList02() } label: {
            HStack(spacing: 8) {
                IconBadge(symbol: "building.2.fill", colour: Theme.returns, size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Shops").font(.body.weight(.semibold)).foregroundStyle(.primary)
                    Text("Return address, days to return, rules, mail address").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(.tertiary)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("settings-shops")
    }
}

/// Every shop: the ones kept, then the ones only seen on orders.
struct ShopsList02: View {
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var open: String?

    var body: some View {
        let names = Returns02.shopNames(store.data)
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gap) {
                Text("Tap a shop to keep its return address, days and rules. They are offered when you send something back.")
                    .font(.caption).foregroundStyle(.secondary)
                if names.isEmpty {
                    Text("No shops yet. They appear here as you add orders.").font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("shops-none")
                }
                ForEach(names, id: \.self) { n in
                    let info = store.data.shopInfo(n), f = Returns02.shopFacts(store.data, shop: n)
                    Button { open = n } label: {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "building.2.fill", colour: Theme.returns, size: 32)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(n).font(.subheadline.weight(.bold)).foregroundStyle(.primary)
                                Text(summary(info, f)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(.tertiary)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("shop-row-\(Rules.nameKey(n))")
                }
            }
            .padding(Theme.edge)
        }
        .background(Theme.page(scheme))
        .navigationTitle("Shops").navigationBarTitleDisplayMode(.inline)
        .sheet(item: Binding(get: { open.map { ShopRef02(name: $0) } }, set: { open = $0?.name })) { ShopSheet02(name: $0.name) }
        .accessibilityIdentifier("shops-list")
    }
    private func summary(_ info: ShopInfo?, _ f: (orders: Int, returns: Int)) -> String {
        var p = ["\(f.orders) order" + (f.orders == 1 ? "" : "s")]
        if f.returns > 0 { p.append("\(f.returns) return" + (f.returns == 1 ? "" : "s")) }
        if let d = info?.returnDays, !d.isEmpty { p.append("\(d) days to return") }
        if info == nil { p.append("nothing kept yet") }
        return p.joined(separator: " · ")
    }
}

struct ShopRef02: Identifiable { var id: String { name }; let name: String }

/// On an order page: the shop's name, tap it for its page.
struct ShopLink02: View {
    let shop: String
    @Environment(\.colorScheme) private var scheme
    @State private var open = false
    var body: some View {
        if !shop.isEmpty {
            Button { open = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "building.2.fill").foregroundStyle(Theme.ink(Theme.returns, scheme))
                    Text(shop).font(.subheadline.weight(.bold)).foregroundStyle(.primary)
                    Text("Shop page").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(.tertiary)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("order-shop-link")
            .sheet(isPresented: $open) { ShopSheet02(name: shop) }
        }
    }
}

/// One shop's page: Cancel and Save. The kept record is created the first time something is typed.
struct ShopSheet02: View {
    let name: String
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var address = ""
    @State private var days = ""
    @State private var rules = ""
    @State private var email = ""
    @State private var copied = false
    @State private var loaded = false
    static let dayChoices = ["", "7", "14", "15", "21", "28", "30", "45", "60", "90", "100"]

    var body: some View {
        let f = Returns02.shopFacts(store.data, shop: name)
        NavigationStack {
            Form {
                Section("What the orders say") {
                    row("Orders", "\(f.orders)", "cart.fill", Theme.orders)
                    row("Returns", "\(f.returns)", "arrow.uturn.backward.circle.fill", Theme.returns)
                }
                Section("Return address") {
                    TextEditor(text: $address).frame(minHeight: 70).accessibilityIdentifier("shop-address")
                    if !address.isEmpty {
                        Button { returns02Copy(address); copied = true } label: {
                            Label(copied ? "Copied" : "Copy the address", systemImage: copied ? "checkmark" : "doc.on.doc.fill")
                        }.accessibilityIdentifier("shop-copy-address")
                    }
                }
                Section {
                    Picker("Days to return", selection: $days) {
                        ForEach(options, id: \.self) { Text($0.isEmpty ? "Not known" : "\($0) days").tag($0) }
                    }.accessibilityIdentifier("shop-days")
                    HStack(spacing: 8) {
                        IconBadge(symbol: "envelope.fill", colour: Theme.returns, size: 30)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Mail address").font(.caption).foregroundStyle(.secondary)
                            TextField("For a late parcel or a missing refund", text: $email)
                                .textInputAutocapitalization(.never).keyboardType(.emailAddress).autocorrectionDisabled()
                                .accessibilityIdentifier("shop-email")
                        }
                    }
                } footer: { Text("The return-by day is offered from these days when you send something back.") }
                Section("Return rules") {
                    TextEditor(text: $rules).frame(minHeight: 70).accessibilityIdentifier("shop-rules")
                }
                if store.data.shopInfo(name) != nil {
                    Section { Button("Remove what is kept about \(name)", role: .destructive, action: removeInfo).accessibilityIdentifier("shop-remove") }
                }
            }
            .navigationTitle(name.isEmpty ? "Shop" : name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.escape, modifiers: []).accessibilityIdentifier("shop-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).accessibilityIdentifier("shop-save") }
            }
            .onAppear(perform: load)
        }
    }

    private var options: [String] { Self.dayChoices.contains(days) ? Self.dayChoices : Self.dayChoices + [days] }
    private func row(_ t: String, _ v: String, _ s: String, _ c: Color) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: s, colour: c, size: 30)
            Text(t).font(.subheadline); Spacer(); Text(v).font(.subheadline.weight(.bold)).monospacedDigit()
        }
    }
    private func load() {
        guard !loaded else { return }; loaded = true
        if let s = store.data.shopInfo(name) { address = s.returnAddress; days = s.returnDays; rules = s.returnRules; email = s.email }
    }
    private func save() {
        let key = Rules.nameKey(name)
        let a = address.trimmingCharacters(in: .whitespacesAndNewlines), r = rules.trimmingCharacters(in: .whitespacesAndNewlines)
        let m = email.trimmingCharacters(in: .whitespaces)
        store.update { d in
            if let i = d.shops.firstIndex(where: { !$0.isRemoved && Rules.nameKey($0.name) == key }) {
                d.shops[i].returnAddress = a; d.shops[i].returnDays = days; d.shops[i].returnRules = r; d.shops[i].email = m
                d.shops[i].meta.modifiedAt = .stamp
            } else if !(a.isEmpty && days.isEmpty && r.isEmpty && m.isEmpty) {
                var s = ShopInfo(name: name)
                s.returnAddress = a; s.returnDays = days; s.returnRules = r; s.email = m
                d.shops.append(s)
            }
        }
        dismiss()
    }
    private func removeInfo() {
        let key = Rules.nameKey(name)
        store.update { d in
            for i in d.shops.indices where !d.shops[i].isRemoved && Rules.nameKey(d.shops[i].name) == key {
                let now = Date.stamp; d.shops[i].meta.deletedAt = now; d.shops[i].meta.modifiedAt = now
            }
        }
        dismiss()
    }
}
