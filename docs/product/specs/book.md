# Find and book: the first release's care loop (build spec)

The reason anyone opens ApneDoctors: "I feel unwell, I see a verified doctor." The first release is that loop, for
visits in a clinic, built one screen at a time, each finished, tested and shown before the next:

| # | Screen | Who | State |
|---|---|---|---|
| PR9 | Your practice and your hours | doctor | this spec |
| FB1 | Find a doctor | patient | next |
| FB2 | The doctor (their page, next free times) | patient | |
| FB3–FB4 | Book a time; booked | patient | |
| FB5 | Your visits (Care) | patient | |
| PR10 | Today's patients | doctor | |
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
