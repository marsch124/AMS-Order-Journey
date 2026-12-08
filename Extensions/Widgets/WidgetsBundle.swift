import WidgetKit
import SwiftUI

/// The Lock Screen live card (0.2). Lane `today` draws it in JourneyLiveCard.swift.
@main
struct OrderJourneyWidgets: WidgetBundle {
    var body: some Widget { JourneyLiveCard() }
}
