import Foundation
import Security

/// A small note the Share extension leaves for the app (0.2, pick 6): the web page someone shared from a shop.
/// Kept in the app's own keychain group (no App Group needed; see the extension's entitlements). A few KB only.
enum Handoff {
    static let service = "com.schabbauer.AMSOrderJourney.handoff"
    static let group = "D24ENP83QQ.com.schabbauer.AMSOrderJourney"

    struct Page: Codable, Equatable {
        var url: String
        var title: String
        /// What the page itself says (JSON-LD / Open Graph): name, price, currency, picture address. "" when not found.
        var name = ""
        var price = ""
        var currency = ""
        var image = ""
        var shop = ""
        var at = Date()
    }

    /// The extension adds a page; the app takes them all (and so removes them) when it comes to the front.
    static func put(_ page: Page) {
        var list = peek(); list.append(page)
        guard let data = try? JSONEncoder().encode(Array(list.suffix(10))) else { return }
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccessGroup as String: group, kSecAttrAccount as String: "pages"]
        SecItemDelete(q as CFDictionary)
        var add = q; add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }
    static func peek() -> [Page] {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccessGroup as String: group, kSecAttrAccount as String: "pages",
                                kSecReturnData as String: true]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return [] }
        return (try? JSONDecoder().decode([Page].self, from: d)) ?? []
    }
    static func take() -> [Page] {
        let list = peek()
        if !list.isEmpty {
            SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                           kSecAttrAccessGroup as String: group, kSecAttrAccount as String: "pages"] as CFDictionary)
        }
        return list
    }
}
