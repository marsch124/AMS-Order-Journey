import WidgetKit
import SwiftUI
import ActivityKit

struct JourneyLiveCard: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: JourneyActivity.self) { ctx in
            Text(ctx.attributes.shop + " · " + ctx.state.headline).padding()
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) { Text(ctx.state.headline) }
            } compactLeading: { Image(systemName: "shippingbox.fill") } compactTrailing: { Text(ctx.state.code) } minimal: {
                Image(systemName: "shippingbox.fill")
            }
        }
    }
}
