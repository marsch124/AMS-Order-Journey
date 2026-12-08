# AMS PackTrack v1.16 — rebuild specification

Source: `/private/tmp/claude-501/s/996171222552/scratchpad/packtrack/index.html` (3604 lines, 214,807 bytes, one `<script>` IIFE, lines 939-3601). Line numbers below refer to that file. Other files in the folder: `service-worker.js`, `manifest.webmanifest`, `version.json` (`{"version": "1.16"}`), `icons/` (icon-180/192/512/512-maskable PNG), `tools/make_icons.py`. There is no dark mode (no `prefers-color-scheme`), no server, no network use except: fetch of product images to cache them, `version.json` update check, Maps/tracking links.

The app version shown in the UI is `VERSIONLOG[0].v` (single source of truth).

---------------------------------------------------------------------

## 1. DATA MODEL

### 1.1 localStorage keys (all of them)

| Key | Type | Meaning |
|---|---|---|
| `amspt.v1` | JSON string | THE STATE: `{ "version":1, "orders":[Order…] }` (2 fields). Written by `save()` (JSON.stringify(state)) after every change. |
| `amspt.snapshots` | JSON string | Array (newest first, max `SNAP_MAX = 10`) of Snapshot objects (see 1.6). |
| `amspt.lastBackup` | string of integer ms-since-epoch | Time of last real backup (export/copy/restore). Only used for the "Last backup: 12 May 2026" line and the nudge. |
| `amspt.nudgeSnoozed` | string of integer ms | When the user dismissed the backup nudge (X). |

(Service worker caches are not data.)

Top-level state has exactly 2 fields: `version` (always 1; never read for logic, always written as 1) and `orders` (array). `load()` returns `{version:1, orders:[]}` if the key is missing, unparseable, or `orders` is not an array. `normalise(s)` mutates and returns `s`, so any other unknown top-level key in a stored state would survive in memory and be re-saved (none exist in practice).

### 1.2 Order — 21 stored fields (no derived fields are stored)

Dates are plain local-calendar strings `"YYYY-MM-DD"` (empty string = none); parsed with `new Date(y, m-1, d)` (local midnight). Timestamps `createdAt` is a full ISO-8601 UTC string. All strings default to `''`.

| # | Field | Type | Meaning |
|---|---|---|---|
| 1 | `id` | string | `Date.now().toString(36) + Math.random().toString(36).slice(2,7)`. Orders without an id are DROPPED by normalise. Must be preserved verbatim (snapshots/undo/merges key off it). |
| 2 | `createdAt` | ISO string | Creation time. Sort key for newest-first. If missing → normalise fills `new Date().toISOString()`. |
| 3 | `shop` | string | Shop name (editor defaults blank to `"Order"`). Also seeds the automatic colour. |
| 4 | `orderNo` | string | Shop order number; whitespace stripped by reader. Used to detect duplicates on save (exact string equality). |
| 5 | `ordered` | date | Order date. |
| 6 | `due` | date | Promised delivery date (start of a window) — or "last day to collect" for ready-to-collect notices. |
| 7 | `dueTo` | date | End of a delivery window; `''` when single day. Editor enforces `dueTo > due` (swaps if reversed, clears if equal, moves to `due` if `due` empty). |
| 8 | `carrier` | string | Free text, usually one of the CARRIERS ids (DHL, Deutsche Post, Post, DPD, GLS, Hermes, UPS, FedEx, PostNL, PostNord, Bring, Budbee, Instabox, Airmee, Early Bird, TNT, GO!, Schenker, trans-o-flex, Amazon). |
| 9 | `tracking` | string | Tracking number. |
| 10 | `trackUrl` | string | Tracking link; from the mail, else built from carrier+number via `buildTrackUrl`, else ''. Detail screen also falls back to `buildTrackUrl` at render time (derived, not stored, when empty). |
| 11 | `total` | string | Free-text total as written ("1 299 kr", "€ 129,00"). Never parsed to a number. |
| 12 | `note` | string | Free text; reader writes `"Pickup code 3130 · bring photo ID"`; merge appends with `" · "`. |
| 13 | `pickup` | string | Pickup place text (≤100 chars from reader). Tapping opens `https://maps.apple.com/?q=<urlencoded>`. |
| 14 | `mailUrl` | string | Deep link back to the source mail (`https://sparkmailapp.com/dpl/…`, `readdle-spark://…`, `message://…`). |
| 15 | `estimated` | bool | `true` when `due`/`dueTo` came from the "Use it" lead-time estimate; shown "(estimated)" and "≈". Cleared when the user types a different due date (editor `fDue` input event), and forced false on save if `due` is empty. |
| 16 | `phase` | `''` \| `'shipped'` \| `'collect'` | ORDER-level delivery phase. Only the two middle phases are stored. Anything else (incl. `'ordered'`, `'arrived'`) is normalised to `''`. |
| 17 | `phaseAt` | date | Day the phase last changed (set by steps and merge; set to today on save if `phase` set and `phaseAt` empty). Informational only. |
| 18 | `got` | bool | Order-level "collected" tick; ONLY meaningful for an order with ZERO items ("The whole order" row). |
| 19 | `colour` | palette key or `''` | One of `coral sun mint sky lilac rose teal kraft`. Unknown values → `''`. `''` = automatic (see 1.7). |
| 20 | `items` | [Item] | See 1.3. |
| 21 | `todos` | [Todo] | See 1.4 (called "Follow-ups" in UI). |

New orders also start from `blankOrder()` with all fields present (the same 21 keys).

### 1.3 Item — 9 stored fields

| # | Field | Type | Meaning |
|---|---|---|---|
| 1 | `id` | string | uid; auto-generated by normalise if missing. |
| 2 | `name` | string | Product name (editor defaults blank to "Item"). |
| 3 | `qty` | string | Quantity as text. `'1'` and `''` both mean one (reader never stores "1"). Shown as "×4" when qty set and ≠ '1'. |
| 4 | `img` | string | Picture: either a remote `https://…` URL, or a `data:image/jpeg;base64,…` data URL (re-encoded, max side 240 px when cached from the mail at save, 300 px when the user picks a photo; JPEG q 0.82, white background). Can be large; this is what makes backups big. |
| 5 | `due` | date | Per-item delivery date; `''` unless "Each item has its own delivery date" is on. When ANY item has a `due`, the items drive the order's dates (see derived). Cleared for all items on save if the checkbox is off. |
| 6 | `got` | bool | Collected tick. |
| 7 | `gotAt` | date | The tick date — day the tick was set (`todayISO()`), cleared to '' on untick. Used for "ticked 4 Sep" and for return-by and warranty suggestions (`lastArrivalDate` = max gotAt). |
| 8 | `phase` | `''` \| `'shipped'` \| `'collect'` | ITEM-level phase. Same normalisation as the order's. `''` means "ordered" (or arrived if `got`). Cleared to '' whenever the item is ticked. |
| 9 | `ret` | Return object or `null` | The item's return, see 1.3a. `null` when no return. |

normalise DROPS an item that has neither `name` nor `img` (silent). An item with empty name but a picture is kept. (Rebuild: keep this tolerance but consider NOT dropping such items on import, to be lossless.)

#### 1.3a Return object `i.ret` — 9 fields

Created by `normRet`; returns `null` unless `phase` is one of `todo|sent|done`.

| Field | Type | Meaning |
|---|---|---|
| `phase` | `'todo'` \| `'sent'` \| `'done'` | Sending back → Sent back → Refunded (`RET_ORDER = ['', 'todo','sent','done']`; `''` is invalid and collapses to null). |
| `reason` | string | One of `Damaged, Faulty, Wrong item, Doesn't fit, Not as described, Never arrived, Changed my mind`, or free text (≤90 chars). |
| `by` | date | Return-by deadline. |
| `no` | string | Return number (RMA). |
| `url` | string | Return page/label link. |
| `amount` | string | Money owed back, free text ("129,00 €"). Single-item orders pre-fill from `order.total`. |
| `openedAt` | date | Day the return was opened (today at creation). |
| `sentAt` | date | Set to today when phase first becomes `sent` (if empty). |
| `doneAt` | date | Set to today when phase first becomes `done` (if empty). |

Note: stepping back (e.g. `done` → `todo` via Undo) restores the full previous object; the `sentAt`/`doneAt` dates are never cleared by forward/back stepping.

### 1.4 Todo (follow-up) — 5 stored fields

`id` (string; auto if missing), `text` (string ≤200; todos without text are DROPPED by normalise), `due` (date or ''), `done` (bool), `doneAt` (date, set to today on tick, cleared on untick).

### 1.5 Derived values (NEVER stored; recompute)

All use "today" = device-local midnight. `daysTo(iso)` = whole days from today to that date (negative = past), rounded.

- `settled(i)` = `i.got || (i.ret && i.ret.phase === 'done')` (a refunded item counts as in/settled).
- `allIn(o)` = items non-empty ? every item settled : `!!o.got`. (This is "collected"/"done".) Note `gotCount(o)` counts only `i.got` (NOT refunded).
- `itemDueList(o, pendingOnly)` = sorted list of `i.due` for items with a due (and, if pendingOnly, `!i.got` — note: refunded-but-not-got still counts as pending here).
- `hasItemDates(o)` = any item has `due`.
- `effDue(o)` = earliest pending item due, else `o.due` (the "next" date; drives big countdown number).
- `lastDue(o)` = latest pending item due if any pending item dates exist, else `o.dueTo || o.due` (drives "late").
- `dueRange(o)` = `{a:effDue, b:lastDue}` when item dates exist, else `{a:o.due, b:(o.dueTo && o.dueTo !== o.due) ? o.dueTo : ''}`.
- `statusOf(o)` → `'done'` if allIn; `'wait'` if no lastDue; else with dLast=daysTo(lastDue), dFirst=daysTo(effDue)||dLast: dLast<0 → `'late'`; dFirst==0 or dLast==0 → `'today'`; dLast<=2 → `'soon'`; else `'wait'`.
- `itemPhase(i)` = `'arrived'` if i.got; else i.phase if shipped/collect; else `'ordered'`.
- `hasItemPhases(o)` = any item has phase shipped/collect.
- `phaseOf(o)` = `'arrived'` if allIn; else if hasItemPhases → the FURTHEST-ON phase among not-got items (ordered<shipped<collect<arrived by PHASE_ORDER index); else o.phase if shipped/collect else `'ordered'`. (Arrival is deliberately never stored as a phase.)
- `phaseSplit(o)` = `{at, n}` = count of items at the displayed phase out of all items, only when phase is shipped/collect, items carry phases, and at < n (shown "· 1 of 3").
- Returns: `retOf(i)` = i.ret if its phase is valid; `isReturning(i)` = ret exists and phase≠done; `retLate(i)` = ret.phase==='todo' && by && daysTo(by)<0; `openReturns(o)` count of isReturning; `anyReturn(o)`; `leadReturn(o)` = most urgent open return (overdue ones first, then earliest `by`).
- `tileColour(o)` = shop colour (`colourOf`) while phase is 'ordered', else the phase's dot/tint.
- `openTodos(o)` = todos not done. `todoLate(t)` = !done && due && daysTo(due)<0.
- `colourKey(o)` = o.colour if valid else `PAL_KEYS[hashStr(lowercase(o.shop || o.id)) % 8]` where `hashStr: h = (h*31 + charCode) >>> 0` over UTF-16 code units. (Rebuild MUST reproduce this hash exactly so existing orders with `colour:''` keep their colours.) Order of PAL_KEYS: coral, sun, mint, sky, lilac, rose, teal, kraft.
- `firstPic(o)` = first item with an img.
- `nameKey(s)` = lowercase, replace `/[^a-z0-9äöüß]+/g` with '', first 40 chars.

### 1.6 Snapshot (`amspt.snapshots` element) — 4 fields

`{ "at": ISO string (unique id of the snapshot), "reason": "daily" | "before restore" | "before clearing out" | "checked by you", "count": number of orders, "data": <full state object {version:1, orders:[…]}> }`.
`readSnapshots()` keeps only entries with truthy `at`, `data` and `Array.isArray(data.orders)`.

Rules:
- Max 10 kept, newest first. Whole array rewritten each time.
- `takeSnapshot(reason, force)`: refuse if there are 0 orders ("there was nothing to save"); unless forced, refuse if current order count < newest snapshot's count ("not overwriting it") or if newest was taken the same calendar day ("already saved today"). After writing, READ IT BACK and verify `at` and order count; otherwise report failure.
- Daily snapshot 1.5 s after launch (`reason:'daily'`). Forced snapshots before restore, before "Clear out collected orders", and from the "Check the safety net works" button.
- Restore snapshot: confirm dialog, forced snapshot `'before restore'`, `state = normalise({version:1, orders})`, save, reload from storage, alert with counts. Refuses if snapshot has no orders.
- Backup nudge shown when: view≠detail, ≥3 orders, (no backup ever or last backup >60 days ago), and not snoozed within 7 days.

### 1.7 Settings

There is NO settings object in stored state. The "Settings" sheet only holds actions (How this works, Shortcut recipe, Your data, Version history, Clear out collected orders, Check for app update). UI state held only in memory (not persisted): `view` (list/timeline/detail), `lastListView`, `openId`, `filter` (open/todo/ret/done/all, default `open`). The persisted non-state keys are just the 3 meta keys in 1.1.

### 1.8 Legacy / tolerated shapes (the only "migrations")

There is no versioned migration. All tolerance is in `normalise()` (lines 1030-1062) and `normRet`:
- Missing fields on old orders default to '' / false / [] — so orders from v1.0 lacking `dueTo`, `pickup`, `mailUrl`, `estimated`, `phase`, `phaseAt`, `colour`, `todos`, item `due`, `phase`, `ret` all load fine.
- Order `phase` outside {shipped, collect} → ''. Item `phase` same. `colour` not in PALETTE → ''.
- `ret` null/invalid/phase '' → null.
- Item without id gets a new uid; todo without id gets a new uid.
- Items lacking both name and img dropped; todos lacking text dropped; orders lacking id dropped; non-array `items`/`todos` → [].
- Booleans coerced with `!!`.
- Fields not in the list above are DROPPED on load (the normalised order is rebuilt from the whitelist) — i.e. unknown fields do not survive a load/save cycle.
- Historical note (v1.15): "Arrived" was renamed "Collected" in the UI only; the stored data never held the word. `PHASE_ORDER` key remains `'arrived'`.
- Historical note (v1.12): service-worker cache name now = app version; irrelevant to data.
- Snapshots embed whole states in whatever shape they were saved; they are re-normalised on restore, so old snapshot shapes work.

---------------------------------------------------------------------

## 2. EXPORT / RESTORE FILE FORMAT

`buildBackup()` (line 3240) returns, exactly:

```json
{
  "app": "AMS PackTrack",
  "format": "amspt-backup",
  "version": 1,
  "exportedAt": "2026-09-10T14:03:22.114Z",
  "data": {
    "version": 1,
    "orders": [
      {
        "id": "lq3k9x2ab12cd",
        "createdAt": "2026-09-01T09:12:44.001Z",
        "shop": "Thomann",
        "orderNo": "AU105709",
        "ordered": "2026-09-01",
        "due": "2026-09-05",
        "dueTo": "2026-09-07",
        "carrier": "DHL",
        "tracking": "00340434161094042557",
        "trackUrl": "https://www.dhl.de/…",
        "total": "89,88 €",
        "note": "Pickup code 3130 · bring photo ID",
        "pickup": "",
        "mailUrl": "",
        "estimated": false,
        "phase": "shipped",
        "phaseAt": "2026-09-03",
        "got": false,
        "colour": "",
        "items": [
          { "id": "…", "name": "Magnet-Haken SPOT inkl. 3M-Pad BLACK", "qty": "4",
            "img": "data:image/jpeg;base64,…", "due": "", "got": true, "gotAt": "2026-09-04",
            "phase": "", "ret": null },
          { "id": "…", "name": "Kabel", "qty": "", "img": "https://…", "due": "2026-09-05", "got": false, "gotAt": "",
            "phase": "collect",
            "ret": { "phase": "todo", "reason": "Faulty", "by": "2026-09-18", "no": "RET-88213",
                     "url": "https://…", "amount": "129,00 €",
                     "openedAt": "2026-09-04", "sentAt": "", "doneAt": "" } }
        ],
        "todos": [ { "id": "…", "text": "Register the warranty", "due": "2026-09-12", "done": false, "doneAt": "" } ]
      }
    ]
  }
}
```

Envelope has exactly 5 keys: `app`, `format`, `version`, `exportedAt`, `data`. `data` is the live `state` object (so `data.version` and `data.orders`, plus all order/item/todo/ret fields exactly as in section 1). Pretty-printed with 2-space indent (`JSON.stringify(x, null, 2)`). File name: `ams-packtrack-backup-YYYY-MM-DD-HH-mm.json` (UTC, from `toISOString().slice(0,16)` with `:` and `T` → `-`). MIME `application/json`. NOTE: the backup does NOT contain snapshots or the 3 meta keys.

"Copy backup to clipboard" copies the same JSON text. Export shares via the share sheet (`navigator.share` with a File) and only calls `stampBackup()` (writes `amspt.lastBackup`) after success; AbortError → "Cancelled"; falls back to a download link on desktop.

**Restore accepts** (`importFile`, lines 3529-3555): a file whose parsed JSON has `payload.format === 'amspt-backup'` AND truthy `payload.data` AND `Array.isArray(payload.data.orders)` with at least one element that has a truthy `id`. Nothing else is checked: `app`, `version`, `exportedAt`, `data.version` are ignored. A bare orders array, a raw `amspt.v1` state, or a file with a different/missing `format` is REJECTED ("That doesn't look like an AMS PackTrack backup file… Nothing was changed."). Flow: validate first → confirm dialog showing current count vs file count → REPLACE all orders (`normalise({version:1, orders})` — not a merge), save, re-load from storage, re-render, stamp backup, alert. No snapshot is taken before an import-restore in v1.16 (only before snapshot-restore and clear-out) — the rebuild should add one. Normalisation on restore applies the section-1.8 rules (so the drops of nameless/imageless items etc. happen).

For the native rebuild's one-time migration: the importer must accept this exact envelope; recommended extra leniency: also accept a bare `{version, orders}` state and the raw `amspt.v1` JSON, and DO NOT drop unknown fields.

---------------------------------------------------------------------

## 3. SCREENS, CONTROLS, GESTURES, COLOURS

Single page, mobile-first (iPhone home-screen web app). Background: warm cream `#fbf6ec` with a fixed "confetti" tile (230x230 SVG, shapes in all 8 shop colours at 0.30 opacity; circles, rings, tilted squares, no gradients). `html.detail-bg`: while an order is open the whole page background = that order's tile tint, no confetti (`--pgTint`). Body font: system (SF). Colour theme: light only.

### 3.1 Colour tokens

Base: `--bg #f1eee9`, `--ink #20242c`, `--ink-dim #858c99`, `--card #ffffff`, `--line rgba(32,36,44,.10)`, `--kraft #b06a35`, `--tint #f8efe4`, `--ink-soft rgba(32,36,44,.66)`, theme-color `#f2ece4`.

Shop palette (PALETTE; `dot` / `tint`):
- coral `#e0492c` / `#fbc9bc`
- sun `#d38f06` / `#fce09a`
- mint `#1f9a6e` / `#bfead5`
- sky `#2f7fd0` / `#c3dbf8`
- lilac `#7d55d0` / `#d9ccf8`
- rose `#d33f83` / `#f9c6db`
- teal `#0f92a3` / `#b8e6ec`
- kraft `#b8652a` / `#f3d7bb`
(Project instruction note: teal exists in stored data/palette — keep it in the migration so existing `colour:'teal'` orders are not lost, and it is also what the hash can pick; the user dislikes teal for NEW design, so decide with him whether to remap.)

Status colours (`ST`; colour `c` / tint `t` / word):
- late `#c62f2f` / `#f7c5c2` / "Overdue"
- today `#c47f0a` / `#fbe1a6` / "Due today"
- soon `#b5602a` / `#f3d7bb` / "Almost here"
- wait `#5f6a7a` / tint = card white / "Coming" (tint var `--wait-t #e3e7ee` exists)
- done `#2f9260` / `#c4e9d3` / "All collected"

Phase colours (`PH`):
- ordered: word "Ordered", tab "Ordered", icon `box`, no dot/tint (uses shop colour), strip colour `--kraft`
- shipped: "On its way", tab "On its way", icon `truck`, dot `#1f62a6`, tint `#bcd6f5`
- collect: "Ready to collect", tab "To collect", icon `pin`, dot `#6a3fa3`, tint `#d4c2f2`
- arrived: "Collected", tab "Collected", icon `check`, dot `#2f9260`, tint `#c4e9d3`

Return colours (`RT`): todo "Sending back" tab "To send" dot `--ret #b83f79` tint `#f7d7e8`; sent "Sent back" tab "Sent" dot `--rets #6f6480` tint `#e2dfe9`; done "Refunded" tab "Refunded" dot `--done` tint `--done-t`.

Icons are a hand-drawn SVG sprite (symbols: box, truck, pin, check, back, pencil, list, calendar, plus, paste (envelope), settings, return, close, mail, camera, chevron, link, book, backup, history). Rebuild with SF Symbols/own icon set; the meaning mapping above must be kept.

### 3.2 Chrome (header, chips, bottom bar)

- Header: brand "PackTrack" + small `v1.16` (`#brandVer`). Right side buttons: in list/timeline: ONE icon button toggling list <-> timeline (aria "Show the timeline"/"Show the list"; icon calendar when in list, list when in timeline). In detail: Back (returns to `lastListView`) and Edit (pencil → editor).
- Filter chips (list view only; hidden in timeline/detail): `Waiting` (k=open, count = orders not allIn; chip turns red "alarm" outline when any order is `late`), `Follow-ups` (k=todo, count = open todos across all orders), `Returns` (k=ret, rose; count = open returns; only shown when count>0 or currently selected), `Collected` (k=done, count allIn), `Everything` (k=all, total). Count badge shown only when >0. Default filter: `open`.
- Bottom bar (list/timeline only): `+` (add by hand, aria "Add an order by hand"), primary envelope-like "paste" button (aria "Paste an order mail"; opens paste sheet; styled `.prime`, filled), gear (Settings). Hidden in detail.
- Backup nudge banner (#backupNudge): text + "go" button (opens Settings with "Your data" fold open) + X (snooze 7 days).
- Toast (#toast): bottom; message + optional action button (Undo/Update); default duration 5000 ms, undo toasts 6000 ms, update-available 12000 ms.

### 3.3 Home list

Empty store: icon, big "Nothing on its way", copy about Mail → Select All → Copy → clipboard button; "The plus button adds an order by hand." Empty filter messages: open "Nothing is on its way right now."; todo "No open follow-ups — all clear."; ret "Nothing is going back."; done "Nothing collected yet."; all "No orders yet."

Pool by filter: open = not allIn; todo = openTodos>0; ret = openReturns>0; done = allIn; all = everything.

Sort: rank late 0, today 1, soon 2, wait 3, done 4; within same rank: for `done` newest `createdAt` first; otherwise by `lastDue` ascending (orders with a date before orders without), ties/no-date by newest `createdAt`.

Groups (header = coloured dot + UPPERCASE title + hairline), shown only if non-empty, in this order: **Late** (red), **Today** (amber), **Almost here** (soon-brown), **Coming** (grey-blue), **Collected** (green). Each group = vertical list of order cards.

Order card (button `.ordercard`, `data-id`, CSS vars `--c` status colour, `--oc`/`--oct` tile dot/tint): 
- Left: square thumbnail (first item picture, fallback box icon), with a phase badge (truck / pin / check icon) bottom corner when phase ≠ ordered.
- Middle: shop name; sub-line joining with " · ": [when phase==collect and pickup: bold pickup place], bold date `dueShort` (prefixed "≈ " when `estimated`), carrier, then items info (`n items`, or `got of n in` when some ticked; for single item show `total`); fallback the status word. Then ONE of: return line (rose return icon + bold return word + "· N days late" / "· today" / "· by 5 Sep" / "· N items"; turns red when late), or phase line for shipped/collect (icon + bold phase word + "· at of n" split); then a "N follow-up(s)" badge when open todos.
- Right: done → big green tick; late → big number N + "day late"/"days late" (N = |daysTo(lastDue)|); today → word "Today"; has date → big number = daysTo(effDue||lastDue) + "day"/"days"; no date → "No date" dim.
- `dueShort`: single day → `Fri 5 Sep` (en-GB weekday short, day numeric, month short); window same month → `5–7 Sep`; different months → `30 Aug – 2 Sep`.

### 3.4 Gestures

- Tap card → open detail.
- LONG-PRESS (HOLD_MS = 520 ms) on a card (list or timeline pill): step the order to the next phase in the cycle ordered → shipped → collect → arrived → ordered. While the finger is down (set on next animation frame) the NEXT phase's colour sweeps across the card (`.arming::after`, CSS var `--nextc` = next phase dot, fallback shop dot); lifting/leaving/cancel (pointerup, pointercancel, pointerleave) or moving more than 10 px before 520 ms cancels with no change. Context menu suppressed. After a hold fires, the click that follows within 700 ms is ignored (global guard `holdFiredAt`). After stepping: re-render preserving scroll position, tile does a 340 ms "pop" scale animation (1 → 1.04 → 1), toast "<Phase word>" with **Undo** (6 s). Undo restores the full previous shape (see below) and re-renders.
- Same long-press applies to an item row in the detail screen: steps THAT item through ordered→shipped→collect→arrived→ordered; if the item has a return, the hold instead steps the return `todo → sent → done → todo` (colour sweep uses the return step colour). Toast: `"<name ≤22 chars> · <word>"` with Undo (6 s).
- Tap an item row: toggles `got` (sets `gotAt` today, clears phase when ticking; clears gotAt when unticking). If item has a return, tap opens the return sheet instead.
- Tap on a phase-strip button sets the whole order to that phase (same undo toast).
- Undo semantic (`phaseSnapshot/restorePhase`): snapshot = order `{phase, phaseAt, got}` + per item `{id, got, gotAt, phase}`; restore writes those back verbatim (so hand-ticked dates survive). Return-step undo restores a deep copy of the old `ret`.
- `setPhase(o, ph)` (whole order): to 'arrived' → o.phase='', every item: phase='', if not got → got=true, gotAt=today (an item-less order: o.got=true). To anything else: if the order was fully collected, untick everything (got=false, gotAt='' for items, or o.got=false); `o.phase = (ph==='ordered') ? '' : ph`; every NOT-got item gets `phase = o.phase`. Always `o.phaseAt = today`. Saves.
- `setItemPhase(o,it,ph)`: to 'arrived' → it.phase='', got=true, gotAt=today if not already; else untick if got and `it.phase = (ph==='ordered') ? '' : ph`; `o.phaseAt=today`.
- Return step: sets `r.phase`; sets `sentAt`/`doneAt` to today if entering sent/done and empty.

### 3.5 Detail screen (one order)

Hero card (page background switches to the tile tint): shop name; status pill with coloured dot and a status line built as:
- base: late → "Overdue by N day(s)"; wait & has date → "N day(s) to go"; wait & no date → "No date given"; done → "All N items collected" (n>1) or "Collected"; today/soon → the word ("Due today"/"Almost here").
- if phase shipped/collect: `"<Phase word>[ (at of n)] · <base>"`.
- if not done and n>1 items and some got: append ` · X of N already in`.
Then: calendar + `dueText` (long form `Fri 5 Sep – Sun 7 Sep`, plus "(estimated)" when estimated) and truck + carrier on one line; pickup row (pin + underlined pickup text, opens Apple Maps); big "Track this parcel" button (trackUrl or built URL); "Open the original mail" button if `mailUrl`.

Sections:
1. **Where it is**: 4-button strip (Ordered / On its way / To collect / Collected — tab words), the current one `.on`, earlier ones `.past`, each in phase colour; hint text: "Sets the whole order · or hold its card on the home screen" (or "All ticked off. Tap a step back to reopen it." when collected).
2. **In the box**: hint "Tap to tick off · hold to move one parcel along" when >1 item. Rows: tick box, picture (with phase badge if phased and no return), name, sub-line parts: `×qty`, item due date (when not got), `ticked 4 Sep` (when got and gotAt), bold phase word (if shipped/collect). A row with a return shows return steps instead: bold "Sending back"/"Sent back"/"Refunded", then reason, `by 18 Sep` / red `was due 18 Sep` (only while phase todo), amount (only when done); row icon is the return arrow and row coloured rose. Item-less order shows a single row "The whole order" toggling `o.got`.
3. Button "Send something back" (or "Send something else back" if any return exists), rose dashed outline → return sheet (preselects first item without a return).
4. **Follow-ups**: rows (tick box, text, "by 12 Sep"/red "was due 12 Sep", remove X with confirm `Remove the follow-up “…”?`), suggestions (see 5.3, "+" rows showing bold text · date and the "why" line; tap adds), "Add a follow-up" (prompt for text, no date).
5. **Details**: key/value facts for non-empty: Order number, Ordered on (long date), Total, Pickup place, Tracking number, Note.
6. "Edit this order" button.

### 3.6 Timeline

Toggle via header button. Chips hidden. Contents:
- If no live order (not allIn), no dated open todo and no dated open return: empty "Nothing on the way".
- Band "Overdue" (red) listing full order cards for `late` orders.
- A day-by-day strip starting today: span = max over (lastDue of dated non-late live orders, open dated todos, open `todo`-phase return `by` dates), clamped to min 6 and max 45 days ahead (so 7–46 rows). Row = day label ("Today" or weekday short) + day number; today and weekends styled. Content per day: pills for orders whose window covers the day (`inWindow`: item-dated orders → pending items with `due === day`; else `due..(dueTo||due)`), todo pills ("window"-styled, text + shop), return pills (rose, "send back", item name ≤26 chars) for open `todo` returns whose `by` is that day; empty days show a gap.
- Pill: tile colours, phase icon if phase≠ordered, shop name, note = (item label: single item name ≤34 chars or "N items" for item-dated orders) / ("somewhen 5–7 Sep" for window) / (`got/n in` or `n items` for multi-item) / carrier. Windowed pills are outlined not filled. Long-press steps phase like cards; tapping a pill opens detail; todo/return pills only open detail.
- Band "No date yet" (grey) for live orders with no `effDue` and no `lastDue`.

### 3.7 Paste sheet (opened by the envelope button)

Title "Paste the order mail". A `contenteditable` dashed box (placeholder "Tap here, then Paste…"); after paste, script/style/link/meta/iframe/object/embed nodes are stripped. Button "Or read my clipboard" (reads text only via `navigator.clipboard.readText`, puts into the box; error alert if refused). Cancel / "Read the mail". Empty (<20 chars) → alert. Then `readMail(box, box.innerText)` → opens the editor as a NEW order with the "found" note.
Also: Shortcut route — `index.html?add=<mail text>` (or `#add=…`): if ≥20 chars → `readMail(null, text)` (text only, no DOM, no pictures) and opens the editor; URL is cleaned with `history.replaceState`.

### 3.8 Editor sheet ("New order" / "Here's what I found" / "Edit order")

Top "found" note (only for pasted mail) = sentence built by `foundNoteHtml`: "I read the mail and found N item(s) (M with a picture), <list of found things>. ..." + notes about link to mail, dispatch/ready-to-collect notice and phase set, last-day-to-collect, pickup code; "Not found: …" list in red; "Check it over, fix anything wrong, then Save." Labels: shop ("the sender" for collect notices), delivery date ("the last day to collect it" when from collect-by), delivery service, tracking link, tracking number, pickup place, pickup code (only counted missing on collect notices), order number, total, order date.
Fields in order: Shop; Colour (8 swatches, selected one has white tick; shows the effective colour even if automatic; choosing sets `draft.colour`; swatch row re-renders automatically); "Delivery expected" (date) and "…or up to" (date); "lead suggest" box (see 4/5.1) with "Use it" button; Delivery service (text with datalist of CARRIERS ids); Pickup place (datalist of distinct previous pickups); Tracking number; Tracking link; Link to the mail; "What's in the order": checkbox "Each item has its own delivery date" and item rows (picture button → file picker (photo, shrunk to max 300 px JPEG), name "What is it?", qty "×" numeric, remove X, date row "Arrives" shown only when the checkbox is on); "Add an item"; "Follow-ups" rows (text, remove, "By" date) and "Add a follow-up"; collapsible "More details": Order number, Ordered on, Total, Note (multi-line). Buttons: Delete (existing orders only, red; confirm "Delete the order from X? This cannot be undone from here — but the daily snapshot in Settings will still have it."), Cancel, Save ("Saving pictures…" while caching images). X in the corner and tapping the dim background also close. (Project convention: Escape = Cancel on Mac.)
Save (`saveDraft`): shop defaults "Order"; date normalisation per 1.2; carrier/pickup/tracking/trackUrl/mailUrl trimmed; `estimated = draftEstimated && !!due`; item dues cleared if checkbox off; `trackUrl` auto-built if empty; images (non-data URLs, first 12 items) fetched with CORS, shrunk to 240 px JPEG q.82 within a 7 s race (fallback: keep the remote URL when the shop disallows); new order with a matching non-empty `orderNo` → confirm "OK — update that order with what this mail says. Cancel — keep this as a separate second order." → `mergeInto`, toast "Folded into the order you already had"; else new orders `unshift`ed to the front; existing orders replaced in place. Then opens the detail.

### 3.9 Return sheet

Title "Send it back" (new) / "This return" (existing). Item picker (only when the order has >1 item and no return yet; picking an item pre-fills amount from `total` for 1-item orders and `by` suggestion). "What is wrong with it?" — 7 reason chips (toggle) + free text "…or say it in your own words". "Return by" (date) + "Money back" (text). If no date set and a suggestion exists: note "Most shops give you 14 days. From <gotAt/lastArrival/item due/order due> that is <+14 days>." with "Use it" (never auto-filled). Return number; "Return page or label" (url); "Where it has got to" 3-step strip (To send / Sent / Refunded). Buttons: "Not going back" (red; only for existing returns; confirm "Stop returning “…”? Everything you filled in about the return is thrown away." then `ret=null`), Cancel, Save. Save: `openedAt` default today; `sentAt`/`doneAt` default today when phase reaches them; toast "Return updated"/"Going back to <shop>".

### 3.10 Settings sheet

Title "Settings · v1.16". Folds: "How this works" (long text guide; 25 headings listed at lines 788-887), "The one-tap Shortcut" (recipe + the URL `origin+path+index.html?add=` + "Copy that address"), "Your data": buttons Export my data / Copy backup to clipboard / Import / restore… (file `.json`), "Last backup: <date>" or "No backup made yet.", "The app's own safety net" (text; "Check the safety net works" runs a forced snapshot and proves a read-back, alerts with counts; list of snapshots "10 Sep 2026, 14:03 · 7 orders · reason" each with Restore), "Version history" (VERSIONLOG rendered newest first as "v1.16 · 10 Sep 2026" + paragraphs split on "\n\n"; the `what` text contains `<b>`/`<i>` HTML). Below: "Clear out collected orders…" (all `allIn` orders; confirm; forced snapshot 'before clearing out'; alert) and "Check for app update" (fetches `version.json`, toast "Version X is ready" + Update / "You're on the latest version (vX)").

---------------------------------------------------------------------

## 4. THE MAIL READER (lines 1149-1881)

The reader is plain JS regex code over text, plus a few DOM-walking functions. Entry point: `readMail(root, rawText)` → `{ order, found }`.

### 4.1 Architecture

`readMail(root, rawText)`: `txt = normText(rawText || root.textContent)`; `o = blankOrder()`. `root` is the live contenteditable DIV holding the pasted HTML (NOT a DOMParser document — no `DOMParser` is used anywhere; the DOM is the live paste box). `root` may be `null` (Shortcut route, text only). Pipeline, in order:
1. shop = `shopFromDom(root) || shopFromText(txt)`.
2. orderNo = first match of ORDERNO_RES, whitespace removed.
3. due: `labelTail(txt, DUE_LABEL, 120)` → `scanRange(tail)` (sets due+dueTo) else `scanDates(tail)` (first = due; 2nd = dueTo if >first and tail contains zwischen|bis|und|–|-|through|to|and) else `relativeDate(tail)`.
4. ordered: `labelTail` of (Bestelldatum|Bestellt am|Bestellung vom|Datum der Bestellung|Order date/placed|Placed on) 60 chars → first `scanDates`.
5. carrier: first CARRIERS entry (in list order) whose `re` matches the text.
6. tracking: TRACK_RE capture, whitespace removed, cut at first `[A-ZÄÖÜ][a-zäöüß]` or any lowercase (glued sentence), trailing `-` trimmed; else if carrier known and ≠Amazon, first of TRACK_SHAPES (UPS `1Z…`, DHL `00340…`/`00344…`, universal postal `AA123456789AA`, generic 12-22 digits); discarded if >40 chars.
7. trackUrl: from DOM links (after `unwrapUrl`) matching TRACK_HOSTS, else any URL in text matching TRACK_HOSTS, else `buildTrackUrl(carrier, tracking)`.
8. pickup = `findPickup(txt)`.
9. phase = `mailPhase(txt)`; if 'collect': `collectBy` = first date in the 40 chars after COLLECT_BY_RE (or relative date) → also becomes `o.due` if due empty.
10. note = "Pickup code X" (findPickupCode) and "bring photo ID" (collect + ID_RE) joined by " · ".
11. `found.lead = findLeadTime(txt)`, `found.leadFrom = o.ordered || today`.
12. mailUrl = `findMailLink(root, txt)`. total = first of TOTAL_RES.
13. items: `itemsFromDom` → if empty `itemsFromBlocks` → if empty `itemsFromText` → if empty single placeholder item named by `parcelKind` ("Registered letter (REK)"). Last resort: if items but zero pictures and the root has good images, assign pictures positionally.
14. `found` = flags `{shop, orderNo, due, ordered, carrier, tracking, trackUrl, pickup, phase, collectBy, code, lead, leadFrom, mailUrl, total, items(count), pics(count)}`. If no shop but items → shop "Order".

New items from the reader have shape `{id, name, qty, img, due:'', got:false, gotAt:''}` (no phase/ret; normalised later).

### 4.2 Function list

Pure text functions (no DOM; portable unchanged to JavaScriptCore):
- `normText(s)` — normalise NBSP/zero-width/etc to spaces, CRLF→LF, collapse spaces/tabs, trim around newlines, max 2 newlines (the regex literal at line 1360 contains literal special space characters).
- `findLeadTime(txt)` — finds "Lieferzeit 1–3 Werktage"-style phrases (`LEAD_RE`, `LEAD_UNITS`), only when `LEAD_NEAR` delivery word is in the 45 chars before; takes widest span; returns `{lo,hi,working}` or null (rejects lo>60, hi>90, hi<lo).
- `estimateFromLead(lead, fromISO)` / `leadWords(lead)` — compute `{from,to}` with `addWorkdays` or `addDays`; text like "1–3 working days". (use Date, local time)
- `addDays`, `addWorkdays`, `isWorkday`, `holidaysFor`, `easterSunday` — see section 5.1 (pure; use `Date`, `Intl` only via `toLocaleDateString` in display helpers).
- `monthNo(word)`, `mkDate(y,m,d)` (infers year: if no year, this year, +1 if trial is >90 days past, −1 if >300 days ahead; 2-digit years +2000; rejects 31 Feb), `scanDates(text)` (`DATE_RE`: ISO, dd.mm.[yyyy], "5. September 2026", "September 5, 2026"; max 6 unique), `scanRange(text)` (`RANGE_RE` "3. und 5. September", with und/bis/to/and/och/till/dash; requires b>a), `relativeDate(tail)` (heute/today/idag, morgen/tomorrow/imorgon, übermorgen, weekday names → next occurrence, never today). Month and weekday dictionaries in German, English, Swedish (`MONTHS`, `MONTH_WORDS`/`MW` with negative lookahead `(?![a-zäöüßåæø])`, `WEEKDAYS` long names only).
- `labelTail(txt, re, len)`, `firstMatch(res, txt)` — helpers.
- `carrierDef(name)`, `buildTrackUrl(carrier, number)` — CARRIERS list (19 entries + Amazon): `{id, re, url(n)}`; URL templates for Amazon (order-history, no number), DHL, Deutsche Post, Post (AT), DPD, GLS (AT), Hermes, UPS, FedEx, PostNL, PostNord, TNT; Bring/Budbee/Instabox/Airmee/Early Bird/GO!/Schenker/trans-o-flex recognised but have no URL (`''`). Number is whitespace-stripped and `encodeURIComponent`'d.
- `mailPhase(txt)` — returns `'collect'` if COLLECT_RE matches and the 46 chars before the match don't match PROMISE_RE ("sobald|sowie|wenn|falls|once|when|as soon as|informieren|benachrichtigen|melden uns|notify|let you know|när (n[äa]r)"), else `'shipped'` if SHIPPED_RE passes the same test, else `''`. (DE/EN/SV phrases: "ist unterwegs", "versandt", "has shipped", "har skickats", "zur Abholung bereit", "finns hos", "hämtas senast"…)
- `findPickup(txt)` — first Swedish "finns/ligger/kan hämtas … hos/på <place>" via `PICKUP_AT_RE` (≤100 chars, cleaned); else the first line containing a `PICKUP_KW` word (Packstation, Paketshop, Abholung, ombud, Pickup point…); '' otherwise.
- `findPickupCode(txt)` — `CODE_LABEL` (Uppge/Ange/Hämtningskod/Abholcode/PIN/Collection code…) then 3-12 capital/digit chars.
- `parcelKind(txt)` — "Registered letter (REK)" for REK/rekommenderat brev/Einschreiben/registered mail.
- `shopFromText(txt)` — first `SHOP_PRETTY` key found by name (amazon, ebay, zalando, ikea, mediamarkt, otto, xxxlutz, thomann, decathlon, bergfreunde, notebooksbilliger, galaxus, digitec, conrad, hornbach, obi, bauhaus, hervis, intersport, gigasport, sportscheck, aliexpress, temu, etsy, apple, saturn, alternate, cyberport, bike24, canyon, globetrotter, universal, interspar, rewe, shop-apotheke, jack-wolfskin, patagonia); else a "From:/Von:/Från:" header (≤30 chars); else `SENDER_RE` ("paket från X", "Sendung von X", "parcel from X") unless the sender is a carrier.
- `prettyShop(domain)`, `domainOf(host)` (handles co.uk-style 2-level suffixes), `hostOf(url)` (**uses `new URL`**).
- `unwrapUrl(href)` — pure regex: up to 3 times unwrap a redirector query param `U|url|u|redirect|dest|target=<encoded http(s) url>` via `decodeURIComponent`.
- `splitNameQty(raw)` — strips parenthesised discounts, cuts the name at a `× N`/`x N` marker (qty=N, "1" ignored), else at the first price, strips "Lieferzeit …", trailing punctuation. Returns `{name, qty}`.
- `itemsFromText(txt)` — line-based fallback: lines 10-180 chars, not matching `TEXT_NOISE`, with a price (`PRICE_RE`) in the same or next two lines; max 12; name trimmed of trailing price; dedup by first 40 chars lowercase.
- `findMailLink(root, txt)` — text part pure (`MAIL_LINK_RE`: `https://sparkmailapp.com/dpl/…`, `readdle-spark://…`, `message://…`); the `root` part scans `a[href]`.
- `nameKey`, `sameItemName`, `findTwin`, `mergeInto` — see 5.2.
- `productKey(href)` — Amazon ASIN or `/itm/` id (uppercased), else URL pathname lowercased (**uses `new URL`** in fallback).
- Regexes/constants (portable verbatim): `LEAD_*`, `DATE_RE`, `RANGE_RE`, `DUE_LABEL`, `ORDERNO_RES` (5 patterns, Amazon `\d{3}-\d{7}-\d{7}` first), `AMT`, `TOTAL_RES` (2 patterns, incl. SEK "kr" and ":-"), `TRACK_RE`, `TRACK_SHAPES`, `TRACK_HOSTS`, `SHIPPED_RE`, `COLLECT_RE`, `PROMISE_RE`, `COLLECT_BY_RE`, `CODE_LABEL`, `ID_RE`, `PICKUP_KW`, `PICKUP_AT_RE`, `SENDER_RE`, `PRODUCT_HREF`, `NOT_A_PRODUCT`, `TEXT_NOISE`, `PRICE_RE`, `IMG_NOISE`, `SHOP_NOISE`, `CARRIER_DOMAIN`, `MAIL_LINK_RE`.

DOM-touching functions (need a DOM/HTML parser in a rebuild):
- `shopFromDom(root)` — `root.querySelectorAll('a[href]')`; counts link domains (after `unwrapUrl`), ignoring `SHOP_NOISE` (CDNs, mailers, social, payment) and counting carrier domains separately; most frequent domain → pretty name; carriers used only if no shop domain.
- `goodImg(img)` — reads `src`, `width`, `height` attributes and `img.naturalWidth` (the latter only exists on a rendered `<img>`; cid: and data:image/gif rejected; Amazon `/images/I/` always kept; `IMG_NOISE` (logo, pixel, icon, social…) rejected; <40 px rejected).
- `absSrc(img)` — attribute `src`; relative → resolved against `https://example.invalid/` (**uses `new URL`**).
- `itemsFromDom(root)` — items from anchors whose unwrapped href matches `PRODUCT_HREF` (Amazon `/dp/`, `/gp/product`, eBay `/itm/`, `/product(s)/`, `/artikel/`, `/p/…`); one record per product key; name = longest anchor text 6-200 chars not matching `NOT_A_PRODUCT`; picture = img inside the anchor, else a `goodImg` found by walking up ≤5 parents; quantity = within the smallest ancestor (≤5 levels, text <500 chars) matching `Menge|Anzahl|Stück|Stk|Qty|Quantity: N` or `x N`; qty "1" dropped; max 25 items. Uses `parentElement`, `querySelectorAll`, `textContent`.
- `blockText(node)` — recursive walk over child nodes (nodeType 3 text / 1 element, skips SCRIPT/STYLE) joining with spaces so table cells don't glue.
- `itemsFromBlocks(root)` — for each `goodImg`, walk up ≤6 ancestors to the smallest block whose `blockText` ≥6 chars; skip if >400 chars; `splitNameQty`; reject names <4 or >180 chars, `TEXT_NOISE`, or without 3 consecutive letters; dedup by `nameKey`; max 25.
- Last-resort positional picture pairing and the trackUrl link scan in `readMail` use `root.querySelectorAll`.
- Picture caching (`shrink`, `cacheImage`, `cacheOrderImages`) uses `Image`, `canvas`, `fetch`, `URL.createObjectURL` — browser APIs; in native replace with URLSession + ImageIO downscaling.

### 4.3 Can it run in JavaScriptCore?

- The text-only functions are standard ECMAScript and run unchanged in JavaScriptCore. They use `Date`, `RegExp` (with lookbehind-free patterns; Unicode-letter classes written out explicitly), `String.prototype.padStart`, `Intl`-backed `toLocaleDateString('en-GB', …)` only in display helpers (not in the parser).
- NOT available in a bare `JSContext`: `document`, `DOMParser`, `Element.querySelectorAll`, `navigator`, `localStorage`, and also **`URL`** (used by `hostOf`, `productKey`, `absSrc` — `new URL(...)` is a WebKit/Web API, not part of JavaScriptCore; provide a tiny polyfill or rewrite those three).
- `readMail` as written is `readMail(root, rawText)` where `root` is a live DOM node. The parser DOES depend on a DOM for items/pictures/shop/tracking links, but NOT for everything: with `root = null` (what the Shortcut route does) it runs the pure-text path and finds shop (text), order number, dates, carrier, tracking, pickup, phase, total, text items — no pictures. For a native rebuild: either (a) convert the pasted HTML to a DOM with SwiftSoup (or an offscreen WKWebView), or (b) feed JavaScriptCore a minimal DOM shim exposing exactly: `querySelectorAll('a[href]'|'img')`, `getAttribute`, `textContent`, `parentElement`, `childNodes`/`nodeType`/`nodeValue`/`tagName`, `naturalWidth` — or (c) port the DOM functions to Swift (they are ~150 lines) and keep the text functions as JS or port the regexes. Recommended: keep the regexes as a golden-test corpus (run old JS vs new implementation on sample mails).

---------------------------------------------------------------------

## 5. RULES

### 5.1 Working days (Sweden)

Used for lead-time estimates ("Lieferzeit 1–3 Werktage", "arbetsdagar") and for the warranty follow-up (+5 working days). `addWorkdays(fromISO, k)`: start at `fromISO` (or today if empty), step day by day, counting only days where `isWorkday`; guard 400 iterations; `k<0` treated as 0. Day-unit phrases (Tage/days/dagar) use plain `addDays` unless any matched phrase had a working-day unit ("Werktage|Arbeitstage|business days|working days|arbetsdagar|vardagar" → `working=true`; for several matches `working` is OR-ed).
Non-workdays = Saturday, Sunday, plus these per year `y` (cached per year):
- Fixed: 1 Jan Nyårsdagen, 6 Jan Trettondedag jul, 1 May Första maj, 6 Jun Sveriges nationaldag, 24 Dec Julafton, 25 Dec Juldagen, 26 Dec Annandag jul, 31 Dec Nyårsafton.
- Easter-based (Gauss/Meeus-Jones-Butcher algorithm in `easterSunday`): Easter−2 Långfredagen, Easter+1 Annandag påsk, Easter+39 Kristi himmelsfärdsdag.
- Midsommarafton: the Friday on/after 19 June (i.e. falling 19–25 June).
Not listed (all fall on a weekend anyway or are not red days): Påskdagen, Pingstdagen (Sundays), Midsommardagen, Alla helgons dag (Saturdays). Pingst/Annandag pingst is not a holiday in Sweden. Påskafton (Saturday) is covered by the weekend rule.
Estimate result: `{from: step(base, lo), to: step(base, hi)}` where `base` = order date if found, else today. Result is only applied when the user taps "Use it" in the review sheet (sets due/dueTo, `estimated=true`); the suggestion box is shown whenever a lead time was found (`found.lead`), even if a real date was also found, although its text says "No date was given" (quirk; the rebuild should show it only when no due date was read).

### 5.2 Merging a second mail into an existing order (`mergeInto(target, src)`)

Triggered on Save of a NEW draft when `o.orderNo` is non-empty and equals an existing order's `orderNo` (strict string equality), after a confirm dialog (OK=merge, Cancel=keep as separate order). Rules, in order:
1. `shop, orderNo, ordered, total`: fill in only when the target's is empty.
2. `note`: if `src.note` not already contained in target note: append `" · " + src.note` (or set).
3. `pickup`, `mailUrl`: overwritten if src has one.
4. `due`: if src.due → `target.due = src.due; target.dueTo = src.dueTo` (src overwrites, including clearing dueTo).
5. `carrier`, `tracking`, `trackUrl`: overwritten if src has one.
6. Phase only moves FORWARD: if `src.phase` index in `PHASE_ORDER` (ordered<shipped<collect<arrived) > index of `phaseOf(target)` → `target.phase = src.phase; phaseAt = today`; and every not-got item whose own phase index is behind gets `i.phase = src.phase`.
7. Items: map of `nameKey → item` for target; for each src item find a twin via `findTwin`: exact `nameKey` match, else `sameItemName`. Twin found → fill `img` if missing, `qty` if missing, and if the src name is SHORTER than the twin's, take the src name (the newer reader trimmed the "× 4"). No twin → append the src item.
8. All src todos are appended (no dedupe).
`sameItemName(a,b)` (keys already `nameKey`-ed): equal, OR the shorter key (≥4 chars) is a prefix of the longer AND the leftover of the longer is 1–3 digits only (the trimmed quantity). "Kabel" ≠ "Kabelbinder".
Note: `estimated`, `colour`, `createdAt`, `got`, ids and dates on items are NOT touched by merge (the existing order id is kept).

### 5.3 Suggested follow-ups (`suggestFollowUps(o)`; shown on the detail screen, never stored until tapped; at most 3; skipped if a todo with the same `nameKey(text)` already exists)

Inputs: `arrived = allIn(o)`; `arrival = lastArrivalDate(o)` (latest item gotAt) or today if arrived without one; `ld = lastDue(o)`.
1. If not arrived, `ld` exists and phase is `collect`: "Collect it" (+ " from <pickup text up to first comma>") due = today if `daysTo(ld) <= 1` else `ld − 1 day`; why = "it goes back after <date>" / "the day before it goes back".
2. Else if not arrived and `ld`: "Chase <shop or 'the shop'>" due = today if already late else `ld + 3 days`; why = "it is already overdue" / "three days after the promised date".
3. If `arrival` exists and `!anyReturn(o)`: "Return window closes" due = arrival + 14 days; why "14 days from delivery to change your mind". (Suppressed once any item has a real return object.)
4. If arrived: "Register the warranty" due = `addWorkdays(arrival || today, 5)`; why "while the receipt is still to hand".
Tapping a suggestion appends `{id, text, due, done:false, doneAt:''}`.

### 5.4 Return phases / return-by

- Phases: `todo` "Sending back" → `sent` "Sent back" → `done` "Refunded" (cycle on hold: todo→sent→done→todo).
- Return-by suggestion: `from = item.gotAt || lastArrivalDate(order) || item.due || order.due`; by = from + 14 days; offered with a "Use it" button, never auto-applied (except when switching items in the picker with an empty `by`, which does pre-fill).
- A return replaces the delivery journey on that item row and on the order card (lead return line). `retLate` = phase todo AND by is past → red text.
- A refunded item (`ret.phase==='done'`) counts as settled for `allIn`, so an order with a never-arrived refunded item can complete.
- Returns appear in: Returns chip count (open = phase todo|sent), timeline pills on the `by` day (only phase `todo` with `by`), card line, detail row.
- The Returns chip filter pool = orders with `openReturns > 0`.

### 5.5 Other rules worth keeping

- Duplicate suggestion: only on NEW drafts, only by non-empty identical orderNo.
- Clear out collected: removes every `allIn` order after a forced snapshot.
- Delete order: only from the editor, confirm, no undo (snapshot is the safety net).
- A phase strip/hold on an order with no items uses `o.got`.
- Phase hold to 'arrived' when the order has 0 items sets `o.got = true`.
- Updates: `version.json` poll every ≥5 min on open/visibility; irrelevant natively.

---------------------------------------------------------------------

## 6. VERSIONLOG (lines 943-978)

- Array `VERSIONLOG` of **17 entries**, newest first.
- Fields per entry (3): `v` (string, e.g. `'1.16'`), `when` (string, human date like `'10 Sep 2026'`), `what` (string; HTML — contains `<b>…</b>`, `<i>`, and `\n\n` paragraph separators; typographic quotes/dashes via literal or `—` escapes).
- First (newest) = **v1.16, 10 Sep 2026**; last (oldest) = **v1.0, 1 Sep 2026** (first release).
- Sequence: 1.16 (10 Sep), 1.15 (7 Sep), 1.14 (4 Sep), 1.13 (4 Sep), 1.12 (4 Sep), 1.11 (3 Sep), 1.10 (3 Sep), 1.9 (3 Sep), 1.8 (3 Sep), 1.7 (3 Sep), 1.6 (3 Sep), 1.5 (2 Sep), 1.4 (2 Sep), 1.3 (1 Sep), 1.2 (1 Sep), 1.1 (1 Sep), 1.0 (1 Sep) — all 2026.
- Rendered in Settings → Version history as `v<v> · <when>` then each `\n\n` paragraph as `<p>` (HTML preserved). The whole array should be copied verbatim into the native app's What's New (convert the HTML bold/italic to attributed text; the entries are long — 1.14, 1.8, 1.7, 1.6 are several paragraphs each).
- Recommended: add a new entry for the native version at the head; keep these as history.

---------------------------------------------------------------------

## 7. MIGRATION CHECKLIST (what the native app must do for the history to come across)

1. Import must accept the `amspt-backup` envelope (section 2) exactly; also accept bare `{version, orders}`.
2. Preserve every order/item/todo/return field and the original `id`s, `createdAt`, `gotAt`, `doneAt`, `sentAt`, `openedAt`, `phaseAt`.
3. Preserve picture data URLs (JPEG base64) — they are in the file; convert to files/Core Data external storage but keep the bytes; keep remote URLs as they are (they may be dead).
4. Keep date strings as `YYYY-MM-DD` day-values (not instants) — convert to a calendar-day type in local time, not UTC.
5. Reproduce `colourKey` hash and the palette-key order so automatic colours do not change.
6. Do not drop items without name+picture, orders etc. silently — log them.
7. Keep derived values derived (`allIn`, `settled`, `effDue`, `lastDue`, `statusOf`, `phaseOf`).
8. Snapshots (`amspt.snapshots`) are not in the backup; if the user's real data lives in Safari/home-screen storage only, they must first use Export my data (the only way out), or copy-to-clipboard.
