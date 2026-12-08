// AMS Order Journey — the mail reader. Everything between the two marks below is AMS PackTrack 1.16's own reader
// (index.html lines 941–3398), unchanged, so every mail shape PackTrack learned to read still reads the same way.
// The app runs it in a hidden web view: it needs a real page to walk the pasted mail's links and pictures.
// Only the small bridge at the very end is new.
(() => {
'use strict';
// ===== PackTrack 1.16 reader: begin =====

/* ============ version log — newest first; [0].v is THE app version ============ */
const VERSIONLOG = [
  { v:'1.16', when:'10 Sep 2026',
    what:'<b>Export my data could save nothing and still say it had worked.</b> It used a plain download link, which does nothing inside an app opened from the Home Screen — and then noted that you had a backup anyway, which also switched off the reminder to make one for the next stretch. Since your orders live only on this phone, that was the one safety net that mattered.\n\nIt now hands the file to the normal iPhone share sheet, so you can drop it into Files, Mail or anywhere else — and it only writes down that you have a backup once a file has actually been saved. If you cancel the share sheet it says <b>Cancelled</b> and does not count it. The same fault has been fixed in AMS CountDown, and it is being worked through the other apps.' },
  { v:'1.15', when:'7 Sep 2026',
    what:'<b>Arrived</b> is now <b>Collected</b>. The last of the four states said what the parcel did; it now says what you did, which is the moment that actually matters \u2014 and it is the natural end of the journey that begins at <b>Ready to collect</b>.\n\nThe new word stands everywhere the old one stood: the state itself and the tick badge on the picture, the green group at the foot of the home screen, the chip along the top, the line on an order (“Collected”, or “All 3 items collected” for an order that came in several parcels), the little message when you hold a card, and the button in Settings that clears finished orders out.\n\nNothing else moved. The colour is still green, the tick is still the tick, holding a card still walks it through the same four states, and every order you already have sits exactly where it sat \u2014 the app only ever stored your ticks, never the word.' },
  { v:'1.14', when:'4 Sep 2026',
    what:'Sending things back. Sometimes the parcel arrives damaged, sometimes the thing inside does not work, and sometimes it never turns up at all — and until now the app had nothing to say about any of it.\n\nOpen an order and there is a new <b>Send something back</b> button under the items. A return belongs to the <b>item</b> rather than the whole order, because it is almost always one thing out of three that is the problem. Say what is wrong with it — damaged, faulty, wrong item, doesn’t fit, not as described, never arrived, changed your mind, or your own words — and record the <b>return number</b>, a link to the <b>return page or label</b>, and <b>how much money</b> you are owed.\n\nThe deadline offers itself. The app already knows the day the item landed, so it works out the <b>14 days</b> most shops give you and shows the arithmetic with a <b>Use it</b> button; nothing is filled in unless you tap it.\n\nA return then has its own journey, exactly like a delivery but in rose so the two can never be confused: <b>Sending back → Sent back → Refunded</b>. <b>Hold</b> the item to step it along, the same gesture and the same colour sweep and the same Undo. <b>Tap</b> it to open the return again — ticking a thing off as arrived when it is on its way back to the shop would mean nothing, so the tap does something useful instead.\n\nEverything on its way back is gathered under a rose <b>Returns</b> chip at the top of the home screen, which appears only when there is something in it. The order’s card writes the return under the date in place of the delivery state, since that is the live news, and the whole line turns <b>red</b> once the return-by date has gone past. The date lands on the <b>timeline</b> on the day it falls due, alongside the parcels. Changed your mind about changing your mind? Open it and tap <b>Not going back</b>.\n\nOne quiet piece of book-keeping came with it: an item that never arrived and has since been refunded now counts as settled, so an order with a lost parcel in it can finally close instead of waiting for ever. And the older “Return window closes” suggestion steps aside on any order that has a real return on it, rather than saying the same thing twice.' },
  { v:'1.13', when:'4 Sep 2026',
    what:'Better neighbours. All of your AMS apps live at the same web address, and each one used to clear out every stored copy it found there that was not its own \u2014 so opening this app in Safari quietly made the last app you had looked at fetch itself again the next time. It now tidies up only its own older copies and leaves the others alone. Your own data was never involved and is untouched.' },
  { v:'1.12', when:'4 Sep 2026',
    what:'One version number instead of two. The hidden store this app keeps on your phone used to carry a number of its own \u2014 version 1.11 of the app kept its files in a box labelled 12 \u2014 so the two never matched and it was confusing whenever it came up. The box is now named after the app version itself. Nothing changes in what you see or do; there is simply only one number now, and it is the one in the corner.' },
  { v:'1.11', when:'3 Sep 2026',
    what:'The boxes on the editor sheet pop. They were pale grey slabs that barely separated from the white sheet; every field is now white on a warm kraft border with a soft shadow beneath, and the one you are typing in gets a wider kraft ring. Nothing else on the sheet changed.' },
  { v:'1.10', when:'3 Sep 2026',
    what:'The colour swatches in the editor pop. They were small flat dots sitting on the white sheet; they are now larger and more saturated, lifted on a soft shadow with a thin white inner ring, and the one you have chosen grows a little and carries a white tick, so the choice is obvious at a glance rather than a thin dark outline you had to look for.' },
  { v:'1.9', when:'3 Sep 2026',
    what:'The tiles pop. Every colour a tile can wear — the shop’s own, the blue of <b>On its way</b>, the violet of <b>Ready to collect</b>, the green of <b>Arrived</b>, and the amber and red of today and overdue — is a clear notch deeper than it was, so a card stands off the background instead of melting into it. The coloured edge is a shade thicker, the picture frame a shade heavier, and each tile sits on a slightly stronger shadow. The same goes for the pills on the timeline. It is still flat colour, still warm, still no neon — just more of it. The small print on a tile is a touch darker to keep it easy to read on the deeper tint.' },
  { v:'1.8', when:'3 Sep 2026',
    what:'The app now reads <b>Swedish</b>, and it reads a carrier’s <b>text message</b> as readily as a mail.\n\nThe one that prompted it was a PostNord text — “Ditt REK från SAAB AB finns hos ICA Supermarket Spiralen, S:t Persgatan 110. Uppge 3130. Hämtas personligen senast 2026-09-17, ta med fysiskt leg.” — which the app could make nothing of. Pasted in now, it comes out as an order from SAAB AB, carried by PostNord, marked <b>Ready to collect</b> at <b>ICA Supermarket Spiralen, S:t Persgatan 110</b> (a tap opens it in Maps), containing one registered letter, with the pickup code 3130 and “bring photo ID” in the note.\n\nA ready-to-collect notice rarely says when the parcel will arrive — it says when it will be sent back. So the <b>last day to collect</b> (“Hämtas senast”, “bis spätestens”, “collect by”) now goes into the date box and the countdown runs to it, and the review sheet says so. The <b>pickup code</b> — “Uppge 3130”, “Abholcode 4711”, “PIN” — and a reminder to bring ID land in the note, where they are on the order screen when you are standing at the counter; on an order you already have, the note is added to rather than replaced.\n\nSwedish now works everywhere the app reads: dispatch and collect phrases (“har skickats”, “är på väg”, “finns hos”, “kan hämtas”), the <b>pickup place</b> lifted out of the sentence itself (“finns hos …”) rather than the whole line, delivery-date labels (“Beräknad leverans”), months and weekdays (“måndag 8 september”), “idag” and “imorgon”, order numbers, tracking labels (“Kolli-id”, “Spårningsnummer”) and the RR123456789SE shape of a registered letter, totals in kronor (“1 299 kr”), and “3–5 arbetsdagar” as a lead time. <b>PostNord</b> gets a tracking link of its own, and Bring, Budbee, Instabox, Airmee and Early Bird are recognised. When a notice names the sender — “Ditt paket från Zalando”, “Ihre Sendung von Thomann” — that becomes the shop.' },
  { v:'1.7', when:'3 Sep 2026',
    what:'The phases now go all the way down to the individual item, because shops split deliveries and one order is very often three parcels arriving on three different days.\n\nOn the order screen, <b>tap</b> an item to tick it off as before and <b>hold</b> it to step that one item along on its own — Ordered, On its way, Ready to collect, Arrived — with the same colour sweep under your finger and the same Undo afterwards. The row then takes that state’s colour, gets its own badge and says the state in words, so one order can plainly show one thing on its way, one waiting at the Paketshop and one already in the hall.\n\nOnce any item carries a state of its own the items drive the order, exactly as they already do for dates. The card on the home screen shows the state of the parcel that is <b>furthest along</b> — that is the one turning up next, and the one there might be something to do about — and writes the count next to it, “On its way · 1 of 3”, so the word is never allowed to overstate. Holding the order’s own card still moves everything at once and brings every outstanding item with it, and Undo puts every item back exactly as it was, one by one.\n\nTwo things you asked for on the card itself. The little state badge on the picture is <b>half again as big</b>, and the state is now also <b>written out in words on its own line under the date</b> — a lorry and “On its way”, a tick and “Arrived” — so it reads without having to work out what the colour means. The icons in the Where-it-is strip grew a little too.\n\nAnd because a dispatch mail arriving for an order whose items already carry their own states could otherwise have had nothing visible to change, such a mail now also carries the parcels that are <b>behind</b> up to where it says they are — never touching one that is already further on.' },
  { v:'1.6', when:'3 Sep 2026',
    what:'The app now knows <b>where</b> a parcel is, not just when it is due — and you tell it by holding the card.\n\nUntil now an order was either not here or here, with nothing in between, so the mail that says “Ihre Sendung ist unterwegs” had nowhere to go. There are four states now: <b>Ordered</b>, <b>On its way</b>, <b>Ready to collect</b>, <b>Arrived</b>. Hold a card on the home screen for half a second and it steps to the next one. While your finger is down the next state’s colour sweeps across the whole card so you can see what is coming, and lifting before it fills cancels it — nothing changes by accident. When it does land, the entire tile takes that colour: blue for on its way, violet for ready to collect, green for arrived, and the shop’s own colour while it is merely ordered. A little badge on the picture says the same thing as a symbol: a lorry, a map pin, a tick. The timeline pills work exactly the same way.\n\nStepping a card to Arrived ticks every item off, because that is what arriving means, and holding once more takes it round to Ordered and unticks them. Every step raises an <b>Undo</b> button for a few seconds which puts the order back <i>exactly</i> as it was — the tick dates on items you had already ticked by hand included. And the list no longer jumps back to the top under your finger.\n\nBecause a hidden gesture is a gesture you forget, the order screen has a new <b>Where it is</b> strip: all four states side by side, one tap to set any of them, and the ones already passed marked off. It is also the place the app admits what it knows — an order says “On its way · 3 days to go” now, rather than pretending the two are the same fact.\n\nBest of all it usually does the marking for you. Paste a dispatch mail and the app recognises it — versandt, verschickt, unterwegs, has shipped, on its way, out for delivery, har skickats — and marks the order On its way; one that says the parcel is waiting at a pickup point is marked Ready to collect, and its card then leads with <b>where to go</b> rather than the delivery date. It is careful about it: a mail that merely promises to tell you later (“wir informieren Sie, sobald Ihre Sendung unterwegs ist”) is not a dispatch, so the order confirmation does not trip it, and a mail can only ever move an order forward — re-reading an old confirmation cannot push it back to Ordered.\n\nOne small correction came with it. The “Coming” group used to describe itself as “On its way”, which it had no way of knowing. It says Coming now, and On its way means what it says.' },
  { v:'1.5', when:'2 Sep 2026',
    what:'Dates the app can work out for you — offered, never imposed. Many shops promise a delivery time rather than a date: “Lieferzeit 1–3 Werktage”. When PackTrack finds one and the mail names no actual day, the review sheet now shows the arithmetic and a <b>Use it</b> button. The count runs in working days from the order date, skipping weekends and Swedish röda dagar — långfredagen, annandag påsk, Kristi himmelsfärdsdag, nationaldagen and the rest, plus midsommarafton, julafton and nyårsafton, when nothing is delivered either. Where a mail states more than one time (“…, mit Gravur 2–4 Werktage”) the widest span is used, because that is the honest one. Nothing is filled in unless you tap the button, and a date that came from it is marked <b>(estimated)</b> on the order screen and with a <b>≈</b> on the card so it can never be mistaken for a promise — typing your own date clears the marking.\n\nFollow-ups now suggest themselves. Because the app already knows when things were promised and when they actually arrived, it can offer the to-dos that genuinely follow, each with its date already worked out: <b>chase the shop</b> three days after the promised date (or today, if it is already late), <b>return window closes</b> fourteen days after the last item arrived while you can still change your mind, and <b>register the warranty</b> a few working days after everything landed. Each suggestion says why it picked that date, and one tap adds it.\n\nFollow-ups can also carry dates of their own now, suggested or typed. A dated follow-up shows up on the timeline on the day it falls due, so returns and warranty deadlines sit alongside the parcels, and one that slips past its date turns red on the order screen.\n\nOne correction: the working-day calculations were built against Austrian public holidays by mistake. They are Swedish now.' },
  { v:'1.4', when:'2 Sep 2026',
    what:'Three things you asked for. First, an order can now hold a link straight back to the mail it came from: when one is there, the order screen shows an <b>Open the original mail</b> button under the tracking button and tapping it jumps to that message. If the mail you paste already contains a Spark link the app grabs it by itself; otherwise copy a link to the message in Spark and paste it into the new “Link to the mail” box. Apple Mail’s own message: links work just as well.\n\nSecond, every item can now have its own delivery date, which is how orders really behave — Amazon splits deliveries, and shops often promise one line sooner than another. Tick “Each item has its own delivery date” in the editor and each item gets its own date box. From then on the items drive the order: the big number counts down to the next item still outstanding, the order only turns red once the last one is overdue, and each item shows its own date on the order screen. The timeline is where it pays off most — instead of one blob, each item appears on the exact day it lands, named, so a single order can be spread across three different days. Untick the box and everything goes back to one date.\n\nThird, the button for adding an order from a mail was a clipboard that everyone read as a battery. It is now plainly an envelope.' },
  { v:'1.3', when:'1 Sep 2026',
    what:'Reading a mail a second time now repairs the order you already have, instead of doubling it. This matters straight after the last release: any order saved before it is missing its pictures, and the obvious fix is to paste the mail again — but the app had no way to tell that “Magnet-Haken SPOT inkl. 3M-Pad BLACK × 4” and the tidier “Magnet-Haken SPOT inkl. 3M-Pad BLACK” are the same thing, so it would have added all five items a second time.\n\nAn item is now recognised as one you already have when the two names differ by nothing more than a trailing quantity — the exact difference the improved reader creates. Its picture and quantity are filled in, and the order keeps the tidier of the two names. The rule is deliberately narrow: “Kabel” and “Kabelbinder” are still treated as two different things, and it works just as well for a short name like “Gravur × 1” as for a long one.\n\nSo to get the pictures onto an order you saved earlier: paste the same mail again and choose to update the order you already have. Nothing is duplicated, nothing you typed yourself is thrown away, and the pictures simply appear.' },
  { v:'1.2', when:'1 Sep 2026',
    what:'Pictures now come through from shops that are not Amazon. The first release could only recognise an item if the shop had wrapped it in a link to its product page — Amazon does that for everything, so Amazon mails worked perfectly, but a great many shops simply put a picture and some text in a row with no link at all. Those orders still arrived, but every single picture was quietly dropped. The app now also reads items straight out of the mail’s layout: it starts at each picture and walks outwards to the smallest block that also holds words, which is the item’s own row. And as a final safety net, if items are found but not one picture came with them while the mail plainly contains some, the pictures are matched to the items in the order they appear — far better than losing them.\n\nItem names come out cleaner as a result. A quantity written into the name the way many shops do it — “Magnet-Haken SPOT inkl. 3M-Pad BLACK × 4” — is now understood as a quantity of 4 and trimmed off the name, and trailing discount codes, prices and “Lieferzeit …” notes are stripped too, so the name is just the thing you bought. A quantity of one stays invisible, as before.\n\nThe order number is also found when the mail never labels it — “Bestellung AU105709 bestätigt” gives up its number now, while a properly labelled “Bestellnummer:” still wins whenever both are present.\n\nUnderneath all of this sits one small but far-reaching fix: table cells and line breaks join together with no space at all when a mail is read as plain text, turning “BLACK × 4” followed by a discount code into “BLACK × 4CSD6”. Everything now reads the layout with the spaces put back in, so quantities, prices and names stop running into each other.' },
  { v:'1.1', when:'1 Sep 2026',
    what:'A properly colourful home screen. The background is now a scattered confetti of soft flat shapes in all eight of the app’s shop colours — circles, rings and little tilted squares — so opening the app feels cheerful rather than beige. Every shape is a flat solid colour: there is not a single gradient anywhere in the app, on purpose. The cards sit a touch more prominently on top of the pattern so nothing gets harder to read, and the pattern stays put while the list scrolls over it. Opening an order still takes the whole screen into that shop’s own calm colour, with no confetti behind the details.\n\nTwo fixes came with it. A long delivery window on a card — “Sat 5 Sept – Mon 7 Sept” — used to run underneath the big day count on the right; card text now trims itself with a neat ellipsis instead, and a window is written the short way, “5–7 Sept”, so it fits comfortably. The full range is still spelled out in full on the order’s own screen.' },
  { v:'1.0', when:'1 Sep 2026',
    what:'First release. Hand a confirmation mail to the app and it reads it for you: the shop, the order number and order date, every item in the order with its own product picture, the total, the promised delivery date — a single day or a range like “zwischen dem 3. und 5. September” — the delivery service (DHL, Deutsche Post, Österreichische Post, DPD, GLS, Hermes, UPS, FedEx, PostNL, TNT, Amazon Logistics and more), the tracking number, the tracking link straight out of the mail, and the pickup place if the parcel is going to a post office, a Paketshop or a Packstation. German and English mails both work.\n\nThere are two ways to hand a mail over. Copy it in Mail and paste it into the app — this is the route that carries the product pictures across, because a rich paste keeps the images while plain text throws them away. Or set up the one-tap Apple Shortcut described in Settings and send the mail straight from its share sheet, which is faster but text-only. Either way the app shows you exactly what it found before anything is saved, says plainly what it could not find, and lets you correct every single field, so a miss is never a dead end.\n\nSend the dispatch mail the same way when it comes. If the order number matches an order you already have, PackTrack offers to fold it in rather than create a second one — filling in the carrier, the tracking number and the sharpened delivery date, and adding any pictures the first mail did not carry.\n\nThe home screen is one card per order, grouped into Late, Today, Almost here, Coming and Arrived. Every shop gets its own clear flat colour that it keeps for good, and the status colour on the number carries the message: red overdue, amber today, green all in. The button at the top right flips the whole thing into a timeline — a day-by-day strip of the days ahead showing which parcel lands when, with overdue ones banded at the top, orders with a delivery window drawn across every day they might turn up on, and anything without a date collected at the bottom.\n\nTap an order to tick items off one at a time as they actually arrive, because Amazon splits deliveries and one mail is usually several items. When the last item is ticked the order turns green and moves to Arrived. Each order also carries your own follow-ups — return the small one, register the warranty, check the invoice — with their own ticks and a home-screen chip counting every open one. If a pickup place is known, tapping it opens it in Maps.\n\nBackups, daily snapshots that prove themselves by reading back what they wrote, and self-updating are all built in. Everything is stored on this one device. Works fully offline as a home-screen app.' },
];

/* ============ returns ============
   Three states, because that is genuinely how a return goes: you decide to send
   it, you post it, and then — the part that actually costs money if forgotten —
   the shop pays you back. Rose throughout: it is not a delivery. */
const RET_ORDER = ['', 'todo', 'sent', 'done'];
const RT = {
  todo: { word:'Sending back', tab:'To send',  dot:'var(--ret)',  tint:'var(--ret-t)' },
  sent: { word:'Sent back',    tab:'Sent',     dot:'var(--rets)', tint:'var(--rets-t)' },
  done: { word:'Refunded',     tab:'Refunded', dot:'var(--done)', tint:'var(--done-t)' }
};
const RET_REASONS = ['Damaged', 'Faulty', 'Wrong item', "Doesn't fit", 'Not as described', 'Never arrived', 'Changed my mind'];

/* ============ storage ============ */
const KEY = 'amspt.v1';
const META_KEY = 'amspt.lastBackup';
const SNAP_KEY = 'amspt.snapshots';
const NUDGE_KEY = 'amspt.nudgeSnoozed';
const SNAP_MAX = 10;

const $ = (id) => document.getElementById(id);
const esc = (s) => String(s == null ? '' : s).replace(/[&<>"]/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const uid = () => Date.now().toString(36) + Math.random().toString(36).slice(2, 7);

let state = { version:1, orders:[] };
let view = 'list';          // 'list' | 'timeline' | 'detail'
let lastListView = 'list';  // which of the two to come back to from an order
let openId = null;          // order being viewed
let filter = 'open';        // 'open' | 'todo' | 'done' | 'all'
let draft = null;           // the order currently in the editor
let draftIsNew = false;
let draftFound = null;      // what the parser found, for the review note

function load(){
  try{
    const raw = localStorage.getItem(KEY);
    if(raw){
      const s = JSON.parse(raw);
      if(s && Array.isArray(s.orders)) return normalise(s);
    }
  }catch(e){}
  return { version:1, orders:[] };
}
/* A return is a parcel going the other way, so it gets its own little journey
   rather than a single "returned" flag: decided, posted, settled. */
function normRet(r){
  if(!r || !RET_ORDER.includes(r.phase) || r.phase === '') return null;
  return { phase:r.phase, reason:r.reason || '', by:r.by || '', no:r.no || '',
           url:r.url || '', amount:r.amount || '',
           openedAt:r.openedAt || '', sentAt:r.sentAt || '', doneAt:r.doneAt || '' };
}
function normalise(s){
  s.orders = s.orders.filter(o => o && o.id).map(o => ({
    id: o.id,
    createdAt: o.createdAt || new Date().toISOString(),
    shop: o.shop || '',
    orderNo: o.orderNo || '',
    ordered: o.ordered || '',
    due: o.due || '',
    dueTo: o.dueTo || '',
    carrier: o.carrier || '',
    tracking: o.tracking || '',
    trackUrl: o.trackUrl || '',
    total: o.total || '',
    note: o.note || '',
    pickup: o.pickup || '',
    mailUrl: o.mailUrl || '',
    estimated: !!o.estimated,
    phase: (o.phase === 'shipped' || o.phase === 'collect') ? o.phase : '',
    phaseAt: o.phaseAt || '',
    got: !!o.got,
    colour: (o.colour && PALETTE[o.colour]) ? o.colour : '',
    items: Array.isArray(o.items) ? o.items.filter(i => i && (i.name || i.img)).map(i => ({
      id: i.id || uid(), name: i.name || '', qty: i.qty || '', img: i.img || '',
      due: i.due || '', got: !!i.got, gotAt: i.gotAt || '',
      phase: (i.phase === 'shipped' || i.phase === 'collect') ? i.phase : '',
      ret: normRet(i.ret)
    })) : [],
    todos: Array.isArray(o.todos) ? o.todos.filter(t => t && t.text).map(t => ({
      id: t.id || uid(), text: t.text, due: t.due || '', done: !!t.done, doneAt: t.doneAt || ''
    })) : []
  }));
  return s;
}
function save(){ try{ localStorage.setItem(KEY, JSON.stringify(state)); }catch(e){ alert('This device refused to save — storage may be full.'); } }
function orderById(id){ return state.orders.find(o => o.id === id) || null; }

/* ============ dates ============ */
const DAY = 86400000;
const todayISO = () => isoOf(new Date());
function isoOf(d){ return d.getFullYear() + '-' + String(d.getMonth()+1).padStart(2,'0') + '-' + String(d.getDate()).padStart(2,'0'); }
function parseISO(s){ if(!s) return null; const p = s.split('-').map(Number); if(p.length !== 3 || !p[0]) return null; return new Date(p[0], p[1]-1, p[2]); }
function midnight(d){ const x = new Date(d); x.setHours(0,0,0,0); return x; }
function daysTo(iso){ const d = parseISO(iso); if(!d) return null; return Math.round((midnight(d) - midnight(new Date())) / DAY); }
function prettyDate(iso){
  const d = parseISO(iso); if(!d) return '';
  return d.toLocaleDateString('en-GB', { weekday:'short', day:'numeric', month:'short' });
}
function dayMonth(iso){
  const d = parseISO(iso); if(!d) return '';
  return d.toLocaleDateString('en-GB', { day:'numeric', month:'short' });
}
function longDate(iso){
  const d = parseISO(iso); if(!d) return '';
  return d.toLocaleDateString('en-GB', { weekday:'long', day:'numeric', month:'long', year:'numeric' });
}

function addDays(fromISO, k){
  const d = fromISO ? parseISO(fromISO) : midnight(new Date());
  if(!d) return '';
  d.setDate(d.getDate() + k);
  return isoOf(d);
}

/* ============ working days, Sweden ============
   A shop that says "1–3 Werktage" means working days, so weekends and röda
   dagar have to be skipped or the estimate is wrong by days.
   Midsommarafton, julafton and nyårsafton are not formally public holidays but
   nothing is delivered on them, so they count here. */
function easterSunday(y){
  const a=y%19, b=Math.floor(y/100), c=y%100, d=Math.floor(b/4), e=b%4,
        f=Math.floor((b+8)/25), g=Math.floor((b-f+1)/3), h=(19*a+b-d-g+15)%30,
        i=Math.floor(c/4), k=c%4, l=(32+2*e+2*i-h-k)%7,
        m=Math.floor((a+11*h+22*l)/451),
        mo=Math.floor((h+l-7*m+114)/31), day=((h+l-7*m+114)%31)+1;
  return new Date(y, mo-1, day);
}
const HOLIDAY_CACHE = {};
function holidaysFor(y){
  if(HOLIDAY_CACHE[y]) return HOLIDAY_CACHE[y];
  const e = easterSunday(y);
  const off = (k) => { const d = new Date(e); d.setDate(d.getDate() + k); return isoOf(d); };
  // Midsommarafton: the Friday falling 19–25 June (the day before Midsommardagen)
  const mid = new Date(y, 5, 19);
  while(mid.getDay() !== 5) mid.setDate(mid.getDate() + 1);
  const fixed = [
    '01-01',   // Nyårsdagen
    '01-06',   // Trettondedag jul
    '05-01',   // Första maj
    '06-06',   // Sveriges nationaldag
    '12-24',   // Julafton
    '12-25',   // Juldagen
    '12-26',   // Annandag jul
    '12-31'    // Nyårsafton
  ].map(md => y + '-' + md);
  const moving = [
    off(-2),   // Långfredagen
    off(1),    // Annandag påsk
    off(39),   // Kristi himmelsfärdsdag
    isoOf(mid) // Midsommarafton
  ];
  return (HOLIDAY_CACHE[y] = new Set(fixed.concat(moving)));
}
function isWorkday(d){
  const g = d.getDay();
  if(g === 0 || g === 6) return false;
  return !holidaysFor(d.getFullYear()).has(isoOf(d));
}
function addWorkdays(fromISO, k){
  const d = fromISO ? parseISO(fromISO) : midnight(new Date());
  if(!d) return '';
  let left = Math.max(0, k), guard = 0;
  while(left > 0 && guard++ < 400){
    d.setDate(d.getDate() + 1);
    if(isWorkday(d)) left--;
  }
  return isoOf(d);
}

/* ============ "Lieferzeit 1-3 Werktage" ============
   Only counted when a delivery word sits just before it, so a "2-4" inside a
   product name can't be mistaken for a lead time. A mail may state several
   ("…, mit Gravur 2-4 Werktage") — take the widest span, which is the honest one. */
const LEAD_NEAR = /(Lieferzeit|Lieferfrist|Lieferung|Liefertermin|Versand|Bearbeitungszeit|Zustellung|verschickt|verschicken|ship|dispatch|delivery|deliver|arriv|leverans|levereras|skickas|anl[äa]nder)/i;
const LEAD_UNITS = '(Werktage?n?|Arbeitstage?n?|business\\s+days?|working\\s+days?|arbetsdagar?|vardagar?|Tage?n?|days?|dagar?)';
const LEAD_RE = new RegExp(
  '(\\d{1,2})\\s*(?:[–—-]|bis|to)\\s*(\\d{1,2})\\s*' + LEAD_UNITS +
  '|(\\d{1,2})\\s*' + LEAD_UNITS, 'gi');

function findLeadTime(txt){
  if(!txt) return null;
  let m, best = null;
  LEAD_RE.lastIndex = 0;
  while((m = LEAD_RE.exec(txt)) !== null){
    if(!LEAD_NEAR.test(txt.slice(Math.max(0, m.index - 45), m.index))) continue;
    const unit = String(m[3] || m[5] || '').toLowerCase();
    const working = /werktag|arbeitstag|business|working|arbetsdag|vardag/.test(unit);
    const lo = m[1] ? +m[1] : +m[4];
    const hi = m[2] ? +m[2] : +m[4];
    if(!lo || lo > 60 || hi > 90 || hi < lo) continue;
    if(!best) best = { lo, hi, working };
    else best = { lo:Math.min(best.lo, lo), hi:Math.max(best.hi, hi), working:best.working || working };
  }
  return best;
}
function estimateFromLead(lead, fromISO){
  if(!lead) return null;
  const base = fromISO || todayISO();
  const step = lead.working ? addWorkdays : addDays;
  return { from: step(base, lead.lo), to: step(base, lead.hi) };
}
function leadWords(lead){
  if(!lead) return '';
  const unit = lead.working ? 'working day' : 'day';
  const span = lead.lo === lead.hi ? String(lead.lo) : lead.lo + '–' + lead.hi;
  return span + ' ' + unit + (lead.hi === 1 ? '' : 's');
}

/* ============ the delivery services we know ============ */
const CARRIERS = [
  { id:'Amazon',        re:/Amazon\s*(?:Logistics|Shipping|Transportdienstleister|Logistik)|\bAMZL\b/i,
    url:() => 'https://www.amazon.de/gp/css/order-history' },
  { id:'DHL',           re:/\bDHL\b/i,
    url:n => 'https://www.dhl.de/de/privatkunden/pakete-empfangen/verfolgen.html?piececode=' + n },
  { id:'Deutsche Post', re:/Deutsche\s*Post/i,
    url:n => 'https://www.deutschepost.de/sendung/simpleQueryResult.html?form.sendungsnummer=' + n },
  { id:'Post',          re:/Österreichische\s*Post|Post\s*AG|\bpost\.at\b|Austrian\s*Post/i,
    url:n => 'https://www.post.at/s/sendungsdetails?snr=' + n },
  { id:'DPD',           re:/\bDPD\b/i,
    url:n => 'https://tracking.dpd.de/status/de_DE/parcel/' + n },
  { id:'GLS',           re:/\bGLS\b/i,
    url:n => 'https://gls-group.com/AT/de/paketverfolgung?match=' + n },
  { id:'Hermes',        re:/\bHermes\b/i,
    url:n => 'https://www.myhermes.de/empfangen/sendungsverfolgung/sendungsinformation/#' + n },
  { id:'UPS',           re:/\bUPS\b/,
    url:n => 'https://www.ups.com/track?loc=de_AT&tracknum=' + n },
  { id:'FedEx',         re:/\bFedEx\b/i,
    url:n => 'https://www.fedex.com/fedextrack/?trknbr=' + n },
  { id:'PostNL',        re:/\bPostNL\b/i,
    url:n => 'https://postnl.post/detail?barcode=' + n },
  { id:'PostNord',      re:/\bPostNord\b|\bpostnord\.[a-z]{2,3}\b/i,
    url:n => 'https://tracking.postnord.com/se/?id=' + n },
  { id:'Bring',         re:/\bBring\s*(?:Parcels|Express|Home\s*Delivery|Pakke|Paket)|\bbring\.(?:com|se|no|dk)\b|\bBring\b(?=[^.\n]*\b(?:paket|pakke|kolli|sp[åa]r|s[äa]ndning|leverans|levering)\b)/i, url:() => '' },
  { id:'Budbee',        re:/\bBudbee\b/i, url:() => '' },
  { id:'Instabox',      re:/\bInstabox\b/i, url:() => '' },
  { id:'Airmee',        re:/\bAirmee\b/i, url:() => '' },
  { id:'Early Bird',    re:/\bEarly\s*Bird\b/i, url:() => '' },
  { id:'TNT',           re:/\bTNT\b/,
    url:n => 'https://www.tnt.com/express/de_at/site/shipping-tools/tracking.html?searchType=con&cons=' + n },
  { id:'GO!',           re:/\bGO!\s*Express|General\s*Overnight/i, url:() => '' },
  { id:'Schenker',      re:/\bSchenker\b/i, url:() => '' },
  { id:'trans-o-flex',  re:/trans-?o-?flex/i, url:() => '' },
];
function carrierDef(name){
  if(!name) return null;
  const exact = CARRIERS.find(c => c.id.toLowerCase() === String(name).trim().toLowerCase());
  if(exact) return exact;
  return CARRIERS.find(c => c.re.test(name)) || null;
}
function buildTrackUrl(carrier, number){
  const c = carrierDef(carrier);
  if(!c || !number) return c && c.id === 'Amazon' ? c.url() : '';
  try{ return c.url(encodeURIComponent(String(number).replace(/\s+/g,''))) || ''; }catch(e){ return ''; }
}

/* ============ months / weekdays — German, English and Swedish ============ */
const MONTHS = {
  jan:1, januar:1, january:1, januari:1, jän:1, jaen:1, jänner:1, jaenner:1,
  feb:2, februar:2, february:2, februari:2,
  mar:3, mär:3, maer:3, marz:3, märz:3, maerz:3, mrz:3, march:3, mars:3,
  apr:4, april:4,
  mai:5, may:5, maj:5,
  jun:6, juni:6, june:6,
  jul:7, juli:7, july:7,
  aug:8, august:8, augusti:8,
  sep:9, sept:9, september:9,
  okt:10, oct:10, oktober:10, october:10,
  nov:11, november:11,
  dez:12, dec:12, dezember:12, december:12
};
function monthNo(word){
  if(!word) return 0;
  const w = String(word).toLowerCase().replace(/\.$/, '').trim();
  if(MONTHS[w]) return MONTHS[w];
  if(MONTHS[w.slice(0,4)]) return MONTHS[w.slice(0,4)];
  if(MONTHS[w.slice(0,3)]) return MONTHS[w.slice(0,3)];
  return 0;
}
/* long names only — "so" and "do" are far too common in German prose */
const WEEKDAYS = {
  sonntag:0, sunday:0, söndag:0, montag:1, monday:1, måndag:1, dienstag:2, tuesday:2, tisdag:2,
  mittwoch:3, wednesday:3, onsdag:3, donnerstag:4, thursday:4, torsdag:4,
  freitag:5, friday:5, fredag:5, samstag:6, sonnabend:6, saturday:6, lördag:6
};

/* Build an ISO date, inferring a missing year so it lands near today. */
function mkDate(y, m, d){
  if(!m || m < 1 || m > 12 || !d || d < 1 || d > 31) return '';
  const now = new Date();
  let year = y;
  if(!year){
    year = now.getFullYear();
    const trial = new Date(year, m-1, d);
    const diff = Math.round((midnight(trial) - midnight(now)) / DAY);
    if(diff < -90) year += 1;
    else if(diff > 300) year -= 1;
  } else if(year < 100){
    year += 2000;
  }
  const dt = new Date(year, m-1, d);
  if(dt.getMonth() !== m-1 || dt.getDate() !== d) return '';   // e.g. 31 February
  return isoOf(dt);
}

/* The month has to be a REAL month name. Letting any word stand in for one made
   "zwischen dem 3. und 5. September" match "dem 3" and "und 5" first, eating both
   digits before the actual date could be read. Longest spellings come first. */
const MONTH_WORDS =
  'januari|januar|jänner|jaenner|january|jan|februari|februar|february|feb|märz|maerz|mars|marz|march|mar|mrz' +
  '|april|apr|mai|may|maj|juni|june|jun|juli|july|jul|augusti|august|aug|september|sept|sep' +
  '|oktober|october|okt|oct|november|nov|dezember|december|dez|dec';
const MW = '(?:' + MONTH_WORDS + ')(?![a-zäöüßåæø])';

/* One pass over a piece of text, collecting every date it can recognise, in order. */
const DATE_RE = new RegExp([
  '(20\\d{2})-(\\d{1,2})-(\\d{1,2})',                                       // 1-3   2026-09-05
  '(\\d{1,2})\\.[ \\t]*(\\d{1,2})\\.[ \\t]*(\\d{4}|\\d{2})?(?!\\d)',        // 4-6   05.09.2026
  '(\\d{1,2})\\.?[ \\t]*(' + MW + ')\\.?(?:[ \\t]+(\\d{4}))?',                // 7-9   5. September 2026
  '\\b(' + MW + ')\\.?[ \\t]+(\\d{1,2})(?!\\d)(?:st|nd|rd|th)?,?(?:[ \\t]+(\\d{4}))?'  // 10-12 September 5, 2026
].join('|'), 'gi');

/* "zwischen dem 3. und 5. September" — one month, two days. */
const RANGE_RE = new RegExp(
  '(\\d{1,2})\\.?\\s*(?:und|bis|to|and|och|till|[–—-])\\s*(?:[A-Za-zÄÖÜäöüßÅåÆæØø]{2,10},?\\s*)?' +
  '(\\d{1,2})\\.?\\s*(' + MW + ')\\.?(?:\\s+(\\d{4}))?', 'i');
function scanRange(text){
  const m = String(text || '').match(RANGE_RE);
  if(!m) return null;
  const mo = monthNo(m[3]);
  if(!mo) return null;
  const y = m[4] ? +m[4] : 0;
  const a = mkDate(y, mo, +m[1]), b = mkDate(y, mo, +m[2]);
  if(!a || !b || b <= a) return null;
  return { from:a, to:b };
}

function scanDates(text){
  const out = [];
  if(!text) return out;
  DATE_RE.lastIndex = 0;
  let m;
  while((m = DATE_RE.exec(text)) !== null){
    let iso = '';
    if(m[1]) iso = mkDate(+m[1], +m[2], +m[3]);
    else if(m[4]) iso = mkDate(m[6] ? +m[6] : 0, +m[5], +m[4]);
    else if(m[7]){ const mo = monthNo(m[8]); if(mo) iso = mkDate(m[9] ? +m[9] : 0, mo, +m[7]); }
    else if(m[10]){ const mo = monthNo(m[10]); if(mo) iso = mkDate(m[12] ? +m[12] : 0, mo, +m[11]); }
    if(iso && out.indexOf(iso) === -1) out.push(iso);
    if(out.length > 6) break;
  }
  return out;
}

/* "morgen", "tomorrow", "imorgon", "Montag" … when no real date is written out */
function relativeDate(tail){
  const t = ' ' + tail.toLowerCase() + ' ';
  if(/\b(heute|today|idag|i dag)\b/.test(t)) return todayISO();
  if(/\b(morgen|tomorrow|imorgon|i morgon)\b/.test(t) && !/\b(übermorgen|i övermorgon)\b/.test(t)) return isoOf(new Date(Date.now() + DAY));
  if(/\b(übermorgen|i övermorgon)\b/.test(t)) return isoOf(new Date(Date.now() + 2*DAY));
  for(const w in WEEKDAYS){
    if(new RegExp('\\b' + w + '\\b').test(t)){
      const want = WEEKDAYS[w];
      const now = new Date();
      let add = (want - now.getDay() + 7) % 7;
      if(add === 0) add = 7;
      return isoOf(new Date(Date.now() + add*DAY));
    }
  }
  return '';
}

/* ============================================================
   THE MAIL READER
   Two sources, always both used when available:
     • the DOM of the pasted mail — product links, pictures, tracking links
     • the plain text — order number, dates, carrier, tracking number, total
   Everything it finds is shown for review before a single byte is saved.
   ============================================================ */

function normText(s){
  return String(s || '')
    .replace(/ |​| | /g, ' ')
    .replace(/\r\n?/g, '\n')
    .replace(/[ \t]+/g, ' ')
    .replace(/ *\n */g, '\n')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

function blankOrder(){
  return { id:uid(), createdAt:new Date().toISOString(), shop:'', orderNo:'', ordered:'',
           due:'', dueTo:'', carrier:'', tracking:'', trackUrl:'', total:'', note:'',
           got:false, colour:'', pickup:'', mailUrl:'', estimated:false,
           phase:'', phaseAt:'', items:[], todos:[] };
}

/* ---- links: Amazon (and most senders) wrap every link in a redirector ---- */
function unwrapUrl(href){
  let u = String(href || '');
  for(let i = 0; i < 3; i++){
    const m = u.match(/[?&](?:U|url|u|redirect|dest|target)=([^&]+)/i);
    if(!m) break;
    let dec;
    try{ dec = decodeURIComponent(m[1]); }catch(e){ break; }
    if(!/^https?:\/\//i.test(dec)) break;
    u = dec;
  }
  return u;
}
function hostOf(url){ try{ return new URL(url).hostname.toLowerCase(); }catch(e){ return ''; } }
function domainOf(host){
  const parts = String(host || '').replace(/^www\./,'').split('.').filter(Boolean);
  if(parts.length <= 2) return parts.join('.');
  const tail2 = parts.slice(-2).join('.');
  if(/^(co|com|org|net|gov|ac|or)\.[a-z]{2}$/.test(tail2)) return parts.slice(-3).join('.');
  return tail2;
}

const SHOP_PRETTY = {
  amazon:'Amazon', ebay:'eBay', zalando:'Zalando', ikea:'IKEA', mediamarkt:'MediaMarkt',
  otto:'OTTO', xxxlutz:'XXXLutz', thomann:'Thomann', decathlon:'Decathlon',
  bergfreunde:'Bergfreunde', notebooksbilliger:'notebooksbilliger', galaxus:'Galaxus',
  digitec:'Digitec', conrad:'Conrad', hornbach:'Hornbach', obi:'OBI', bauhaus:'Bauhaus',
  hervis:'Hervis', intersport:'Intersport', gigasport:'Gigasport', sportscheck:'SportScheck',
  aliexpress:'AliExpress', temu:'Temu', etsy:'Etsy', apple:'Apple', saturn:'Saturn',
  alternate:'Alternate', cyberport:'Cyberport', bike24:'Bike24', canyon:'Canyon',
  globetrotter:'Globetrotter', universal:'Universal', interspar:'Interspar', rewe:'REWE',
  'shop-apotheke':'Shop Apotheke', 'jack-wolfskin':'Jack Wolfskin', patagonia:'Patagonia'
};
/* infrastructure, senders and CDNs — never the shop */
const SHOP_NOISE = /^(amazonses|amazonaws|media-amazon|ssl-images-amazon|images-amazon|mailchimp|list-manage|sendgrid|sendgrid\.net|mandrillapp|klaviyo|braze|exacttarget|sailthru|salesforce|hubspot|doubleclick|googleapis|gstatic|google|googletagmanager|facebook|twitter|x|instagram|youtube|linkedin|pinterest|tiktok|whatsapp|apple\.co|cloudfront|akamaized|akamai|fastly|cdn|w3|schema|paypal|klarna|visa|mastercard|trustpilot|trustedshops|shopify|shopifycdn|myshopify)\./;
const CARRIER_DOMAIN = /^(dhl|deutschepost|post|dpd|gls-group|myhermes|hermesworld|ups|fedex|postnl|tnt|dpdgroup|postnord|bring|budbee|instabox|airmee|earlybird)\./;

function shopFromDom(root){
  if(!root) return '';
  const counts = {}, carrierCounts = {};
  root.querySelectorAll('a[href]').forEach(a => {
    const d = domainOf(hostOf(unwrapUrl(a.getAttribute('href'))));
    if(!d || d.indexOf('.') === -1) return;
    if(SHOP_NOISE.test(d + '.')) return;
    if(CARRIER_DOMAIN.test(d + '.')){ carrierCounts[d] = (carrierCounts[d] || 0) + 1; return; }
    counts[d] = (counts[d] || 0) + 1;
  });
  const pick = (obj) => Object.keys(obj).sort((a,b) => obj[b] - obj[a])[0] || '';
  return prettyShop(pick(counts) || pick(carrierCounts));
}
function prettyShop(domain){
  if(!domain) return '';
  const first = domain.split('.')[0];
  if(SHOP_PRETTY[first]) return SHOP_PRETTY[first];
  if(SHOP_PRETTY[domain]) return SHOP_PRETTY[domain];
  return first.charAt(0).toUpperCase() + first.slice(1);
}
function shopFromText(txt){
  for(const k in SHOP_PRETTY){
    if(new RegExp('\\b' + k.replace(/[-]/g,'[- ]?') + '\\b', 'i').test(txt)) return SHOP_PRETTY[k];
  }
  const from = txt.match(/^(?:From|Von|Från)\s*:\s*([^<\n]{2,40})/mi);
  if(from) return from[1].replace(/["']/g,'').trim().slice(0, 30);
  /* "Ditt REK från SAAB AB finns hos…", "Ihr Paket von Thomann ist…" — the
     sender of a carrier's notice is the nearest thing to a shop it has */
  const snd = txt.match(SENDER_RE);
  const sender = snd ? (snd[1] || snd[2] || snd[3] || '').trim() : '';
  if(sender && !carrierDef(sender) && !/^(uns|us|oss|dir|Ihnen|you|dig)$/i.test(sender)) return sender.slice(0, 30);
  return '';
}
const SENDER_RE = new RegExp(
  '\\b(?:REK|paket(?:et)?|f[öo]rs[äa]ndelse(?:n)?|brev(?:et)?|leverans(?:en)?|kolli(?:t)?|order(?:n)?|best[äa]llning(?:en)?)(?:\\s+[A-Z0-9#-]{3,20})?\\s+fr[åa]n\\s+([^\\n,.]{2,40}?)(?=\\s+(?:finns|ligger|har|[äa]r|kan|v[äa]ntar|kommer|levereras|skickades|skickas|hämtas)\\b|[.,\\n]|$)' +
  '|\\b(?:Sendung|Paket|Lieferung|Bestellung|Einschreiben)\\s+von\\s+([^\\n,.]{2,40}?)(?=\\s+(?:ist|liegt|wurde|kann|wird|wartet|k[öo]nnen)\\b|[.,\\n]|$)' +
  '|\\b(?:parcel|package|shipment|order|delivery|letter)\\s+from\\s+([^\\n,.]{2,40}?)(?=\\s+(?:is|has|can|will|was|awaits|arrived)\\b|[.,\\n]|$)', 'i');

/* ---- pictures ---- */
const IMG_NOISE = /(pixel|spacer|transparent|1x1|blank|beacon|open\?|\/o\.gif|clear\.gif|logo|wordmark|badge|sprite|icon|footer|header|banner|social|facebook|twitter|instagram|appstore|app-store|googleplay|play-badge|unsubscribe|trustpilot|paypal|klarna|visa|mastercard|star|rating)/i;
function goodImg(img){
  const src = img.getAttribute('src') || '';
  if(!src || /^cid:/i.test(src)) return false;
  if(/^data:image\/gif/i.test(src)) return false;
  if(/\/images\/I\//.test(src)) return true;                    // Amazon product art — always keep
  if(IMG_NOISE.test(src)) return false;
  const w = parseInt(img.getAttribute('width') || '0', 10);
  const h = parseInt(img.getAttribute('height') || '0', 10);
  if((w && w < 40) || (h && h < 40)) return false;
  if(img.naturalWidth && img.naturalWidth < 40) return false;
  return true;
}
function absSrc(img){
  const s = img.getAttribute('src') || '';
  if(/^https?:|^data:/i.test(s)) return s;
  try{ return new URL(s, 'https://example.invalid/').href; }catch(e){ return s; }
}

/* ---- items out of the DOM ---- */
const PRODUCT_HREF = /\/(?:dp|gp\/product|gp\/aw\/d)\/[A-Z0-9]{6,}|\/itm\/\d{6,}|\/products?\/[\w-]{3,}|\/artikel\/|\/p\/[\w-]{3,}/i;
const NOT_A_PRODUCT = /^(?:bestellung|bestellungen|order|orders|view|ansehen|anzeigen|track|verfolg|sendungs|hilfe|help|kontakt|contact|abbestellen|unsubscribe|datenschutz|privacy|impressum|agb|terms|konto|account|mehr|more|hier|here|jetzt|now|zur|zum|shop|weiter|details|rechnung|invoice|retour|return|bewert|review|app\b|download)/i;

function productKey(href){
  const m = href.match(/\/(?:dp|gp\/product|gp\/aw\/d)\/([A-Z0-9]{6,})/i) || href.match(/\/itm\/(\d{6,})/);
  if(m) return m[1].toUpperCase();
  try{ return new URL(href).pathname.toLowerCase(); }catch(e){ return href.toLowerCase(); }
}
function itemsFromDom(root){
  if(!root) return [];
  const byKey = new Map();
  root.querySelectorAll('a[href]').forEach(a => {
    const href = unwrapUrl(a.getAttribute('href'));
    if(!PRODUCT_HREF.test(href)) return;
    const key = productKey(href);
    if(!byKey.has(key)) byKey.set(key, { name:'', img:'', qty:'' });
    const rec = byKey.get(key);
    const t = (a.textContent || '').replace(/\s+/g,' ').trim();
    if(t.length >= 6 && t.length <= 200 && !NOT_A_PRODUCT.test(t) && t.length > rec.name.length) rec.name = t;
    const im = a.querySelector('img');
    if(!rec.img && im && goodImg(im)) rec.img = absSrc(im);
  });

  // a product picture often sits beside its link rather than inside it
  byKey.forEach((rec, key) => {
    if(rec.img) return;
    const a = Array.from(root.querySelectorAll('a[href]'))
      .find(x => productKey(unwrapUrl(x.getAttribute('href'))) === key);
    if(!a) return;
    let node = a;
    for(let up = 0; up < 5 && node && node !== root; up++){
      node = node.parentElement;
      if(!node) break;
      const im = Array.from(node.querySelectorAll('img')).find(goodImg);
      if(im){ rec.img = absSrc(im); break; }
    }
  });

  // Quantity has to come from the item's OWN row. A plain character window
  // around the name reaches backwards into the previous item and picks up
  // its "Menge:" instead — so walk up to the smallest enclosing block.
  const QTY_RE = /(?:Menge|Anzahl|Stück|Stk\.?|Qty|Quantity)\s*[:.]?\s*(\d{1,3})(?!\d)|\bx\s?(\d{1,2})(?!\d)/i;
  const out = [];
  byKey.forEach((rec, key) => {
    if(!rec.name && !rec.img) return;
    if(rec.name){
      const a = Array.from(root.querySelectorAll('a[href]'))
        .find(x => productKey(unwrapUrl(x.getAttribute('href'))) === key && (x.textContent || '').trim());
      let node = a;
      for(let up = 0; up < 5 && node && node !== root; up++){
        node = node.parentElement;
        if(!node) break;
        const t = node.textContent || '';
        if(t.length > 500) break;                 // too big to be this item's own row
        const q = t.match(QTY_RE);
        if(q){ rec.qty = q[1] || q[2] || ''; break; }
      }
    }
    out.push({ id:uid(), name:rec.name || 'Item', qty:(rec.qty && rec.qty !== '1') ? rec.qty : '',
               img:rec.img || '', due:'', got:false, gotAt:'' });
  });
  return out.slice(0, 25);
}

/* ---- items out of the DOM when NOTHING is linked ----
   Amazon wraps every product in a link, so itemsFromDom finds them. Plenty of
   shops (Shopify-style "Bestellübersicht" mails) just put a picture and some
   text in a table row with no link at all — those used to fall through to the
   text reader, which has no way to carry a picture, so every picture was lost.
   This walks up from each picture to the smallest block that also holds text. */

/* Table cells and <br> concatenate with NO space in textContent
   ("BLACK × 4CSD6"), which breaks every word-boundary we rely on. */
function blockText(node){
  let s = '';
  const walk = (el) => {
    if(el.nodeType === 3){ s += el.nodeValue + ' '; return; }
    if(el.nodeType !== 1) return;
    const tag = el.tagName;
    if(tag === 'SCRIPT' || tag === 'STYLE') return;
    for(const c of el.childNodes) walk(c);
    s += ' ';
  };
  walk(node);
  return s.replace(/\s+/g, ' ').trim();
}

/* "Magnet-Haken SPOT inkl. 3M-Pad BLACK × 4 CSD6 (-29,92€) 119,80€ 89,88€"
   → name "Magnet-Haken SPOT inkl. 3M-Pad BLACK", qty "4".
   The × N marker reliably ends the product name in these layouts. */
function splitNameQty(raw){
  let t = String(raw || '').replace(/\([^)]*\)/g, ' ').replace(/\s+/g, ' ').trim();
  let qty = '';
  const qm = t.match(/\s[×xX]\s*(\d{1,3})(?!\d)(?![A-Za-zÄÖÜäöüß])/);
  if(qm){
    qty = qm[1];
    t = t.slice(0, qm.index);
  } else {
    const p = t.search(/(?:€|EUR|CHF|\$|£)\s?\d|\d[\d.,]{2,}\s?(?:€|EUR|CHF)/i);
    if(p > 4) t = t.slice(0, p);
  }
  t = t.replace(/\bLieferzeit\b.*$/i, '')
       .replace(/\s+/g, ' ').trim()
       .replace(/[·|,;:–—-]+$/, '').trim();
  return { name:t, qty:(qty && qty !== '1') ? qty : '' };
}

function itemsFromBlocks(root){
  if(!root) return [];
  const out = [], seen = new Set();
  Array.from(root.querySelectorAll('img')).filter(goodImg).forEach(im => {
    let node = im, block = null;
    for(let up = 0; up < 6 && node && node !== root; up++){
      node = node.parentElement;
      if(!node) break;
      const t = blockText(node);
      if(t.length >= 6){ block = node; break; }      // smallest ancestor that has words
    }
    if(!block) return;
    const raw = blockText(block);
    if(raw.length > 400) return;                     // too big to be one item's row
    const { name, qty } = splitNameQty(raw);
    if(name.length < 4 || name.length > 180) return;
    if(TEXT_NOISE.test(name)) return;
    if(!/[A-Za-zÄÖÜäöüß]{3}/.test(name)) return;
    const k = nameKey(name);
    if(!k || seen.has(k)) return;
    seen.add(k);
    out.push({ id:uid(), name:name.slice(0, 160), qty, img:absSrc(im), due:'', got:false, gotAt:'' });
  });
  return out.slice(0, 25);
}

/* ---- items out of plain text, when there is no DOM to work with ---- */
const PRICE_RE = /(?:EUR|€|CHF|USD|\$|£)\s?\d|\d[\d.,]*\s?(?:EUR|€|CHF)/i;
const TEXT_NOISE = /^(?:hallo|hi\b|guten tag|sehr geehrte|liebe|vielen dank|danke|thank you|thanks|bestellnummer|bestellung|order|lieferadresse|rechnungsadresse|versandadresse|zahlungsart|zahlungsmittel|versandart|versandkosten|zwischensumme|summe|gesamt|mwst|ust|steuer|verkauft von|verkauf durch|versand durch|geliefert von|amazon\.|impressum|datenschutz|abbestellen|unsubscribe|©|http|www\.|menge|anzahl|qty|quantity|preis|price|artikel-?nr|ihre bestellung|your order|track|sendungsverfolgung|voraussicht|zustellung|lieferung|arriving|estimated|delivery|rechnung|invoice|kundenservice|customer service|folgen sie|klicken)/i;
function itemsFromText(txt){
  const lines = txt.split('\n').map(l => l.trim()).filter(Boolean);
  const out = [], seen = new Set();
  for(let i = 0; i < lines.length && out.length < 12; i++){
    const L = lines[i];
    if(L.length < 10 || L.length > 180) continue;
    if(TEXT_NOISE.test(L)) continue;
    if(!/[A-Za-zÄÖÜäöüßÅå]{4}/.test(L)) continue;
    if(/^[\d\s.,:€$-]+$/.test(L)) continue;
    const near = [L, lines[i+1] || '', lines[i+2] || ''].join(' ');
    if(!PRICE_RE.test(near)) continue;
    const name = L.replace(/\s*(?:EUR|€)\s?[\d.,]+\s*$/i, '').replace(/\s+/g,' ').trim();
    if(name.length < 8) continue;
    const k = name.toLowerCase().slice(0, 40);
    if(seen.has(k)) continue;
    seen.add(k);
    out.push({ id:uid(), name:name.slice(0,160), qty:'', img:'', due:'', got:false, gotAt:'' });
  }
  return out;
}

/* ---- a way back to the mail this came from ----
   Spark hands out deep links in three shapes; Apple Mail uses message:. */
const MAIL_LINK_RE = /(https:\/\/sparkmailapp\.com\/dpl\/[^\s"'<>]+|readdle-?spark:\/\/[^\s"'<>]+|message:\/\/[^\s"'<>]+)/i;
function findMailLink(root, txt){
  if(root){
    const a = Array.from(root.querySelectorAll('a[href]'))
      .map(x => x.getAttribute('href'))
      .find(h => h && MAIL_LINK_RE.test(h));
    if(a) return a;
  }
  const m = String(txt || '').match(MAIL_LINK_RE);
  return m ? m[1] : '';
}

/* ---- where the parcel actually ends up ---- */
const PICKUP_KW = /(Abholstation|Abholort|Abholung|Abholbereit|Selbstabholung|Postfiliale|Post-?Filiale|Postpartner|Post\.Partner|Packstation|Paketshop|Paket-?Shop|PaketBox|Abgabestelle|Zustellbasis|Pickup\s*(?:point|station|location)?|Collection\s*point|Parcel\s*(?:shop|locker)|\bombud(?:et)?\b|utl[äa]mningsst[äa]lle|uth[äa]mtningsst[äa]lle|servicest[äa]lle|paketbox|paketsk[åa]p|service\s*point)/i;
/* A Swedish notice names the place in the sentence itself — "finns hos ICA
   Supermarket Spiralen, S:t Persgatan 110." — so take exactly that, not the
   whole line, which on a text message is the entire message. */
const PICKUP_AT_RE = new RegExp(
  '(?:finns|ligger|v[äa]ntar(?:\\s+p[åa]\\s+dig)?|kan\\s+h[äa]mtas|h[äa]mtas?|h[äa]mta(?:s)?\\s+ut|levererats?|levererad|utl[äa]mnas)' +
  '\\s+(?:nu\\s+)?(?:att\\s+h[äa]mtas?\\s+(?:ut\\s+)?)?(?:hos|p[åa]|till)\\s+(?:ditt\\s+|v[åa]rt\\s+|n[äa]rmaste\\s+)?' +
  '(?:ombud(?:et)?|utl[äa]mningsst[äa]lle(?:t)?|uth[äa]mtningsst[äa]lle(?:t)?|servicest[äa]lle(?:t)?|paketbox(?:en)?)?\\s*:?\\s*' +
  '([^\\n]{4,90}?)' +
  '(?=\\.(?:\\s|$)|\\s*[.!,]?\\s+(?:Uppge|Ange|H[äa]mtas?|Kod|Senast|Du\\b|Ta\\s+med|[ÖO]ppettider|Visa|Mvh|H[äa]lsningar)|,?\\s+senast\\b|\\n|$)', 'i');
function findPickup(txt){
  const at = String(txt || '').match(PICKUP_AT_RE);
  if(at && at[1]){
    const place = at[1].replace(/\s+/g, ' ').replace(/[\s,.!]+$/, '').trim();
    if(place.length >= 4 && /[A-Za-zÄÖÜäöüßÅå]{2}/.test(place)) return place.slice(0, 100);
  }
  const lines = String(txt || '').split('\n');
  for(const line of lines){
    if(!PICKUP_KW.test(line)) continue;
    const clean = line.replace(/\s+/g, ' ').trim();
    if(clean.length >= 4) return clean.slice(0, 100);
  }
  return '';
}

/* ---- the labelled facts ---- */
const DUE_LABEL = new RegExp(
  '(?:voraussichtlich\\w*\\s*(?:e[rns]?\\s*)?(?:liefer\\w*|zustell\\w*|ankunft)?' +
  '|geplante[rs]?\\s*(?:lieferung|zustellung)|liefertermin|lieferdatum|lieferzeitraum' +
  '|zustelldatum|zustellung(?:\\s*erfolgt)?|lieferung(?:\\s*(?:am|bis|zwischen|erfolgt))?|ankunft|wird\\s*geliefert|ankunftsdatum' +
  '|estimated\\s*delivery|expected\\s*(?:delivery|arrival)|delivery\\s*(?:date|estimate|by)|scheduled\\s*delivery' +
  '|guaranteed\\s*delivery|arriv\\w+|will\\s*arrive' +
  '|ber[äa]knad\\s*(?:leverans|ankomst)\\w*|f[öo]rv[äa]ntad\\s*(?:leverans|ankomst)\\w*|prelimin[äa]r\\s*leverans\\w*' +
  '|leveransdatum|leveransdag|leveranstid|leverans(?:\\s*(?:sker|senast|mellan|den|till\\s+dig))?' +
  '|levereras(?:\\s*(?:den|senast|mellan|till\\s+dig))?|anl[äa]nder(?:\\s*(?:den|senast|mellan))?)\\s*[:\\-–]?\\s*', 'i');

const ORDERNO_RES = [
  /\b(\d{3}-\d{7}-\d{7})\b/,
  /(?:Bestellnummer|Bestell-?\s?Nr\.?|Bestellnr\.?|Auftragsnummer|Auftrags-?\s?Nr\.?|Ordernummer|Order-?\s?nr\.?|Ordernr\.?|Best[äa]llningsnummer|Best[äa]llnings-?\s?nr\.?)\s*[:#]?\s*([A-Z0-9][A-Z0-9\/-]{4,29})/i,
  /(?:Order|Bestellung)\s*(?:number|no\.?|#|ID|Nr\.?)\s*[:#]?\s*([A-Z0-9][A-Z0-9\/-]{4,29})/i,
  /(?:Rechnungsnummer|Invoice\s*(?:number|no\.?))\s*[:#]?\s*([A-Z0-9][A-Z0-9\/-]{4,29})/i,
  // "Bestellung AU105709 bestätigt" — no label word at all, just the code.
  // Requiring a digit inside stops it matching "Bestellung bestätigt".
  /(?:Bestellung|Bestellnr|Order|Auftrag)\s*#?\s*([A-Z]{0,5}\d[A-Z0-9-]{3,24})\b/i
];
const AMT = '(?:EUR|€|CHF|USD|\\$|£|SEK|NOK|DKK)\\s?\\d(?:[\\d.,]{0,12}\\d)?|\\d(?:[\\d.,]{0,12}\\d)?\\s?(?:EUR|€|CHF|SEK|NOK|DKK|kr\\b|:-)' +
            '|\\d{1,3}(?:[ .]\\d{3})*(?:[.,]\\d{2})?\\s?(?:SEK|NOK|DKK|kr\\b|:-)';
const TOTAL_RES = [
  new RegExp('\\b(?:Gesamtsumme|Gesamtbetrag|Rechnungsbetrag|Bestellsumme|Endbetrag|Gesamtpreis|Summe\\s*gesamt|Order\\s*Total|Grand\\s*Total|Total\\s*(?:amount|paid|charged)|Totalsumma|Ordersumma|Att\\s*betala|Summa\\s*att\\s*betala|Totalt(?:\\s*att\\s*betala)?)\\s*[:.]?\\s*(' + AMT + ')', 'i'),
  new RegExp('\\b(?:Gesamt|Summe|Total|Summa)\\s*[:.]?\\s*(' + AMT + ')', 'i')
];
const TRACK_RE = /(?:Sendungsverfolgungsnummer|Sendungsnummer|Sendungs-?\s?ID|Sendungs-?\s?Nr\.?|Trackingnummer|Tracking-?\s?(?:Nummer|number|code|ID|No\.?)|Paketnummer|Paket-?\s?Nr\.?|Waybill|AWB|Frachtbrief(?:nummer)?|Tracking|Kolli-?\s?(?:id|nummer|nr\.?)|S[äa]ndnings-?\s?(?:id|nummer|nr\.?)|F[öo]rs[äa]ndelse-?\s?(?:id|nummer|nr\.?)|Sp[åa]rnings-?\s?(?:id|nummer|nr\.?)|Paket-?\s?id)\s*[:#]?\s*([A-Z0-9][A-Z0-9\s-]{6,34}[A-Z0-9])/i;
const TRACK_SHAPES = [
  /\b(1Z[0-9A-Z]{16})\b/,                 // UPS
  /\b(00340\d{15})\b/, /\b(00344\d{15})\b/, // DHL
  /\b([A-Z]{2}\d{9}[A-Z]{2})\b/,           // universal postal — RR123456789SE, a PostNord REK
  /\b(\d{12,22})\b/                       // Post / DPD / generic
];
const TRACK_HOSTS = /(dhl\.|deutschepost\.|post\.at|dpd\.|gls-group|myhermes|hermesworld|ups\.com|fedex\.com|postnl|postnord|bring\.|budbee|instabox|tnt\.com|progress-tracker|sendungsverfolgung|paketverfolgung|parceltracking|track-?trace|sp[åa]rning)/i;

function firstMatch(res, txt){
  for(const re of res){ const m = txt.match(re); if(m && m[1]) return m[1].trim(); }
  return '';
}
/* ============ what the mail says about where it is ============
   A dispatch mail is the commonest reason to touch an order at all, so the app
   should recognise one rather than make him say it twice. */
const SHIPPED_RE = /(ist unterwegs|sind unterwegs|unterwegs zu|versandt|verschickt|versendet|abgeschickt|Versandbest[äa]tigung|Versandmitteilung|hat (?:unser|das) Lager verlassen|Sendungsverfolgung ist|has (?:been )?shipped|have (?:been )?shipped|is on (?:its|the) way|are on (?:their|the) way|on its way|dispatched|shipping confirmation|shipment confirmation|out for delivery|har skickats?|[äa]r (?:nu )?skickad|har l[äa]mnat (?:v[åa]rt )?lager|[äa]r (?:nu )?p[åa] v[äa]g|leveransbekr[äa]ftelse|ute f[öo]r leverans|levereras idag)/i;
const COLLECT_RE = /(zur Abholung bereit|abholbereit|bereit zur Abholung|liegt (?:f[üu]r Sie )?(?:zur Abholung )?bereit|kann(?:st du|en Sie)? abgeholt werden|zum Abholen bereit|ready (?:for|to) (?:collect|collection|pick ?-?up)|available for collection|awaiting collection|redo (?:att h[äa]mtas?|f[öo]r (?:upp)?h[äa]mtning)|klar (?:att h[äa]mtas?|f[öo]r (?:upp)?h[äa]mtning)|(?:kan|f[åa]r) (?:nu )?h[äa]mtas?(?: ut)?|finns(?: nu)? (?:att h[äa]mtas?|hos|f[öo]r uth[äa]mtning|p[åa] (?:ditt |v[åa]rt )?(?:ombud|utl[äa]mningsst[äa]lle))|h[äa]mtas?(?: ut)?(?: personligen)? senast|ligger(?: nu)? (?:hos|p[åa] (?:ditt )?ombud)|v[äa]ntar p[åa] dig hos|levererats? till (?:ditt )?ombud)/i;
/* "we'll let you know as soon as it's on its way" is a promise, not a dispatch */
const PROMISE_RE = /\b(sobald|sowie|wenn|falls|once|when|as soon as|informieren|benachrichtigen|melden uns|notify|let you know|n[äa]r)\b/i;
function mailPhase(txt){
  const t = String(txt || '');
  const said = (re) => {
    const m = t.match(re);
    return !!m && !PROMISE_RE.test(t.slice(Math.max(0, m.index - 46), m.index));
  };
  if(said(COLLECT_RE)) return 'collect';
  return said(SHIPPED_RE) ? 'shipped' : '';
}

/* ============ the small print on a ready-to-collect notice ============
   "Hämtas senast 2026-09-17" — the last day to collect it — is the one date
   such a notice carries, so it stands in for the delivery date. The code to
   say at the counter and "bring ID" go into the note, where he will see them. */
const COLLECT_BY_RE = new RegExp(
  '(?:h[äa]mtas?(?:\\s+ut)?(?:\\s+personligen)?\\s+senast|senast(?:\\s+den)?|f[öo]re\\s+den' +
  '|abholen\\s+bis(?:\\s+zum|\\s+sp[äa]testens)?|abzuholen\\s+bis(?:\\s+zum)?|Abholfrist|Abholung\\s+bis(?:\\s+zum)?' +
  '|bis\\s+sp[äa]testens(?:\\s+zum)?|sp[äa]testens\\s+(?:am|bis(?:\\s+zum)?)' +
  '|(?:collect(?:ed)?|pick(?:ed)?\\s+up|collection)\\s+(?:by|before|until|deadline)|before\\s+it\\s+is\\s+(?:returned|sent\\s+back)' +
  '|(?:will\\s+be\\s+)?(?:held|kept|stored)(?:\\s+for\\s+you)?\\s+until)\\s*[:\\-–]?\\s*', 'i');
const CODE_LABEL = /\b(?:Uppge|Ange|H[äa]mtningskod|Uth[äa]mtningskod|Utl[äa]mningskod|Kollikod|Abhol-?[Cc]ode|Abholnummer|Abholungscode|PIN(?:-?[Cc]ode)?|Pick-?up\s*(?:code|PIN)|Collection\s*(?:code|PIN)|Access\s*code)\s*[:#]?\s*(?:kod(?:en)?\s*[:#]?\s*)?/i;
function findPickupCode(txt){
  const tail = labelTail(txt, CODE_LABEL, 20);
  const m = tail.match(/^([A-Z0-9]{3,12})\b/);      // digits or capitals — a word is not a code
  return m ? m[1] : '';
}
const ID_RE = /(fysiskt?\s+leg\b|legitimation|giltig\s+id-?handling|ta\s+med\s+(?:giltig\s+)?(?:id|leg)\b|Lichtbildausweis|amtlichen?\s+Ausweis|Ausweis\s+mit(?:zu)?bringen|(?:photo|valid)\s+ID\b|proof\s+of\s+identity)/i;
/* "REK" is PostNord's registered letter — the one thing in the box */
function parcelKind(txt){
  if(/\bREK\b/.test(txt) || /rekommenderat\s+brev|\bEinschreiben\b|registered\s+(?:letter|mail|post)\b/i.test(txt)) return 'Registered letter (REK)';
  return '';
}

function labelTail(txt, re, len){
  const m = txt.match(re);
  if(!m) return '';
  return txt.slice(m.index + m[0].length, m.index + m[0].length + (len || 110));
}

function readMail(root, rawText){
  const txt = normText(rawText || (root ? root.textContent : ''));
  const o = blankOrder();
  const found = {};

  /* ---- shop ---- */
  o.shop = shopFromDom(root) || shopFromText(txt);
  found.shop = !!o.shop;

  /* ---- order number ---- */
  o.orderNo = firstMatch(ORDERNO_RES, txt).replace(/\s+/g, '');
  found.orderNo = !!o.orderNo;

  /* ---- promised delivery ---- */
  const tail = labelTail(txt, DUE_LABEL, 120);
  if(tail){
    const rng = scanRange(tail);
    const ds = scanDates(tail);
    if(rng){
      o.due = rng.from; o.dueTo = rng.to;
    } else if(ds.length){
      o.due = ds[0];
      // a window — "zwischen dem 5. und 8. September", "Mon 8 – Wed 10 Sep"
      if(ds.length > 1 && /zwischen|bis|und|–|-|through|to\b|and\b/i.test(tail) && ds[1] > ds[0]) o.dueTo = ds[1];
    } else {
      o.due = relativeDate(tail);
    }
  }
  found.due = !!o.due;

  /* ---- order date ---- */
  const oTail = labelTail(txt, /(?:Bestelldatum|Bestellt am|Bestellung vom|Datum der Bestellung|Order\s*(?:date|placed)|Placed on)\s*[:\-]?\s*/i, 60);
  const oDates = scanDates(oTail);
  o.ordered = oDates[0] || '';
  found.ordered = !!o.ordered;

  /* ---- carrier ---- */
  for(const c of CARRIERS){ if(c.re.test(txt)){ o.carrier = c.id; break; } }
  found.carrier = !!o.carrier;

  /* ---- tracking number ---- */
  const tm = txt.match(TRACK_RE);
  if(tm && tm[1]){
    // A <br> leaves no space, so the next sentence is glued straight onto the
    // number ("…5544Ihre Sendung ist…"). Cut at the first ordinary word, then at
    // any lower case at all — real tracking numbers never contain lower case.
    o.tracking = tm[1].replace(/\s+/g, '')
      .replace(/[A-ZÄÖÜ][a-zäöüß].*$/, '')
      .replace(/[a-zäöüß].*$/, '')
      .replace(/[-]+$/, '');
  }
  if(!o.tracking && o.carrier && o.carrier !== 'Amazon'){
    for(const re of TRACK_SHAPES){ const m = txt.match(re); if(m){ o.tracking = m[1]; break; } }
  }
  if(o.tracking && o.tracking.length > 40) o.tracking = '';
  found.tracking = !!o.tracking;

  /* ---- tracking link, straight out of the mail ---- */
  if(root){
    const links = Array.from(root.querySelectorAll('a[href]')).map(a => unwrapUrl(a.getAttribute('href')));
    o.trackUrl = links.find(u => /^https?:/i.test(u) && TRACK_HOSTS.test(u)) || '';
  }
  if(!o.trackUrl){
    const m = txt.match(/https?:\/\/[^\s"'<>]+/g);
    if(m) o.trackUrl = m.find(u => TRACK_HOSTS.test(u)) || '';
  }
  if(!o.trackUrl) o.trackUrl = buildTrackUrl(o.carrier, o.tracking);
  found.trackUrl = !!o.trackUrl;

  /* ---- pickup place ---- */
  o.pickup = findPickup(txt);
  found.pickup = !!o.pickup;

  /* ---- where the mail says the parcel has got to ---- */
  o.phase = mailPhase(txt);
  found.phase = o.phase;

  /* ---- the last day to collect it, on a ready-to-collect notice ---- */
  found.collectBy = '';
  if(o.phase === 'collect'){
    const cTail = labelTail(txt, COLLECT_BY_RE, 40);
    const cd = cTail ? (scanDates(cTail)[0] || relativeDate(cTail)) : '';
    if(cd){
      found.collectBy = cd;
      if(!o.due){ o.due = cd; found.due = true; }
    }
  }

  /* ---- what to say and bring at the counter ---- */
  const code = findPickupCode(txt);
  found.code = !!code;
  const counter = [];
  if(code) counter.push('Pickup code ' + code);
  if(o.phase === 'collect' && ID_RE.test(txt)) counter.push('bring photo ID');
  o.note = counter.join(' · ');

  /* ---- a stated delivery time, when no actual date was given ---- */
  found.lead = findLeadTime(txt);
  found.leadFrom = o.ordered || todayISO();

  /* ---- a link back to the mail, when one was pasted along ---- */
  o.mailUrl = findMailLink(root, txt);
  found.mailUrl = !!o.mailUrl;

  /* ---- total ---- */
  o.total = firstMatch(TOTAL_RES, txt).replace(/\s+/g, ' ').trim();
  found.total = !!o.total;

  /* ---- the things in the box ---- */
  o.items = itemsFromDom(root);
  if(!o.items.length) o.items = itemsFromBlocks(root);
  if(!o.items.length) o.items = itemsFromText(txt);
  if(!o.items.length){
    const kind = parcelKind(txt);
    if(kind) o.items = [{ id:uid(), name:kind, qty:'', img:'', due:'', got:false, gotAt:'' }];
  }

  /* Last resort: we have items but not one picture, and the mail plainly has
     some. Pair them in the order they appear — far better than losing them. */
  if(root && o.items.length && !o.items.some(i => i.img)){
    const pics = Array.from(root.querySelectorAll('img')).filter(goodImg).map(absSrc);
    if(pics.length) o.items.forEach((it, i) => { if(pics[i]) it.img = pics[i]; });
  }
  found.items = o.items.length;
  found.pics = o.items.filter(i => i.img).length;

  if(!o.shop && o.items.length) o.shop = 'Order';
  return { order:o, found };
}

/* ============ pictures: keep a copy on the device where we're allowed ============ */
function shrink(blob, max){
  return new Promise((resolve) => {
    const url = URL.createObjectURL(blob);
    const img = new Image();
    img.onload = () => {
      let out = '';
      try{
        const s = Math.min(1, max / Math.max(img.width || 1, img.height || 1));
        const w = Math.max(1, Math.round((img.width || 1) * s));
        const h = Math.max(1, Math.round((img.height || 1) * s));
        const cv = document.createElement('canvas');
        cv.width = w; cv.height = h;
        const ctx = cv.getContext('2d');
        ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, w, h);
        ctx.drawImage(img, 0, 0, w, h);
        out = cv.toDataURL('image/jpeg', 0.82);
      }catch(e){ out = ''; }
      URL.revokeObjectURL(url);
      resolve(out);
    };
    img.onerror = () => { URL.revokeObjectURL(url); resolve(''); };
    img.src = url;
  });
}
async function cacheImage(url){
  if(!url || /^data:/i.test(url)) return url || '';
  try{
    const res = await fetch(url, { mode:'cors', credentials:'omit' });
    if(!res.ok) return '';
    const blob = await res.blob();
    if(!/^image\//.test(blob.type) || blob.size > 4000000) return '';
    return await shrink(blob, 240);
  }catch(e){ return ''; }   // the shop won't allow it — keep the link instead
}
/* Try to store every picture on the device, but never hold up a save for long. */
async function cacheOrderImages(order){
  const jobs = order.items.filter(i => i.img && !/^data:/i.test(i.img)).slice(0, 12);
  if(!jobs.length) return;
  const work = Promise.all(jobs.map(async (it) => {
    const data = await cacheImage(it.img);
    if(data) it.img = data;
  }));
  await Promise.race([work, new Promise(r => setTimeout(r, 7000))]);
}

/* ============ a happy colour for every order ============
   Each shop keeps the same colour every time, so Amazon is always Amazon —
   picked from the shop's name, and changeable by hand in the editor. */
const PALETTE = {
  coral: { dot:'#e0492c', tint:'#fbc9bc' },
  sun:   { dot:'#d38f06', tint:'#fce09a' },
  mint:  { dot:'#1f9a6e', tint:'#bfead5' },
  sky:   { dot:'#2f7fd0', tint:'#c3dbf8' },
  lilac: { dot:'#7d55d0', tint:'#d9ccf8' },
  rose:  { dot:'#d33f83', tint:'#f9c6db' },
  teal:  { dot:'#0f92a3', tint:'#b8e6ec' },
  kraft: { dot:'#b8652a', tint:'#f3d7bb' }
};
const PAL_KEYS = Object.keys(PALETTE);
function hashStr(s){ let h = 0; for(let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) >>> 0; return h; }
function colourKey(o){
  if(o.colour && PALETTE[o.colour]) return o.colour;
  return PAL_KEYS[hashStr((o.shop || o.id || '').toLowerCase()) % PAL_KEYS.length];
}
function colourOf(o){ return PALETTE[colourKey(o)]; }

/* ============ status — the colour is the message ============ */
const ST = {
  late:  { c:'var(--late)',  t:'var(--late-t)',  word:'Overdue' },
  today: { c:'var(--today)', t:'var(--today-t)', word:'Due today' },
  soon:  { c:'var(--soon)',  t:'var(--soon-t)',  word:'Almost here' },
  wait:  { c:'var(--wait)',  t:'var(--card)',    word:'Coming' },
  done:  { c:'var(--done)',  t:'var(--done-t)',  word:'All collected' }
};
/* An item that never turned up and has been refunded is settled too, or an
   order with a lost parcel in it could never close. */
function settled(i){ return i.got || (i.ret && i.ret.phase === 'done'); }
function allIn(o){ return o.items.length ? o.items.every(settled) : !!o.got; }
/* Items can each have their own delivery date (Amazon splits deliveries and
   plenty of shops promise per line). When any do, they drive the order: the
   countdown follows the next one still outstanding, lateness the last one. */
function itemDueList(o, pendingOnly){
  return o.items.filter(i => i.due && (!pendingOnly || !i.got)).map(i => i.due).sort();
}
function hasItemDates(o){ return o.items.some(i => i.due); }
function effDue(o){ const d = itemDueList(o, true); return d.length ? d[0] : o.due; }
function lastDue(o){
  const d = itemDueList(o, true);
  return d.length ? d[d.length - 1] : (o.dueTo || o.due);
}
function dueRange(o){
  if(hasItemDates(o)) return { a:effDue(o), b:lastDue(o) };
  return { a:o.due, b:(o.dueTo && o.dueTo !== o.due) ? o.dueTo : '' };
}
function statusOf(o){
  if(allIn(o)) return 'done';
  const ld = lastDue(o);
  if(!ld) return 'wait';
  const dLast = daysTo(ld);
  const ed = effDue(o);
  const dFirst = ed ? daysTo(ed) : dLast;
  if(dLast < 0) return 'late';
  if(dFirst === 0 || dLast === 0) return 'today';
  return dLast <= 2 ? 'soon' : 'wait';
}
function openTodos(o){ return o.todos.filter(t => !t.done).length; }
function gotCount(o){ return o.items.filter(i => i.got).length; }
function dueText(o){                       // long form, for the order screen
  const { a, b } = dueRange(o);
  if(!a) return '';
  return (b && b !== a) ? prettyDate(a) + ' – ' + prettyDate(b) : prettyDate(a);
}
function dueShort(o){                      // compact form, for cards and the timeline
  const { a, b } = dueRange(o);
  if(!a) return '';
  if(!b || b === a) return prettyDate(a);
  const da = parseISO(a), db = parseISO(b);
  const mA = da.toLocaleDateString('en-GB', { month:'short' });
  const mB = db.toLocaleDateString('en-GB', { month:'short' });
  return mA === mB ? `${da.getDate()}–${db.getDate()} ${mB}`
                   : `${da.getDate()} ${mA} – ${db.getDate()} ${mB}`;
}
function firstPic(o){ const i = o.items.find(x => x.img); return i ? i.img : ''; }

/* ============ phase — WHERE it is, as opposed to WHEN it is due ============
   The status colours above answer "when": overdue, today, coming. They cannot
   answer "where", which is the other half of the question — the shop still has
   it, it is underway, it is waiting to be collected, or it is here.

   Arrival is deliberately NOT stored as a phase. An order has arrived when its
   items are ticked, which is the one truth the app already had, and a second
   place to record the same fact would sooner or later disagree with the first.
   So only the two middle phases live in the data and the ends are worked out. */
/* The last phase is keyed 'arrived' and worded "Collected": the key is never
   stored anywhere and renaming it would put 'collect' and 'collected' side by
   side in the code, which is a confusion waiting to happen. */
const PHASE_ORDER = ['ordered', 'shipped', 'collect', 'arrived'];
const PH = {
  ordered: { word:'Ordered',           tab:'Ordered',   icon:'box',   dot:'', tint:'', pc:'var(--kraft)' },
  shipped: { word:'On its way',        tab:'On its way',icon:'truck', dot:'var(--ship)', tint:'var(--ship-t)', pc:'var(--ship)' },
  collect: { word:'Ready to collect',  tab:'To collect',icon:'pin',   dot:'var(--coll)', tint:'var(--coll-t)', pc:'var(--coll)' },
  arrived: { word:'Collected',         tab:'Collected', icon:'check', dot:'var(--done)', tint:'var(--done-t)', pc:'var(--done)' }
};
/* One order, several parcels: shops split deliveries, so an item has to be able
   to say where IT has got to. Items drive the order when any of them do — the
   same rule per-item dates already follow. */
function itemPhase(i){
  if(i.got) return 'arrived';
  return (i.phase === 'shipped' || i.phase === 'collect') ? i.phase : 'ordered';
}
function hasItemPhases(o){ return o.items.some(i => i.phase === 'shipped' || i.phase === 'collect'); }
function phaseOf(o){
  if(allIn(o)) return 'arrived';
  if(hasItemPhases(o)){
    /* the FURTHEST-ON parcel still outstanding, because that is the one turning
       up next and the one there might be something to do about */
    let best = 0;
    o.items.forEach(i => {
      if(i.got) return;
      const k = PHASE_ORDER.indexOf(itemPhase(i));
      if(k > best) best = k;
    });
    return PHASE_ORDER[best];
  }
  return (o.phase === 'shipped' || o.phase === 'collect') ? o.phase : 'ordered';
}
/* when the items disagree, say how many are at the phase the order is showing */
function phaseSplit(o){
  const ph = phaseOf(o);
  if(ph === 'arrived' || ph === 'ordered' || !hasItemPhases(o)) return null;
  const n = o.items.length;
  const at = o.items.filter(i => itemPhase(i) === ph).length;
  return at < n ? { at, n } : null;
}
function retOf(i){ return (i.ret && RT[i.ret.phase]) ? i.ret : null; }
function isReturning(i){ const r = retOf(i); return !!r && r.phase !== 'done'; }
/* the deadline is the part that bites, so it is the part that shouts */
function retLate(i){ const r = retOf(i); return !!r && r.phase === 'todo' && !!r.by && daysTo(r.by) < 0; }
function openReturns(o){ return o.items.filter(isReturning).length; }
function anyReturn(o){ return o.items.some(i => retOf(i)); }
/* the return the order should talk about: the most urgent one still open */
function leadReturn(o){
  const open = o.items.filter(isReturning);
  if(!open.length) return null;
  const late = open.filter(retLate);
  const pool = late.length ? late : open;
  const dated = pool.filter(i => i.ret.by).sort((a, b) => a.ret.by.localeCompare(b.ret.by));
  return dated[0] || pool[0];
}
function retSteps(i){
  const r = retOf(i);
  if(!r) return '';
  const bits = [RT[r.phase].word];
  if(r.reason) bits.push(r.reason);
  if(r.phase === 'todo' && r.by) bits.push((retLate(i) ? 'was due ' : 'by ') + prettyDate(r.by));
  if(r.phase === 'done' && r.amount) bits.push(r.amount);
  return bits;
}

/* A tile wears its shop's own colour until something is known about where it
   is; from then on it wears the phase, because that is the newer news. */
function tileColour(o){
  const ph = phaseOf(o);
  return ph === 'ordered' ? colourOf(o) : { dot:PH[ph].dot, tint:PH[ph].tint };
}
function nextPhase(o){
  return PHASE_ORDER[(PHASE_ORDER.indexOf(phaseOf(o)) + 1) % PHASE_ORDER.length];
}

/* Stepping an order along must be undoable in one tap, and exactly: arriving
   ticks every item and stepping off arrival unticks them again, so a mis-press
   must not cost the tick dates on items that were ticked by hand earlier. The
   whole previous shape is kept and put back verbatim. */
function phaseSnapshot(o){
  return { phase:o.phase || '', phaseAt:o.phaseAt || '', got:!!o.got,
           items:o.items.map(i => ({ id:i.id, got:!!i.got, gotAt:i.gotAt || '', phase:i.phase || '' })) };
}
function restorePhase(o, snap){
  o.phase = snap.phase; o.phaseAt = snap.phaseAt; o.got = snap.got;
  const was = new Map(snap.items.map(i => [i.id, i]));
  o.items.forEach(i => { const w = was.get(i.id); if(w){ i.got = w.got; i.gotAt = w.gotAt; i.phase = w.phase; } });
}
function setPhase(o, ph){
  const snap = phaseSnapshot(o);
  const wasArrived = allIn(o);
  const today = todayISO();
  if(ph === 'arrived'){
    o.phase = '';
    if(o.items.length) o.items.forEach(i => { i.phase = ''; if(!i.got){ i.got = true; i.gotAt = today; } });
    else o.got = true;
  } else {
    /* only coming back OFF arrival unticks anything — an order that is merely
       stepped along keeps whatever ticks it already had */
    if(wasArrived){
      if(o.items.length) o.items.forEach(i => { i.got = false; i.gotAt = ''; });
      else o.got = false;
    }
    o.phase = (ph === 'ordered') ? '' : ph;
    /* the whole order moved together, so its parcels stop disagreeing. o.phase
       is kept in step as well, so clearing every item cannot resurrect a stale
       order-level phase underneath. */
    o.items.forEach(i => { if(!i.got) i.phase = o.phase; });
  }
  o.phaseAt = today;
  save();
  return snap;
}
/* ...and one parcel out of several can be moved on its own */
function setItemPhase(o, it, ph){
  const snap = phaseSnapshot(o);
  const today = todayISO();
  if(ph === 'arrived'){
    it.phase = '';
    if(!it.got){ it.got = true; it.gotAt = today; }
  } else {
    if(it.got){ it.got = false; it.gotAt = ''; }
    it.phase = (ph === 'ordered') ? '' : ph;
  }
  o.phaseAt = today;
  save();
  return snap;
}
function stepItemTo(orderId, itemId, ph){
  const o = orderById(orderId);
  const it = o && o.items.find(x => x.id === itemId);
  if(!it || itemPhase(it) === ph) return;
  const snap = setItemPhase(o, it, ph);
  keepScroll = $('main').scrollTop;
  render();
  showToast((it.name || 'Item').slice(0, 22) + ' · ' + PH[ph].word, () => {
    const t = orderById(orderId);
    if(t){ restorePhase(t, snap); save(); keepScroll = $('main').scrollTop; render(); }
    hideToast();
  }, 'Undo', 6000);
}
/* the one thing both the long press and the phase strip call */
function stepOrderTo(id, ph){
  const o = orderById(id);
  if(!o) return;
  const before = phaseOf(o);
  if(before === ph) return;
  const snap = setPhase(o, ph);
  popId = id;
  keepScroll = $('main').scrollTop;
  render();
  showToast(PH[ph].word, () => {
    const t = orderById(id);
    if(t){ restorePhase(t, snap); save(); popId = id; keepScroll = $('main').scrollTop; render(); }
    hideToast();
  }, 'Undo', 6000);
}

/* ============ the long press ============
   Hold a tile and it steps to the next phase. The wash of the next phase's
   colour crossing the tile IS the feedback — there is no haptic to be had on
   iOS — and lifting the finger before it fills cancels the whole thing. */
const HOLD_MS = 520;
let popId = null;            // the tile to pop once the next render has drawn it
let holdFiredAt = 0;         // guards the click that iOS sends after the press
function attachHold(el, spec){
  let timer = null, sx = 0, sy = 0;
  const cancel = () => { clearTimeout(timer); timer = null; el.classList.remove('arming'); };
  el.addEventListener('contextmenu', (e) => e.preventDefault());
  el.addEventListener('pointerdown', (e) => {
    if(e.pointerType === 'mouse' && e.button !== 0) return;
    const nx = spec.next();
    if(!nx) return;
    sx = e.clientX; sy = e.clientY;
    el.style.setProperty('--nextc', nx.dot || nx.fallback || 'var(--kraft)');
    requestAnimationFrame(() => { if(timer) el.classList.add('arming'); });
    timer = setTimeout(() => {
      timer = null;
      el.classList.remove('arming');
      holdFiredAt = Date.now();
      spec.hold();
    }, HOLD_MS);
  });
  el.addEventListener('pointermove', (e) => {
    if(timer && (Math.abs(e.clientX - sx) > 10 || Math.abs(e.clientY - sy) > 10)) cancel();
  });
  ['pointerup', 'pointercancel', 'pointerleave'].forEach(t => el.addEventListener(t, cancel));
  /* the press has already redrawn the screen, so the click that follows can land
     on a brand new element — the guard has to be global, not per tile */
  el.addEventListener('click', () => {
    if(Date.now() - holdFiredAt < 700) return;
    spec.tap();
  });
}
function attachTileHold(el, id){
  attachHold(el, {
    next: () => {
      const o = orderById(id);
      if(!o) return null;
      const n = PH[nextPhase(o)];
      return { dot:n.dot, fallback:colourOf(o).dot };
    },
    hold: () => { const o = orderById(id); if(o) stepOrderTo(id, nextPhase(o)); },
    tap:  () => { openId = id; view = 'detail'; render(); }
  });
}
function popTile(){
  if(!popId) return;
  const el = document.querySelector(`[data-id="${popId}"]`);
  popId = null;
  if(!el) return;
  el.classList.add('pop');
  setTimeout(() => el.classList.remove('pop'), 400);
}

/* ============ suggested follow-ups ============
   The app already knows the dates that matter, so it can offer the two or three
   to-dos that actually follow from them rather than leaving you to remember. */
function lastArrivalDate(o){
  const ds = o.items.filter(i => i.got && i.gotAt).map(i => i.gotAt).sort();
  return ds.length ? ds[ds.length - 1] : '';
}
function suggestFollowUps(o){
  const has = (t) => o.todos.some(x => nameKey(x.text) === nameKey(t));
  const arrived = allIn(o);
  const arrival = lastArrivalDate(o) || (arrived ? todayISO() : '');
  const ld = lastDue(o);
  const out = [];

  if(!arrived && ld && phaseOf(o) === 'collect'){
    /* waiting at a pickup point, the date is the LAST day — the to-do is to go, not to chase */
    const soon = daysTo(ld) <= 1;
    out.push({ text:'Collect it' + (o.pickup ? ' from ' + o.pickup.split(',')[0].trim() : ''),
               due: soon ? todayISO() : addDays(ld, -1),
               why: soon ? 'it goes back after ' + prettyDate(ld) : 'the day before it goes back' });
  } else if(!arrived && ld){
    const late = daysTo(ld) < 0;
    out.push({ text:'Chase ' + (o.shop || 'the shop'),
               due: late ? todayISO() : addDays(ld, 3),
               why: late ? 'it is already overdue' : 'three days after the promised date' });
  }
  /* once something really is going back, the app is tracking the deadline
     properly and this softer nudge would only say the same thing twice */
  if(arrival && !anyReturn(o)){
    out.push({ text:'Return window closes', due:addDays(arrival, 14),
               why:'14 days from delivery to change your mind' });
  }
  if(arrived){
    out.push({ text:'Register the warranty', due:addWorkdays(arrival || todayISO(), 5),
               why:'while the receipt is still to hand' });
  }
  return out.filter(x => x.due && !has(x.text)).slice(0, 3);
}
function todoLate(t){ return !t.done && t.due && daysTo(t.due) < 0; }

/* ============ header, chips, bottom bar ============ */
function renderChrome(){
  $('brandVer').textContent = 'v' + VERSIONLOG[0].v;

  $('hbtns').innerHTML = view === 'detail'
    ? `<button class="iconbtn" id="backBtn" aria-label="Back"><svg class="hi"><use href="#icon-back"/></svg></button>
       <button class="iconbtn" id="editBtn" aria-label="Edit"><svg class="hi"><use href="#icon-pencil"/></svg></button>`
    : `<button class="iconbtn" id="viewBtn" aria-label="${view === 'timeline' ? 'Show the list' : 'Show the timeline'}">
         <svg class="hi"><use href="#icon-${view === 'timeline' ? 'list' : 'calendar'}"/></svg></button>`;
  if(view === 'detail'){
    $('backBtn').addEventListener('click', () => { view = lastListView; openId = null; render(); });
    $('editBtn').addEventListener('click', () => { const o = orderById(openId); if(o) openEditor(o, false, null); });
  } else {
    $('viewBtn').addEventListener('click', () => {
      view = view === 'timeline' ? 'list' : 'timeline';
      lastListView = view;
      render();
    });
  }

  $('bottombar').innerHTML = view !== 'detail'
    ? `<button class="iconbtn" id="addBtn" aria-label="Add an order by hand"><svg class="hi"><use href="#icon-plus"/></svg></button>
       <button class="iconbtn prime" id="mailBtn" aria-label="Paste an order mail"><svg class="hi"><use href="#icon-paste"/></svg></button>
       <button class="iconbtn" id="setBtn" aria-label="Settings"><svg class="hi"><use href="#icon-settings"/></svg></button>`
    : '';
  if(view !== 'detail'){
    $('addBtn').addEventListener('click', () => openEditor(blankOrder(), true, null));
    $('mailBtn').addEventListener('click', openPaste);
    $('setBtn').addEventListener('click', openSettings);
  }

  const chips = $('chips');
  if(view !== 'list'){ chips.innerHTML = ''; chips.style.display = 'none'; return; }
  chips.style.display = '';
  const openN = state.orders.filter(o => !allIn(o)).length;
  const lateN = state.orders.filter(o => statusOf(o) === 'late').length;
  const todoN = state.orders.reduce((n, o) => n + openTodos(o), 0);
  const doneN = state.orders.filter(o => allIn(o)).length;
  const retN = state.orders.reduce((n, o) => n + openReturns(o), 0);
  const defs = [
    { k:'open', label:'Waiting', n:openN },
    { k:'todo', label:'Follow-ups', n:todoN },
    { k:'ret',  label:'Returns', n:retN },
    { k:'done', label:'Collected', n:doneN },
    { k:'all',  label:'Everything', n:state.orders.length }
  ];
  chips.innerHTML = defs.filter(d => d.k !== 'ret' || d.n || filter === 'ret').map(d =>
    `<button class="chip${filter === d.k ? ' sel' : ''}${d.k === 'ret' ? ' ret' : ''}${d.k === 'open' && lateN ? ' alarm' : ''}" data-k="${d.k}">${d.label}${d.n ? `<span class="n">${d.n}</span>` : ''}</button>`
  ).join('');
  chips.querySelectorAll('.chip').forEach(b =>
    b.addEventListener('click', () => { filter = b.dataset.k; render(); }));
}

/* ============ the home list ============ */
function orderCard(o){
  const st = statusOf(o);
  const s = ST[st];
  const ph = phaseOf(o);
  const pic = firstPic(o);
  const n = o.items.length;
  const got = gotCount(o);

  const bits = [];
  /* once it is waiting to be collected, WHERE to go is the useful line */
  if(ph === 'collect' && o.pickup) bits.push(`<b>${esc(o.pickup)}</b>`);
  const dt = dueShort(o);
  if(dt) bits.push(`<b>${o.estimated ? '≈ ' : ''}${esc(dt)}</b>`);
  if(o.carrier) bits.push(esc(o.carrier));
  if(n > 1) bits.push(got ? `${got} of ${n} in` : `${n} items`);
  else if(o.total) bits.push(esc(o.total));

  let right;
  if(st === 'done'){
    right = `<svg class="hi otick" style="width:30px;height:30px;margin-left:auto"><use href="#icon-check"/></svg>`;
  } else if(st === 'late'){
    const d = Math.abs(daysTo(lastDue(o)));
    right = `<div class="onum">${d}</div><div class="olbl">${d === 1 ? 'day late' : 'days late'}</div>`;
  } else if(st === 'today'){
    right = `<div class="oword">Today</div>`;
  } else if(effDue(o) || lastDue(o)){
    const d = daysTo(effDue(o) || lastDue(o));
    right = `<div class="onum">${d}</div><div class="olbl">${d === 1 ? 'day' : 'days'}</div>`;
  } else {
    right = `<div class="oword" style="color:var(--ink-dim)">No date</div>`;
  }

  const ot = openTodos(o);
  const split = phaseSplit(o);
  const lead = leadReturn(o);
  const retN = openReturns(o);
  const tc = tileColour(o);
  return `<button class="ordercard" data-id="${o.id}" style="--c:${s.c}; --oc:${tc.dot}; --oct:${tc.tint}">
    <span class="thumbwrap">
      <span class="thumb"><svg class="hi" style="width:26px;height:26px"><use href="#icon-box"/></svg>${pic ? `<img src="${esc(pic)}" alt="" loading="lazy" onerror="this.remove()" />` : ''}</span>
      ${ph === 'ordered' ? '' : `<span class="phbadge"><svg class="hi"><use href="#icon-${PH[ph].icon}"/></svg></span>`}
    </span>
    <span class="omid">
      <span class="oshop">${esc(o.shop || 'Order')}</span>
      <span class="osub">${bits.join(' · ') || esc(s.word)}</span>
      ${lead ? `<span class="retline${retLate(lead) ? ' late' : ''}">
        <svg class="hi"><use href="#icon-return"/></svg><b>${esc(RT[lead.ret.phase].word)}</b>${(() => {
          /* the card is narrow, so say the ONE thing that matters: how late it
             is, else when it is due, else how many are going back */
          let tail = '';
          if(lead.ret.by && lead.ret.phase === 'todo'){
            const d = daysTo(lead.ret.by);
            tail = d < 0 ? `${-d} day${d === -1 ? '' : 's'} late`
                 : d === 0 ? 'today'
                 : 'by ' + dayMonth(lead.ret.by);
          } else if(retN > 1) tail = retN + ' items';
          return tail ? `<span class="rdim">· ${esc(tail)}</span>` : '';
        })()}</span>`
      : ph === 'ordered' ? '' : `<span class="ophase">
        <svg class="hi"><use href="#icon-${PH[ph].icon}"/></svg><b>${esc(PH[ph].word)}</b>${
          split ? `<span class="pcount">· ${split.at} of ${split.n}</span>` : ''}</span>`}
      ${ot ? `<span class="todobadge"><svg class="hi" style="width:13px;height:13px"><use href="#icon-list"/></svg>${ot} follow-up${ot === 1 ? '' : 's'}</span>` : ''}
    </span>
    <span class="oright">${right}</span>
  </button>`;
}

function renderList(){
  const main = $('main');
  if(!state.orders.length){
    main.innerHTML = `<div class="empty">
      <svg class="hi"><use href="#icon-box"/></svg>
      <div class="big">Nothing on its way</div>
      <p>Ordered something? Open the confirmation mail in <b>Mail</b>, <b>Select All</b> → <b>Copy</b>, then tap the clipboard button below and paste it in.</p>
      <p>The plus button adds an order by hand.</p>
    </div>`;
    return;
  }

  let pool;
  if(filter === 'open') pool = state.orders.filter(o => !allIn(o));
  else if(filter === 'todo') pool = state.orders.filter(o => openTodos(o) > 0);
  else if(filter === 'ret') pool = state.orders.filter(o => openReturns(o) > 0);
  else if(filter === 'done') pool = state.orders.filter(o => allIn(o));
  else pool = state.orders.slice();

  if(!pool.length){
    const msg = { open:'Nothing is on its way right now.', todo:'No open follow-ups — all clear.',
                  ret:'Nothing is going back.', done:'Nothing collected yet.', all:'No orders yet.' }[filter];
    main.innerHTML = `<div class="empty"><p>${esc(msg)}</p></div>`;
    return;
  }

  const rank = { late:0, today:1, soon:2, wait:3, done:4 };
  pool.sort((a, b) => {
    const ra = rank[statusOf(a)], rb = rank[statusOf(b)];
    if(ra !== rb) return ra - rb;
    const da = lastDue(a), db = lastDue(b);
    if(ra === 4) return (b.createdAt || '').localeCompare(a.createdAt || '');   // newest arrivals first
    if(da && db) return da.localeCompare(db);
    if(da) return -1;
    if(db) return 1;
    return (b.createdAt || '').localeCompare(a.createdAt || '');
  });

  const groups = [
    { k:'late',  title:'Late' },
    { k:'today', title:'Today' },
    { k:'soon',  title:'Almost here' },
    { k:'wait',  title:'Coming' },
    { k:'done',  title:'Collected' }
  ];
  let html = '';
  groups.forEach(g => {
    const rows = pool.filter(o => statusOf(o) === g.k);
    if(!rows.length) return;
    html += `<div class="grouphd"><span class="gdot" style="background:${ST[g.k].c}"></span>${g.title}<span class="gline"></span></div>
             <div class="cards">${rows.map(orderCard).join('')}</div>`;
  });
  main.innerHTML = html;
  main.querySelectorAll('.ordercard').forEach(b => attachTileHold(b, b.dataset.id));
}

/* ============ one order, up close ============ */
function renderDetail(){
  const o = orderById(openId);
  if(!o){ view = lastListView; return renderList(); }
  const st = statusOf(o);
  const s = ST[st];
  const ph = phaseOf(o);
  const main = $('main');

  const trackUrl = o.trackUrl || buildTrackUrl(o.carrier, o.tracking);
  const when = [];
  const dt = dueText(o);
  if(dt) when.push(`<span><svg class="hi"><use href="#icon-calendar"/></svg></span><span>${esc(dt)}${o.estimated ? ' <i style="opacity:.8;font-style:normal">(estimated)</i>' : ''}</span>`);
  if(o.carrier) when.push(`<span class="sep">·</span><span><svg class="hi"><use href="#icon-truck"/></svg></span><span>${esc(o.carrier)}</span>`);
  const pickupLine = o.pickup
    ? `<a class="dwhen" style="align-items:flex-start; text-decoration:none; color:#fff"
          href="https://maps.apple.com/?q=${encodeURIComponent(o.pickup)}" target="_blank" rel="noopener">
         <span><svg class="hi"><use href="#icon-pin"/></svg></span>
         <span style="flex:1; text-decoration:underline; text-underline-offset:3px">${esc(o.pickup)}</span>
       </a>`
    : '';

  let statusLine = s.word;
  if(st === 'late'){
    const d = Math.abs(daysTo(lastDue(o)));
    statusLine = `Overdue by ${d} day${d === 1 ? '' : 's'}`;
  } else if(st === 'wait' && (effDue(o) || lastDue(o))){
    const d = daysTo(effDue(o) || lastDue(o));
    statusLine = `${d} day${d === 1 ? '' : 's'} to go`;
  } else if(st === 'done'){
    const n = o.items.length;
    statusLine = n > 1 ? `All ${n} items collected` : 'Collected';
  } else if(st === 'wait' && !effDue(o)){
    statusLine = 'No date given';
  }
  if(ph === 'shipped' || ph === 'collect'){
    const sp = phaseSplit(o);
    statusLine = PH[ph].word + (sp ? ` (${sp.at} of ${sp.n})` : '') + ' · ' + statusLine;
  }
  if(st !== 'done' && o.items.length > 1 && gotCount(o)) statusLine += ` · ${gotCount(o)} of ${o.items.length} already in`;

  const rows = o.items.length
    ? o.items.map(i => {
        const r = retOf(i);
        /* once something is going back, THAT is its journey — the delivery
           phase it used to be in is history and would only confuse */
        const ip = itemPhase(i);
        const mid = r ? RT[r.phase] : (ip === 'ordered' || ip === 'arrived' ? null : PH[ip]);
        const sub = r
          ? retSteps(i).map((t, k) => k === 0 ? `<span class="pword">${esc(t)}</span>`
              : (retLate(i) && /^(was due|by) /.test(t) ? `<span class="rlate">${esc(t)}</span>` : esc(t)))
          : [
            (i.qty && i.qty !== '1') ? '×' + esc(i.qty) : '',
            (i.due && !i.got) ? esc(prettyDate(i.due)) : '',
            i.got && i.gotAt ? 'ticked ' + prettyDate(i.gotAt) : '',
            mid ? `<span class="pword">${esc(mid.word)}</span>` : ''
          ].filter(Boolean);
        return `
        <button class="tickrow${!r && i.got ? ' on' : ''}${r ? ' returning' : (mid ? ' phased' : '')}" data-item="${i.id}"${
          mid ? ` style="--ic:${mid.dot}; --ict:${mid.tint}"` : ''}>
          <span class="tbox"><svg class="hi"><use href="#icon-${r ? 'return' : 'check'}"/></svg></span>
          <span class="tpic"><svg class="hi"><use href="#icon-box"/></svg>${i.img ? `<img src="${esc(i.img)}" alt="" loading="lazy" onerror="this.remove()" />` : ''}${
            mid && !r ? `<span class="tibadge"><svg class="hi"><use href="#icon-${mid.icon}"/></svg></span>` : ''}</span>
          <span class="tmid">
            <span class="tname">${esc(i.name || 'Item')}</span>
            ${sub.length ? `<span class="tsub">${sub.join(' · ')}</span>` : ''}
          </span>
        </button>`; }).join('')
    : `<button class="tickrow${o.got ? ' on' : ''}" data-whole="1">
         <span class="tbox"><svg class="hi"><use href="#icon-check"/></svg></span>
         <span class="tpic"><svg class="hi"><use href="#icon-box"/></svg></span>
         <span class="tmid"><span class="tname">The whole order</span></span>
       </button>`;

  const todos = o.todos.map(t => `
    <div class="tickrow${t.done ? ' on' : ''}">
      <span class="tbox" data-todo="${t.id}"><svg class="hi"><use href="#icon-check"/></svg></span>
      <span class="tmid" data-todo="${t.id}">
        <span class="tname">${esc(t.text)}</span>
        ${t.due ? `<span class="tsub${todoLate(t) ? ' late' : ''}">${todoLate(t) ? 'was due ' : 'by '}${esc(prettyDate(t.due))}</span>` : ''}
      </span>
      <button class="tdel" data-todel="${t.id}" aria-label="Remove"><svg class="hi" style="width:17px;height:17px"><use href="#icon-close"/></svg></button>
    </div>`).join('');

  const sugg = suggestFollowUps(o);
  const suggHtml = sugg.length ? `<div class="suggests">${sugg.map((x, i) => `
    <button class="sugg" data-sug="${i}">
      <svg class="hi"><use href="#icon-plus"/></svg>
      <span><b>${esc(x.text)}</b> · ${esc(prettyDate(x.due))}<span class="sw">${esc(x.why)}</span></span>
    </button>`).join('')}</div>` : '';

  const facts = [
    ['Order number', o.orderNo],
    ['Ordered on', o.ordered ? longDate(o.ordered) : ''],
    ['Total', o.total],
    ['Pickup place', o.pickup],
    ['Tracking number', o.tracking],
    ['Note', o.note]
  ].filter(f => f[1]);

  const phi = PHASE_ORDER.indexOf(ph);
  const phaseStrip = `<div class="phaserow">${PHASE_ORDER.map((k, i) => `
      <button class="phbtn${i === phi ? ' on' : (i < phi ? ' past' : '')}" data-phase="${k}" style="--pc:${PH[k].pc}">
        <svg class="hi"><use href="#icon-${PH[k].icon}"/></svg>${esc(PH[k].tab)}
      </button>`).join('')}</div>
    <div class="phhint">${ph === 'arrived'
        ? 'All ticked off. Tap a step back to reopen it.'
        : 'Sets the whole order · or hold its card on the home screen'}</div>`;

  const p = tileColour(o);
  main.innerHTML = `
    <div class="dhero" style="--c:${s.c}; --oc:${p.dot}">
      <div class="dshop">${esc(o.shop || 'Order')}</div>
      <div class="statuspill"><span class="sdot"></span>${esc(statusLine)}</div>
      ${when.length ? `<div class="dwhen">${when.join(' ')}</div>` : ''}
      ${pickupLine}
      ${trackUrl ? `<a class="tracklink" href="${esc(trackUrl)}" target="_blank" rel="noopener"><svg class="hi"><use href="#icon-truck"/></svg>Track this parcel</a>` : ''}
      ${o.mailUrl ? `<a class="tracklink alt" href="${esc(o.mailUrl)}"><svg class="hi"><use href="#icon-mail"/></svg>Open the original mail</a>` : ''}
    </div>

    <div class="sect">Where it is<span class="gline"></span></div>
    ${phaseStrip}

    <div class="sect">In the box<span class="gline"></span></div>
    ${o.items.length > 1 ? '<div class="phhint" style="margin:0 4px 10px">Tap to tick off · hold to move one parcel along</div>' : ''}
    ${rows}

    <button class="addrow" id="startRet" style="border-color:rgba(184,63,121,.4); color:var(--ret)">
      <svg class="hi"><use href="#icon-return"/></svg>${anyReturn(o) ? 'Send something else back' : 'Send something back'}</button>

    <div class="sect">Follow-ups<span class="gline"></span></div>
    ${todos}
    ${suggHtml}
    <button class="addrow" id="addTodoInline"><svg class="hi"><use href="#icon-plus"/></svg>Add a follow-up</button>

    ${facts.length ? `<div class="sect">Details<span class="gline"></span></div>
      <div class="facts">${facts.map(f => `<div class="fact"><span class="k">${esc(f[0])}</span><span class="v">${esc(f[1])}</span></div>`).join('')}</div>` : ''}

    <button class="btn full" id="editBtn2" style="margin-bottom:14px">Edit this order</button>`;

  main.querySelectorAll('[data-phase]').forEach(b =>
    b.addEventListener('click', () => stepOrderTo(o.id, b.dataset.phase)));

  const RSTEP = ['todo', 'sent', 'done'];
  const nextRet = (r) => RSTEP[(RSTEP.indexOf(r.phase) + 1) % RSTEP.length];
  main.querySelectorAll('[data-item]').forEach(b => attachHold(b, {
    next: () => {
      const it = o.items.find(x => x.id === b.dataset.item);
      if(!it) return null;
      const r = retOf(it);
      /* something going back has its own journey; walk that one instead */
      if(r) return { dot:RT[nextRet(r)].dot, fallback:'var(--ret)' };
      const n = PH[PHASE_ORDER[(PHASE_ORDER.indexOf(itemPhase(it)) + 1) % PHASE_ORDER.length]];
      return { dot:n.dot, fallback:colourOf(o).dot };
    },
    hold: () => {
      const it = o.items.find(x => x.id === b.dataset.item);
      if(!it) return;
      const r = retOf(it);
      if(r) return stepReturnTo(o.id, it.id, nextRet(r));
      stepItemTo(o.id, it.id, PHASE_ORDER[(PHASE_ORDER.indexOf(itemPhase(it)) + 1) % PHASE_ORDER.length]);
    },
    tap: () => {
      const it = o.items.find(x => x.id === b.dataset.item);
      if(!it) return;
      /* ticking a returning item off would mean nothing, so open its return */
      if(retOf(it)) return openReturnSheet(o.id, it.id);
      it.got = !it.got;
      it.gotAt = it.got ? todayISO() : '';
      if(it.got) it.phase = '';
      save(); render();
    }
  }));
  const whole = main.querySelector('[data-whole]');
  if(whole) whole.addEventListener('click', () => { o.got = !o.got; save(); render(); });

  main.querySelectorAll('[data-todo]').forEach(b => b.addEventListener('click', () => {
    const t = o.todos.find(x => x.id === b.dataset.todo);
    if(!t) return;
    t.done = !t.done;
    t.doneAt = t.done ? todayISO() : '';
    save(); render();
  }));
  main.querySelectorAll('[data-todel]').forEach(b => b.addEventListener('click', () => {
    const t = o.todos.find(x => x.id === b.dataset.todel);
    if(!t) return;
    if(!confirm(`Remove the follow-up “${t.text}”?`)) return;
    o.todos = o.todos.filter(x => x.id !== t.id);
    save(); render();
  }));
  main.querySelectorAll('[data-sug]').forEach(b => b.addEventListener('click', () => {
    const x = sugg[+b.dataset.sug];
    if(!x) return;
    o.todos.push({ id:uid(), text:x.text, due:x.due, done:false, doneAt:'' });
    save(); render();
  }));
  $('addTodoInline').addEventListener('click', () => {
    const txt = prompt('What needs following up on this order?');
    if(!txt || !txt.trim()) return;
    o.todos.push({ id:uid(), text:txt.trim().slice(0, 200), due:'', done:false, doneAt:'' });
    save(); render();
  });
  $('startRet').addEventListener('click', () => {
    const spare = o.items.find(x => !retOf(x));
    openReturnSheet(o.id, spare ? spare.id : null);
  });
  $('editBtn2').addEventListener('click', () => openEditor(o, false, null));
}

function setPageBackground(){
  const root = document.documentElement;
  const o = view === 'detail' ? orderById(openId) : null;
  if(o){
    root.style.setProperty('--pgTint', tileColour(o).tint);
    root.classList.add('detail-bg');
  } else {
    root.classList.remove('detail-bg');
  }
}
/* ============ the timeline — what lands on which day ============ */
function inWindow(o, iso){
  if(hasItemDates(o)) return o.items.some(i => i.due === iso && !i.got);
  const a = o.due || o.dueTo, b = o.dueTo || o.due;
  return !!a && iso >= a && iso <= b;
}
/* when an order is placed by its items, say which item lands that day */
function dayLabel(o, iso){
  if(!hasItemDates(o)) return null;
  const its = o.items.filter(i => i.due === iso && !i.got);
  if(!its.length) return null;
  return its.length === 1 ? its[0].name.slice(0, 34) : its.length + ' items';
}
function tlPill(o, windowed, label){
  const p = tileColour(o);
  const ph = phaseOf(o);
  const n = o.items.length;
  const got = gotCount(o);
  const note = label ? label
             : windowed ? ('somewhen ' + dueShort(o))
             : n > 1 ? (got ? `${got}/${n} in` : `${n} items`)
             : (o.carrier || '');
  return `<button class="tlpill${windowed ? ' window' : ''}" data-id="${o.id}" style="--oc:${p.dot}; --oct:${p.tint}">
    ${ph === 'ordered' ? '' : `<svg class="hi tlic"><use href="#icon-${PH[ph].icon}"/></svg>`}
    <span class="tlps">${esc(o.shop || 'Order')}</span>
    ${note ? `<span class="tlpd">${esc(note)}</span>` : ''}
  </button>`;
}
function band(title, colour, orders){
  return `<div class="grouphd"><span class="gdot" style="background:${colour}"></span>${title}<span class="gline"></span></div>
          <div class="cards">${orders.map(orderCard).join('')}</div>`;
}
function renderTimeline(){
  const main = $('main');
  const live = state.orders.filter(o => !allIn(o));
  const anyTodo = state.orders.some(o => o.todos.some(t => !t.done && t.due));
  const anyRet = state.orders.some(o => o.items.some(i => { const r = retOf(i); return r && r.phase === 'todo' && r.by; }));
  if(!live.length && !anyTodo && !anyRet){
    main.innerHTML = `<div class="empty">
      <svg class="hi"><use href="#icon-calendar"/></svg>
      <div class="big">Nothing on the way</div>
      <p>When something is on its way, this is where you'll see which day it lands.</p></div>`;
    return;
  }
  const late = live.filter(o => statusOf(o) === 'late');
  const undated = live.filter(o => !effDue(o) && !lastDue(o));
  const dated = live.filter(o => (effDue(o) || lastDue(o)) && statusOf(o) !== 'late');

  let span = 0;
  dated.forEach(o => { const d = daysTo(lastDue(o)); if(d > span) span = d; });
  state.orders.forEach(o => o.todos.forEach(t => {
    if(!t.done && t.due){ const d = daysTo(t.due); if(d > span) span = d; }
  }));
  state.orders.forEach(o => o.items.forEach(i => {
    const r = retOf(i);
    if(r && r.phase === 'todo' && r.by){ const d = daysTo(r.by); if(d > span) span = d; }
  }));
  span = Math.min(45, Math.max(span, 6));            // always show at least the week ahead

  let html = '';
  if(late.length) html += band('Overdue', 'var(--late)', late);

  html += '<div class="tl">';
  for(let i = 0; i <= span; i++){
    const day = new Date(Date.now() + i * DAY);
    const iso = isoOf(day);
    const dow = day.getDay();
    const on = dated.filter(o => inWindow(o, iso));
    const dueTodos = [];
    state.orders.forEach(o => o.todos.forEach(t => {
      if(!t.done && t.due === iso) dueTodos.push({ o, t });
    }));
    const dueRets = [];
    state.orders.forEach(o => o.items.forEach(i => {
      const r = retOf(i);
      if(r && r.phase === 'todo' && r.by === iso) dueRets.push({ o, i });
    }));
    const cls = (i === 0 ? ' today' : '') + ((dow === 0 || dow === 6) ? ' weekend' : '');
    html += `<div class="tlrow${cls}">
      <div class="tlday">
        <div class="tldow">${i === 0 ? 'Today' : day.toLocaleDateString('en-GB', { weekday:'short' })}</div>
        <div class="tlnum">${day.getDate()}</div>
      </div>
      <div class="tlitems">${(on.length || dueTodos.length || dueRets.length)
        ? on.map(o => tlPill(o, !hasItemDates(o) && !!(o.dueTo && o.dueTo !== o.due), dayLabel(o, iso))).join('') +
          dueTodos.map(({o, t}) => `<button class="tlpill window todopill" data-id="${o.id}" style="--oc:${colourOf(o).dot}; --oct:${colourOf(o).tint}">
             <span class="tlps">${esc(t.text)}</span><span class="tlpd">${esc(o.shop || 'follow-up')}</span></button>`).join('') +
          dueRets.map(({o, i}) => `<button class="tlpill todopill" data-id="${o.id}" style="--oc:var(--ret); --oct:var(--ret-t)">
             <svg class="hi tlic"><use href="#icon-return"/></svg>
             <span class="tlps">${esc((i.name || 'Item').slice(0, 26))}</span><span class="tlpd">send back</span></button>`).join('')
        : '<div class="tlgap"></div>'}</div>
    </div>`;
  }
  html += '</div>';

  if(undated.length) html += band('No date yet', 'var(--wait)', undated);

  main.innerHTML = html;
  main.querySelectorAll('.tlpill:not(.todopill)').forEach(b => attachTileHold(b, b.dataset.id));
  main.querySelectorAll('.todopill').forEach(b =>
    b.addEventListener('click', () => { openId = b.dataset.id; view = 'detail'; render(); }));
}

function render(){
  renderChrome();
  setPageBackground();
  maybeShowBackupNudge();
  if(view === 'detail') renderDetail();
  else if(view === 'timeline') renderTimeline();
  else renderList();
  if(keepScroll == null) $('main').scrollTop = 0;
  else { $('main').scrollTop = keepScroll; keepScroll = null; }
  popTile();
}
/* stepping a card along must not throw the list back to the top under his finger */
let keepScroll = null;

/* ============ the editor — also the "here's what I found" review ============ */
let picInput = null;

function foundNoteHtml(f){
  if(!f) return '';
  const labels = [
    ['shop', f.phase === 'collect' && f.shop ? 'the sender' : 'the shop'],
    ['due', f.collectBy ? 'the last day to collect it' : 'the delivery date'], ['carrier','the delivery service'],
    ['trackUrl','a tracking link'], ['tracking','the tracking number'], ['pickup','a pickup place'], ['code','the pickup code'],
    ['orderNo','the order number'], ['total','the total'], ['ordered','the order date']
  ];
  const got = labels.filter(l => f[l[0]]).map(l => l[1]);
  const missed = labels.filter(l => !f[l[0]] && (l[0] !== 'code' || f.phase === 'collect')).map(l => l[1]);
  const parts = [];
  if(f.items) parts.push(`<b>${f.items} item${f.items === 1 ? '' : 's'}</b>${f.pics ? ` (${f.pics} with a picture)` : ' — no pictures came across'}`);
  if(got.length) parts.push(got.join(', '));
  let html = parts.length
    ? `I read the mail and found ${parts.join(', plus ')}.`
    : `I read the mail but couldn't make much of it.`;
  if(!f.items) html += ` I couldn't pick out the individual items — add them below, or just leave it as one order to tick off.`;
  if(f.mailUrl) html += ` It also picked up a link back to the mail.`;
  if(f.phase) html += ` It reads as a <b>${f.phase === 'collect' ? 'ready-to-collect' : 'dispatch'}</b> notice, so the order is marked <b>${esc(PH[f.phase].word)}</b>.`;
  if(f.collectBy) html += ` The date is the <b>last day to collect it</b>, so the countdown runs to that.`;
  if(f.code) html += ` The pickup code is in the note.`;
  if(missed.length) html += ` <span class="miss">Not found: ${missed.join(', ')}.</span>`;
  html += ` Check it over, fix anything wrong, then Save.`;
  return html;
}

function harvestRows(){
  if(!draft) return;
  const items = [];
  document.querySelectorAll('#itemRows .eitem').forEach(row => {
    const id = row.dataset.row;
    const old = draft.items.find(i => i.id === id) || { id, got:false, gotAt:'', img:'', phase:'', ret:null };
    const name = row.querySelector('.iname').value.trim();
    const qty = row.querySelector('.qty').value.trim();
    const due = row.querySelector('.idue').value;
    if(!name && !old.img) return;
    items.push({ id:old.id, name:name || 'Item', qty, img:old.img || '', due,
                 got:!!old.got, gotAt:old.gotAt || '', phase:old.phase || '', ret:old.ret || null });
  });
  draft.items = items;

  const todos = [];
  document.querySelectorAll('#todoRows .eitem').forEach(row => {
    const id = row.dataset.trow;
    const old = draft.todos.find(t => t.id === id) || { id, done:false, doneAt:'' };
    const text = row.querySelector('.ttext').value.trim();
    if(!text) return;
    todos.push({ id:old.id, text:text.slice(0, 200), due:row.querySelector('.tdue').value,
                 done:!!old.done, doneAt:old.doneAt || '' });
  });
  draft.todos = todos;
}

function renderItemRows(){
  $('itemRows').innerHTML = draft.items.map(i => `
    <div class="eitem" data-row="${i.id}">
      <div class="erow">
        <button class="epic" data-pic="${i.id}" aria-label="Picture">
          <svg class="hi"><use href="#icon-camera"/></svg>${i.img ? `<img src="${esc(i.img)}" alt="" onerror="this.remove()" />` : ''}
        </button>
        <input type="text" class="iname" value="${esc(i.name)}" placeholder="What is it?" />
        <input type="text" class="qty" value="${esc(i.qty || '')}" placeholder="×" inputmode="numeric" />
        <button class="ex" data-rm="${i.id}" aria-label="Remove"><svg class="hi" style="width:18px;height:18px"><use href="#icon-close"/></svg></button>
      </div>
      <div class="erowdate"><span>Arrives</span><input type="date" class="idue" value="${esc(i.due || '')}" /></div>
    </div>`).join('');
  $('itemRows').classList.toggle('withdates', $('fItemDates').checked);
  $('itemRows').querySelectorAll('[data-rm]').forEach(b => b.addEventListener('click', () => {
    harvestRows();
    draft.items = draft.items.filter(i => i.id !== b.dataset.rm);
    renderItemRows();
  }));
  $('itemRows').querySelectorAll('[data-pic]').forEach(b => b.addEventListener('click', () => {
    harvestRows();
    picInput.dataset.target = b.dataset.pic;
    picInput.click();
  }));
}
function renderTodoRows(){
  $('todoRows').innerHTML = draft.todos.map(t => `
    <div class="eitem" data-trow="${t.id}">
      <div class="erow">
        <input type="text" class="ttext" value="${esc(t.text)}" placeholder="Return it, register warranty…" />
        <button class="ex" data-trm="${t.id}" aria-label="Remove"><svg class="hi" style="width:18px;height:18px"><use href="#icon-close"/></svg></button>
      </div>
      <div class="erowdate" style="display:flex; padding-left:0"><span>By</span><input type="date" class="tdue" value="${esc(t.due || '')}" /></div>
    </div>`).join('');
  $('todoRows').querySelectorAll('[data-trm]').forEach(b => b.addEventListener('click', () => {
    harvestRows();
    draft.todos = draft.todos.filter(t => t.id !== b.dataset.trm);
    renderTodoRows();
  }));
}

function openEditor(order, isNew, found){
  draft = JSON.parse(JSON.stringify(order));
  draftIsNew = !!isNew;
  draftFound = found || null;

  $('editTitle').textContent = isNew ? (found ? 'Here’s what I found' : 'New order') : 'Edit order';
  const note = $('foundNote');
  if(found){ note.innerHTML = foundNoteHtml(found); note.hidden = false; }
  else note.hidden = true;

  $('fShop').value = draft.shop;
  renderColourRow();
  $('fDue').value = draft.due;
  $('fDueTo').value = draft.dueTo;
  $('fCarrier').value = draft.carrier;
  $('fPickup').value = draft.pickup || '';
  $('pickupList').innerHTML = [...new Set(state.orders.map(x => x.pickup).filter(Boolean))]
    .map(v => `<option value="${esc(v)}"></option>`).join('');
  $('fTracking').value = draft.tracking;
  $('fTrackUrl').value = draft.trackUrl;
  $('fMailUrl').value = draft.mailUrl || '';
  $('fItemDates').checked = hasItemDates(draft);
  $('fOrderNo').value = draft.orderNo;
  $('fOrdered').value = draft.ordered;
  $('fTotal').value = draft.total;
  $('fNote').value = draft.note;

  draftEstimated = !!draft.estimated;
  renderLeadSuggest();
  renderItemRows();
  renderTodoRows();

  $('delBtn').hidden = isNew;
  $('saveBtn').textContent = 'Save';
  $('saveBtn').disabled = false;
  $('ovEdit').classList.add('show');
  $('ovEdit').querySelector('.sheet').scrollTop = 0;
}
let draftEstimated = false;
function renderLeadSuggest(){
  const el = $('leadSuggest');
  const lead = draftFound && draftFound.lead;
  const est = lead ? estimateFromLead(lead, draftFound.leadFrom) : null;
  if(!est){ el.hidden = true; el.innerHTML = ''; return; }
  const span = est.to !== est.from
    ? `${prettyDate(est.from)} – ${prettyDate(est.to)}`
    : prettyDate(est.from);
  el.hidden = false;
  el.innerHTML =
    `<span>No date was given, but the mail promises <b>${esc(leadWords(lead))}</b> — ` +
    `counting only working days that lands on <b>${esc(span)}</b>.</span>` +
    `<button class="nbtn" id="useLead" type="button">Use it</button>`;
  $('useLead').addEventListener('click', (e) => {
    $('fDue').value = est.from;
    $('fDueTo').value = est.to === est.from ? '' : est.to;
    draftEstimated = true;
    flashBtn(e.currentTarget, 'Set ✓');
  });
}

function renderColourRow(){
  const cur = colourKey(draft);
  $('colourRow').innerHTML = PAL_KEYS.map(k =>
    `<button class="cdot${k === cur ? ' sel' : ''}" data-col="${k}" style="background:${PALETTE[k].dot}" aria-label="${k}"></button>`).join('');
  $('colourRow').querySelectorAll('[data-col]').forEach(b =>
    b.addEventListener('click', () => { draft.colour = b.dataset.col; renderColourRow(); }));
}
/* the shop's own colour follows the shop name until it is chosen by hand */
function refreshAutoColour(){
  if(draft && !draft.colour) renderColourRow();
}

function closeEditor(){ $('ovEdit').classList.remove('show'); draft = null; draftFound = null; }

/* ============ the return sheet ============ */
let retOrderId = null, retItemId = null, retDraft = null;

/* The shop's window is the thing people miss, and the app already knows when
   the item landed, so the deadline offers itself rather than being looked up. */
function suggestReturnBy(o, it){
  const from = (it && it.gotAt) || lastArrivalDate(o) || (it && it.due) || o.due || '';
  return from ? { by:addDays(from, 14), from } : null;
}
function openReturnSheet(orderId, itemId){
  const o = orderById(orderId);
  if(!o || !o.items.length) return;
  retOrderId = orderId;
  retItemId = itemId || (o.items.length === 1 ? o.items[0].id : (o.items.find(isReturning) || o.items[0]).id);
  const it = o.items.find(x => x.id === retItemId);
  const r = retOf(it);
  retDraft = r ? JSON.parse(JSON.stringify(r))
              : { phase:'todo', reason:'', by:'', no:'', url:'', amount:'', openedAt:todayISO(), sentAt:'', doneAt:'' };

  $('retTitle').textContent = r ? 'This return' : 'Send it back';
  $('retDrop').hidden = !r;
  $('retPickWrap').hidden = o.items.length < 2 || !!r;
  renderRetSheet();
  $('ovRet').classList.add('show');
  $('ovRet').querySelector('.sheet').scrollTop = 0;
}
function renderRetSheet(){
  const o = orderById(retOrderId);
  if(!o) return;
  const it = o.items.find(x => x.id === retItemId);

  $('retPick').innerHTML = o.items.map(i =>
    `<button class="pickitem${i.id === retItemId ? ' sel' : ''}" data-pick="${i.id}" type="button">
       <svg class="hi"><use href="#icon-${i.id === retItemId ? 'return' : 'box'}"/></svg>
       <span class="pn">${esc(i.name || 'Item')}</span></button>`).join('');
  $('retPick').querySelectorAll('[data-pick]').forEach(b => b.addEventListener('click', () => {
    harvestRet();
    retItemId = b.dataset.pick;
    const t = o.items.find(x => x.id === retItemId);
    if(!retDraft.amount && o.items.length === 1) retDraft.amount = o.total || '';
    if(!retDraft.by){ const g = suggestReturnBy(o, t); if(g) retDraft.by = g.by; }
    renderRetSheet();
  }));

  $('retReasons').innerHTML = RET_REASONS.map(x =>
    `<button class="rchip${retDraft.reason === x ? ' sel' : ''}" data-reason="${esc(x)}" type="button">${esc(x)}</button>`).join('');
  $('retReasons').querySelectorAll('[data-reason]').forEach(b => b.addEventListener('click', () => {
    harvestRet();
    retDraft.reason = (retDraft.reason === b.dataset.reason) ? '' : b.dataset.reason;
    renderRetSheet();
  }));

  const known = RET_REASONS.includes(retDraft.reason);
  $('fRetReason').value = known ? '' : (retDraft.reason || '');
  $('fRetBy').value = retDraft.by || '';
  $('fRetNo').value = retDraft.no || '';
  $('fRetUrl').value = retDraft.url || '';
  $('fRetAmount').value = retDraft.amount || '';

  const g = suggestReturnBy(o, it);
  const why = $('retByWhy');
  if(g && !retDraft.by){
    why.hidden = false;
    why.innerHTML = `Most shops give you 14 days. From <b>${esc(prettyDate(g.from))}</b> that is <b>${esc(prettyDate(g.by))}</b>. ` +
                    `<button class="nbtn" id="useRetBy" type="button">Use it</button>`;
    $('useRetBy').addEventListener('click', (e) => { $('fRetBy').value = g.by; retDraft.by = g.by; flashBtn(e.currentTarget, 'Set ✓'); });
  } else { why.hidden = true; why.innerHTML = ''; }

  $('retSteps').innerHTML = ['todo', 'sent', 'done'].map(k =>
    `<button class="phbtn${retDraft.phase === k ? ' on' : ''}" data-rstep="${k}" type="button" style="--pc:${RT[k].dot}">
       <svg class="hi"><use href="#icon-${k === 'done' ? 'check' : 'return'}"/></svg>${esc(RT[k].tab)}
     </button>`).join('');
  $('retSteps').querySelectorAll('[data-rstep]').forEach(b => b.addEventListener('click', () => {
    harvestRet(); retDraft.phase = b.dataset.rstep; renderRetSheet();
  }));
}
function harvestRet(){
  if(!retDraft) return;
  const typed = $('fRetReason').value.trim();
  if(typed) retDraft.reason = typed.slice(0, 90);
  else if(!RET_REASONS.includes(retDraft.reason)) retDraft.reason = '';
  retDraft.by = $('fRetBy').value;
  retDraft.no = $('fRetNo').value.trim();
  retDraft.url = $('fRetUrl').value.trim();
  retDraft.amount = $('fRetAmount').value.trim();
}
function closeReturnSheet(){
  $('ovRet').classList.remove('show');
  retOrderId = retItemId = retDraft = null;
}
function saveReturn(){
  harvestRet();
  const o = orderById(retOrderId);
  const it = o && o.items.find(x => x.id === retItemId);
  if(!it) return closeReturnSheet();
  const today = todayISO();
  const was = retOf(it);
  const r = retDraft;
  if(!r.openedAt) r.openedAt = today;
  if(r.phase === 'sent' && !r.sentAt) r.sentAt = today;
  if(r.phase === 'done' && !r.doneAt) r.doneAt = today;
  it.ret = normRet(r);
  save(); closeReturnSheet(); render();
  showToast(was ? 'Return updated' : 'Going back to ' + (o.shop || 'the shop'));
}
function dropReturn(){
  const o = orderById(retOrderId);
  const it = o && o.items.find(x => x.id === retItemId);
  if(!it) return closeReturnSheet();
  if(!confirm(`Stop returning “${it.name || 'this item'}”?\n\nEverything you filled in about the return is thrown away.`)) return;
  it.ret = null;
  save(); closeReturnSheet(); render();
  showToast('Not going back after all');
}
/* holding a returning row walks it along its own three steps */
function stepReturnTo(orderId, itemId, ph){
  const o = orderById(orderId);
  const it = o && o.items.find(x => x.id === itemId);
  const r = it && retOf(it);
  if(!r || r.phase === ph) return;
  const before = JSON.parse(JSON.stringify(r));
  const today = todayISO();
  r.phase = ph;
  if(ph === 'sent' && !r.sentAt) r.sentAt = today;
  if(ph === 'done' && !r.doneAt) r.doneAt = today;
  save();
  keepScroll = $('main').scrollTop;
  render();
  showToast((it.name || 'Item').slice(0, 22) + ' · ' + RT[ph].word, () => {
    const t = orderById(orderId);
    const ti = t && t.items.find(x => x.id === itemId);
    if(ti){ ti.ret = normRet(before); save(); keepScroll = $('main').scrollTop; render(); }
    hideToast();
  }, 'Undo', 6000);
}

/* When the dispatch mail follows the order mail, fold it into the order we have. */
const nameKey = (s) => String(s || '').toLowerCase().replace(/[^a-z0-9äöüß]+/g, '').slice(0, 40);
/* The reader keeps getting better, so the SAME item can come back under a
   tidier name than the one already saved ("…BLACK × 4" → "…BLACK"). Without
   this, re-reading a mail to pick up its pictures would duplicate every item
   instead of filling the pictures in. */
/* Same item, tidier name: the two keys must be identical apart from a trailing
   run of digits — the quantity the newer reader trims off. A plain "one starts
   with the other" rule was too loose (it would fuse "Kabel" into "Kabelbinder")
   and a minimum length was too tight (it missed "Gravur × 1" → "Gravur"). */
function sameItemName(a, b){
  if(a === b) return true;
  const long = a.length >= b.length ? a : b;
  const short = a.length >= b.length ? b : a;
  if(short.length < 4 || !long.startsWith(short)) return false;
  return /^\d{1,3}$/.test(long.slice(short.length));
}
function findTwin(map, list, key){
  if(!key) return null;
  if(map.has(key)) return map.get(key);
  for(const it of list){
    if(sameItemName(nameKey(it.name), key)) return it;
  }
  return null;
}
function mergeInto(target, src){
  ['shop','orderNo','ordered','total'].forEach(k => { if(!target[k] && src[k]) target[k] = src[k]; });
  /* the pickup code arrives on the LAST notice, when a note is often already there */
  if(src.note && !(target.note || '').includes(src.note)) target.note = target.note ? target.note + ' · ' + src.note : src.note;
  if(src.pickup) target.pickup = src.pickup;
  if(src.mailUrl) target.mailUrl = src.mailUrl;
  if(src.due){ target.due = src.due; target.dueTo = src.dueTo; }
  if(src.carrier) target.carrier = src.carrier;
  if(src.tracking) target.tracking = src.tracking;
  if(src.trackUrl) target.trackUrl = src.trackUrl;
  /* a later mail can only move an order forward — a confirmation re-read after
     the dispatch mail must not push it back to "Ordered" */
  if(src.phase && PHASE_ORDER.indexOf(src.phase) > PHASE_ORDER.indexOf(phaseOf(target))){
    target.phase = src.phase;
    target.phaseAt = todayISO();
    /* items drive the order once any of them carry a phase, so a mail that only
       set the order's would otherwise be invisible. Only ones that are BEHIND
       are moved up; anything already further on is left alone. */
    target.items.forEach(i => {
      if(!i.got && PHASE_ORDER.indexOf(itemPhase(i)) < PHASE_ORDER.indexOf(src.phase)) i.phase = src.phase;
    });
  }
  const have = new Map(target.items.map(i => [nameKey(i.name), i]));
  src.items.forEach(i => {
    const twin = findTwin(have, target.items, nameKey(i.name));
    if(twin){
      if(!twin.img && i.img) twin.img = i.img;
      if(!twin.qty && i.qty) twin.qty = i.qty;
      // the newer reader trimmed the quantity off the name — take the tidier one
      if(i.name && i.name.length < twin.name.length) twin.name = i.name;
    }
    else { target.items.push(i); have.set(nameKey(i.name), i); }
  });
  src.todos.forEach(t => target.todos.push(t));
}

async function saveDraft(){
  harvestRows();
  const o = draft;
  o.shop = $('fShop').value.trim() || 'Order';
  o.due = $('fDue').value;
  o.dueTo = $('fDueTo').value;
  if(o.due && o.dueTo && o.dueTo < o.due){ const t = o.due; o.due = o.dueTo; o.dueTo = t; }
  if(o.dueTo && o.dueTo === o.due) o.dueTo = '';
  if(!o.due && o.dueTo){ o.due = o.dueTo; o.dueTo = ''; }
  o.carrier = $('fCarrier').value.trim();
  o.pickup = $('fPickup').value.trim();
  o.tracking = $('fTracking').value.trim();
  o.trackUrl = $('fTrackUrl').value.trim();
  o.mailUrl = $('fMailUrl').value.trim();
  o.estimated = draftEstimated && !!o.due;
  if(o.phase && !o.phaseAt) o.phaseAt = todayISO();
  if(!$('fItemDates').checked) o.items.forEach(i => { i.due = ''; });
  o.orderNo = $('fOrderNo').value.trim();
  o.ordered = $('fOrdered').value;
  o.total = $('fTotal').value.trim();
  o.note = $('fNote').value.trim();
  if(!o.trackUrl) o.trackUrl = buildTrackUrl(o.carrier, o.tracking);

  const btn = $('saveBtn');
  if(o.items.some(i => i.img && !/^data:/i.test(i.img))){
    btn.disabled = true; btn.textContent = 'Saving pictures…';
    await cacheOrderImages(o);
    btn.disabled = false; btn.textContent = 'Save';
  }

  if(draftIsNew){
    const twin = o.orderNo ? state.orders.find(x => x.orderNo && x.orderNo === o.orderNo) : null;
    if(twin){
      const merge = confirm(`You already have order ${o.orderNo} from ${twin.shop || 'that shop'}.\n\nOK — update that order with what this mail says.\nCancel — keep this as a separate second order.`);
      if(merge){
        mergeInto(twin, o);
        save(); closeEditor();
        openId = twin.id; view = 'detail'; render();
        showToast('Folded into the order you already had');
        return;
      }
    }
    state.orders.unshift(o);
  } else {
    const idx = state.orders.findIndex(x => x.id === o.id);
    if(idx > -1) state.orders[idx] = o; else state.orders.unshift(o);
  }
  save(); closeEditor();
  openId = o.id; view = 'detail'; render();
}

/* ============ the paste sheet ============ */
function openPaste(){
  const box = $('pasteBox');
  box.innerHTML = '';
  $('ovPaste').classList.add('show');
  setTimeout(() => { try{ box.focus(); }catch(e){} }, 150);
}
function readPastedMail(){
  const box = $('pasteBox');
  const text = box.innerText || box.textContent || '';
  if(text.trim().length < 20){
    alert('There’s nothing in the box yet.\n\nIn Mail: Select All → Copy. Then tap inside the dashed box here and choose Paste.');
    return;
  }
  const res = readMail(box, text);
  $('ovPaste').classList.remove('show');
  box.innerHTML = '';
  openEditor(res.order, true, res.found);
}

/* the Shortcut route: index.html?add=<the mail as text> */
function handleIncoming(){
  let add = '';
  try{ add = new URLSearchParams(location.search).get('add') || ''; }catch(e){}
  if(!add && location.hash.indexOf('add=') === 1){
    try{ add = decodeURIComponent(location.hash.slice(5)); }catch(e){}
  }
  if(!add || add.trim().length < 20) return false;
  try{ history.replaceState(null, '', location.pathname); }catch(e){}
  const res = readMail(null, add);
  openEditor(res.order, true, res.found);
  return true;
}

/* ============ backups (export / copy / restore) ============ */
function buildBackup(){
  return { app:'AMS PackTrack', format:'amspt-backup', version:1,
           exportedAt:new Date().toISOString(), data:state };
}
function stampBackup(){ try{ localStorage.setItem(META_KEY, String(Date.now())); }catch(e){} renderBackupMeta(); maybeShowBackupNudge(); }
function renderBackupMeta(){
  const el = $('backupMeta'); if(!el) return;
  const t = parseInt(localStorage.getItem(META_KEY) || '0', 10);
  el.textContent = t ? 'Last backup: ' + new Date(t).toLocaleDateString('en-GB', {day:'numeric', month:'long', year:'numeric'}) : 'No backup made yet.';
}
function flashBtn(btn, msg){
  const orig = btn.dataset.label || btn.textContent;
  btn.dataset.label = orig;
  btn.textContent = msg; btn.classList.add('ok');
  clearTimeout(btn._t);
  btn._t = setTimeout(() => { btn.textContent = orig; btn.classList.remove('ok'); }, 1600);
}

/* ============ the app's own safety net ============
   THE HARD-WON RULE (AMS Instructions, Aug 2026 — real data loss):
   a blind "save whatever is in memory" overwrites a good snapshot with an
   EMPTY one whenever it runs before the data is loaded. So: refuse to write
   a snapshot thinner than the newest one we hold, and READ EVERY WRITE BACK
   before calling it a snapshot. */
function readSnapshots(){
  try{
    const raw = localStorage.getItem(SNAP_KEY);
    if(!raw) return [];
    const arr = JSON.parse(raw);
    return Array.isArray(arr) ? arr.filter(s => s && s.at && s.data && Array.isArray(s.data.orders)) : [];
  }catch(e){ return []; }
}
function writeSnapshots(list){
  try{ localStorage.setItem(SNAP_KEY, JSON.stringify(list)); return true; }catch(e){ return false; }
}
function takeSnapshot(reason, force){
  const orders = (state && Array.isArray(state.orders)) ? state.orders : null;
  if(!orders || !orders.length) return { ok:false, why:'there was nothing to save' };

  const snaps = readSnapshots();
  const newest = snaps[0];
  if(!force && newest && orders.length < newest.data.orders.length){
    return { ok:false, why:`this device has ${orders.length} order${orders.length===1?'':'s'} but the last snapshot has ${newest.data.orders.length} — not overwriting it` };
  }
  if(!force && newest && new Date(newest.at).toDateString() === new Date().toDateString()){
    return { ok:false, why:'already saved today' };
  }
  const snap = { at:new Date().toISOString(), reason:reason || 'daily', count:orders.length,
                 data:JSON.parse(JSON.stringify(state)) };
  const next = [snap, ...snaps].slice(0, SNAP_MAX);
  if(!writeSnapshots(next)) return { ok:false, why:'this device refused the write (storage may be full)' };

  const check = readSnapshots()[0];       // prove it: read it back and re-count
  if(!check || check.at !== snap.at || check.data.orders.length !== orders.length){
    return { ok:false, why:'the snapshot did not read back correctly' };
  }
  return { ok:true, count:orders.length };
}
function snapLabel(s){
  const d = new Date(s.at);
  return d.toLocaleDateString('en-GB', {day:'numeric', month:'short', year:'numeric'}) + ', ' +
         d.toLocaleTimeString('en-GB', {hour:'2-digit', minute:'2-digit'});
}
function restoreSnapshot(at){
  const snap = readSnapshots().find(s => s.at === at);
  if(!snap) return alert('That snapshot is no longer there.');
  const orders = snap.data.orders.filter(o => o && o.id);
  if(!orders.length) return alert('That snapshot has no orders in it. Nothing was changed.');
  if(!confirm(`Restore the snapshot from ${snapLabel(snap)}?\n\nIt replaces the ${state.orders.length} order${state.orders.length===1?'':'s'} on this device with the ${orders.length} it holds.`)) return;

  takeSnapshot('before restore', true);            // so a restore is undoable
  state = normalise({ version:1, orders });
  save();
  state = load();                                   // re-read: report what's really there
  view = lastListView; openId = null; render();
  renderSnapshotList();
  alert(`Snapshot restored ✅\n${state.orders.length} order${state.orders.length===1?'':'s'} on this device now.`);
}
function renderSnapshotList(){
  const el = $('snapList'); if(!el) return;
  const snaps = readSnapshots();
  if(!snaps.length){
    el.innerHTML = `<p class="dim" style="font-size:13px; margin-top:10px">No automatic snapshots yet — the app takes one each day you open it.</p>`;
    return;
  }
  el.innerHTML = snaps.map(s =>
    `<div class="snaprow">
       <span class="snapwhen">${snapLabel(s)}<span class="dim"> · ${s.count} order${s.count===1?'':'s'}${s.reason && s.reason !== 'daily' ? ' · ' + esc(s.reason) : ''}</span></span>
       <button class="nbtn" data-at="${esc(s.at)}">Restore</button>
     </div>`).join('');
  el.querySelectorAll('button[data-at]').forEach(b =>
    b.addEventListener('click', () => restoreSnapshot(b.dataset.at)));
}
function runBackupSelfTest(btn){
  const r = takeSnapshot('checked by you', true);
  renderSnapshotList();
  if(!r.ok){
    flashBtn(btn, 'Problem');
    alert(`The safety net is NOT working ⚠️\n\n${r.why}.\n\nPlease use "Export my data" to save a file instead, and tell Claude what this said.`);
    return;
  }
  const back = readSnapshots()[0];
  flashBtn(btn, 'Proven ✓');
  alert(`The safety net works ✅\n\nJust now the app saved a snapshot, read it back out of storage and counted what came back: ${back.data.orders.length} order${back.data.orders.length===1?'':'s'}, all present.\n\nIt keeps the last ${SNAP_MAX} daily snapshots on this device. They live in the app, so an exported file is still the way to survive a lost phone.`);
}

/* ============ the backup nudge ============ */
function maybeShowBackupNudge(){
  const el = $('backupNudge'); if(!el) return;
  const snoozed = parseInt(localStorage.getItem(NUDGE_KEY) || '0', 10);
  const last = parseInt(localStorage.getItem(META_KEY) || '0', 10);
  const old = !last || (Date.now() - last) > 60 * DAY;
  const show = view !== 'detail' && state.orders.length >= 3 && old && (Date.now() - snoozed) > 7 * DAY;
  el.hidden = !show;
}

/* ============ toast + self-update (same pattern as AMS Tracking) ============ */
let toastTimer = null;
function showToast(msg, actionFn, actionLabel, duration){
  const t = $('toast');
  $('toastMsg').textContent = msg;
  const btn = $('toastAct');
  btn.hidden = !actionFn;
  btn.textContent = actionLabel || '';
  btn.onclick = actionFn || null;
  t.hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { t.hidden = true; }, duration || 5000);
}
function hideToast(){ clearTimeout(toastTimer); $('toast').hidden = true; }
let lastUpdateCheck = 0;
async function checkForUpdate(manual){
  const nowMs = Date.now();
  if(!manual && nowMs - lastUpdateCheck < 5 * 60000) return;
  lastUpdateCheck = nowMs;
  try{
    const res = await fetch('version.json?vercheck=' + nowMs, { cache:'no-store' });
    if(!res.ok) return;
    const data = await res.json();
    if(data.version && data.version !== VERSIONLOG[0].v){
      showToast(`Version ${data.version} is ready`, applyUpdate, 'Update', 12000);
    } else if(manual){
      showToast(`You're on the latest version (v${VERSIONLOG[0].v})`);
    }
  }catch(e){
    if(manual) showToast('Update check failed — are you online?');
  }
}
function applyUpdate(){
  const reload = () => location.reload();
  if(navigator.serviceWorker && navigator.serviceWorker.getRegistration){
    navigator.serviceWorker.getRegistration().then(r => r && r.update()).then(reload, reload);
  } else reload();
}

/* ============ settings ============ */
function openSettings(){ $('ovSettings').classList.add('show'); $('ovSettings').querySelector('.sheet').scrollTop = 0; }

/* ============ wiring ============ */
// ===== PackTrack 1.16 reader: end =====

// The bridge: Order Journey hands over the mail as HTML (or only text) and gets back the order and what was found.
window.OJReader = {
  read(html, text){
    let box = null;
    if(html){
      box = document.createElement('div');
      box.style.cssText = 'position:absolute;left:-20000px;top:0;width:700px';
      box.innerHTML = html;
      box.querySelectorAll('script,style,link,meta,iframe,object,embed').forEach(n => n.remove());
      document.body.appendChild(box);
    }
    try{
      const raw = text || (box ? (box.innerText || box.textContent || '') : '');
      const res = readMail(box, raw);
      let lead = null;
      if(res.found && res.found.lead){
        const e = estimateFromLead(res.found.lead, res.found.leadFrom);
        lead = { from:e.from, to:e.to, words:leadWords(res.found.lead) };
      }
      return JSON.stringify({ order:res.order, found:res.found, note:foundNoteHtml(res.found), lead, textLength: raw.length });
    } finally {
      if(box) box.remove();
    }
  }
};
})();
