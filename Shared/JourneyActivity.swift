import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// The Lock Screen live card (0.2): one parcel that arrives today or waits to be collected.
/// Shared by the app (starts, updates, ends it) and the Widgets extension (draws it). Lane `today` fills it in.
struct JourneyActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// "Arrives today", "Ready to collect".
        var headline: String
        /// The pickup code, or "".
        var code: String
        /// Where, or the carrier.
        var place: String
        /// "3 of 4 here", or "".
        var count: String
    }
    var orderID: String
    var shop: String
    /// One of the eight shop colours as hex ("E0492C").
    var colour: String
}
#endif
