# Deep layer 11: Pro app, getting in and the day

Under the plan's Pro "Getting in" and "The day", 24 screens.

**Built so far for doctors:**
- **Partner sign-up (PR0–PR5):** the kinds, details checked as typed, three documents, where it stands, needs changes,
  not approved, approved.
- **Review by a person (PR6–PR8).**
- **The verified doctor's home** with Here for patients.
- **Practice and hours (PR9).**
- **Today (P5):** the mala, the next patient, call in → start → seen, didn't come, pause, the desk code.
- **The brief and the pad** (deep layer 13).

**One app, two sides.** A doctor uses the same app as a patient and switches into Pro (P1). Partners (pharmacies, labs
and others) have their own app (deep layer 14).

---

## P1. The switch into Pro

**Now:** For doctors on Welcome; the patient app is always one tap away ("Use ApneDoctors as a patient").

**Change:** **a switch in You** for a doctor who is also a patient. Pro has its own palette (indigo, built) and its own
bar. Patient data and Pro data never mix: her own records are never in her Pro patient list.

**Built (Porcelain, atlas P1 and P1-back; `lib/screens/pro/pro1_getting_in.dart`):** a full moment of 2.6 s. The a
breathes in its white disc while the patient bar slides away; a thin indigo ring draws once around the disc; Pro's bar
rises in its place (Today, Patients, the Assistant orb, Inbox, Studio). Then "You're in Pro", "Your patients, your day,
your pad.", the promise in one card ("Two sides, kept apart: your own health never shows in Pro. Your patients never
show in your own app."), Open today (P5) and "Use ApneDoctors as a patient". Back is the same moment in reverse: the
ring is taken away and the patient bar rises ("You're back, Anjali"). With reduced motion it lands at once. Pro's
primary capsules are ink, as the ProToday board draws them.

**Edge cases:**
- P1-01: the switch lands in Pro with Pro's bar only; the patient bar's tabs are gone, and the promise is said.
- P1-02: nothing can be tapped until the switch has landed (a tap mid-moment opens nothing).
- P1-03: back to her own health is one tap, the same moment in reverse, with the patient bar.

**Real app:** waits for the switch row in You (a doctor's account with a verified registration); until then the older
Pro welcome opens from Welcome.

---

## P2. Who are you?

**Now:** built (four kinds: doctor, pharmacy, lab, hospital).

**Change:** **anyone who isn't a doctor is sent to the Partners app**: a pharmacy, a lab, home care, an ambulance, a
blood bank, an optician, a hospital's staff. Dentists, AYUSH doctors, physiotherapists, psychologists and optometrists
are clinicians in Pro (they have specialty tools in deep layer 12), each with their own council.

**Built (Porcelain, atlas P2, P2-doctor, P2-ayush, P2-ayurveda):** "Who are you?", step 1 of 4. Six big white
capsules (Doctor, Dentist, AYUSH doctor, Physiotherapist, Psychologist, Optometrist); the chosen one turns indigo and
grows to say which council's registration comes next ("Next, your registration with NMC or your state medical
council."), so it is always in view. An AYUSH doctor picks the system right under its capsule (Ayurveda, Unani, Siddha
and Sowa-Rigpa: NCISM; Homoeopathy: NCH). Next waits for a clinician and, for AYUSH, a system. "Run a pharmacy, lab or
other service?" opens the Partners app (PT1).

**Edge cases:**
- P2-01: Next waits for a clinician; the chosen one, and only it, says which council is next.
- P2-02: an AYUSH doctor says which system first; each system names its own commission; choosing another clinician
  puts the system away.
- P2-03: anyone who runs a pharmacy, lab or other service goes to the Partners app.

---

## P3. Your registration

**Now:** the council and registration number typed and checked against the council's own format; a person checks the
register by hand.

**Change:** **looked up in the register by number and name**. The council varies by profession:

| Profession | Council |
|---|---|
| Doctor | NMC or the state medical council |
| Dentist | Dental Council of India |
| Ayurveda | NCISM |
| Homoeopathy | NCH |
| Clinical psychologist | RCI |
| Physiotherapist or optometrist | NCAHP, or the state council where it exists |

**How:**
- **ABDM's Healthcare Professionals Registry (HPR)** is the route with an API. It checks against councils, after we
  register with ABDM.
- **NMC's public register** has a search page but no public API, so until HPR is live a person checks it (built).
- No scraping.

**Edge cases:**
- P3-01: registered in two states. Both are kept; either verifies.
- P3-02: a registration that is suspended or lapsed. Refused, with the reason.
- P3-03: a number already verified for another account (built: `registration_taken`).

**Needs:** ABDM registration (a company) for HPR.

**Built (Porcelain, atlas P3, P3-typed, P3-wrong, P3-looking, P3-two, P3-suspended, P3-taken):** "Your registration",
step 2 of 4. The registration builds on a certificate card as it's typed (REGISTRATION · DOCTOR, the register, the number
in tabular digits, her name from her account, a dashed seal with a faint a waiting for the register). Which register:
her state's medical council (a state picked in a sheet) or NMC. The number follows the server's own rule (3 to 24
letters, numbers and / . -), with a character it never uses named in words. Look it up sends a band of light across the
card and says which register it's looking in, then opens P3b. "Registered in another state too?" adds a second council
and number, shown on the card as ALSO REGISTERED. Refused: suspended or lapsed in the register's own words; verified on
another account, with "Tell us it's mine" (a person checks, S6) and "Use another number".

**Edge cases (as built):**
- P3-01: registered in two states, both are kept on the card and Look it up waits for both.
- P3-02: a registration the register lists as suspended or lapsed is refused, in the register's own words; nothing else
  is asked of her.
- P3-03: one already verified on another account is refused; "Tell us it's mine" goes to a person.

---

## P3b. Found in the register

**You see:** what the register says: name, council, year, qualifications. "**Is this you?**" A different name means a
person checks.

**Built (Porcelain, atlas P3b, P3b-differs):** a Detail page, "Found in the register". The hero card says where it came
from ("Gujarat state medical council's register, looked up at 10:41 am") and the register's indigo FOUND stamp comes down
once on its corner; then the register's words as printed: the name ("MEHTA ANJALI R."), the council, the registration,
the year, each qualification with its year and college, the status. Right under the name, her name is matched against
her account allowing for order and initials, in mint ("Matches Anjali Mehta … only the order and an initial differ"),
or in `warning` when it isn't her account's name, with a note that a person checks. Yes, this is me (or "It's me, a
person can check") goes to the documents; Not me goes back to her number.

**Edge cases (as built):**
- P3b-01: the register's own words, never retyped; another name is said plainly and a person checks before Pro opens.
- P3b-02: Yes goes on to the documents (P3c); Not me back to P3.

---

## P3c. Three documents

**Now:** built (degree, registration certificate, ID; file or photo; PDF, JPG or PNG up to 10 MB).

**Change:** **read and cross-checked**:
- the names on all three, and the register's, are compared, allowing for order, initials and spelling across scripts
  ("Mehta Anand R" = "Anand R. Mehta")
- the registration number on the certificate must match the one typed
- the ID's photo is used for the selfie match

**Rules:**
- If the ID is an Aadhaar card, **only a masked Aadhaar is kept** (UIDAI's rule: the first 8 digits hidden).
- An unmasked one is masked on the phone before upload.

**Built (Porcelain, atlas P3c, P3c-reading, P3c-two, P3c-done, P3c-name, P3c-number, P3c-big):** "Three papers", step 3
of 4. Three white cards (registration certificate, degree, a photo ID), each with its paper drawn small: a dashed
outline with its riso mark while it waits, a white sheet with lines of print once taken (a light crosses it while it's
read), a mint check when read and matched. Take a photo or Choose a file; what was read comes in line by line under its
title, each with a mint check ("Anjali Mehta, as on the register", "G-24518, the number you typed", "MBBS, 2010, B. J.
Medical College"); the ID's Aadhaar shows only masked ("XXXX XXXX 4821") with why. New riso marks: camera, degree, ID
card. Continue waits for all three; "A person looks at all three too, before Pro opens."

**Edge cases (as built):**
- P3c-01: another name on a paper ("Anjali R. Shah") is said in a `warning` row with what to add (a marriage certificate
  or a gazette notice); it doesn't block, a person checks.
- P3c-02: another number on the certificate than the one typed is never taken quietly: Take it again or Change my
  number; Continue waits.
- P3c-03: an Aadhaar is masked on the phone before it's sent; no whole Aadhaar number is ever on screen.
- P3c-04: a file over 10 MB, or not PDF, JPG or PNG, is refused on the phone with what to use instead.

---

## P3d. A quick selfie

**Now:** built (a selfie with the front camera, stored for the reviewer).

**Change:**
- **A liveness check** (passive, from one short capture) and **a match against the ID photo**, by a verification
  provider.
- **The selfie is deleted once the decision is made**; only the result (live, matched, the score) is kept.
- Face data is sensitive. A doctor who refuses a face check gets a person-to-person video check instead.

**Needs:** a liveness and face-match provider (paid per check).

**Built (Porcelain, atlas P3d, P3d-camera, P3d-hold, P3d-done, P3d-dark, P3d-unsure, P3d-person):** asked first, step 4
of 4: "A quick selfie", the a waiting inside a dashed indigo oval, and three plain lines (a short capture checks it's
you, live; it's matched with your ID's photo; deleted once we decide, only the result kept); Open the camera, or A video
check with a person. The camera (`SelfieCameraScaffold`, the Camera pattern for a selfie): the front camera dimmed round
an oval, "Deleted once we decide" kept in view at the top; the shutter, then "Hold still…" while a mint ring draws once
round the oval at paint time, then the oval mint with a check, "It's you, live, and you match your ID", Continue. The
video check: someone from ApneDoctors on a short call (about 3 minutes), nothing recorded, four times to pick, Book this
time names the time, or Take the selfie instead.

**Edge cases (as built):**
- P3d-01: the camera opens only after the ask; a video check with a person is always one tap away, never a dead end.
- P3d-02: too dark (or no face, two faces) is said with what to do, and the shutter waits again.
- P3d-03: "Deleted once we decide" is said before the camera opens and kept in view on it.
- P3d-04: a face that doesn't look enough like the ID's photo is never refused by a machine: a person checks, and she
  continues to review.

---

## P4. Under review

**Now:** built (Sent → Checking → Approved; Check again).

**Change:** **the Trust agent pre-checks everything** before a person:
- the register match
- the names
- the liveness and face match
- a duplicate registration
- the document's own date and format

**A person always approves.** The **expected time** comes from the real median time of the last 30 reviews ("usually
about 1 day").

**Built (Porcelain, atlas P4, P4-flag, P4-video, P4-late, P4-yes):** a Full moment, "With a person now". The a in its
disc with a thin indigo arc turning slowly round it while a person looks (at paint time); decided, the ring closes. A
white card, BEFORE A PERSON LOOKS: the pre-checks as beads that fill once (found in the register, names match, live and
matches your ID, not on another account, papers look right), then "A person decides" with a live dot and "Usually about
1 day, from the last 30 reviews". While she waits: Set up your Pro while you wait (S1), "Nothing you set up is shown to
patients until you're approved", or Use ApneDoctors as a patient. Approved: "Approved, Dr Mehta", the last bead "Approved
by a person, today, 11:20 am", Set up your Pro.

**Edge cases (as built):**
- P4-01: a pre-check never approves or refuses; what it found (another name on a paper, a video check booked) is a
  `warning` bead for the person.
- P4-02: the time is the median of the last 30 reviews, never a promise; past it: "Taking longer than usual. Nothing
  more is needed from you."
- P4-03: she sets up her Pro (S1–S3) while she waits; nothing is shown to patients until a person approves.

---

## P4b. One thing to fix

**Now:** built (needs changes: only what was named opens; a document asked for again needs a new one).

**Change:** **exactly what's wrong and how to fix it** ("Your certificate photo is cut off at the bottom. Take it
again with all four corners in view"), from the pre-check's own finding where it found one.

**Built (Porcelain, atlas P4b, P4b-read, P4b-still):** a Detail page, "One thing to fix". Who asked and when ("Asked by
a person at ApneDoctors, today at 2:10 pm"), then their words big in quotes. The certificate drawn twice, side by side:
as it came in (its foot missing, the lost part dashed in `warning`) and what's wanted (the whole page in four indigo
corner marks). Take it again opens only that paper; it's read before it goes ("All four corners in view. G-24518 matches
what you typed.", the page now in mint corners). "Everything else stays as you sent it": the register, degree, ID and
selfie, each with a mint check. Send it waits for the new photo, then back to review.

**Edge cases (as built):**
- P4b-01: only what was named opens; everything else stays as sent, listed, nothing to redo.
- P4b-02: a paper asked for again needs a new photo: "The old photo can't be sent back"; Send waits.
- P4b-03: the new one is read before it goes; still wrong is said again with what to do, and Send still waits.

---

## S1. We read it from your registration

**You see:** "**MS (Orthopaedics), 2014, Gujarat Medical Council.** We've set you up as an orthopaedic surgeon."
Correct it if it's wrong.

**How:** the degree and any added qualifications from the register map to a specialty through a fixed table (MD
Medicine → general medicine; DM Cardiology → cardiology; MDS → dentistry; BAMS → Ayurveda; …), with several specialties
allowed.

**Built (Porcelain, atlas S1, S1-ortho, S1-unknown):** a Detail page. The hero card, FROM THE REGISTER: her
qualifications as the register prints them (the highest big), the council, then a thin indigo line drawn down once to
YOUR PRO: the specialty big in Pro's indigo ("General medicine") and "We've set you up as a general physician." How we
read it: the table's own line ("MD (General Medicine) → General medicine") and "From a fixed table of qualifications.
Your Pro follows your register entry, not a choice." Something not right? Tell us: read wrong, or a qualification the
register doesn't show yet; a person checks it against the register and nothing changes until then. The table lives in
code (`specialtyTable`, `readSpecialties`): postgraduate qualifications win, each specialty once, a first degree alone
means its own practice (MBBS → general practice); a person extends it, never the doctor. New: `FitText`, words that grow
with large text only until the longest fills the line.

**Edge cases (as built):**
- S1-01: the specialty comes only from the table, the line shown; several postgraduate qualifications give several
  specialties; she never picks it.
- S1-02: a qualification the table doesn't know is set up by a person; core tools meanwhile; never a fall back to the
  first degree.
- S1-03: read wrong or newer than the register: she tells us, a person corrects it from the register.

**Waits:** a doctor (or the councils' lists, NMC and NBEMS) to check the table before release.

---

## S2. How do you practise?

**You see:** switches: **OPD, procedures, OT, ward rounds, video, home visits**.

**Built (Porcelain, atlas S2, S2-video, S2-none):** a Flow step, "How do you practise?": six switch rows on one card,
each with its riso mark in Pro's indigo and what it brings (OPD: tokens, the desk QR and today's queue; procedures:
consent forms and procedure notes; OT: today's OT list and op notes; ward rounds: your inpatients and their round notes;
video: video consults in your own video hours; home visits: visits on a map, in the areas you choose). OPD starts on,
with why: "On because you have a clinic, Mehta Clinic." The whole row flips its switch.

**Edge cases (as built):**
- S2-01: at least one way of seeing patients; with none, "Switch on at least one way you see patients." and Next waits.
- S2-02: switching one on shows nothing to patients until its hours are set.

---

## S3. Your Pro, built for you

**You see:** **the tools for that specialty and style switch on**. Core tools for everyone, plus the specialty's set
(deep layer 12). Each can be switched off or added later. This replaces the "kept in mind, not to build yet" note:
the plan now includes them.

---


**Built (Porcelain, atlas S3, S3-added, S3-waiting):** a Detail page. The hero is her Pro on one card: the a beside
her name, her specialty and how she practises as indigo pills, and Pro's own bar drawn small (Today, Patients, the a,
Inbox, Studio). Then "For general medicine": her specialty's set and the tools from how she practises (reviews you set,
overdue; today's queue and the desk QR from OPD), each on and each a switch the whole row flips. Add a tool from another
specialty: a sheet of other specialties' tools (geriatrics' one list of every medicine, endocrinology's 14 days of
glucose as one day, pulmonology's breathing tests), "Your specialty stays as your register says. Only the tool is
added."; added ones land in their own card. "Every Pro has": Today, briefs, the pad, the inbox and letters, always on.
"Every number a tool works out names its formula and source. No tool makes a clinical judgement." Approved: Open my Pro
(P5). Still with a person (set up from P4): "Kept as you set it. Your Pro opens once a person approves you." and Back
to my review.

**Edge cases (as built):**
- S3-01: the core is always on; her specialty's and her practice's tools start on and each switches off.
- S3-02: a tool from another specialty is added; her specialty stays as the register says.
- S3-03: set up while waiting, it's kept; Pro opens once a person approves.
- S3-04: every number a tool works out names its formula and source; no tool judges.

**Live (2026-12-28, `20261229090000_pro_tools`):** the server's table of tools per specialty and her choices. S3 in
the real app reads `my_pro_tools`: her specialty as her register entry says (her application's until a person approves
her), her own tools each a switch the whole row flips and saved at once (`pro_tool_set`; one that can't be saved is put
back and said in words), tools added from other specialties in their own card, the core always on, her name with Dr. A
tool not on the live server yet says "switches on soon" in its line. A specialty with no tools of its own says so and
keeps Add a tool. P5 has **Your tools**: the list tools that are on and live (S7 today) and Your Pro, built for you.
TL-01–TL-07 in `edge-cases.md`.

## P5. Today

**Now:** built:
- the day as a mala
- the next patient with their words
- call them in → start → seen, didn't come
- pause new bookings
- the desk code to print
- Read the brief, Write prescription

**Change:** **the glass Assistant orb** (the doctor's assistant, PAI1) and the queue with **one tap to call the next
patient in** (already one tap), plus the patient's arrival through the rotating desk QR (V3).

**Built (Porcelain, atlas P5, P5-called, P5-room, P5-paused, P5-first, P5-done; `pro2_the_day.dart`):** board
ProToday, built as drawn. The chrome pill (the live dot, "OPD open", her clinic), the bell with its new dot and her
initials on Pro's indigo; the Pro pill and the date; "Good morning, Dr Mehta" (her name kept whole when it wraps) and the
day's line ("14 patients today. 3 are waiting."); the float stack with the next patient in front, the brief inside the
card ("Brief ready. 3 things since last visit: blood test in, 2 values out of range, doses taken 13 of 14 days."), Open
brief in ink and Call in in white; "Needs you": 5 replies drafted (red-flag messages are hers to write) and 2 reports to
sign (released in 22 h if not signed). Below the fold: Just now, an arrival by the desk code as a live row ("Ananya Iyer
checked in, by the desk code at 10:38"); Your day, one bead per token on a thread (seen mint, didn't come hollow, in the
room ink, waiting in Pro's indigo, to come faint) with the counts in words and See the whole list (PLIST); Your desk,
the desk code (a sheet with the QR and MEHT · 4X; the printable poster switches on soon) and Pause new bookings. The
card follows the patient in place: Call in → "Called in" with the live dot ("Priya's phone shows it's their turn"),
Priya's here or Didn't come → "In the room" with the Now dot, Write prescription (P12) or Seen → the next card, with
Undo above the stack. Someone not here yet has no Call in. Her first day: "No patients booked yet." and Set my hours
(SCHED). The end of the day: "That's everyone", tomorrow at a glance. The sample patient is the sample world's Priya
Sharma, 22 (the board draws "Priya Shah, 21"); the date follows the sample world.

**Edge cases (as built):**
- P5-01: Call in is one tap; called, here, in the room, seen and didn't come each move the card in place, and the last
  one can be undone.
- P5-02: an arrival by the desk code lands as a live row while Today is open; tapping it brings their card forward
  without reordering the day.
- P5-03: pausing new bookings keeps everyone already booked; the pill says "Bookings paused".
- P5-04: the brief counts what changed and where it came from, never a condition or a medicine; the first day asks for
  hours; the end of the day says so plainly.

**Waits:** the old Today (`features/book/day_screen.dart`) keeps running on the live queue until this one is wired to
it; the rotating desk QR (a signed, expiring code) and push for "your turn" with the server.

---

## MBRIEF. Morning brief (NEW)

**You see:** at a time she chooses:
- **today's patients**
- **what changed since each one's last visit**:
  - new reports (released or waiting for her note)
  - a worse check-in
  - doses missed in two weeks
  - new medicines from other doctors (if shared)
- **reports waiting for her note** (the release rule's clock)
- **anyone worse**

**Intelligence:** built from structured events only; each line links to its source. **It never suggests a diagnosis or
a treatment.**

**Built (Porcelain, atlas MBRIEF, MBRIEF-quiet):** a sheet over Today at the time she chose. "7:30 am, as you chose. 14
patients today, and what changed since each one's last visit." Anyone worse first: Meera Joshi said Worse in the
next-morning check-in, a `warning` pill. Reports waiting for your note: each with what was tested, the lab and how many
values are outside the lab's own range, and its clock ("Goes to Priya in 22 h"); "Unsigned reports still go to the
patient on time, as printed. Sign first to add your note." Since their last visit: today's patients as rows with chips
(new report, doses 13 of 14 days, first visit, worse check-in, new medicine from another doctor), each row opening their
brief (PBRIEF); "10 more, nothing new" opens the list. When it comes: 6:30, 7:30, 8:30 or only on Today, one choice.
"Built only from visits, reports, check-ins and doses, each from where it came. It never suggests a diagnosis or a
treatment." Start my day. Nothing new: said in words, never an empty sheet. Today's sample day agrees with it (Meera's
check-in, Rakesh's report).

**Edge cases (as built):**
- MBRIEF-01: anyone worse comes first; every row comes from a structured event and opens where it came from; never a
  diagnosis or a treatment.
- MBRIEF-02: reports waiting carry their release clocks; unsigned ones still reach the patient on time, as printed; the
  marks are the lab's.
- MBRIEF-03: nothing new for anyone is said in words; the time is one choice.

**Waits:** the events from the server (visits, reports, check-ins, doses, shared prescriptions) and push at her time.

---

## SCHED. Schedule and hours (NEW)

**Now:** practice and hours built (PR9).

**Change:** **it predicts no-shows and suggests filling the gaps**.

The **no-show prediction** comes from her own clinic's history:
- how far ahead it was booked
- first visit or follow-up
- the time of day
- that patient's own past no-shows at her clinic

It's shown as "likely" or "unlikely", never as a number about a person.

**Filling gaps** (never double-booking without her choice):
- open walk-in tokens
- offer earlier slots to people waiting for later ones (they choose)

**Built (Porcelain, atlas SCHED, SCHED-offered, SCHED-hours):** a Detail page, "Today's schedule": the day and "14
booked · 2 free", her OPD hours and Change your hours. The day as a time column, morning and evening: each token a white
card (who, what kind of visit, Here in Pro's indigo once they've checked in), a free slot a dashed card with Fill from
waitlist (ink) and Keep it for walk-ins. "Likely to miss" is a small lilac capsule, never a number; tapped, why ("from
your own clinic's history: booked well ahead, a first visit, and visits missed here before. Never shown to them, and
never a number about a person.") and Ask them to confirm. Fill from waitlist: the people booked later who asked for an
earlier token, "They choose. The first yes gets it and frees their later token. Nobody is double-booked.", Offer it to
both; the slot then shows "Offered to 2" with the live dot. Your hours: each day morning and evening, one of them, or
closed (a sheet of four choices), Same every weekday, "Changing your hours never moves anyone already booked.", Save my
hours. P5's first day opens it.

**Edge cases (as built):**
- SCHED-01: likely to miss is a word with its reasons in general terms, never a number about a person, never shown to
  the patient; she can ask them to confirm.
- SCHED-02: a free slot is offered to the waitlist (they choose, the first yes takes it and frees their later token) or
  kept for walk-ins; never a double booking.
- SCHED-03: hours by day; changing them never moves anyone already booked.

**Waits:** the prediction from her clinic's own history (the server), the waitlist's yes on the patient's phone (push),
and saving hours to the live practice (PR9's functions).

---

## PLIST. Patient list (NEW)

**You see:** her patients **sorted by who needs attention**:
- worse check-ins
- reports waiting for her
- reviews overdue that she set
- unanswered messages

Then everyone else, with search.

**Live (2026-12-24):** `my_patients` (`20261224110000_my_patients`, PT-01–PT-05) sends her own patients from her own
visits: seen, last seen, today's token, the next visit, a Worse from the last 14 days and a review she set that has
come due with nothing booked since; never a phone number or an account id. The real PLIST (`LiveProPatients`) shows a
Worse, then reviews due, then everyone, with search by name or today's token, cache-first. Reports and unanswered
messages join when those exist; a patient's own page (PPAGE) switches on soon. Journeys J-111–J-114.

**Built (Porcelain, atlas PLIST, PLIST-none, PLIST-first):** Pro's Patients tab, a Home page like Care (the search
capsule, her initials, "Patients", "4 need you. 312 in all.", Pro's bar on Patients). Needs you first, one list card in
the plan's order, each row with who, what and where it came from, and its pill: Meera Joshi, Worse ("said Worse in this
morning's check-in, the day after her visit"), Priya Sharma, Report ("Blood test in from Sterling Lab: 2 values outside
the lab's range. Goes to her in 22 h."), Kamla Devi, Review due ("You asked to see her again in 2 weeks. That was 1
December."), Rohit Malhotra, Message (opens the inbox). Then everyone else, the most recent first ("The most recent 8 of
308. Search finds anyone."), each opening their page (PPAGE). Search by any part of a name in any case, or today's token
(015 is 15); while searching, the count is the heading. Nothing found in words ("No token 42 today. Try their name.",
"Nobody called "Zoya". Try part of their name, or today's token."). "Only people who've seen you or shared their records
with you." A first day: No patients yet, Set my hours. 6e draws it as a Detail; built as a tab page so the bar stays.

**Edge cases (as built):**
- PLIST-01: needs you in order: worse check-ins, reports waiting for her, reviews she set that are overdue, messages
  unanswered; each says where it came from and opens it; never a diagnosis.
- PLIST-02: search finds anyone by any part of their name, in any case, or by today's token; nothing found is said in
  words that fit what was typed.
- PLIST-03: only her own patients (seen her, or shared with her); a first day says so, never an empty list.

**Waits:** her patients from the server (visits, shares, referrals), the review dates from her pad (P12's "see again in").

---

## PPAGE. A patient's page (NEW)

**You see:** their health timeline, **limited to what the patient agreed to share** with her (sharing for today, a
standing grant, a referral). Each look is in the patient's Who looked.

**Built (Porcelain, atlas PPAGE, PPAGE-standing, PPAGE-ended):** a Detail page with the share named in a band at the very
top ("Shared for today, until midnight · this look is in Priya's Who looked"; "Shared with you since 1 October, until
Kamla stops it"; "Priya stopped sharing on 9 December"). Shared for today (Priya, checked in): her age and since when,
Open brief; her card as she wrote it (Penicillin, B+); what she shares as cards, each with its kind, date and where it
came from: the blood test as printed (each value with the lab's range and the lab's mark, "Goes to Priya in 22 h, with
or without your note", Add your note: a sheet, written by her, Sign and send, "Signed at 10:46. Sent with your note."),
two weeks of doses as she marked them (the dose beads), the next morning's check-in; then your visits with her (your own
plan, signed by you). A standing grant (Kamla): the review she set, due ("Ask Kamla to book", then "Asked …"), blood
pressure as Kamla typed it, no verdict. Stopped: only your own visits stay, "Nothing new shows unless they share again."
Every page ends: "Anything they haven't chosen to share never shows here: their private space, other doctors' notes,
papers they keep to themselves."

**Edge cases (as built):**
- PPAGE-01: only what they share; the share and its end are named at the top, with "this look is in their Who looked";
  what isn't shared is said.
- PPAGE-02: a report waiting for her note shows as printed, with the lab's range and marks and its release clock; her note
  is hers alone, sent as she wrote it, signed (no draft from the assistant: tier 5).
- PPAGE-03: when they stop sharing, only her own visits and what she wrote stay; nothing new shows.

**Waits:** the shares and the Who looked log from the server (sharing for today, fam grants, referrals), releasing a
report with her note (the lab's release rule on the server).

---

## PBRIEF. Patient brief (NEW)

**Now:** built (the brief: the allergy band when shared, their words, the last visit and how they were the day after,
two weeks of doses).

**Change:** **20 seconds before each patient**, with history, pre-visit answers and the dose record (SUM in deep layer
4).

**Built (Porcelain, atlas PBRIEF, PBRIEF-first, PBRIEF-unshared):** a sheet over Today, "Priya Sharma, 22", the token,
time, what kind of visit and when they checked in. The allergy band first, only from their card shared for today
("Allergy: Penicillin · from their card, shared for today"); not shared: "Card not shared today. No allergy shown is not
"no allergies": ask them." Since their last visit, read in 20 seconds: each line in plain words with its source as a
capsule (Her words, Sterling Lab, Her doses, Her check-in, Your pad), tapped to open where it came from. Before the
visit, they answered: questions from her approved list, their answers as they gave them. Two weeks of doses as beads.
"Written only from their words, the records shared today and their doses. Each line says where it's from. It never names
a condition." Call in (ink); not checked in yet: "Not here yet". Their page. A first visit (Ananya): what they told you,
their card, "First visit: nothing before today with you."

**Edge cases (as built):**
- PBRIEF-01: every line comes from their words, a record shared today, their doses or her own pad, names its source and
  opens it; never a condition named, never a suggestion.
- PBRIEF-02: an allergy shows only from a card shared for today; not shared is said as not shared, never as none.
- PBRIEF-03: a first visit has nothing before today with her, said so; the pre-visit answers are theirs, to questions
  from a doctor-approved bank.

**Waits:** the brief written on the server from the visit's events (the engine), the pre-visit question bank (doctors
write and approve it), the 20-second timing from the live queue.

---

## ROOM. Consult room (NEW)

**You see:** **the in-person workspace**: the brief, the scribe and the pad **side by side** on a tablet or desktop; on
a phone, as three tabs.

**Built (Porcelain, atlas ROOM, ROOM-pad):** a Detail page, "Priya Sharma, 22", the Now dot and "In the room since
10:42", her token. On a phone three capsule tabs (Brief, Scribe, Pad); 840 px and wider, the three side by side as white
cards. Brief: the allergy band and the brief's lines with their sources (the same pieces as PBRIEF). Pad: the lines,
each Checked or Not checked with Check it, where each came from (From what you said, Written by you), Open the pad.
Review and sign stays off with "1 line to check before you sign" until every line is checked; on a tablet it keeps a
phone's width.

**Edge cases (as built):**
- ROOM-01: one workspace at every size: tabs on a phone, side by side from 840 px.
- ROOM-02: signing waits until every pad line is checked, and says how many are left.

---

## SCRIBE-P. Scribe, live (NEW)

**You see:** only after the patient's yes (SCRIBE in deep layer 4), a listening mark. **It drafts as the consult goes:**
- the complaint in the patient's words
- the history
- the examination as she says it
- her assessment as she says it
- her plan

**Rules:**
- **It writes down her words only.** It never adds a diagnosis, a test or a dose.
- A medicine she says aloud becomes a pad line, **unchecked** until she checks it.
- Speaker separation keeps the patient's words apart from hers.

**Technology:** streaming medical speech recognition on a private endpoint; the audio is encrypted and deleted when she
signs.

**Needs:** a private speech endpoint; a lawyer for consent.

**Built (Porcelain, atlas SCRIBE-P, SCRIBE-P-wait, SCRIBE-P-no; inside ROOM):** the scribe's card: a small indigo dot with
rings going out (still with reduced motion), "Listening, with Priya's yes", Pause (then "Paused. Nothing is heard until
you go on." and Go on). Drafted as the consult goes: what brings her, history, examination, assessment, plan, each line
labelled Priya said or You said, in their words, muted until she keeps it (Keep, then Kept). "It writes down your words
and hers, nothing else. It never adds a diagnosis, a test or a dose. The audio is deleted when you sign." A medicine she
says aloud ("Keep taking what Dr Rao started") lands on the pad as a line, Not checked, From what you said. Before the
yes: "Waiting for Priya's yes. Asked on her phone at 10:42 … your pad works as always." A no: "Priya said no to the
scribe. Nothing is heard or kept."

**Edge cases (as built):**
- SCRIBE-01: only after the patient's yes on their phone; waiting and a no are said, nothing is drafted, the pad works.
- SCRIBE-02: only their words and hers, kept apart by who said them, muted until she keeps each; nothing added.
- SCRIBE-03: a medicine said aloud becomes a pad line, unchecked until she checks it.

---

## SIGN. Review and sign (NEW)

**Now:** check it once and sign (the seal stamps) are built for the pad.

**Change:**
- **The note and the prescription lines are drafted from what she said.** She edits and signs.
- **The signature becomes a legal digital signature** under the IT Act: Aadhaar eSign through a licensed provider, or her
  own signing certificate. The seal stays as the picture of it.

**Needs:** an eSign provider (paid per signature).

**Built (Porcelain, atlas SIGN, SIGN-signed):** a Detail page, "Review and sign": who and when, "Drafted from what you
said. Change anything before you sign." The note's five parts in her words and the patient's, each with Change (a sheet
with the words, Save; a change is marked "Changed by you"); the prescription's lines, each Checked. Sign opens "How you
sign": Aadhaar eSign and your signing certificate, each "Switches on soon"; "Until eSign switches on, your ApneDoctors seal
signs, as it does today." Sign with my seal: the seal stamps once (Pro's indigo ring, the a, SIGNED; in place with
reduced motion), "Signed by Dr Anjali Mehta", "Gujarat Medical Council · G-24518", the time, "Sent to Priya. Her pharmacy
and lab get it when she chooses one.", "The scribe's audio is deleted.", Back to Today.

**Edge cases (as built):**
- SIGN-01: everything drafted is hers to change before she signs; a change is marked as hers.
- SIGN-02: the legal digital signature is never pretended: eSign and a certificate say "switches on soon"; the seal
  signs until then.
- SIGN-03: signed, the seal stamps once with who, council, number and time; it goes to the patient; the audio is deleted.
- Found by the monkey and fixed: the edit sheet's field was thrown away while the sheet was still sliding out; the
  sheet now owns it.

---

## PVIDEO. Video consult (NEW)

**You see:**
- the call with **captions and the scribe** (with the patient's yes)
- at the start, **confirm who the patient is** (name, age; the telemedicine guidelines ask for it)
- **the pad limits medicines to the guidelines' lists for a video consult**, and refuses those never allowed by video

**Built (Porcelain, atlas PVIDEO, PVIDEO-call, PVIDEO-pad):** VCALL's look, dark at every hour (the ink ground turns
light at night, so the call uses the night surface then): the patient in the middle, her own view top right, "Ritu Verma
· 4:12", "Video visit · token 21". First a card, Confirm who this is: "Before anything clinical, the telemedicine
guidelines ask you to check who you're speaking with.", the name on the booking, age and birth month, who booked; Yes,
it's Ritu; It's someone else ("Ask who you're speaking with. Go on only if it's Ritu, or Ritu is there and says yes on
camera; otherwise end the call."). Then the captions card with the scribe's rings ("Captions and the scribe, with Ritu's
yes", her words labelled Ritu), and mute, camera, the pad, end. The pad over the call: "For video, the pad follows the
telemedicine guidelines' lists of what may be prescribed"; an allowed line Checked; a medicine on the prohibited list as
a grey row, "Not allowed by video", "If you decide on it, prescribe it in person.", Take it off; Ask Ritu to come in.
"Lists from the Telemedicine Practice Guidelines (2020). The pad never suggests a medicine." The card sits under the
header and scrolls at 200%; the confirm card opens at its title.

**Edge cases (as built):**
- PVIDEO-01: who this is is confirmed from the booking before anything clinical; someone else is said plainly.
- PVIDEO-02: captions and the scribe run only with the patient's yes, said on the call.
- PVIDEO-03: a medicine on the guidelines' prohibited list is a grey row that can't be signed by video; she can take it
  off or ask them in.

**Waits:** video (a provider), the guidelines' lists matched against the medicine catalogue (a drug database, checked by
a pharmacist), the patient's yes for captions on their phone.

---

## INBOX. Inbox (NEW)

**You see:**
- **red flags on top, with no draft**: an alert, Call them, and the patient already shown the emergency screen
- **replies drafted for everything else**, in her voice (learned from her own past replies, nobody else's)
- she **edits and sends**; nothing is sent without her

**Built (Porcelain, atlas INBOX, INBOX-clear):** Pro's Inbox tab (a Home page with Pro's bar on Inbox): "1 red flag. 3
replies drafted for you." The red flag first in an SOS-soft card: Meera's words, the time, "Meera was shown the
emergency screen with 112 and 108 when she sent it. No reply is drafted.", Call Meera, Her page. Then each message: who,
when, their words, and under it a reply in a stack-1 box, "Drafted in your voice, from your own past replies", Send (ink)
and Edit (a sheet with the words, Send). Sent: "Sent to Rohit at 10:48" with Undo. The drafts never make the clinical
call: "Is my report normal?" gets an offer to go over it in person, a certificate gets a short visit. "Drafts learn only
from your own past replies and never make the clinical call. Nothing goes without you. Red flags never get a draft."
Nothing waiting: said in words.

**Edge cases (as built):**
- INBOX-01: red flags come first with no draft, Call them, and the patient already shown the emergency screen.
- INBOX-02: every other message has a draft in her voice (her own replies only) that never makes the clinical call; she
  edits and sends, nothing goes without her, a send has Undo.
- INBOX-03: nothing waiting is said in words; the count line never says "0 replies".

**Waits:** messages from the server, the red-flag screen on the patient's side (the safety layer), drafting on a private
model endpoint trained on nothing but her own replies.

---

## WATCH. Follow-up watchlist (NEW)

**You see:** patients the Care agent checked on (the next-morning check-in, her own questions), **anyone worse
flagged** at the top, with Call, Message and Book earlier.

**Built (Porcelain, atlas WATCH, WATCH-quiet):** a Detail page, "Follow-ups": "Everyone your Care agent checked on since
your visits, worse first." Sections Worse, Same, Better, No answer yet, each person with their own tap as a pill (Worse
in `warning`), when they said it, opening their page; Worse and Same with Call, Message and Book earlier ("Offered Meera
11:20 today, the free token. They choose."). No answer: "Asked once; it won't ask again." Your questions: her own
question and their answer as given. "The next-morning check-in asks once, in your words, and never again. Their answers
are shown as they gave them; nothing says what they mean." Nobody worse: said in words.

**Edge cases (as built):**
- WATCH-01: anyone worse first, with Call, Message and Book earlier; booking earlier offers a free token, they choose.
- WATCH-02: answers as given, asked once and never again; no answer is said as no answer; nothing interprets them.
- WATCH-03: nobody worse is said in words.
- CALL-01 (INBOX and WATCH): calls go through ApneDoctors so numbers stay private; until a calling provider, Call opens
  "Calls switch on soon" with Message instead, never a dead button (INBOX's Call did nothing before; fixed).

---

## LETTERS. Letters and certificates (NEW)

**You see:** **referrals, fitness certificates and discharge summaries drafted for signing**:
- from the visit's record and her own words
- in her letterhead
- each line linked to its source

She edits and signs (SIGN). The patient gets it in R14.

**Rule:** a certificate states only what she confirms. The draft leaves every judgement blank for her ("Fit to return
to work from: ____").

**Built (Porcelain, atlas LETTERS, LETTERS-none):** a Detail page, "Letters": "Drafted from the visit's record and your
own words, on your letterhead. Every judgement is left blank for you." Each draft is a document card: its kind (Referral,
Fitness certificate) in Pro's pill, her letterhead (Dr Anjali Mehta · MBBS, MD (General Medicine), Gujarat Medical Council
G-24518 · Mehta Clinic, Ahmedabad), who it's to and about, then every line with its source capsule (Your visits, Sterling
Lab, Dr Rao's prescription, Her yes). A report is quoted as printed with the lab's range and mark. Every judgement is a
dashed blank, "For you to write" ("Why I'm referring her", "Fit to return to work from", "Restrictions, if any"), filled
in a sheet. "1 blank to fill before you sign" in warning, and the ink "Review and sign" waits until each is filled;
signed: "Signed with your seal at 11:02. Sent to Dr Iyer, and to Priya's records." Discharge summaries: "They come with
hospital stays, through ApneDoctors OS. Switches on soon." "A letter states only what you confirm. Nothing is filled in for you."

**Edge cases (as built):**
- LETTERS-01: drafts on her letterhead, every line with its source; a report quoted as printed, never explained.
- LETTERS-02: every judgement is a blank only she fills; signing waits for each one, per letter.
- LETTERS-03: discharge summaries switch on soon (ApneDoctors OS); nothing waiting is said in words.

**Waits:** the visit's record and her letterhead from the server, signing (Aadhaar eSign or a certificate, as SIGN),
sending to another doctor through ApneDoctors, discharge summaries (ApneDoctors OS).

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| P1 Switch | built (patient link) | a switch in You |
| P2 Who are you | built | send partners to their app |
| P3 Registration | built (format, manual) | HPR lookup; needs ABDM |
| P3b Found | new | |
| P3c Documents | built | read and cross-checked; masked Aadhaar |
| P3d Selfie | built | liveness and match; delete after the decision |
| P4 Under review | built | the pre-check; the real expected time |
| P4b One thing to fix | built | exactly what and how |
| S1 Read specialty | new | degree to specialty |
| S2 How you practise | new | switches |
| S3 Pro built for you | new | modules on |
| P5 Today | built | assistant orb |
| MBRIEF Morning brief | new | from events, linked |
| SCHED Schedule | built (hours) | no-shows, fill gaps |
| PLIST Patient list | new | sorted by need |
| PPAGE Patient's page | new | as shared |
| PBRIEF Patient brief | built | 20 seconds |
| ROOM Consult room | new | side by side |
| SCRIBE-P Scribe | new | her words only |
| SIGN Review and sign | built (seal) | eSign |
| PVIDEO Video | new | identity, the guidelines' lists |
| INBOX | new | red flags, drafts |
| WATCH Watchlist | new | |
| LETTERS | new | drafts with blanks for judgement |
