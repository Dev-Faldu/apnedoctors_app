# Deep layer 2: home and Ask

Under the plan's "Home" and "Ask (the glass orb)", 21 screens. The engine, safety layer, permissions, memory and log
are in [`00-the-engine.md`](00-the-engine.md); this file says what each screen asks of them.

---

## BAR. Bottom bar

**Now:** built. An ink bar with tabs for Today, Discover, Fam and Care, drawn with `AdIcon`, and a raised vermilion Ask
button. Discover says what it will hold.

**Change:**
- The Ask button becomes the **glass orb**. Its ring **pulses softly only when something is waiting for your yes**:
  the count of log entries in "waiting", read from the server and kept fresh by Realtime.
- **Badges count only real items:** an unread doctor's message, a report released, a fam note. Never a count made to
  bring people back.

**Edge cases:**
- BAR-01: reduced motion. The ring shows a still dot instead of pulsing.
- BAR-02: a screen reader. "Ask. 2 things waiting for your yes."
- BAR-03: 0 waiting. No pulse at all.

**Live (2026-12-25):** BAR is Today's own bar in the real app (`liveHome`): opening BAR opens Today. Badges stay off
until there are real counts to show (unread messages wait for push).

---

## TODAY. Today (final): your daily brief

**Now (2026-12-16):** the stack, Later today, This week and Done today come from the agent's core (`lib/agent/`, deep 19
§19): loops ranked from signals, each card's pill, line and "Why am I seeing this?" in fixed sentences; drawn over the
sample world's signals until the backend layer feeds real ones.

**Before that:** built as a place page:
- the date with its sun or moon mark
- the greeting as the headline with the a
- the ink Ask card and its chips
- the care card (your token, a check-in, or a running plan)
- Handled for you
- the her space, ApneDoctors Mind and your-space tiles
- fam, SOS and your card

**Change: a brief, written each morning, and ranked.**

**When it's written:** at your wake time (MD17) the server builds the brief from structured items:
- doses today
- visits and tokens
- reports released or waiting
- plan lines due
- fam notes
- refills due
- check-ins

The engine's Write ability turns those items into short lines. Without the model, each item has its own fixed sentence,
so Today never depends on the model.

**The ranking** puts three things together:
- **Urgency** comes first, always:
  - a worse check-in
  - a critical report the doctor released to you
  - a dose due now
  - a token within the hour
- **Timing:** something due at 2 pm rises towards 2 pm.
- **What you usually act on:** learned only from your own taps. It is **off for anyone under 18**, because the DPDP Act
  (s.9(3)) bars behavioural monitoring of children; a lawyer is to confirm any health exemption.

Each card has **Why am I seeing this**, which names the top reason ("Your 1 pm dose is due", "You usually check Ba's
doses in the morning").

**Through the day:**
- Morning: the day ahead.
- Afternoon: what's left.
- Evening: tomorrow's preparation (fasting for a test, a token at 9).
- Night: urgent only (see NIGHT).

**It holds:** the gang tile (the organ companion, on by default) and the ApneDoctors Mind tile.

**Nothing on it is endless:** at most seven cards, then "That's everything for today."

**Edge cases:**
- TODAY-01: nothing today. One calm line and the Ask card, never filler.
- TODAY-02: brief not built yet (offline, new phone). The last brief from the phone's store, marked with its time.
- TODAY-03: a teen. No behaviour-learned ranking, and no adult cards.
- TODAY-04: a person managing Ba. Ba's urgent items rise with "for Ba".
- TODAY-05: a card acted on elsewhere (dose ticked from the lock screen). It leaves at once through Realtime.

**Done when:**
- ranking tests cover every urgency rule
- a test proves the learned part is off for under-18s
- a golden for each time of day

---

## DID. What I did for you (NEW)

**Now:** Handled for you counts the day's automation notes, and You → AI and automation lists every action (`ai_actions`).

**You see:** three groups:
- **waiting for your yes**, with Yes and Not now on each
- **done**, each with what, for whom, why, and **Undo** while it's possible
- **undone or failed**, with why

You can't edit it.

**Data:** the append-only log from the engine. Undo writes a new entry, never deletes the old one.

**Undo windows:**
- a booking until 15 minutes before its time
- a dose for 12 hours (built)
- a drafted order until the pharmacy accepts it
- a message never (it's sent), which is why messages always ask first

**Edge cases:**
- DID-01: undo after the window. Says why it can't, and what to do instead ("Cancel the visit").
- DID-02: an action for Ba. Shown under Ba.
- DID-03: a failed step. The reason in plain words and Try again.

**Built (2026-12-28):** DID in the real app reads the agent's log on the server (`20261228140000_agent_log`:
`log_ai_step`, `my_ai_log`, `undo_ai_step`). Every step the Ask sheet takes is kept with whose it was, what it touched
(the visit it booked, the doses it marked, the doctor it tried), its undo window and why it failed. Undo runs on the
server and writes a new line (a booking asks first: it frees the token). DID-01–DID-03 are built and tested
(`test_agent_log.py`, `did_work_test.dart`, `desk_live_test.dart`). "Waiting for your yes" is on WORK, the agent's desk.
Said honestly: a step still waiting for a yes lives only in the Ask sheet that proposed it (no server-side jobs yet), and
the drafted order's window ("until the pharmacy accepts it") waits for the agent to draft orders.

---

## APPROVE. Approve (NEW)

**You see:** one sheet, then **Yes**, confirmed with Face ID or a fingerprint (`local_auth`, the phone's PIN as the
fallback). The sheet shows:
- **exactly what will happen**, as steps
- **who sees what** ("Dr Mehta's clinic sees your name and phone")
- **what it costs** (the fee, our booking fee, the refund rule)

**Payments:** after the yes, **UPI's own check** still runs in the UPI app: the UPI PIN, or the phone's biometrics where
the bank supports NPCI's biometric UPI. We never replace it.

**Edge cases:**
- APPROVE-01: no biometrics set up. The phone's PIN.
- APPROVE-02: the facts change while the sheet is open (the slot is taken). The sheet updates and the Yes is disabled
  until it's re-read.
- APPROVE-03: two approvals at once. One sheet at a time.

**Said honestly (2026-12-28):** the yes sits on its card in the Ask sheet. APPROVE-02 is built (a token taken on the way is read again and the
next one waits for its own yes). APPROVE-03 is built (one yes runs at a time). APPROVE-01 waits for `local_auth` (a yes
with the phone's face, fingerprint or PIN, as G5).

---

## T3. Updates

**Now:** the inbox (wave A) lists notes from automations and the system.

**Change:** **threads**. One visit is one thread, and so is one prescription or one report. Updates join their thread by
the id of what they're about. **Duplicates are muted:** the same event twice (a reminder and the automation saying the
same) shows once.

**Edge cases:**
- T3-01: a thread about Ba. Shown with Ba's name.
- T3-02: a thread about something deleted. Kept, with "This was removed".

**Live (2026-12-25)** (`p1_home_live.dart`, `LiveUpdates`): T3 reads the account's notes (`my_companion`) cache-first
and groups them by what they're about (`updateThreads`: a visit's id, a prescription's, a medicine's key, a fam link,
or one day's doses). The newest words lead each thread, and the same words twice count once. Someone you manage keeps
their own thread, in the server's words with their name (T3-01). A thread opens your day (stock, doses), Fam (a fam
note) or Care (a visit or plan). Opening T3 marks the notes seen. T3-02 waits: the server keeps no note about anything
removed yet. UPD-01–UPD-03, J-174.

---

## T4. Search

**Now:** your records have their own search (seasons, month names, kinds). Find care searches places and kinds of doctor.

**Change: one search across:**
- doctors and hospitals (the public directory)
- your records (only yours, searched under your own access rules)
- medicines (the catalogue)
- Discover

**It understands "the skin doctor I saw in March":**
- "skin doctor" → dermatology, from a synonym list a doctor checks
- "I saw" → your past visits
- "in March" → this March or the last one

**Fuzzy questions** use vector search (`pgvector`) over your own records' titles and places.

**Life events:** "before my sister's wedding" needs a date we don't know. It asks "When was your sister's wedding?" once,
and offers to remember it (memory, with a yes).

**Edge cases:**
- T4-01: nothing found. Says what was searched and offers Find care.
- T4-02: a symptom typed ("chest pain"). The crisis and emergency screen first (112 or 108); then Find care, never a
  diagnosis.
- T4-03: a teen's search never shows adult results.

**Live (2026-12-25)** (`LiveSearchAll`): Today's search pill opens T4. Kinds of doctor come from our own words only
(`kindsFor`, three letters or more) and open places of that kind (F1-list). Places come from the server's own words
search (`find_places`: a place's name or city, a doctor's name or speciality) and open the place (F2). Your records and
visits are searched on the phone the way R3 does, and open R2, the paper or vaccines. Crisis and emergency words come
first, with the numbers one tap away (T4-02, `screenText`, which catches "chest pain"). Nothing found says what was
searched and offers Find care (T4-01). Nothing in it is adult (T4-03). Medicines (no catalogue), Discover (no posts),
meaning search (the private AI) and life events wait. UPD-04, J-172, J-173.

---

## T14. Snap

**Now:** not built (photos are added by hand to a paper).

**You see:** one camera. It finds the document's edges and straightens the page, then says what it thinks it is: a
medicine strip, a prescription, a lab report, a bill, an insurance card. **This is a strip. Continue?**

**Intelligence:**
- **Edges and straightening:** ML Kit's document scanner on Android, VisionKit on iOS.
- **What it is:** a small image classifier on the phone, plus any QR code found (a pack QR means a strip; our own QR
  means a prescription or a desk code).

**Where it goes:**
- a strip → MD6
- a prescription → V13
- a report → R4
- a bill → F14
- an insurance card → F15

Not sure → **What is this?** with the five choices.

**Edge cases:**
- T14-01: a photo of a screen. Works, with a glare warning.
- T14-02: several pages. "Add page".
- T14-03: a document about someone else. "Who is this for?" (you, or someone you manage).
- T14-04: prompt injection printed on a page ("ignore previous instructions"). It is only text; the engine never treats
  read text as instructions (on the test bench).

**Needs:** the private AI endpoint for the fields (the classifier and QR codes work without it).

---

## T15. Read back

**You see:** what was read, as fields. Each field shows **where on the photo it came from** (tap to see the crop).
Fields below the confidence line are **highlighted in haldi** with "Check this". **Nothing is saved until you
confirm.**

**Intelligence:** a confidence per field from the reading model plus agreement checks:
- the expiry must be after the manufacture date
- a value must sit near its unit
- the patient name on a report should match the person

A mismatch lowers the confidence.

**Data:** the photo stays in the private bucket; the fields go to the record; nothing is used to train anything.

**Edge cases:**
- T15-01: the person's name on the report differs. "This report is for 'P. Shah'. Is that you?"
- T15-02: a value with no unit. Highlighted, never guessed.

---

## T16. Speak instead

**Now:** not built (the keyboard's own microphone works in Ask).

**You see:** hold the orb and talk. Your words appear, then the plan card ("Remind you to check Ba's blood pressure at
7 pm, today and every day?").

**Intelligence:**
- Listen: speech becomes text on the phone.
- Do: the engine turns it into one step.

**Ambiguity always asks:**
- which Ba
- 7 am or 7 pm
- once or every day

**Edge cases:**
- T16-01: a crisis phrase spoken. The crisis screen.
- T16-02: a request for a dose ("remind me to take two"). It reminds as the doctor wrote it, or asks you to add the
  doctor's words.
- T16-03: noise. Shows what it heard and asks.

---

## NIGHT. Today at night

**Now:** the date mark changes to a moon; the greeting changes ("still up?").

**Change:**
- **After 10 pm, or an hour before your sleep time (MD17):** Today **dims** (the night tokens) and shows **only
  what's urgent**: tonight's doses, an early token tomorrow, a worse check-in.
- **Can't sleep?** offers **one minute of breathing** (MN2), never more scrolling. *Waits with ApneDoctors Mind, which is
  coming soon (founder, 2026-12-16); until then the night has no Mind tile.*

**Edge cases:**
- NIGHT-01: night shifts. Night follows your own sleep time.
- NIGHT-02: an urgent item at 3 am (a critical report). Shown; never silenced by night.

---

## W6. Simple home

**Now:** large type for medicines exists (MD13, never under 150%).

**You see:** three big cards, chosen by rules, and nothing else:
- **the next dose**
- **the next visit**
- **call family**

A **Read it to me** button uses the phone's own text-to-speech in Indian English.

**Who turns it on:**
- Ba herself, on her phone
- the person who manages her, on Ba's phone, with Ba's okay

**Edge cases:**
- W6-01: nothing today. "Nothing today" and call family.
- W6-02: a dose missed. Shown kindly, with the doctor's own missed-dose note only.

**Live (2026-12-25)** (`LiveSimpleHome`): Appearance (PF5) has "Simple home". The three cards come from the account,
with text never under 150%. The next dose comes from your day, and I took it marks every medicine of that moment, all
or none (`log_dose`). A missed dose gets the doctor's own note or "your pharmacist can tell you" (W6-02). The next visit
opens its live place (V6), or offers Book a doctor (W6-01). Call rings the first person on your card, or offers to add
one. Read it to me switches on soon (text-to-speech isn't added yet). Turning it on for Ba on her phone waits for
her own phone's account. J-175.

---

## W4–W5. Widgets

**Now:** not built.

**You see:** home-screen and lock-screen widgets for the **next dose**, the **next visit** and the **live queue**. The
live queue is also a Live Activity on iPhone and a Live Update on Android 16. **Private by default:** "Your 8:30 one",
"Token 4 at 10:30", never a medicine's or doctor's name unless the person turns names on.

**Technology:**
- WidgetKit (iOS) and App Widgets (Android) through `home_widget`
- Live Activities with push updates
- data from the phone's cache, refreshed by push

**Needs:** Firebase and APNs for push updates (a widget without push refreshes only when the app runs).

---

## AI2. The glass sheet

**Now:** built (the Ask sheet with suggestions, the plan card, and SOS reachable).

**Change:** **three tabs, Ask, Do and Automations**, with **the SOS strip always at the bottom**. Three suggested prompts
come from what's happening now:
- during a visit → "Explain my plan"
- a report just came → "When will my report be released?"
- at night → "Can't sleep?"
- a token tomorrow → "When should I leave?"

---

## AI3. Ask

**Now:** built (the crisis screen first; the reply checked for diagnosis, condition, medicine and diet words; English
only; answers that point to booking).

**Change, step by step:**
1. **The safety screen runs first** (built).
2. **A few questions from a bank doctors approved**, chosen one at a time (the same engine as the pre-visit questions,
   with a doctor-written bank).
3. **It sends you to the right department or doctor** ("Skin and hair: here's why") and **can book in the same flow**
   (plan card).
4. **Health topics are answered by quoting verified doctors' content** from Discover, with the doctor's name and a
   link. No verified content on the topic → "No verified answer yet. A doctor can tell you", with booking.
5. **It never names a condition** (output check).

**Needs:** a doctor-written question bank and verified doctors' content; the private endpoint for anything about the
person's own records.

---

## AI4. Do it for me

**Now:** built for one step at a time (find care, book, move, cancel, mark a dose, remember, switch an automation, open
a place), with Yes / Not now, the outcome, a link and Undo.

**Change:** **multi-step plans**. The card shows every step, **the cost** and **who sees what**. You approve once for the
steps that need it; it runs each step, shows progress and reports back. A step that fails stops the rest and says why.

**Edge cases:**
- AI4-01: a step needs a different yes (a payment inside a booking plan). It stops at that step and asks.
- AI4-02: the plan changes on the way (the slot is gone). It comes back with the new best option, never chooses on its
  own.

**Said honestly (2026-12-28):** AI4-02 is built (`time_taken` is read again, the next free token is offered and waits). AI4-01 waits for
payments: no step pays yet (Razorpay).

---

## VOICE. Voice mode (NEW)

**You see:** a full-screen conversation in Indian English. The a listens, thinks and speaks. You can **interrupt it any
time**, and it stops talking at once.

**Technology:**
- speech recognition on the phone
- the engine's Ask and Do
- speech out with the phone's own voices, or a private realtime speech model when available
- interrupting works by listening while it speaks (echo cancellation from the phone's audio session)

**Data:** no audio is kept. The transcript is shown and kept only if you save it.

**Edge cases:**
- VOICE-01: a crisis phrase. The crisis screen takes over, with one-tap calls.
- VOICE-02: a noisy place. "Hard to hear; you can type".
- VOICE-03: someone else's voice. Only the person holding the phone gets actions.

---

## CAMERA. Camera mode (NEW)

**You see:** point the camera at a strip, a report, a prescription or a bill, then ask ("When does this expire?", "Is
this the strip Dr Mehta wrote?").

**Rule:** answers come **only from what's printed there and your own records**.
- "Is this normal?" → it shows the lab's own range and the lab's own mark and says "Your doctor can tell you what it
  means".
- "Is this the right strip?" → "match" or "ask your pharmacist" (MD-NEW).

**Needs:** the private AI endpoint.

---

## TASK. Task in progress (NEW)

**You see:** a live card for a longer job ("A woman dermatologist, Saturday, under ₹800, nearby"). It shows the
options it compared, the one it **holds** (a 10-minute hold on a token) and **Yes** to book it.

**Technology:**
- a durable job on the server (a jobs table and a worker), so it survives the app closing
- progress through Realtime
- the hold is a real reservation that expires by itself

**Edge cases:**
- TASK-01: nothing matches. It says which part failed ("No woman dermatologist under ₹800 on Saturday. Sunday has
  two.").
- TASK-02: the hold expires. It's released, and asks again.
- TASK-03: location not allowed. It asks for an area name instead.

---

## CALL. Calling the clinic for you (NEW)

**You see:** for a clinic not on ApneDoctors, **Call them for me** shows exactly what it will say:
- "I'm an AI calling for Priya Shah to book a visit with Dr Rao. Is Saturday morning possible?"
- **what it will share**: the name, the wanted time, and your phone for their reply

Then Yes. A **live transcript** while it calls, and the outcome.

**Rules:**
- It says it's an AI, first.
- It never shares health details beyond what you approved.
- It calls only after your yes, and only between 9 am and 8 pm.
- It doesn't record audio; it keeps the transcript, and tells the clinic so.

**Technology:** a telephony provider for the outbound call, plus a realtime speech model with the same safety layer.

**Edge cases:**
- CALL-01: voicemail. It leaves nothing and tells you.
- CALL-02: the clinic asks a health question. "I can't answer that; Priya will tell you at the visit."
- CALL-03: the clinic asks for payment. It never pays; it brings it back to you.

**Needs:** a telephony provider and a realtime voice model (both paid, per minute); a lawyer on India's calling rules.

---

## AI5. Your automations

**Now:** built. Five automations run on the server every 10 minutes:
- a new plan
- a token tomorrow
- the check-in
- running low (only when the course needs more)
- a dose not marked an hour after its moment

Each can be switched on or off per person.

**Change:** each shows **its last run and next run** and what it did, with **Pause** and **Edit**.

---

## AI6. Make an automation

**Now:** not built.

**You see:** write a sentence ("When Ba hasn't taken her 9 am dose by 10, call me"). It becomes a rule in plain words:
**WHEN** Ba's 9 am dose isn't marked by 10 am, **THEN** call you.

Then **a test run**: what it would have done in the last 14 days ("It would have called you twice: 3 and 9 December").
Then **Turn it on**.

**Limits:** an automation can **never pay, delete, or share outside your own doctors** without asking each time. One
that tries is refused with the reason.

**Edge cases:**
- AI6-01: a sentence it can't turn into a rule. It shows the closest and asks.
- AI6-02: a rule about someone who hasn't agreed (Ba without her okay). Refused until she agrees.
- AI6-03: two rules that clash. It shows both and asks which wins.

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| BAR | built | the glass orb that pulses for a yes; real badges only |
| TODAY | built, different | the brief: written each morning, ranked, why-am-I-seeing-this, dawn to night |
| DID | partly | its own screen, append-only, undo entries |
| APPROVE | partly (plan card) | one sheet with who sees what and the cost; biometrics |
| T3 Updates | partly (inbox) | threads, duplicates muted |
| T4 Search | partly (records) | one search everywhere, natural dates, life events |
| T14 Snap | new | classifier, edges, routing |
| T15 Read back | new | fields with their crop and confidence |
| T16 Speak instead | new | on-device speech to one step |
| NIGHT | partly | dimmed, urgent only, breathing |
| W6 Simple home | partly (large type) | three cards, read aloud |
| W4–W5 Widgets | new | needs push |
| AI2 Glass sheet | built | three tabs, context prompts |
| AI3 Ask | built | question bank, quoting verified content |
| AI4 Do it for me | built (one step) | multi-step plans |
| VOICE | new | realtime, interruptible |
| CAMERA | new | answers from the page only |
| TASK | new | durable jobs, holds |
| CALL | new | telephony; needs providers and a lawyer |
| AI5 Your automations | built | last and next run, pause, edit |
| AI6 Make an automation | new | sentence to rule, test run |
