# Her space: build spec

> **Look replaced (2026-11-30):** her space is a detail page in the one design system: Back and HER SPACE, the headline
> with the a beside it, then her ring on a white card (a dot for each day: her period in vermilion, the days since in
> rani, the days to come faint, today ringed; her day big in the middle), feelings as round chips with line icons, the
> shield for her safe circle. The lotus, alpana, diya, petals, day sticker, brushstroke and mood stickers described below
> are gone; "your lotus." is now "your rhythm.". The content, motion of the dots arriving and edge cases stand.

Her space is the private place for girls and women, from the first period to menopause (the plan: Claude Doc
"ApneDoctors: the whole app, decided", section "Her space"). It feels like an elder sister who knows things, never a
tracker that judges. The canvas boards (`HerSpace`, `HerLog`, `HerPrivate`, `HerFirst`, `HerDoctor`, `HerSafe` …) are
references only. **Who opens it (founder, 2026-12-22, "Woman now, Aadhaar soon"):** anyone who chose Woman in About you,
until the Aadhaar offline check (`verify-woman`, see `getting-in.md` GS6) is put at the door with one switch; an Aadhaar
answer on file always wins. **Where it lives:** private in her account; only she can open it; it helps make ApneDoctors
better only through her opt-in (`improve`, name taken off). The real app's screens: `p3_her_live.dart` (Porcelain).

Built so far: **HS1 the lotus (home)**, with her safe circle as a sheet. Next, in the plan's order: log today in full
(flow, pain, what she uses), first period, ask privately, worth a doctor's look (needs a gynaecologist's approval of
its list), yours only (face lock, disguise, sharing dates, delete everything), the period kit.

## HS1 · the lotus (home)

**Where it opens.** Right after the space welcome: "your space is ready." → **Open my space** (Later goes on with
setup). Back returns to the welcome. Later it opens from the lotus tile on Today.

**How it looks** (founder, 2026-11-29: "very aesthetic for Gen Z girls, most beautiful"). Her space has its own mood
inside Kalighat pop: a blush that fills the top of the screen and fades into paper, a few loose petals drifting through
it, the lotus's rose and haldi leading, ink outlines heavier on one side, painted white dots.

**What she sees.**
- A top bar: back, a small blooming lotus and "her space", and her **safe circle** (a ring of painted dots holding a
  beating heart).
- **Her cycle as an alpana round the lotus**, one petal for each day, clockwise from the top: the days she bled are
  laid in vermilion powder, the days since in rose powder (each petal has its own grains, like rangoli), the days to
  come wait as chalk dots, and **a diya burns beside today's petal**. An ink dot border (every sixth dot vermilion)
  holds it, a rose band of white dots sits round the lotus, a warm glow behind. Before her own length is known the
  ring has 28 petals, as a drawing only (no number is ever said); a long cycle grows it to her day, up to 45 petals.
  The a sits in the lotus's heart.
- **A tilted "day 13" sticker** on the ring (ink, the number in haldi; vermilion while her period is on), with a white
  die-cut edge and painted dots inside. It takes the bottom corner farther from today's diya.
- A headline and a line, from her own logs only:

  | When | Headline | Line |
  |---|---|---|
  | Nothing logged | your lotus. | Tell it when your period starts. It learns your rhythm from you, nobody else. |
  | First period hasn't come (girls) | when it comes, you'll be ready. | Nothing to track yet… you won't be alone. |
  | Her very first period, logged | it's here. you're okay. | It comes to every girl, in its own time. Tell someone you trust when you're ready. |
  | Period, day 1 | day 1. be gentle. | Rest when you can. Tell it when your period ends. |
  | Period, day n | day n. | Your period, day n. Tell it when it ends. |
  | Between, Energetic around today in 2 of her last 3 cycles | your strong days. | Day n. In your last cycles, you felt energetic around now. |
  | Between | day n. | Her rhythm so far (below). |
  | Pregnant, just had a baby, just care | your space, your pace. | How you feel each day stays here, only for you. |

  Her rhythm: one start → "Log your next start and it begins to learn your rhythm."; one cycle → "One more start and
  it knows your rhythm."; two or more → "From your logs, your cycles run about N days. The next one, in about M days."
  Past her usual day only the length is said: **no "late", no warnings, no fake urgency.**
- The headline's key word gets **a haldi brushstroke behind it**, laid like a painter's highlight ("your **strong**
  days.", "be **gentle**.", "day **13**.").
- **How's today?** Six **die-cut mood stickers**, three to a row, each a little tilted and its own shape: a sun
  (Energetic), a pebble with still waves (Calm), a round with a knot (Cramps), a cloud with a sad face and falling
  drops (Low), a flower with dots (Acne), a moon with one eye open and a twinkling star (Can't sleep). Unpicked they
  are cream with a hint of their colour; picked they fill with their pastel, bounce on and keep a small life. Saved
  quietly after a short pause; a tick and "Saved. Only you see it." appear beside the question.
- A blush card with a lock: "Only you can see this. Not your family." (a teen: "Not your parent, not your family.").
- The main action, docked, with a white drop: **My period started today** (and *It started earlier*: the last two
  weeks as a tile calendar, weekday small and date big, then Save), or while it's on, **My period ended today** (and *It ended earlier*: the days since it started). After a
  start, *Not yet? Undo* replaces the second line for 10 seconds. A girl waiting for her first period gets **My first
  period came**. Pregnant, just had a baby and just care have no period button.
- **Her safe circle** (sheet): free calls, day or night, one tap each. Adults: 181 Women helpline, 112 Emergency,
  14416 Tele-MANAS. Under 18: 1098 Childline first, then the same three.

**Motion.** The page rises out of the paper with a soft bloom; the dot border arrives round the circle, the lotus
opens petal by petal, the a hops into its heart, the day petals are laid one after another, the diya lights and the
day sticker lands with a turn; then the brushstroke is laid behind the headline's word. The diya flickers, petals
drift, a picked sticker bounces on. A start sends a ring out from
day 1 (with a haptic). Reduced motion: everything in place, nothing ticking.

**Data.** Migration `20261129180000_her_space_home.sql`: `her_periods` (start, end) and `her_days` (feelings per day),
no policies and no grants; only `my_her_space`, `her_period_started`, `her_period_ended`, `her_period_undo` and
`her_log_day`, each for the signed-in woman alone after the care consent and her Aadhaar check. Days are India's days
(IST). Nothing here reaches a guardian, family, analytics or the assistant. Deleting the account deletes her logs.

## Edge cases

Server (`supabase/tests/test_her_space.py`):
- [x] HS-01 Only a confirmed woman with the care consent gets in (`consent_needed`, `her_needs_check`; a man is refused).
- [x] HS-02 A new space is empty and says where she is; without the welcome it still opens.
- [x] HS-03 Period started is one tap; a second tap, or a day inside a period she logged, changes nothing (`already`).
- [x] HS-04 She can say it started up to 60 days back, never in the future (`day_out_of_range`).
- [x] HS-05 Period ended closes the latest one, or moves its end; none to close (`no_period`); 3 weeks on (`too_long`).
- [x] HS-06 Undo forgets the start; undoing twice is fine.
- [x] HS-07 How's today keeps only known chips (`feeling_unknown`), this week only; nothing picked clears the day.
- [x] HS-08 The lotus reads a year of periods and the days she asks for.
- [x] HS-09 Nobody else can read or write it (other women, anyone signed in, the public).
- [x] HS-10 A teen is told she is a teen; her parent has no way in.
- [x] HS-11 Deleting the account deletes her logs.

App (`test/features/her_rhythm_test.dart`, `her_home_test.dart`, `space_test.dart`, goldens `test/goldens/her/`):
- [x] HS-20 Nothing logged: your lotus, one tap to say it started.
- [x] HS-21 Started today: day 1, be gentle, an undo for 10 seconds; undo puts the lotus back.
- [x] HS-22 It started earlier: two weeks of days, newest first; the sheet closes from its scrim without saving.
- [x] HS-23 Ended (today or a day since it started): between periods.
- [x] HS-24 An open period older than 10 days reads as between periods (she may have forgotten to end it).
- [x] HS-25 Her rhythm only from her logs: gaps under 15 or over 60 days are left out; her last six cycles; no late talk.
- [x] HS-26 Strong days only from her own Energetic, in 2 of her last 3 cycles; never during a period.
- [x] HS-27 First period: waiting, then "it's here. you're okay."
- [x] HS-28 Pregnant, just had a baby, just care: no period tracking, only how she feels.
- [x] HS-29 How's today saves once after a pause; offline, her chips stay and she is told it didn't save.
- [x] HS-30 Her space can't be read: says so; Try again opens it.
- [x] HS-31 Refused by the server: plain words, never a code; nothing changes.
- [x] HS-32 Safe circle: Childline first for a teen; one tap calls (`tel:`).
- [x] HS-33 A teen is told her parent can't see it.
- [x] HS-34 A quick double tap on started saves once.
- [x] HS-35 Nothing overflows at 360×640 and 390×844, text 100% and 200%.
- [x] HS-36 Reduced motion: everything still, nothing keeps ticking.
- [x] HS-38 A start inside a period she already logged changes nothing and offers no undo.
- [x] HS-39 Your space is ready → Open my space opens the lotus; back returns; Later goes on with setup.
- [x] HS-40 The day changes while her space is open (midnight in India): today moves on its own (read again at
  India's midnight, a journey test).
- [x] HS-41 Lock screen reminders read "A note for you", never the topic (with notifications, GS8; HD-01 HS-41).

## Who opens it (HO, migration `20261208090000_her_space_open`, live since 2026-12-22; proved live, J-79)

- [x] HO-01 A woman from About you opens her space while the Aadhaar check isn't at the door; a teen girl gets only her
  age's stages (first period waiting, not trying). `supabase/tests/test_her_open.py`; journey J-66.
- [x] HO-02 A man, Transgender or "I'd rather not say" don't open it on About you alone; Today shows a man his space and
  the others their own space, never a "for women" door; opened anyway, it says plainly it's for women. J-67, J-68.
- [x] HO-03 An Aadhaar answer on file wins both ways (F or T opens, M doesn't, whatever About you says). Test HO-03.
- [x] HO-04 The switch puts the check at the door: About you alone no longer opens it, an F check reopens it and her
  logs waited. The app says "Her space opens with Aadhaar" and that confirming switches on soon. J-69.
- [x] HO-05 A missing switch fails closed (the check is at the door).
- [x] HO-06 The switch and its helpers can't be read or run by anyone signed in or not.
