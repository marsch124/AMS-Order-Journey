import Foundation
import JourneyCore

/// Papers kept with an order or a thing (invoice, receipt, return label, manual, photos): each a file of its own
/// in the folder "Files" beside the orders file, so they sync through iCloud with everything else.
extension Store {
    var filesURL: URL {
        let u = home.appendingPathComponent("Files")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    /// Keeps the bytes as a new file and returns its name.
    func keepFile(_ data: Data, ext: String) -> String? {
        let name = UUID().uuidString.prefix(12).lowercased() + "." + (ext.isEmpty ? "bin" : ext.lowercased())
        do { try data.write(to: filesURL.appendingPathComponent(name), options: .atomic); return name } catch { return nil }
    }
    func fileURL(_ name: String) -> URL? {
        guard !name.isEmpty else { return nil }
        let u = filesURL.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: u.path) { try? FileManager.default.startDownloadingUbiquitousItem(at: u) }
        return u
    }
    /// Adds a paper to an order.
    func attach(_ data: Data, ext: String, kind: Attachment.Kind, name: String, to orderID: String) -> Attachment? {
        guard let file = keepFile(data, ext: ext) else { return nil }
        let a = Attachment(kind: kind, name: name, file: file)
        change(orderID) { $0.files.append(a) }
        return a
    }
}
