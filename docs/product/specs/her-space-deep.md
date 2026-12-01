# Her space, in depth (wave F)

The blueprint's wave F: her space made deep, from the canvas rows H2–H15, read first. HS1 (her home: her ring, period
started or ended, how's today, her safe circle) is in [her-space.md](her-space.md); this is everything under it.

**The rules (they never bend)**
- Everything it says comes from what she logged or what her doctor gave her. It never diagnoses, names a condition,
  or suggests or doses a medicine. Her likely fertile days are a guess from her own cycles, said to be a guess and
  "not birth control". Weeks pregnant come only from the due date her doctor gave.
- Nothing about trying, pregnancy, after a birth, a loss or her changes for anyone under 18: no tile, no headline, no
  screen ("this part is for later."), and the server refuses those functions too (`not_for_age`).
- A loss puts everything about pregnancy away at once (the due date goes, her space moves to "just care") and her space
  speaks gently for 60 days.
- Her lock screen only ever says "A note for you." Telling someone is a draft she changes and sends herself; we send
  nothing.
- Tele-MANAS 14416 and 112 are one tap away after a birth and after a loss, always (not only when she says she's low).
- Lines marked `gynaeReview` in `her_deep.dart` (what's happening at a first period, what to use, the signs worth a
  doctor's look, the fertile-day guess, PMSMA) wait for a gynaecologist's yes before release.

| ID | Case | Handled |
|---|---|---|
| HD-01 | Log today | flow (spotting, light, medium, heavy), cramps (none, a little, strong, stops my day), what she used (pad, cup, tampon, period underwear), each optional, tap again to clear; Save today; what she logged is there when she comes back. Pain that stops her day points to worth a doctor's look. A cup in today: a private nudge 8 hours on, set on this phone ("A note for you."), gone when she switches away from the cup, quiet nights kept. The server keeps 7 days back at most, never the future. |
| HD-02 | Tell someone | Mumma, Didi, Papa, a teacher, a friend; a first draft in plain words for each; she changes any word (her words stay when she picks someone else); two other ways to say it; Send on WhatsApp (wa.me, she picks the chat) or as a text. After a loss: her own draft, no teacher. |
| HD-03 | Her first period; worth a doctor's look | what's happening, what she can use (pad, period underwear, cup), when to see a doctor, Childline 1098 one tap, Tell someone you trust. Worth a doctor's look: the canvas's signs in her own words, "none of them is your fault", a teen may take a grown-up, Call 108, Find a women's doctor (Find, women's health). Neither reads the server. |
| HD-04 | Likely fertile days, the maths | only from her own learned cycle (two cycles at least): the day ovulation usually falls is about 14 days before the next period; the five days before it and that day. Never for a teen; nothing without her length. |
| HD-05 | Trying | her cycle as dots with the likely days in rani and today ringed, "Days 11 to 16 of your cycle", "a guess from your last 2 cycles, not a promise. It isn't birth control.", today's cycle day; an ovulation test today (not yet, negative, positive; adults only on the server); talk to a gynaecologist. Not enough cycles: it says what it needs, no guess. |
| HD-06 | Pregnant, week by week | weeks and days from the due date (40 weeks to that date), weeks to go ("any day now" past it), forty beads; the free PMSMA check-up on the 9th of every month at government health centres; "your visits are with your doctor"; Call 108; Change the date; I lost my pregnancy. |
| HD-07 | Her changes | hot flushes, sleep trouble, mood dips, joint aches: none, a little or a lot, saved on each tap (adults only); the week as dots (not said, none, a little, a lot); her last cycles as she logged them; Share with your doctor as text. |
| HD-08 | Her dates, within reason | the due date her doctor gave (a week back to 300 days on) and the day her baby arrived (up to 400 days back, never the future), a day or a week at a time (a screen reader turns each up and down). A due date ends a loss's quiet. |
| HD-09 | After the birth | "you matter too": day N since your baby arrived; this week, mostly (mostly okay, up and down, low a lot, not myself); low or not myself: "you don't have to carry this alone" and Tele-MANAS one tap; the crisis line with 14416 and 112 always; your check-up after the birth with a women's doctor. |
| HD-10 | A loss | asked gently ("we're so sorry", Put it away / Not now); then gentle days: talk to someone now (Tele-MANAS), tell someone for me (one message), your doctor; nothing about pregnancy on the screen. |
| HD-11 | The walls | the same walls as HS1: only a woman confirmed with Aadhaar, after her care consent, through checked functions; tables with no grants. A teen never sees an adult part's name, even while it loads. |
| HD-12 | Yours, only yours | how her lock screen looks ("A note for you."), what we promise (never for ads or sold, never in the family view, the assistant can't read it, a parent can't see it under 18), locking with face or fingerprint said as next; Delete all my cycle data after a yes (periods, days, logs, dates; her space stays; the phone's cup nudge goes too). |
| HD-13 | Tiles on her home | MORE FOR YOU under her private line, by where she is: her stage's own part first (first period, trying, pregnant, after a baby, changes), Log today while she tracks, first period and tell someone for a teen, worth a doctor's look, where you are now, yours only yours. |
| HD-14 | Where you are now | the stages for her age (six for an adult, three for a teen), one tap changes it and says it's saved; I lost my pregnancy while pregnant; gentle days while a loss is recent. |
| HD-15 | When it goes wrong | can't load: says so with Try again; a save that fails: "That didn't save. Check your connection, then try again."; nothing is changed on the phone until the server says yes. |

**Server:** migration `20261204090000_her_space_deep` (`her_logs`, `her_life`; `my_her_more`, `her_log_body`,
`her_log_change`, `her_after_mood`, `her_set_life`, `her_lost_pregnancy`, `her_clear_all`), tests in
`supabase/tests/test_her_deep.py`. **Not deployed: waits for the founder's yes.**

**App:** `lib/features/her/her_deep.dart` (the parts, models, the maths, every word, the service),
`her_deep_screens.dart` (one screen per part), tiles on `her_home_screen.dart`, the route `/her-space/:part`.

## Still to build from these rows
Ask anonymously and a woman doctor answering (verified women doctors, after Pro has them), the plain-box period kit
(pharmacies), locking her space with face or fingerprint, the first-period moment logged from "it's here" on her ring,
safe circle contacts of her own, and a gynaecologist's review of every `gynaeReview` line.
