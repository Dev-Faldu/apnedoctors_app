# Deep layer 14: the Partners app

Under the plan's "Partners app", 36 screens. Its own app for everyone who isn't a doctor: pharmacies, labs, imaging
centres, home care, ambulances, blood banks, equipment rentals and opticians. **Built so far:** the partner application
and review for pharmacies, labs and hospitals (PR0–PR8, in the patient app). Their homes are all new.

**How it's built:**
- Flutter, sharing the design system and the engine with the other apps, on a phone or a counter tablet.
- One backend.
- **Every partner is an organisation with a team.** Row-level security checks the organisation and the person's role on
  every read, so **each role sees only its own part** (PT3).

---

## Joining

### PT1. What do you run?
**You see:** pharmacy, lab, imaging centre, home care, ambulance, blood bank, equipment rentals, optician; **a
hospital** goes to ApneDoctors OS onboarding (deep layer 15).

### PT2. Let's verify you
**You see:** the licences each kind needs, **looked up where a public register exists** and **read** from the documents.
**A person approves** (Trust console). The documents by kind:

| Kind | Licences |
|---|---|
| Pharmacy | the retail drug licence (state drugs controller; looked up through the national online licensing system where the state uses it), the registered pharmacist's registration, GST |
| Lab | NABL accreditation (looked up in NABL's directory) or the state's clinical establishment registration |
| Imaging | the PCPNDT registration for ultrasound, and AERB's licence for X-ray and CT (its eLORA system) |
| Blood bank | the blood centre licence; listed on e-RaktKosh |
| Ambulance | the vehicle's registration and the state's ambulance norms; staff training |
| Home care | the clinical establishment registration where required; each nurse's nursing council registration |
| Optician | the shop's registration; an optometrist's registration where they test eyes |

**Rule:** a lookup that disagrees with the document goes to a person, never auto-approved.

### PT3. Your team
**You see:** invite people by phone, each with **a role**:
- owner
- pharmacist
- counter
- delivery
- collector
- technician
- pathologist
- nurse
- driver

**Each role sees only its own part.** A delivery rider sees the address and the code, never the prescription. A
collector sees the tests to collect, never the results.

---

## Pharmacy

### Q1. Welcome
Today at a glance: orders due, stock alerts, licence reminders.

### Q2. Licences
Each licence with its expiry. **Reminders 90, 30 and 7 days before.** A licence that lapses pauses new orders until
renewed.

### Q3. Orders
**Sorted by the time promised to the patient.** Each order shows:
- the prescription (signed, with a verify QR)
- the items
- substitutions allowed or not
- pickup or delivery

### Q4. An order with a swap
The pharmacist proposes a swap, **checked against the drug database** (same salt, same strength, same form). **The
patient decides** (M4). A swap against the doctor's "no substitution" can't be sent.

### Q5. Pack and hand over
- **Batch and expiry are scanned** from the pack (the Schedule H2 QR or the GS1 barcode).
- **Schedule H1** medicines **fill the H1 register automatically** (the patient's and prescriber's names, the drug, the
  quantity), kept for 3 years.
- **The patient's code is checked at handover** (PICKUP); delivery needs the code at the door.

### Q6. Stock
**A demand forecast for each medicine**, from the shop's own sales, its open prescriptions and the season, as "likely to
run out in about 4 days". Reorder drafts go to PAI4.

### EXPIRY. Expiry radar (NEW)
Stock close to expiry, **flagged early** (90 and 30 days), sold first-expiry-first-out, with "return to distributor"
drafted before the return window closes.

### Q7. Payouts
What's paid and pending, per order, with fees (deep layer 13's Money, for partners).

---

## Lab

### L1. Today
Home collections, walk-ins, samples in process, reports to sign, critical values open.

### L2. Home collection, live
Every collector on a map, each visit's status (on the way, at the door, collected), late ones first.

### COLROUTE. Collector routes (NEW)
**Each day's route planned to be as short as possible** within each patient's time window. A route solver (Google's
open-source OR-Tools, for routing with time windows) proposes, and the lab manager adjusts.

### L3. Receive tubes
**Barcode scan** of each tube (labels printed at collection), **a sample quality check**:
- enough volume, the right tube, haemolysed or not (entered by the technician, or from the analyser's own indices)
- time since collection

A rejected sample asks for a free re-collection (JOURNEY-01).

### L4. Results from the machines
**Pulled in straight from the lab machines.** A small bridge program on the lab's own computer speaks the machines'
standard protocols (ASTM and HL7) and sends results to us over an encrypted connection. No typing, no copying.

### QFLAG. Machine quality flags (NEW)
**Results that jump sharply from the patient's last values are held for a person to check**: delta checks, with
thresholds set by the lab director. The lab's daily quality-control runs are checked against the standard multi-rule
checks (Westgard rules), and a failing run holds that machine's results.

### L5. A critical value
A value on the lab's own critical list **reaches the doctor first**: a call, a push and the Pro inbox's red-flag top.

### CHAIN. Critical value chain (NEW)
**Who was alerted and who acknowledged**, with times. **If nobody acknowledges in 15 minutes, it goes to the next
person**: the ordering doctor → the doctor on duty → the lab director → a call to the patient. Every step is logged for
NABL's records.

### L6. The signed report
Signed by the pathologist, **delivered everywhere at once**:
- the doctor
- the patient (under the release rule)
- the record (ABDM)
- the hospital's system

---

## Imaging

### I1. Every machine, every slot
Ultrasound, X-ray, CT and MRI, each with its slots, preparation and the radiologist on duty.

### I2. PCPNDT Form F
**Filled in ahead** from the booking (for an ultrasound in pregnancy), **signed by the doctor**, and filed the way the
state requires (online in many states). **The baby's sex is never recorded anywhere** (the law).

### I3. Images and report delivered
Images to the centre's image archive (DICOM) with a viewer link for the patient and doctor; the report as a document and
structured; delivered like L6.

---

## Other partners

### HC1. Home care: shifts
**Staff are matched to visits by distance and skills** (and the patient's preference, such as a woman nurse). An
assignment solver proposes, and the coordinator confirms.

### HC2. Home care: the visit note
**Spoken, then written up**: the nurse speaks, and the engine writes it in the visit note's fields (vitals as numbers
she said, care given, notes). She checks and signs. Her words only.

### A1. Ambulance: a request from SOS
A patient's SOS can **also** request a partner ambulance, **never instead of 112 or 108**. The request carries the
location and, with the patient's yes, the medical ID. The nearest available crew accepts.

### A2. Ambulance: on the way
**The route shown** to the patient and their people, and **the hospital alerted** (ApneDoctors OS's ER board) with the arrival
time and a short summary.

### BB1. Blood bank: stock and cross-match
Stock by group and component, with expiries (synced to e-RaktKosh), and **cross-match requests** from hospitals (S20).
The cross-match itself is done and recorded by the blood centre's staff.

### E1. Equipment rentals
Oxygen concentrators, wheelchairs, hospital beds:
- what's free
- deposits and returns
- each item's cleaning record before it goes out again

### O1. Optician: an order from a glasses prescription
The optometrist's or eye doctor's prescription (S42) arrives with the patient's yes; frames and lenses chosen, ready
date, pickup code.

---

## Shared

### B1. Switch between your businesses
One person can run several (a pharmacy and a lab). Each is separate, with its own team and data.

### B2. Go to ApneDoctors OS
For a partner that is part of a hospital: opens the hospital's ApneDoctors OS with the same sign-in.

### PAI4. Forecast and reorder
**Drafts only; a person approves.** Reorders are drafted from the forecast and expiry radar, sent to the distributor
only after the owner's yes.

### PPAY. Payouts, every partner type (NEW)
One view: payouts per order, fees, GST and TDS, bank, and statements (as in deep layer 13's Money).

### PSET. Settings (NEW)
Hours, delivery area, prices, team, licences, linked accounts.

### PNOTE. Notifications (NEW)
New orders, critical values (always, never quiet), licence expiries, stock alerts.

---

## Built (2026-12-24)

- **The server, `20261224130000_partners`** (deployed; 350 database tests, PN-01–PN-10; two live checks): every
  approved partner becomes an organisation (made by the approval itself) with its owner as the first member; the team
  by phone (a one-time 8-character code bound to the number invited, 7 days, at most 20 waiting); one role each, from
  the kind's own list; licences seeded from the application, with their dates; a required one lapsed pauses new orders.
  The application takes all eight kinds and the hospital.
- **The app** (`lib/screens/partners/`, `lib/features/partners/partners.dart`): PT1, PT2 (then P3c, P3d and P4, shared
  with Pro, which now read the kind applying), PT3 with the invite and the code moment, joining with a code, Q1 (the
  pharmacy's Today), L1 (the lab's), PTODAY (every other kind's), Q2 and B1, live in the real app (`livePartners` in
  `live_host.dart`); a sample pharmacy and lab in memory in the atlas. Checked: every screen at both sizes, 100% and
  200%, day and night; smooth; the monkey (3 × 40); PN-11–PN-17 (`test/features/partners_test.dart`); journeys
  J-119–J-123; live on test number 3 (signed out nothing opens; a new account is in no business; a made-up code joins
  nothing), the test account deleted.
- **Pharmacy orders, `20261224140000_pharmacy_orders` and `20261224150000_order_total_at_the_door`** (deployed; 387
  database tests, PO-01–PO-14; two live checks): a patient sends their doctor's signed prescription to the one pharmacy
  they pick (by name, never by who pays), pickup or delivery, once per prescription; its pharmacist or owner checks it
  (the medicines as signed, never the patient's words, card, advice or note) and prices each line per pack, never above
  the MRP; another brand only of the same salt, strength and form as typed, never against the doctor's No substitute
  (a new switch on the pad's P18), and only the patient decides; packed with batch and expiry as printed (an expired
  pack refused), Schedule H1 marked; a one-time six-character code for the patient; handed over at the counter (counter
  or above) or the door (the rider it was sent with), five wrong tries lock it until the patient makes a new code; an
  H1 line fills the register (kept 3 years, stays with the pharmacy). A rider sees only the orders out with them: the
  address, how many items and the amount to collect, never a medicine. **Found and fixed while building Q5:** the first
  total added the prices without the packs (two packs at ₹85.50 came to ₹85.50); the total is price × packs now, and
  the rider's list carries it (PO-13, PO-14). Nobody had ordered yet.
- **The screens** (`lib/screens/partners/partners2_pharmacy.dart`, `lib/screens/patient/p2_medicines_order.dart`,
  `lib/features/partners/orders.dart`): Q3, Q4 (with the swap and can't-fill sheets), Q5, Q5-register; Q1's orders row
  and its float stack read the real orders; the patient's V15 (from V13's "Get them from a pharmacy"), M4 and PICKUP.
  Checked: both sizes, 100% and 200%, day and night; smooth; the monkey (3 × 40); OR-01–OR-08
  (`test/features/orders_test.dart`); journeys J-124–J-127 (a patient's whole order, the pharmacist's day, the rider at
  the door, both phone sizes); live on test number 3 (signed out nothing opens; a new account finds no pharmacy, has no
  orders, can't send before agreeing to care, reads no shop), the test account deleted (0 left, 0 orders).
- **Stock, expiry, reorders and money** (`20261224160000_pharmacy_stock`, deployed; 396 database tests; PS-01–PS-09;
  every live check passes, two new: the public reads no shop's stock or money). A batch is kept **as printed** (name,
  batch, expiry month, packs, MRP, distributor, Schedule H1) by the owner or pharmacist; an expired one is refused; the
  counter records a sale and nothing else; a rider has no part in stock. Every change is a move with its reason
  (received, sold, handed over in an order, returned, damaged, counted again). **An order handed over takes its packs
  off the same batch by itself.** **The guess is only from the shop's own sales** of the last 28 days, once a medicine
  has been in stock a week and 3 packs have gone, after the packs already promised to orders: "Likely to run out in
  about 4 days", always said as a guess; no season and no other shop's data. The owner's own reorder line works without
  a guess. **The expiry radar** counts to the last day a pack can go out (an order won't take a pack in its expiry
  month): past it, within 30 days, within 90; first to expire is sold first, and Q5's packing names that batch (filled
  in only with a tap). **Reorder and return lists are drafts** grouped by distributor, two weeks of the shop's own sales
  filled in and changed by the owner; **only the owner approves**, then the owner's own phone sends it (WhatsApp, a
  text, anything the share sheet offers): ApneDoctors sends nothing to a distributor. **Money (Q7, owner only)** is what
  patients paid for orders handed over, by India's week, from Monday; no fee, payout, GST or TDS line until payments in
  the app switch on.
- **The screens** (`lib/screens/partners/partners3_stock.dart`, `lib/features/partners/stock.dart`): Q6 (running low
  first, then everything; one medicine Q6-med with its batches, sell first, can't go out, Sold at the counter and More),
  EXPIRY, PAI4 (pharmacies; other kinds say forecasts switch on soon), Q7; Q1's float stack shows the first medicine
  running low. Checked: both sizes, 100% and 200%, day and night; smooth; the monkey (3 × 40); SF-01–SF-07
  (`test/features/stock_test.dart`); journeys J-128–J-131 (a reorder approved and sent from the owner's phone, a sale, a
  delivery and a return, an order handed over coming off the shelf, money, both phone sizes); live on test number 3
  (signed out nothing opens; a new account reads and changes no shop's stock, lists or money), the test account deleted
  (0 left, 0 stock, 0 lists).
- **The lab, end to end** (`20261224170000_lab_orders`, deployed; LB-01–LB-12; two live checks: the public reads no
  lab result or critical value). The screens (`lib/screens/partners/partners4_lab.dart`,
  `partners5_lab_results.dart`): L1 the lab's day; L2 samples by where each order stands (a collector sees only their
  visits: the address, the code, the tubes); L1-order checked in the lab's own words, matched by hand, can't do with a
  reason, Decline with a reason; L2-visit given to a collector, I'm on my way, collected with each label as printed;
  COLROUTE by collector and window; L3 tubes checked on arrival, a rejected one re-collected free; L4 results from the
  machines (barcode and the machine's code) or typed as printed; QFLAG delta holds and Westgard's rules, released only
  by a person; L5 a critical value and CHAIN who was told (the doctor, then every 15 minutes the pathologist, the owner
  and a call to the patient, Seen stops it); L6, L6-one and L6-sign the pathologist signs; L1-tests the catalogue. The
  doctor's INBOX leads with critical values (no draft) and reports waiting for her note (`pro10_lab_inbox.dart`).
  Checked: both sizes, 100% and 200%, day and night; smooth; the monkey; LF-01–LF-14; journeys J-132–J-136; live on test
  number 3, the account deleted (0 left, 0 lab orders).
- **Imaging, end to end** (`20261224180000_imaging`, deployed; IM-01–IM-10; two live checks: the public reads no scan
  and no Form F). The centre's own rooms (ultrasound, X-ray, CT, MRI; days and hours) and studies in its own words
  (other names, minutes, price, its own preparation); a doctor's word matches only those words. The patient books the
  scan their doctor wrote at the one centre they pick (by how many it does, then price, never by who pays), in a free
  slot of a room of its kind, two never taking one time; an ultrasound asks once whether it's during a pregnancy, and
  then for her declaration that she doesn't want to know the baby's sex (PCPNDT), and Form F is filled in ahead from
  the booking. The screens (`lib/screens/partners/partners6_imaging.dart`): PTODAY for a scan centre (who's here, a scan
  to report or sign, Form F to file); I1 every machine, every slot (the day room by room, seven days, the radiologist
  reporting); I-booking one scan (they're here, scan done, didn't come once its time has come; the report written and
  signed only by the radiologist, a verified doctor in the team; the counter and the room never read findings); I2
  Form F (completed after the scan, signed before the report, filed with the state's reference; **no field for the
  baby's sex anywhere**, and words that would tell it refused on the phone and on the server); I3 reports and I3-one
  the signed report with the images in the centre's own viewer (ApneDoctors keeps the link, never the images); I-setup
  rooms and studies. The patient's side (`patient/p3_scan_live.dart`): V13's Book a scan → SCAN → SCAN-mine, the report
  under the release rule (with the doctor's note, or 24 hours after signing) exactly as written. The doctor's INBOX
  gains scan reports and INBOX-scan for her note. Checked: both sizes, 100% and 200%, day and night; smooth; the monkey;
  IMF-01–IMF-07; journeys J-137–J-141; live on test number 3, the account deleted (0 left, 0 bookings, 0 Form F).
- **Home care, end to end** (`20261224190000_home_care`, deployed; HC-01–HC-10; two live checks: the public reads no
  visit note and finds no agency). The agency keeps its own services in its own words (other names, minutes, price) and
  each nurse's services and nursing council registration as printed. The patient asks the one agency they pick (by
  name, never by who pays) for one of its services, on a day and a two-hour window, at the address and PIN code they
  type, a woman nurse if they want one, in their own words; what their doctor wrote goes only if they turn it on. The
  rules propose one nurse (her service, a woman when asked, free in that window, nearest from where she starts, then the
  fewest visits that day, then by name) and **a person places the visit**; nothing is placed by itself. The patient
  sees the nurse's first name and a six-letter code to show at the door; the nurse types it (five tries, then the
  patient makes a new one). Her note: vitals as the numbers she took, the care she gave, her notes; she signs it with
  her registration (no registration on file: she can write, not sign), then it can't change and the patient sees it
  exactly as written. The counter never reads a note or the doctor's lines; a nurse sees only her own visits. The
  screens (`lib/screens/partners/partners7_homecare.dart`): PTODAY for an agency (visits to place, a note to write);
  HC1 the day by window, seven days, each nurse's count; HC-visit one visit (Give it to …, anyone else who could go,
  Decline with a reason; the nurse's I'm on my way, I'm here, didn't happen once the window has begun); HC2 notes and
  HC2-one the note; HC-setup services and nurses (the owner). The patient's side (`patient/p3_homecare_live.dart`):
  V13's Care at home and Care's row → HCARE → HCARE-mine (asked, confirmed with the code, on the way, there, done with the
  note; declined with the agency's reason; cancel before she leaves). **Said honestly:** HC2's spoken note waits for the
  private AI (typed for now); the plan has no patient screen for asking, so HCARE is ours, built from HC1's rules.
  Checked: both sizes, 100% and 200%, day and night; smooth; the monkey; HCF-01–HCF-08; journeys J-142–J-146; live on
  test number 3, the account deleted (0 left, 0 visits, 0 notes).
- **Ambulances, end to end** (`20261224200000_ambulance`, deployed; AM-01–AM-10; two live checks: the public reads no
  request and can't ask for one). **Never instead of 112 or 108**, which stay first and one tap away on every patient
  state. From SOS's sheet, "Also ask an ambulance near you" opens AMB: any ambulance or advanced life support, how to
  find you in your words, the medical ID only if turned on; the phone's exact spot is read only when they ask. No
  consent step first (a medical emergency, DPDP Act s.7(d)). The service keeps its own vehicles as registered (basic,
  advanced life support, patient transport); a crew goes on duty with one, the phone's place sent every 30 seconds
  while A1 is open. A request is offered to free vehicles on duty within 30 km (advanced only to an advanced one),
  showing **only how far and what's needed**; the first to take it gives **their own estimate in minutes** and only then
  sees the name, number, exact spot, words and medical ID. Then with them, on the way to a hospital they name, handed
  over, or not taken anywhere (asked first). Nobody takes it in 10 minutes: it ends and says call 112 or 108; nobody on
  duty near: nothing is made. The patient sees the service, the vehicle, the crew's first name, their estimate and how
  far as the crow flies with when it was read, and cancels before arrival. The screens
  (`lib/screens/partners/partners8_ambulance.dart`): PTODAY for a service (a job on the way, a request waiting); A1
  requests near you, on duty, the vehicles; A2 jobs; A2-one one job (call them, directions, the medical ID as sent,
  each step); A-setup vehicles (the owner). The patient's side (`patient/p3_ambulance_live.dart`): AMB → AMB-mine.
  **Said honestly:** distance is as the crow flies (no map service yet), push to the crew waits for Firebase, paying is
  with the crew. **The ER told ahead, live since 2026-12-25** (`20261225150000_ambulance_er_ahead`, AE-01–AE-10): going
  to a hospital on ApneDoctors OS, the crew picks it by name and writes a note in their words, how old and their own
  minutes; its ER sees them coming (OS15; the note and medical ID only for its clinical people), says it's ready and
  puts them on its board, which closes the job. Checked: both sizes, 100% and 200%, day and night;
  smooth; the monkey; AMF-01–AMF-10; journeys J-147–J-151; live on test number 3, the account deleted (0 left, 0
  requests).
- **Blood banks, end to end** (`20261224210000_blood_bank`, deployed; BB-01–BB-10; two live checks: the public reads no
  bag and lists no centre). A centre keeps **its own bags as printed** (bag number, group, component, volume, the dates
  on the label, read as printed and never guessed), counted on BB1 as a shelf by group for one component at a time,
  free and in date, with how many run out within 7 days; a bag that has run out is never added and never counted (it
  is listed apart to be taken off with its reason). A **verified doctor** asks one centre for a patient she has seen or
  has in the room today (XM-new, from P5's Doctors and partners): the group as she knows it or not known, the
  component, 1–4 units, the day (today to two weeks), urgent or not, her own words, and that **their written consent to
  transfusion is taken** (refused until ticked); the name and age come from her visit, nothing else goes. The centre's
  staff record each step: the counter marks the sample in, the owner or a technician cross-match (their name kept),
  **pick the bags themselves** (only free bags of what was asked, in date; fewer than asked is short, in their words),
  issue, or decline in their words (bags back on the shelf). **ApneDoctors never decides which blood suits whom.** The
  doctor follows it on XM1 and XM-one and cancels before it's issued. A request not issued goes with the patient's
  account; an issued one stays with the centre (its record). The screens (`lib/screens/partners/partners9_bloodbank.dart`):
  PTODAY for a centre (urgent requests first, bags run out), BB1-req requests, BB1-one one request, BB1 the shelf;
  the doctor's (`pro/pro11_blood.dart`): XM1, XM-new, XM-one. **Said honestly:** e-RaktKosh sync waits (no public
  API we can use; a person updates it), hospitals ask through ApneDoctors OS later (doctors now), push to the centre waits for
  Firebase. Checked: both sizes, 100% and 200%, day and night; smooth; the monkey; BBF-01–BBF-09; journeys
  J-152–J-155; live on test number 3, the account deleted (0 left, 0 requests, 0 bags).
- **Equipment rentals, end to end** (`20261224220000_equipment`, deployed; EQ-01–EQ-10; two live checks: the public
  reads no rental and lists no shop). A shop keeps **its own items as it names them** (an oxygen concentrator, a
  wheelchair, a bed …, the serial as printed, rent a day, deposit). **An item goes out only after a cleaning is recorded
  since it last came back:** a new item starts as to clean, a returned one goes back to it, and only a cleaning recorded
  by the owner or the counter (who, when, what was done in their words) makes it free; the patient sees that record.
  A patient asks **the one shop they pick** (by name, never by who pays; Care's Equipment at home → EQUIP) for a kind
  of item it rents, from a day (today to two weeks), for 1–90 days, at the address and PIN code they type, in their own
  words, once per kind; care consent first, a teen's parent's okay. The owner or counter confirm with a **free item of
  that kind** (it's held for them) or decline in their words; anyone in the team **hands it over with the deposit as
  taken** and **takes it back with its condition in their words and the deposit given back** (never more than taken).
  A rider sees only what's confirmed or out (where to take it and collect it). The patient follows it on EQUIP-mine and
  cancels before it reaches them (a held item is free again). A rental not out goes with the patient's account; one
  out stays with the shop until the item comes back, then goes too. The screens
  (`lib/screens/partners/partners10_equipment.dart`): PTODAY for a shop (rentals waiting first, items to clean), E1-req
  rentals, E1-one one rental, E1 the items and their cleaning; the patient's (`patient/p3_equipment_live.dart`): EQUIP,
  EQUIP-mine. **We never say which equipment a person needs: their doctor does.** **Said honestly:** paying in the app
  waits (the rent and deposit at the door), a delivery map waits for a map service. Checked: both sizes, 100% and 200%,
  day and night; smooth; the monkey; EQF-01–EQF-09; journeys J-156–J-160; live on test number 3, the account deleted
  (0 left, 0 rentals, 0 items).
- **Not yet:** paying in the app (Razorpay) and so payouts, fees and statements (PPAY), a scannable QR, the rider's live
  map, push to the pharmacy, a drug database's check of a swap, NPPA's ceiling prices, reading a strip or an invoice by
  camera into stock, a distributor's own app, the season in the guess, the collector's live map, push for a critical
  value, the state's online Form F filing (a person files it and types the reference), a radiology archive of our own
  (the centre's PACS keeps the images), the nurse's spoken note and a live map of who's on the way, a map and road times for ambulances, e-RaktKosh sync for blood banks, every other kind's own work, the
  register lookups (a person checks each licence).

## Where this part stands

All 36 screens are **new**, except the application and review (built for pharmacies, labs and hospitals).

**Needs:**
- partners
- Razorpay Route
- push
- a drug database
- the lab bridge program (we write it)
- an imaging archive (PACS) choice
- state-by-state checks of the licence registers
