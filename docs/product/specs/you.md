# You: build spec

The screen behind your photo on Today (the plan: "You from the photo"). Who you are on ApneDoctors, your card, your
rules, your notifications, what the assistant may do, your data and your account. Phase 2 of the build order names
"AI controls" here; automations come once their triggers (medicines, reports, visits) and push exist, never as a
pretend feature.

Every sentence on this screen must be true of the app as it is. Where something isn't built (deleting the account,
taking back the care consent) it isn't shown as if it were; those wait on the founder's decisions (days to erase, what
happens to data).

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
- **Account:** Sign out, Sign out and forget me (GI-50, GI-52).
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
