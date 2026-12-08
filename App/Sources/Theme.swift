import SwiftUI
import JourneyCore

// The look: full of colour, tight, a large icon on everything. Every app keeps ONE colour (from `AppCatalog`),
// every part of this app has its own colour for its headings, buttons and marks. No teal. No grey main buttons.

extension Color {
    /// "E8604C" → colour.
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

enum Theme {
    // The parts of the app, each with its own colour. No teal anywhere.
    static let orders = Color(hex: "E0492C")      // coral
    static let timeline = Color(hex: "2F7FD0")    // sky blue
    static let returns = Color(hex: "B83F79")     // rose: only returns use it
    static let things = Color(hex: "7D55D0")      // lilac
    static let settings = Color(hex: "4F5BD5")    // indigo
    static let follow = Color(hex: "D38F06")      // amber: follow-ups
    static let todayPart = Color(hex: "6B8E23")   // olive: the Today page
    static let money = Color(hex: "2E8B57")       // green: money back
    // Status colours (PackTrack's).
    static let late = Color(hex: "C62F2F")
    static let today = Color(hex: "C47F0A")
    static let soon = Color(hex: "B5602A")
    static let wait = Color(hex: "5F6A7A")
    static let done = Color(hex: "2F9260")
    // Phase colours.
    static let shipped = Color(hex: "1F62A6")
    static let collect = Color(hex: "6A3FA3")
    static let sent = Color(hex: "6F6480")
    static let star = Color(hex: "E8A317")
    static let warn = late

    static func status(_ s: Status) -> Color {
        switch s { case .late: late; case .today: today; case .soon: soon; case .wait: wait; case .done: done }
    }
    static func phase(_ p: Phase) -> Color? {
        switch p { case .ordered: nil; case .shipped: shipped; case .collect: collect; case .arrived: done }
    }
    static func returnStep(_ s: ReturnInfo.Step) -> Color { switch s { case .todo: returns; case .sent: sent; case .done: done } }

    // Tight spacing everywhere.
    static let edge: CGFloat = 8
    static let gap: CGFloat = 6
    static let corner: CGFloat = 14

    static func page(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(hex: "15131A") : Color(hex: "FBF6EC") }
    static func card(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(hex: "221F2A") : .white }
    /// A card washed in a colour: a light tint by day, a deeper one at night.
    static func wash(_ c: Color, _ scheme: ColorScheme) -> Color { c.opacity(scheme == .dark ? 0.30 : 0.16) }
    /// Words in a colour on the page: brighter at night so they stay readable.
    static func ink(_ c: Color, _ scheme: ColorScheme) -> Color { scheme == .dark ? c.mix(with: .white, by: 0.45) : c }
}

extension ShopColour {
    var colour: Color { Color(hex: hex.dot) }
}
extension Order {
    /// The card's colour: the shop's colour while ordered, then the step's colour.
    var tileColour: Color {
        if let r = leadReturn?.ret { return Theme.returnStep(r.phase) }
        return Theme.phase(phaseOf) ?? colourKey.colour
    }
}

/// "iPad" on an iPad, "iPhone" on an iPhone — for every sentence that names the thing in the hand.
enum Device {
    @MainActor static var name: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }
}

/// A large symbol in a full-colour rounded square — the start of every row and field.
struct IconBadge: View {
    var symbol: String
    var colour: Color
    var size: CGFloat = 36
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(colour, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The main button: always full colour, full width.
struct MainButtonStyle: ButtonStyle {
    var colour: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(colour.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

/// A small heading in the part's colour.
struct PartHeading: View {
    var text: String
    var colour: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Text(text).font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(colour, scheme))
            .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
    }
}

