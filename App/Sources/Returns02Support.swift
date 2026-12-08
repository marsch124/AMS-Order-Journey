import SwiftUI
import MessageUI
import WebKit
import UIKit
import JourneyCore

// 0.2 returns lane: the small platform helpers — a mail draft (or the share sheet where no mail account is set up,
// as on the Mac), printing a label, a camera, copying text, a picture shown big.

/// A ready-made mail waiting to be shown. `onSent` runs only when it really went (or was shared).
struct MailDraft02: Identifiable {
    let id = UUID()
    var to: String
    var subject: String
    var body: String
    var onSent: () -> Void
}

extension View {
    /// Shows the mail draft: the mail composer where an account exists, else the share sheet with the text.
    func returns02Mail(_ draft: Binding<MailDraft02?>) -> some View {
        sheet(item: draft) { d in
            if MFMailComposeViewController.canSendMail() {
                MailComposer02(draft: d).ignoresSafeArea()
            } else {
                ShareSheet02(items: [(d.to.isEmpty ? "" : "To: \(d.to)\n") + "Subject: \(d.subject)\n\n\(d.body)"], onDone: d.onSent)
                    .presentationDetents([.medium, .large])
            }
        }
    }
}

private struct MailComposer02: UIViewControllerRepresentable {
    let draft: MailDraft02
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let c = MFMailComposeViewController()
        c.mailComposeDelegate = context.coordinator
        if !draft.to.isEmpty { c.setToRecipients([draft.to]) }
        c.setSubject(draft.subject); c.setMessageBody(draft.body, isHTML: false)
        return c
    }
    func updateUIViewController(_ vc: MFMailComposeViewController, context: Context) {}
    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let parent: MailComposer02
        init(_ p: MailComposer02) { parent = p }
        func mailComposeController(_ c: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            if result == .sent { parent.draft.onSent() }
            parent.dismiss()
        }
    }
}

struct ShareSheet02: UIViewControllerRepresentable {
    let items: [Any]
    var onDone: () -> Void = {}
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let c = UIActivityViewController(activityItems: items, applicationActivities: nil)
        c.completionWithItemsHandler = { _, completed, _, _ in if completed { onDone() } }
        return c
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

/// Prints a return label: a kept file (PDF or picture) or a link (a PDF or a web page).
@MainActor enum Print02 {
    private static var holder: PageHolder?

    static func file(_ url: URL, title: String) {
        guard UIPrintInteractionController.canPrint(url) else { return }
        let c = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo(); info.outputType = .general; info.jobName = title
        c.printInfo = info; c.printingItem = url
        c.present(animated: true)
    }
    static func link(_ link: URL, title: String) {
        Task {
            if let (data, _) = try? await URLSession.shared.data(from: link),
               data.starts(with: Array("%PDF".utf8)) || UIImage(data: data) != nil {
                let c = UIPrintInteractionController.shared
                let info = UIPrintInfo.printInfo(); info.outputType = .general; info.jobName = title
                c.printInfo = info; c.printingItem = data
                c.present(animated: true)
            } else {
                let h = PageHolder(title: title); holder = h; h.load(link)
            }
        }
    }
    /// Loads a web page and prints it once it has loaded.
    private final class PageHolder: NSObject, WKNavigationDelegate {
        let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 600, height: 800))
        let title: String
        init(title: String) { self.title = title; super.init(); web.navigationDelegate = self }
        func load(_ u: URL) { web.load(URLRequest(url: u)) }
        func webView(_ w: WKWebView, didFinish navigation: WKNavigation!) {
            let c = UIPrintInteractionController.shared
            let info = UIPrintInfo.printInfo(); info.outputType = .general; info.jobName = title
            c.printInfo = info; c.printFormatter = w.viewPrintFormatter()
            c.present(animated: true) { _, _, _ in Print02.holder = nil }
        }
    }
}

/// The camera for a photo of the packed parcel (not on the Mac, where there is none to use).
struct CameraPicker02: UIViewControllerRepresentable {
    var onPicked: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    static var available: Bool { !ProcessInfo.processInfo.isiOSAppOnMac && UIImagePickerController.isSourceTypeAvailable(.camera) }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController(); p.sourceType = .camera; p.delegate = context.coordinator; return p
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker02
        init(_ p: CameraPicker02) { parent = p }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage, let d = img.jpegData(compressionQuality: 0.8) { parent.onPicked(d) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { parent.dismiss() }
    }
}

/// A kept picture: small, and big on a tap.
struct KeptPhoto02: View {
    let file: String
    var size: CGFloat = 64
    var identifier = "photo"
    @EnvironmentObject var store: Store
    @State private var big = false
    var body: some View {
        if let u = store.fileURL(file), let img = UIImage(contentsOfFile: u.path) {
            Button { big = true } label: {
                Image(uiImage: img).resizable().scaledToFill().frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain).accessibilityLabel("Show the photo bigger").accessibilityIdentifier(identifier)
            .sheet(isPresented: $big) {
                NavigationStack {
                    Image(uiImage: img).resizable().scaledToFit().padding()
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { big = false }.keyboardShortcut(.escape, modifiers: []) } }
                        .navigationBarTitleDisplayMode(.inline)
                }
            }
        } else {
            Text("The photo is not on this device yet.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

func returns02Copy(_ text: String) { UIPasteboard.general.string = text }
