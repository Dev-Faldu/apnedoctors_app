# Deep layer 13: Pro pad, studio, money, assistant, account

Under the plan's Pro "Prescription pad", "Studio", "Money", "Assistant" and "Account", 37 screens. The pad is mostly
built (`lib/features/pad/`). **Every medicine and dose comes from the doctor**: the app writes down, phrases, checks and
sends.

---

# Prescription pad

**In Porcelain on the live pad (2026-12-24):** P12–P25 are `lib/screens/pro/pro5_pad.dart`, read and saved through the
live `PadService` in the real app (`LivePad` in `live.dart`) and through `MemoryPadService` (the server's own rules and
refusal words, `pad_memory.dart`) in the atlas. The day's Write prescription, the room and the brief open them; the
older-look pad screens stay only behind `PADHOME`. P13 finds by name or today's token among today's list and those
signed for before (no phone search: the server has no patient lookup by number). P14 (ABDM consent requests) and P16a
(a private transcriber) are drawn and say they switch on soon. Journeys J-94–J-98; live, an account that isn't a
verified doctor is refused on every pad function (`test/live/pad_live_test.dart`).

## P12. The pad

**Now:** built:
- medicine cards in the patient's words
- Add a medicine, Repeat last, Use a template
- tests, advice and come back sooner from her own often-written words
- see again in, a note
- the pad's home (who's in your room, templates, signed today)

## P13. Find a patient (NEW)

**You see:** search her own patients by name, phone or today's token. Only patients who have seen her, or are in her
room today, are found. There's no search of strangers.

## P14. Scan their QR (NEW)

**You see:** scan the patient's QR, either from their app (a one-time code that expires in 10 minutes) or their ABHA
QR. It opens the patient for this consult, with **the patient's sharing ask** on their phone (V5).

## P15. Patient summary

**Now:** built (the brief).

## P16a. Dictate (NEW)

**You see:** speak a line ("Paracetamol 500, one tablet three times a day after food for three days"). It becomes **a
structured line**: name, amount, unit, schedule, food, days. It's shown **unchecked** until she checks it.

**Rule:** it writes only what she said. A missing field stays empty and highlighted, never guessed.

**Technology:** speech recognition (private endpoint), then the engine's Read on the text, matched to the drug
database's names.

## P16b. The prescription, line by line

**Now:** built (the medicine cards and the paper).

## P17. Add a medicine

**Now:** built. Her own earlier names ("you often write"); no formulary.

**Change:**
- **Generic first**, from the drug database: generic names lead, brands follow only if she picks one.
- The government's essential list and Jan Aushadhi availability are shown as facts.
- NMC asks doctors to write generic names; its 2023 rule requiring it was put on hold, so generic comes first and the
  brand stays her choice.

**Needs:** a drug database.

## P18. Dosage, in the patient's words

**Now:** built ("how Meera will read it", live).

## P19. Allergy alert

**Now:** built (the allergy word matched in the medicine's name; Choose another / Keep it, I've checked; kept medicines
noted on the prescription).

**Change:** **from the drug database, not the AI**:
- the drug's class and known cross-sensitivities (a penicillin allergy against amoxicillin)
- shown with the database named
- **the doctor decides**

## P20. Advice, tests and review

**Now:** built.

**Change:**
- Tests come from the lab catalogue (LOINC-coded).
- The next-morning question (V21) is set here.
- **Doses in steps** for changing doses (MD7).

## P21. Check it once

**Now:** built (the paper on ink).

## P22. Signed and sealed

**Now:** built (the seal stamps; visual only).

**Change:** **a digital signature** (SIGN, deep layer 11): Aadhaar eSign or her signing certificate. The paper shows the
signature's details and a QR anyone can scan to verify it.

**Video consults:** the telemedicine guidelines' medicine lists are enforced here. Medicines never allowed by video are
refused, with the reason.

## P23. Sent to all three

**Now:** built for the patient (the plan arrives; the arc places it).

**Change:**
- **the patient's arc** (built)
- **the pharmacy** the patient chooses, or her linked pharmacy with the patient's yes
- **the record**: through ABDM to the patient's health locker when linked, and the hospital's system on ApneDoctors OS

**It's the same signed document** to all three.

## P24. Templates

**Now:** built (her templates).

**Change:** **suggested from what she prescribes most**: a group of lines she has written together five or more times is
offered as a template. She names it; every line stays unchecked when used, as now.

## P25. History

**Now:** built (every prescription, opened or not).

---

# Studio

**Now:** not built. Studio is where verified doctors make Discover's content (deep layer 10).

**In Porcelain (2026-12-24):** `lib/screens/pro/pro8_studio.dart`, drawn with sample questions and captions. The checks
are code and tested (`features/pro/studio.dart`, ST-01–ST-06): a patient's details, promotion, a dose for a person and
a promise of a cure, each marked with its words; one flagged line for P8c; personal live questions hidden; questions
grouped by the asker's own topic (by meaning waits for the private AI). In the real app P6 says questions switch on
with Ask a doctor anonymously (H7) and Discover, P7 is a practice answer that goes nowhere, and shorts and live wait for
video hosting. Journeys J-109–J-110.

## P6. Questions waiting

**You see:** anonymous questions from patients (H7, Discover), **grouped by topic** (by meaning), with counts, oldest
first in each group.

## P7. Answering

**You see:** write the answer. **It's checked as she writes:**
- no patient-identifying details
- no brand promotion or self-promotion (NMC's ethics rules)
- no dose for a specific person ("see your doctor for your dose")

**A crisis question** is flagged at the top with the crisis screen sent to the asker at once; it doesn't wait for her.

## P8a. Recording a short

**You see:** the camera with **the script on screen** (a teleprompter she controls), retakes, and simple trims.

**Built (2026-12-28):** one page that changes step by step (`screens/pro/pro14_shorts.dart`): a topic from the fixed list,
a title and the script a line at a time; the front camera with the script on a band near the lens (the current line in
ink, the next muted; tap a line, Next line; at large text only the current line), Record, a counter to 1:30 that stops
itself there, Stop, Retake or Use this take; under 5 seconds asks again; a camera or microphone not allowed says how to
allow it. The Camera pattern stays the same by day and night. Trims wait.

## P8b. Checked before it goes out

**You see:** the captions (from speech recognition, which she corrects) and the check's result.

**Built (2026-12-28):** the script as the captions, each line corrected by a tap; Studio's rules (`oneLineToLook`) mark
exactly one line at a time with why; Send waits until it's changed or kept with her reason. Sent: "Sent to the team"
for her first five or a kept line, "It's out" otherwise. P8-mine lists her shorts with where each stands (with the
team, out on Discover, reported, taken down with the team's reason) and Delete, asked first. TS5 in the trust console
is the team's review (`screens/trust/trust3_shorts.dart`): watch it, Put it out, Keep it up or Take it down with a reason
she reads; reports show why, never who.

## P8c. One line to look at

**You see:** if the check finds something, **exactly one line** highlighted ("This sounds like a promise of cure"). **She
decides**: change it, or keep it with a reason (logged; the trust team reviews kept lines).

## P9a. Go live

**You see:** the title, topic, when, and who it's for (age-right).

## P9b. The count-in

**You see:** 3, 2, 1, with the camera and microphone checked.

## P9c. Live

**You see:** **audience questions grouped as they come in**, with counts. She picks one from a group, and it's marked
answered. Personal medical questions are hidden, with "Book a visit" sent to the asker.

**Needs (Studio):** video hosting and live streaming (deep layer 10).

---

# Money

**Now:** not built (patients pay at the desk). Payments go through Razorpay (deep layer 3).

**In Porcelain (2026-12-24):** `lib/screens/pro/pro6_account.dart`. P11a–P11d are drawn in the atlas with sample
numbers, marked "Sample numbers"; in the real app P11a says payments in the app switch on soon and patients pay at
the desk, and shows no number (nothing passes through ApneDoctors yet). PROPLAN shows the founder's prices and what
Pro holds; starting the trial charges nothing, keeps the doctor on Free and says paying switches on soon. P10a reads
`my_practice_weeks` (migration `20261224090000_pro_insights`, deployed; PI-01–PI-04): booked, seen, didn't come,
cancelled by the patient or by the doctor, follow-ups and the middle wait from checking in to the room, by IST week,
only for a verified doctor's own visits, counts only, cache-first. P10b says counts by route switch on soon (no route
is recorded yet) and that ranking is never for sale. L13 shows the practice's desk code, shared by the doctor; the
booking link and printable QR wait for ApneDoctors' own link address. Journeys J-99–J-103.

## P11a. Earnings

**You see:** what's paid, what's on the way, and the next payout date.

**Technology:** Razorpay Route pays into her linked account. The platform fee is **0% on Pro, 5% otherwise**
(proposed, to confirm).

## P11b. This month

**You see:** consults, fees, refunds and the platform fee, by day.

## P11c. A payout, line by line

**You see:** each consult, its fee, our fee, **GST on our fee**, **TDS** deducted under section 194-O (as the law
requires of platforms, at the current rate), and the net. Her accountant confirms.

## P11d. Bank and tax

**You see:** her bank account (verified by a small test deposit), PAN, GSTIN if she has one, and **TDS certificates**
(Form 16A) to download each quarter.

## PROPLAN. Pro plan

**You see:** Pro: ₹499 a month or ₹4,990 a year (proposed).
- 0% platform fee
- next-day payouts
- her own booking link and desk QR
- her own video calendar
- follow-up messages
- unlimited templates
- full insights
- the assistant

## P10a. Insights: your practice

**You see:** patients seen, no-shows, waits, follow-ups by week. **Counts only**, no export of patient details.

## P10b. Insights: how patients find you

**You see:** counts by route: search, her booking link, the desk QR, Discover, referrals. **Ranking is never for
sale**, and this says so.

## L13. Booking link and desk QR

**You see:** **her own booking link** and a **printable desk QR** that opens her page (G18 for her clinic).

---

# Assistant

**On the phone (2026-12-24):** `lib/screens/pro/pro7_assistant.dart`. PAI1 answers about the doctor's own day and
weeks by fixed rules on the phone (`features/pro/assistant.dart`; no model sees a patient), and pauses or takes new
bookings again only with her yes; crisis words get 14416 and 112 first; anything else waits for ApneDoctors' private
AI. PAILOG reads `my_pro_log` (`20261224100000_pro_assistant_log`: fixed codes only, never her words, append-only).
PAI2 and PAI3 are drawn and switch on with patients' messages and the doctor's automations. CDS1 (deep 20 section 4)
shows its rules, which are code and tested (`features/pro/cds.dart`, CDS-02–CDS-04), and answers nothing yet.
Journeys J-104–J-108.

## PAI1. Your assistant

**You see:** the doctor's assistant through the glass orb in Pro:
- Ask (her own data: "How many follow-ups this week?")
- Do (move a clinic day, message today's patients that she's late, with her yes)
- Automations

The same engine and safety layer as the patient's.

## PAI2. Drafted replies

**You see:** drafts for patient messages in her voice (INBOX). **Never for red flags.** Nothing is sent without her.

## PAI3. Automations that ask first

**You see:** her automations ("When a patient says worse, add them to tomorrow's first slot and ask me"). Each one
**asks first** before acting on a patient.

## PAILOG. Assistant activity log (NEW)

**You see:** everything her assistant did, append-only, with Undo where possible (the engine's log).

---

# Account

**In Porcelain (2026-12-24):** PROSET opens from P5's initials, live: the name from `my_doctor` or the application,
the council and registration from the application (read only), what patients see from `my_practice` (fee, clinic,
languages, visit length, free follow-up, about), and rows to insights, the desk code, hours, money, the plan, what
reaches you and the tools; letterhead and signature, and a linked pharmacy, say they switch on soon. PRONOTE is drawn
(red flags always on); the real app's PRONOTE says soon until push (Firebase).

## PROSET. Pro profile and settings (NEW)

**You see:**
- her public profile (what patients see in F5): photo, languages, about, fees, follow-up window
- her council details (read only)
- the tools switched on (S3)
- her letterhead and signature
- her linked pharmacy (if any)

## PRONOTE. Pro notifications (NEW)

**You see:** what reaches her and when:
- red flags (always)
- the morning brief (her time)
- messages
- reports waiting
- payouts

Quiet hours never hold back a red flag.

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| P12 Pad | built | |
| P13 Find a patient | new | her own patients only |
| P14 Scan QR | new | one-time code, ABHA QR |
| P15 Summary | built | |
| P16a Dictate | new | unchecked lines |
| P16b Line by line | built | |
| P17 Add a medicine | built | generic first from the drug database |
| P18 Dosage | built | |
| P19 Allergy | built (word match) | the drug database's classes |
| P20 Advice, tests | built | LOINC tests, steps, next-morning question |
| P21 Check once | built | |
| P22 Signed | built (visual) | eSign, a verify QR, video lists |
| P23 Sent to all three | built (patient) | pharmacy and record |
| P24 Templates | built | suggested |
| P25 History | built | |
| Studio (8) | new | needs hosting and streaming |
| Money (8) | new | Razorpay Route, TDS, GST |
| Assistant (4) | partly (engine) | Pro side |
| Account (2) | partly | settings, notifications |
