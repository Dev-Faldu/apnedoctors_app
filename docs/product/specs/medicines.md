# Medicines: your day on a sun arc (build spec)

Follows the canvas rows **medicines, rebuilt** (MD1–MD17, parts 1–3) and the plan doc's journey ("after: medicines drop
into your day"). Audit: [`../canvas-audit.md`](../canvas-audit.md). The look is the one system.

**The rule that never bends:** a dose only ever comes from a doctor. Medicines arrive from the doctor's signed
prescription and are placed in your day by your own meal times. The app never edits a dose, never fills one in, never
tells anyone what to do about a missed one: it shows the doctor's own note, or points to the pharmacist. A medicine you
add yourself is written in your doctor's words, as they told you, and says so. "Doses change only when your doctor
changes them."

## Your day (MD17)

Wake, breakfast, lunch, dinner, sleep, once, a quarter hour at a time (defaults 7:00, 8:30, 1:30, 8:30, 11:00 until
saved). Morning doses sit at breakfast, afternoon at lunch, night at dinner, so "after lunch" means your lunch and moves
when it moves. Each person you manage (Ba) has their own day.

## The arc (MD1–MD3)

One painted arc from waking to sleep; the a rides the outer orbit at now; the doses sit on the inner arc at their
moments, a bead per moment (open, due, taken, skipped). The headline says what matters: "Lunch is due. Two tablets." /
"Done till 8:30." / "Nothing more today.". The moment's card: each medicine as the doctor wrote it, "Day 3 of 5", **Taken**
(the pills drop into the katori: "Lunch, done. Taken at 1:41."; Undo for a while) and **Later** (30 minutes or an hour:
"Okay, 2:10 then. It waits at the top of your day. Nobody else is told."). When needed medicines sit apart, with the
doctor's limit and gap ("at most 3 a day, 6 hours apart; your last at 9:10").

## One medicine (MD5)

How the doctor wrote it, in plain words and as 1–0–1 · after food · 5 days; the course as beads (days taken, today, days
to come); missed one? the doctor's note on it, or "your pharmacist can tell you"; the strip count; **how it's going**:
your own words, which the doctor reads.

## From the doctor (MD4)

A signed prescription arrives already placed: "Dr Rao sent 3 medicines. Already placed in your day, by your meal times.
Check they look right." Looks right closes it.

## Running low (MD10)

You say how many are left; each Taken counts one down. "5 left, enough till Thursday." A medicine whose course has ended
while some are left needs a fresh prescription: book the same doctor. Reordering from a pharmacy comes with pharmacies.

## Missed (MD12)

A moment whose time has gone and isn't marked: "This morning's is still open. It happens." The doctor's missed-dose note
on that line, or "Dr Rao didn't leave a note on this one. Your pharmacist can tell you what to do now." **I took it,
forgot to tap** (roughly when) or **Skip this one** (stays in your history as skipped).

## Ba (MD11) and large type (MD13)

People you manage have their own medicines (from the visits you booked for them) and their own day; switch at the top.
Large type shows one moment at a time: the medicine, the doctor's words, one big **I took it**.

## Two weeks (MD15) and course done (MD16)

The last 14 days as a grid (moments × days: taken, taken late, skipped, not marked) with your notes. The doctor sees
exactly this in the brief at your next visit with them: counts and your words, nothing added or explained. When the last
dose of a course is taken: "Azithromycin, done. 5 days, 5 of 5." It moves to your history.

## Not yet (each needs something outside the app)

Scanning a strip or a prescription (MD6: camera and a reader), doses that change in steps (MD7: the pad writes steps),
the gap timer for drops and inhalers (MD8) and injection spots (MD9: the doctor's note fields and local reminders), the
lock screen and live activity (MD14: native), reminders on the phone (push), reordering (pharmacies).

## Cases

| ID | Case | Expected |
|---|---|---|
| MD-01 | Your day | five times, increasing; one per person; defaults until saved |
| MD-02 | Placing | morning at breakfast, afternoon at lunch, night at dinner; the first day starts after the signing |
| MD-03 | Taken | once per medicine, day and moment; Undo for 12 hours; never a future day or a day outside the course |
| MD-04 | Later | today only, 30 minutes to 3 hours on; counts as still open |
| MD-05 | Skipped | kept as skipped |
| MD-06 | When needed | each one logged with its time; the doctor's limit and gap shown, the record never refused |
| MD-07 | Only mine | nobody reads or writes another person's medicines; a person I manage only through me |
| MD-08 | Stock | count I set, minus each Taken since; days it lasts from the doctor's times |
| MD-09 | My own medicine | written in my doctor's words; every field checked like the pad; I can stop it |
| MD-10 | Missed | the doctor's missed-dose note or the pharmacist line, never advice |
| MD-11 | Notes | my words, up to 300 letters; the prescribing doctor reads them |
| MD-12 | Two weeks for the doctor | the visit's own doctor sees due, taken, skipped and my notes for their medicines |
| MD-13 | Arrived | a newly signed prescription is announced once; Looks right closes it |
| MD-14 | Course done | the last dose taken shows the course done; it moves to history after 14 days |
