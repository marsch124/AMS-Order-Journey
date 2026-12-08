import Foundation
import SwiftUI
import UserNotifications
import JourneyCore
#if canImport(ActivityKit)
import ActivityKit
#endif

extension Notification.Name { static let openToday = Notification.Name("openToday") }

/// Today lane: what runs when the data changes (the Sunday summary and the Lock Screen card).
@MainActor
enum Today02 {
    private static var pending: Task<Void, Never>?

    /// Called when the data changed or the app came forward; waits a moment so a burst of changes counts once.
    static func dataChanged(_ data: JourneyData) {
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            Sunday.schedule(data)
            LiveCard.sync(data)
        }
    }
}

/// The Sunday 18:00 summary (pick 50): the next four Sundays, each worked out from the data as it is now, and planned
/// again at every change and every start. Tapping it opens Today.
enum Sunday {
    static var on: Bool { UserDefaults.standard.object(forKey: "sundaySummary") as? Bool ?? true }
    static let prefix = "sunday-"

    static func schedule(_ data: JourneyData, now: Date = Date()) {
        let c = UNUserNotificationCenter.current()
        c.getPendingNotificationRequests { reqs in
            c.removePendingNotificationRequests(withIdentifiers: reqs.map(\.identifier).filter { $0.hasPrefix(prefix) })
            guard on else { return }
            c.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
                guard ok else { return }
                let cal = Calendar.current
                var next = DateComponents(); next.weekday = 1; next.hour = 18; next.minute = 0
                guard var when = cal.nextDate(after: now, matching: next, matchingPolicy: .nextTime) else { return }
                for _ in 0..<4 {
                    let day = Day.text(when)
                    let w = TodayPage.week(data, start: day)
                    if w.expected + w.collect + w.returns > 0 {
                        let content = UNMutableNotificationContent()
                        content.title = "Order Journey"; content.body = TodayPage.weekText(w); content.sound = .default
                        content.userInfo = ["today": true]
                        let comp = cal.dateComponents([.year, .month, .day, .hour, .minute], from: when)
                        c.add(UNNotificationRequest(identifier: prefix + day, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comp, repeats: false)))
                    }
                    guard let n = cal.date(byAdding: .day, value: 7, to: when) else { break }
                    when = n
                }
            }
        }
    }
}

/// The Lock Screen card (0.2): one live card per parcel that is ready to collect or arrives today (at most two).
/// Started when the app is open; ended when the parcel is collected or the day ends (checked at the next start or change).
@MainActor
enum LiveCard {
    static var on: Bool { UserDefaults.standard.object(forKey: "lockCard") as? Bool ?? true }

    struct Want: Equatable { var order: Order; var state: JourneyActivity.ContentState }

    static func wanted(_ data: JourneyData, today: String = Day.today) -> [Want] {
        var out: [Want] = []
        for o in Rules.sorted(data.live, today: today) where !o.allIn {
            let collecting = o.phaseOf == .collect
            guard collecting || (o.status(today: today) == .today) else { continue }
            out.append(Want(order: o, state: .init(
                headline: collecting ? "Ready to collect" : "Arrives today",
                code: o.pickupCode,
                place: collecting ? (o.pickup.components(separatedBy: ",")[0]) : o.carrier,
                count: o.hereLine ?? "")))
        }
        return Array(out.sorted { ($0.state.headline == "Ready to collect") && ($1.state.headline != "Ready to collect") }.prefix(2))
    }

    static func sync(_ data: JourneyData) {
        #if canImport(ActivityKit)
        guard !Store.isDemo, !Store.isUITesting, !ProcessInfo.processInfo.isiOSAppOnMac,
              ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let want = on ? wanted(data) : []
        let endOfDay = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))
        for a in Activity<JourneyActivity>.activities {
            if let w = want.first(where: { $0.order.id == a.attributes.orderID }) {
                Task { await a.update(ActivityContent(state: w.state, staleDate: endOfDay)) }
            } else {
                Task { await a.end(nil, dismissalPolicy: .immediate) }
            }
        }
        let running = Set(Activity<JourneyActivity>.activities.map(\.attributes.orderID))
        for w in want where !running.contains(w.order.id) {
            let attrs = JourneyActivity(orderID: w.order.id, shop: w.order.shop.isEmpty ? "Order" : w.order.shop, colour: w.order.colourKey.hex.dot)
            _ = try? Activity.request(attributes: attrs, content: ActivityContent(state: w.state, staleDate: endOfDay), pushType: nil)
        }
        #endif
    }
}
