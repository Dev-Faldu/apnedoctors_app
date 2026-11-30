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
net and now skips any account whose files are still there. Migration `20261130120000_erase_partner_files`; deployed
together with account deletion, on the founder's yes. The function takes no input and acts only on accounts the
database says are due, so it runs without a person's token (verify_jwt off).

## Not yet
- A replaced document stays in the person's private folder (only Storage can delete it, and there is no tool for that
  yet) until the account is deleted. The newest one is what's checked.
- No admin app: a decision is made on the server (`private.decide_pro_application`). No message when it's decided
  (push isn't set up): the status screen asks again when the app is opened.
- Approved partners have nowhere to go yet: the partner home is next ("Your partner home is being built next.").
