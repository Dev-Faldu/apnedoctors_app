# Deep layer 12: Pro specialty tools

Under the plan's "Specialty tools: one set per specialty", 39 sets.

**The plan's rule:** *the tools calculate scores and charts from standard medical formulas and keep records. They don't
make clinical judgements.*

**How that rule is kept in every tool:**
- **Formula and source shown.** Every number a tool works out names its formula and source (for example "DAS28-CRP,
  Prevoo 1995"). Tap it to see the inputs.
- **No judgement words.** A tool shows numbers, charts and the doctor's own thresholds. It never prints words like
  "abnormal", "severe" or "high risk", except a scale's own published band, labelled as the scale's.
- **The doctor sets the thresholds.** Any target or alert line (glucose range, review interval, stent removal date) is
  set by the doctor, never by us.
- **Licences.** Some scales and charts are copyrighted (the FIM, the AGP report's name, the AGS Beers criteria). We use
  only those that are free to use or that we license, and we say which.
- **Regulation, checked before release.** Software that works out clinical scores for a doctor may count as a medical
  device under India's Medical Devices Rules (CDSCO). Each tool is reviewed for its class before release.
- **The patient's side.** Anything the patient logs for a tool (a seizure diary, side effects, exercises) is screened
  for crisis words first, and the patient never sees a score as a verdict.

Every specialty also has the core: Today, briefs, the pad, the inbox, letters.

---

## Surgery and procedures

### S4. Ortho surgeon: today's OT
- Each case shows:
  - **consent** (signed digitally by the patient, the form version)
  - **fitness** (the anaesthetist's pre-anaesthetic check, S29)
  - **implant checks** (ordered, the size available, in stock at the OT)
  - investigations done
- The **WHO Surgical Safety Checklist** (free to use) for each case.
- **Anything missing is flagged** in red on the case.

**Built (Porcelain, atlas S4, S4-who, S4-none):** Dr Vikram Iyer's list at Zydus Hospital, OT 3 (the sample world's bones
and joints doctor). A Detail page, "Today's OT": "3 cases. 2 are missing something." A card per case in the OT's own
order: the time, OT 3, the patient, the procedure she booked; anything missing first in a `warning` box ("Hip stem,
size 12, isn't in OT 3 yet. The OT store has sizes 11 and 13; the central store has 12."), what the agent did while she
was away ("Asked the central store at 7:55 am. No answer yet.") and one next step (Ask again, Remind her again), kept
with its time. Then five beads, Consent, Fitness, Implant, Tests, WHO checklist (ink done, a ring while it waits,
`warning` missing; 6e's amber, not the deep layer's red, since red is for emergencies). Every check opens a sheet with
what proves each one (signed in the app with its form version; Dr Kavita Sen's pre-anaesthetic check, "fit, her words";
the implant ordered, available, in the OT; tests filed) and Open the WHO checklist: Sign in, Time out, Sign out, each
item in plain words, ticked in theatre with its time ("Nothing is ticked for you"; WHO Surgical Safety Checklist, 2009,
free to use).

**Edge cases (as built):**
- S4-01: anything missing leads its case in `warning`, with what was done while she was away and one next step; cases
  keep the OT's time order.
- S4-02: the WHO checklist waits until theatre (never "missing" before the case) and keeps each tick's time.
- S4-03: no case today is said in words.

**Waits:** the OT list and the OT store from ApneDoctors OS, consent forms signed in the patient's app, the anaesthetist's check
(S29), a doctor in orthopaedics to read it, the CDSCO check.

### S5. Ortho surgeon: op note
- **Drafted from dictation** into a structured op note:
  - procedure
  - findings as she says them
  - implants
  - closure
  - post-op orders
- **The implant barcode is scanned** (GS1 unique device identifiers) and logged against the patient, so **a recall**
  (CDSCO notices or the maker's) finds every patient with that batch.

**Built (Porcelain, atlas S5, S5-scan, S5-done, S5-recall):** a Detail page, "Op note", for Ramesh Patel's knee (S4's
9:00 case): the scribe's mark ("Dictation stopped at 10:58", Go on dictating), then the note in its parts, Procedure,
Findings ("Your words", never added to), Implants, Closure, Post-op orders, each with where it came from ("From your
dictation", "Changed by you") and Change. A part not said yet stays empty, "Not said yet" with Dictate; it fills only
from her dictation. Implants: each logged by its barcode with its lot ("Logged against Ramesh by barcode, so a recall
finds him."); one still to scan has Scan its barcode, which opens the Camera pattern with a new barcode subject: the GS1
label read into the maker's number (GTIN), lot, use-by and serial, "Log it against Ramesh". "1 part to say and 1
implant to scan" holds Sign the op note until both are in; signed, the note closes. A recall: "The maker's field safety
notice, 8 Dec: tibial trays, lot 24K118. 2 of your patients have one from this lot.", each with Message and Draft a
letter; "Found from the implants you logged by barcode. What to do next is yours."

**Edge cases (as built):**
- S5-01: the note is her dictation in its parts; a part not said is never filled in; each part hers to change, marked.
- S5-02: every implant logged by its GS1 barcode (number, lot, use-by, serial); signing waits for every part and implant.
- S5-03: a recall finds every patient with an implant from that lot, from what she logged; what to do next is hers.

**Waits:** dictation (a private speech endpoint), the camera's barcode reading (GS1 parsing on the phone), recall
notices (the maker's and CDSCO's), a doctor in orthopaedics to read it.

### S6. Ortho, no surgery: joint clinic
- **Range of movement over time**, measured by the doctor or physio (entered per joint and direction), as a chart.
- **A physio plan sent to the patient** (S40's exercise library).

**Built (Porcelain, atlas S6, S6-first):** a Detail page, "Range of movement", for Kiran Shah, seen since 6 Oct. Joints as
chips (Left shoulder, Right knee), each joint's directions as capsules (Flexion, Abduction, External rotation). The latest
measurement is the page's big number ("142°", "+47° since 6 Oct", "1 Dec · Dr Vikram Iyer"), then the chart: degrees in
45° hairlines, the measurements as ink dots joined by one indigo line, dates under the first and the last, and her goal
as a dashed ink line only if she set one ("Your goal 160° · Set by you, 6 Oct"; Set a goal or Change your goal). Add
today's measurement takes the degrees as measured (a whole number 0 to 360, asked again in words otherwise); Send physio
plan opens S40. "A goal line is only ever yours. Nothing here says what's normal." One measurement: a dot, "The line
draws from the second." A screen reader hears every value and the goal.

**Edge cases (as built):**
- S6-01: range of movement per joint and direction, typed as measured, with who measured each and when.
- S6-02: a goal line only if she set one, labelled as hers; no "normal" band of ours.
- S6-03: one measurement is a dot; the line and the change draw from the second.

**Waits:** measurements from the physio's app (S40), a doctor in orthopaedics to read it.

### S23. General surgery
- **A pre-op checklist tracked automatically** (WHO checklist, plus the hospital's own): consent, fasting time,
  investigations, blood arranged, site marked. Each tick comes from the event that proves it where possible (the lab
  report filed, the consent signed).

**Built (Porcelain, atlas S23, S23-missing, S23-ready):** Mr Rajiv Bansal's "Before theatre", "Tomorrow · OT 3 · Wed 9
Dec", and the agent's line ("While you were away: the blood bank finished group and save for two of them, and the mesh
was reserved. 5 things left on your list."). His list: each patient with their time, a bead for every item (ink proved,
a muted ring waiting, `warning` missing) and "7 of 10 proved"; the open one on a soft ground. Their checklist under "As
you booked it: open mesh repair, right inguinal hernia, 8:30 am", in two cards: From the WHO checklist (consent signed,
site marked, anaesthesia check, known allergy, blood arranged) and the hospital's own (each investigation he asked for,
nothing by mouth from midnight, the mesh in OT stock). Every row has its bead, the item, and in `caption` the event that
proved it ("He signed on ApneDoctors, 7 Dec, 4:20 pm. Witness: Sister Leela.", "Filed by Apollo Lab, 7 Dec, 6:40 pm.",
"OT store reserved it, 8 Dec, 9:40 am."), or why it isn't needed "as you set it when you booked". Waiting items say what
they wait for, with his own tick where no event can prove it (I've marked it: "Marked by you, 8 Dec, 7:40 pm.") or a
reminder that ticks nothing (Remind the lab: "It ticks itself when it's filed."). A consent not signed is missing, in
`warning`, with Ask her again (S23-missing). Every item proved: "Ready for theatre. Every item proved." (S23-ready). "Sign
in, time out and sign out happen in theatre, with the team." The beads grow with large text, up to half again.

**Edge cases (as built):**
- S23-01: each tick names the event that proved it; where no event can, it names who ticked it (only the surgeon's own
  tick proves an item by hand).
- S23-02: a waiting item says what it waits for; a reminder goes only on his tap and never ticks the item.
- S23-03: a missing item is said in `warning` with what was already done; asking again is his tap and never a
  signature.
- S23-04: every item proved shows ready; the WHO checks done in theatre are named, never ticked here; his list switches
  patients.

**Also changed:** the shared check bead's waiting ring is now `muted` (it was a hairline that vanished by night).

**Waits:** the consent signed in the patient's app (not built yet), lab, radiology, blood bank and OT store events through
ApneDoctors OS, the hospital's own checklist items from its settings, the ward nurse's ticks.

### S24. Urology
- **A stent register** (the plan: "A stent register with removal dates; overdue stents are chased automatically"):
  every stent the urologist places lands here from the op note, with its side, what was placed as they logged it, the
  day it went in and the removal date **they** set. A stent logged without a removal date is shown as missing until they
  set one; the register never guesses a date.
- **Removal dates on one line**: each stent as a bar from the day it went in to its date, today marked, the days past
  its date drawn in `warning`. Removed stents leave the line with who removed them and when.
- **Chased automatically, by the doctor's own rule** (for example: a reminder in the patient's app 7 days before, on the
  day, then every 3 days; after 14 days past, it comes to the doctor). Every reminder and whether it was opened is kept
  and shown; a booking for the removal stops the chase. When the rule hands a stent back, the doctor chooses: ask the
  desk to call, or call the patient themselves. Nothing calls or messages anyone beyond the rule without their tap.
- **Agent layer:** while you were away (who booked, how many reminders went), before you ask (the newest stent from
  today's op note asking for its date), your yes (handing a patient to the desk), you can see it (every reminder in the
  log), it remembers (the doctor's chase rule).
- **Never:** a removal date, a type or a duration suggested as advice; the chips offered for a date are spans the doctor
  picks from, the same for every stent.

**Built (Porcelain, atlas S24, S24-none):** Dr Nikhil Desai's "Stent register", "4 in now · 2 past their date", and the
agent's line ("While you were away: Sunita booked her removal for Fri 11 Dec. One reminder went out today."). Needs
you: a stent his rule handed back ("18 days past its date, 20 Nov", "6 reminders in his app since 13 Nov. Last opened 23
Nov. Your rule handed it to you on 4 Dec.") with Ask the desk to call ("The desk has it. They call him tomorrow morning
and note what he says here.") and Call him (the phone's dialler); the stent from today's op note ("Placed today, 11:40
am · from your op note"), "No removal date yet. The register never guesses one.", Out by as spans he picks from (2, 4
and 6 weeks, 3 and 6 months), then "Out by Tue 5 Jan 2027" with Change, and it joins the line. On the line: the months
September to March, each stent as a bar from the day it went in (ink) to today, ahead to its date faint, or past its
date in `warning`, its date a dot, today dashed; under each, "Out by 20 Nov · 18 days past", "removal booked Fri 11 Dec",
"in 7 days". Each opens its log ("Reminded in their app: 27 Nov, 4 Dec, 7 Dec. Last opened 7 Dec."). Removed lately:
"Removed 1 Dec by you, 3 days before its date.", "Removed 27 Nov by Dr Kiran Shah, 14 days past its date." His chase
rule in his words, "Yours, from your settings." None in: "No stents in right now. When you log one in an op note, it
lands here with the date you set."

**Edge cases (as built):**
- S24-01: every stent sits on the line to the date he set; days past it are counted and said in words, never judged.
- S24-02: the chase follows his rule and keeps every reminder; a booking stops it; only a stent past his limit with
  nothing booked comes back to him, and the desk is asked or he calls only on his tap.
- S24-03: a stent from today's op note has no date until he picks one; the spans are the same for every stent and none
  is chosen for him; Change takes it back.
- S24-04: removed stents leave the line with who removed them and when against their date; with none in, it says so.

**Waits:** the op note's stent log (S5) through the live service, the patient's app for the reminders and its opened
mark, the desk's call list in ApneDoctors OS, his chase rule in Pro's settings (PROSET).

### S27. Plastic surgery
- **Guided photos at the same six angles every visit.** The camera shows a faint outline of the last photo to line up
  with, plus a level indicator.
- Photos are compared side by side.
- A photo consent per visit; photos live in the private bucket and are never used for anything else.

**Built (Porcelain, atlas S27, S27-consent, S27-camera, S27-first):** Dr Kavya Rao's "Photos" for Anita Desai, 38,
"Visit 3 · 6 weeks after her surgery on 27 Oct", and the agent's line ("While you were away: she said yes to today's
photos on her phone at 10:52."). Her yes for today first: "Her yes for today: 10:52, on her phone. Her record and her
doctors only; never used for anything else." Without it: "No photos until she says yes for today. A yes covers this visit
only." with Ask on her phone (then "Asked on her phone at 11:02. The camera opens when she says yes.") and She'd rather
not ("No photos today. Kept as her choice; the visit goes on."). Today's six angles as a grid (Front, Right three-quarter,
Right side, Left three-quarter, Left side, From below; "Today, 4 of 6"): a taken one is its photo, a missing one a dashed
Take that opens the camera, a photo taken off level says so on its tile ("2 degrees off level"). The camera, on the night
ground: "Left side · 5 of 6", the last visit's photo at that angle as a faint dashed outline, the live view over it, a
level line between two fixed ticks ("Tilted 3 degrees to the left. Level the phone." or, mint, "Level"), "Line her up
with the outline from 10 Nov.", the shutter never held back. A first visit: "First visit: nothing to line up with yet.
These become the outlines next time." Side by side: the six angles and the earlier visits (Before · 20 Oct, 2 weeks ·
10 Nov) as chips, two photos with their dates, "Not taken today" where today has none, "Same angle, lined up on the last
outline. Light as it was in the room. Side by side only: no score and no measure of change." "Photos live in her record
only. Not for teaching, studio or anything else."

**Edge cases (as built):**
- S27-01: no photo before her yes for today; asking goes to her phone; a no is kept as her choice and the visit goes on.
- S27-02: the camera shows the last visit's photo at that angle as a faint outline; a first visit says there's none yet.
- S27-03: the level line says the tilt in degrees; the shutter still works, and a photo taken off level says so.
- S27-04: side by side at one angle with two dates; no score, no measure, no word about change.
- S27-05: photos live in her record only; teaching or studio use is never offered here.

**Waits:** the camera and the phone's level (the accelerometer), the private `records` bucket for photos and her yes on
her phone (push), the real outline from the last photo.

### S28. Gastroenterology
- **Dictation becomes a structured scope report**, in the field's standard terms (Minimal Standard Terminology for GI
  endoscopy), with images from the scope.

**Built (Porcelain, atlas S28, S28-said, S28-signed):** Dr Sanjay Patel's "Scope report" for Ramesh Joshi, 56, "Upper GI
endoscopy · 8 Dec, 10:40 · Room 2", and the agent's line ("While you scoped: your dictation became this draft in MST
terms. Check each line; nothing goes anywhere until you sign."). In MST terms or As you said it as chips. Each line by
its section (Reason, Extent, Oesophagus, Stomach, Duodenum, Interventions, Conclusion): the MST term in bold and "You
said: …" under it, and a bead he taps to check it. Words that fit two terms: "Your words fit two MST terms. Pick one, or
keep your words." with both terms and Keep my words as chips; the line can't be checked until he picks. A site he didn't
describe: "Not in your dictation. Say it or type it; never filled in as normal." in `warning`, with Type it (then "As
you typed it, 11:04"). His conclusion stays as he said it ("Your conclusion, as you said it. Never drafted."). "Terms
from the Minimal Standard Terminology for GI endoscopy (MST 3.0, World Endoscopy Organization). Your words are kept
beside each one." From the scope: each image with its time and site, sized so a site's name never breaks; one not
placed says "Not placed yet: where was it?" and asks for its site. "7 lines to check before you sign." in `warning`
until every line is checked, then Sign the report: "Signed 11:08 by Dr Sanjay Patel. In Ramesh's records; Dr Anjali
Mehta, who sent him, can see it." As you said it: the dictation by the minute, untouched.

**Edge cases (as built):**
- S28-01: each MST term shows the words he said beside it; As you said it shows the dictation untouched.
- S28-02: words that fit two MST terms are offered with his own words; nothing is chosen for him, and the line can't be
  checked until he picks.
- S28-03: a site he didn't describe says so in `warning` and is never filled in as normal; he types or says it.
- S28-04: the scope's images carry their time and site; one not placed asks for its site.
- S28-05: signing waits for every line to be checked; his conclusion is his words, never drafted.

**Waits:** the dictation itself (a transcriber on a private endpoint), MST terms read from it (a model on a private
endpoint, its output checked against the MST list), the scope's images through ApneDoctors OS, the samples' labels to the lab.

### S29. Anaesthesia
- **The pre-anaesthetic check in a structured form**: history, airway (entered), investigations, fasting.
- **The risk grade (ASA) is the doctor's**, chosen by her, never computed.

**Built (Porcelain, atlas S29, S29-signed):** Dr Nisha Verma's "Pre-anaesthetic check" for Kavita Joshi, 52, "Theatre 2 ·
Wed 9 Dec, 8:30 am · with Dr Rakesh Iyer", and the agent's line ("While you were away: her blood results came in from the
lab at 4:10 pm and are below. The fasting note is drafted from your rule; it goes only when you send it."). Her history
from her own answers and card, each with its source ("Her answer, 7 Dec", "Her card"): earlier anaesthesia, stairs,
snoring, allergies, medicines; "Her own answers and her card, as given. Nothing here is our reading of them." Airway only
as she enters it: Mallampati I–IV as capsules, mouth opening and thyromental distance typed, neck movement and teeth as
capsules; a field not entered says "Not entered" in `warning`; "Only what you enter after you see her. Nothing is filled
in for you." Results as the lab printed them, with its range and "H, the lab's mark"; "INR: asked 7 Dec, 11:00 am. Not
back yet." in `warning`; "ECG, 12-lead, 7 Dec: the trace is in her record. Read by you; we don't read ECGs." Fasting:
"Your rule, set 2 Mar: solids 6 hours, clear fluids 2 hours before the list starts.", the clock times worked out from it
and the list time ("Nothing to eat after 2:30 am." "Clear fluids only until 6:30 am, then nothing by mouth."), the note
to her drafted in those words, Send it to her or Change the words ("Sent to her phone at 5:46 pm."). The ASA grade as
capsules I–VI and "E · emergency", none chosen ("Your grade. Never computed or suggested."), then "ASA II, chosen by you
at 5:48 pm."; "In ASA's own words" opens the classification word for word with its source. "Still to enter:
thyromental distance, teeth, ASA grade." in `warning` until all are in; Sign the check: "Signed 5:52 pm by Dr Nisha
Verma. Ticked on her pre-op list." with See her pre-op list (S23).

**Edge cases (as built):**
- S29-01: her history comes from her own answers and card, each with its source; nothing is our reading of them.
- S29-02: the airway is only what she enters; a field not entered says so in `warning` and is never filled in.
- S29-03: results as the lab printed them with its range and mark; one not back is said; the ECG is hers to read.
- S29-04: fasting clock times are worked out from her rule and the list time (across midnight too); the note to the
  patient goes only when she sends it.
- S29-05: the ASA grade is hers, from capsules, never computed or suggested; signing waits for it and the airway.

**Waits:** her pre-op answers on her phone, the lab's results and the ECG trace through ApneDoctors OS, sending the note (push
or a text), the tick on S23's list from the signature.

---

## Medicine and its branches

### S7. General medicine
- **Patients overdue for the reviews the doctor herself set** ("See again in 3 months"), with Remind (a message drafted
  for her) and Book.

**Built (Porcelain, atlas S7, S7-none):** Dr Anjali Mehta's "Reviews due": "3 patients are past the review you set. 2
coming up this fortnight." Past the date: each patient with her own words and when she wrote them ("You wrote “See again
in 3 months” on 17 Aug"), how far past in `warning` ("Due 17 Nov · 21 days past"), what the agent noticed ("His blood
test was filed on 20 Nov.", "You reminded her on 24 Nov. No booking yet."), Remind (a sheet with a message drafted in
her voice, hers to change; Send; "Reminder sent to Kamla at 10:42") and Book ("Offered Arvind Thursday 11:10, a free
token. They choose."). Coming up this fortnight; Closed on their own ("Booked her review herself for 10 Dec."). "Only the
reviews you set yourself. Nothing is sent to anyone without you." None past: "Every review you set is still ahead of its
date."

**Edge cases (as built):**
- S7-01: only the reviews she set herself, past their date first; Remind is her draft, sent only by her; Book offers a
  free token and the patient chooses.
- S7-02: reviews coming up this fortnight, and the ones that closed on their own while she was away.
- S7-03: nobody past a review is said in words.

**Live (2026-12-28, `20261229090000_pro_tools`):** in the real app S7 reads `doctor_reviews`: for each person on her list,
the review she set at the last visit she saw with a review on its signed prescription; past its date (in the last year)
with nothing booked since, due in the next 14 days, or closed on its own by a visit booked or seen since (30 days). Her
own words ("You wrote “See again in 3 months” on 8 Sep") come from the review's days, never ours. **Remind** opens her
reminder drafted in her voice from those facts, hers to change; Send puts it in that person's conversation with her
(MSG), through whoever manages them, once in three days and only while it's due (`doctor_review_remind`). **Offer a
time** adds one of her own next free tokens (`my_free_tokens`, 7 days, at most 9); nothing is held, they book it
themselves. The rows' buttons are white (one ink button a screen). The blood test the agent noticed waits for lab
results matched to her reviews. S7-04–S7-06 in `edge-cases.md`.

**Waits:** a general physician to read it.

### S10. Geriatrics
- **Every medicine from every doctor in one list**, from all shared prescriptions.
- **Duplicates** (same salt) and **interactions** are flagged **from the drug database**.
- No list we can't license (the AGS Beers criteria are copyrighted).

**Built (Porcelain, atlas S10, S10-one):** Dr Suresh Nair's "Every medicine" for Hiralal Shah, 78: "6 medicines from 3
doctors", "Brought together from 4 prescriptions shared with you, the last on 1 Dec, and his own list." The same salt
twice leads the page in `warning`: "Pantoprazole, written by two doctors. Matched by the salt's name.", both lines as
written with who and when (Dr Anjali Mehta, 2 Oct; Pantop 40 from Dr Vikram Iyer, 17 Nov), then Write to Dr Vikram
Iyer (her draft, changed and sent by her to his inbox) or I've checked it (both stay on the list as written). Then
every medicine as written by time of day: the name, its salt and strength, how it was written (1–0–0 · before
breakfast), and who wrote it and when in Pro's pill (his own list too). Interactions: "switch on soon … nothing here
is checked for interactions; this list is not a safety check." No unlicensed list (no Beers). Nothing says to start,
stop or change a medicine.

**Edge cases (as built):**
- S10-01: every medicine from every shared prescription and his own list, as written, with who wrote it and when.
- S10-02: a salt written twice is flagged with both sources, matched by the salt's name only (combinations split, case
  and spaces ignored; no families, no database); the doctor writes to the other doctor or marks it checked; no advice
  word appears (a test checks).
- S10-03: interactions wait for a licensed drug database and say nothing is checked; no list we can't license appears;
  no salt twice is said in words.

**Waits:** the shared prescriptions from the pad and records, salts from a licensed drug database (until then the
prescription's own salt line), interactions from it, messages between doctors on the live service.

### S11. Endocrinology
- **14 days of glucose shown as one standard day chart**: the median and spread per hour of the day, from a continuous
  glucose monitor (through Health Connect, HealthKit, or the maker's partner access).
- **Time in her target range**, with the range set by the doctor.
- The "AGP" name is a trademark, so we call it the 14-day profile unless licensed.

**Built (Porcelain, atlas S11, S11-unset, S11-few):** Dr Priyanka Rao's "14-day profile" for Mohan Lal, 52, from his
sensor through Health Connect, 25 Nov to 8 Dec. Time in range as the page's number ("86%", "time in range", "of readings
in 70–180 mg/dL, the range you set on 2 Dec", "Below 70: 2% · Above 180: 12%"), Change his range. The chart: one day
from 0 to 24:00, her range as a shaded stack-1 block, the 25th–75th percentile per hour as an indigo band at 20%, the
5th and 95th as hairlines, the median in ink; the method named under it (each hour across the days, from the
international consensus on sensor metrics, 2019) and the coverage from the readings themselves ("Readings cover 98% of
14 days", one night without the sensor counted). No range set: "Time in range shows once you set his range. We never
set one.", Set his range (two whole numbers, 40–400, the low end below the high, said in words when not). Five days:
"Only 5 days of readings. The consensus asks for at least 70% of 14 days before reading a profile.", the profile still
drawn. Nothing says what a number means.

**Edge cases (as built):**
- S11-01: every number comes from the readings (percentiles linear between ranks, the split adding to 100); the method
  is named; the trademarked name never appears.
- S11-02: time in range only in the range she set; with none, none is picked; a range is checked before it's kept.
- S11-03: fewer days than the consensus asks is said in words; the profile is still drawn.

**Found by the monkey and fixed:** the range sheet's fields were disposed while the sheet was still closing (a crash on
a fast second tap); they now live and die with the sheet.

**Waits:** the sensor's readings through Health Connect, HealthKit or the maker's partner access; her range saved on the
patient's record; the AGP name only if licensed.

### S12. Pulmonology
- **Breathing tests imported** (the spirometer's export).
- **Predicted values from the standard equations**: GLI-2012, or the newer race-neutral GLI Global, chosen by the
  doctor; the GLI software is free.
- Percent predicted and z-scores are shown. **No interpretation words** ("obstruction" is her call).

**Built (Porcelain, atlas S12, S12-2012):** Dr Kunal Shah's "Breathing test" for Rajesh Iyer, 55, male, 172 cm, as
entered at the test, "Imported from the spirometer's export, 8 Dec, 10:20 · best of 3 blows, as it chose". The equation
as chips, GLI Global (2022, race-neutral, by age, height and sex) or GLI-2012 ("It has no equation for Indian people;
its 'Other' group is used."); Before or After, "15 minutes after the bronchodilator, as the spirometer recorded". FEV1,
FVC and FEV1/FVC, each as measured, its z-score in Pro's pill, its percent predicted and the predicted value, and the
z-score as an ink dot on a ruler from −4 to +2 with the line at 0. After: each change in mL and percent ("+220 mL (+9%)
after"). The method under it (percent predicted = measured ÷ predicted; z = ((measured ÷ M)^L − 1) ÷ (L × S), the LMS
method GLI uses). No interpretation words; what they mean is her call.

**Edge cases (as built):**
- S12-01: percent predicted and the LMS z-score on the equation she chose; switching recomputes every number.
- S12-02: after the bronchodilator, every value and its change in mL and percent of before.
- S12-03: no interpretation word appears ("obstruction", "restriction", "normal", grades, the lower limit; a test checks).

**Waits:** the spirometer's export read for real (its file format, per maker), the GLI reference tables (the atlas uses
sample L, M and S values for this one person; the formula is the real one), a pulmonologist's review.

### S13. Infectious disease
- **Culture results** from the lab, with **flags from the hospital's own antibiotic rules** (its antibiogram and
  stewardship policy, entered by the hospital), never ours.

**Built (Porcelain, atlas S13, S13-norules, S13-growing):** Dr Imran Qureshi's "Culture result" for Leela Menon, 61,
Ward 4B, bed 12: urine, sent 7 Dec, 8:40 pm, CIMS microbiology, "Filed 8 Dec, 6:10 am, while you were away". The
organism as printed (*Escherichia coli*, "More than 100,000 CFU/mL, as printed"), then every antibiotic as the lab
printed it: the name, the lab's S, I or R in a hairline ring (no colour), the MIC; "S, I and R and the MICs are the
lab's, on CLSI 2025 breakpoints as it states." At large text each name takes its own line. CIMS's rules, each in a card
with its tag ("CIMS rule · v3, 1 Nov", "CIMS antibiogram · 2025") and its words in quotes: a restricted start ("Dr Anjali
Mehta asked to start meropenem at 7:02 am. 'Carbapenems are restricted: the ID team approves each start.'") with
Approve the start or Ask Dr Mehta (his draft, sent by him; the start waits); the rule that told the treating doctor when
the lab printed R for a drug she's on; the antibiogram's own line. No rules entered: "CIMS hasn't entered its
antibiotic rules yet, so nothing here is flagged. Only CIMS can add them, in ApneDoctors OS." Still growing: the lab's stage
("18 hours in; the lab reports at 48 hours or sooner"), nothing guessed.

**Edge cases (as built):**
- S13-01: the culture exactly as printed, every antibiotic with the lab's letter and MIC; letters never coloured.
- S13-02: every flag is the hospital's, tagged with its version, in its words; a restricted start waits for his yes or
  his question; no advice word of ours appears (a test checks).
- S13-03: no rules entered flags nothing and says who can add them; still growing shows the lab's stage only.

**Waits:** results from the lab through ApneDoctors OS (FHIR DiagnosticReport), the hospital's rules entered in ApneDoctors OS
(stewardship policy and antibiogram), approvals recorded on the live service.

### S14. Rheumatology
- **A 28-joint count** on a body diagram (tender, swollen).
- **DAS28** (ESR or CRP) and **CDAI** worked out from their published formulas, as a trend, with each scale's own
  published bands labelled as the scale's.

**Built (Porcelain, atlas S14, S14-cdai):** Dr Ritu Malhotra's "Joint count" for Nirmala Joshi, 46: "7 tender · 4
swollen, of 28", live. A soft body figure facing you ("Her right" on the left, "Her left" on the right, "Facing you: her
right is on your left.") with the shoulders, elbows, wrists and knees as marks; each hand as its own rows (knuckles, and
the middle joints with the thumb's IP), fingers 1 (thumb) to 5, so every joint is a 44 px target. A tap goes through
clear, tender (a filled dot), swollen (a thick ring), both, clear: told apart by shape, never colour. Then DAS28-ESR,
DAS28-CRP or CDAI as chips: the score as the page's big number, the scale's own band labelled as the scale's ("DAS28-ESR's
own band: moderate, above 3.2 to 5.1"), what went in (the counts, ESR 22 mm/h or CRP 9 mg/L from the lab on 7 Dec, her
global 50 of 100 from her app this morning; for CDAI his global on a − / + stepper), the trend since 12 Aug with the
scale's bands as stack-1 strips named at their right, and the formula with its source (Prevoo 1995; the DAS28 authors
2003; Aletaha and Smolen 2005). Save today's count keeps today's point.

**Edge cases (as built):**
- S14-01: 28 joints exactly; a tap cycles clear, tender, swollen, both; the counts and the score follow at once; left
  and right are the patient's, said on the figure.
- S14-02: each score from its published formula, named with its source; the band is the scale's own cut-off (DAS28
  below 2.6, to 3.2, to 5.1, above; CDAI 2.8 or less, to 10, to 22, above), labelled as the scale's.
- S14-03: CDAI takes his own global on a stepper (0–10, one adjustable control for a screen reader); Save keeps today's
  point, and any change after it asks for Save again.

**Waits:** ESR and CRP from the lab through ApneDoctors OS, her global from her own app (a patient screen, not built yet), the
count saved on the live record, a rheumatologist's review.

### S15. Cardiology
- **ECG images** (PDFs from machines; Apple Watch ECGs through HealthKit, with the patient's yes).
- **Home blood pressure trends** (M9 readings).
- **The stent card**: stent type, size, date and lot, from the implant scan, also on the patient's medical ID.

**Built (Porcelain, atlas S15, S15-watch):** Dr Sanjay Kapoor's "Heart" for Prakash Mehta, 63. ECGs as cards, each a
picture of the page (the paper's grid, a trace) standing for the machine's own image, with its kind in Pro's pill
(12-lead, Single lead), when and where from (CIMS ECG room; his watch, shared with his yes; Mehta Clinic); opened, a
sheet with the page larger, "The machine's PDF, as it printed" or "His watch, single lead, 30 seconds", Open the PDF
(switches on with his records), and "We don't read ECGs. What it shows is your call." No reading of ours, not even the
watch's own label. Home blood pressure "As he typed them in his app, 25 Nov to 8 Dec": each reading as two ink dots
joined on mmHg gridlines, and "Average of 12 readings: 134/83 mmHg (the mean of each number)". The stent card, a white
hero card from the implant scan: "Drug-eluting stent, everolimus", "3.0 × 23 mm", "LAD, as the procedure note says",
placed 2 Dec 2026 in the CIMS cath lab, lot and GTIN, and "On his medical ID since 2 Dec, with his yes. His lock screen
shows it in an emergency." His watch not shared: "His watch ECGs aren't shared with you.", Ask for his watch ECGs
("They come in only with his yes, through Apple Health.").

**Edge cases (as built):**
- S15-01: every ECG is a card with its source and time; nothing reads it (a test checks for rhythm and diagnosis words).
- S15-02: home pressures exactly as typed; the average is the mean of each number, named as such.
- S15-03: the stent card carries type, size, date, lot and where it came from, and says it's on his medical ID.
- S15-04: his watch's ECGs come in only with his yes; asking says so and changes nothing until he says yes.

**Waits:** ECG PDFs from machines through ApneDoctors OS, Apple Watch ECGs through HealthKit (an Apple developer account), his
M9 readings on the live service, the implant scan from the cath lab (S5-scan's barcode reading), his medical ID on the
patient's phone.

### S16. Cardiothoracic
- **The ICU handover drafted from the chart** (ApneDoctors OS) in SBAR (situation, background, assessment, recommendation).
  The assessment and recommendation are left blank for the doctor.

**Built (Porcelain, atlas S16):** Dr Rohit Bansal's "ICU handover" for Ramesh Shah, 67, ICU bed 3, to Dr Kavita Sen
(ICU nights), "Drafted from the chart at 7:30 pm, while you were in OT. For the 8 pm handover." Four cards, each with
its letter in Pro's circle. Situation and Background copied from the chart, every line with "From the chart" and its
time (day 2 after the bypass, off the ventilator at 6:40 am, allergies, drains, urine, what's on the chart now, the
vitals). A newer chart value since the draft shows in `warning` ("Newer on the chart, 7:40 pm", the new vitals) with Use
the newer; it's never swapped quietly. Assessment and Recommendation are dashed blanks, "Only you write this. Tap to
write."; written, "Written by you". "Waiting for your assessment and recommendation." until both are in; then Hand
over to Dr Kavita Sen ("Handed over at 7:52 pm. Dr Sen has it in her inbox; you'll see when she opens it.").

**Edge cases (as built):**
- S16-01: situation and background are copied from the chart only, every line with its time.
- S16-02: assessment and recommendation start blank and are written only by him; blank words never count; the
  handover waits for both, and for any open edit.
- S16-03: a chart value newer than the draft is shown beside it and used only when he says so.

**Waits:** the chart from ApneDoctors OS (vitals, drains, the medicine chart), the receiving doctor's inbox and read receipt on
the live service.

### S17. Neurology
- **The patient's seizure diary, synced** (logged in the patient app: when, how long, what happened, in their words).
- **A frequency chart** by week and month.

**Built (Porcelain, atlas S17, S17-month, S17-none):** Dr Meera Pillai's "Seizure diary" for Aditya Verma, 24, "Synced
from his app this morning, 7:02 am", "3 logged since your last visit on 4 Nov." By week (12 weeks, Monday to Sunday) or
by month (6 months) as chips: ink bars with the count above, a zero as a short ink tick on the baseline; on the weeks, her
own prescription change (from her prescriptions) as a dashed line at its day inside its week, drawn behind the bars;
"A week with no entry shows 0. It can also mean nothing was logged." (a month, on the months). Then every entry as
logged: the day and time, how long in Pro's pill ("About 2 minutes"), what happened in quotes in his words, and who
logged it ("Logged by his mother, Sunita, with his yes"). Nothing logged: "Nothing logged since he started the diary
on 10 July."

**Edge cases (as built):**
- S17-01: every entry exactly as logged, in his words, with who logged it.
- S17-02: counts come from the logged dates (weeks Monday to Sunday, calendar months); a zero is drawn as zero and said
  to possibly mean nothing was logged; her prescription change sits at its real day.
- S17-03: nothing logged says so, with no chart.

**Waits:** the diary on the patient's side (logging a seizure, someone logging for him with his yes; not built yet),
sync on the live service, her prescriptions from the pad.

### S18. Neurosurgery
- **Scans side by side**: a DICOM viewer (OHIF, open source) with scrolling locked between two studies.

**Built (Porcelain, atlas S18, S18-one):** Dr Aman Gupta's "Scans side by side" for Vinod Sharma, 58, MRI brain, axial
T2. The one dark surface in Pro: a viewer card drawn from the night palette's own tokens (day or night), two studies
side by side, each named with where and when ("Before · 2 Sept · Sterling imaging", "Now · 8 Dec · CIMS imaging"), the
slice said under each ("Slice 12 of 24"), previous and next for each, and a drag up or down on a scan moving through it.
"Scroll them together" (on): the other study follows by position in the head, not by slice number, so a 24-slice and a
30-slice study stay level; turned off, each moves alone; turned on again, the second lines up with the first. One study
so far: it's shown alone, "The side by side opens when there are two." The full viewer (OHIF, every series from the
PACS) switches on soon. "Images as the scanners made them. Nothing here reads them; the reports are the radiologists'."
The slices here are drawn stand-ins until the PACS connects.

**Edge cases (as built):**
- S18-01: each study is named with where and when, and each pane says which slice it shows.
- S18-02: locked, studies follow by position in the head (studies with different slice counts stay level); unlocked,
  each moves alone; re-locked, they line up.
- S18-03: one study is shown alone, with no lock, and says the side by side needs two.

**Waits:** the hospital's PACS through ApneDoctors OS (DICOMweb), OHIF for the full viewer, the radiologists' reports.

### S19. Nephrology
- **The dialysis week**: sessions, as recorded by the unit.
- **Kidney test trends**, with eGFR worked out by CKD-EPI 2021.
- Clinical weights for dialysis are doctor-side only. The patient app never shows weight targets.

**Built (Porcelain, atlas S19, S19-this, S19-pre):** Dr Farhan Qureshi's "Dialysis and kidney tests" for Suresh Patel,
61, "Haemodialysis since 4 Aug · Mon, Wed, Fri · Shalby dialysis unit". Last week or this week as chips; the week as
seven columns (the day and date on top): a session as a tall frame filled in ink for its time against the 4 h
prescribed, with the time under it ("3:10"); booked ones dashed; a record not sent in `warning` with a question mark; no
session a faint dot. Tapping a session shows it as the unit recorded it: time on dialysis "of 4 h prescribed", "Stopped
early. The unit wrote: “Cramps in the last hour…”", weights before and after with what came off, pressures, who
recorded it and when, then "Dry weight you set: 66.0 kg · 12 Nov" and "Weights stay on your side. His app never shows
them." A record not sent: "Not sent by the unit yet. Nothing is filled in until the unit sends it." with Ask the unit
for it (then "Asked … It shows here when they send it."). Kidney tests: eGFR or creatinine as chips, dots joined in ink
over two years, the lab's range as a soft band on creatinine, a dashed line where dialysis started; the formula in full
under eGFR; every test with creatinine as printed with the lab's mark, and "eGFR 22 · CKD-EPI 2021, at 59", or after
dialysis started, "Not worked out: CKD-EPI isn't for people on dialysis." Not on dialysis: trends only, eGFR for every
test.

**Edge cases (as built):**
- S19-01: every session exactly as the unit recorded it, with the unit's own words when it stopped early.
- S19-02: a session the unit hasn't sent is never filled in; Ask the unit sends one request.
- S19-03: eGFR by CKD-EPI 2021 (race-free) from creatinine, his age on the day of the test and the sex on his record;
  not worked out for tests after dialysis started.
- S19-04: weights and the dry weight stay doctor-side; the dry weight is the doctor's own.

**Waits:** the dialysis unit's records through ApneDoctors OS, lab results through ABDM or the lab partner, sending the request
to the unit on the live service.

### S20. Haematology
- **Blood count trends.**
- **Transfusion planning**: units planned, cross-match requests sent to the blood bank (BB1).

**Built (Porcelain, atlas S20, S20-ready, S20-short):** Dr Nandini Rao's "Blood counts and transfusions" for Fatima
Shaikh, 34, B+, "While you were away: the blood bank received her sample at 9:40 am." Haemoglobin, platelets or WBC as
chips; seven results as dots joined in ink, each labelled, the lab's range as a soft band (labelled in the chart, "Lab's
range from 12.0" when it sits above every value), her own planning line dashed ("Your line for planning: Hb 9.0 · set 2
Oct", haemoglobin only); the latest as printed with the lab's mark ("8.3 g/dL · L"). The chart shows the values, her line
and the nearer edge of the lab's range, so values never flatten against a range far away. Transfusion plans: the next
one ("Thu 10 Dec · 2 units packed red cells · Day care, bed 4 · Planned by you") with the blood bank's cross-match steps
as they report them (request sent by you, sample received, cross-matched, units reserved, each with its time); ready, "2
units B+ reserved · bags … · held till Thu 10 Dec, 6 pm"; given ones as the day-care nurse recorded them, with bag
numbers. Short: the bank's words ("One unit of B+ is cross-matched. The second comes from the regional bank tomorrow
morning.") in a `warning`-edged card, with Move the plan to Fri 11 Dec or Reply to the blood bank; a reply moves nothing.
Plan another: what, units (1–4), which day; saved as a draft ("Draft · not sent to the blood bank") until Send the
cross-match request.

**Edge cases (as built):**
- S20-01: every count as printed with the lab's range and its own mark; her line is hers, dashed and labelled.
- S20-02: a new plan is a draft; the cross-match request goes only when she sends it.
- S20-03: the bank's steps show only as they report them; a shortfall is said in their words, and the plan moves only
  when she moves it.

**Waits:** the lab's results, the blood bank's system (BB1 in Partners) and the day-care records through ApneDoctors OS.

### S21. Oncology
- **The chemotherapy calendar**: the regimen's cycles as the doctor set them.
- **Labs due before each cycle**, from her protocol.
- **The patient's side-effect diary**: questions in the style of PRO-CTCAE (free to use under its terms), screened for
  crisis words. Severe entries reach the doctor at once.

**Built (Porcelain, atlas S21, S21-crisis, S21-done):** Dr Sameer Khanna's "Cycles, labs and her diary" for Rekha
Joshi, 52, "Your regimen: 6 cycles, every 21 days, day 1 in day care", "Next: cycle 6, Fri 18 Dec". The six cycles as
beads on a line, given ones in ink, the next ringed in Pro's colour, the rest hollow, each with its number and date (the
dates stagger onto two rows when large text would make them touch); a moved cycle says so ("Cycle 4, 6 Nov: Moved by you
from 3 Nov."). Before cycle 6: "Due 15–17 Dec", "Your protocol: within 72 hours before day 1", the three tests, and Send
her the lab slip ("Sent to her app. She picks the lab and the time."). Her diary: each answer as a card, what, her
severity and how often in PRO-CTCAE's own answer words ("Severe", "Frequently"), her note in quotes; severe and very
severe answers first, edged in `warning`, "Reached you at 6:12 am, 7 Dec", with Reply in her app. Words screened: the
entry is on top, "Her words were screened on her phone. She was shown these first:" with the numbers from the app's own
crisis screen (14416, 112), and Call her (the phone's dialler). "Asked in the style of PRO-CTCAE (US National Cancer
Institute), free to use under its terms." Every cycle done: "All 6 cycles given as you set them. No labs due."

**Edge cases (as built):**
- S21-01: the cycles are exactly as the doctor set them; a moved cycle says who moved it and from when.
- S21-02: the labs come from her protocol with their window; the slip goes to her app only when he sends it; none due
  once every cycle is given.
- S21-03: severe and very severe answers come first, newest first, each with when it reached him; the rest follow.
- S21-04: her words are screened with the same screen the app uses everywhere; the entry shows what she was shown
  first, and Call her dials her.

**Found and fixed while building it (AI-19):** the app's crisis screen missed curly apostrophes, which phone keyboards
type by default, and "end it all"; fixed on the phone and in the server's screen (see memory).

**Waits:** the patient's diary in her app (not built yet), PRO-CTCAE's terms confirmed for this use, the lab slip
through the live service, her number from her account.

### S22. Critical care
- **The bed board** with each patient's key lines.
- **Monitor alerts coming through ApneDoctors OS** (monitors connected by the hospital's device gateway, HL7).

**Built (Porcelain, atlas S22, S22-quiet, S22-off):** Dr Priyanka Menon's "ICU bed board" for ICU 2, Apollo Hospitals,
"8 beds · 6 in use"; the agent's line "While you were away: Nurse Ravi took 2 alerts. One is open." Alerts from the
monitors as rows in each monitor's own words ("SpO2 LOW 88", "PEAK PRESSURE HIGH"), with the bed, the time and the
device; open ones first, edged in `warning` with a live dot and I'm on it ("You took it at 7:40 pm. The nurse at the bed
sees that."); the taken ones below ("Taken by Nurse Ravi at 7:22 pm"). "In each monitor's own words. The alarm limits
are the monitors', as the ward set them." The beds as tiles, two a row (one a row at large text): the bed number in a
Pro circle (grey when empty), the patient and their day, support and its setting ("Oxygen by mask, 6 L/min"), the key
lines (HR, BP, SpO2) as charted, each a whole piece that never breaks at a slash, and "Charted 7:00 pm"; a bed with an
open alert carries the live dot and a `warning` edge; a line past the ward's interval says so in `warning` ("Charted
4:10 pm, 3 hours ago") under "ICU 2 charts vitals every hour." Empty beds say how ("Cleaned 6:10 pm, ready"). A bed opens
its lines and its alerts with Write the handover (S16). "Key lines as charted, with their times. Nothing here reads or
grades them." No open alerts: "No open alerts. 14 today, every one taken." Monitors not connected: "Alerts show here once
the hospital's device gateway sends them to ApneDoctors OS. Nothing is shown until then.", the board still from the chart.

**Edge cases (as built):**
- S22-01: every key line shows when it was charted; one older than two of the ward's charting intervals says how long
  ago, in `warning`, never a judgement of the value.
- S22-02: alerts are the monitors' own words and limits; open ones come first, newest first; I'm on it records who and
  when, and the bed's dot goes.
- S22-03: with the gateway not connected nothing is shown as an alert (never made up from the chart); the board stays.
- S22-04: a bed opens its lines, its alerts and the handover; an empty bed opens nothing.

**Waits:** ApneDoctors OS and the hospital's device gateway (HL7 from the monitors), the chart from the hospital's EMR, the
ward's own charting interval, an acknowledgement reaching the nurse at the bed.

### S30. Emergency
- **The triage board** in the hospital's triage scale (for example ESI), **linked to the ApneDoctors OS ER**, with ambulances on
  the way and their summaries.

**Built (Porcelain, atlas S30, S30-stale):** Dr Arjun Desai's "Emergency", "Shalby ER · from ApneDoctors OS · 10:14" with the live
dot, and the agent's line ("While you were away: ambulance 2 sent its crew's words at 10:12. Fatima Khan was re-triaged
at 10:11."). On the way: each ambulance with its unit and time ("about 6 min"), the crew's words quoted with when they
sent them, "Not triaged yet. The triage nurse decides at the door.", and Ask the desk to ready a bay ("Desk asked,
10:14"). The scale named ("Emergency Severity Index (ESI), as Shalby ER triages") with a count at each level and "In
ESI's own words" (the handbook's levels, in short, with the source). Then each level as its own section with the ER's
own time ("ESI 3 · a doctor within 30 min"): each person's name and age, where they are, when they came in and how long
ago, the triage note in the nurse's words, the level with who set it and when ("ESI 4" struck, "ESI 3 · re-triaged by
Nurse Joseph, 10:11"), seen by whom or "Not seen by a doctor yet", a wait past the ER's own time in `warning` with both
numbers ("Waiting 44 min, past Shalby's 30 for ESI 3."), and I'll see them ("You, from 10:14", Undo). Nothing is coloured
by level. "The times to a doctor are Shalby ER's own, set by the ER: at once, 10, 30, 60 and 120 minutes." "Levels are
the triage nurse's, never ours. Nothing here is coloured by level." The ER not answering: "Can't reach the ER board.
Showing it as read at 10:12; nothing new is made up.", no ambulances and nothing to take.

**Edge cases (as built):**
- S30-01: each level is the one the triage nurse set, with who and when; a re-triage shows the old level struck.
- S30-02: ambulances on the way carry the crew's words and their time; they aren't triaged until the door.
- S30-03: a wait past the ER's own time for that level shows in `warning` with both numbers; nothing is coloured by level.
- S30-04: I'll see them takes a patient for you, with Undo.
- S30-05: the ER not answering shows the board as last read with the time, and nothing to act on.

**Waits:** the ApneDoctors OS ER (triage, beds, who's seen whom) and ambulance crews' messages (108 and the hospital's own),
"I'll see them" on everyone's board, the desk's bay request.

---

## Women and children

### S8. Paediatrics
- **Growth plotted on WHO charts**: WHO standards to 5 years, then the WHO 2007 reference or the IAP 2015 charts for
  Indian children (the doctor chooses), as z-scores.
- **Vaccines due**, from the national schedule or the IAP schedule (her choice), against what's recorded.

**Built (Porcelain, atlas S8, S8-iap, S8-first):** Dr Neha Patel's "Growth and vaccines" for Myra Joshi, 1 year 6
months, girl. Weight for age or Length for age as chips; the latest measurement as the page's big number with its
z-score in Pro's pill ("9.8 kg", "z −0.4"), the standard named ("WHO Child Growth Standards (2006), girls, 0–5 years"),
then the chart: the WHO −2, 0 and +2 curves as hairlines labelled at their ends, her points in ink joined by one indigo
line, months under it. After 5 years: the WHO 2007 reference or the IAP 2015 charts, her choice (Change). Every
measurement with its z-score. Vaccines due on the National schedule (UIP, MoHFW, 16–24 months: DPT booster 1, MR dose 2,
OPV booster, Vitamin A dose 2) or IAP 2023 (15–18 months: MMR dose 2, Varicella dose 1, DTwP or DTaP booster 1, Hib
booster 1, IPV booster 1), her choice; each with its window and Not recorded yet, Mark given ("Given today ·
recorded"); "14 recorded, the last on 9 Sept."; Remind her parents. A first visit: one dot with its z-score, and
"Nothing recorded yet, so nothing can be shown as due" with Ask her parents for her card. No word anywhere says what a
z-score means; a schedule switch changes what's due, never what's recorded.

**Edge cases (as built):**
- S8-01: every measurement has its z-score on the WHO standards, the standard named; no judgement word (a test checks
  for "underweight", "normal", "stunted" and others).
- S8-02: vaccines due on the schedule she chose, against the record; Mark given records today; switching schedule never
  changes the record.
- S8-03: a first visit is one dot with its z-score; nothing shows as due until her vaccination card is added.

**Live (2026-12-28, `20261229100000_pro_tool_growth`):** in the real app S8 opens for one child from their page (PPAGE's
Your tools). It keeps only what S8 names, checked on the server: the date of birth as on their card and which WHO chart
(girls' or boys'; a child born, never a baby before birth), each measurement as she typed it (weight, length or height
with lying or standing, head circumference; at least one; ranges checked) and each dose as written on their card or
given here; a mistake is struck with her reason from the entry's own sheet and stays, marked. **The z-scores are
worked out on the phone from WHO's own LMS tables** (the WHO Child Growth Standards 2006, weekly to 13 weeks and monthly
to 5 years, from UNICEF's pygrowup 0.8.2 tables, BSD; `tool/gen_who_growth.py` writes them): read between rows by
straight lines, z = ((value ÷ M)^L − 1) ÷ (L × S), WHO's restricted rule beyond ±3 for weight, length before 2 years and
height from 2 with WHO's 0.7 cm when measured the other way (said on screen). The tables give back every SD value WHO
prints in its own files (1,670 of them, to one decimal). Each z names its table; no word says what it means. Weight,
length or height and head as chips; the latest value big with its z; the −2, 0 and +2 curves and her points; every
measurement newest first. **Vaccines:** she says once which timetable she follows (kept on the server). **IAP's 2023
timetable** (Indian Pediatrics, 15 Feb 2024; 61:113–125, Table I, its Age and Vaccine columns as printed, checked row by
row against the published PDF; `features/pro/iap_2023.dart`) shows the rows begun on the latest day for this child, a
range still open and the next, each with its day for them, and the whole timetable; its comments and footnotes are
read in the source; **nothing is matched to the doses recorded, and nothing says overdue or missed.** **The national
schedule switches on soon:** NHM's immunization page links its current copy on www.mohfw-dohfw.gov.in, not reachable
here yet. A paediatrician on the panel reads both before release. Every dose recorded stays as written, and **Ask for
the vaccination card** sends her words to that child's conversation with her, through
whoever manages them, once in three days (`pro_tool_note`). After 5 years the WHO 2007 reference and IAP 2015 charts
switch on soon. GR-01 … GR-08 and S8-04 … S8-08 in `edge-cases.md`.

**Checked against WHO's by-day tables** (WHO's `anthro` 1.1.0 on CRAN, GPL-3, so used only to measure, never shipped):
reading between WHO's monthly rows stays under 0.04 z on every day to 5 years for head, length and height, and for
weight from day 6; days 1–5 of a weight differ by up to 0.14, and S8 says so on those measurements.

**Waits:** the national schedule's current official copy, a paediatrician's reading of both timetables before release,
the WHO 2007 and IAP 2015 charts after 5 years, the CDSCO check.

### S9. OB-GYN
- **Visits, scans and tests on one line** (the pregnancy line), from her plan.
- **Missed visits flagged.**
- **The law, built in:** under the PCPNDT Act, **no tool ever records or shows the baby's sex.** Ultrasound centres
  file Form F (I2).

**Built (Porcelain, atlas S9):** Dr Farah Khan's "Pregnancy line" for Sneha Desai, 28: "26 weeks today", from the dating
scan on 4 Aug, due date 16 March. Forty week beads in two rows of twenty with week numbers (1, 10, 20; 21, 30, 40):
past weeks small and muted, today the Now dot, every stop on her plan a bigger bead (done in ink, to come as a ring,
missed in `warning`). A missed visit leads the page: "Missed · week 24", "Was 24 Nov. Reminded 25 Nov and 1 Dec; not
booked yet.", Remind or Book (a free token offered, she chooses). Then her plan, set 18 Aug, every stop at its week
(dating scan, first visit with bloods, NT scan, visits, anomaly scan, the glucose test in its 24–28 week window, growth
scan) with when it happened or is due and what was filed. The law on the page: "Under the PCPNDT Act no tool here
records or shows the baby's sex. There is no field for it, on any scan." Results as filed; no word says what one means.

**Edge cases (as built):**
- S9-01: every visit, scan and test from her plan sits on the line at its week, with what was filed.
- S9-02: a missed visit is flagged first, with what the agent already did and Remind or Book.
- S9-03: no tool records or shows the baby's sex; the page says so and no field or word exists for it (a test checks).

**Live (2026-12-28, `20261229110000_pro_tool_pregnancy`, PG-01–PG-07):** S9 opens for one patient from her page
(PPAGE's Your tools). She dates the pregnancy once, from the first day of the last period (the due date by Naegele's
rule, + 280 days, hers to move for a cycle) or a dating scan (the due date as it gave it); the weeks are worked out on the
phone, **40 weeks less the days to the due date**, the formula named under the beads. Her plan is hers: each stop a
visit, a scan or a test at a week or a window of weeks (4 to 42), in her words, starting at the coming week; marked done
on its day with what was filed, as filed; a mistake struck from the stop's own sheet with her reason. A stop past its
weeks and not marked done comes first, as **"Past its weeks, not marked done"** (never "missed": the tool only knows
what she marked), with when she last wrote and **Remind** or **Offer a time** (one of her own free tokens; nothing held),
her words to the patient's conversation with her, once in three days. **Close this line** asks first and asks no reason;
a new line starts clean. **No field for the baby's sex, and words that would tell it are refused** in a stop's words and
in what was filed, on the phone and on the server (`private.tells_sex`, the same check as imaging's).

**Edge cases (live):** S9-01–S9-06 and PG-01–PG-07 in `edge-cases.md`.

**Waits:** the ultrasound centre's report through ApneDoctors OS and Form F (I2), a visit marked done by itself from a
seen visit, reminders by push, an obstetrician's review of the plan's stops before release.

---

## Senses and skin

### S25. ENT
- **Hearing tests imported and compared** (audiograms overlaid, left and right).

**Built (Porcelain, atlas S25, S25-compare, S25-one):** Dr Rakesh Iyer's "Hearing tests" for Neha Kapoor, 34, "2
hearing tests", and the agent's line ("While you were away: her test of 2 Dec came in from Shalby Audiology's
audiometer. It's laid over her test of 12 Mar."). Both ears, Right over time, Left over time as chips. The audiogram as
audiologists draw it: 250 Hz to 8 kHz across the top, dB HL from -10 at the top to 120 at the foot, the right ear's O
on a solid ink line, the left ear's X dashed; over time, the older test muted under the newer in that ear's own style. A
screen reader hears every threshold. Thresholds in dB HL per frequency, R and L, or both dates with the change as a
signed number ("+15 dB", "same"); a frequency not tested is a gap in the line, "not tested" in `warning`, and "8 kHz
wasn't tested on 12 Mar.", never filled in. The four-frequency average per test and ear ("2 Dec: right 25 dB HL, left 35
dB HL"), "The mean of 0.5, 1, 2 and 4 kHz, rounded to the nearest dB, as the WHO World report on hearing (2021) averages
it." with no grade. "Imported from Shalby Audiology, 2 Dec, 11:20 am. Air conduction, as the audiometer measured it.
Bone conduction and speech scores are in the report." "Thresholds as measured. Changes are numbers, never a verdict."
One test: "One test so far. The next one lands over this one, so you can compare."

**Edge cases (as built):**
- S25-01: thresholds exactly as the audiometer sent them, right O solid and left X dashed, the chart heard in words.
- S25-02: one ear over time shows the older test muted under the newer; each change is a signed number or "same".
- S25-03: a frequency not tested breaks the line and is said in `warning`; it is never compared or filled in.
- S25-04: the four-frequency average is worked out and named with its source; none when one of its four is missing; no
  grade or band.
- S25-05: with one test there is nothing to compare, and it says so.

**Waits:** the audiometer's export through ApneDoctors OS (its file format per maker), bone conduction and speech scores drawn,
masking marks, the report itself to open.

### S26. Ophthalmology
- **Vision (Snellen or logMAR) and eye pressure trends for each eye.**
- **Images** (fundus, OCT) from devices as DICOM.

**Built (Porcelain, atlas S26, S26-logmar, S26-first):** Dr Meera Shah's "Eyes" for Sushila Pandya, 63, "5 visits since
Jan", and the agent's line ("While you were away: the right eye's OCT of 2 Dec came in from the device. Today's left
pressure, 23, is over the target you set for it, 16."). As recorded or logMAR as chips; logMAR says how it is worked out
("logMAR is log10 of the Snellen fraction turned over: 6/12 is log10(12 ÷ 6) = 0.30."). Each eye in its own column (OD,
OS; one under the other on a narrow phone or at large text): vision with glasses big with its date and a small line over
the five visits, every value in words under it; pressure in mmHg big with how it was taken, its small line with the
target she set for that eye dashed ("Dashed: your target for this eye, 16 or under, set 6 Jan."), a reading taken another
way drawn hollow and said ("9 Sep was non-contact, not Goldmann: drawn hollow."); no reading is coloured by the target.
Images: fundus and OCT tiles as the devices sent them; one opens in a sheet beside the earlier one of its kind ("From
Topcon TRC-NW8, as DICOM, 2 Dec", "Beside it: 14 Jun"); one not sent yet is a dashed tile in `warning` ("OCT, 2 Dec: the
device hasn't sent it yet"). "Readings as taken. The target lines are yours; nothing here grades a reading." A first
visit: "First visit. Trends start with the next one.", the target in words, today's images only.

**Edge cases (as built):**
- S26-01: vision shows as recorded; logMAR is worked out from it by the standard formula, which is named.
- S26-02: a pressure taken by another method is drawn hollow and said in words, never mixed in silently.
- S26-03: each eye's target line is the one she set, labelled as hers with its date; no reading is coloured by it.
- S26-04: an image the device hasn't sent is said in `warning`; a sent one opens beside the earlier one of its kind.
- S26-05: a first visit has no trend, and it says so.

**Waits:** the devices' DICOM through ApneDoctors OS (fundus cameras, OCT, the tonometer), the real images in a viewer, visual
fields, refraction.

### S31. Dermatology
- **Body map pins**, each with a photo series as **a photo timeline** (dermoscopy images where taken).

**Built (Porcelain, atlas S31, S31-back, S31-none):** Dr Farah Siddiqui's "Skin" for Nikhil Rao, 34, "3 pins", the agent's
line ("While you were away: he sent a photo of pin 1 from his phone on 6 Dec. It's on its timeline, marked as his.") and
"His yes for photos at this visit: 10:40, for his record and his doctors only." The body in riso, Front or Back, with
numbered pins (the chosen one filled), "As he faces you: his left is on your right." or "His back, as you see it.", a pin
tapped on the map or picked from the list. Pins: each number, its place in her words, its side and how many photos. The
chosen pin's timeline in date order: each photo with how it was taken ("Dermatoscope, in clinic", "Clinic camera", "His
phone, sent from home"), a Dermoscopy pill where it was, "Your measure: 4 mm" only where she measured; Add today's photo.
First and latest side by side with dates and how each was taken, "From his phone: light and distance aren't the
clinic's." when one is, "Side by side only: no score and no measure of change." Add a pin: "Tap the map where it is.",
then "Where is pin 4? In your words". "Sizes only as you measured them. Nothing is measured from a photo." No pins: "No
pins yet. Add one where you want to follow a spot over time."

**Edge cases (as built):**
- S31-01: each pin is a place she set, numbered and named in her words, on the side it's on; the front view puts his left
  on her right.
- S31-02: each pin's photos are in date order with how they were taken; dermoscopy is marked.
- S31-03: the first and latest sit side by side; a photo from his phone says so; no score or word about change.
- S31-04: a size shows only as she measured it; nothing is measured from a photo.
- S31-05: a new pin goes only where she taps the map, named in her words.

**Waits:** the camera and the dermatoscope's images, his photos sent from his phone (with his yes), the private
`records` bucket.

---

## Mind

### S32. Psychiatry
- **Questionnaires the patient filled in**: PHQ-9 and GAD-7 (free to use), **scored over time**.
- **A safety rule:** an answer above zero on PHQ-9's item 9 (thoughts of self-harm) **alerts the doctor at once** and
  shows the patient the crisis screen with Tele-MANAS.
- **Locked private notes**: a separate lock, encrypted so only she can open them (the Mental Healthcare Act 2017 gives
  the right to confidentiality).

**Built (Porcelain, atlas S32, S32-item9, S32-notes):** Dr Ritu Malhotra's "Psychiatry" for Kabir Shah, 29, "seeing you
at 11:00", and the agent's line ("While you were away: he filled in PHQ-9 and GAD-7 at 9:12, the morning of his visit.").
Each scale over time: his scores as dots joined on the scale's own range (0 to 27, 0 to 21), one ink for every point,
today ringed, a gap where one wasn't scored; under it each date's score ("9 of 27", "Not scored: item 5 left blank" in
`warning`); Today's answers (each item with his answer in the scale's words, "Several days · 1", and its source); "In
PHQ-9's own words" (the authors' cut-offs, "They aren't a diagnosis; you decide.", and "Today's 9 is in its 5–9 mild
band."). "Scored as the scales say: each answer 0 to 3, added up. One left blank isn't scored. Nothing here is coloured
by score." Ask him before each visit (her switch; "Item 9 above zero always reaches you at once."). Item 9 above zero: an
SOS-soft band at the top, "PHQ-9 item 9 above zero today", "His answer: "Several days", at 9:12.", "It reached you the
moment he answered. He was shown the crisis screen at once: Tele-MANAS 14416 and 112, one tap each.", Call him, and Mark
as seen ("Seen by you, 10:14. Kept with the alert."; the band stays); in today's answers, item 9 sits on SOS-soft. Private
notes: "Locked with your own key", "Not in his brief or his records, and the assistant can't read them. Only you can open
them.", Open with your fingerprint; open, her notes by date, Add a note, Lock now; "Kept private under the Mental
Healthcare Act 2017 (section 23, confidentiality)."

**Edge cases (as built):**
- S32-01: each score is his answers added up as the scale says (0 to 3 each), with the scale's source; one with an
  answer left blank isn't scored, and says which.
- S32-02: PHQ-9's item 9 above zero alerts her at once, at the top, with when he answered and what he was shown; it stays
  until she marks it seen, kept with the time, and never goes away silently.
- S32-03: the scale's own cut-off words appear only in its sheet, labelled as its own; nothing is coloured by score.
- S32-04: private notes open only with her own lock and lock again; never in the brief, his records or the assistant.
- S32-05: asking him before each visit is her switch.

**Waits:** the questionnaires sent to his app the evening before, the alert's push to her phone, calls from Pro, the
phone's own lock and her key for the notes.

### S41. Clinical psychology
- **Encrypted session notes** (her own key). **No prescribing**: no pad.
- Registration with RCI.

**Built (Porcelain, atlas S41, S41-open, S41-key):** Ira Banerjee's "Therapy notes" for Tanvi Joshi, 24, and the agent's
line ("While you were away: she moved Thursday's session to Friday, 5 pm, at 8:30. Your notes stayed locked; the
assistant never reads them."). Sessions: "Encrypted on this phone with your key before they're saved. Nobody else can
read them: not ApneDoctors, not the clinic, not the assistant."; each session by number and date, "Locked" with a lock
until Open with your key; opened, her own words for each, "Open until 10:19. They lock again after 5 minutes, or when you
leave.", Write today's note (Save and lock: "Saved 10:14, locked with your key.") and Lock now. Medicines: "No pad here.
Psychologists don't prescribe. If a medicine might help, a psychiatrist decides.", Refer to a psychiatrist (her words for
Dr Rajiv Menon; "Asked her at 10:14. It goes to Dr Rajiv Menon only when she says yes."). "She sees her session times,
never your notes. If she asks for her records, what you share is yours to decide, as the Mental Healthcare Act 2017
(section 25) allows." The first time: Set up your key ("Your key is this phone's own lock: your face, fingerprint or
PIN."), the recovery code once as two rows of two groups, "Write it down somewhere safe: it's the only way back to your
notes on a new phone. We never see it and can't recover it. Lose both and the notes are gone.", I've written it down
("Your key is set. Every note from now on is locked with it."). Signed with "RCI CRR A28417, checked with RCI's register
on 1 Dec."

**Edge cases (as built):**
- S41-01: notes are encrypted on her phone with her key before they're saved; nobody else can read them, and the
  assistant never reads them.
- S41-02: notes stay locked until she opens them with her key, lock again after 5 minutes or when she leaves, and Lock
  now locks them at once; writing a note needs them open.
- S41-03: there is no pad; a medicine question becomes a referral to a psychiatrist in her words, sent only with the
  patient's yes.
- S41-04: the recovery code is shown once and never kept by us; losing both the phone's lock and the code loses the
  notes, and it says so before she starts.
- S41-05: her RCI registration goes with the notes; the patient sees session times, never notes, and records shared on
  request are hers to decide, as the Act allows.

**Waits:** the real encryption (a key in the Keychain or Keystore behind the phone's lock, notes encrypted before they
leave the phone), the recovery code's real use on a new phone, RCI's register checked by a person until it can be read,
the patient's app.

---

## Recovery and movement

### S33. Rehab
- **Scores for what the patient can do**: the Barthel Index. The FIM only with a licence.

**Built (Porcelain, atlas S33, S33-done):** Dr Vivek Nair's "Rehab" for Lata Joshi, 67, "in rehab since 14 Nov", the
agent's line ("While you were away: Arun Pillai (physiotherapy) scored 3 items at 9:40 and Nurse Joseph 2 at 7:15. 5 wait
for you."). The Barthel Index over time: each saved total as a dot on 0 to 100, joined, one ink, today ringed once
saved; its source ("Barthel Index: Mahoney and Barthel, 1965, as used in rehabilitation. Its words, its points.").
Today: "As the index asks: score what she does, not what she could do.", then the ten items, each with its level in the
index's words, its points ("10 of 15") and who scored it when ("Arun Pillai, 9:40"), or "Not scored yet" in `warning`; an
item tapped opens its levels in the index's words to choose one. Until all ten are in: "5 still to score. The total comes
when all ten are in." (`warning`); then "75 of 100" and Save today's score ("Saved, 10:14. Added to her line."). "Each
level is chosen by the person who saw her do it. The total is the points added up; nothing here is coloured by score."
The FIM: "The FIM needs a licence from its owner. It switches on once Shalby has one." At large text an item's points sit
under its name; the line's dates that would touch are left out (the last always kept; a screen reader hears them all).

**Edge cases (as built):**
- S33-01: each item's level is chosen by a person in the index's own words, with who and when.
- S33-02: the total comes only once all ten items are scored, then is added to her line when saved.
- S33-03: the index's own rule is on the page: what she does, not what she could do.
- S33-04: the FIM is offered only with its owner's licence, and says so.
- S33-05: an item not scored yet shows in `warning`; nothing is guessed or carried over.

**Waits:** the scores the team enters on their own phones (physiotherapy, nursing), the hospital's FIM licence, and
MedChi's permission (the Barthel Index's copyright holder allows free non-commercial use with its citation; a commercial
app asks first).

### S34. Sports medicine
- **Return to play, stage by stage**: the stages the doctor sets (for concussion, following the international consensus
  stages). Each stage is cleared by her.

**Built (Porcelain, atlas S34, S34-back):** Dr Sameer Khan's "Return to play" for Aditya Rao, 19, football, and the
agent's line ("While you were away: he logged stage 4 at 18:10 yesterday and 8:30 today."). The six stages as beads on a
thread: cleared ones ink with a tick ("Cleared by you, 7 Dec, 10:00"), the stage now with the Now dot ("Since 7 Dec, 10:00
· 24 hours", what the stage is in the consensus's words, his words from it as he wrote them with when), stages to come
hollow. Clear stage 4; sooner than 24 hours asks "It's been 0 hours. The consensus asks at least 24 hours a step. Clear it
anyway?" with Clear or Wait. Stage 5 is "Clear for full contact": her medical clearance signed with her registration
("Signed by you for full contact."). "Stages you set on 1 Dec: the Amsterdam 2022 consensus's six steps, in its words.",
"In the consensus's own words" (each step and its source, Patricios and others, BJSM 2023). Tell his coach when you clear a
stage ("Only the stage, never his words. He said yes on 1 Dec."). His words that it came back: on a warning ground with
"Reached you at 8:31. He was told to stop and rest, and that you'd been told.", then Back to stage 3 (the stage starts
again from 10:14, "Back at stage 3 from 10:14, by you.") or Keep him at stage 4 ("Kept at stage 4 by you, 10:14.");
nothing moves him for her.

**Edge cases (as built):**
- S34-01: each stage is the one she set, in its source's words, and only she clears it, with when.
- S34-02: a stage cleared sooner than the consensus's 24 hours asks her first and never refuses; going back starts the
  stage's clock again.
- S34-03: full contact practice needs her signed clearance.
- S34-04: his words are shown as he wrote them; words that symptoms came back are put to her (back a stage or keep him),
  never acted on for her and never read for meaning.
- S34-05: his coach sees only the stage, with his yes, and only while her switch is on.

**Waits:** his logs from his own app, his coach's view (the coach's own app or a link), other stage sets she writes
herself.

### S40. Physiotherapy
- **A home exercise plan with videos** from our exercise library, reviewed by physiotherapists.
- **Whether the patient is doing it**: their ticks.
- **No streaks.**

**Built (Porcelain, atlas S40, S40-new):** Arun Pillai's "Home exercises" for Ramesh Kulkarni, 56, "Referred by Dr Vikram
Shah (orthopaedics), 20 Nov.", and the agent's line ("While you were away: he ticked this morning's set at 7:40 and wrote
a line for you."; a new plan: "Dr Vikram Shah asked at 9:15 for a home plan for him."). His week: a bead per morning and
evening over seven days, ink where he ticked, an open ring where he didn't, a faint ring for later today; "His ticks, as
he marked them. No streaks here, and nothing said about days without one." His words, dated, "as he wrote them. Nothing
here reads them for meaning." The plan: "From the exercise library. Each one's steps are reviewed by physiotherapists.
Videos switch on soon; the steps are in words for now."; each exercise as a video card (a lilac tile with a play mark),
its name and her amount ("3 sets of 10 · morning and evening") or "Set sets, reps and when" in `warning`; tapped, its
steps in words, sets and reps with − and +, when as chips, Done; Add from the library; Send the plan to him ("Sent 10:14.",
"He sees it in his app, with each exercise's steps and his ticks."); changed after sending: "Changed since you sent it.
Send it again so he sees this plan." A new plan: "No exercises yet. Add them from the library; the sets, reps and when are
yours."

**Edge cases (as built):**
- S40-01: exercises come only from the library; sets, reps and when are hers, nothing filled in, and sending waits until
  every line has them.
- S40-02: his ticks are shown as he marked them, as beads; no streaks, no days-in-a-row, nothing said about days without
  a tick.
- S40-03: his words are kept as he wrote them, never read for meaning.
- S40-04: he sees the plan only once she sends it; a change after sending says so and asks to send again.
- S40-05: the library's videos switch on soon, said on the plan and in each exercise; the steps are in words until then.
  Every library line is marked for a physiotherapist's review before release (`physioReview`).

**Waits:** the exercise library filmed and reviewed by physiotherapists, his ticks and words from his own app, sending to
his app, her registration (physiotherapists come under the National Commission for Allied and Healthcare Professions Act
2021).

---

## Diagnostics

### S35. Radiology
- **Dictation to report**, with **templates** (RSNA's RadReport, free).
- **Comparison with earlier scans** (OHIF's layouts).
- **Critical findings** go through the same chain as critical lab values.

**Built (Porcelain, atlas S35, S35-critical, S35-signed):** Dr Pooja Bhatt's "Report" for Mahesh Gupta, 58, "CT chest,
no contrast", and the agent's line ("While you were away: the scanner sent his CT at 9:52. His CT from 14 Jun was found
and put beside it; the request and the technique are filled in from where they came."). His scans: side by side (today
and 14 Jun) or today only, Back a slice and Next slice ("Slice 112 of 240"), Slices move together (her switch), drawn as
stand-ins ("the real images open from the hospital's PACS"). The report on RadReport's CT chest template (RSNA, free to
use): each part with its check bead, its words and where they came from ("From Dr Anjali Mehta's request", "Found by
ApneDoctors in his records", "From the scanner", "Your words, dictated at 10:02"); Impression "Still to say" in `warning`.
Dictate ("Listening… tap to stop") lands her words in that part as said, "Written as you said it. Check it before you
sign."; Type it. "2 parts to check before you sign." until every part is checked and the impression said, then Sign the
report ("Signed 10:22. Sent to Dr Anjali Mehta and to his records."). Mark a critical finding: her words, then "Send
through the critical chain": an SOS-soft band at the top with her words quoted, "Shalby's critical chain, the same as for
critical lab values", Dr Anjali Mehta (who asked for the scan) "Called 10:14 · waiting for her read-back", her deputy and
the head of medicine "only if there's no read-back", "Shalby's own times: a read-back within 15 minutes, then the next
person.", and She read it back ("Read back by Dr Anjali Mehta, 10:14.").

**Edge cases (as built):**
- S35-01: each part of the template says where its words came from; she checks each one.
- S35-02: her dictation lands in the part she chose, as she said it, unchecked; nothing is written for her.
- S35-03: the earlier scan sits beside today's; slices move together or apart, by her switch.
- S35-04: a critical finding goes only when she marks it, in her words, through the hospital's own chain and times,
  and stays until it's read back.
- S35-05: signing waits for every part checked and an impression said.

**Waits:** the hospital's PACS and a DICOM viewer (OHIF), speech to text on a private endpoint, RadReport's templates
loaded by their IDs, the critical chain's calls and read-backs through ApneDoctors OS.

### S36. Pathology
- **A sign-off queue.**
- **Results flagged when they jump from last time**: delta checks, with thresholds set by the lab director.

**Built (Porcelain, atlas S36, S36-empty):** Dr Neha Joshi's "Sign-off", "Shalby Lab · 4 waiting for you", and the agent's
line ("While you were away: 4 reports came off the analysers since 8:30. 2 have a jump from last time, so they're
first."). Waiting for you: "Jumps from last time first, then oldest first.", each report's person, panel and when it
arrived, with "1 jump from last time" in `warning`. The open report: who verified it at the bench and when, "Values as the
analyser gave them, with the lab's own ranges and marks.", each value with its unit, the lab's mark ("L", "H") and "The
lab's range: 13.0–17.0", or "Last time: 6.9, 3 days ago"; a jump on a `warning` ground with both numbers and the rule
("Down 3.3 g/dL from 11.4, 3 days ago. The lab's delta check: 2.0 within 7 days."), then I've checked it ("Checked by you,
10:14.") or Ask the bench to rerun ("Rerun asked, 10:14. Signing waits for it."). "1 jump to look at before you sign."
until each is looked at, then Sign and release ("Released 10:14 to the doctor who asked, and to Mahesh Gupta's records.")
and the next report opens. The lab's delta checks: each rule, "Set by Dr Suresh Kulkarni, lab director, 1 Oct 2026. Only
the lab director changes these." Nothing waiting: "Nothing waiting for you. New reports land here as they come off the
analysers."

**Edge cases (as built):**
- S36-01: reports with a jump from last time come first, then the oldest; the order is said on the page.
- S36-02: a jump is only the lab director's own delta check (an amount or a percentage within so many days), said with
  both values, when, and the rule; no rule, no earlier result inside its days, or a change within it: no flag.
- S36-03: every value is as the analyser gave it, with the lab's own range and mark; nothing is coloured by value.
- S36-04: she checks a jump or asks the bench to rerun; signing waits for every jump looked at and any rerun back.
- S36-05: nothing to sign is said plainly.

**Waits:** the analysers' results and earlier results through the lab's LIS, the bench's rerun request and its result,
releasing to the doctor who asked and the patient's records, the director's screen to set the checks.

---

## Teeth, eyes and AYUSH

### S37. Dentistry
- **A tooth chart** (FDI numbering), **a treatment plan** per tooth and **an estimate** from her fees.

**Built (Porcelain, atlas S37, S37-sent):** Dr Rhea Kapoor's "Teeth" for Nikita Sharma, 26, and the agent's line ("While
you were away: she asked at 8:12 what her treatment will cost. The estimate below answers it once you send it."). The
chart: both arches as she faces the patient, 32 teeth as ink outlines with their FDI numbers outside the arch, a lilac
print where something is planned, mint where it's done, dashes where a tooth was removed before, a ring round the chosen
tooth; "As you face her: her right is on your left. FDI numbers.", and a key. The chosen tooth ("Tooth 36 · lower left
first molar"): its rows ("36 · Root canal treatment", "₹6,500 · planned", a cross to remove), "Removed before, 2021"
where so, "Nothing planned for this tooth.", Add to tooth 36 (her fee list, "From your fee list, set 1 Nov."). The plan:
every row, done ones with their date ("₹1,800 · done 2 Dec"), Add for the whole mouth; the estimate ("₹16,000", "An
estimate from your fees, not the bill. The bill is what's done."); Send the plan and estimate to her ("Sent 10:14. Nothing
starts until she says yes in her app."); changed after sending: "Changed since you sent it. Send it again for her yes."

**Edge cases (as built):**
- S37-01: teeth carry their FDI numbers, drawn as she faces the patient (the patient's right on her left); a tooth
  removed before is dashed and says so.
- S37-02: a plan row is a treatment from her own fee list, for one tooth or the whole mouth, only when she adds it.
- S37-03: the estimate is her fees for what's planned, added up (Indian grouping), said as an estimate, not the bill.
- S37-04: nothing starts until the patient says yes; a plan changed after sending says so and asks to send again.
- S37-05: done rows keep their date and can't be removed.

**Waits:** her fee list in her practice settings, the patient's yes in her app, the X-rays beside each tooth, the bill
from what's done (Razorpay).

### S42. Optometry
- **Refraction becomes a glasses prescription**: sphere, cylinder, axis, add, and pupil distance.
- **Sent to the optician** (O1) with the patient's yes.

**Built (Porcelain, atlas S42, S42-sent):** Ms Kavya Iyer's "Refraction" for Arjun Mehta, 47, and the agent's line ("While
you were away: he asked at 9:05 whether his new glasses prescription is ready."). "Measured at 10:02. Check each value,
then sign." Each eye: sphere, cylinder and axis (in degrees), each with − and + (one adjustable control for a screen
reader) and last time's value beside it ("Last, 12 Oct 2025: −1.50"); both eyes: add and pupil distance; "Sphere and
cylinder in 0.25 dioptre steps, written in minus cylinder. Axis 1 to 180 degrees." No cylinder: "Axis: none without a
cylinder." A new cylinder: the axis says "Set it" in `warning` and "Still to set: the right eye's axis." until she sets
it. The glasses prescription in its written form ("Right −1.75 / −0.50 × 180", "+0.50 DS", "Add +1.25 · PD 63 mm"); "In
plus cylinder, by transposition: sphere plus cylinder, the cylinder's sign changed, the axis turned 90 degrees." with
each eye; "For reading: sphere plus add." with each eye. Sign the prescription ("Signed 10:14 with your registration.
His copy is in his records."; then "A signed prescription doesn't change. Write a new one if it must."). To an
optician: "He picks; you ask. Nothing goes without his yes.", two opticians or "He'll take his copy himself", Ask him to
send it ("Asked him at 10:14. It goes to Clear Vision Opticians only when he says yes."), and when he does: "He said yes
at 10:20. Sent to Clear Vision Opticians. They see this prescription, nothing else."

**Edge cases (as built):**
- S42-01: every value in its standard steps (sphere and cylinder 0.25 dioptres, axis 1 to 180 degrees, PD 0.5 mm); a
  cylinder needs an axis, none is chosen for her, and signing waits for it.
- S42-02: written in minus cylinder as measured; the plus-cylinder form by transposition, with the rule named.
- S42-03: the reading power is sphere plus add, worked out and named; the add is hers.
- S42-04: a signed prescription doesn't change; his copy is his; it goes to an optician only with his yes, to the one he
  picks, and the optician sees that prescription only.
- S42-05: last time's values sit beside each, with their date, as numbers only.

**Waits:** the optician's side (O1), his yes in his app, her registration (optometrists come under the National
Commission for Allied and Healthcare Professions Act 2021; its state councils' registers), an autorefractor or phoropter
sending its readings.

### S38. Ayurveda
- **Prakriti** assessment with a published questionnaire she chooses.
- **A pad that prescribes from Ayurveda only**: classical formulations, coded with the Ministry of AYUSH's NAMASTE
  terms. Never an allopathic medicine.

**Said honestly, a correction to the line above:** NAMASTE (the Ministry of Ayush's National AYUSH Morbidity and
Standardized Terminologies Electronic portal) codes Ayurveda *diagnosis* terms, not formulations. So the pad names
formulations as the Ayurvedic Formulary of India has them, and NAMASTE's codes go on the vaidya's own Ayurveda terms; no
code is made up.

**Built (Porcelain, atlas S38, S38-signed):** Vaidya Anand Kulkarni's "Ayurveda" for Meera Pillai, 35, and the agent's line
("While you were away: she answered the Prakriti questionnaire at 8:40, all 20 questions."). Prakriti: "Prakriti
Parikshan, Ministry of Ayush (2024): the questionnaire you chose.", her answers per dosha ("Vata 7 of 20", "Pitta 9 of
20", "Kapha 4 of 20") as plain ink bars, "Her answers, added up as the questionnaire says: each answer counts towards one
dosha."; "Her Prakriti, as you record it" as chips the vaidya picks, "Not recorded yet. It's yours to say, not the
questionnaire's." in `warning` until then. The pad: "From the Ayurvedic Formulary of India. This pad writes from Ayurveda
only.", each formulation with the vaidya's own words ("3 g at bedtime, with warm water, for 30 days.") or "Write how
much, when, with what, and for how long" in `warning`; Add a formulation (the list, or "Not in the list? Type its name";
anything not in the formulary: "“Paracetamol 500” isn't in the Ayurvedic Formulary of India. This pad writes from
Ayurveda only."); "1 line still needs your words." until each has them, then Sign the prescription ("Signed 10:14 with
your registration. Sent to her app and her records."). NAMASTE codes switch on soon.

**Edge cases (as built):**
- S38-01: her answers are added up as the questionnaire she chose says, with its name and source; no weighting of ours.
- S38-02: the Prakriti recorded is the vaidya's own choice, never computed from the counts.
- S38-03: the pad writes only formulations in the Ayurvedic Formulary of India; anything else, an allopathic medicine
  included, is refused in words and never added.
- S38-04: every line is in the vaidya's own words; nothing is filled in; signing waits for each line.
- S38-05: NAMASTE's codes for her Ayurveda terms switch on soon, and say so.

**Waits:** the questionnaire's own text and scoring loaded as published (with the Ministry's terms of use), the
formulary's full list, NAMASTE's terms, the vaidya's registration (NCISM's central register), the patient's app.

### S39. Homoeopathy
- **Case notes and a potency log**, **from homoeopathy only**.

**Built (Porcelain, atlas S39, S39-signed):** Dr Farida Shaikh's "Homoeopathy" for Rajiv Menon, 41, and the agent's line
("While you were away: he wrote at 7:50 how the last two weeks went."). Case notes in her words by section (In his words,
quoted as his; Mind; Generals; Modalities), "Your case notes, taken 12 Oct, added to on 26 Oct.", each tapped to change.
The potency log by date: the remedy, its potency in an ink ring ("30C"), her dose words ("2 pills at night for 7 days."),
then "His words, 26 Oct" and what he wrote, "His words, as he wrote them. Nothing here reads them for meaning." Today's
remedy: "From the Homoeopathic Pharmacopoeia of India. This pad writes from homoeopathy only.", the remedy (a list, or
typed; anything else: "“Amoxicillin” isn't in the Homoeopathic Pharmacopoeia of India. This pad writes from homoeopathy
only."), "Given before: 30C on 12 Oct, 200C on 26 Oct.", "Potency, yours to pick" as chips with none chosen, "How he takes
it, in your words"; "Still to add: a potency, your words for how he takes it." until all three are in, then Sign today's
remedy ("Signed 10:14 with your registration. Added to his potency log and sent to his app.").

**Edge cases (as built):**
- S39-01: case notes are hers, in her words, by section; his own words are quoted as his.
- S39-02: the potency log keeps each remedy, potency and her dose words by date, and his words after as he wrote them,
  never read for meaning.
- S39-03: only remedies in the Homoeopathic Pharmacopoeia of India; anything else, an allopathic medicine included, is
  refused in words.
- S39-04: the potency is hers to pick, none chosen for her; signing waits for a remedy, a potency and her own words.
- S39-05: a remedy given before shows its earlier potencies and dates beside it.

**Waits:** the pharmacopoeia's full list, his words from his own app, her registration (the National Commission for
Homoeopathy's register), the patient's app.

---

## Where this part stands

**On the live server (2026-12-28):** one store for every tool (`20261229090000_pro_tools`): which tools each specialty
starts with (the catalogue, S4–S42), her own choices (S3), what each tool keeps about her own patients
(`pro_tool_entries`, `pro_tool_add`, `pro_tool_strike`: only her own patients, only someone seen or in her day, each
tool's own fields checked on the server, a mistake struck with her reason and kept), how a tool is set up for her
(`pro_tool_prefs_set`). Each tool adds its own fields in its own migration as it opens, so nothing is kept that a tool
doesn't name. Live now: **S7**, **S8** and **S9**. The others say "switches on soon" on S3 and are not opened in the real
app.

All 39 sets are **new**. Order of building, by how many doctors each serves first:
1. general medicine, paediatrics, OB-GYN, dentistry
2. dermatology, ENT, ophthalmology, orthopaedics
3. psychiatry and psychology, physiotherapy, cardiology, endocrinology
4. the rest

**Needs:**
- a drug database (S10)
- device and lab integrations (S11, S12, S15, S22, S25, S26)
- DICOM viewing (S18, S26, S35)
- ApneDoctors OS (S16, S22, S30)
- a regulatory check (CDSCO) of each calculator
- a doctor from each specialty to review its tool before release
