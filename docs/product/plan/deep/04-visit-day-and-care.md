# Deep layer 4: the visit day and the Care tab

Under the plan's "Visit day" and "Care tab", 37 screens. The core is built: the live queue, check-in with the desk
code, sharing for today, in the room, the plan arriving, your plan, the next morning, and on the doctor's side the brief
and the pad. This file deepens each screen to the plan.

---

## V1. On the way

**Now:** the visit day shows "be there by" from the token's time.

**Change: "Leave by 10:20"** is worked out as:
- the **predicted** time you'll be seen (V6), not just the token's time
- minus the **travel time with traffic** for your way of getting there, at that hour (a routes service with departure
  time)
- minus 5 minutes to park and check in

It's **recalculated** as the queue moves. A slower queue moves it later: "You can leave 20 minutes later".

It shows as a **live activity** on the lock screen.

**Edge cases:**
- V1-01: no location. Asks where you're leaving from (home is remembered with a yes).
- V1-02: the doctor hasn't started. Counts from the doctor's start.
- V1-03: travel takes longer than the time left. "Leave now" with "Running late?" (X4).

**Needs:** a routes service with traffic (Mappls or Google); push for the live activity.

---

## V2. You're at the hospital

**Now:** "I'm here" is a tap that asks for the desk code.

**Change:** it **notices you've arrived** and offers check-in. Two ways, both honest:
- **App open:** one location check on the visit day, within about 150 m of the place.
- **App closed:** only if you turned on **"Notice when I arrive"**, a geofence on the visit day only (Android's
  Geofencing API, iOS region monitoring). This needs background location, so it's off unless chosen, and the geofence
  is removed after the visit.

---

## V3. Scan in at the desk

**Now:** the desk code (typed) checks people in.

**Change:**
- The desk shows a **QR code that changes every 30 seconds** (like a one-time code), so a photo of it can't be reused
  from home. Scanning it checks you in **with the hospital's system** (ApneDoctors OS, or their own system through our API) and
  confirms your token.
- Where the hospital uses ABDM's Scan and Share, the same scan also shares your ABHA profile.
- The typed code stays as the fallback.

---

## X7. Wrong QR code

**You see, with what to do:**
- **another hospital's code:** "This is City Hospital's desk. Your token is at Rao Clinic, 2 km away."
- **an old code:** "This code has changed. Scan the one on the desk now."
- **a code for a different doctor's desk** in the same hospital: "Your token is with Dr Mehta, desk 2, first floor."

**Live (2026-12-25):** in the real app X7 is a state of the live visit page (V6). A wrong code at check-in is asked of
`place_lookup`: a code from another place's desk says "This is Desai Skin Care’s desk. Your token is at Rao Clinic." and
nothing changes; anything else keeps the plain refusal. An old code can't happen (desk codes never change today), and a
place has one desk code, so a different doctor's desk in the same place can't either. J-178.

---

## V5. The hospital asks to see your history

**Now:** built. Sharing for today: your card's allergies and conditions, for today's doctor, today only; nothing
pre-ticked; "saying no never changes your place or your care".

**Change:**
- **It suggests only what that department needs**, from a doctor-reviewed map of department to kinds of record:
  - eye care: your allergies and current medicines
  - heart: your blood pressure readings and ECG reports
- You pick. **Access ends after the visit.** The grant is tied to the visit and closes when it's marked seen, or at the
  day's end.
- Every look is in Who looked (R8).

---

## PVQ. Pre-visit questions

**Now:** not built (it needs a doctor-written bank).

**You see:** one question at a time, each following from your last answer ("What's bothering you most?" → "Fever" →
"What was the highest reading?" → "Is it there all the time, or does it come and go?"). Skip any question or all of
them.

**Intelligence:**
- **The bank** is written and approved by doctors: each question, its answers, which question follows which answer,
  and which answers are **red flags**.
- **The engine** picks the next question from the bank (rules first, then a ranking among the allowed next questions)
  and **only words it** in plain English. It never writes a new medical question.
- **Free text** ("it hurts when I bend") is turned into the bank's tags.

**Data:** answers are kept with the visit, structured, and shown in the brief.

**Edge cases:**
- PVQ-01: a crisis answer. The crisis screen.
- PVQ-02: a child. The parent answers about the child.
- PVQ-03: skipped. The doctor sees "skipped", never an empty summary pretending.

**Needs:** a doctor (or a panel) to write and approve the bank, by department.

---

## DESK. Show this to the desk now

**You see:** after a **red-flag answer**, a full screen: **Show this to the desk now**, with your token and the flag in
plain words ("Chest pain now"). If the bank says so, also **Call 108**.

**At the same moment:** the desk is alerted **in their system** (ApneDoctors OS's reception, or the doctor's Today) through
Realtime and push, with a sound. The alert stays until a person at the desk taps "Seen". If nobody taps it in 2
minutes, it goes to the doctor.

---

## SUM. The summary the doctor sees

**Now:** built (the brief: allergy band when shared, their words, the last visit and how they were the day after, two
weeks of doses).

**Change:** a **20-second summary** at the top: the pre-visit answers, the records shared today, and the dose history.
Written by the engine **only from those**, with each line pointing to its source; tap a line to see it. **It never
names a condition**; it reports what the patient said and what the records say.

---

## V6. Your place, live

**Now:** built. Token, now seeing, ahead, about how long, the day as a mala, read every 10 seconds. "About" is visit
length × people ahead.

**Change:**
- **Minutes, not just a position**, learned from **how fast this doctor is actually seeing patients today**: a moving
  average of the gaps between "seen" marks, with how often people don't come. It's shown as a range ("25–40 min").
- Read through **Realtime** instead of every 10 seconds.

**Edge cases:**
- V6-01: the doctor stepped out. "Dr Mehta stepped out at 11:10", and the clock pauses.
- V6-02: an emergency patient is taken first. "An emergency came in. Times have moved."

---

## X4. You're running late

**Now:** built ("Running late" tells the clinic).

**Change:** **it offers to move you to a later slot automatically**: the next free token today with the same doctor,
or the earliest tomorrow. With "Book visits: Allowed" it moves at once with Undo; otherwise it shows the plan card.

---

## X5. The doctor is running late

**You see:** **before you leave** (before your leave-by), "Dr Mehta is running about 40 minutes late". Three choices:
**wait** (your leave-by moves), **move** (next slots) or **switch to video** (if the doctor allows it).

**Trigger:** the doctor's start is later than planned, or the predicted time moves more than 20 minutes.

**Live (2026-12-25):** on the live visit page, from the queue (`doctorLateBy`): when your turn, worked out from how fast
the doctor is seeing people today, is 20 minutes or more after your token's own time, it says "Asha Rao is running about
45 min late." and "Your turn moves with them. Change your token if that doesn’t suit you." (Change is on the same
page). Before you leave waits for the map service's leave-by (V1); switch to video waits for video. VQF-03, J-178.

---

## X6. Missed your turn

**Now:** built ("Didn't come" is marked by the clinic).

**Change:** if you arrive after your token was called, you're **put in the next gap** (after the patient now in the
room), with **no penalty the first time**. A second miss within 90 days goes to the end of the day's queue, said
kindly.

---

## V10. It's your turn

**Now:** built (the whole screen turns vermilion).

**Change:** **a vibration** pattern and **the lock screen** say **which room** ("Room 3, Dr Mehta"), through push.
With the app open, the screen and a sound.

---

## LQ. The queue on your lock screen

**You see:** a **live activity** on iPhone and a **Live Update** on Android 16 (an ongoing notification on older
Android). Your token, people ahead, minutes. It updates by push as the queue moves and ends when you're seen.

**Needs:** Firebase and APNs (push), and ActivityKit push tokens on iOS.

---

## V11. You're with the doctor

**Now:** built (an ink card, the a asleep, the minutes since the doctor began, your words big for the doctor; nothing
recorded).

**Change:** the doctor's name and room, and **"Your summary is open on her screen"** once the doctor opens the brief (an
event from the Pro app).

---

## SCRIBE. Scribe consent (NEW)

**You see:** when the doctor starts the scribe, a request on your phone (and read out by the doctor): **"Dr Mehta
would like her scribe to take notes. Yes / No."** No means the scribe stays off and nothing changes about your care.

**Rules:**
- **Audio is deleted once she signs the note.** Unsigned audio is deleted at the day's end.
- The signed note is kept (it's the doctor's record).
- The raw transcript is deleted with the audio.
- A teen: the parent's yes is needed only if the visit already needs it.

**Edge cases:**
- SCRIBE-01: no phone or app. The doctor asks aloud and records the answer on her screen.
- SCRIBE-02: yes withdrawn mid-visit. The scribe stops and what it heard so far is deleted.

**Needs:** a lawyer for the consent wording.

---

## V12. Your plan, arriving live

**Now:** built (line by line while the doctor writes, read every 10 seconds; "only the doctor can add").

**Change:** **through Realtime**, so each line appears as the doctor confirms it, including lines she dictated
(dictation becomes lines only after she accepts them).

---

## V13. Here's your plan

**Now:** built. The doctor on a vermilion card:
- each medicine in plain words from the doctor's own fields
- tests, advice, come back straight away if, the next visit
- the signature with council and registration

---

## EXPLAIN. Explain my plan (NEW)

**You see:** the plan in plain words, line by line ("Take one tablet after breakfast and one after dinner, for 5
days"), with **an audio version**.

**Rule:** it uses **only what the doctor wrote** and adds nothing new:
- no side effects she didn't write
- no "this is for your …"

Each sentence is checked against the prescription's fields. **Medicine information** (what it is, from a licensed
reference) is a separate, labelled section (M2).

**Technology:** the engine's Write in strict mode; speech out with the phone's voice in Indian English.

---

## V14. Medicines onto your day's arc

**Now:** built. Placed from the signed prescription by your meal times (morning at breakfast, afternoon at lunch, night
at dinner).

**Change:** **the doctor's food words** decide the moment:

| The doctor wrote | The moment |
|---|---|
| after food | 15 minutes after the meal |
| before food | 30 minutes before |
| empty stomach | on waking |
| at bedtime | 30 minutes before sleep |
| with food | at the meal |
| when needed | not placed; the "when needed" list |

Unclear words aren't guessed: "Check with your doctor when to take this".

---

## V15. Get your medicines

**Now:** at the chemist (the signed paper, big; Share as text) is built. Ordering is not.

**You see:** **pharmacies ranked by** stock (they have all of it, or what's missing), price (MRP, any discount, and
never above the government ceiling price), distance and delivery time. **The order is drafted** for your yes. The
prescription goes to that pharmacy only (P23).

**Rules:**
- A **Schedule H1** medicine needs the pharmacy's register entry.
- **Schedule X** and narcotic medicines aren't ordered through the app.
- A teen's order needs the parent's yes.
- A doctor's "no substitution" is respected.

**Needs:** licensed pharmacy partners on the Partners app. Online pharmacy rules are still a 2018 draft, so we work only
through each pharmacy's own licence.

---

## M4. The pharmacy asks to swap

**You see:** "**Rao Medicals asks to give Paracip 500 instead of Crocin 500.**" **Same salt (paracetamol), same strength
(500 mg).** The price of each. **Only you decide**: Yes or No.

**Check:** the same salt and strength from the drug database. A swap that doesn't match is never shown. If the doctor
wrote "no substitution", the swap can't be offered.

---

## PICKUP. Ready to pick up

**You see:** **a code** (a QR plus 6 characters) the pharmacist scans at handover. It works once, for this order only.

---

## W9. Delivery on your lock screen

**You see:** a **live activity** with the rider's arrival time and progress (packed → on the way → near you → handed
over). The rider's live location is shown only while on the way.

**Needs:** push; the pharmacy's delivery partner sharing location.

---

## V16. The blood test

**You see:** **at the hospital lab** (a slot today) or **a home slot** (a time window). **Instructions** ("Don't eat
after 10 pm") come **from the lab only**, word for word.

**Needs:** lab partners (Partners app).

---

## V18a. One bill for today

**You see:** **one bill**: the consult, medicines and tests together. **The insurance share is split out** (if covered),
and **80D is tagged honestly** (F14). **Pay once.**

**Technology:** Razorpay Route splits one payment to each provider's own account (the hospital, the pharmacy, the lab),
each with its own invoice.

**Needs:** Razorpay with Route; each partner's linked account (KYC).

---

## V18b. Rate your visit

**Now:** built. "Did you feel heard?" (private to the clinic).

**Change:** a few private questions. **Feedback is summarised for the hospital**, only once there are at least 5
answers, so nobody can be picked out. **There are no public stars.**

---

## V19. Referral

**You see:** "**Dr Mehta referred you to Dr Iyer (heart).**" **Send my records** (what, to whom, until when; your yes)
and **book** (Dr Iyer's next tokens).

**Data:** a consent grant with a scope and an end date. Dr Iyer sees only what was granted.

---

## V20. All done, go rest

**Now:** built (the visit closes kindly).

---

## V21. Next morning

**Now:** built (Better / Same / Worse once; Worse: the doctor is told, Call 108 first, book an earlier visit).

**Change:**
- **The check-in question is set by the doctor's plan** (the pad gets "Next morning, ask: Is the fever down?").
- **Worse puts you on her watchlist** (the Pro follow-up watchlist), flagged.

---

## CARE. Care home

**Now:** built (the next token as a ticket, your doctors, past visits, your medicines, your records).

**Change:** **in order of what needs you**: a message from a doctor, a plan running, a visit coming, then the rest.

---

## MSG. Messages with your doctor

**Now:** not built.

**You see:** a conversation with a doctor you've seen. **Help to write a clear message**: what's happening, since when,
and what you've tried (three short prompts, all optional). **The doctor also gets a short summary** at the top.

**Rules:**
- **Red-flag words show the SOS card first** (the emergency screen), before the message can be sent.
- The doctor sets whether they take messages and how quickly they usually reply (shown).
- A teen needs the parent's yes to chat (rule).
- Messages are encrypted at rest. Doctors' drafted replies are in Pro's inbox, and the doctor sends every one.

**Edge cases:**
- MSG-01: no reply in the doctor's time. "Book a visit" is offered.
- MSG-02: a photo sent. It goes in the private bucket, and the doctor sees it inside the app only.

**Live (2026-12-25)** (`20261225180000_patient_messages`, PM-01–PM-09; `p2_messages_live.dart`, `pro13_messages.dart`):
only with a doctor who has seen that person (a visit marked seen; you or someone you manage), only while they take
messages, with how quickly they usually reply (a day, 48 or 72 hours, the doctor's own setting in Pro's inbox). "Help me
write it" opens the three prompts, joined into the message as the doctor reads them ("What’s happening: …"); there is
no other summary. Crisis words show the numbers first, in place of the conversation, before anything can be sent
("Send it to Asha Rao too" after). Ten a day at most; a teen needs their parent's yes; care consent first. The doctor
sees each person by the name on their visits with her, never a phone number; opening a conversation marks it read;
every reply is typed by her (nothing drafted). MSG-01: past the doctor's usual time with no reply, "A visit is
quicker" and Book a visit (F5). Not taking messages: Book a visit, 112 or 108. **Not yet:** photos (MSG-02, the private
bucket), push for a new message (read every 15–20 s while open), encryption beyond the database's own at rest.
MSGF-01–MSGF-05, J-180–J-184, MSG-L01.

---

## READY. Getting ready for the follow-up

**You see:** one pack for the next visit:
- **your doses** (two weeks, built)
- **your readings**
- **your saved questions**: save a question for Dr Mehta any time

The doctor sees it in the brief.

**Live (2026-12-25)** (`20261225170000_visit_questions`, VQ-01–VQ-07; `p2_ready_live.dart`): questions are saved for a
doctor you've seen or booked, for you or someone you manage, as typed (3–300 letters, the same words kept once, ten
waiting at most), and that doctor reads them in your brief (P15, "Their questions for you", `brief_questions`). A
question counts as asked once a visit with that doctor is seen after it; it can be deleted only while it waits. Crisis
words typed get the numbers first. Opens from Care ("Getting ready") and from the live visit page ("Save a question for
Asha Rao"). Doses (two weeks, MD15) and readings (M9) are one tap each. VQF-01–VQF-07, J-176–J-179, VQ-L01.

---

## THREAD. A past visit, as a thread

**You see:** everything from that visit in one place: the token, what you shared, the plan, prescriptions, tests,
reports, bills, messages and the check-in.

---

## VWAIT. Video waiting room

**You see:** the **connection test**, then **help framing your camera**:
- face detection on the phone (ML Kit) says "move into the light" or "hold the phone at eye level"
- the doctor's status ("Dr Rao will join in about 4 minutes")
- a privacy line: nothing is recorded

---

## VCALL. In the video call

**You see:**
- the call, with **live captions** (speech to text, shown only on your phone and not kept)
- your plan arriving (V12) during the call
- the same scribe consent applies if the doctor uses it

**Edge cases:**
- VCALL-01: a bad connection. Audio only.
- VCALL-02: dropped. Rejoin; then a phone call.

---

## MOVE. Move a visit

**Now:** built (move it, before the visit starts).

**Change:** **slots that fit your calendar**. With permission, the phone's calendar is read for busy times (on the phone
only, never sent), and free tokens that don't clash are shown first.

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| V1 On the way | partly | leave by from traffic and the predicted wait; live activity |
| V2 At the hospital | partly | arrival noticed; geofence by choice |
| V3 Scan in | partly (code) | rotating QR; the hospital's system |
| X7 Wrong QR | new | which desk to go to |
| V5 History asked | built | suggestions by department; ends after the visit |
| PVQ Pre-visit questions | new | needs a doctor-written bank |
| DESK Show the desk | new | desk alert with escalation |
| SUM Doctor's summary | built (brief) | 20-second summary with sources |
| V6 Your place | built | learned pace, a range, Realtime |
| X4 You're late | built | auto-move |
| X5 Doctor late | new | told before you leave |
| X6 Missed turn | built | the next gap, first time free |
| V10 Your turn | built | vibration, lock screen, room |
| LQ Lock screen queue | new | needs push |
| V11 With the doctor | built | "summary open" |
| SCRIBE consent | new | audio deleted on signing |
| V12 Plan arriving | built | Realtime, dictated lines |
| V13 Your plan | built | |
| EXPLAIN | new | plain words and audio, nothing added |
| V14 Onto the arc | built | the doctor's food words |
| V15 Get your medicines | built (2026-12-24) | live on `send_order`, `my_orders`; 0 pharmacies approved live yet |
| M4 Swap | built (2026-12-24) | same salt, strength and form as the pharmacist typed them; a drug database's check soon |
| PICKUP | built (2026-12-24) | the six characters, typed by the counter; a scannable QR soon |
| W9 Delivery | new | needs push and the partner |
| V16 Blood test | new | needs lab partners |
| V18a One bill | new | Razorpay Route |
| V18b Rate | built | summaries at 5 or more |
| V19 Referral | new | a consent grant and booking |
| V20 All done | built | |
| V21 Next morning | built | the doctor's question; the watchlist |
| CARE home | built | ordered by what needs you |
| MSG Messages | new | write help, summary, red flags first |
| READY Getting ready | new | doses, readings, saved questions |
| THREAD Past visit | partly | one thread |
| VWAIT Video waiting | new | framing help |
| VCALL Video call | new | captions |
| MOVE | built | calendar-aware |
