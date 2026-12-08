import Foundation

// Reading a mail file (.eml): what Mail on the Mac gives when a mail is dragged out, and what "Save as" or a share
// gives on the iPhone. Out come the HTML part (for the reader, with its own pictures put back in place of "cid:"
// links), the text part, the subject and sender, and the files attached (an invoice PDF is kept with the order).

public struct MailFile: Equatable, Sendable {
    public struct Part: Equatable, Sendable {
        public var name: String
        public var type: String
        public var data: Data
    }
    public var subject = ""
    public var from = ""
    public var date = ""
    public var html: String?
    public var text: String?
    /// Attached files with a name (PDFs, pictures that are not inside the mail's text).
    public var attachments: [Part] = []
}

public enum Mime {
    public static func parse(_ raw: Data) -> MailFile {
        let s = String(decoding: raw, as: UTF8.self).replacingOccurrences(of: "\r\n", with: "\n")
        var out = MailFile()
        var inline: [String: String] = [:]   // content-id → data: address
        walk(s, into: &out, inline: &inline)
        if var h = out.html {
            for (cid, url) in inline { h = h.replacingOccurrences(of: "cid:" + cid, with: url) }
            out.html = h
        }
        return out
    }

    /// Splits head and body at the first empty line.
    static func split(_ s: String) -> (head: [String: String], body: String) {
        let parts = s.components(separatedBy: "\n\n")
        let headText = parts.first ?? ""
        let body = parts.dropFirst().joined(separator: "\n\n")
        var head: [String: String] = [:]
        var last = ""
        for line in headText.components(separatedBy: "\n") {
            if line.first == " " || line.first == "\t", !last.isEmpty { head[last, default: ""] += " " + line.trimmingCharacters(in: .whitespaces); continue }
            guard let c = line.firstIndex(of: ":") else { continue }
            last = line[..<c].lowercased().trimmingCharacters(in: .whitespaces)
            head[last] = String(line[line.index(after: c)...]).trimmingCharacters(in: .whitespaces)
        }
        return (head, body)
    }

    /// A header's sub-value: `param("multipart/related; boundary=\"abc\"", "boundary")` → "abc".
    static func param(_ header: String, _ name: String) -> String? {
        for piece in header.components(separatedBy: ";").dropFirst() {
            let kv = piece.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            if kv.count == 2, kv[0].lowercased() == name.lowercased() || kv[0].lowercased() == name.lowercased() + "*" {
                var v = kv[1]
                if v.hasPrefix("\""), v.hasSuffix("\""), v.count >= 2 { v = String(v.dropFirst().dropLast()) }
                if let r = v.range(of: "''") { v = String(v[r.upperBound...]).removingPercentEncoding ?? v }
                return v
            }
        }
        return nil
    }

    private static func walk(_ s: String, into out: inout MailFile, inline: inout [String: String], top: Bool = true) {
        let (head, body) = split(s)
        if top {
            out.subject = words(head["subject"] ?? "")
            out.from = words(head["from"] ?? "")
            out.date = head["date"] ?? ""
        }
        let ctype = head["content-type"] ?? "text/plain"
        let type = ctype.components(separatedBy: ";")[0].trimmingCharacters(in: .whitespaces).lowercased()
        if type.hasPrefix("multipart/"), let b = param(ctype, "boundary") {
            let pieces = body.components(separatedBy: "--" + b)
            for p in pieces.dropFirst() {
                if p.hasPrefix("--") { break }
                walk(String(p.drop { $0 == "\n" }), into: &out, inline: &inline, top: false)
            }
            return
        }
        if type == "message/rfc822" { walk(body, into: &out, inline: &inline, top: false); return }
        let data = decode(body, encoding: (head["content-transfer-encoding"] ?? "").lowercased())
        let disposition = head["content-disposition"] ?? ""
        let filename = param(disposition, "filename") ?? param(ctype, "name")
        if type == "text/html", filename == nil, out.html == nil {
            out.html = text(data, charset: param(ctype, "charset")); return
        }
        if type == "text/plain", filename == nil, out.text == nil {
            out.text = text(data, charset: param(ctype, "charset")); return
        }
        if let cid = head["content-id"]?.trimmingCharacters(in: CharacterSet(charactersIn: "<> ")), type.hasPrefix("image/"), !disposition.lowercased().hasPrefix("attachment") {
            inline[cid] = "data:" + type + ";base64," + data.base64EncodedString()
            return
        }
        if let filename { out.attachments.append(.init(name: words(filename), type: type, data: data)) }
    }

    static func decode(_ body: String, encoding: String) -> Data {
        switch encoding {
        case "base64":
            return Data(base64Encoded: body.filter { !$0.isWhitespace }) ?? Data()
        case "quoted-printable":
            return quotedPrintable(body)
        default:
            return Data(body.utf8)
        }
    }

    static func quotedPrintable(_ s: String) -> Data {
        var out = Data()
        let bytes = Array(s.utf8)
        var i = 0
        func hex(_ b: UInt8) -> UInt8? {
            switch b { case 48...57: b - 48; case 65...70: b - 55; case 97...102: b - 87; default: nil }
        }
        while i < bytes.count {
            let b = bytes[i]
            if b == 61 /* = */ {
                if i + 1 < bytes.count, bytes[i + 1] == 10 { i += 2; continue }          // soft line break
                if i + 2 < bytes.count, let h = hex(bytes[i + 1]), let l = hex(bytes[i + 2]) { out.append(h << 4 | l); i += 3; continue }
            }
            out.append(b); i += 1
        }
        return out
    }

    static func text(_ data: Data, charset: String?) -> String {
        let cs = (charset ?? "utf-8").lowercased()
        let enc: String.Encoding = cs.contains("8859-1") || cs.contains("latin1") ? .isoLatin1
            : cs.contains("1252") ? .windowsCP1252 : cs.contains("8859-15") ? .isoLatin1 : .utf8
        return String(data: data, encoding: enc) ?? String(decoding: data, as: UTF8.self)
    }

    /// "=?UTF-8?Q?Ihre_Bestellung?=" → "Ihre Bestellung".
    public static func words(_ s: String) -> String {
        guard s.contains("=?") else { return s }
        var out = s
        let re = try! NSRegularExpression(pattern: "=\\?([^?]+)\\?([bBqQ])\\?([^?]*)\\?=")
        while let m = re.firstMatch(in: out, range: NSRange(out.startIndex..., in: out)) {
            let ns = out as NSString
            let cs = ns.substring(with: m.range(at: 1)), kind = ns.substring(with: m.range(at: 2)).lowercased(), payload = ns.substring(with: m.range(at: 3))
            let data = kind == "b" ? (Data(base64Encoded: payload) ?? Data()) : quotedPrintable(payload.replacingOccurrences(of: "_", with: " "))
            out = ns.replacingCharacters(in: m.range, with: text(data, charset: cs))
        }
        return out.replacingOccurrences(of: "?= =?", with: "")
    }
}
