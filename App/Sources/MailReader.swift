import Foundation
import WebKit
import UIKit
import Vision
import JourneyCore

/// What the reader made of a mail.
struct ReadResult {
    var order: Order
    /// PackTrack's sentence "I read the mail and found …", as plain text with **bold**.
    var note: String
    /// "Not found: …" part, shown in red.
    var missed: String
    /// A delivery-time estimate the mail gave ("1–3 working days"), offered with "Use it".
    var lead: (from: String, to: String, words: String)?
    /// Files attached to the mail (an invoice PDF), kept with the order on Save.
    var attachments: [MailFile.Part] = []
}

/// Runs AMS PackTrack's own mail reader (Resources/Reader/reader.js, unchanged) in a hidden web view.
@MainActor
final class MailReader: NSObject, WKNavigationDelegate {
    static let shared = MailReader()
    private var web: WKWebView?
    private var ready: CheckedContinuation<Void, Never>?
    private var isReady = false

    private func load() async {
        if isReady { return }
        if web == nil {
            let w = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
            w.navigationDelegate = self
            web = w
            // The reader sits in the "Reader" folder of the app (a folder reference), so look there too.
            if let url = Bundle.main.url(forResource: "reader", withExtension: "html", subdirectory: "Reader")
                ?? Bundle.main.url(forResource: "reader", withExtension: "html") {
                w.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
            } else { web = nil; return }   // no reader in the app: read() returns nil instead of waiting for ever
        }
        await withCheckedContinuation { c in ready = c }
    }
    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Task { @MainActor in self.isReady = true; self.ready?.resume(); self.ready = nil }
    }

    /// Reads a mail given as HTML (best: carries the pictures) and/or plain text.
    func read(html: String?, text: String?) async -> ReadResult? {
        await load()
        guard isReady, let web else { return nil }
        let js = "return window.OJReader.read(h, t);"
        guard let out = try? await web.callAsyncJavaScript(js, arguments: ["h": html ?? NSNull(), "t": text ?? NSNull()], contentWorld: .page) as? String,
              let bytes = out.data(using: .utf8),
              let raw = try? JSONDecoder.app.decode(JSONValue.self, from: bytes), case .object(let f) = raw,
              let orderRaw = f["order"], var order = orderRaw.decoded(Order.self) else { return nil }
        order.meta = Meta()
        // New fields from what PackTrack only wrote into the note.
        if let m = order.note.range(of: #"Pickup code ([A-Z0-9]{3,12})"#, options: .regularExpression) {
            order.pickupCode = String(order.note[m]).replacingOccurrences(of: "Pickup code ", with: "")
        }
        if case .object(let found)? = f["found"], case .bool(true)? = found["collectBy"] { order.collectBy = order.due }
        var note = "", missed = ""
        if case .string(let html)? = f["note"] {
            let parts = html.components(separatedBy: #"<span class="miss">"#)
            note = Self.plain(parts[0])
            if parts.count > 1 { missed = Self.plain(parts[1].replacingOccurrences(of: "</span>", with: "")) }
        }
        var lead: (String, String, String)?
        if case .object(let l)? = f["lead"], case .string(let a)? = l["from"], case .string(let b)? = l["to"], case .string(let w)? = l["words"] {
            lead = (a, b, w)
        }
        return ReadResult(order: order, note: note, missed: missed, lead: lead)
    }

    /// "<b>2 items</b> found" → "**2 items** found".
    static func plain(_ html: String) -> String {
        html.replacingOccurrences(of: "<b>", with: "**").replacingOccurrences(of: "</b>", with: "**")
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Where a mail comes from: the clipboard, a mail file, a dropped file, a photo of a receipt or label.
enum MailInput {
    /// What the clipboard holds, best first: HTML (carries the pictures), a web archive (Mail on the Mac), rich text, text.
    @MainActor
    static func fromClipboard() -> (html: String?, text: String?) {
        let pb = UIPasteboard.general
        if let d = pb.data(forPasteboardType: "Apple Web Archive pasteboard type") ?? pb.data(forPasteboardType: "com.apple.webarchive"),
           let html = webArchiveHTML(d) { return (html, pb.string) }
        if let d = pb.data(forPasteboardType: "public.html"), let html = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) {
            return (html, pb.string)
        }
        for type in ["public.rtfd", "com.apple.flat-rtfd", "public.rtf"] {
            if let d = pb.data(forPasteboardType: type),
               let a = try? NSAttributedString(data: d, options: [:], documentAttributes: nil),
               let h = try? a.data(from: NSRange(location: 0, length: a.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.html]),
               let html = String(data: h, encoding: .utf8) { return (html, a.string) }
        }
        return (nil, pb.string)
    }

    /// The main page of a web archive (what Mail puts on the clipboard on the Mac).
    static func webArchiveHTML(_ data: Data) -> String? {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let main = plist["WebMainResource"] as? [String: Any], let d = main["WebResourceData"] as? Data else { return nil }
        let enc = (main["WebResourceTextEncodingName"] as? String)?.lowercased() ?? "utf-8"
        return String(data: d, encoding: enc.contains("8859") || enc.contains("latin") ? .isoLatin1 : .utf8)
    }

    /// A file handed to the app: .eml (a mail), .html, .txt, .webarchive, or a picture (read with Live Text).
    static func fromFile(_ url: URL) async -> (html: String?, text: String?, attachments: [MailFile.Part])? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        switch url.pathExtension.lowercased() {
        case "eml", "emlx", "mbox", "msg":
            var d = data
            // .emlx starts with a byte count line.
            if url.pathExtension.lowercased() == "emlx", let nl = d.firstIndex(of: 10) { d = d.subdata(in: (nl + 1)..<d.endIndex) }
            let m = Mime.parse(d)
            var text = m.text
            if !m.from.isEmpty { text = "From: \(m.from)\n" + (text ?? "") }
            return (m.html, text, m.attachments)
        case "html", "htm":
            return (String(decoding: data, as: UTF8.self), nil, [])
        case "webarchive":
            return (webArchiveHTML(data), nil, [])
        case "jpg", "jpeg", "png", "heic":
            guard let img = UIImage(data: data) else { return nil }
            return (nil, await LiveText.read(img), [])
        default:
            return (nil, String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1), [])
        }
    }
}

/// Reads the words on a photo (a receipt, a parcel label) on the device itself.
enum LiveText {
    static func read(_ image: UIImage) async -> String {
        guard let cg = image.cgImage else { return "" }
        return await withCheckedContinuation { c in
            let req = VNRecognizeTextRequest { r, _ in
                let lines = (r.results as? [VNRecognizedTextObservation])?.compactMap { $0.topCandidates(1).first?.string } ?? []
                c.resume(returning: lines.joined(separator: "\n"))
            }
            req.recognitionLevel = .accurate
            req.recognitionLanguages = ["de-DE", "sv-SE", "en-GB"]
            req.usesLanguageCorrection = true
            DispatchQueue.global(qos: .userInitiated).async {
                do { try VNImageRequestHandler(cgImage: cg, orientation: .up).perform([req]) } catch { c.resume(returning: "") }
            }
        }
    }
}

/// Pictures: the shop's pictures are fetched and kept small inside the order (no CORS limit in a native app, so
/// Amazon pictures now show offline too); your own photos become files.
enum Pictures {
    /// A picture made small (longest side `side`) as "data:image/jpeg;base64,…", as PackTrack kept them.
    static func dataURL(_ image: UIImage, side: CGFloat = 240) -> String? {
        let scale = min(1, side / max(image.size.width, image.size.height))
        let size = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1; fmt.opaque = true
        let small = UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return small.jpegData(compressionQuality: 0.82).map { "data:image/jpeg;base64," + $0.base64EncodedString() }
    }
    /// Fetches every web picture of the order and keeps it inside the order. A picture that cannot be fetched keeps
    /// its web address (as before). At most 12 things, 7 seconds in all.
    static func keepOffline(_ order: Order) async -> Order {
        var o = order
        await withTaskGroup(of: (Int, String?).self) { group in
            for (n, i) in o.items.enumerated().prefix(12) where i.img.hasPrefix("http") {
                group.addTask {
                    guard let url = URL(string: i.img) else { return (n, nil) }
                    var req = URLRequest(url: url); req.timeoutInterval = 7
                    guard let (d, _) = try? await URLSession.shared.data(for: req), let img = UIImage(data: d) else { return (n, nil) }
                    return (n, dataURL(img))
                }
            }
            for await (n, url) in group { if let url { o.items[n].img = url } }
        }
        return o
    }
    /// A picture from "data:" or a web address, for drawing.
    static func image(_ src: String) -> UIImage? {
        guard src.hasPrefix("data:"), let comma = src.firstIndex(of: ",") else { return nil }
        return Data(base64Encoded: String(src[src.index(after: comma)...])).flatMap(UIImage.init(data:))
    }
}
