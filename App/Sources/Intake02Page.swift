import SwiftUI
import JourneyCore

// Pick 6: a shop page shared from Safari lands here through `Handoff`. One page at a time opens the new-order editor,
// prefilled (shop, one thing with name and picture address, the price as total).

extension IntakeFlow {
    private static let queueKey = "intake02.pages"
    private static var queue: [Handoff.Page] {
        get { (UserDefaults.standard.data(forKey: queueKey)).flatMap { try? JSONDecoder().decode([Handoff.Page].self, from: $0) } ?? [] }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: queueKey) }
    }

    /// Takes what the Share extension left (so it is gone from the keychain) and keeps it in a small waiting list.
    static func takePages() {
        guard !Store.isDemo, !Store.isUITesting else { return }
        let new = Handoff.take()
        if !new.isEmpty { queue += new }
        nextPage()
    }

    /// Opens the editor for the next waiting page, when no editor is open.
    static func nextPage() {
        guard let ui, ui.draft == nil, !queue.isEmpty else { return }
        var q = queue
        let p = q.removeFirst()
        queue = q
        ui.tab = .orders
        ui.draft = Draft(order: order(for: p), isNew: true)
    }

    static func order(for p: Handoff.Page) -> Order {
        IntakeRules.order(shop: p.shop, name: p.name.isEmpty ? p.title : p.name, price: p.price, currency: p.currency, image: p.image, url: p.url)
    }
}
