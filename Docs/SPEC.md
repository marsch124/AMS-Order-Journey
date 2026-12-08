# AMS Order Journey 0.1: specification

The native iPhone, iPad and Mac (iPad edition) app that grows out of the web app AMS PackTrack 1.0 to 1.16. The old app is described in [PACKTRACK-SPEC.md](PACKTRACK-SPEC.md); everything there still holds unless this file says otherwise. Code: `Core/Sources/JourneyCore` (rules, data, tested with `swift test --package-path Core`) and `App/Sources` (screens). Words for the app: `ChangeLog.swift` (What's new), `Guide.swift` (How it works and Signs), `PackTrackHistory.swift` (PackTrack 1.0 to 1.16, word for word).

## 1. Data model

One file `orders.json`: `{ "format": 1, "orders": [...], "unreadableOrders": [...], "imports": [...] }`. `format` is 1; a file with a higher number is never written by this version. Days are text `"2026-12-08"` (a calendar day, never a moment). Moments are `"2026-12-08T09:12:44.001Z"`, whole milliseconds.

Every unknown field in an order, thing, return or follow-up is kept as it was (`extra`) and written back, so an older device never drops a newer field. An order that cannot be read is kept whole in `unreadableOrders`; an item or follow-up that cannot be read is kept in the order's `extra` (`unreadableItems`, `unreadableTodos`). Booleans may be true/false, 0/1 or text; a quantity may be a number: all are read.

### 1.1 Order (PackTrack's 21 fields, same names)
`id, createdAt (PackTrack's own ISO moment, sort key), shop, orderNo, ordered, due, dueTo, carrier, tracking, trackUrl, total (text as written, "1 299 kr"), note, pickup, mailUrl, estimated, phase ("", "shipped" or "collect"), phaseAt, got (collected tick for an order without things), colour (one of coral, sun, mint, sky, lilac, rose, teal, kraft, or ""), items, todos`.
New fields: `meta {createdAt, modifiedAt, deletedAt}`, `pickupCode, collectBy (last day to collect), claim, claimNote, files [Attachment]`.
A PackTrack order has no `meta`: its creation moment becomes the first stamp.

### 1.2 Thing (item): PackTrack's 9 fields
`id, name, qty, img (web address or "data:image/jpeg;base64,..."), due, got, gotAt, phase, ret`.
New: `stars (0 to 5), verdict ("", keeper, returned, given), evalNote, evalAt, used ("", yes, no), again (true/false/none), photoFile, warrantyUntil, serial, files [file names]`.

### 1.3 Return (`ret`): PackTrack's 9 fields
`phase (todo = Sending back, sent = Sent back, done = Refunded), reason, by, no, url, amount, openedAt, sentAt, doneAt`. A return without one of the three phases is no return.
New: `dropOff, tracking, refunded (what came back; "" = not checked), labelFile, receiptFile`.

### 1.4 Follow-up (todo)
`id, text, due, done, doneAt`.

### 1.5 Attachment (a paper)
`id, kind (invoice, receipt, label, manual, photo, other), name, file, addedAt`. The bytes are a file of their own in the folder `Files` beside `orders.json`.

### 1.6 Import record
`at, from, exportedAt, ordersInFile, added, updated, items, pictures, returns, followUps`; shown under "Brought in before" in Settings.

### 1.7 Shop colours
Eight, in PackTrack's order: coral E0492C, sun D38F06, mint 1F9A6E, sky 2F7FD0, lilac 7D55D0, rose D33F83, teal (kept as a name so PackTrack orders keep it; drawn as ink 3D4FA8, no teal), kraft B8652A. Automatic colour: hash h = h*31 + UTF-16 unit (32 bits) over the lower-cased shop name (the id if no shop), modulo 8.

## 2. Rules (Rules.swift)

- Everything is worked out, never stored: arrival, lateness, the next day.
- `allIn`: without things, the `got` tick; else every thing settled (ticked in, or its return Refunded).
- `effDue`: earliest day among things not yet in (else `due`). `lastDue`: latest of those (else `dueTo`, else `due`).
- Status: all in = Collected (done); no readable last day = Coming (wait); last day before today = Late; first or last day today = Today; last day within 2 days = Almost here (soon); else Coming.
- Home order: Late, Today, Almost here, Coming, Collected; inside a group by last day (a day before no day), then newest. Collected: newest first.
- Phase: Ordered, On its way (shipped), Ready to collect (collect), Collected (arrived). Only the two middle steps are stored; Collected comes from the ticks. With phases on things, the furthest-on parcel leads, and the card says "1 of 3". One step along: Ordered > On its way > Ready to collect > Collected > Ordered.
- `setPhase` (whole order): Collected ticks every thing with today's day and clears phases; going back from Collected unticks everything. `setItemPhase` (one thing) the same for one. `toggleGot` ticks or unticks one. `stepReturn`: sets the step, stamps `sentAt` / `doneAt` once.
- Return-by suggestion: 14 days from the day the thing came (else the order's last arrival, the thing's day, the order's day).
- Suggested follow-ups (at most 3, none already there by name): Collect it (day before the last day, or today if within a day); Chase the shop (3 days after the promised day, or today if late); Return window closes (14 days after arrival, not when a return exists); Register the warranty (5 working days after arrival).
- Working days skip Saturday, Sunday and Swedish holidays (red days plus Midsummer Eve, Christmas Eve, New Year's Eve; Easter days from the Gregorian algorithm).
- Second mail for the same order (`merge`): fills only empty fields, the phase only moves forward, things are matched by name (equal, or one has 1 to 3 digits more, 4 letters minimum), new things are added, follow-ups are added.
- Keep or return?: a thing that is in, has no verdict and no return, 3 days after it came. Used it?: a Keeper, never asked, 30 days after it came.
- Amounts are read from text ("1 299 kr", "1.299,50 €"), added per currency (kr, EUR sign, $, pound sign, none). Still owed: every return not Refunded. Less than owed: Refunded, `refunded` smaller than `amount`.
- Warranty ending: within 30 days and not over.
- Spending: per shop and per month ("2026-12") from totals that can be read, per currency. Shop score: orders, on time, late, returned, average stars.
- Search (Orders): shop, order number, tracking, note, carrier, pickup, thing name, serial, verdict note. Search (My things): thing, shop, serial, note, order number.

## 3. Bringing history in and backups (Transfer.swift, DataGuard.swift)

Files read: PackTrack's export `{"app":"AMS PackTrack","format":"amspt-backup","version":1,"exportedAt":...,"data":{"version":1,"orders":[...]}}`; a bare `{"version":1,"orders":[...]}`; this app's own `{"app":"AMS Order Journey","format":"amsoj-backup","version":1,...}`. Problems: not JSON, not a backup, no orders.

1. Preview: counts of orders (readable and unreadable), things, pictures, returns, follow-ups, ticks, set beside what is here now. Nothing is saved yet.
2. A safety copy "Before bringing in" is made first (if anything is here). If it cannot be made, nothing is brought in.
3. Bring in: orders whose id is already here stay exactly as they are (the same file twice changes nothing; a removed order stays removed). Unreadable orders are kept as they were. An import record is added.
4. Proof: every order of the file is here with at least as many things and follow-ups, and every unreadable one is kept. Green line with the counts, or a red line saying nothing was removed.

Backups: "Save a backup of everything" writes `AMS Order Journey backup <day>.json` (all orders, also removed ones). "Backup for PackTrack" writes `AMS Order Journey for PackTrack <day>.json` in PackTrack's own format and fields only (live orders; new fields left out). My things Export writes `AMS Order Journey things.csv` (semicolons; one row per thing: shop, order number, ordered, thing, qty, total, arrived, verdict, stars, return, return amount, refunded, warranty until, serial).

Safety copies: in `Safety copies`: one "Daily <day>" copy a day (60 kept), "Before bringing in", "Before restore", "Could not be read <fingerprint>" (a damaged file parked), "Saved without iCloud". Each copy is read back and must hold as many orders and things as memory before it counts. Restore: puts everything back as in the copy after a "Before restore" copy; restored orders are stamped now, what is here but not in the copy is removed with a tombstone, never silently.

## 4. Reading orders in

- Paste mail: clipboard types in order: web archive (Mail on the Mac), HTML, rich text (rtfd, rtf), plain text. Under 20 characters: "Nothing to read yet".
- Mail file: `.eml`, `.emlx`, `.mbox`, `.msg` (Mime.swift: HTML part with `cid:` pictures put back, text part, subject, sender, attached files with a name). Also `.html`, `.txt`, `.webarchive` and pictures. Opened with the app (share sheet, Files) or dropped on iPad and Mac (mail, file, HTML, text, picture). An attached PDF is kept as Invoice, an attached picture as Photo, anything else as Paper, on Save.
- Photo: the words are read on the device (Vision, German, Swedish, English), then read like a mail text. Under 10 characters: "No words could be read".
- Reader: PackTrack's `reader.js`, unchanged, in a hidden web view. New: a pickup code found in the note becomes `pickupCode`; "last day to collect" becomes `collectBy`.
- Number: tracking number (6 characters at least); the delivery service is guessed from its shape (UPS, DHL, Amazon, PostNord, Deutsche Post, Post, PostNL, DPD, FedEx, GLS, Hermes) and the tracking page built; step On its way.
- Save: a new order whose order number already exists asks: fold it in, keep a second, or cancel. Shop pictures (web addresses) are fetched and kept inside the order (12 things, 7 seconds); one that cannot be fetched keeps its address.

## 5. Screens and identifiers

Tabs (`tab-orders`, `tab-timeline`, `tab-returns`, `tab-things`); Returns carries a badge with the number of things going back. Drop, toast (`toast`, `toast-undo`, 6 seconds), "Reading the mail" badge (`reading`).

- Orders: `orders-version`, `orders-settings`, search, chips `chip-open|todo|ret|done|all`, cards `order-<id>`, `orders-empty`, `orders-bring-in`, `orders-empty-filter`, bottom bar `orders-paste`, `orders-photo`, `orders-tracking`, `orders-add`. Tap opens, hold 0.52 s steps (the next colour sweeps), Undo in the toast. Accessibility action "Move to <step>".
- Order page `order-screen`: top card, `order-track`, `order-mail`, Where it is `phase-<step>`, Pickup `pickup-navigate`, `pickup-code` (sheet: `code-big`, QR), In the box `item-<id>`, `item-whole`, `item-info-<id>`, Keep or return? `order-keep-or-return`, `verdict-keep-<id>`, `verdict-return-<id>`, Used it?, `order-send-back`, Follow-ups `todo-<id>`, `suggest-<name>`, `todo-new`, Papers `papers-add`, Not here? (shown when late or a claim exists) `order-claim`, `claim-save`, Details, `order-edit`, `order-edit-top`.
- Claim sheet: Not received, Marked delivered but not here, Left at the wrong place, Damaged on arrival; a note; "Write to the shop" shares a ready text with the order number, day and tracking number.
- Editor: Cancel (`edit-cancel`, Escape), Save (`edit-save`), `edit-shop`, `colour-<name>`, `edit-carrier`, `edit-use-lead`, `edit-add-item`, `edit-remove`; title "Here's what I found", "New order" or "Edit order".
- Return sheet: `return-which`, `return-reason` and reason chips (Damaged, Faulty, Wrong item, Doesn't fit, Not as described, Never arrived, Changed my mind), `return-use-by`, `return-label`, `return-step`, `return-save`, `return-drop` ("Not going back", asks first and throws the return away).
- Thing sheet: `star-1..5`, `thing-verdict`, `thing-note`, `thing-again`, `thing-serial`, `thing-save`; 2 years and 3 years buttons add 730 or 1095 days to the day it came.
- Timeline: bands `timeline-band-overdue|days|undated`, `timeline-day-<day>`, pills `timeline-pill-<id>`, `timeline-order-<id>`. Days from today to the last day anything is due: 7 to 46 days.
- Returns: `returns-money`, `returns-owed`, `returns-short`, `returns-section-todo|sent|done`, `return-<order>-<item>`, `returns-empty`.
- My things: `things-scope`, `things-filter`, `thing-<order>-<item>`, `things-export`, `bar-month-...`, `bar-shop-...`, `shop-<name>`.
- Settings: `settings-version`, `settings-guide`, `settings-whatsnew`, `settings-packtrack-history`, `settings-bring-in`, `settings-preview-line`, `settings-import-card`, `settings-import-confirm`, `settings-import-cancel`, `settings-proof-good|bad`, `settings-problem`, `settings-import-<n>`, `settings-backup`, `settings-backup-packtrack`, `copy-<name>`, `copy-restore-<name>`, `settings-copies-empty`, `settings-icloud`, `settings-sync-now`, `settings-reminders`, `settings-done`.
- How it works `guide-screen`, `guide-part-<id>`, `guide-picture-<id>`, `sign-<id>`; What's new `whatsnew-screen`, `whatsnew-<version>`.

## 6. Reminders (Reminders.swift)

All at 09:00, planned again each time the app goes to the background, at most 60 (soonest first); a tap opens the order. One switch (`reminders`) turns them all off.
| Id | Day | Title |
|---|---|---|
| due | next day to wait for | Arriving today |
| late | last day + 1 | Not here yet |
| collect | collect-by day - 1 | Collect it tomorrow at the latest |
| ret | return-by day - 3 | Send it back in 3 days |
| verdict | day it came + 3 | Keep or return? |
| used | day it came + 30 (Keepers) | Used it? |
| warranty | warranty end - 30 | Warranty ends in 30 days |
| todo | the follow-up's day | its own text |
Not planned when the day is past, or when it is today and it is already 09:00 or later.

## 7. iCloud store (Store.swift)

One shared file in the app's iCloud folder (`iCloud.com.schabbauer.AMSOrderJourney`, Documents), plus this device's own full copy outside iCloud (read first, written at every save). Orders merge record by record (newest `modifiedAt` wins; equal times settle the same way on every device; removed orders keep a tombstone for good). Saves wait 0.4 s. The six safety rules:
1. A device with nothing never writes an empty file (`holdsNothing`). On a new device iCloud is given up to 10 s to say what exists; the app goes on, and nothing is written until iCloud has listed its folder.
2. A file that exists but is not downloaded is waited for (state waiting), never replaced; changes are kept on the device and sent later.
3. A damaged file is parked untouched under Safety copies; a person decides.
4. A file from a newer version is never written by this older one (`needsUpdate`).
5. Two devices writing at once: iCloud's conflict copies are merged in, then cleared.
6. A change of Apple account never merges one account's data into another's; the old local copy is set aside ("From another iCloud account ...").
Every write is proved first (the bytes decode again and hold as many orders and things). Settings shows "Your orders are in iCloud" or "only on this device", the state, the last sync and Check iCloud now. `-demo` (invented sample orders, temporary folder) and `-uiTesting` never touch iCloud.

## 8. Other

- iPhone search (Spotlight): every live order (title "shop - thing", the order number, status and thing names), opens the order.
- Papers: shared with the share sheet; removed with a long press.
- Removing an order asks first and leaves a tombstone; today's safety copy still holds it.
- Look: full colour, compact, SF Symbols, day and night; Cancel and Save on every edit sheet, Escape cancels.

## 9. Deliberately not in 0.1

- The Lock Screen live card and sharing an order with Anna: both came in 0.2 (section 10).
- No tracking lookup inside the app: Track this parcel opens the carrier's page.
- No mail account is read; mails come in only by Paste mail, a mail file, a drop or a photo.

## 10. Version 0.2 (8 Dec 2026)

Everything in sections 1 to 9 still holds unless this section says otherwise. Code: `Core/Sources/JourneyCore/{Round02,Intake02,Today02,Returns02,Money02}.swift` (rules, testable) and `App/Sources/*02*.swift` (screens).

### 10.1 Stored data: format 2
- `orders.json` is now `{ "format": 2, "orders", "unreadableOrders", "imports", "shops", "places", "away" }`. The three lists are written only when not empty and are read lossily (one broken record never drops the rest). Merged record by record like orders (newest `modifiedAt` wins, tombstones via `meta.deletedAt`).
- A 0.1 device meets format 2 as "a file from a newer version": it never writes (`needsUpdate`) until updated. Update every device.
- New order fields (kept in `extra`, so an older device keeps them): `preorder` (flag), `paidWith` (card, klarna, invoice, swish, paypal, applePay, giftCard, other), `payBy` (day), `totalKr` (text, e.g. "1 015 kr"), `totalKrFor` (the total text the figure was made from), `leftPhoto` (file id), `chasedAt` (day), `mailUpdatedAt` (day), `mailUpdateNote` (words), `sharedAt` (day).
- New thing fields: `buyAgainOn` (day), `sentToPackingAt` (day).
- New return fields: `exchange` (flag), `packedPhoto` (file id), `chasedAt` (day).
- `ShopInfo`: `id, meta, name, returnAddress, returnDays ("30" or ""), returnRules, email`. Matched to orders by `Rules.nameKey(name)`. Created on the first Save with something typed; removed with a tombstone.
- `PickupPlace`: `id, meta, name, hours` (7 entries, Monday first, "08:00-21:00", "" = closed or not known), `note`. Matched by `Rules.nameKey` to an order's `pickup`.
- `AwayDays`: `id, meta, from, to` (days), `note`. `covers(day)` is from to to, both included.
- UserDefaults: `intake02.pages` (shop pages waiting from the Share extension), `rate02-<CUR>-<day>` (rate cache, one per day and currency). Photos kept with `store.keepFile`; removing a photo only clears the field, the file stays.

### 10.2 Today (Today02.swift)
- First tab `tab-today` (sun.max.fill, olive 6B8E23 = `Theme.todayPart`, the only new colour). Opens first at every launch.
- Sections, only those with rows, in this order (`TodayPage.sections(data, today:)`): Arrives today (not collected, not at pickup, status Today); Ready to collect (pickup groups); Returns to send soon (step To send, return-by day within 3 days or past; one line per thing: "send back by 9 Dec", "send back today", "send back, 2 days late"); Follow-ups due (open, day today or earlier); Pay by soon (`payBy` within 7 days: "Pay by 12 Dec", "Pay today", "Pay by 3 Dec · 5 days late"); Buy again (`buyAgainOn` today or earlier). Empty: "Nothing for today." (`today-empty`).
- Ids: `today-screen`, `today-settings`, `today-arrives-N`, `today-returns-N`, `today-followups-N`, `today-payby-N`, `today-buyagain-N`.
- Pickup group (`pickup-group-N`, lines `pickup-group-order-<orderID>`): one purple (`Theme.collect`) card per place, earliest collect-by first: "ICA Kvantum Hageby · 2 parcels · codes 4417, 8820 · collect by 13 Dec"; a parcel is an order at the collect step; one line per order ("Café Sol · 3 things · 1 of 3 here  8820"). Shown on Today and on Orders under "To collect" (Waiting filter, no search).
- Opening hours: "Open now · closes 21:00", "Closed now · opens 08:00", "Closed now · opens tomorrow 08:00", "Closed now · opens Tue 08:00". Shown on the order's Pickup card and in the group; nothing when no hours are kept. Editor: switch + two time pickers per day, note, "Remove this place". Ids `settings-places`, `place-row-<name>`, `place-add`, `place-name`, `place-open-D`, `place-from-D`, `place-to-D` (D 0 = Monday), `place-note`, `place-save`, `place-cancel`, `place-remove`, `place-hours`.
- Away days: Settings, Away days. Line "Arrives while you are away (18 Dec – 1 Jan)", or for a parcel at pickup whose collect-by day is inside: "Collect-by day is while you are away (…)". Checked on the first and last expected day and the collect-by day of orders not all in. Airplane in sky blue (`Theme.timeline`), white on cards. Ids `settings-away`, `away-row-<id>`, `away-add`, `away-from`, `away-to`, `away-note`, `away-save`, `away-cancel`, `away-remove`, `away-line`.
- `Order.hereLine`: "3 of 4 here", only when the order has several things and at least one is in. Used on the card sub-line, the order page, pickup lines, the Lock Screen card. The phase split "Ready to collect · 1 of 3" is a different count (things at that step).
- Sunday summary: local notification Sundays 18:00, "This week: 3 parcels expected, 1 to collect, 2 returns to send" (zero parts left out; empty week = none). `TodayPage.week(data, start:)`: expected = not at pickup with an expected day in the 7 days from that Sunday; collect = every order at pickup; returns = return to send with return-by day within day 7. Plans the next 4 Sundays (ids `sunday-<day>`), again on every data change (1.5 s later), on coming to the front and inside `Reminders.plan`. Switch `settings-sunday` (default on). Tap opens Today.
- Lock Screen card: Live Activity (`Extensions/Widgets/JourneyLiveCard.swift`, started by `LiveCard.sync`). At most 2: a parcel ready to collect ("Ready to collect") or arriving today ("Arrives today"): shop, headline, place or carrier, "3 of 4 here", the pickup code big, the shop colour behind. Dynamic Island: icon and code. Ends when collected or after the day. Switch `settings-lockcard` (default on). Not on the Mac, not in `-demo` or `-uiTesting`.

### 10.3 Getting orders in (Intake02.swift)
- Several mails: a pasted text is cut at a line of 8 or more "=" or "*", 24 or more dashes, an mbox "From a@b" line, or a "From:" header block followed by "Subject:" after a mail that already has words. A dropped or picked set of files (button "Files", `orders-mail-files`) does the same. When a text is cut, only plain text is read. Sheet "Mails found": headline "3 mails: 2 new orders, 1 update" (also "N already known", "N not readable"); rows box = new order (coral), circle arrows = update (blue), equals = nothing new (grey); Cancel (Escape), main button "Add all". Ids `intake-headline`, `intake-row-N`, `intake-cancel`, `intake-add-all`.
- Quiet update (`Intake02.twin/apply/changeNote`): same order number or same tracking number, and the same shop when both name one; merged with `Rules.merge`; sets `mailUpdatedAt` and `mailUpdateNote` ("On its way · tracking added", "delivery day changed", "pickup code added", "2 things added"); a mail that adds nothing changes no stamp. One mail: no editor, toast "Nordhem updated: On its way · tracking added" with Undo. Order page line `order-mail-update`: "Updated from a mail on 8 Dec: …".
- Mail rule on the Mac: folder `Inbox` beside the orders in the iCloud container (iCloud Drive, AMS Order Journey, Inbox). At launch and whenever the app comes forward (once the store is ready, waiting up to 30 s) every `.eml` and `.emlx` is read (coordinated), added or folded in, then moved to `Inbox/Read`; unreadable to `Inbox/Not read`. Toast "Mail rule: 2 new orders, 1 order updated". Files still in the cloud are read next time. Off in `-demo` and `-uiTesting`. Settings row with `mailrule-card`, `mailrule-lines`, `mailrule-save-script` (exports "Order Journey mail rule.applescript": a handler for Mail rules plus `on run` for selected mails, writes `source of m` as .eml into `~/Library/Mobile Documents/iCloud~com~schabbauer~AMSOrderJourney/Documents/Inbox/`), `mailrule-read-now`. Not proven on a real Mac: Mail's script host may need a permission once, or refuse.
- Scan label: `Scan label` (barcode.viewfinder) in the editor under the tracking number and on the order page until collected. Camera (DataScanner) and "Pick a photo of the label" (Vision barcodes); on the Mac, in the simulator or with the camera refused only the photo. Fills the tracking number, the carrier only when empty and when its shape tells, and the tracking link. Shapes (`Intake02.carrier`): UPS, Bring (37 + 18 digits, or ending NO), PostNord (73…, or ending SE, DK, FI, or 0037…), Instabox IB…, Budbee BB…, DHL (340…, JJD…, 10 digits). Bring, Instabox and Budbee are best guesses. Ids `scan-label`, `scan-camera`, `scan-photo`, `scan-cancel`.
- Share from a shop page: the Share extension script `PagePeek.js` reads JSON-LD Product (also in @graph, offers or AggregateOffer), then Open Graph and `product:price`; shows a small card "Added to Order Journey — open the app to finish" (Done; closes after 2.5 s; "Nothing to add from this page." when empty) and saves with `Handoff.put`. The app takes it with `Handoff.take()` when it comes forward and opens the new-order editor filled: shop, one thing (name, picture address fetched on Save), total from the price ("1 299 kr", "€49.90"), ordered today, note "From the web page <address>". One page at a time.
- Photo where it was left: card "Where it was left" (photo.fill, lilac) from On its way; photo kept at 1600 px; shows at 72 pt; tap opens it big. Ids `left-photo-card`, `left-photo`, `left-photo-add`, `left-photo-big`, `left-photo-done`.
- Pre-order (`edit-preorder`): `Rules.status` returns Coming (wait) for an open pre-order, so it is never Late or Today; no delivery-day or late reminders (collect-by ones still fire); the scorecard ignores them for lateness; the day field is "Release day"; own group "Pre-orders" (`orders-preorders`) at the end; card and page say "Release 14 Feb" (`order-preorder`). The timeline places it by its release day, never in Overdue.

### 10.4 Returns (Returns02.swift)
- Write to the shop (`order-chase-card`, `order-write-shop`, `order-chased`, `order-shop-mail`): card only while the order is Late. Mail to `ShopInfo.email`, subject "Where is my order NH-55821?", body with the order number, the order day, the expected day and "N days late"; on the Mac the share sheet. Only when really sent, `chasedAt` = today and the card says "Shop asked on 8 Dec". With no mail kept: a grey line and "Keep its mail address". `Returns02.lateMail`.
- Pack today (`returns-pack`, `returns-pack-tick-<orderID>-<itemID>`): top of Returns; returns in Sending back whose return-by day is within 3 days or past (no day set = not shown); "by 10 Dec", "2 days late" (red), "Last day today". Tick = Sent back (`sentAt` = today) with Undo. `Returns02.packToday`.
- Print label (`return-print-label`): a label file goes to the system print dialog; a link is downloaded (PDF or picture printed, or the page printed). The old row reads "Show or share the label".
- Packed photo (`return-packed-photo`, `return-packed-camera`, `return-packed-library`): kept as `packedPhoto`, 64 pt, tap = big.
- Exchange (`return-kind`): Refund / Exchange. Exchange steps: Sending back, Sent back, Replacement here (stored todo, sent, done); no "Money back" fields; not in Still owed and never "less than owed" (`Rules.owed`, `Rules.shortRefund`). Returns sections: "Sent back — waiting for the money or the replacement", "Refunded · Replacement here". Words from `ReturnInfo.word(of:)`, `tab(of:)`, `phaseWord`, `nextWord`, `moneyOwed`.
- No refund yet (`returns-no-refund`, `return-no-refund`, `return-ask-refund`): in Sent back, 14 or more days after `sentAt`, not an exchange: row "No refund yet after 16 days" (rose); return page section with "Shop asked on …" and "Ask about the refund" (mail with return number, sent day, tracking, amount; sets `ret.chasedAt`). `Rules.suggestions` adds "Ask about the refund".
- Shops: Settings, Shops (`settings-shops`, `shops-list`, `shop-row-<nameKey>`: "3 orders · 1 return · 30 days to return"); order page row `order-shop-link`; shop page fields `shop-address` (`shop-copy-address`), `shop-days` (Not known, 7 to 100; an odd stored value stays), `shop-email`, `shop-rules`, `shop-save`, `shop-cancel`, `shop-remove` ("Remove what is kept about …"). Starting a return suggests the return-by day from the shop's days ("Nordhem gives you 30 days: that is …", else "Most shops give you 14 days") and shows "Send it to" with `return-address`, `return-copy-address` and the rules.

### 10.5 Money (Money02.swift)
- Usual delivery time: median workdays (ordered to last thing ticked, `Days.isWorkday`) over the shop's collected, non-pre-order orders; needs 2. Fills `due` and `estimated` of a new order with no expected day (end of the editor's tidy). Line `order-usual`: "Nordhem usually takes 4 workdays (5 orders)". Order page only.
- Kronor: `Money02.code/isForeign/kronor/parseRate/needsKronor/setKronor/totalWords`. Rate from `api.frankfurter.app/latest?from=<CUR>&to=SEK`, cached per day and currency; run at start, when the app becomes active and after saving an order; offline nothing happens. "€ 89,00 · about 1 015 kr". `Rules.spendByShop/ByMonth` count `totalKr` when present. `totalKrFor` makes an edited total convert again.
- Paid with (`edit-paidwith`), Pay by (`edit-payby`, Klarna and Invoice only; "You get a reminder the day before."), line `order-paidwith`: "Paid with Klarna · pay by 10 Jan". Reminder `pay-<order>` at 09:00 the day before: "Pay by tomorrow". The pay card is indigo.
- Year in orders (`settings-year`, `year-picker`, `year-orders/things/spent/returned/refunded/ontime/payway`, `year-top-shops`): a year is the year of the ordered day (else the created day). Spent in kr, "(n not in kronor yet)" for a foreign total without a figure; On time = share of collected orders; top 5 shops by spend. `Money02.summary(_:year:)`.
- Receipts folder (`year-save-receipts`): `.fileExporter` with a folder named "Order Journey receipts 2026"; files "2026-03-14 Nordhem NH-55821.pdf" (second one " (2)"); only papers of kind Invoice or Receipt. Disabled when none.
- Buy again (`thing-buyagain-1/3/6/12`, `thing-buyagain-day`, `thing-buyagain-clear`): saved with the sheet's Save. Reminder `again-<item>` at 09:00: "Time to buy again?".
- Older than a year (`orders-older`): collected or settled orders whose last day (last tick, return done day, else ordered day) is more than 365 days back and with no open return; a closed group at the very end; while searching nothing is folded. `Money02.isOlderThanYear`.
- Reminders: at most 56 (was 60) to leave room for the four Sunday summaries.

### 10.6 Sharing
- Share an order (`order-share`, `order-sharedat`): share sheet with a readable text (shop · order number, things, "Expected: …" or "Release …", "Collect at: place, code …, by …", "Tracking: link") and the file "Nordhem NH-55821.orderjourney". On completion `sharedAt` = today ("Shared on 8 Dec").
- The `.orderjourney` file: JSON `{"kind":"orderjourney-order","format":1,"order":{…}}`, a lean copy: shop, order number, days, carrier, tracking, pickup and code, collect-by, phase, colour, pre-order flag, things (name, quantity, phase, ticks, web pictures only). No money, notes, mail link, papers, photos, follow-ups or returns. Type `com.schabbauer.orderjourney.order` (extension `orderjourney`, exported, Viewer document type). Opened with `onOpenURL`, then `Money02.receive`: a new id is added; the same id is merged into the existing order with `Rules.merge` (never replaced); the id of a removed order is added as a new order. Toasts "Added the Nordhem order that was shared with you", "Updated your Nordhem order from the shared one", "That is not an Order Journey order." A file with `format` above 1 is unreadable.
- Add to AMS Packing (`thing-to-packing`, `thing-in-packing`): on a thing that came. Hand-over: the named pasteboard `com.schabbauer.handoff.packing`, one item of type `com.schabbauer.packing.thing`, UTF-8 JSON, expires after 5 minutes; then `amspacking://add-thing` is opened. All keys always present:
  `{"name":"Wool socks","shop":"Nordhem","price":420.0,"currency":"SEK","boughtOn":"2026-09-29","warrantyUntil":"","serial":"","orderNo":"NH-55300","photo":"<base64 JPEG or null>","receipt":"<base64 file or null>"}`
  `price`: number or null (only when the order has one thing: the order total as written, in its own currency). `currency`: ISO code or "". `boughtOn`, `warrantyUntil`: "yyyy-MM-dd" or "". `photo`: your own photo of the thing, else the shop picture, JPEG, at most 300 000 bytes raw, else null. `receipt`: the first Invoice or Receipt paper, at most 2 000 000 bytes raw, else null; the receiver tells PDF from picture by the first bytes (`%PDF`, JPEG, PNG). If the address cannot be opened the pasteboard is emptied, a toast says "AMS Packing could not take it yet — its next version will" and nothing is marked. On success `sentToPackingAt` = today. AMS Packing must read this in its next version.

### 10.7 Marks and colours added
Olive sun = Today. Airplane (sky blue) = away. Envelope badge, coral = changed by a mail; red = ask the shop (late). Rose box = Pack today. Building = a shop. Lilac photo = where it was left. Grey dot groups = Pre-orders and Older than a year. Indigo = paying. No other new colour.
