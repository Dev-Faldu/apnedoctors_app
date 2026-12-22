# For doctors and partners (PR0–PR5): build spec

> **Look replaced (2026-11-30):** the partner pages are now soft white with floating cards in the partner palette (deep indigo actions, an indigo wash for chosen things); the practice card stays the one ink object, its kind and document marks are line icons from the app's one set, and approval is a smooth gold medallion. The ink pages and painted marks described below are gone; the flow and edge cases stand.

Phase 4 of the build order, "doctors become real": doctors, pharmacies, labs and hospitals apply, and a person checks
each one before anyone can find them. Everything here runs on what is already live (migration
`20261124210100_pro_applications`, deployed 2026-11-28): `save_pro_application`, the private `pro-docs` bucket (10 MB,
PDF/JPG/PNG, each person's own folder), `attach_pro_document`, `submit_pro_application`, and the verification team's
`private.decide_pro_application` (server only: there is no admin app yet, so a decision is made on the server).

Pro is a role added to the same account: one person, one account. A doctor can also be a patient.

## The concept: your practice card
Like the emergency card, a card you build: ink paper (the pro colour) with a fine grain, a white dot border, a foil
that drifts and follows your finger (drag to tilt), and your kind's accent: doctor haldi (ink on ink wouldn't show),
pharmacy pink, lab orange, hospital blue. As you type, your name, speciality, council, registration and year land on
it; each document lands as a stamp, with a thump, in a dashed ring that shows what's expected. Sent: a round "being
checked" seal stamps on. Approved: a foil rosette with a tick, and "VERIFIED PARTNER". While you fill it in, the card
stays pinned at the top, shrinking as the page scrolls, on frosted ink glass.

Calmer than the patient side: the pages are ink, the kind's colour glows softly in one corner, and the a sits on a
paper sticker wearing a stethoscope (on ink its own ink eyes need paper behind them). No jokes.

## The screens
- **PR0 · P1 Partner welcome** (Welcome's **For doctors**): the page settles into ink, the a with its stethoscope.
  **"care for patients, your way."** "Doctors, pharmacies, labs and hospitals join ApneDoctors here. A person checks
  every partner before anyone can find them." **Join as a partner**, **Back to ApneDoctors**.
- **PR1 · P2 "join as a partner."** Four tiles: **Doctor**, **Pharmacy**, **Lab**, **Hospital or clinic**, each with
  what it asks for. Then: "You add your details and three documents. A person checks them. Come back here to see where
  it stands."
- **PR2 Sign in**: the same phone screen and code, in the account's own paper (they are the one account's screens),
  with its own words: "your number." / "Partners sign in with their own number. It's one account, also for seeing
  doctors yourself." A number may make a new account (`Door.partner`); there is no other door on it. After the code,
  the application, not the patient setup: also for someone with a patient account already, and for a new phone whose
  account has an application and no patient setup yet. Signed in already: straight to the application.
- **PR3 · P3 Your details**: one field at a time feels slow for professionals, so the fields for the kind sit on one
  screen, each checked as typed with the server's own rules (the app's rules are tested against the migration):
  - Doctor: full name as registered; medical council (NMC or your state's); registration number; year of
    registration; speciality; HPR ID (optional, 14 digits).
  - Pharmacy: store name; drug licence (Form 20); drug licence (Form 21); GSTIN; pharmacist's registration.
  - Lab: lab name; licence or registration; NABL number (optional).
  - Hospital or clinic: name; HFR ID (optional); registration number; contact person.
  Saved as a draft on Continue (`save_pro_application`); closing the app keeps it. A year of registration in the future
  is refused too ("That year hasn't come yet."). A GSTIN is typed in capitals.
- **PR4 · P3 Documents**: your registration certificate, a government ID, a selfie. Each: **Choose a file** (PDF, JPG
  or PNG, up to 10 MB) or **Take a photo**; its own progress, a tick when attached, **Try again** if it fails. Files go
  to `pro-docs/<your id>/…` and are attached (`attach_pro_document`). **Send for checking** (`submit_pro_application`).
  A selfie is taken with the front camera. A file over 10 MB is refused before it is even read.
- **PR5 · P4 Where it stands**: Sent → Checking → Approved. "A person at ApneDoctors checks every partner. Come back
  here to see where it stands." (Nothing is promised by a date, and no message is sent: push isn't set up.) **Check
  again**, and it asks again by itself whenever the app comes back to the front.
  - **Needs changes**: the reason in their words and each thing named; **Fix and send again** opens only the fields and
    documents named (the rest are shown locked: "This can't change now."). A document asked for again needs a new one,
    sent after the decision, before it can go back.
  - **Not approved**: the reason, and how to ask about it (the grievance officer: the notice's marked legal blank).
  - **Approved**: "You're verified." The foil tick. "Your partner home is being built next." (honest)
  - Always: **Use ApneDoctors as a patient**.

## Edge cases
| ID | Case | What happens |
|---|---|---|
| PR-01 | For doctors on Welcome; Back to ApneDoctors | the partner welcome; back returns to Welcome |
| PR-02 | A kind chosen, then the app closed | the choice is kept on this phone and the flow resumes there |
| PR-03 | Signing in as a partner with a number that already has an account | the same account; the application, not the patient setup |
| PR-04 | A field typed wrong | said under it in plain words, before saving; the same rule the server checks |
| PR-05 | The server refuses a field anyway | the message lands on that field |
| PR-06 | Optional fields (HPR ID, NABL, HFR ID) left empty | fine; filled, they're checked |
| PR-07 | Closed half way | the draft comes back from the server |
| PR-08 | A file over 10 MB, or not PDF/JPG/PNG | refused on the phone with why; nothing uploaded |
| PR-09 | An upload or attach fails, or offline | that document says so with Try again; the others stay |
| PR-10 | A document replaced | the newest one is attached; the card shows one stamp |
| PR-11 | Send for checking with something missing | it says which, and nothing is sent |
| PR-12 | Send tapped twice | sent once |
| PR-13 | Sent | Where it stands: Sent; details and documents locked |
| PR-14 | Checking / Approved | the timeline moves; approved shows the tick and the honest next line |
| PR-15 | Needs changes | the reason; only the named fields and documents open; sending again works |
| PR-16 | Not approved | the reason and how to ask about it |
| PR-17 | Use ApneDoctors as a patient | the patient path (setup where it stands, or Today) |
| PR-18 | Reopened with an application on its way | Where it stands, from the server |
| PR-19 | 360×640 and 390×844, text 100% and 200% | nothing overflows |
| PR-20 | Reduced motion | still; nothing ticking |
| PR-21 | Screen reader | every field and document labelled; the card reads as words |
| PR-22 | The account is deleted | its uploaded documents are erased with it, through the Storage API, before the account; an account whose files can't be removed that day waits, never erased without them |

## Erasing a partner's documents (PR-22)
Files in Storage can only be deleted through Storage's own API (the hosted project refuses a direct delete, so no bytes
are left without their row). The daily erase is the `erase-accounts` edge function, called by the database at 00:30
IST (pg_cron + pg_net): it asks which accounts are due (`accounts_due_for_erasing`, service role only), removes each
person's `pro-docs/<id>/` folder, then erases the accounts (`erase_due_accounts_now`). The SQL job stays as a safety
net and now skips any account whose files are still there. Migration `20261130120000_erase_partner_files`, deployed
2026-11-30 with account deletion. The function takes no input and acts only on accounts the
database says are due, so it runs without a person's token (verify_jwt off).

## Doctors become real: review and the verified doctor (PR6–PR8, 2026-11-30)

A person at ApneDoctors (a **reviewer**) checks every application in the app, and a verified doctor gets a home with a
real "Go online". Reviewers are added on the server only (`private.reviewers`, SQL with the service role); the app
never makes anyone a reviewer. Migration `20261130140000_partner_review`, deployed 2026-11-30.

- **PR6 · partners waiting (reviewers only, from You → For the team).** Oldest first: each application's kind, name,
  when it was sent, and whether it's new, being checked by you, or by someone else. Your own application is shown but
  can't be opened. Empty: "nobody's waiting." Check again.
- **PR7 · one application.** Opening it moves it to Checking (the applicant's timeline moves) and logs who opened it.
  Their practice card as it will look, every detail they gave (label and value), the three documents (open each:
  photos inside the app, PDFs in the phone's viewer, through links that last a minute). A warning when the registration
  is already on a verified doctor. Three decisions, each confirmed in a sheet:
  - **Approve**: they become verified. A doctor joins the verified directory (council + registration, or HPR ID) and can
    go online; pharmacies, labs and hospitals get their role (their homes come later).
  - **Ask for changes**: pick what needs fixing (any field or document) and say why; only those open for them.
  - **Not approved**: say why; they see it with the grievance line.
- **PR8 · the verified doctor's home.** Where it stands, approved, now goes on: **Here for patients** (a switch).
  On, the app says "I'm here" every minute while this screen is open, so Welcome's live count includes them; off, or
  leaving the screen, or the app going to the background, they're away at once. Honest: booking comes next.

| ID | Case | Expected |
|---|---|---|
| PR-23 | Not a reviewer | no For the team row; every review function refuses (`not_a_reviewer`); documents can't be read |
| PR-24 | The queue | submitted and checking applications only, oldest first; drafts and decided ones never |
| PR-25 | Opening one | it moves to Checking, says who has it, logged; opening it again changes nothing |
| PR-26 | Someone else is checking it | the queue says so; opening it takes it over and is logged |
| PR-27 | Their own application | shown as "Yours: someone else checks it"; opening or deciding refused (`own_application`) |
| PR-28 | Documents | only reviewers, only files of an application waiting to be checked, through a link that lasts 60 s |
| PR-29 | Approve a doctor | status approved, role added, a verified directory entry with their council and registration |
| PR-30 | The registration is already verified for someone else | warned on the screen; approving refused (`registration_taken`) |
| PR-31 | Ask for changes | needs at least one thing to fix and a reason; unknown fields refused (`fix_field_unknown`) |
| PR-32 | Not approved | needs a reason (up to 500 letters) |
| PR-33 | Decided while you were looking (someone else decided first) | "Someone already decided this one." and back to the queue |
| PR-34 | Every decision | logged with who, what, why and when; never shown to the applicant who decided |
| PR-35 | A verified doctor goes online | Welcome's count includes them within a minute; off removes them at once |
| PR-36 | They leave the screen or the app goes to the background | away at once; back on when they return (if the switch was on) |
| PR-37 | Account on hold or set to be deleted | can't go online; already online, they leave the count |
| PR-38 | The account is erased | their directory entry goes with their application |
| PR-39 | Can't reach the server | the switch goes back, "Couldn't change that. Try again."; the queue says it couldn't load, with Try again |
| PR-40 | 360×640, 390×844, text 100% and 200%, reduced motion, screen reader | nothing overflows; every row and decision labelled |

## Pro in depth, for Dec 31 (PRO-01–PRO-14, 2026-12-22)

Founder: "go for all the other screens extremely in depth"; Pro first, since nobody can book without doctors. Server:
migration `20261209090000_pro_in_depth` (tests `supabase/tests/test_pro_in_depth.py`). Screens: deep 11 and 13, the
look in Porcelain 6e.

| ID | Case | What happens |
|---|---|---|
| PRO-01 | A clinician says what they are and the degrees they hold (P2, P3) | `profession` (doctor, dentist, the AYUSH systems, physiotherapist, psychologist, optometrist) and `qualifications` (2–160 letters, as on the degree) are saved with the application and checked with the server's own patterns. Never chosen from a list of specialties: the specialty is read from the degree. |
| PRO-02 | The degree is its own document (P3c) | A clinician sends their registration certificate, their degree, an ID and a selfie; Send for checking names the first one missing. A pharmacy, lab or hospital never sends a degree. |
| PRO-03 | Approved | The verified entry carries the profession (an older application: a doctor) and the degrees; `my_doctor` gives them back with the registration year, and how they practise once set. A reviewer can ask for the degree again; only what was named opens. |
| PRO-04 | The selfie is deleted once a person decides (P3d) | Approved or not approved puts the selfie's file in a queue (never while they fix something); the daily erase removes it through Storage and marks it gone. Storage down: it waits for tomorrow, never marked gone. Only the service role reads or empties the queue. |
| PRO-05 | How long checking takes (P4) | The middle of the last 30 decisions in hours, only when there are at least 5; otherwise nothing (never a made-up "about 2 days"). |
| PRO-06 | How they practise (S2) and their tools (S3) | At least one of OPD, procedures, OT, rounds, video, home; tools they turn off by name; the morning brief's time between 5 am and noon. Only a verified doctor. |
| PRO-07 | Their patients (PLIST) | Only people they saw or will see, one row per person (or per person someone manages), the newest name, cancelled visits never count. |
| PRO-08 | Who needs them first | Worse the day after (in 14 days, not seen since) first, then a review past its day (from their own signed "see again in", nothing booked or seen after), then the most recent. Each says why in words. |
| PRO-09 | Search | By name, the letters as typed (no wildcards); over 60 letters refused. |
| PRO-10 | A patient's page (PPAGE) | Each visit with them, its signed plan (a draft is never shown), the day-after answer and how they felt heard. The card's allergies and conditions only when shared for that day's visit. Every look is kept for the patient (at most one line an hour), who sees it in who looked. Another doctor can't open it. |
| PRO-11 | The watchlist (WATCH) | Day-after check-ins due in the last 14 days: worse first, then not answered, then same, then better. Only their own. |
| PRO-12 | Ask them to come back sooner | Only after a visit was seen, once per visit: a note in the patient's inbox with the doctor's words (or "Book a time that works for you"), never a booking made for them. |
| PRO-13 | The morning brief (MBRIEF) | Today's tokens in order, each with their words, whether it's a follow-up, the last visit, worse since, an unopened plan, and doses kept over the 14 days before (from their own prescriptions only). Nothing invented, nothing from another doctor. |
| PRO-14 | Nobody else | The public and patients are refused every Pro function; the setup, the looks and the erase queue can't be read by anyone signed in. |

## Pro in Porcelain, the app (PRO-15–PRO-25, 2026-12-22)

The screens in `apps/patient/lib/screens/pro/` (getting in, the day, the pad, patients and you) on the live desk
(`SupabaseProDesk`); the journeys in `test/journeys/pro_journey_test.dart` run them through the real router on the
stand-in desk that keeps the server's rules (`SampleProDesk`).

| ID | Case | What happens |
|---|---|---|
| PRO-15 | A doctor signs in (J-80) | Signed in with the doctor kind, or reopened, they land in Pro (`partnerHome`: P1, then where they stand), never the older application. Nothing yet: what they practise; nothing chosen says so and saves nothing. A state council asks the state and keeps the council's own name; the specialty is read from the degrees and shown, never chosen. Three papers, then the selfie, then Send for checking, sent once. |
| PRO-16 | Approved (J-81) | What was read from the register (S1), how they practise (S2, at least one), their tools and the brief's time (S3), then Today. Saved together; a doctor with their setup goes straight to Today next time. |
| PRO-17 | The day (J-82) | The next patient on top; Write prescription opens the pad with their shared allergy as a band; Check it once with nothing written says what to add; a medicine needs a time of day; how they'll read it shows live; sign once; sent; Seen marks the visit done and Today reads again at once (its page is kept under the pad, so it listens for the change instead of waiting 20 s). |
| PRO-18 | A medicine with their stated allergy word (J-83) | P19 asks: Choose another takes it off the pad; Keep it, I've checked keeps it, noted on the prescription. Nothing blocks the doctor. |
| PRO-19 | Fixing what a person named (J-84) | Only what was named opens; the rest says "Kept as you sent it."; Send it again before a new document names it and sends nothing; each fix returns to the list (never on through the whole sign-up). |
| PRO-20 | A red flag in the inbox (J-85) | Worse the day after shows first, never with a drafted reply; Ask them to come back sooner sends once (the server refuses a second). |
| PRO-21 | The desk out of reach, nothing read (J-86) | P0 says so with Try again; the patient side is one tap away. |
| PRO-22 | Out of reach after a read (J-87) | Today keeps what was read and says "Showing what was read last". |
| PRO-23 | A small phone at 200% (J-88) | Today, the pad, a medicine and Check it once all work at 360×640 with text at 200%. |
| PRO-24 | Back to the patient side (J-89) | The choice of kind is forgotten on this phone; the Pro side stays on the server; the account decides where the patient side starts. |
| PRO-25 | Patients (J-90) | Who needs them first; a patient's page shows only what they share, with a band saying so, and the look is logged once. |

## Not yet
- A replaced document stays in the person's private folder (only Storage can delete it, and there is no tool for that
  yet) until the account is deleted. The newest one is what's checked.
- No message when it's decided (push isn't set up): the status screen asks again when the app is opened.
- Pharmacies, labs and hospitals have no home yet once approved ("Your partner home is being built next.").
- Reviewers can't be added from the app (on purpose): the founder adds them with SQL.
