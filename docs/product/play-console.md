# Play Console answers, drafted from what the app does (2026-12-28)

A draft for the founder to check and paste. It describes the app as built today. If a feature changes, change this
file. A lawyer should read the health declaration and the data safety answers before the public release.

## Store listing

- **App name:** ApneDoctors
- **Short description (80 characters at most):** Book verified doctors, keep your records, and run your day's medicines.
- **Full description:**

  ApneDoctors keeps your care in one place, for you and your family.

  - Find a doctor near you and book a token. Follow your place in the queue on the day.
  - Your prescription arrives in the app, in your doctor's words, and becomes your day: each medicine at its time,
    with reminders that never name a medicine on the lock screen.
  - Keep your reports and papers as they're printed, with your vaccines and readings, for you and anyone you manage.
  - Fam: the people you choose see only what you allow, and you see who looked.
  - A private space that only you can see.
  - SOS: 112 is always one tap away, with your medical ID.

  ApneDoctors never diagnoses or suggests medicines. Only verified doctors do. In a crisis, call 112, or Tele-MANAS on
  14416.

  ApneDoctors is not a medical device and doesn't diagnose, treat or prevent any condition. It isn't for emergencies.

- **Category:** Medical. **Contact email:** dev.faldu@apnedoctors.in (the grievance officer).
- **Terms of use:** `https://apnedoctors.in/terms.html` (the Terms people agree to in the app, `site/terms.html`).
  **Website:** `https://apnedoctors.in`.
- **Privacy policy:** `https://apnedoctors.in/privacy.html` (once the site is on, `launch.md` step 3).
- **Account deletion URL (Data safety):** `https://apnedoctors.in/delete-account.html`.
- **Graphics** (`docs/store/`): app icon `icon-512.png`; feature graphic `feature-graphic.png`; phone screenshots
  `screenshots/01-welcome.png` … `07-sos.png`, in that order.
- **App access (for Google's reviewer):** "Sign in with the phone number below; the code is fixed for review." Give one
  of the three Supabase test numbers and its code in Play Console yourself (Supabase → Authentication → Phone shows
  them; never in the repo). Say that booking shows "No doctors here yet" until doctors are verified.

## Data safety

Data is encrypted in transit (HTTPS to Supabase), and people can ask for deletion (in the app, Profile → Export and
delete, or on the deletion page). Nothing is sold, and nothing is used for ads. "Shared" here means sent to a third party
the person didn't choose. Data the person sends to a doctor, pharmacy, lab, hospital or ambulance they picked counts as
something they asked for, not as sharing, under Play's own definition.

| Play's category | Collected? | Why (Play's purposes) | Optional? |
|---|---|---|---|
| Personal info: name | Yes | App functionality, account management | Required |
| Personal info: phone number | Yes (phone sign-in) | Account management | Required for phone sign-in |
| Personal info: email address | Yes (Google sign-in, once it's on) | Account management | Only with Google |
| Personal info: other info (birth month and year, gender) | Yes | App functionality | Required |
| Health info (visits, prescriptions, medicines and doses taken, reports and papers, vaccines, readings, the private space, check-ins) | Yes | App functionality | Optional (only what they use) |
| Messages (with their doctor; doctors' network messages) | Yes | App functionality | Optional |
| Photos and files (photos and PDFs of reports; a doctor's or partner's papers and selfie) | Yes | App functionality | Optional |
| Photos and videos: videos (a verified doctor's own short, recorded with sound, shown on Discover) | Yes, doctors only | App functionality | Optional |
| Contacts (who to call, on the medical ID, as they picked or typed) | Yes | App functionality | Optional |
| Precise location | Yes, only when they ask for an ambulance (sent to that request), or a doctor sets their clinic's place | App functionality | Optional |
| Approximate location | No: places near you are sorted on the phone, and the location is never sent | | |
| App activity (who opened a record, the doctor's assistant log as fixed codes) | Yes | App functionality, security | Required |
| Financial info, web history, audio files on their own, calendar, device IDs | No | | |

Not collected even though the app asks for it: notifications permission (reminders are set on the phone itself).

## Health apps declaration

- **What it does:** helps people book doctors and follow their visits; keeps the records they add; turns a doctor's
  signed prescription into reminders at the times the doctor wrote; a private space where people log their own days;
  for verified doctors, a prescription pad and their own patients' visits.
- **What it doesn't do:** it doesn't diagnose, name conditions, suggest medicines or doses to patients, or treat anyone.
  It isn't a medical device. The doctors' decision-support part (CDS1) is switched off and shows nothing.
- **Who it's for:** ages 13 and over; 13–17 need a parent's yes in the app before chat, posts or medicines.
- **Crisis:** words about crisis are answered first with Tele-MANAS 14416 and 112, before anything else.
- **Doctors:** each one is checked by a person against their council's register before patients can see them.

## Content rating and target audience

- Target age groups: 13–15, 16–17 and 18 and over (not under 13: under 13 sees "See you at 13" and nothing is kept).
- Content rating questionnaire: medical information; no violence, gambling or user-to-user chat between patients
  (patients never talk to other patients); messages only with a doctor who has seen them.
