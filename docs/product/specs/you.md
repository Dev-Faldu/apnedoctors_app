# You: build spec

The screen behind your photo on Today (the plan: "You from the photo"). Who you are on ApneDoctors, your card, your
rules, your notifications, what the assistant may do, your data and your account. Phase 2 of the build order names
"AI controls" here; automations come once their triggers (medicines, reports, visits) and push exist, never as a
pretend feature.

Every sentence on this screen must be true of the app as it is.

## The screen
- From your photo on Today, it slides up; Back or a swipe down returns (YOU-01). **"you."**
- **Your profile card:** your initial in a die-cut sticker, your name, your number masked (`+91 98•••••210`), your
  space ("her space", "his space", "your space"; her space opens from here), "Here since November 2026" (from the
  account). A piece the app doesn't know is simply left out (YOU-02).
- **Your card:** your emergency card, small and tilted; **Show it** and **Change it**. No card yet: **Make your
  emergency card**. Saving a change comes back here, never to setup's next step (YOU-03).
- **Your rules:** "You agreed to care on 29 November 2026." Two switches, as on Your rules (GS5): Help make
  ApneDoctors better, Approved health research; each saves at once (`record_consent` / `withdraw_consent`) and goes
  back with a note if it can't (YOU-04). A teen without a parent's yes is told a parent says yes first (YOU-05).
  **Read the privacy notice**.
- **Notifications:** visits, medicine times, family, handled for you, quiet nights; each saves at once
  (`save_notification_choices`, keeping what the phone allowed); "Your phone decides whether taps can show at all."
  (YOU-06).
- **The assistant:** **Use the assistant** (on this phone). What it does, in plain words, each line true of the code:
  - "It reads your first name and whether you're under 18. Nothing else." (`chatPrompt`)
  - "It keeps no words: one line per question, when and how it ended." (`assistant_log`)
  - "It forgets your questions when you close Ask." (the conversation lives only in the open sheet)
  - "While we're testing, it runs on NVIDIA's trial service. Don't type anything you'd rather keep private."
  - "SOS on Today always works, with or without it."
  Off: Ask on Today says it's off, with **Turn it on**; the card's "Say it in your words" is hidden (YOU-08).
- **Your data:** "Who looked: only you. No doctor or family member can see your health details yet." **Download it
  all**: a file with everything this app can read about you (profile, rules, space, card, notifications, her space
  logs if any), through the phone's own share sheet; it goes nowhere else (YOU-10, YOU-11).
- **Account:** Sign out, Sign out and forget me (GI-50, GI-52), **Delete my account**.

## Deleting your account (decided 2026-11-29)
The founder asked for the recommendation and left it to us: **30 days, then erased.** Asking locks everything at once
(every consent is taken back, so no care function reads or keeps anything: each checks the care consent), and the
account is set to be deleted 30 days on. Signing in before then shows the date with Keep my account; their consents stay
taken back, so they agree to their rules again before anything is used. A daily job (00:30 IST) erases every account
whose day has come; everything theirs goes with it (every table references the profile `on delete cascade`).
**Taking back the yes to care is the same request:** caring for your health is what the account is for, and the DPDP
Act asks that data stop being used and be erased once consent is withdrawn, unless a law needs it kept (none does yet).
A lawyer should confirm before launch. An account on hold can't schedule its own deletion (it writes to the grievance
officer). Migration `20261130100000_account_deletion` (`request_account_deletion`, `private.erase_due_accounts`).
Pro applicants' uploaded documents (Storage) aren't rows and need their own erasing, built with the doctors' sign-up.

- In You: **Delete my account** (Account) and **Take back your yes to care** (Your rules) open the same sheet: "delete
  your account?" / "take back your yes to care?", then plain lines: nothing about you is used from now; in 30 days all
  of it is erased for good; changed your mind, sign in before then and choose Keep my account; "Want a copy? Download
  it all first." **Delete my account** / **Take it back**, or **Keep it**. Asked: "set to be deleted.", the day (India's
  date), Okay: signed out, and this phone forgets the account.
- The privacy notice now says it (version 3, `privacy-v3-2026-11-30`): "When you ask us to delete it, nothing about you
  is used from that moment, and everything is erased 30 days later (sign in before then to keep it)…".
- Footer: "Questions or a complaint? Write to our grievance officer, [NAME], at [EMAIL]." (the notice's marked legal
  blank) and "In an emergency, call 112."

## Edge cases
| ID | Case | What happens |
|---|---|---|
| YOU-01 | Opened from your photo; Back | slides up; Back returns to Today |
| YOU-02 | Something unknown (no last name, no date yet) | left out, never guessed |
| YOU-03 | Change it / Make your card from You or Today, then save | back where you came from (fixes: it used to open notifications) |
| YOU-04 | A switch can't save | it goes back as it was, with "That didn't save. Try again in a moment." |
| YOU-05 | A teen without a parent's yes turns on an optional use | "A parent needs to say yes first." |
| YOU-06 | A notification choice changes | saved at once; the phone's own permission is kept as it was |
| YOU-07 | The account can't be reached while loading | each part says so with Try again; nothing shows made-up values |
| YOU-08 | The assistant turned off, then on | Ask says it's off (with Turn it on); the card pill hides; on again, both come back |
| YOU-09 | What it says about the assistant | matches the code (tested against the prompt and the log's columns) |
| YOU-10 | Download it all | one file, named with today's date, shared only through the phone's share sheet |
| YOU-11 | The export | only your own rows (the server allows nothing else); notes what isn't in it (the assistant log) |
| YOU-12 | A switch tapped twice quickly | one save at a time, the last choice wins |
| YOU-13 | 360×640 and 390×844, text 100% and 200% | nothing overflows |
| YOU-14 | Reduced motion | still, nothing ticking |
| YOU-15 | Screen reader | every switch and button labelled with what it does |
| YOU-16 | Asking to delete | the day is set 30 days on; every consent is taken back |
| YOU-17 | Locked at once | care functions refuse straight away (the care consent is gone) |
| YOU-18 | Asking twice | the first day stays |
| YOU-19 | Keep my account within the 30 days | active again; consents stay taken back until they agree again |
| YOU-20 | The daily job | erases only accounts whose day has come, and everything theirs with them |
| YOU-21 | An account on hold | can't schedule its own deletion; writes to the grievance officer |
| YOU-22 | Who can erase | only the server; nobody can ask for someone else |
| YOU-23 | Delete my account tapped | says what happens first; Keep it asks nothing |
| YOU-24 | Asked | the day it will be erased (India's date); Okay signs out and forgets this account on the phone |
| YOU-25 | Take back your yes to care | the same sheet, said as what it is |
| YOU-26 | Signing in after keeping the account | Your rules first, then where setup stands |
| YOU-27 | It can't be asked (not on the server yet, on hold, failed) | said plainly; nothing changes |
