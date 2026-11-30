# Find and book: the first release's care loop (build spec)

The reason anyone opens ApneDoctors: "I feel unwell, I see a verified doctor." The first release is that loop, for
visits in a clinic, built one screen at a time, each finished, tested and shown before the next:

| # | Screen | Who | State |
|---|---|---|---|
| PR9 | Your practice and your hours | doctor | built |
| FB1 | Find a doctor | patient | built |
| FB2 | The doctor (their page, next free times) | patient | built |
| FB3–FB4 | Book a time; booked | patient | built |
| FB5 | Your visits (Care), change or cancel | patient | built |
| PR10 | Today's patients | doctor | built |
| VD | Visit day and the live queue | both | phase 6 |
| CN | The doctor's note and prescription | both | phase 7 |

Not in the first loop, on purpose, until their keys and costs exist: paying in the app (Razorpay, UPI), video visits
(a provider), reminders by push (FCM/APNs). Patients pay at the clinic. Nothing in the app pretends otherwise.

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

## FB1–FB5 · find a doctor, book, your visits (patients)

Migration `20261201120000_find_and_book` (`appointments`, no grants; `find_doctors`, `doctor_page`,
`doctor_free_times`, `book_visit`, `my_visits`, `cancel_visit`, `move_visit`; a trigger gives up the visits of an
account that stops being active). App: `lib/features/book/`.

**FB1 Find a doctor** (Today's "Find me the right doctor"; Care's Find a doctor): every verified doctor patients can
book (verified, account active, practice and hours saved), the soonest free first, never yourself. Search by name,
speciality or clinic; a city chip for each city the doctors are in. Each card: their round (initials), name,
speciality, clinic and city, fee, "Here now" when they're online, and "Next free: Today, 10:30 am" or "No free times in
the next 2 weeks". The app never picks a doctor from symptoms and never names a condition: the search is the person's.

**FB2 The doctor**: name, speciality, "Verified by ApneDoctors" with the council and registration number; the next 14
India days as chips (a closed day is quiet and can't be picked), that day's free times (inside their hours, one visit
long, at least 30 minutes from now, not booked), three to a row; the practice (fee "Pay at the clinic", clinic and
address, visit length, languages), about, and their week. "Book Today, 10:30 am" docks once a time is picked. A doctor
seeing their own page: "This is your practice, as patients see it."

**FB3 Book**: who's visiting (Me, or Someone else with their full name and age: theirs go with the visit, not yours),
what it's about in their own words (optional, up to 200 letters, only the doctor reads it), the fee "paid at the
clinic. Nothing is paid in the app." A teen booking for themselves: "Take a parent or a grown-up you trust with you."

**FB4 Booked**: a ticket (the day, the time big, a BOOKED stamp, a tear line, the doctor, where to go, for whom, the
fee), "It's in your visits in Care", See your visits, Back to Today. Nothing to go back to: the time is theirs.

**FB5 Your visits** (Care on Today's bar): coming up (soonest first), then earlier (newest first), each with its date
leaf, doctor, clinic and status. One visit: its ticket and their words; still to come: Change the time (the doctor's
free times, then back with the new one) and Cancel this visit (asked once in a sheet; the time goes back to others).

| ID | Case | Expected |
|---|---|---|
| FB-01 | Find: only verified doctors with an active account, a practice and hours; nobody yet | the list; none yet: "no doctors yet." and why, honestly |
| FB-02 | Search by name, speciality or clinic; pick a city | narrowed by the server; nothing matches: what to try |
| FB-03 | Order | the soonest free first; a doctor never finds themselves |
| FB-04 | A doctor online | "Here now" |
| FB-05 | The doctor's page | verified council and number, practice, week; the soonest free day open |
| FB-06 | A doctor who can't be booked (account not active, practice gone) | no page: "This doctor can't take bookings right now." |
| FB-07 | Free times | from their hours and visit length, India time, 30 minutes ahead at least |
| FB-08 | Days | today and the next 13 only; never the past |
| FB-10 | No yes to care | refused (`consent_needed`), what to do |
| FB-11 | For yourself | your name and age go with it; the fee is the practice's |
| FB-12 | Two people tap the same time | one gets it (a unique index); the other: "Someone just took that time", Pick another time, the list read again |
| FB-13 | A time they don't keep, the past, beyond 14 days | refused (`time_invalid`) |
| FB-14 | For someone else | their name (2–60) and age (0–120) needed, checked before sending and by the server (`field_invalid`, the field) |
| FB-15 | Two the same day with one doctor; more than 5 coming up | refused (`already_booked`, `too_many`), what to do |
| FB-16 | Your own practice; a doctor who can't be booked | refused (`own_practice`, `doctor_unavailable`) |
| FB-17 | Your visits | coming up first, soonest first, then earlier; only yours; none: how to start |
| FB-18 | Cancel | asked once; only a booked visit still to come; the time frees up |
| FB-19 | Change the time | the same doctor's free times; not onto a taken time or a day with another visit to them |
| FB-20 | An account that stops being active (set to be deleted, on hold) | its visits still to come are cancelled, as patient or doctor; the patient sees "The doctor cancelled" |

Can't reach the server anywhere: what's on screen stays, the words say what to do, Try again.

## PR10 · today's patients (verified doctors)

From the verified doctor's home: **Today's patients** ("2 booked today. Next: 11:00 am, Ravi Patel.", See your day).
The day (yesterday to a week ahead): each visit's time, the visitor's name and age, their words, where it stands, and
what can be marked now: **They're here** (on the day), **Seen** (once here), **Didn't come** (once its time has come;
they can still arrive after).

| ID | Case | Expected |
|---|---|---|
| PR-52 | The day | only their own visits, by time, cancelled ones marked who cancelled |
| PR-53 | They're here, then Seen | only on the day of the visit (`not_today`) |
| PR-54 | Didn't come | only once its time has come (`not_yet`); then They're here still works |
| PR-55 | Another doctor's visit | refused (`visit_not_open`) |
| PR-56 | A cancelled or seen visit | can't be marked |
