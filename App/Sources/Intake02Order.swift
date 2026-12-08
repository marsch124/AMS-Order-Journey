import SwiftUI
import PhotosUI
import JourneyCore

// On the order page: the line "Updated from a mail on 8 Dec: …" (pick 3), "Scan label" (pick 4) and
// "Photo where it was left" (pick 15).

struct IntakeOrderExtras: View {
    let orderID: String
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let o = store.order(orderID) {
            VStack(alignment: .leading, spacing: Theme.gap) {
                if !o.mailUpdatedAt.isEmpty {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "envelope.badge.fill").font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(Theme.orders, scheme))
                        Text("Updated from a mail on \(Words.dayMonth(o.mailUpdatedAt))" + (o.mailUpdateNote.isEmpty ? "" : ": " + o.mailUpdateNote))
                            .font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink(Theme.orders, scheme))
                    }
                    .padding(.horizontal, 4)
                    .accessibilityElement(children: .combine).accessibilityIdentifier("order-mail-update")
                }
                if o.phaseOf != .arrived {
                    HStack(spacing: 8) {
                        ScanLabelButton { code in
                            store.change(o.id) { ScanLabelButton.fill(&$0, code: code) }
                            let g = Carriers.guess(code)
                            ui.say("Tracking number filled in" + (g.isEmpty ? "" : " · looks like \(g)"), colour: Theme.shipped)
                        }
                        Text("Reads the barcode on the parcel label and fills in the tracking number.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)
                }
                if o.phaseOf != .ordered { LeftPhotoCard(orderID: o.id) }
            }
        }
    }
}

/// "Photo where it was left": camera or library; small on the page, big on a tap.
struct LeftPhotoCard: View {
    let orderID: String
    @EnvironmentObject var store: Store
    @EnvironmentObject var ui: UIState
    @Environment(\.colorScheme) private var scheme
    @State private var image: UIImage?
    @State private var big = false
    @State private var library = false
    @State private var camera = false
    @State private var picked: PhotosPickerItem?

    private var file: String { store.order(orderID)?.leftPhoto ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "photo.fill").font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(Theme.shipped, scheme))
                Text("Where it was left").font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.shipped, scheme))
            }
            HStack(alignment: .center, spacing: 8) {
                if let image {
                    Button { big = true } label: {
                        Image(uiImage: image).resizable().scaledToFill().frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain).accessibilityLabel("Show the photo big").accessibilityIdentifier("left-photo")
                }
                VStack(alignment: .leading, spacing: 4) {
                    Menu {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button { camera = true } label: { Label("Take a photo", systemImage: "camera.fill") }
                        }
                        Button { library = true } label: { Label("Choose from the library", systemImage: "photo.on.rectangle") }
                        if !file.isEmpty {
                            Button(role: .destructive) { store.change(orderID) { $0.leftPhoto = "" } } label: { Label("Remove the photo", systemImage: "xmark.circle") }
                        }
                    } label: {
                        Label(file.isEmpty ? "Photo where it was left" : "Change the photo", systemImage: "camera.fill")
                            .font(.subheadline.weight(.bold)).foregroundStyle(.white)
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(Theme.shipped, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .accessibilityIdentifier("left-photo-add")
                    Text(file.isEmpty ? "Keep a picture of where the courier left the parcel." : "Tap the picture to see it big.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .accessibilityIdentifier("left-photo-card")
        .task(id: file) { await load() }
        .photosPicker(isPresented: $library, selection: $picked, matching: .images)
        .onChange(of: picked) { _, p in
            guard let p else { return }
            Task { if let d = try? await p.loadTransferable(type: Data.self), let img = UIImage(data: d) { keep(img) }; picked = nil }
        }
        .sheet(isPresented: $camera) { CameraPicker { keep($0) }.ignoresSafeArea() }
        .sheet(isPresented: $big) {
            NavigationStack {
                Group { if let image { Image(uiImage: image).resizable().scaledToFit() } }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.black)
                    .navigationTitle("Where it was left").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { big = false }.keyboardShortcut(.escape, modifiers: []).accessibilityIdentifier("left-photo-done") } }
            }
            .accessibilityIdentifier("left-photo-big")
        }
    }

    private func load() async {
        image = nil
        guard !file.isEmpty, let u = store.fileURL(file) else { return }
        for _ in 0..<10 {   // an iCloud file may still be coming
            if let d = try? Data(contentsOf: u), let img = UIImage(data: d) { image = img; return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
        }
    }

    private func keep(_ img: UIImage) {
        let side: CGFloat = 1600, scale = min(1, side / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: fmt).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        guard let data = small.jpegData(compressionQuality: 0.8), let name = store.keepFile(data, ext: "jpg") else {
            ui.say("The photo could not be kept.", colour: Theme.warn); return
        }
        store.change(orderID) { $0.leftPhoto = name }
        ui.say("Photo kept with the order", colour: Theme.shipped)
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController(); p.sourceType = .camera; p.delegate = context.coordinator; return p
    }
    func updateUIViewController(_ v: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ p: CameraPicker) { parent = p }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage { parent.onImage(img) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
