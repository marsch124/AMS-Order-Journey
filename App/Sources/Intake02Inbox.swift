import SwiftUI
import UniformTypeIdentifiers
import JourneyCore

// Pick 2: a Mail rule on the Mac drops each order mail as an .eml into the folder "Inbox" inside the app's iCloud
// folder ("AMS Order Journey" in iCloud Drive). When the app comes to the front it reads each one like a pasted mail
// (added, or folded into its order) and moves it to "Inbox/Read". A file it cannot read goes to "Inbox/Not read".

extension IntakeFlow {
    static func inboxURL(_ store: Store) -> URL { store.home.appendingPathComponent("Inbox") }

    nonisolated private static func coordinatedData(_ url: URL) -> Data? {
        var err: NSError?; var out: Data?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in out = try? Data(contentsOf: u) }
        return err == nil ? out : nil
    }
    nonisolated private static func coordinatedMove(_ from: URL, toFolder folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var to = folder.appendingPathComponent(from.lastPathComponent)
        if FileManager.default.fileExists(atPath: to.path) {
            to = folder.appendingPathComponent(to.deletingPathExtension().lastPathComponent + "-" + UUID().uuidString.prefix(6) + "." + to.pathExtension)
        }
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: from, options: .forMoving, writingItemAt: to, options: .forReplacing, error: &err) { s, d in
            try? FileManager.default.moveItem(at: s, to: d)
        }
    }

    private static var sweeping = false

    /// How many mails wait in the Inbox (also those iCloud has not downloaded yet).
    static func waiting() -> Int {
        guard let store else { return 0 }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: inboxURL(store).path)) ?? []
        return names.filter { $0.lowercased().hasSuffix(".eml") || $0.lowercased().hasSuffix(".eml.icloud") }.count
    }

    /// Reads every mail in the Inbox. Waits (up to 30 s) until the store has read its file. Returns a line for the person.
    @discardableResult
    static func sweep(manual: Bool) async -> String {
        guard let store, let ui, !sweeping, !Store.isDemo, !Store.isUITesting else { return "" }
        sweeping = true; defer { sweeping = false }
        var tries = 0
        while store.fileState != .ready, tries < 30 { try? await Task.sleep(nanoseconds: 1_000_000_000); tries += 1 }
        guard store.fileState == .ready, !store.needsUpdate else { return manual ? "The orders file is not ready yet." : "" }
        let inbox = inboxURL(store), fm = FileManager.default
        try? fm.createDirectory(at: inbox.appendingPathComponent("Read"), withIntermediateDirectories: true)
        let names = (try? fm.contentsOfDirectory(atPath: inbox.path)) ?? []
        var files: [URL] = []
        var downloading = 0
        for n in names {
            let l = n.lowercased()
            if l.hasSuffix(".eml") || l.hasSuffix(".emlx") { files.append(inbox.appendingPathComponent(n)) }
            else if l.hasPrefix("."), l.hasSuffix(".eml.icloud") {
                // Still in the cloud: ask for it; the next time the app comes to the front reads it.
                let real = String(n.dropFirst().dropLast(".icloud".count))
                try? fm.startDownloadingUbiquitousItem(at: inbox.appendingPathComponent(real)); downloading += 1
            }
        }
        guard !files.isEmpty else { return manual ? (downloading > 0 ? "\(downloading) mail\(downloading == 1 ? " is" : "s are") still coming from iCloud." : "The Inbox is empty.") : "" }
        var reads: [ReadResult] = []
        var readFiles: [URL] = []
        var notRead = 0
        for f in files {
            let data = await Task.detached { coordinatedData(f) }.value
            // Not readable yet (still coming from iCloud, or being written): left where it is for the next look.
            guard let data else { continue }
            var got: Source?
            do {
                let tmp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + f.pathExtension)
                try? data.write(to: tmp)
                got = await MailInput.fromFile(tmp)
                try? fm.removeItem(at: tmp)
            }
            let batch = got.map { g in [g] } ?? []
            let result = await read(batch)
            if var r = result.reads.first {
                // One id per mail (from its bytes, never its file name): the iPhone and the Mac reading the same mail make
                // the same order, while a different mail that happens to have the same file name stays a mail of its own.
                r.order.id = "o_mail_" + String(Store.sha256(data).prefix(24))
                reads.append(r); readFiles.append(f)
            } else {
                notRead += 1
                await Task.detached { coordinatedMove(f, toFolder: inbox.appendingPathComponent("Not read")) }.value
            }
        }
        let s = await commit(reads)
        // Moved to Read only once the orders are stored, so a stop in between never loses a mail.
        for f in readFiles { await Task.detached { coordinatedMove(f, toFolder: inbox.appendingPathComponent("Read")) }.value }
        var line = s.line
        if notRead > 0 { line += (line.isEmpty ? "" : ", ") + "\(notRead) could not be read (in Inbox › Not read)" }
        if !line.isEmpty { ui.say("Mail rule: " + line, colour: Theme.orders) }
        return line
    }

    /// The AppleScript the Mail rule runs: saves each message's source as an .eml into the Inbox (or, run by hand,
    /// the messages selected in Mail).
    static let mailRuleScript = #"""
    -- AMS Order Journey: hands order mails to the app.
    -- As a Mail rule action ("Run AppleScript"), or run by hand with mails selected in Mail.
    property inboxPath : (POSIX path of (path to home folder)) & "Library/Mobile Documents/iCloud~com~schabbauer~AMSOrderJourney/Documents/Inbox/"

    on saveMessages(theMessages)
    	do shell script "mkdir -p " & quoted form of inboxPath
    	repeat with m in theMessages
    		set filePath to inboxPath & "mail-" & (do shell script "uuidgen") & ".eml"
    		try
    			set theSource to source of m
    			set fh to open for access POSIX file filePath with write permission
    			set eof of fh to 0
    			write theSource to fh as «class utf8»
    			close access fh
    		on error
    			try
    				close access POSIX file filePath
    			end try
    		end try
    	end repeat
    end saveMessages

    using terms from application "Mail"
    	on perform mail action with messages theMessages for rule theRule
    		my saveMessages(theMessages)
    	end perform mail action with messages
    end using terms from

    on run
    	tell application "Mail" to set theMessages to selection
    	my saveMessages(theMessages)
    end run
    """#
}

/// A text file to save (the Mail rule script).
struct ScriptDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    static var writableContentTypes: [UTType] { [UTType(filenameExtension: "applescript") ?? .plainText, .plainText] }
    var text: String
    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws { text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(text.utf8)) }
}

extension SettingsScreen {
    /// Pick 2's row in Settings.
    @ViewBuilder var intake02Section: some View { MailRuleCard() }
}

/// "Mail rule on the Mac": three lines on how to set it, the script to save, and a button to read the Inbox now.
struct MailRuleCard: View {
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme
    @State private var export = false
    @State private var waiting = 0
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                IconBadge(symbol: "envelope.badge.fill", colour: Theme.orders, size: 30)
                Text("Mail rule on the Mac").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.orders, scheme))
                Spacer()
            }
            .padding(.top, 6).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("1  Save the script and put it where Mail can run it.")
                    Text("2  Mail › Settings › Rules › Add Rule: for your shops' mails, Run AppleScript.")
                    Text("3  Each mail then lands in iCloud Drive › AMS Order Journey › Inbox and is read when you open this app.")
                }
                .font(.caption).foregroundStyle(.secondary)
                .accessibilityIdentifier("mailrule-lines")
                Button { export = true } label: { Label("Save the script…", systemImage: "square.and.arrow.down.fill") }
                    .buttonStyle(MainButtonStyle(colour: Theme.orders)).accessibilityIdentifier("mailrule-save-script")
                Button {
                    busy = true
                    Task {
                        let line = await IntakeFlow.sweep(manual: true)
                        if !line.isEmpty { ui.say(line, colour: Theme.orders) }
                        waiting = IntakeFlow.waiting(); busy = false
                    }
                } label: {
                    Label(waiting > 0 ? "Read the Inbox now (\(waiting) waiting)" : "Read the Inbox now", systemImage: "tray.and.arrow.down.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.orders, scheme))
                }
                .disabled(busy).accessibilityIdentifier("mailrule-read-now")
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        }
        .onAppear { waiting = IntakeFlow.waiting() }
        .fileExporter(isPresented: $export, document: ScriptDocument(text: IntakeFlow.mailRuleScript),
                      contentType: UTType(filenameExtension: "applescript") ?? .plainText, defaultFilename: "Order Journey mail rule") { _ in }
        .accessibilityIdentifier("mailrule-card")
    }
}
