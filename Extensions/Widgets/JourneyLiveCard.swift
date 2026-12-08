import WidgetKit
import SwiftUI
import ActivityKit

private extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

/// The Lock Screen card (and a simple Dynamic Island): shop in its colour, what is happening, the pickup code big,
/// the place, and "3 of 4 here".
struct JourneyLiveCard: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: JourneyActivity.self) { ctx in
            let colour = Color(hex: ctx.attributes.colour)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ctx.attributes.shop).font(.headline.weight(.bold)).lineLimit(1)
                    Text(ctx.state.headline).font(.subheadline.weight(.semibold))
                    if !ctx.state.place.isEmpty {
                        Label(ctx.state.place, systemImage: "mappin.and.ellipse").font(.caption).lineLimit(1)
                    }
                    if !ctx.state.count.isEmpty { Text(ctx.state.count).font(.caption.weight(.bold)) }
                }
                Spacer(minLength: 4)
                if !ctx.state.code.isEmpty {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("Pickup code").font(.caption2.weight(.semibold))
                        Text(ctx.state.code).font(.system(size: 34, weight: .heavy, design: .monospaced)).minimumScaleFactor(0.6).lineLimit(1)
                    }
                }
            }
            .foregroundStyle(.white)
            .padding(12)
            .activityBackgroundTint(colour)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { ctx in
            let colour = Color(hex: ctx.attributes.colour)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading) {
                        Text(ctx.attributes.shop).font(.headline).foregroundStyle(colour).lineLimit(1)
                        Text(ctx.state.headline).font(.caption)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(ctx.state.code).font(.system(size: 24, weight: .heavy, design: .monospaced)).minimumScaleFactor(0.6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text([ctx.state.place, ctx.state.count].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption)
                }
            } compactLeading: {
                Image(systemName: "shippingbox.fill").foregroundStyle(colour)
            } compactTrailing: {
                Text(ctx.state.code.isEmpty ? "Today" : ctx.state.code).font(.caption.weight(.bold)).monospaced()
            } minimal: {
                Image(systemName: "shippingbox.fill").foregroundStyle(colour)
            }
        }
    }
}
