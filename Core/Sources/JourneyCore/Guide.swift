import Foundation

// "How it works" as data, so a test can check it (one short sentence per line, 2–5 lines a part).
// The screens only draw it. The truth is the code: a line describes only what is on a screen in this version.

public enum Guide {
    public static let appVersion = "0.1"

    /// A numbered circle on a picture, given as fractions (0…1) of the picture's width and height.
    public struct Circle: Sendable, Equatable {
        public let number: Int
        public let x: Double
        public let y: Double
        public init(_ number: Int, x: Double, y: Double) { self.number = number; self.x = x; self.y = y }
    }

    /// One line: one short sentence. A number 1…9 matches a numbered circle on the picture.
    public struct Line: Sendable, Equatable {
        public let number: Int?
        public let text: String
        public init(_ text: String, number: Int? = nil) { self.number = number; self.text = text }
    }

    /// One mark or colour with its meaning in a few plain words.
    public struct Sign: Sendable, Equatable, Identifiable {
        public let id: String
        public let symbol: String
        public let hex: String
        public let name: String
        public let meaning: String
        public init(id: String, symbol: String, hex: String, name: String, meaning: String) {
            self.id = id; self.symbol = symbol; self.hex = hex; self.name = name; self.meaning = meaning
        }
    }

    public struct Part: Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        /// An SF Symbol.
        public let symbol: String
        public let hex: String
        /// Asset name without the `-day` / `-night` ending; nil = no picture.
        public let picture: String?
        public let lines: [Line]
        public let circles: [Circle]
        public let signs: [Sign]
    }

    private static func part(_ id: String, _ title: String, _ symbol: String, _ hex: String, picture: String? = nil,
                             circles: [Circle] = [], signs: [Sign] = [], _ lines: [Line]) -> Part {
        Part(id: id, title: title, symbol: symbol, hex: hex, picture: picture, lines: lines, circles: circles, signs: signs)
    }

    private static func sign(_ id: String, _ symbol: String, _ hex: String, _ name: String, _ meaning: String) -> Sign {
        Sign(id: id, symbol: symbol, hex: hex, name: name, meaning: meaning)
    }

    public static let signs: [Sign] = [
        sign("dot-late", "circle.fill", "C62F2F", "Red dot", "Late: the last day has gone by."),
        sign("dot-today", "circle.fill", "C47F0A", "Amber dot", "Today: it is due today."),
        sign("dot-soon", "circle.fill", "B5602A", "Brown dot", "Almost here: due within two days."),
        sign("dot-coming", "circle.fill", "5F6A7A", "Grey dot", "Coming: more than two days to go."),
        sign("dot-collected", "circle.fill", "2F9260", "Green dot", "Collected: everything is in."),
        sign("phase-ordered", "shippingbox.fill", "E0492C", "Shop colour, no badge", "Ordered: the card keeps its shop's colour."),
        sign("phase-shipped", "truck.box.fill", "1F62A6", "Blue and a lorry", "On its way."),
        sign("phase-collect", "mappin.and.ellipse", "6A3FA3", "Violet and a pin", "Ready to collect at a pickup place."),
        sign("phase-arrived", "checkmark.circle.fill", "2F9260", "Green and a tick", "Collected."),
        sign("late-stripe", "rectangle.lefthalf.filled", "C62F2F", "Red stripe on a card", "The order is late."),
        sign("estimated", "calendar.badge.clock", "2F7FD0", "\u{2248} before a day", "The day was worked out, not promised by the shop."),
        sign("shop-colours", "paintpalette.fill", "E0492C", "Shop colours", "Each shop keeps one of eight colours, picked by itself or by you."),
        sign("follow-chip", "checklist", "D38F06", "Amber chip", "Open follow-ups on this order."),
        sign("return-rose", "arrow.uturn.backward", "B83F79", "Rose and an arrow", "A return. Only returns use this colour on cards and rows."),
        sign("return-late", "exclamationmark.circle.fill", "C62F2F", "Red return chip", "The return-by day has gone by."),
        sign("return-sent", "paperplane.fill", "6F6480", "Grey-purple", "Sent back, or a thing given away. Waiting for the money."),
        sign("return-refunded", "checkmark.circle.fill", "2F9260", "Green return", "Refunded: the return is finished."),
        sign("money", "banknote.fill", "2E8B57", "Green money", "Money owed back, or money that came back."),
        sign("short-refund", "exclamationmark.triangle.fill", "C62F2F", "Red triangle", "Less money came back than was owed."),
        sign("dashed-return", "arrow.uturn.backward.circle.fill", "B83F79", "Dashed outline", "Send something back: starts a return for one thing."),
        sign("tab-badge", "number.circle.fill", "B83F79", "Number on Returns", "How many things are going back."),
        sign("info", "info.circle.fill", "7D55D0", "The i button", "Opens the thing: verdict, warranty, serial number and manual."),
        sign("stars", "star.fill", "E8A317", "Stars", "Your rating of a thing, one to five."),
        sign("verdict-things", "heart.fill", "2F9260", "Verdict chips", "On orders and My things: green Keeper, rose Returned, grey-purple Given away, amber To decide."),
        sign("warranty", "checkmark.shield.fill", "D38F06", "Amber until chip", "Warranty ends soon (filled), later (outlined) or has ended (grey)."),
        sign("qr", "qrcode", "6A3FA3", "QR code", "The pickup code as a picture to show at the counter."),
        sign("outline-pill", "calendar", "2F7FD0", "Outlined pill", "A delivery window: the order may come on any of those days."),
        sign("weekend", "calendar", "8E8E93", "Grey day on Timeline", "Saturday or Sunday."),
        sign("today-olive", "sun.max.fill", "6B8E23", "Olive and a sun", "Today: what needs you today. Only the Today tab uses this colour."),
        sign("away-plane", "airplane", "2F7FD0", "Sky-blue airplane", "You are away: the parcel comes, or its collect-by day falls, on those days."),
        sign("mail-update", "envelope.badge.fill", "E0492C", "Coral envelope", "This order was changed by a later mail."),
        sign("ask-shop", "envelope.badge.fill", "C62F2F", "Red envelope on Ask the shop", "The parcel is late: write to the shop."),
        sign("pickup-card", "mappin.and.ellipse", "6A3FA3", "Purple place card", "Parcels waiting at the same pickup place, with their codes."),
        sign("here-count", "number.circle.fill", "6A3FA3", "3 of 4 here", "How many things of the order have come. It counts things, not steps."),
        sign("step-count", "number.circle.fill", "1F62A6", "1 of 3 on a step", "How many things are at that step, such as Ready to collect."),
        sign("pack-today", "shippingbox.fill", "B83F79", "Rose box on Pack today", "Returns to put in the post now. Red words mean days late."),
        sign("shop-page", "building.2.fill", "B83F79", "Building", "What is kept about a shop: address, days to return, mail, rules."),
        sign("left-photo", "photo.fill", "7D55D0", "Lilac photo", "A photo you took where the courier left the parcel."),
        sign("no-refund", "exclamationmark.circle.fill", "B83F79", "Rose No refund yet", "Sent back 14 days ago or more and no money yet. Rose, not red."),
        sign("quiet-group", "circle.fill", "5F6A7A", "Grey group", "Pre-orders and Older than a year: quiet, nothing to do now."),
        sign("pay-card", "creditcard.fill", "4F5BD5", "Indigo pay line", "How you paid, and the pay-by day for Klarna and Invoice."),
    ]

    public static let parts: [Part] = [
        part("today", "Today", "sun.max.fill", "6B8E23", picture: "guide-today",
             circles: [Circle(1, x: 0.3, y: 0.17), Circle(2, x: 0.3, y: 0.33), Circle(3, x: 0.3, y: 0.5), Circle(4, x: 0.3, y: 0.64), Circle(5, x: 0.3, y: 0.78)], [
            Line("Today opens first and lists only what needs you today.", number: 1),
            Line("Arrives today and Ready to collect come first.", number: 2),
            Line("Returns to send soon says how many days are left or late.", number: 3),
            Line("Follow-ups due, Pay by soon and Buy again close the list.", number: 4),
            Line("A group with nothing in it is left out; a quiet day says Nothing for today.", number: 5),
        ]),
        part("orders", "Orders", "shippingbox.fill", "E0492C", picture: "guide-orders",
             circles: [Circle(1, x: 0.93, y: 0.157), Circle(2, x: 0.28, y: 0.214), Circle(3, x: 0.20, y: 0.252),
                       Circle(4, x: 0.62, y: 0.30), Circle(5, x: 0.50, y: 0.866)], [
            Line("Search finds a thing, a shop or an order number.", number: 1),
            Line("Chips pick Waiting, Follow-ups, Returns or Collected.", number: 2),
            Line("Cards sit in groups, from Late to Collected; To collect sits on top.", number: 3),
            Line("Hold a card to move it one step along, then Undo if you slipped.", number: 4),
            Line("Paste mail, Files, Photo, Number and Add are the ways in.", number: 5),
        ]),
        part("order-collect", "An order", "mappin.and.ellipse", "6A3FA3", picture: "guide-order-collect",
             circles: [Circle(1, x: 0.50, y: 0.318), Circle(2, x: 0.95, y: 0.463), Circle(3, x: 0.78, y: 0.514),
                       Circle(4, x: 0.76, y: 0.563), Circle(5, x: 0.62, y: 0.734)], [
            Line("Where it is: one tap sets the whole order to a step.", number: 1),
            Line("Navigate opens the pickup place in Maps.", number: 2),
            Line("The last day to collect counts down in red when it is close.", number: 3),
            Line("The pickup code opens big, with a QR code for the counter.", number: 4),
            Line("In the box: tap a thing to tick it off, hold it to move that parcel.", number: 5),
        ]),
        part("pickup-places", "Pickup places", "mappin.and.ellipse", "6A3FA3", picture: "guide-pickup-places",
             circles: [Circle(1, x: 0.5, y: 0.22), Circle(2, x: 0.5, y: 0.4), Circle(3, x: 0.5, y: 0.62), Circle(4, x: 0.5, y: 0.84)], [
            Line("One purple card holds every parcel waiting at the same place.", number: 1),
            Line("It shows the codes and the first last day to collect.", number: 2),
            Line("Settings, Pickup places keeps Monday to Sunday opening hours.", number: 3),
            Line("The card then says Open now or Closed now with the next opening time.", number: 4),
        ]),
        part("away", "Away days", "airplane", "2F7FD0", picture: "guide-away",
             circles: [Circle(1, x: 0.5, y: 0.2), Circle(2, x: 0.5, y: 0.45), Circle(3, x: 0.5, y: 0.75)], [
            Line("Settings, Away days keeps the days you are away.", number: 1),
            Line("A parcel that arrives in those days wears a small airplane.", number: 2),
            Line("A collect-by day inside them says so too.", number: 3),
        ]),
        part("mails-found", "Several mails at once", "envelope.fill", "E0492C", picture: "guide-mails-found",
             circles: [Circle(1, x: 0.5, y: 0.16), Circle(2, x: 0.4, y: 0.34), Circle(3, x: 0.4, y: 0.46), Circle(4, x: 0.8, y: 0.9)], [
            Line("Paste, drop or pick several mails and one sheet reads them all.", number: 1),
            Line("A box is a new order.", number: 2),
            Line("Circling arrows update an order you have; an equals sign is nothing new.", number: 3),
            Line("Add all saves them in one go; Cancel saves nothing.", number: 4),
            Line("A later mail for an order you have updates it quietly, with Undo."),
        ]),
        part("mail-rule", "Mail rule on the Mac", "envelope.badge.fill", "E0492C", picture: "guide-mail-rule",
             circles: [Circle(1, x: 0.5, y: 0.3), Circle(2, x: 0.8, y: 0.52), Circle(3, x: 0.8, y: 0.7)], [
            Line("Settings has Mail rule on the Mac, with three short steps.", number: 1),
            Line("Save the script gives Mail a rule that files each new order mail.", number: 2),
            Line("Read the Inbox now reads what is waiting; it also reads on every start.", number: 3),
            Line("Read mails move to a Read folder; unreadable ones to Not read."),
        ]),
        part("order-02", "An order, 0.2", "shippingbox.fill", "E0492C", picture: "guide-order-02",
             circles: [Circle(1, x: 0.3, y: 0.3), Circle(2, x: 0.5, y: 0.43), Circle(3, x: 0.5, y: 0.55), Circle(4, x: 0.5, y: 0.67), Circle(5, x: 0.5, y: 0.8)], [
            Line("A small envelope line says a later mail changed the order.", number: 1),
            Line("The shop's usual delivery time sits under the day.", number: 2),
            Line("Scan label reads the barcode and fills in the tracking number.", number: 3),
            Line("Where it was left keeps a photo of the courier's spot.", number: 4),
            Line("Paid with, Share and Add to AMS Packing sit on the cards below.", number: 5),
        ]),
        part("order-return", "A return", "arrow.uturn.backward.circle.fill", "B83F79", picture: "guide-order-return",
             circles: [Circle(1, x: 0.84, y: 0.493), Circle(2, x: 0.90, y: 0.561)], [
            Line("A thing going back wears the rose arrow; tap it to open its return.", number: 1),
            Line("Send something back starts a return for one thing.", number: 2),
            Line("The return sheet takes the reason, the return-by day, the money back and the return number."),
            Line("It keeps the label, the hand-in place with Navigate, a return tracking number and a drop-off photo."),
            Line("Step it from Sending back to Sent back to Refunded, and write what came back."),
        ]),
        part("return-02", "A return, 0.2", "arrow.uturn.backward.circle.fill", "B83F79", picture: "guide-return-02",
             circles: [Circle(1, x: 0.5, y: 0.14), Circle(2, x: 0.5, y: 0.28), Circle(3, x: 0.5, y: 0.46), Circle(4, x: 0.5, y: 0.62), Circle(5, x: 0.5, y: 0.8)], [
            Line("Refund or Exchange: an exchange ends with Replacement here.", number: 1),
            Line("Send it to shows the shop's address, with Copy the address.", number: 2),
            Line("Print label prints the label, and a photo of the packed parcel is proof.", number: 3),
            Line("No refund yet appears 14 days after sending; Ask about the refund writes the mail.", number: 4),
            Line("On the Returns tab, Pack today lists what to post now; tick one when it is in the post.", number: 5),
        ]),
        part("order-done", "Once it is here", "heart.fill", "7D55D0", picture: "guide-order-done",
             circles: [Circle(1, x: 0.60, y: 0.516), Circle(2, x: 0.84, y: 0.497), Circle(3, x: 0.58, y: 0.615),
                       Circle(4, x: 0.76, y: 0.823)], [
            Line("Stars and a verdict show under the thing.", number: 1),
            Line("The i button opens stars, note, photo, warranty, serial number and manual.", number: 2),
            Line("A month later, Used it? asks if the thing earns its place.", number: 3),
            Line("Follow-ups suggest the next step, such as Register the warranty, with a day.", number: 4),
            Line("Three days after it came, Keep or return? asks while you can still send it back."),
        ]),
        part("editor", "Adding an order", "plus.circle.fill", "E0492C", picture: "guide-editor",
             circles: [Circle(1, x: 0.88, y: 0.30), Circle(2, x: 0.76, y: 0.436), Circle(3, x: 0.70, y: 0.656),
                       Circle(4, x: 0.80, y: 0.82), Circle(5, x: 0.80, y: 0.088)], [
            Line("Name the shop and pick its colour.", number: 1),
            Line("Set the day it should come, or the first and last day.", number: 2),
            Line("A tracking number alone fills in the delivery service.", number: 3),
            Line("Pickup place, pickup code and Collect by are for a parcel waiting somewhere.", number: 4),
            Line("Cancel or Save at the top; a read mail first says what was found.", number: 5),
        ]),
        part("editor-02", "Adding an order, 0.2", "plus.circle.fill", "E0492C", picture: "guide-editor-02",
             circles: [Circle(1, x: 0.5, y: 0.3), Circle(2, x: 0.8, y: 0.45), Circle(3, x: 0.5, y: 0.62), Circle(4, x: 0.5, y: 0.8)], [
            Line("Pre-order shows a release day, and the order is never late.", number: 1),
            Line("Scan label sits under the tracking number.", number: 2),
            Line("Paid with takes Card, Klarna, Invoice, Swish and more.", number: 3),
            Line("Klarna and Invoice also take a Pay by day, with a reminder the day before.", number: 4),
        ]),
        part("timeline", "Timeline", "calendar", "2F7FD0", picture: "guide-timeline",
             circles: [Circle(1, x: 0.40, y: 0.157), Circle(2, x: 0.75, y: 0.342), Circle(3, x: 0.40, y: 0.461),
                       Circle(4, x: 0.80, y: 0.491), Circle(5, x: 0.86, y: 0.522)], [
            Line("Overdue orders come first, as cards.", number: 1),
            Line("Every day from today shows what arrives.", number: 2),
            Line("Saturdays and Sundays have a rose row.", number: 3),
            Line("An outlined pill is a delivery window: any of those days.", number: 4),
            Line("Follow-ups, send-back days and last collect days sit on their day too; hold an order pill to move it.", number: 5),
        ]),
        part("returns", "Returns", "arrow.uturn.backward.circle.fill", "B83F79", picture: "guide-returns",
             circles: [Circle(1, x: 0.55, y: 0.17), Circle(2, x: 0.45, y: 0.237), Circle(3, x: 0.78, y: 0.281),
                       Circle(4, x: 0.45, y: 0.319)], [
            Line("Still owed adds up the money for every return not yet refunded.", number: 1),
            Line("Returns sit in three groups: To send, Sent and Refunded.", number: 2),
            Line("The days left count down to the return-by day.", number: 3),
            Line("The reason is under the shop; tap a row to open the order.", number: 4),
        ]),
        part("things", "My things", "square.grid.2x2.fill", "7D55D0", picture: "guide-things",
             circles: [Circle(1, x: 0.84, y: 0.096), Circle(2, x: 0.40, y: 0.21), Circle(3, x: 0.50, y: 0.253),
                       Circle(4, x: 0.38, y: 0.338), Circle(5, x: 0.82, y: 0.504)], [
            Line("Export saves your things as a spreadsheet file.", number: 1),
            Line("Things, Money and Shops show what came, what you spent and how the shops did.", number: 2),
            Line("Filter by Keepers, To decide or Warranty.", number: 3),
            Line("To decide marks a thing that came three days ago and has no verdict.", number: 4),
            Line("Stars, a verdict and a warranty chip show on each thing.", number: 5),
        ]),
        part("shop", "Shops", "building.2.fill", "B83F79", picture: "guide-shop",
             circles: [Circle(1, x: 0.5, y: 0.18), Circle(2, x: 0.5, y: 0.36), Circle(3, x: 0.5, y: 0.52), Circle(4, x: 0.5, y: 0.68)], [
            Line("Settings, Shops lists every shop with its orders and returns.", number: 1),
            Line("Keep the return address and the days to return.", number: 2),
            Line("Keep the shop's mail address; Write to the shop uses it.", number: 3),
            Line("Return rules are your own words; a new return shows them.", number: 4),
        ]),
        part("year", "Year in orders", "chart.bar.fill", "2E8B57", picture: "guide-year",
             circles: [Circle(1, x: 0.8, y: 0.14), Circle(2, x: 0.5, y: 0.32), Circle(3, x: 0.5, y: 0.52), Circle(4, x: 0.5, y: 0.72), Circle(5, x: 0.5, y: 0.9)], [
            Line("Pick the year at the top.", number: 1),
            Line("Orders, things, spent, returned and refunded for that year.", number: 2),
            Line("On time shows how many of the collected orders were not late.", number: 3),
            Line("Paid most with and the top five shops close the page.", number: 4),
            Line("Save receipts folder keeps the year's invoices and receipts together.", number: 5),
        ]),
        part("settings", "Settings", "gearshape.fill", "4F5BD5", picture: "guide-settings",
             circles: [Circle(1, x: 0.80, y: 0.215), Circle(2, x: 0.93, y: 0.351), Circle(3, x: 0.90, y: 0.524),
                       Circle(4, x: 0.92, y: 0.647)], [
            Line("How it works and What's new open this guide and every version.", number: 1),
            Line("Before the native app keeps PackTrack 1.0 to 1.16 word for word.", number: 2),
            Line("Bring in my PackTrack history shows the counts first and a proof after.", number: 3),
            Line("Backups save everything, or a file the old PackTrack can read.", number: 4),
            Line("Below: pickup places, away days, safety copies, iCloud and the reminder switches."),
        ]),
        part("signs", "Signs in this app", "info.circle.fill", "4F5BD5", signs: signs, [
            Line("Every mark and colour in the app means one thing."),
            Line("This list says what each one means."),
        ]),
    ]
}
