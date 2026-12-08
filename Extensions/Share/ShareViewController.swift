import UIKit
import UniformTypeIdentifiers

/// Share from a shop's web page → Order Journey (0.2, pick 6). `PagePeek.js` reads the page (JSON-LD Product / Open
/// Graph); this saves it for the app through `Handoff.put` and shows a tiny sheet. The app opens the new-order editor
/// prefilled the next time it comes to the front.
final class ShareViewController: UIViewController {
    private let coral = UIColor(red: 0xE0 / 255, green: 0x49 / 255, blue: 0x2C / 255, alpha: 1)
    private let message = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        buildCard()
        Task { await save() }
    }

    private func buildCard() {
        let card = UIView()
        card.backgroundColor = .secondarySystemBackground
        card.layer.cornerRadius = 16
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)
        let icon = UIImageView(image: UIImage(systemName: "shippingbox.fill"))
        icon.tintColor = coral; icon.contentMode = .scaleAspectFit
        icon.setContentHuggingPriority(.required, for: .horizontal)
        message.text = "Added to Order Journey — open the app to finish"
        message.font = .preferredFont(forTextStyle: .subheadline); message.numberOfLines = 0
        message.adjustsFontForContentSizeCategory = true
        let done = UIButton(type: .system)
        var cfg = UIButton.Configuration.filled()
        cfg.title = "Done"; cfg.baseBackgroundColor = coral; cfg.baseForegroundColor = .white
        cfg.cornerStyle = .large; cfg.buttonSize = .small
        done.configuration = cfg
        done.accessibilityIdentifier = "share-done"
        done.addAction(UIAction { [weak self] _ in self?.finish() }, for: .touchUpInside)
        let row = UIStackView(arrangedSubviews: [icon, message, done])
        row.axis = .horizontal; row.spacing = 10; row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)
        NSLayoutConstraint.activate([
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            icon.widthAnchor.constraint(equalToConstant: 28),
        ])
    }

    private func save() async {
        var page = Handoff.Page(url: "", title: "")
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        for item in items {
            for p in item.attachments ?? [] {
                if p.hasItemConformingToTypeIdentifier(UTType.propertyList.identifier),
                   let raw = try? await p.loadItem(forTypeIdentifier: UTType.propertyList.identifier),
                   let dict = raw as? [String: Any], let r = dict[NSExtensionJavaScriptPreprocessingResultsKey] as? [String: Any] {
                    func s(_ k: String) -> String { (r[k] as? String) ?? "" }
                    page.url = s("url"); page.title = s("title"); page.name = s("name"); page.price = s("price")
                    page.currency = s("currency"); page.image = s("image"); page.shop = s("shop")
                } else if page.url.isEmpty, p.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                          let u = try? await p.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL {
                    page.url = u.absoluteString
                }
            }
        }
        if page.url.isEmpty && page.title.isEmpty {
            await MainActor.run { message.text = "Nothing to add from this page." }
        } else {
            Handoff.put(page)
        }
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        await MainActor.run { finish() }
    }

    private func finish() { extensionContext?.completeRequest(returningItems: nil) }
}
