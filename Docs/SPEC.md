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

- The Lock Screen live card while a parcel is out for delivery (planned for 0.2).
- Sharing an order with Anna (planned for 0.2).
- No tracking lookup inside the app: Track this parcel opens the carrier's page.
- No mail account is read; mails come in only by Paste mail, a mail file, a drop or a photo.
