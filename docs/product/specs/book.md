# Find and book: the first release's care loop (build spec)

The reason anyone opens ApneDoctors: "I feel unwell, I see a verified doctor." It follows the canvas (Find care, Book,
The visit day, Care, Pro P5; audit in [`../canvas-audit.md`](../canvas-audit.md)): what kind of doctor, places near
you with their live wait, the place, the doctor, who it's for, a **token** (your place in line), then the visit day
with your place live and "it's your turn". A first version built slots without places or tokens; on 2026-12-01 the
founder saw it had drifted from the canvas and it was rebuilt to this.

| # | Screen | Who | State |
|---|---|---|---|
| PR9 | Your practice and your hours | doctor | built |
| F3 | Where to start: which kind of doctor (never a diagnosis) | patient | built |
| F1 | Places near you, with live waits | patient | built |
| F2, F4 | The place: who's in today | patient | built |
| F5 | The doctor: facts, today's queue, times with tokens | patient | built |
| F6–F8 | Who it's for, confirm, your token | patient | built |
| V1–V10 | Visit day: your token, check in with the desk code, your place live, your turn | patient | built |
| Care | Your care: next visit as a token, your doctors, past visits | patient | built |
| P5 | The doctor's Today: the day as a mala, call in, start, seen, pause | doctor | built |
| Pre-visit questions, the room, the plan | | both | next (needs a doctor-written question bank; the pad) |

Waiting on keys and costs, said honestly on screen: paying in the app (Razorpay, UPI; until then "pay at the desk",
which the canvas offers too), the drawn map (a map service; until then a list with distances), the camera scan at the
desk (typing the desk code is the canvas's own fallback and works now), the queue on the lock screen and "we'll buzz
you" (push), video visits.

## PR9 · your practice and your hours (verified doctors)

From the verified doctor's home (where it stands, approved): **Your practice** (a card under Here for patients).
Until both parts are saved, the card says what's missing and patients can't find them ("Patients find you once your
practice and hours are in").

**Your practice** (one screen, every field checked as typed with the server's own rules):
- Fee for a visit, in rupees (0 to 10,000; 0 says "Free").
- Clinic name; address (one line); city; PIN code (6 digits, not starting with 0).
- About you (optional, up to 300 letters): how patients will read them.
- Languages they speak (chips: English, Hindi, Gujarati, Marathi, Bengali, Tamil, Telugu, Kannada, Malayalam,
  Punjabi, Urdu; at least one).
- How long a visit is: 10, 15, 20 or 30 minutes.

**Your hours** (Monday to Sunday): each day off, or one or two times (a morning and an evening, as many Indian clinics
keep), each from a start to an end on the quarter hour, the end after the start, long enough for one visit, the two
never overlapping. "Same every weekday" copies Monday to Tuesday–Saturday. Times are India time.

| ID | Case | Expected |
|---|---|---|
| PR-41 | Not a verified doctor (or the account on hold) | every practice function refuses (`not_a_verified_doctor`) |
| PR-42 | A field that doesn't fit | the server refuses it naming the field (`field_invalid`, detail); the screen says what to do under it |
| PR-43 | No language picked | refused (`languages_needed`) |
| PR-44 | Saved, opened again | everything as they left it, from the server |
| PR-45 | A time that isn't on the quarter hour, ends before it starts, or is shorter than one visit | refused (`hours_invalid`, the day) |
| PR-46 | Two times on a day that overlap, or a third time | refused (`hours_invalid`, the day) |
| PR-47 | All days off | allowed; the card says patients can't book yet |
| PR-48 | Same every weekday | Monday's times on Tuesday to Saturday; Sunday as it was |
| PR-49 | Can't reach the server | nothing lost on screen; "That didn't save. Try again." |
| PR-50 | The visit length changes | hours stay; a time shorter than one visit is refused when saving |
| PR-51 | 360×640, 390×844, text 100% and 200%, reduced motion, screen reader | nothing overflows; every field and time labelled |


## The model (migration `20261201120000_find_and_book`)

- **Places**: a hospital or a clinic: name, address, city, PIN, location (set by the doctor standing in it: "I'm at my
  clinic now"), what's on site (lab, pharmacy, X-ray, parking, wheelchair access, emergency 24 hours) and a **desk
  code** (six letters and numbers, printed at reception; it only ever checks people in). A verified doctor's practice
  makes their clinic a place. Hospitals join through partner review later.
- **Kinds of doctor** (departments, plain words): General medicine, Children, Women's health, Skin, Bones and joints,
  Eyes, Ear nose and throat, Teeth, Mind, Other specialists. Each doctor picks one in their practice. *A doctor should
  look over this list and its one-line descriptions before launch.*
- **Tokens**: each of a doctor's times in a day is a token, numbered through the day (9:00 is 1, 9:15 is 2 …).
  Booking takes one; your place in line is how many tokens before yours aren't seen yet. "About" times are the visit
  length times the people ahead, never later than the token's own time; nothing else is guessed.
- **Visit states**: booked → checked in (the desk code) → called (the doctor's "call in") → in the room → seen; or
  didn't come, or cancelled (by the patient, or the doctor's account leaving).
- **People I manage**: Ba, a child: name, relation, birth year, kept by an adult (18+) for booking. Their details go
  with the token, not yours. Adults who approve on their own phone come with Fam.

| ID | Case | Expected |
|---|---|---|
| FC-01 | Where to start | the kinds of doctor in plain words, how many doctors are free today; "Not sure?" starts with General medicine and says why; "This only picks the kind of doctor. It isn't a diagnosis."; Very unwell? 108, always |
| FC-02 | Places near you | places with a bookable doctor of that kind; shortest wait first, or nearest |
| FC-03 | Nearest | asks for location at first use, with its one job; distance worked out on the phone; the location is never sent |
| FC-04 | Each place | area and city, distance when known, open now and till when (or when it opens), fee range, the wait ("about 18 min · 2 ahead", "No one waiting"), doctors in today |
| FC-05 | Filters | open now, fee, a language, a woman doctor, wheelchair access, lab on site; nothing matches: clear them |
| FC-06 | Nobody open | the places that open next, to get a token for then |
| FC-07 | Order | by wait or distance, never by who pays, said on screen |
| BK-01 | The place | open status, emergency, the shortest wait right now, doctors in today, fee range, what's on site, kinds as chips, doctors in today shortest wait first, the rest with their next time; directions |
| BK-02 | The doctor | registration checked (council, number), years since registration, languages, today here (in till, now seeing, ahead), fee, free follow-up window, room; no stars, and the screen says why |
| BK-03 | Times | 14 days; each time with its token; taken ones struck; the next token in one tap |
| BK-04 | Who | me, people I manage, add a family member (name, relation, birth year; 18+ only) |
| BK-05 | Confirm | place in line, about your turn, be there by (15 minutes before), fee, booking fee ₹0, pay at the desk; nothing is paid in the app |
| BK-06 | Your token | the number big, for whom, doctor, room, place, what to do next, directions |
| BK-07 | Two people, one token | one wins (a unique index); the other: taken, pick another |
| BK-08 | A doctor who paused new bookings | no tokens before their "back at"; patients see it |
| BK-09 | The rules | the yes to care; not your own practice; one visit a day with a doctor; five coming up; never the past or beyond 14 days; at least 15 minutes ahead |
| VD-01 | Your token today | token, ahead, about when, directions, Running late (the doctor sees it), I'm here |
| VD-02 | Check in | the desk code (case and spaces don't matter); a wrong code says so; only on the day; only a booked token |
| VD-03 | Your place, live | token big, now seeing, ahead, about how long, the day as beads; read again every 10 seconds while open, "as of" said |
| VD-04 | Your turn | when called: the room and the doctor; I'm going in |
| VD-05 | Seen | "all done"; book again (free within the follow-up window) |
| VD-06 | Didn't come | said kindly; book again |
| CR-01 | Your care | everyone or one person; the next visit as a token ticket (follow your place, move, cancel); your doctors; past visits |
| CR-02 | Move or cancel | only before it starts; a move takes the new time's token |
| PT-01 | The doctor's Today | clinic, taking patients or paused, how many still to see, the day as a mala (seen, now, waiting, didn't come) |
| PT-02 | Next patient | time, token, name, age, their words, checked in, running late |
| PT-03 | Call in → start → seen | the patient sees "it's your turn" on their next look; then in the room; then seen. Didn't come after its time |
| PT-04 | Pause new bookings | for 30 minutes, an hour, or the rest of today; take patients again; people already booked still see them |
| PT-05 | Desk code | shown on the practice, to print at reception |
| PT-06 | Only their own, only on the day | refused otherwise |
| AC-01 | An account that stops being active | its tokens still to come are cancelled, as patient or doctor |
