import SwiftUI
import PhotosUI
import Vision
import VisionKit
import JourneyCore

// Pick 4: scan the barcode on a parcel label. The camera scanner where it exists (iPhone, iPad); a photo read with
// Vision where it does not (the Mac, the simulator, a refused camera).

enum LabelScan {
    /// The camera scanner can run here.
    @MainActor static var cameraWorks: Bool {
        !ProcessInfo.processInfo.isiOSAppOnMac && DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    /// Every barcode text on a photo.
    static func codes(in image: UIImage) async -> [String] {
        guard let cg = image.cgImage else { return [] }
        // The result is read after perform() returns, so the waiting task is resumed exactly once.
        return await Task.detached(priority: .userInitiated) {
            let req = VNDetectBarcodesRequest()
            do { try VNImageRequestHandler(cgImage: cg, orientation: .up).perform([req]) } catch { return [String]() }
            return (req.results ?? []).compactMap(\.payloadStringValue)
        }.value
    }

    /// The code most like a tracking number: one whose shape names a carrier, else the longest plain code of 8+ signs.
    static func best(_ codes: [String]) -> String? {
        let clean = codes.map { $0.filter { !$0.isWhitespace } }.filter { $0.count >= 6 && $0.count <= 40 }
        if let known = clean.first(where: { !IntakeRules.carrier($0).isEmpty || !Carriers.guess($0).isEmpty }) { return known }
        return clean.filter { $0.allSatisfy { $0.isLetter || $0.isNumber } }.max { $0.count < $1.count } ?? clean.first
    }
}

/// "Scan label": opens the scanner and hands back the number.
struct ScanLabelButton: View {
    var onNumber: (String) -> Void
    @State private var open = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button { open = true } label: {
            Label("Scan label", systemImage: "barcode.viewfinder").font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink(Theme.shipped, scheme))
        }
        .buttonStyle(.bordered).controlSize(.small).tint(Theme.shipped)
        .accessibilityIdentifier("scan-label")
        .sheet(isPresented: $open) { ScanLabelSheet { code in open = false; onNumber(code) } }
    }
}

struct ScanLabelSheet: View {
    var found: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var photo: PhotosPickerItem?
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.gap) {
                if LabelScan.cameraWorks {
                    LabelScanner { found($0) }
                        .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                        .accessibilityIdentifier("scan-camera")
                    Text("Hold the parcel label's barcode in the frame.").font(.caption).foregroundStyle(.secondary)
                } else {
                    IconBadge(symbol: "barcode.viewfinder", colour: Theme.shipped, size: 64).padding(.top, 20)
                    Text("The camera scanner is not available here. Pick a photo of the label instead.")
                        .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 20)
                    Spacer(minLength: 0)
                }
                if let problem { Text(problem).font(.subheadline).foregroundStyle(Theme.late).multilineTextAlignment(.center) }
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Pick a photo of the label", systemImage: "photo.fill")
                }
                .buttonStyle(MainButtonStyle(colour: Theme.shipped))
                .accessibilityIdentifier("scan-photo")
            }
            .padding(Theme.edge)
            .navigationTitle("Scan label").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.escape, modifiers: []).accessibilityIdentifier("scan-cancel") }
            }
            .onChange(of: photo) { _, p in
                guard let p else { return }
                Task {
                    problem = nil
                    if let d = try? await p.loadTransferable(type: Data.self), let img = UIImage(data: d),
                       let code = LabelScan.best(await LabelScan.codes(in: img)) { found(code) }
                    else { problem = "No barcode could be read on that photo. Try one that is sharper and closer." }
                    photo = nil
                }
            }
        }
    }
}

private struct LabelScanner: UIViewControllerRepresentable {
    var onCode: (String) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onCode) }
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let v = DataScannerViewController(recognizedDataTypes: [.barcode()], qualityLevel: .balanced, recognizesMultipleItems: false,
                                          isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: true)
        v.delegate = context.coordinator
        try? v.startScanning()
        return v
    }
    func updateUIViewController(_ v: DataScannerViewController, context: Context) {}
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        private var done = false
        init(_ f: @escaping (String) -> Void) { onCode = f }
        private func take(_ item: RecognizedItem) {
            guard !done, case .barcode(let b) = item, let s = b.payloadStringValue else { return }
            done = true; onCode(s)
        }
        func dataScanner(_ s: DataScannerViewController, didAdd added: [RecognizedItem], allItems: [RecognizedItem]) { added.forEach(take) }
        func dataScanner(_ s: DataScannerViewController, didTapOn item: RecognizedItem) { take(item) }
    }
}

extension ScanLabelButton {
    /// What a scanned number does to an order: the number, the carrier when empty and the shape tells, the tracking link.
    static func fill(_ o: inout Order, code: String) {
        let n = code.filter { !$0.isWhitespace }
        o.tracking = n
        let g = Carriers.guess(n)
        if o.carrier.isEmpty, !g.isEmpty { o.carrier = g }
        // Keep a link the owner typed when the new number points to no known carrier.
        let link = Carriers.url(o.carrier, n); if !link.isEmpty || o.trackUrl.isEmpty { o.trackUrl = link }
    }
}
