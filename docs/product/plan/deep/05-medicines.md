# Deep layer 5: medicines on the sun arc

Under the plan's "Medicines (sun arc)", 19 screens (MD1–MD16, M2, and "Is this the right strip?"; MD17 is in deep
layer 1). Most of the arc is built (2026-12-01, `lib/features/meds/`). The rule that never bends: **a dose only ever
comes from a doctor.** The app writes down, places, reminds and counts; it never advises.

---

## MD1. Your day on the sun arc

**Now:** built. One painted arc from waking to sleep, with the a riding the orbit at now. Each moment is a bead: taken,
due (breathing), later, or still open. Doses are placed by your meal times.

**Change: it learns your real meal times from when you tick doses off.** If you tick the breakfast dose around 9:10 on
5 of the last 7 days while breakfast is set at 8:30, it **asks** "Move breakfast to 9:00?". It never moves anything
silently.

- **Teens:** off, so nothing is learned from behaviour under 18 (DPDP s.9(3)).
- **People you manage:** learned from their own ticks only.

**Edge cases:**
- MD1-01: weekends are different. It suggests a weekend time separately.
- MD1-02: travel to another time zone. The arc follows the phone's zone and says so.
- MD1-03: ticks done late in one go (a busy day). Ignored for learning (5 or more ticks within 2 minutes).

**Said honestly (2026-12-28):** the app learns nothing from ticks yet, so MD1-01 (a weekend time suggested) and MD1-03 wait for learning
from your ticks. MD1-02: the arc and reminders keep India's clock and never move a dose by themselves; following the
phone's zone, asked once (AB0-08), waits with AB0's phone signals.

---

## MD2. Taken

**Now:** built. The pill drops into the katori, the time is logged, and Undo stays for 12 hours. "Lunch, done. Taken at
1:41. Next: dinner at 8:30." No streaks, no guilt.

---

## MD3. Later

**Now:** built. 30 minutes or an hour; it waits at the top of your day; nobody else is told. Reminders on the phone.

**Change:**
- **One nudge, at the time you usually respond.** If you usually tick about 20 minutes after a reminder, the Later
  nudge comes then. Teens get the fixed times.
- **Nobody else is told unless you set a fam buddy** (MD11).

---

## MD4. From the doctor

**Now:** built. Medicines from our signed prescriptions are already placed in your day ("check they look right").

**Change:** **e-prescriptions from other systems place themselves too**: those that arrive through ABHA (as FHIR
medication requests) and from hospitals on ApneDoctors OS. Each shows where it came from and waits for "Looks right" before
reminders start.

**Edge cases:**
- MD4-01: two prescriptions with the same medicine. Shown together; "Which one is current?" goes to the person, and the
  doctor's newer one is suggested.
- MD4-02: a prescription with a field we can't read. Not placed; "Ask your doctor when to take this".

**Said honestly (2026-12-28):** MD4-01 is built (both shown, the newer named, "Which one is current? Ask your doctor.", J-35b). MD4-02 waits for
prescriptions from other systems (ABHA, FHIR): one written on the pad has no field we can't read.

---

## MD5. One medicine

**Now:** built:
- how the doctor wrote it ("1–0–1 · after food · 5 days")
- the course as beads
- missed one?
- the strip counted down ("enough till Thursday")
- how it's going, in your words, for the doctor

**Change:** **explanations come only from the doctor's instructions and the licensed drug information** (M2), each
labelled with its source.

---

## MD6. Add by camera

**Now:** a medicine you add is written in your doctor's words (typed); there's no camera.

**You see:**
1. **Snap the strip.** Read:
   - the pack QR first: India's Schedule H2 QR on the top 300 brands carries the exact name, brand, batch and dates
   - then the printed text on the phone
   - then the model
2. Then **the doctor's words**: type them, or snap the prescription.
3. Read back (T15). Nothing is saved unconfirmed.

**If it's a prescription-only medicine** (Schedule H or H1, from the drug database) **and no prescription is on file:**
"**Ask your doctor to add it.**" It's kept in your list but **not placed on the arc** until a doctor's words exist.

**Edge cases:**
- MD6-01: an over-the-counter medicine. Added with your own words, or "as on the pack" if the pack says how.
- MD6-02: an expired strip. "This strip expired in March 2026". Nothing more.
- MD6-03: a strip from another country. Read as printed; "We can't check this one".

**Said honestly (2026-12-28):** MD6-01 is built ("As on the pack", J-37b). MD6-02 and MD6-03 wait for the camera's reading of a strip.

**Needs:** the private AI endpoint; a drug database for the schedule class.

---

## RIGHT. Is this the right strip? (NEW)

**You see:** scan the strip in your hand. It's checked against your prescription:
- **Match**: same medicine, same strength.
- **Same salt and strength, different brand**: "Ask your pharmacist if you're unsure."
- **Doesn't match**: "**Ask your pharmacist** before taking it."

It never says "it's fine to take".

**Technology:** the pack QR (exact), otherwise Read; salts and strengths from the drug database.

---

## MD7. Changing doses

**Now:** not built (the pad has no steps yet).

**You see:** a schedule that changes day by day, exactly as the doctor wrote it ("40 mg for 5 days, then 30 mg for 5
days, then 20 mg…"). Today's amount sits on the moment, and tomorrow's change is said the evening before.

**Rules:** it follows the doctor's steps **exactly**, never rounds or adjusts, and reminders change day by day.

**Pad change:** "doses in steps" on the doctor's pad (each step: amount, days).

---

## MD8. Eye drops and inhalers

**You see:** **a gap timer** between drops or puffs. "Wait before the next drop", counting down, with a reminder when
it's time.

**The gap comes from the doctor or the pharmacist's label.** If neither wrote one: "**Set the gap your doctor told
you**". We never invent a number.

**Technology:** a local notification for the gap, so it works with the app closed.

---

## MD9. Injections

**You see:** **a body map** in monoline: belly, thighs, upper arms, with the sites your doctor or educator listed. It
**picks the next spot** in turn, and never the same spot twice in a row. Log where you gave it with one tap.

**Rule:** the list of sites comes from the doctor's plan; we only rotate through it.

---

## MD10. Stock and refill

**Now:** built. The strip counts down ("enough till Thursday", "exactly enough"); the running-low automation runs only
when the course needs more.

**Change:** **the refill agent drafts an order when 5 days are left** (V15): the pharmacy, the items and the price,
waiting for your yes, or with draft payments Allowed. Never past the end of the course, and never without a
prescription that allows a refill.

---

## MD12. Missed one

**Now:** built. The doctor's own "if a dose is missed" note, or "Your pharmacist can tell you". Never advice.

**Change:** **one tap calls your pharmacist** (the pharmacy that filled it, or the one you saved).

---

## MD11. Fam buddy

**Now:** built in part:
- people you manage (Ba) have their own day through you
- an automation tells you when Ba's dose isn't marked an hour after its moment
- fam shares "medicines today"

**Change:** **alerts follow only the rules you both set**: the window ("after 1 hour"), which medicines, and quiet
hours. Ba agrees on her phone. A gentle voice call can reach Ba first if she agreed (fam: a dose not taken).

---

## MD13. Large type, for Ba

**Now:** built (one moment, one big button, never under 150%).

---

## MD14. Lock screen

**Now:** reminders on the phone ("Your 8:30 one.").

**Change:** **tick a dose without opening the app**:
- a **Taken** button on the reminder itself (notification actions on Android and iOS)
- an interactive lock-screen widget on iOS 17+ (App Intents)

The words stay private by default.

**Edge cases:**
- MD14-01: the phone is locked with App lock on. Taken still works (it reveals nothing); opening needs the unlock.

---

## MD15. For the doctor

**Now:** built (two weeks of doses: taken, late, skipped, not marked; your notes; the same in the doctor's brief; Share
as text). No judging words.

---

## MD16. Course done

**Now:** built ("ORS, done. 3 days, 9 of 9.").

**Change:** **leftovers**: "Any tablets left? **Ask your pharmacist** what to do with them." That's the pharmacist's
guidance, never ours.

---

## M2. Medicine info

**Now:** not built.

**You see:** for a medicine you have, in plain words: what it is (its salt), its strength and form, and how it's usually
taken. **All from a licensed drug reference**, with the reference named. **"Your doctor's words come first"** sits above
it, always.

**Rules:**
- Nothing about whether it's right for you.
- No dose advice.
- Side effects only as the reference lists them, with "Tell your doctor if you notice anything new".

**Needs:** a drug reference we are licensed to show: a commercial Indian database (such as CIMS or MIMS), DrugBank's
commercial licence, or the National Formulary of India (its digital use to be checked).

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| MD1 Sun arc | built | learn meal times, asking first; off for teens |
| MD2 Taken | built | |
| MD3 Later | built | nudge at your usual time |
| MD4 From the doctor | built | ABHA and ApneDoctors OS prescriptions too |
| MD5 One medicine | built | licensed info labelled |
| MD6 Add by camera | partly | pack QR, Read; prescription-only check |
| RIGHT Right strip | new | match or ask your pharmacist |
| MD7 Changing doses | new | the pad's steps |
| MD8 Drops and inhalers | new | the gap from the label only |
| MD9 Injections | new | the site map in turn |
| MD10 Stock and refill | built | drafted order at 5 days |
| MD12 Missed one | built | call your pharmacist |
| MD11 Fam buddy | partly | alert rules both set |
| MD13 Large type | built | |
| MD14 Lock screen | partly | Taken without opening |
| MD15 For the doctor | built | |
| MD16 Course done | built | leftovers, the pharmacist's word |
| M2 Medicine info | new | needs a licensed reference |
