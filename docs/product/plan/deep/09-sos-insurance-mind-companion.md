# Deep layer 9: SOS, insurance, ApneDoctors Mind, the organ companion

Under the plan's Part 4 first half, 21 screens.

---

# SOS

**Now:** built (wave A, `sos_sheet.dart`):
- hold to call 112, 108 and the helplines (a screen reader's double tap calls at once)
- tell my people with a map link (a text you send)
- I'm safe now
- our nearest 24-hour emergency rooms with directions

The emergency card is built (GS7).

**The rule:** no AI and no network stand between a person and an emergency number.

---

## SOS1. Hold to call

**Change:** **one press works even when the phone is locked or offline**:
- **iPhone:** an App Intent, so SOS can sit on the Action button, Lock Screen controls and Siri ("ApneDoctors SOS").
- **Android:** a Quick Settings tile, a lock-screen shortcut and a home-screen widget.
- A call needs no data: it uses the phone's dialler (`tel:`), the fallback the plan asks for.

**Edge cases:**
- SOS1-01: no SIM. The phone can still call 112.
- SOS1-02: the app isn't running. The OS-level shortcut starts the call directly.

**Said honestly (2026-12-28):** SOS1-01 is built (a test). SOS1-02 waits for a native shortcut on a real phone (Android's app shortcut, iOS's
Shortcuts), built and checked on a device.

---

## SOS2. Calling 108 or 112

**You see:** while calling, **what to say**:
- your location as an address (worked out on the phone, cached) and as coordinates (GPS works without data)
- your medical ID: blood group, allergies, conditions in your words, who to call

Android's Emergency Location Service also sends the location with the call where the state's 112 supports it.

---

## SOS3. A fall or crash was detected (NEW)

**What can be done honestly:**
- **iPhone with an Apple Watch:** Apple lets apps receive fall events from the watch with a special entitlement
  (`CMFallDetectionManager`). We apply for it.
- **The phone's own crash and fall detection** (iPhone, Pixel) calls emergency services itself. We can't intercept it,
  and don't need to.
- **Android watches:** most don't let apps receive falls. Where one does, we use it.

**You see after a fall event:** a **30-second countdown** ("Are you okay? I'm okay / Call now"), then:
- the call to 112
- a text to your people with your location
- your medical ID on screen for the responders

A **short summary goes to the emergency room** if it's on ApneDoctors OS (ER board) and you allowed it.

**Needs:** Apple's entitlement; an Apple developer account.

---

## SOS4. What your emergency contact sees

**Now:** built (a text with a map link, sent by you).

**Change:** **your live location**:
- a private web page, updated every 30 seconds while SOS is on
- it stops at "I'm safe now", or after 4 hours
- the phone shows a notice while location is shared

**Technology:** location shared from the phone during SOS only; the page is a signed link that expires.

---

## SOS5. I'm safe now

**Now:** built.

**Change:** stops the live location and tells your people "Priya is safe now".

---

## SOS6. Emergency card on the lock screen

**Now:** your card is built and kept on the phone.

**Change, honestly:**
- Apps can't write into the phone's own Medical ID (iPhone) or emergency information (Android), so we offer **"Add to
  your phone's Medical ID"** with the steps and the text ready to copy.
- A **lock-screen widget** shows the card (iPhone lock-screen widgets; Android's lock-screen shortcut), for responders.

---

## SOS7. Nearest emergency rooms

**Now:** built (our 24-hour emergency rooms with directions).

**Change:** **ER load for hospitals on ApneDoctors OS** ("Busy now: about 40 minutes"), from the ER board. Without ApneDoctors OS:
"Load unknown".

---

## SOS8. Tele-MANAS 14416

**Now:** built (one tap, from the crisis screen and the safe circle).

**Rule:** **no AI between you and the call.** A direct dial.

---

# Insurance

All new. **The national claims exchange (NHCX)** is run by the National Health Authority. It moves FHIR-based messages
between hospitals and insurers: eligibility, pre-authorisation, claims and queries. **IRDAI's 2024 master circular**
asks insurers to decide cashless requests within 1 hour and the final discharge within 3 hours.

## INS1. Cashless approval (NEW)

**You see:** at admission, **the cashless request built automatically from the admission details** (ApneDoctors OS: the
diagnosis written by the doctor, the planned procedure, the estimate, the policy). You see what's being sent and to
whom. **Your yes.** Then the status, with the 1-hour clock.

**Built (atlas, 2026-12-22; `lib/screens/patient/p4_insurance.dart`; INS1, INS1-sent, INS1-yes, INS1-late, INS1-no):**
the request is a ticket. On its sky stub: what it asks for (the hospital's estimate, big) and the route, Shalby to Star
Health, as a dotted line. Below a torn line: who (Ba, through you, in the lilac band), admitted, the doctor's own words
in quotes, and the policy from Ba's card. "Only these five go to Star Health. Nothing else of Ba's." and how it goes
(the hospital's insurance desk, through NHCX). One ink capsule, Send to Star Health: the dot runs the route, the ticket
follows it off, then their hour. **The hour is a 60-tick dial**: the minutes left stay lit in sky and go out one a
minute, the Now dot at the current one, "38 min left", "Sent 10:12 am · answer due by 11:12 am", and IRDAI's rule in
words. **Approved:** the dial turns mint with a check, the amount approved of the estimate, their words as written, and
the 3-hour rule for discharge. **Past the hour:** the dial in amber, minutes since it went, "Ask Shalby's desk to chase
it" and "Complain to Star Health" (their grievance team, then Bima Bharosa, IRDAI's complaints site, after 2 weeks).
**Not approved:** the dial goes quiet, their words and the clause they cite, Pay now and claim it back (INS2), and
Think it's wrong? (the insurer's grievance team, then the Insurance Ombudsman). Nothing here is ours: every reason and
amount is the insurer's, written as they wrote it.

**Edge cases (INS1):**
- INS1-01: nothing goes without the yes. Something's wrong holds the request ("Held. Nothing has gone.") until it's
  checked again; Send moves to the hour once, however many taps.
- INS1-02: the hour counts down a minute at a time; at 60 it is past the hour, never a made-up answer.
- INS1-03: past the hour, the desk chases it and the complaint route is plain; Done once both are on their way.
- INS1-04 (INS-02): not approved shows their words, the clause, claiming it back and how to appeal.

**In the real app:** INS1 says it switches on soon (it needs an admission from ApneDoctors OS and NHCX registration).

## INS2. Your claim, in progress (NEW)

**You see:** for a claim (reimbursement, or the final bill), **the Care agent gathers the documents**:
- the discharge summary
- bills
- reports
- prescriptions
- your ID
- the policy

Each one is shown, each step waits for your yes, and it **files through NHCX**, or the insurer's own route where NHCX
isn't live yet.

**Built (atlas, 2026-12-22; `lib/screens/patient/p4_insurance.dart`; INS2, INS2-in, INS2-form, INS2-send, INS2-pack,
INS2-sent, INS2-two):** the claim is a pack. A sky wallet, "BA'S CLAIM · STAR HEALTH", with the six papers standing up
behind it as small sheets, each with its riso mark; a paper found rises into place, one still to come waits low as a
dashed outline, and the wallet counts "4 of 6 papers in" with the final bill's amount. Under it, the three yeses as
beads (Papers, The form, Send). Each paper is a row with where it came from (Shalby through ApneDoctors OS, Ba's records, the
doctor's plan, Ba's card) and a mint check; tapped, it opens what it says as printed. Missing: the final bill "Asked
Shalby's desk at 10:40" with a live dot (in the atlas the desk answers while you watch: the sheet rises, "just now", the
new dot), and Ba's ID, which only you have, with Add. **The form** is filled from the papers, each line with the paper
it came from and a circle you tick once it matches; the amount is the final bill's, exactly ("We never claim a different
amount"), and the yes waits for every line ("6 of 6 checked"). **Send:** the pack sealed ("Ready"), a Through NHCX
capsule and what NHCX is; on your yes the pack travels off and the page turns to **filed** (the wallet mint, the claim
number, sent at, what happens next, Follow Ba's claim → INS3). Where NHCX can't take it, **the insurer's own route**: one
PDF you share (the phone's share sheet in the real app), marked sent only when you say "I've sent it". **Two policies:**
each with its cover left as you entered it, nothing chosen; the one you pick files first and the form says the second
gets the rest. No settlement deadline is ours: the insurer's expected date is shown in INS3.

INS1's sample refusal now leads here: their note says the claim may be filed for reimbursement after discharge (clause
7.3, as they cite it), so Pay now, claim it back is a real road.

**Edge cases (INS2):**
- INS2-01: nothing goes without each of the three yeses, in order: the papers' yes waits for all six, the form's for
  every line ticked, and the send is its own yes; Send moves on once, however many taps.
- INS2-02 (INS-01): a missing paper is asked for from the hospital through ApneDoctors OS, with the time said, or from you
  (Add); the papers' yes still waits for every one.
- INS2-03: the amount is the final bill's total, exactly; every line names the paper it came from.
- INS2-04: where NHCX can't take a claim yet, it goes as one pack that you send, and it's marked sent only when you say.
- INS2-05 (INS-03): two policies, nothing chosen until you choose; the second gets the same papers and claims only what
  the first didn't pay.

**In the real app:** INS2 says it switches on soon (it needs NHCX registration and hospitals on ApneDoctors OS).

## INS3. Claim status (NEW)

**You see:** live status from the exchange, with **the expected date** under the insurer's own timeline, and the
reason for any amount cut, in the insurer's words.

**Built (atlas, 2026-12-22; `lib/screens/patient/p4_insurance.dart`; INS3, INS3-asked, INS3-late, INS3-paid, INS3-cut,
INS3-no):** the headline says the news (Being decided, Star Health asked for two papers, Past Star Health's date, Paid in
full, Paid less ₹12,250, Not paid). Beside it the insurer's date hangs on **a tear-off calendar page** that swings onto
its nail as the page opens: the month on a band, the day big, and what the date is at its foot (EXPECTED in sky, MAY
MOVE in peach once they ask for something, WAS DUE in amber, PAID in mint, DECIDED in grey), next to the claim, its
number and the amount. "Following it on NHCX" with a live dot and the last news, or "Closed · kept in Ba's records".
Then **the claim's line**: each stop rises in turn, with its time and where the news came from (by you, from NHCX, from
Star Health); travelled in ink, still to come dashed, the stop now with the Now dot (a peach question, an amber clock
past their date, a mint rupee once paid). **Being decided:** "Nothing needs you now", and nothing goes to the insurer
from here without your yes. **They asked:** their question in their words and Answer Star Health (INS4). **Past their
date:** nothing from them since, Ask Star Health where it is (a draft in their channel, sent only with Send it; Not now
sends nothing), and the complaint route. **Paid:** into the account they have on file, their reference, kept in Ba's
records with the bill and the papers. **Paid less:** an amber card with what wasn't paid, each reason in their words
with its amount, and the clause they cite; Ask them for every item (a draft for your yes) and Think it's wrong? (their
grievance team, then Bima Bharosa or the Insurance Ombudsman). **Not paid:** their words, the clause, and the same
appeal route. No date or deadline is ours.

**Edge cases (INS3):**
- INS3-01: every stop says when and where its news came from; the expected date is the insurer's, said as theirs (a
  screen reader hears it first); while it's being decided nothing needs you and there's no button to press.
- INS3-02: when the insurer asks for something, their question is in their words, their date may move, and Answer
  leads to INS4.
- INS3-03: past their date, asking where it is is a draft that goes only with your yes, once; Not now sends nothing;
  the complaint route is plain.
- INS3-04: paid goes to the account the insurer has on file, with their reference, and the claim is kept in records.
- INS3-05: paid less: each reason in their words with its amount and the clause; the reasons add up to what wasn't
  paid, and the bill less that is what was paid; asking for every item waits for your yes.
- INS3-06 (INS-02): not paid shows their words, the clause and how to appeal.

**In the real app:** INS3 says it switches on soon (it needs NHCX registration).

## INS4. The insurer asks for something (NEW)

**You see:** the insurer's question, the documents it needs (found in your records where possible), and **a reply drafted
for your yes**.

**Built (atlas, 2026-12-22; `lib/screens/patient/p4_insurance.dart`; INS4, INS4-ready, INS4-desk, INS4-sent):** the
question is the hero, big under a riso quote mark, in their words, with who asked, when and through what (Star Health,
28 Dec, 3:15 pm, through NHCX) and the claim it's on. Under it **Ba's reply as a letter**, written for your yes, with the
papers it needs clipped on as small sheets: each with their name for it, what it is in plain words, and where it came
from; tapped, it opens as printed. The agent worked while you were away: "One was in Ba's records. We asked Shalby for
the other at 3:16 pm, a minute after the question came." The paper asked of the hospital waits as a dashed sheet with a
live dot, then drops onto the letter when Shalby sends it through ApneDoctors OS, checked against what was asked ("18 to 21 Dec,
as asked"), and the title turns to "Ba's reply is ready". Where the hospital isn't on ApneDoctors OS, you ask their desk (a
message you send) or add the pages yourself. The words are yours to change; nothing sends mid-change, and left empty
the drafted words come back. Send waits until both papers are in. Sent, the letter is stamped SENT with the time, the
question reads "Answered", and Follow Ba's claim goes back to INS3. Only these two papers go, only to Star Health, for
this claim.

**Edge cases (INS4):**
- INS4-01: their question in their words, with when and through what; a paper in Ba's records is found at once, one
  only the hospital has is asked of it through ApneDoctors OS with the time; no yes until both are in; a paper that arrives is
  checked against the dates asked.
- INS4-02 (INS-01): a hospital not on ApneDoctors OS: you ask its desk (yours to send) or add the pages; still no yes until
  they're in.
- INS4-03: nothing goes without your yes; sent, the letter is stamped, the question answered, the words can't change
  and there's no second send.
- INS4-04: the words are yours to change; what you keep is what goes, never mid-change; left empty, the drafted words
  come back, so the papers never go without a line saying what they are.
- INS4-05: only the papers asked for go, only to the insurer, for this claim; each opens as printed; one still on its
  way doesn't open, and a screen reader hears that it's on its way.

**In the real app:** INS4 says it switches on soon (it needs NHCX registration and hospitals on ApneDoctors OS).

**Edge cases (insurance):**
- INS-01: a document missing. Asks the hospital through ApneDoctors OS, or you.
- INS-02: a claim rejected. The reason, the policy line it cites, and how to appeal (the insurer's grievance, then the
  Insurance Ombudsman).
- INS-03: two policies. Which first; the second for the balance.

**Needs:** registration with NHCX (a registered company); hospitals on ApneDoctors OS or able to send FHIR documents.

---

# ApneDoctors Mind

**Decided (founder, 2026-12-16):** "apnedoctors mind … we will do in future, coming soon … not now, cause i need to
focus more on this". **All of ApneDoctors Mind is coming soon for now: one screen, MN1.** MN2 and MN3 wait with it, except MN3's
promise, which is on MN1 itself: help in a hard moment is never coming soon. The wave F part 2 screens (the check-in,
the week, heavy days, one slow minute, the journal; `lib/features/mind/`, old look) stay parked in the code with their
deployed tables, are not built on, and are not carried into the Porcelain app until the founder opens ApneDoctors Mind.
Tele-MANAS 14416 and 112 never wait: in SOS (SOS8), behind every crisis screen, and on MN1.

## MN1. Coming soon

**You see:** **therapy with a verified psychologist or psychiatrist, coming soon**, and **Join the waitlist** (one tap; we
tell you when it opens, nothing else).

**Drawn (2026-12-16)** (`lib/screens/patient/p4_mind.dart`; atlas MN1, MN1-joined): the a asleep in its white disc
inside three lavender rings that breathe in and out, four seconds each way (still with reduced motion); a lilac "Coming
soon" pill; **ApneDoctors Mind is on its way**, "A calm place for your mind, with verified psychologists. We're taking the time
to get it right."; **Tell me when it opens** turns into "You're on the list. We'll tell you once, when it opens. Nothing
else." Under it, always: **Need someone now?** "Help in a hard moment is never coming soon." Tele-MANAS 14416 (free, any
time, in your language) and "In danger right now? 112", each one tap to the dialler. Nothing names a condition.
Today's ApneDoctors Mind tile says "Coming soon. Help now: 14416" and opens MN1; the night's "Can't sleep?" tile (MN2) waits
with ApneDoctors Mind. **Waits:** the waitlist saved on the server (one row, a notification when it opens). Tests:
`test/screens/p4_mind_test.dart`.

## MN2. One slow minute

**Now:** built. A breathing guide that **works offline** (no network calls; the drawing and timing are on the phone).

## MN3. What's coming

**Now:** built ("what's coming and our promise").

**Change:** the promise in its own line: **"Crisis help is never behind a paywall."** Tele-MANAS and 112 are on every
plan, always.

---

# The organ companion: your body's group chat

**Now:** not built in the new app. The legacy app had the gang chat (Heart, Brain, Gut, Eyes) with a scripted voice and
tests (`gang-chat/script.ts` in the old repo, read only, never changed). The founder wants it **on by default**.

**For the founder, a design question:** the newest design rule says no faces in icons ("one icon set, no cartoon
marks"). The organs as characters were approved earlier in Kalighat pop. Do the organs keep painted faces, or become
monoline marks with motion instead?

## GANG1. Your body's group chat

**You see:** a group chat where Heart, Brain, Gut and Eyes text you in short, funny, honest lines about your day. They
draw on what you allowed: steps, sleep, doses taken, a check-in.

**Intelligence:**
- **Scripted voices first:** lines written by us, each tested against diagnosis, medicine and diet words (the legacy
  test, carried over).
- **AI drafts, checked before they show:** the engine writes in an organ's voice from the day's data, then the output
  check runs. A failed check falls back to a scripted line.
- **The crisis screen runs on everything typed first.**

**Rules:**
- never a doctor
- never preachy
- no calorie, weight or diet numbers
- no streaks
- a teen gets the same safety, with nothing adult

## GANG2. An organ's page

**You see:** one organ: what it's been saying this week, the data it uses (with switches), and Talk to a real doctor.

## GANG3. Breathe with Gut

**You see:** one slow minute (MN2) with Gut leading the breath. It works offline.

## GANG4. Hand-off to a real doctor

**You see:** when a conversation moves towards symptoms, the organs **step back**: "This one's for a real doctor", with
Find care (F3) carrying your words. Red-flag words go to the emergency screen.

## GANG5. The crisis screen

**You see:** the same crisis screen as everywhere, with no organ voice on it, only the help and the numbers.

## GANG6. The gang's settings

**You see:**
- **on by default** (founder), with Off always available
- which organs talk
- how often (at most twice a day)
- quiet hours from your sleep
- what data they may use, each on its own switch

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| SOS1 Hold to call | built | OS-level shortcuts and widgets |
| SOS2 Calling | built | what to say, offline location |
| SOS3 Fall or crash | new | Apple's entitlement; honest on Android |
| SOS4 Contact sees | built (text) | live location page |
| SOS5 I'm safe | built | stops sharing |
| SOS6 Card on lock screen | built (card) | widget; copy to Medical ID |
| SOS7 Nearest ERs | built | ER load from ApneDoctors OS |
| SOS8 Tele-MANAS | built | |
| INS1–INS4 Insurance | new | needs NHCX registration |
| MN1 Coming soon | drawn | all of ApneDoctors Mind is coming soon (founder, 2026-12-16); 14416 and 112 on the screen |
| MN2 One slow minute | waits | with ApneDoctors Mind; the old screen is parked |
| MN3 What's coming | waits | its promise line is on MN1 |
| GANG1–GANG6 Organ companion | new | scripted and checked; faces question |
