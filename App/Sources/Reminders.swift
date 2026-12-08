import Foundation
import UserNotifications
import CoreSpotlight
import JourneyCore

/// Reminders, planned again from the orders each time the app goes to the background (at most 60, soonest first):
/// delivery day, a parcel late, pickup deadline, return deadline 3 days before, keep-or-return 3 days after a thing
/// came, "used it?" after 30 days, warranty ending in 30 days, and follow-ups on their day. All at 09:00.
enum Reminders {
    static var on: Bool { UserDefaults.standard.object(forKey: "reminders") as? Bool ?? true }

    struct Plan: Equatable { var id: String; var day: String; var title: String; var body: String; var order: String }

    static func plans(_ data: JourneyData, today: String = Day.today) -> [Plan] {
        var out: [Plan] = []
        func add(_ id: String, _ day: String, _ title: String, _ body: String, _ o: Order) {
            guard let d = Days.between(today, day), d >= 0 else { return }
            out.append(Plan(id: id, day: day, title: title, body: body, order: o.id))
        }
        for o in data.live {
            let shop = o.shop.isEmpty ? "An order" : o.shop
            if let w = PayWay(rawValue: o.paidWith), w.later, !o.payBy.isEmpty, !o.paid {
                add("pay-\(o.id)", Day.adding(o.payBy, days: -1) ?? o.payBy, "Pay by tomorrow", "\(shop): \(w.word) · \(o.title)", o)
            }
            if !o.allIn {
                if !o.preorder, !o.effDue.isEmpty { add("due-\(o.id)", o.effDue, "Arriving today", "\(shop): \(o.title)", o) }
                if !o.preorder, let late = Day.adding(o.lastDue, days: 1), !o.lastDue.isEmpty { add("late-\(o.id)", late, "Not here yet", "\(shop): \(o.title) was due yesterday.", o) }
                if !o.collectBy.isEmpty {
                    add("collect-\(o.id)", Day.adding(o.collectBy, days: -1) ?? o.collectBy, "Collect it tomorrow at the latest", "\(shop)\(o.pickup.isEmpty ? "" : " · " + o.pickup)", o)
                }
            }
            for i in o.items {
                if let r = i.ret, r.phase == .todo, !r.by.isEmpty {
                    add("ret-\(i.id)", Day.adding(r.by, days: -3) ?? r.by, "Send it back in 3 days", "\(i.name) to \(shop)", o)
                }
                if i.got, i.verdict == .none, i.ret == nil, !i.gotAt.isEmpty {
                    add("verdict-\(i.id)", Day.adding(i.gotAt, days: 3) ?? i.gotAt, "Keep or return?", "\(i.name) from \(shop)", o)
                }
                if i.verdict == .keeper, i.used.isEmpty, !i.gotAt.isEmpty {
                    add("used-\(i.id)", Day.adding(i.gotAt, days: 30) ?? i.gotAt, "Used it?", "\(i.name): a month since it came", o)
                }
                if !i.buyAgainOn.isEmpty { add("again-\(i.id)", i.buyAgainOn, "Time to buy again?", "\(i.name) from \(shop)", o) }
                if !i.warrantyUntil.isEmpty {
                    add("warranty-\(i.id)", Day.adding(i.warrantyUntil, days: -30) ?? i.warrantyUntil, "Warranty ends in 30 days", "\(i.name) from \(shop)", o)
                }
            }
            for t in o.todos where !t.done && !t.due.isEmpty { add("todo-\(t.id)", t.due, t.text, shop, o) }
        }
        return Array(out.sorted { $0.day < $1.day }.prefix(56))
    }

    static func plan(_ data: JourneyData) {
        let c = UNUserNotificationCenter.current()
        c.removeAllPendingNotificationRequests()
        Sunday.schedule(data)
        guard on else { return }
        c.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            guard ok else { return }
            for p in plans(data) {
                guard var comp = Day.date(p.day).map({ Calendar.current.dateComponents([.year, .month, .day], from: $0) }) else { continue }
                comp.hour = 9
                if p.day == Day.today, Calendar.current.component(.hour, from: Date()) >= 9 { continue }
                let content = UNMutableNotificationContent()
                content.title = p.title; content.body = p.body; content.sound = .default
                content.userInfo = ["order": p.order]
                c.add(UNNotificationRequest(identifier: p.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comp, repeats: false)))
            }
        }
    }
}

/// Orders and things in the iPhone's own search: find "the blue jacket" from the Home Screen.
enum SearchIndex {
    static func update(_ data: JourneyData) {
        let items: [CSSearchableItem] = data.live.map { o in
            let a = CSSearchableItemAttributeSet(contentType: .content)
            a.title = (o.shop.isEmpty ? "Order" : o.shop) + " · " + o.title
            a.contentDescription = ([o.orderNo, o.status().word] + o.items.map(\.name)).filter { !$0.isEmpty }.joined(separator: " · ")
            a.keywords = [o.shop, o.orderNo, o.tracking, o.carrier] + o.items.flatMap { [$0.name, $0.serial] }
            return CSSearchableItem(uniqueIdentifier: o.id, domainIdentifier: "orders", attributeSet: a)
        }
        let index = CSSearchableIndex.default()
        index.deleteAllSearchableItems { _ in index.indexSearchableItems(items) }
    }
}
