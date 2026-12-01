# The companion, wave A

The heart of the app, from the plan's phase 2 and the blueprint
([ApneDoctors 2026: the companion, researched](https://claude.ai/artifact/3bgKjku7rTDAv46jeA6qzo)): Ask that does the
work with your yes, automations that notice things for you, "Handled for you", what the assistant may read and
remember, and SOS done properly. Canvas rows read first: AI1–AI6 (AiDoes, AiAutos, AiBuild), ProfileAi, the SOS rows.

**The rules that never bend**
- The model never sees your visits, medicines or people. It turns your words into one step; the phone matches that step
  against your own records. It reads your first name, whether you're under 18, and the facts you chose to save.
- Nothing that books, moves, cancels, remembers or switches something happens before your yes. Marking your own dose
  runs at once, with Undo. Paying and sharing records will always ask, every time (not built yet).
- Automations tell; they never pay, share, book or decide. They run on our server and leave a note in your inbox.
- No guilt, streaks or fake urgency: a strip "running low" only when the course still needs more than is left; your own
  dose nudge is off until you turn it on.
- The crisis screen runs before any model, in every mode. A step's words pass the reply check (no diagnosis, condition
  or medicine words); a step whose words fail becomes a plain safe reply.

## AG · Ask that does things

| ID | Case | Handled |
|---|---|---|
| AG-01 | "book Ba's eye check on friday morning" | kind eyes, who "Ba", the coming Friday, morning |
| AG-02 | The model names someone, a doctor, a medicine or a fact she never wrote | dropped (each free word must be her own) |
| AG-03 | Unknown intent or kind; a reply naming a medicine | chat; general medicine; replaced by the safe reply |
| AG-04 | Days | today, tomorrow, the next weekday (today included), dates up to 14 days on; nothing else |
| AG-05 | Open or automation without its needed part | a plain reply |
| AG-06 | The app reads the step; a chat step is a reply | `askAnswerFrom` |
| AG-07 | "Ba", "my nani", "mummy" | a managed person by first name, or by relation when only one person is related that way |
| AG-08 | Book | the first free token on the day and part asked, at least 15 minutes ahead; the card shows when, where, fee, for whom; nothing booked until Yes; who she doesn't manage, or no free token, said honestly with a link to look |
| AG-09 | Move, cancel | the one coming token she named (doctor, person, or her only one); more than one: "pick in Care"; her switch off: nothing with her visits |
| AG-10 | Mark a dose | that moment's open medicines marked taken or skipped at once; Undo takes them back; nothing due, already marked, or someone she doesn't manage: said |
| AG-11 | Remember, switch an automation, open a place | wait for yes; "already remembers that"; memory full; unknown place: a plain reply |
| AG-12 | In the sheet | the step is a white card: Yes (vermilion) or Not now; done: a green edge, the outcome, a link, Undo; every yes, no, failure and undo goes in her log |

## AI · what it may read and remember

| ID | Case | Handled |
|---|---|---|
| AI-01 | What it may use | your visits and medicines (on this phone), what you asked it to remember; both on by default; saved at once |
| AI-02 | Memory | only facts you said yes to, 2–200 characters, never twice, at most 50; forget one or everything |
| AI-03 | Its log | one line per thing done, declined, failed or undone; only yours; 120 an hour at most |
| AI-04 | You → AI and automation | the two switches, the memory with Forget, every automation for you and for each person you manage, everything it did |

## AU · automations (built in, wave A)

| ID | Automation | When | Default |
|---|---|---|---|
| AU-01 | Switches | for you or someone you manage; no row = the default | all on, except your own dose nudge |
| AU-02 | A new plan arrives | a doctor signs a plan for a visit you booked (last day) | on |
| AU-03 | A token tomorrow | from 6 pm the evening before: doctor, time, be there by (15 minutes before) | on |
| AU-04 | The doctor's check-in | from 8 am on its day, until answered | on |
| AU-05 | Running low | 5 or fewer left and the rest of the course needs more; once per count you set | on |
| AU-06 | A dose not marked | an hour after breakfast, lunch or dinner; "later" that hasn't run out isn't missed; one note per person and moment | on for people you manage, off for you |
| AU-07 | No yes to care, or the account isn't active | nothing runs | always |

The engine (`private.run_automations`) runs every 10 minutes with pg_cron and only ever writes notes. Phone
notifications come with push (wave B); until then the notes wait on Today and in the inbox, said honestly.

## CO · Handled for you, and SOS

| ID | Case | Handled |
|---|---|---|
| CO-01 | Everything the screens need | `my_companion`: settings, memory, automations, the last 7 days of notes, 30 days of actions, today's count |
| CO-02 | The inbox | today first, then earlier; each note opens where it belongs (Care for tokens and check-ins, medicines for plans, stock and doses) |
| CO-03 | Seen | opening the inbox marks the notes seen; only your own |
| CO-04 | Today | "Handled for you today: N things" only when something was handled or a note waits, with the newest line and "N new" under the words |
| CO-05 | 112 | hold until the ring fills (about a second); a quick tap doesn't call; a screen reader's double tap calls at once; 108 and the helplines one tap |
| CO-06 | Tell my people | a text to the people on your card with a map link from this phone; you send it; location asked only then; without location the text still goes and the sheet says to tell 112 where you are |
| CO-07 | I'm safe now | after telling them, one tap tells them it's over |
| CO-08 | Emergency rooms near you | our places with a 24-hour emergency, nearest first when the location is known, directions in the maps app; none: "call 112 or 108: they know the nearest" |

## Not in wave A (said honestly, in the blueprint's waves)
Push and the lock screen (B), the drawn map, travel time and heat and air (C), making an automation from a sentence,
paying and sharing with a yes, her space in the assistant (she decides), voice beyond the keyboard's own mic.
