# Deep layer 6: tests and records

Under the plan's "Tests and records", 27 screens. Your records are built (wave G part 1, `lib/features/records/`): one
thread, add a paper with values as printed, a paper as printed, vaccines as set, readings, your health ID. The rule
already decided and kept: **we copy, never interpret.**

---

## M6. Book tests from the prescription

**You see:** the tests your doctor wrote, then **labs ranked by price, home collection and time**:
- each lab's NABL accreditation shown
- which of the tests it does
- the earliest slot

**Intelligence:**
- **Tests on our own prescriptions** are structured already.
- **A photo of another prescription** goes through Read.
- **Test names are matched to the lab's catalogue** through standard codes (LOINC, the international code for lab tests)
  and a synonym list ("sugar fasting" = "fasting plasma glucose"). An unsure match is shown for you to check.

**Edge cases:**
- M6-01: a test no nearby lab does. Says so, and shows the nearest lab that does.
- M6-02: a test needing fasting. The lab's own instruction, with the time to stop eating worked out from the slot.

**Needs:** lab partners.

---

## M7. The collector on her way

**You see:** her name, photo and verified ID, **live location and arrival time**, and her call button (calls are masked:
neither side sees the other's number).

**Technology:** the Partners app shares the collector's location only during the visit; number masking through the
telephony provider.

---

## DOOR. At the door

**You see:** **her code and yours must match.** You show your code, she shows hers, and both apps confirm. Only then is
the sample taken. A mismatch: "**Don't let them in**; call the lab", with the lab's number.

---

## JOURNEY. Your sample's journey

**You see:** **Collected → At the lab → Testing → Signed off**, each with its time, from the lab's own system (the
Partners app: receive tubes, results, sign-off).

**Edge cases:**
- JOURNEY-01: the sample was rejected (haemolysed, not enough). Said plainly with a free re-collection slot.

---

## REPORT. The report arrives

**The release rule (founder's plan):**
1. **Values in range show at once.**
2. **Values out of range show with the doctor's note, or after 24 hours.**
3. **Critical values always reach the doctor first** (the lab's critical list, through the critical value chain, L5).

**Depth:**
- **Which doctor:** the one who ordered the test.
- **A test you booked yourself** (no ordering doctor) shows all values at once with the lab's own marks and "**A doctor
  can tell you what this means**", with booking. Holding results with no doctor to release them helps nobody.
- **Critical and nobody acknowledged:** if the chain reaches its end with no doctor acknowledging, the lab calls the
  patient directly, as NABL-accredited labs do.
- **Always:** the lab's own range and mark per value, and no words of ours about meaning.

---

## R16. Report in, waiting for the doctor

**You see:** "**Your report is in.** Dr Mehta is looking at it." **How long until it's released** (a countdown to the
24 hours). Values in range are already visible.

---

## R17. Report with the doctor's note

**You see:** the doctor's note at the top in her words, then every value as printed with the lab's range. "Ask Dr
Mehta" opens a message (MSG).

---

## R1. Your records

**Now:** built. One thread of visits, papers and vaccines by month, chips, search, tiles.

**Change:** **everything filed automatically**:
- our prescriptions
- lab reports from partners
- records brought in through ABHA
- snaps (T14)
- forwarded emails and WhatsApp PDFs (SEND)

Each item carries **where it came from**.

---

## R2. One visit

**Now:** built in part (visits in the thread).

**Change:** the visit as a thread (THREAD in deep layer 4).

---

## R3. Search your records

**Now:** built (seasons, month names, kinds).

**Change:** life events ("before my sister's wedding"), asked once and remembered with a yes (T4).

---

## ASKREC. Ask your records (NEW)

**You see:** ask a question ("When was my last sugar test?"). The answer is **the value, the lab's range, the date and
the report itself**, with no interpretation.

**Intelligence:**
- The question is turned into a **search of your own records** through fixed tools: find tests by name, date or
  lab, latest value.
- The answer is assembled from what came back.
- The model never answers from its own knowledge. "**Is it good?**" → "Your doctor can tell you what it means", with
  Ask Dr Mehta.

**Needs:** the private AI endpoint.

---

## R12. One test over the years (NEW)

**You see:** one test's values over time as dots, **each with its own lab's range** as a band behind it (ranges differ
between labs). **No verdict, no trend words**, no colours that judge.

**Depth:**
- **The same test from different labs** is joined by its standard code (LOINC).
- **Units:** values are drawn together only in the same unit. Where a value was printed in another unit, an exact
  conversion is shown and marked "converted from mmol/L". Without an exact factor, it's drawn on its own.

---

## R4. A paper report, read back

**Now:** built by hand (values typed as printed, the lab's range and mark).

**Change:** **Read** fills it; unsure values are highlighted (T15).

---

## SEND. Send reports in (NEW)

**You see:** **your own forwarding address** (a private email address made for you) and **our WhatsApp number**.
Forward lab emails or WhatsApp PDFs; they're read and filed.

**Safety:**
- **Email:** only from addresses you added. Anything else waits with "**Is this yours?**".
- **WhatsApp:** only from your own registered number.
- A forwarded file for someone else goes to "**Who is this for?**".
- Instructions inside a document are never followed.

**Technology:** inbound email to an edge function (an inbound mail service), WhatsApp Business webhooks, then Read.

**Needs:** a domain for the addresses, an inbound mail service, a WhatsApp Business account.

---

## R5. Vaccines

**Now:** built. Vaccines only as the doctor or vaccination centre set them; due with Book, done, add; reminders a week
before and on the day.

**Change (the plan):**
- **Due dates from the national schedule** (the Universal Immunisation Programme for children and pregnancy),
  **marked "to confirm with your doctor"**, beside those the doctor set.
- The schedule's dates are worked out from the birth date.
- What the doctor set always wins.

**Needs:** a paediatrician to check the schedule as we show it.

---

## R6. Who can see what

**You see:** "**City Hospital asks to see your reports from 2025, for 30 days.**" Pick what they see (each kind on its
own) and **for how long**. Yes or No. Your list of everyone who can see something, with **Stop** on each.

**Technology:** ABDM consent requests from hospitals connected to ABDM; our own grants for hospitals on ApneDoctors OS. Both are
shown the same way.

---

## R7. Share for 30 minutes

**You see:** **a QR code that expires on its own** after 30 minutes (or 15, or 60), for what you picked. Whoever
scans it sees a web page with your name and a watermark. Every view is in Who looked.

**Technology:** a signed, expiring link checked on the server at every view.

---

## OPINION. Second-opinion pack (NEW)

**You see:** your records in **one clean summary** for a new doctor:
- visits
- tests with their values as printed
- medicines from the doctor's words
- allergies

**Shared for a set time** (a link, a QR or a PDF).

**Rule:** the summary lists and orders; it never interprets. Each line points to its record.

---

## R8/R13. Who looked

**Now:** built for fam ("who looked") and partner documents.

**Change:**
- **Kept forever**, for every look at your records, by anyone.
- **Unusual access is flagged to you:** a hospital looking for the first time at 2 am, many records in a minute, or a
  look after the grant ended (refused, and you're told).

---

## R9–R10. Your health ID

**Now:** built (from your card).

**Change:** your **ABHA card** (number, address, QR) when linked, beside your medical ID.

---

## R11. Your data

**Now:** built in part. Download it all (a JSON of everything); delete with 30 days' grace.

**Change: your DPDP rights in one place:**
- **see** (download)
- **correct** (a request for anything wrong, answered in a set time)
- **erase** (built)
- **name someone to act for you** if you can't (nomination, DPDP s.14)
- the grievance officer

---

## R14. Letters from your doctor

**You see:** referral letters, fitness certificates and discharge summaries your doctor signed (Pro: letters and
certificates), each as the signed document.

---

## R15. Your devices

**You see:** the apps and devices connected (G15), what each one sends, and Disconnect.

---

## M9. Your readings

**Now:** built. Blood pressure, sugar with when, pulse; tap ±1, long press ±10; the chart as dots.

**Change:**
- **From devices too** (G15).
- **Trends shown against the device's or lab's range only.**
- **No verdicts.**

---

## X9. Empty records

**You see:** three ways to fill them: **ABHA** (bring in), **Snap** (a paper), **Forward** (your address).

---

## Built: tests from a lab (2026-12-24)

- **The server, `20261224170000_lab_orders`** (deployed; LB-01–LB-12): the lab's own catalogue in its own words; a
  doctor's test matched only by the lab's own name or its other names, the rest by a person (no code guessing); labs
  listed by how many of the tests each does, then price, never by who pays; the same one-time code at the door on both
  phones; tubes as printed; results from the lab's machines or typed as printed; delta holds and Westgard's rules hold
  for a person; the critical chain; the release rule.
- **The screens** (`lib/screens/patient/p3_lab_live.dart` on `LabService`, `features/partners/lab.dart`): M6 and M6-slot
  (one lab, at home or at the lab, India's windows, the time to stop eating from the lab's own hours, what goes), M7,
  DOOR and DOOR-no, JOURNEY and JOURNEY-redo, REPORT, R16 and R17, every value as printed with the lab's range and
  mark; V13's tests get Book these tests. Checked by LF-01–LF-14, journeys J-132–J-136 and live on test number 3.
- **Not yet:** the collector's live location and masked calls (M7), NABL shown from the register (a person checks), a
  photo of another doctor's prescription (Read), self-booked tests, paying in the app.

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| M6 Book tests | built (live) | by the lab's own words; NABL from the register |
| M7 Collector | built (live) | live location, masked calls |
| DOOR At the door | built (live) | |
| JOURNEY Sample journey | built (live) | the lab's own LIS where it has one |
| REPORT Release rule | built (live) | self-booked tests |
| R16 Waiting | built (live) | |
| R17 Doctor's note | built (live) | |
| R1 Your records | built | filed automatically from everywhere |
| R2 One visit | partly | the thread |
| R3 Search | built | life events |
| ASKREC Ask your records | new | tools over your own records |
| R12 Over the years | new | per-lab ranges, exact units |
| R4 Read back | built by hand | Read |
| SEND Send reports in | new | address, WhatsApp, safety |
| R5 Vaccines | built | the national schedule, to confirm |
| R6 Who can see what | new | ABDM and our grants |
| R7 Share for 30 minutes | new | expiring link |
| OPINION Second opinion | new | a summary that never interprets |
| R8/R13 Who looked | partly | everyone, forever, unusual flagged |
| R9–R10 Health ID | built | ABHA |
| R11 Your data | partly | correct and nominate |
| R14 Letters | new | |
| R15 Devices | new | |
| M9 Readings | built | from devices |
| X9 Empty | new | three ways |
