import Foundation

// "What's new": every version, newest first. All words are plain English.

public struct ChangeEntry: Sendable, Equatable, Identifiable {
    public let version: String
    public let date: String
    public let new: [String]
    public let changed: [String]
    public let fixed: [String]
    public var id: String { version }
}

public enum ChangeLog {
    public static let entries: [ChangeEntry] = [
        ChangeEntry(version: "0.1", date: "8 Dec 2026", new: [
            "AMS Order Journey is the native iPhone, iPad and Mac app that grows out of the web app AMS PackTrack (1.0 to 1.16).",
            "Your whole PackTrack history comes across: every order, thing, picture, return, follow-up and tick.",
            "Four tabs: Orders, Timeline, Returns and My things. Settings opens with the gear on Orders.",
            "Orders shows one coloured card per order, in groups: Late, Today, Almost here, Coming and Collected.",
            "A card shows the shop, the thing, the day or days, the delivery service, the step and a big day count.",
            "Hold a card for half a second to move it one step along. The next colour sweeps across while you hold.",
            "After every step an Undo button puts the order back exactly as it was.",
            "Chips along the top filter the list: Waiting, Follow-ups, Returns (only when something is going back), Collected and Everything.",
            "The search box finds a thing, a shop, an order number, a tracking number, a serial number or a note.",
            "Paste mail reads an order mail from the clipboard. It takes HTML, a web archive from Mail on the Mac, or rich text.",
            "PackTrack's own mail reader does the reading, unchanged, so it finds the same things it always found.",
            "A sheet then shows what was found and what was not. You can correct every field before you save.",
            "If the order number is already there, you can fold the new mail into that order or keep a second one.",
            "A mail file (.eml) can be opened with the app, or dropped on the app on iPad and Mac. Its attached invoice PDF is kept with the order.",
            "Photo reads a receipt or a parcel label from a picture. The reading happens on the device.",
            "Number makes an order from a tracking number alone. The delivery service is guessed from the number. Add makes an order by hand.",
            "Pictures from the shop are saved inside the order, so they show without a network.",
            "The order page starts with a coloured top card: the thing, its state, the day count, the dates and the delivery service.",
            "Track this parcel and Open the mail are buttons on the top card when the order has a link.",
            "Where it is shows all four steps side by side. One tap sets the whole order to a step.",
            "Pickup shows a small map, a Navigate button, the last day to collect and the pickup code.",
            "The pickup code opens big, with a QR code, to show at the counter.",
            "In the box lists the things. Tap one to tick it off, hold it to move that one parcel along, tap the i for its verdict.",
            "Keep or return? asks three days after a thing came, while you can still send it back.",
            "Used it? asks a month after you kept a thing.",
            "Send something back is a dashed button on the order page. Send something else back appears once one thing is going back.",
            "Follow-ups holds your own to-dos. The app also suggests some, such as Chase the shop and Register the warranty, each with a day.",
            "Papers keeps invoices, receipts, return labels and manuals with the order. Each can be shared.",
            "Not here? appears when an order is late. It notes the problem and writes a ready text to the shop.",
            "Details shows the order number, the order day, the total, the tracking number and your note.",
            "The return sheet takes the reason, a return-by day (it offers 14 days), the money back, the return number and the return link.",
            "It also keeps the return label, the place where you handed it in (with Navigate), the return tracking number and a photo of the drop-off receipt.",
            "A return goes Sending back, Sent back, Refunded. When the money comes back you write how much, and a warning shows if it was less than owed.",
            "Not going back takes a return away again, after asking.",
            "The thing sheet takes stars, a verdict (Keeper, Returned, Given away), a note, your own photo, Used it? and Would buy again.",
            "It also takes the warranty end day (2 years and 3 years buttons), the serial number and the manual.",
            "Timeline lists what is overdue, then every day from today with what arrives, what to chase, what to send back and what to collect.",
            "Returns shows how much money is still owed, then every return by step.",
            "My things shows everything that came, with Things, Money (spending per month and per shop) and Shops (on time, late, returned, stars). Export saves a CSV.",
            "Settings: bring in your PackTrack history. The counts in the file and here now show before anything is saved, and a proof shows afterwards.",
            "Settings: save a backup of everything, or a backup file the old PackTrack can read.",
            "Settings: a safety copy is made every day, one before bringing in history and one before a restore. Each can be restored.",
            "Settings: iCloud shows whether your orders are in iCloud and when they last synced. Check iCloud now syncs at once.",
            "Orders sync between your devices through iCloud. Your changes are merged, never written over each other.",
            "Reminders at 9:00: arrival day, a parcel gone late, last day to collect, send-back deadline (3 days before), Keep or return?, Used it?, warranty ending (30 days before) and follow-ups. One switch turns them all off.",
            "Orders and things can be found from the iPhone's own search.",
            "What's new keeps PackTrack 1.0 to 1.16 under Before the native app.",
            "How it works has a picture of every screen, and Signs in this app explains every mark and colour.",
            "Not in 0.1 yet, planned for 0.2: the Lock Screen card while a parcel is out for delivery, and sharing an order with Anna.",
        ], changed: [], fixed: []),
    ]
    public static var newest: ChangeEntry { entries[0] }
}
