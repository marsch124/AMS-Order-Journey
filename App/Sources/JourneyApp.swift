import SwiftUI
import UniformTypeIdentifiers
import JourneyCore
import CoreSpotlight
import UserNotifications

@main
struct JourneyApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var store = Store()
    @StateObject private var ui = UIState()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(ui)
                .onOpenURL { url in if Money02Share.isFile(url) { Money02Share.open(url, store: store, ui: ui) } else { ui.incoming(url) } }
                .onContinueUserActivity(CSSearchableItemActionType) { a in
                    if let id = a.userInfo?[CSSearchableItemActivityIdentifier] as? String { ui.tab = .orders; ui.openOrder = id }
                }
                .onReceive(NotificationCenter.default.publisher(for: .openOrder)) { n in
                    if let id = n.object as? String { ui.tab = .orders; ui.openOrder = id }
                }
                .onReceive(NotificationCenter.default.publisher(for: .openToday)) { _ in ui.tab = .today }
                .onChange(of: store.data) { _, d in Today02.dataChanged(d) }
                .onChange(of: phase) { _, p in
                    if p == .active { store.load(); Today02.dataChanged(store.data); IntakeFlow.cameToFront(); Task { await Money02Rates.sweep(store) } }
                    if p == .background { Reminders.plan(store.data) ; SearchIndex.update(store.data) }
                }
                .task { Reminders.plan(store.data); SearchIndex.update(store.data); IntakeFlow.attach(store: store, ui: ui); IntakeFlow.cameToFront(); await Money02Rates.sweep(store) }
        }
    }
}

/// What the screens share: the open sheet, the toast, a mail that came in from outside.
@MainActor
final class UIState: ObservableObject {
    enum Tab: Hashable { case today, orders, timeline, returns, things }
    @Published var tab: Tab = .today
    /// A read mail waiting in the editor.
    @Published var draft: Draft?
    @Published var toast: Toast?
    @Published var showSettings = false
    @Published var openOrder: String?
    @Published var reading = false
    /// Several mails read at once, waiting for Add all (lane intake).
    @Published var intake: IntakeBatch?

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var text: String
        var colour: Color = Theme.orders
        var undo: (() -> Void)?
        static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
    }
    func say(_ text: String, colour: Color = Theme.orders, undo: (() -> Void)? = nil) {
        let t = Toast(text: text, colour: colour, undo: undo)
        toast = t
        Task { try? await Task.sleep(nanoseconds: 6_000_000_000); if toast?.id == t.id { toast = nil } }
    }

    /// A mail file, a picture or a backup opened with the app (share sheet "Open in", Files, a drop).
    func incoming(_ url: URL) {
        if url.pathExtension.lowercased() == "json" { pendingBackup = url; showSettings = true; return }
        if url.scheme == "amsorderjourney" {
            if let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "order" })?.value { openOrder = id; tab = .orders }
            return
        }
        Task { await read(file: url) }
    }
    @Published var pendingBackup: URL?

    func read(file url: URL) async {
        reading = true; defer { reading = false }
        guard let got = await MailInput.fromFile(url), (got.html?.count ?? 0) + (got.text?.count ?? 0) >= 20,
              var r = await MailReader.shared.read(html: got.html, text: got.text) else {
            say("That file has no mail in it that could be read.", colour: Theme.warn); return
        }
        r.attachments = got.attachments
        IntakeFlow.present(r, ui: self)
    }
    func readClipboard() async {
        let c = MailInput.fromClipboard()
        guard (c.html?.count ?? 0) + (c.text?.count ?? 0) >= 20 else {
            say("Nothing to read yet. In the mail: Select All, Copy — then tap Paste mail again.", colour: Theme.warn); return
        }
        if await IntakeFlow.pasteMany(c, ui: self) { return }
        reading = true; defer { reading = false }
        guard let r = await MailReader.shared.read(html: c.html, text: c.text) else { say("The mail could not be read.", colour: Theme.warn); return }
        IntakeFlow.present(r, ui: self)
    }
    func readPhoto(_ image: UIImage) async {
        reading = true; defer { reading = false }
        let text = await LiveText.read(image)
        guard text.count >= 10, let r = await MailReader.shared.read(html: nil, text: text) else {
            say("No words could be read on that photo.", colour: Theme.warn); return
        }
        draft = Draft(order: r.order, isNew: true, read: r)
    }
}

/// An order being made or changed in the editor.
struct Draft: Identifiable {
    var id: String { order.id }
    var order: Order
    var isNew: Bool
    var read: ReadResult?
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TabView(selection: $ui.tab) {
            Tab("Today", systemImage: "sun.max.fill", value: UIState.Tab.today) { TodayScreen() }
                .accessibilityIdentifier("tab-today")
            Tab("Orders", systemImage: "shippingbox.fill", value: UIState.Tab.orders) { OrdersScreen() }
                .accessibilityIdentifier("tab-orders")
            Tab("Timeline", systemImage: "calendar", value: UIState.Tab.timeline) { TimelineScreen() }
                .accessibilityIdentifier("tab-timeline")
            Tab("Returns", systemImage: "arrow.uturn.backward.circle.fill", value: UIState.Tab.returns) { ReturnsScreen() }
                .badge(store.data.live.reduce(0) { $0 + $1.openReturns })
                .accessibilityIdentifier("tab-returns")
            Tab("My things", systemImage: "square.grid.2x2.fill", value: UIState.Tab.things) { ThingsScreen() }
                .accessibilityIdentifier("tab-things")
        }
        .tint(tabColour)
        .overlay(alignment: .bottom) { ToastView().padding(.bottom, 60) }
        .overlay { if ui.reading { ReadingBadge() } }
        .sheet(item: $ui.draft) { d in EditorScreen(draft: d) }
        .sheet(isPresented: $ui.showSettings) { SettingsScreen() }
        .sheet(item: $ui.intake) { IntakeListSheet(batch: $0) }
        .onDrop(of: [.fileURL, .emailMessage, .html, .plainText, .image], isTargeted: nil) { providers in
            Drop.take(providers, ui: ui); return true
        }
    }
    private var tabColour: Color {
        switch ui.tab { case .today: Theme.todayPart; case .orders: Theme.orders; case .timeline: Theme.timeline; case .returns: Theme.returns; case .things: Theme.things }
    }
}

/// Dropping a mail on the app (iPad and Mac): a mail file, HTML, text or a picture.
enum Drop {
    @MainActor static func take(_ providers: [NSItemProvider], ui: UIState) {
        if providers.count > 1 { IntakeFlow.dropMany(providers, ui: ui); return }
        guard let p = providers.first else { return }
        for type in [UTType.emailMessage, .fileURL, .html, .image, .plainText] where p.hasItemConformingToTypeIdentifier(type.identifier) {
            if type == .html || type == .plainText {
                _ = p.loadDataRepresentation(for: type) { data, _ in
                    guard let data, let s = String(data: data, encoding: .utf8) else { return }
                    Task { @MainActor in
                        ui.reading = true
                        let r = await MailReader.shared.read(html: type == .html ? s : nil, text: type == .plainText ? s : nil)
                        ui.reading = false
                        if let r { IntakeFlow.present(r, ui: ui) }
                    }
                }
            } else {
                _ = p.loadFileRepresentation(for: type, openInPlace: false) { url, _, _ in
                    guard let url else { return }
                    let keep = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
                    try? FileManager.default.copyItem(at: url, to: keep)
                    Task { @MainActor in
                        if type == .image, let d = try? Data(contentsOf: keep), let img = UIImage(data: d) { await ui.readPhoto(img) }
                        else { await ui.read(file: keep) }
                    }
                }
            }
            return
        }
    }
}

struct ReadingBadge: View {
    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
            Text("Reading the mail …").font(.subheadline.weight(.semibold))
        }
        .padding(12)
        .background(.regularMaterial, in: Capsule())
        .accessibilityIdentifier("reading")
    }
}

struct ToastView: View {
    @EnvironmentObject var ui: UIState
    var body: some View {
        if let t = ui.toast {
            HStack(spacing: 10) {
                Text(t.text).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(2)
                if let undo = t.undo {
                    Button("Undo") { undo(); ui.toast = nil }
                        .font(.subheadline.weight(.bold)).foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(.white.opacity(0.25), in: Capsule())
                        .accessibilityIdentifier("toast-undo")
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(t.colour, in: Capsule())
            .padding(.horizontal, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityElement(children: .contain).accessibilityIdentifier("toast")
        }
    }
}

extension Notification.Name { static let openOrder = Notification.Name("openOrder") }

/// A tap on a reminder opens its order; reminders also show while the app is open.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if response.notification.request.content.userInfo["today"] != nil {
            await MainActor.run { NotificationCenter.default.post(name: .openToday, object: nil) }
        } else if let id = response.notification.request.content.userInfo["order"] as? String {
            await MainActor.run { NotificationCenter.default.post(name: .openOrder, object: id) }
        }
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
