# In the room and after, and the doctor's pad (build spec)

Follows the canvas rows **In the room and after** (V11–V21), **the prescription pad** (P12–P25) and V5 (the sharing
ask) from **The visit day**, and the plan doc's journey: "In the room: the doctor sees your answers as one summary. Your
plan arrives live as they write it. After: medicines drop into your day … Next morning: how's the fever? Any worry goes
to the same doctor." Audit: [`../canvas-audit.md`](../canvas-audit.md). The look is the one system.

**The rule that never bends (the canvas's own):** every medicine and dose comes from the doctor. The app writes down,
phrases, checks and sends. It never suggests a medicine, never fills a dose, never adds advice of its own. "Repeat last"
and templates copy the doctor's own earlier lines, and each copied line must be checked again before signing.

## The patient

**V5 · sharing for today** (after checking in): "Dr Rao would like to prepare." What: the allergies and what a doctor
told you, from your emergency card. Why: so the doctor knows before you sit down. How long: today's visit only, then
it ends. Nothing pre-ticked: **Share for today** / **Not this time**. "Saying no never changes your place or your care."

**V11 · in the room** (the doctor started the consult): a dark, quiet screen, the a with its eyes closed, the minutes
since the consult began, **Show Dr Rao my words** (what you wrote when booking, full screen). No recording: "take notes
for me" waits for the doctor's OK and a real transcriber.

**V12 · your plan, arriving live**: while the doctor writes, each medicine, test and follow-up appears as they add it
("Only Dr Rao can add to your plan"), read again every 10 seconds.

**V13 · here's your plan** (signed): a vermilion hero with the doctor; tiles for medicines, tests, back on (follow-up)
and watch for; the doctor's note in their words, signed with their council and registration; "come back straight away
if" (the doctor's own words). Nothing in it is written by the app.

**V14 · your medicines**: the day as an arc (morning, afternoon, night) with each medicine at its times and the sun at
now; each card: the name as prescribed, the doctor's "for …", how much, when, food, how many days, in plain words made
from the doctor's own fields. "Doses only change if Dr Rao changes them." Reminders wait for notifications on the phone.

**Show at the chemist**: the signed prescription as paper (clinic, doctor, registration, patient, date, token, the
allergy line, ℞ lines, tests, advice, review), big enough to read across a counter, and Share as text.

**V20 · all done**: the next few days as a thread (the first doses, tests to do, our check-in tomorrow, the follow-up
to book, free in the doctor's window). **Did you feel heard?** Yes / Somewhat / Not really: only the clinic sees it; it
never ranks anyone.

**V21 · next morning**: on Today the day after a signed visit, "how are you feeling since seeing Dr Rao?" Better / Same /
Worse. Worse: "We've told Dr Rao", book an earlier visit, Call 108 if it's an emergency. The answer shows on the doctor's
side.

**Today** shows the one thing that matters now, as a card: your token today (live), else a check-in due, else a plan
with medicines still running.

## The doctor (Pro)

**P15 · the brief**: name, age, token; the allergy band (when shared for today); their words; checked in or running late;
the last visit with you (date, their words, what you prescribed); their check-in after it.

**P16 · the pad**: each medicine as a card (its line as the patient will read it); Add a medicine; Repeat last (your last
prescription for this person, each line unchecked); a template; tests; advice; see again in (2 days, 1 week, 2 weeks, not
needed); come back sooner if; your note. Preview when every line is checked.

**P17 · add a medicine**: the name as you write it (generic first, as the NMC asks), with "you often write" from your own
earlier prescriptions. No formulary yet: nothing is looked up or suggested.

**P18 · dosage**: how much (steppers: ½ to 10, in tablets, capsules, ml, sachets, drops, puffs, applications), on a
schedule (morning, afternoon, night) or when needed (only if …, at most N a day, at least N hours apart), food (after,
before, any), for N days (or until you say stop), and "for …" in your words. **How Meera will read it** updates live:
exactly what her app shows.

**P19 · allergy check**: the patient's stated allergies stay on the pad. When a medicine's name contains a stated
allergy word, a sheet names both and the source. Choose another / Keep it, I've checked. Nothing is blocked; keeping it
is noted on the prescription. The app can't know drug families yet, so the band is always there.

**P21–P22 · check once, then sign**: the prescription as paper on ink; Sign: the a seal stamps; locked and timestamped.

**P23 · sent**: "Signed at 11:41. Sent to Meera's phone." Then Seen, back to Today.

**P24 · templates** (yours only): save the current one; using one copies your own lines, unchecked. **P25 · history**:
signed prescriptions, newest first, with whether the patient opened them. **P12 · the pad** (from your home): in your room
now, your templates, signed today.

## Cases

| ID | Case | Expected |
|---|---|---|
| SH-01 | Share for today | allergies and conditions from their card copied onto the visit; only that visit's doctor sees them, only on its day |
| SH-02 | Not this time, or no card | nothing shared; the place in line and the care are unchanged |
| SH-03 | Someone else's visit, another day | refused |
| RM-01 | In the room | from the doctor's Start; the minutes since; their words full screen |
| PL-01 | The plan arriving | draft lines visible to the patient while the doctor writes; only the doctor adds |
| PL-02 | Signed | the plan: medicines, tests, review, watch for, the note, the signature with council and registration |
| PL-03 | Opened | the first time the patient opens a signed plan is kept (the doctor's history shows Opened) |
| PL-04 | Only theirs | nobody else reads a plan |
| PD-01 | Only the visit's own doctor, a verified doctor with an active account, on the day (or the day after, to finish) | refused otherwise |
| PD-02 | A medicine line | every field checked; names 2–80 letters; amounts ½–10; schedule needs a time, when-needed needs its condition; days 1–90 or until stopped |
| PD-03 | Repeat last, a template | the doctor's own lines, each unchecked; preview needs every line checked |
| PD-04 | Allergy | the stated allergy shown; a name with the allergy word asks; kept → noted |
| PD-05 | Sign | at least one medicine, test or advice; every line checked; locked; signed again or changed after: refused |
| PD-06 | History | signed ones, newest first, opened or not |
| CI-01 | The day after a signed visit | a check-in waits on Today for three days |
| CI-02 | Better, Same, Worse | kept once; Worse is marked for the doctor |
| FB-01 | Did you feel heard | kept once, private to the clinic; never shown to anyone else |
