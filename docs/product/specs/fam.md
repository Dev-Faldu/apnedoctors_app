# Fam (wave G, part 2)

From the canvas's fam boards ("fam: your family on one thread", "Add to your fam", "The invite, on Papa's phone",
Y5's guardians) and the blueprint's "I'm okay for an elder living alone". Looking out for an adult in your family,
with their yes. People you manage (a child, or someone without a phone) stay as they are: you look after their care.

**The rules**
- They say yes on their own phone. Nothing is shared until they do, and nothing is pre-ticked: they turn on each thing
  you may see (appointments, medicines today, reports and prescriptions, I'm okay). They can change it or stop any time;
  access stops at once.
- Every time you open something of theirs, it's written in their "who looked" (who, what, when), never its content.
- Fam is 18 and over. Under 18, a parent looks after care with them (the parent's yes and people you manage); a teen
  can't join one and sees why.
- The invite is a code (8 letters and numbers, no 0/O/1/I, good for 7 days) that they send themselves on WhatsApp or as
  a text; we send nothing. The message says how to join and nothing about health.
- "I'm okay": one tap a day for someone who shares it; by 11 am, if it hasn't come, the person looking out gets a note
  ("Papa hasn't said I'm okay yet today. Maybe give them a call."). Push comes with wave B's Firebase project; until
  then the note waits in the inbox.

| ID | Case | Handled |
|---|---|---|
| FM-01 | Your fam | who you look out for (with "Said I'm okay at 8:40" or "Hasn't said it yet today", and what they share), invites still open (the code, send again on WhatsApp or as a text; a code that ran out says so), who looks out for you (what they see), I have a code, who looked, a line about children |
| FM-02 | Invite | who it is (mother, father, grandmother, grandfather, partner, brother or sister, friend, someone else), their name; the code as tiles on one line; send on WhatsApp or as a text; ten open invites at most |
| FM-03 | Say yes | on their phone: enter the code; who asks (their first name only); choose what they see (nothing on); Join; refusals in plain words (doesn't work, ran out, your own code, already in their fam, under 18) |
| FM-04 | What they see of you | change it any time (tap the row or the switch), or stop after a yes; the one looking out can't change it |
| FM-05 | I'm okay | one tap on Today (only for someone who shares it, until they've said it) or on Fam; a second tap keeps the first time; the note by 11 am (pg_cron at 05:30 UTC), once a day |
| FM-06 | Someone in your fam | only what they share: I'm okay, appointments coming up, medicines today (each moment, how many taken), their papers; "opening this is written in their who looked"; stop looking out after a yes |
| FM-07 | Who looked | every look in the last 90 days: who, what, when |
| FM-08 | The walls | only through checked functions after the care consent; tables nobody reads; nobody else opens or ends a link; teens see why |

**Server:** migration `20261207090000_fam` (`fam_links`, `okay_days`, `access_log`; `fam_invite`, `my_fam`,
`fam_member`, `fam_preview`, `fam_join`, `fam_set_shares`, `fam_leave`, `okay_today`, `who_looked`;
`private.fam_okay_check` daily at 11:00 IST; the inbox gains `fam_joined` and `okay_missing`), tests in
`supabase/tests/test_fam.py`.

**App:** `lib/features/fam/` (`fam.dart`, `fam_screens.dart`), routes under `/fam`, the Fam tab on Today's bar, "I'm
okay" on Today, the two notes in the inbox.

## In Porcelain on the live service (2026-12-22)
`lib/screens/patient/p3_fam_live.dart` (`LiveFam` in `live.dart`): FAMHOME, MEMBER (someone who shares, someone you
manage), ADDFAM, ADDFAM-code, INVITE (join, or what someone sees of you), FAMREC, FAMREP, Y5c. The Fam tab and every
older fam route open them. `20261207090000_fam` went live 2026-12-22 (founder: "Deploy fam"), proved by
`test/live/fam_live_test.dart` (J-65) on two test numbers. An account that can't reach it gets `FamView.on` false (writes
answer `fam_off`): "Fam switches on soon", and the people you manage stay. Journeys J-54–J-64
(`test/journeys/fam_journey_test.dart`).

## Still to build
A deep link for the invite (needs the app's link domain), push for the 11 am note (Firebase), a call button on someone's
page (their number isn't shared with you), a guardian's page for a teen (Y5), the family in hospital and discharge
(Y7, Y8; hospitals), one bill for the family (payments), kids' vaccines on India's schedule (a paediatrician).
