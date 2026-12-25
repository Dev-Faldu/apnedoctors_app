# ApneDoctors Mind, and his space (wave F, part 2)

The blueprint's wave F is her space, his space and Mind. Her space is in [her-space-deep.md](her-space-deep.md); this is
the other two. ApneDoctors Mind follows the canvas rows MN0–MN3 (the tile on Today, one slow minute, talk to someone, what's
coming and our promise) and the blueprint's line: "a daily check-in in one tap; talk to a person; crisis screen before
everything; words stay private". His space has no canvas boards; it follows the blueprint: "sleep, stress and fitness
without weight targets; quitting tobacco (the national quit line); a men's mental-health door that doesn't feel like one".

**The rules**
- No scores, streaks, verdicts or diagnosis. A check-in is one tap; the week shows her own taps as drawn marks.
- Words never reach the server. The journal lives in the phone's Keychain or Keystore (`flutter_secure_storage`), is
  screened on the phone with the server's own crisis patterns (a test fails if the two lists ever differ), and goes
  with sign out. Check-ins on the server are a mood and up to four known words ("work", "sleep"), nothing typed.
- Heavy moments get people, not features: really low brings Tele-MANAS 14416 (and Childline 1098 for a teen) one tap
  away; three heavy days in a week bring talking and a psychologist close. Crisis help and booking a real professional
  are always free.
- His space: no calories, no weight, no targets. Quitting has no "streak lost": "Had one?" moves his quit day to today and
  nothing is counted against him. The National Tobacco Quit Line is 1800-11-2356 (printed on packs in India; re-check
  every 6 months with the other helplines).
- Mind and his space are never in the family view, never for ads, and the assistant can't read them.

| ID | Case | Handled |
|---|---|---|
| MN-00 | Where it lives | a tile on Today for everyone ("ApneDoctors Mind · How are you, really? One tap."); it never nags |
| MN-01 | Check in | great, good, okay, low, really low (drawn marks, no faces); one tap saves, again replaces; then what it's about (work, studies, family, friends, love, money, health, sleep; up to four, or none); a reply for each, calm (never a green tick) for low and really low |
| MN-02 | Your week | seven days, her mood's mark on the days she checked in, a faint ring on the others; the last 30 days kept on the server |
| MN-03 | Heavy days | low brings one slow minute and talk to someone; really low brings Tele-MANAS (and Childline for a teen); three heavy days in her last seven: "3 heavy days this week, by your own check-ins. Talking to someone helps, and it's free." with talk and see someone |
| MN-04 | One slow minute | breathe with the a: in 4, hold 2, out 6, a minute; nothing logged; reduced motion shows the steps still; I'm done |
| MN-05 | Your journal | only on this phone; kept newest first (100 at most), each deletable, clear it all after a yes; the phone's crisis screen answers crisis, abuse, emergency, cyber, eating and low words with the server's own words and one-tap numbers; signing out clears it |
| MN-06 | Talk to someone | Tele-MANAS 14416 (the dock), Childline 1098 for a teen, 112, see a psychologist or psychiatrist (Find, mind); a therapist by video comes next |
| MN-07 | Forget | forget every check-in after a yes |
| MN-08 | Your data | Download it all carries the check-ins, his days and her space in depth; it says the journal never leaves the phone |
| MN-09 | When it goes wrong | can't load: says so with Try again; a save that fails: what to do next |
| HM-00 | Where it lives | his Today: his space's tile (its ring of indigo dots with the lock) beside his card; your space the same in haldi |
| HM-01 | His day | three taps: sleep (rested, okay, rough night), stress (calm, some, a lot), moved (walked, workout, sport, yoga, rest day); each saves at once and taps off again; 7 days back at most on the server, never the future; a rough night or a lot of stress opens "Head full? One slow minute, or talk it out." |
| HM-02 | His week, your topics | three rows of seven dots (full: rested, calm, moved; half: in between; faint: rough or a lot; ring: not said) with the key in words; your space puts your topics first (your mind, women's health doctors) |
| HM-04 | Quit tobacco | what he uses (cigarettes, bidi, gutkha or khaini, vape, hookah) and his quit day (a year back to 30 days on, a day or a week at a time); the National Tobacco Quit Line one tap |
| HM-05 | After the quit day | "12 days since your quit day", or "your quit day is in 7 days"; a craving: one slow minute; had one? after a yes his quit day is today, nothing counted |
| HM-07 | Yours, only yours | the promises, Tele-MANAS and 112, clear my space after a yes (his days and his quit plan; the space stays) |
| HM-09 | When it goes wrong | as MN-09 |

**Server:** migration `20261205090000_mind_and_his_space` (`mind_checkins`, `space_days`, `quit_plans`; `my_mind`,
`mind_check_in`, `mind_forget`, `my_space_home`, `space_log_day`, `quit_set`, `quit_again`, `space_clear`, each after the
care consent), tests in `supabase/tests/test_mind.py`.

**App:** `lib/shared/safety_screen.dart` (the crisis screen on the phone), `lib/features/mind/` (`mind.dart`,
`mind_screens.dart`, routes `/mind` and `/mind/:part`), `lib/features/space/space_home.dart` and
`space_home_screen.dart` (routes `/my-space`, `/my-space/quit`), the tiles on Today.

## Still to build
A verified therapist by video (verified psychologists in Pro first), sleep from a watch (Health Connect and HealthKit),
calm sessions, asking a verified doctor anonymously (needs doctors answering), and a doctor's look at his space's words
and the mind replies before release.
