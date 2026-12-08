import Foundation

/// Invented orders for the demo (`-demo`), the screen tests and the guide's pictures. Never real data.
public enum Sample {
    public static func data(today: String = Day.today) -> JourneyData {
        func day(_ n: Int) -> String { Day.adding(today, days: n) ?? today }
        var d = JourneyData()

        var a = Order(id: "o_demo_1", shop: "Nordhem")
        a.orderNo = "NH-55821"; a.ordered = day(-6); a.due = day(-2); a.carrier = "DHL"; a.tracking = "00340434161094042557"
        a.total = "1 299 kr"; a.phase = "shipped"; a.phaseAt = day(-3)
        a.items = [Item(id: "i_d1", name: "Hiking jacket, forest green", qty: "1")]
        a.items[0].phase = "shipped"

        var b = Order(id: "o_demo_2", shop: "Bergfeld Sport")
        b.orderNo = "BF-20931"; b.ordered = day(-4); b.due = day(0); b.carrier = "PostNord"; b.total = "1 480 kr"
        b.items = [Item(id: "i_d2", name: "Running shoes, size 43"), Item(id: "i_d3", name: "Running socks", qty: "3")]
        b.items[0].phase = "shipped"

        var c = Order(id: "o_demo_3", shop: "Lindqvist Books")
        c.ordered = day(-5); c.due = day(2); c.collectBy = day(6); c.phase = "collect"; c.pickup = "ICA Kvantum Hageby, Norrköping"
        c.pickupCode = "4417"; c.total = "389 kr"; c.carrier = "Instabox"
        c.items = [Item(id: "i_d4", name: "The Quiet Coast"), Item(id: "i_d5", name: "Field Notes on Birds")]
        c.items.indices.forEach { c.items[$0].phase = "collect" }

        var e = Order(id: "o_demo_4", shop: "Clas Lampa")
        e.ordered = day(-1); e.due = day(5); e.dueTo = day(7); e.total = "649 kr"
        e.items = [Item(id: "i_d6", name: "Desk lamp, brass")]

        var f = Order(id: "o_demo_5", shop: "Bergfeld Sport")
        f.ordered = day(-20); f.due = day(-14); f.total = "799 kr"
        f.items = [Item(id: "i_d7", name: "Rain trousers")]
        f.items[0].got = true; f.items[0].gotAt = day(-13)
        var r = ReturnInfo(); r.reason = "Doesn't fit"; r.by = day(1); r.amount = "799 kr"; r.openedAt = day(-2)
        f.items[0].ret = r

        var g = Order(id: "o_demo_6", shop: "Nordhem")
        g.ordered = day(-40); g.due = day(-34); g.total = "2 450 kr"
        g.items = [Item(id: "i_d8", name: "Coffee grinder")]
        g.items[0].got = true; g.items[0].gotAt = day(-33); g.items[0].verdict = .keeper; g.items[0].stars = 5
        g.items[0].warrantyUntil = day(20); g.items[0].serial = "CG-7731-AX"
        g.todos = [Todo(id: "t_d1", text: "Register the warranty", due: day(-26))]
        g.todos[0].done = true; g.todos[0].doneAt = day(-27)

        var h = Order(id: "o_demo_7", shop: "Lindqvist Books")
        h.ordered = day(-9); h.due = day(-5); h.total = "249 kr"
        h.items = [Item(id: "i_d9", name: "Map of the Archipelago")]
        h.items[0].got = true; h.items[0].gotAt = day(-4)

        let now = Date.stamp
        d.orders = [a, b, c, e, f, g, h].enumerated().map { n, o in
            var o = o
            o.createdAt = Moment.text(now.addingTimeInterval(Double(-n) * 3600))
            return o
        }
        returns02(&d, today: today)
        Sample.today02(&d, today: today)
        Sample.money02(&d, today: today)
        intake02(&d, today: today)
        return d
    }
}
