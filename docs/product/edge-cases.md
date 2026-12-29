# ApneDoctors: edge cases

Each case has an ID. Name IDs in tests and commits. A feature is done only when its cases are handled
and tested. `[x]` handled and tested · `[~]` partly · `[ ]` open.

## 1. Launch and device (EC-LAUNCH)
- [x] 01 **First open ever** → full opening into Welcome. (`test/features/launch_test.dart`)
- [x] 02 **Opened before, signed in** → straight to Today from what the phone saved; the account is asked afterwards
  (GI-04, `test/features/returning_test.dart`).
- [x] 04 **App killed mid-opening** → marked as opened when the opening starts; the next launch shows
  Welcome, never the full opening again. (`launch_test.dart`)
- [x] 05 **Storage cleared, session still in secure storage** → Opening your account asks the account, then lands
  where it says (GI-114, GI-115, `returning_test.dart`).
- [x] 07 **Reduced motion on** → no opening; Welcome's settled frame, nothing loops. (`launch_test.dart`)
- [x] 08 **Custom font fails** → fonts are bundled, nothing is fetched at runtime; the system font is the fallback.
- [ ] 09 **Low-end Android (2 GB RAM)** → opening stays smooth; profile on a real device.
- [x] 11 **Slow or no network at launch** → nothing waits for the network: the backend starts from local storage,
  the doctors count arrives when it can; offline means no chip, no error. (`test/features/doctors_online_test.dart`)
- [x] 12 **Backgrounded mid-opening** → finishes instantly on return; no frozen half-states.
  (`test/features/opening_screen_test.dart`)
- [ ] 13 **Cold start from a push** → skip the long opening (needs push).
- [x] 16 **Tablets, landscape** → phones are portrait-locked; tablets may rotate (layout pass needed for tablets).
- [x] 17 **System dark mode** → the app keeps its own palette; the native splash is paper in dark mode too.
- [x] 18 **Tap during the opening** → fast-forwards smoothly to Welcome in about 0.6 s. (`opening_screen_test.dart`)

## 2. Accessibility and layout (EC-A11Y)
- [x] 01 **Text at 200%** → no clipped or overflowing text at 320×568, 360×640, 390×844; headline
  capped at 1.3×, top bar labels at 1.5×, the page scrolls. (`opening_screen_test.dart`)
- [x] 02 **Screen reader** → brand, doorway, headline (header), chip and every button labelled.
- [x] 03 **Contrast** → body #4A3F36 and ink on paper, white on vermilion: WCAG AA.
- [x] 04 **Touch targets** → at least 48 × 48. (`opening_screen_test.dart`)
- [x] 05 **Small phones** → checked at 320×568 and 360×640; the buttons stay visible.

## 3. Backend and infrastructure (EC-INFRA)
- [x] 01 **Backend unreachable after a count was shown** → the last count stays up to 2 minutes (a doctor's
  presence lasts that long), then the chip goes away. (`doctors_online_test.dart`)
- [x] 02 **Live data changes mid-animation** → the chip never appears or vanishes during the hand-off; after Welcome
  settles it slides in or out. (`opening_screen_test.dart`)
- [x] 03 **Shipped migration edited** → `supabase/deploy.py` refuses to run; add a new migration instead.
- [x] 04 **Supabase outage during sign-in** → after the code, "We couldn't open your account just now." with Try
  again; never sent to About you by guess (GI-114, `returning_test.dart`).

## 4. Security (EC-SEC)
- [x] 01 **Every table has row-level security**, checked in tests and on the live project.
- [x] 02 **The public can run only `doctors_online()`**; signed-in people also `set_doctor_presence()`, which
  refuses anyone who is not a verified doctor. (`supabase/tests/test_database.py`, live check)
- [x] 03 **Internals stay internal**: the `private` schema is closed; Supabase's `rls_auto_enable()` is not callable.
- [x] 04 **Nobody outside the server writes doctors or presence** (anon and signed-in both refused; live too).
- [x] 05 **The doctors directory is not public**: only a doctor's own entry is readable, by that doctor.
- [x] 06 **No account door the product didn't choose**: email sign-up and anonymous accounts are off (live check).
- [x] 07 **No secrets in the repo**: only the public URL and publishable key; the access token lives in the cloud
  environment's network secrets.

## 5. Content honesty (EC-COPY)
- [x] 01 **No made-up numbers** → the "doctors online" chip shows only a real, live count of verified doctors
  above zero, from the backend. (`opening_screen_test.dart`, `doctors_online_test.dart`, `test_database.py`)

## 6. Getting in (GI)
Getting in's cases live with its spec: [`specs/getting-in.md`](specs/getting-in.md) (GI-01–GI-120).

## 7. Her space (HS)
Her space's cases live with its spec: [`specs/her-space.md`](specs/her-space.md) (HS-01–HS-41).

## 8. Papers as PDFs (PDF)
Every PDF is made on the phone from its own record (`apps/patient/lib/core/pdf/`).
- [x] PDF-01 **Only the record's words** → each paper carries the record's lines exactly; nothing of ours is added (no
  dose, no explanation, no judging word). (`papers_test.dart`, `paper_pdf_test.dart`)
- [x] PDF-02 **A long paper** → it runs over pages, every page numbered, a heading never alone at a page's foot, a
  table's header repeated. (`paper_pdf_test.dart`)
- [x] PDF-03 **A word the font lacks** (Hindi, Gujarati, an emoji) → drawn by the phone's own fonts and placed in the
  line as an image; Latin text stays real text. (`paper_pdf_test.dart`)
- [x] PDF-04 **μ in a unit** → printed as the micro sign the font has, never a box. (`paper_pdf_test.dart`)
- [x] PDF-05 **A draft** (unsigned prescription, letter, report, summary; a scan not released) → no PDF at all.
  (`papers_test.dart`)
- [x] PDF-06 **The file's name** → "ApneDoctors <kind> <who wrote it> <date>.pdf", only letters, numbers and dashes, 96
  at most; never a patient's name; her summary says only "for my doctor". (`paper_pdf_test.dart`, `papers_test.dart`)
- [x] PDF-07 **A4, a real PDF** → `%PDF-`, A4 pages, opens anywhere. (`paper_pdf_test.dart`)
- [x] PDF-08 **The phone can't make it** (out of memory, a font missing) → "The PDF couldn't be made on this phone.
  Share it as text instead." with Share as text beside it; a share sheet that fails says so. (`paper_pdf_test.dart`)
- [x] PDF-09 **A 400-letter word** → still lays out, broken where it must. (`paper_pdf_test.dart`)
- [x] PDF-10 **Every block kind** → fields, sums, values, medicines, bullets, the dose grid all lay out. (`paper_pdf_test.dart`)
- [x] PDF-12 **A report with values still waiting** → stamped so, only released values printed. (`papers_test.dart`)
- [x] PDF-15 **A paper that can still change** (an older quote, a running bill) → stamped at the top. (`paper_pdf_test.dart`,
  `papers_test.dart`)

## 9. Care from abroad, the trip (AB)
After the person's yes to the plan (`20261228120000_abroad_trip`; screens in `p5_abroad_trip_live.dart`).
- [x] AB-16 **Papers and flights as typed** → the passport name and expiry, attendants (two at most), the visa and its
  dates, flights in India's time; a passport number is never kept; a visa "not yet" with dates is refused.
  (`test_abroad_trip.py`, ABT-03)
- [x] AB-17 **The invitation letter** → written by the hospital's owner, admin or doctor, only once the passport name is
  there, for the names as printed; names changed since show "ask for a new letter". (`test_abroad_trip.py`, ABT-03)
- [x] AB-18 **Only the agreed hospital writes the trip, only while the case is open.** (`test_abroad_trip.py`)
- [x] AB-19 **Landing** → the case manager writes who meets them and where they stay; "I've landed" once.
  (`test_abroad_trip.py`, ABT-03)
- [x] AB-20 **A check-in a day** → one per India day; not okay reaches the case manager once a change; crisis words get
  the numbers first (India's here, theirs at home); not okay and missed lead the case manager's list.
  (`test_abroad_trip.py`, ABT-03, ABT-05)
- [x] AB-21 **Fit to fly** → the treating doctor only, never before the plan's first day; a flight home before it is said.
  (`test_abroad_trip.py`, ABT-01, ABT-03)
- [x] AB-22 **Records for home** → the doctor's pack every word as written; images only as https links; shared as a PDF
  and as text. (`test_abroad_trip.py`, ABT-04)
- [x] AB-23 **Follow-ups** → dated by the hospital (today or later, 20 waiting at most), marked done by the person, a
  done one can't be taken off. (`test_abroad_trip.py`)
- [x] AB-24 **"I'm home"** → the person's own, only after landing, once, asked first. (`test_abroad_trip.py`, ABT-03)
- [x] AB-25 **Nobody else reads the trip; it goes with the account.** (`test_abroad_trip.py`, `live_check.py`)

## 10. What I did for you and your desk (DID, WORK)
The agent's log in full (`20261228140000_agent_log`; screens in `p1_desk_live.dart`, rules in
`features/companion/did.dart` and `work.dart`).
- [x] DID-01 **Undo after its window** → a booking undoes until 15 minutes before its time, a dose for 12 hours, on the
  server, which writes a new line and never changes the old; after the window it says why and offers your visits or
  your day. (`test_agent_log.py` DID-01, DIDF-02, DIDL-01, DIDL-02)
- [x] DID-02 **A step for someone you manage** → kept with their person (only your own), shown under their name.
  (`test_agent_log.py` DID-02, DIDF-03, DIDL-04)
- [x] DID-03 **A failed step** → the refusal's word kept and said in plain words, with Try again where it can be done
  (the doctor's page, your day). (`test_agent_log.py` DID-03, DIDF-04, DIDL-03)
- [x] DID-04 **What a step touched is yours** → a visit or doses of someone else, or refs without a kind, are refused.
  (`test_agent_log.py`)
- [x] WRK-01 **The desk only from the account's own reads** → needs you, moving with who it waits on, done this week;
  nothing made up; an empty desk says so. (WRK-01–WRK-04, WRKL-01, WRKL-02)
- [x] CT-01 **A thread's name in their words** → 1–40 letters, kept on the server; null gives its own name back; never a
  condition of ours. (`test_care_threads.py` CT-01, CTL-02)
- [x] CT-02 **Only their own doctors and people** → a doctor never seen or booked, someone else's person, or anything of
  her space is no thread of theirs. (`test_care_threads.py` CT-02, CTF-02)
- [x] CT-03 **Done, then a new visit** → closed when they say; a visit booked after it opens it again; closing twice
  keeps when. (`test_care_threads.py` CT-03, CTF-03, CTL-03)
- [x] CT-04 **Merged** → never into itself, never into a merged thread, never a thread others are merged into (no
  chains); taken apart any time. (`test_care_threads.py` CT-04, CTF-04, CTL-03)
- [x] CT-05 **Private** → nobody else reads them; they go with the account. (`test_care_threads.py` CT-05)

## 11. Discover's shorts (SHORT, T1, DOC, T7, T9, P8a–P8c)
Recorded and compressed on the phone, kept in the private `shorts` bucket, played as a file (`20261228180000_shorts`).
- [x] SH-01 **Only a verified doctor posts, only her own uploaded file** → a patient can't put a file in the bucket;
  another doctor's file or one never uploaded is refused. (`test_shorts.py` SH-01)
- [x] SH-02 **The rules on the server** → a listed topic, a title of 3–80, captions of 20–3,000, 5–90 seconds, 40 MB at
  most, no patient's details (`looks_like_patient`), a kept line only one of her own lines with her reason; once a file.
  (`test_shorts.py` SH-02)
- [x] SH-03 **First five and kept lines wait for the trust team** → then out at once. (`test_shorts.py` SH-03)
- [x] SH-04 **Deleted by her alone** → the file's path given back for her phone to remove. (`test_shorts.py` SH-04)
- [x] SH-05 **Five a day, the same five all day** → followed doctors first, then her stage, then the newest; never by
  who pays. (`test_shorts.py` SH-05)
- [x] SH-06 **A short waiting is seen by nobody** but her and the team. (`test_shorts.py` SH-06, SH-10)
- [x] SH-07 **A teen sees only teen topics; quiet mode after a loss** → no pregnancy or children for 60 days.
  (`test_shorts.py` SH-07)
- [x] SH-08 **Following never names a follower.** (`test_shorts.py` SH-08)
- [x] SH-09 **Report in two taps, once, told the outcome;** the team never sees who reported. (`test_shorts.py` SH-09)
- [x] SH-10 **The team publishes, or takes down with a reason, never its own;** every decision in the trust log.
  (`test_shorts.py` SH-10)
- [x] SH-11 **The public reads and writes nothing.** (`test_shorts.py` SH-11, live checks)
- [x] SH-12 **Everything goes with the account** once her folder is empty. (`test_shorts.py` SH-12)
- [x] SH-13 **No comments:** patients never talk to other patients, so shorts have none; the short says so and T6 stays
  closed. (`shorts_live_test.dart` SHL-02)
- [x] SH-14 **A refused post takes its upload away** → nothing of hers is left in the bucket for a short that isn't.
  (`shorts_test.dart` SHF-04)
- [x] SH-15 **A take over 40 MB never leaves the phone** → "This take is too big to send. Record a shorter one."
  (`shorts_test.dart` SHF-04)
- [x] SH-16 **The camera or microphone not allowed** → how to allow it in the phone's settings; nothing records.
  (`shorts_live_test.dart` SHL-05)
- [x] SH-17 **A take under 5 seconds** → "At least 5 seconds. Record again."; it stops itself at 1:30.
  (`shorts_live_test.dart` SHL-05b)
- [x] SH-18 **Her captions are checked before Send** → exactly one line to look at (a dose, a patient's details,
  promotion, a cure promised): change it, or keep it with a reason the team reads, and it goes to them first.
  (`shorts_live_test.dart` SHL-04)
- [x] SH-19 **Deleting asks first**, then the short and its file go. (`shorts_live_test.dart` SHL-06)
- [ ] SH-20 **A short that won't play** says so with what to do; checked on a phone (video needs a real device).

## 12. Specialty tools on the live server (S3, S7, and each tool as it opens)
- [x] TL-01 **Her specialty starts its own tools and nothing else**, read from her register entry as S1 saved it, in any
  case and in the register's other ways of writing it ("General physician" is general medicine). (`test_pro_tools.py`
  TL-01; `tools_test.dart` TLF-03: the phone's catalogue is the server's, tool for tool)
- [x] TL-02 **Her own tool switches off; another specialty's is added; her specialty never changes.** A switch that
  can't be saved is put back and said in words. (`test_pro_tools.py` TL-02; `tools_live_test.dart` TLL-01, TLL-02)
- [x] TL-03 **Set up while a person checks her, it's kept**; nothing about a patient opens until she's approved; only a
  doctor has tools. (`test_pro_tools.py` TL-03; TLL-03)
- [x] TL-04 **A specialty with no tools of its own** has the core and can add any tool, said in words. (TLL-03)
- [x] TL-05 **No tool keeps anything it doesn't name**: each tool's own fields are checked on the server, so nothing
  else (never a baby's sex) can be stored. (`test_pro_tools.py` TL-04)
- [x] TL-06 **Only her own patients, only tools that are on, only someone seen or in her day today**; never in the
  future. (`test_pro_tools.py` TL-05, TL-06)
- [x] TL-07 **A mistake is struck with her reason and stays struck**; never struck twice; it goes with the patient's
  account. (`test_pro_tools.py` TL-06)
- [x] S7-04 **Reviews from her own signed prescriptions only**: past the date first, then this fortnight's, then the
  ones that closed on their own by a visit booked or seen since. (`test_pro_tools.py` TL-07; TLL-04)
- [x] S7-05 **A reminder is her words, sent only by her**, to that person's conversation with her (someone she saw who is
  managed by another account: through them), once in three days, only while it's due. (`test_pro_tools.py` TL-08,
  TL-09; TLL-04)
- [x] S7-06 **Offer a time puts one of her own free tokens in her words**; nothing is held; they book it themselves.
  (`test_pro_tools.py` TL-08b; TLL-05)
- [x] GR-01 **S8 keeps the date of birth as on the card, each measurement as typed, each dose as written**, and nothing
  else (never a sex field, never a baby before birth). (`test_pro_tool_growth.py` GR-01, GR-02; `growth_test.dart`
  GRF-05)
- [x] GR-02 **A missing field is a no, never an unknown**: a dose without where it came from, an empty setting. Found
  while testing: SQL's unknown slipped past the check. (`test_pro_tool_growth.py` GR-02, GR-04)
- [x] GR-03 **Another specialty adds S8 first**; S8's fields are S8's alone. (GR-02, GR-03)
- [x] GR-04 **Her schedule is the national one or IAP's**, nothing else. (GR-04)
- [x] GR-05 **A note from a tool goes to that child's conversation, through whoever manages them**, once in three days,
  only for someone seen, only from a tool that's on and writes; no longer managed: no conversation to go to. (GR-05,
  GR-06; `growth_live_test.dart` GRL-05)
- [x] GR-06 **Only her own patients, never the public**; everything goes with their account. (GR-07, GR-08; live checks)
- [x] S8-04 **Every z-score names its WHO table and formula**, from WHO's own LMS values, which give back WHO's printed
  SD values; no word says what a z-score means. (`growth_test.dart` GRF-02, GRF-03, GRF-07; GRL-01)
- [x] S8-05 **Length before 2 years, height from 2; one measured the other way gets WHO's 0.7 cm, said on screen**;
  weight beyond ±3 by WHO's restricted rule; nothing after 5 years or before birth. (GRF-03; GRL-03)
- [x] S8-06 **No date of birth, no z-score**: the first visit asks for it as on the card, with the WHO chart, before
  anything is worked out. (GRL-02)
- [x] S8-07 **A mistake is struck from the entry's own sheet with her reason** (never from a row's chevron) and stays,
  marked. (GRL-04)
- [x] S8-08 **IAP's 2023 timetable as printed, from its own source** (Indian Pediatrics, 15 Feb 2024; 61:113–125,
  Table I, the Age and Vaccine columns only, checked row by row against the published PDF): the rows begun on the
  latest day for this child, a range still open, and the next, each with its day; the whole timetable one tap away;
  **never matched to the doses recorded, and no word like overdue or missed**. Which timetable she follows is asked,
  never assumed, and kept on the server. (`growth_test.dart` GRF-07, GRF-08; `growth_live_test.dart` GRL-01, GRL-07)
- [x] S8-09 **A weight on days 1 to 5 of life says it sits between WHO's weekly rows** (checked against WHO's by-day
  values: up to 0.14 there, under 0.05 from day 6, under 0.03 after day 13; head, length and height under 0.04 every day
  to 5 years). (GRF-03)
- [ ] S8-10 **The national schedule (UIP)**: switches on soon, once its current official copy is read (NHM's own page
  links it on www.mohfw-dohfw.gov.in, not reachable here yet); doses recorded stay as written. (said in the app; GRL-07)
- [x] PG-01 **S9 keeps how she dated the pregnancy, the stops on her plan, a stop done with what was filed, the line
  closed**, and nothing else. (`test_pro_tool_pregnancy.py` PG-01, PG-02; `pregnancy_test.dart` PGF-01)
- [x] PG-02 **A due date that doesn't follow from its day is refused**: 250–310 days after the last period (she may move
  Naegele's for a cycle), 7–280 after a dating scan; never a day still to come; a line long past is not a current one.
  (PG-02, PGF-01)
- [x] PG-03 **No tool keeps or shows the baby's sex (PCPNDT)**: no field for it, and words that would tell it are
  refused in a stop's words and in what was filed, on the phone and on the server. (PG-03, PGF-04, PGL-04)
- [x] PG-04 **S8's fields are S8's and S9's are S9's**; S8 works exactly as before. (PG-04)
- [x] PG-05 **Another specialty adds S9 first; only her own patients.** (PG-05; PGL-07)
- [x] PG-06 **S9 writes to her own conversation with the doctor, once in three days.** (PG-06; PGL-02)
- [x] PG-07 **Everything goes with her account.** (PG-07)
- [x] S9-01 **Every stop on her plan sits at its week**, with when it happened and what was filed as filed, or when it
  begins and ends worked out from the due date. (PGF-03, PGL-01)
- [x] S9-02 **A stop past its weeks and not marked done comes first** ("Past its weeks, not marked done", never
  "missed"), with when she last wrote to them, Remind or Offer a time in her words, once in three days. (PGL-01–PGL-03)
- [x] S9-03 **No date, no weeks**: a line not dated yet asks for the dating first; from the last period the due date is
  Naegele's (+ 280 days), named, and hers to move. (PGF-02, PGL-05)
- [x] S9-04 **A mistake is struck from the stop's own sheet with her reason**, and a done mark struck puts the stop back
  where it stands. (PGF-03, PGL-04)
- [x] S9-05 **Closing a line asks first and asks no reason**; nothing of a closed line shows as current; a new line
  starts clean, and a close struck by mistake opens it again. (PGF-03, PGL-06)
- [x] S9-06 **A new stop starts at the coming week**, so one isn't added in the past by accident. Found while testing.
  (PGL-04)

## The website and the store (2026-12-28)

- [x] LEGAL-01 The privacy policy on the web is the notice people agree to, every section, blanks marked.
- [x] LEGAL-02 The deletion page says how, in the app and without it, and what is erased and kept.
- [x] LEGAL-03 The front page of apnedoctors.in links both pages, gives 112 and 14416, and claims nothing the app doesn't do.
- [x] LEGAL-05 No blank is left on any page: who runs it, where, and who to write to (the founder's details, 2026-12-28).
- [x] LEGAL-06 The notice, on hold, set to be deleted and opening your account are Porcelain pages, never the old look.
- [x] STORE-01 Every store screenshot shows what the real app does today: no real hospital, lab or doctor, nothing still to come.
- [x] LEGAL-07 The Terms of use (IT Rules 3(1)(a) and (b)) are the same words in the app (Welcome's and the number
  screen's Terms) and on the web, with what nobody may post, not for emergencies, doctors and partners' own duties.
  (`test/legal`, `test/features/terms_test.dart`)
- [x] RK-01 What someone gave to sign up (phone, email, name) is kept 180 days after their account goes, and nothing
  else (IT Rules 3(1)(h)). RK-02 every way an account goes keeps it the same. RK-03 nobody signed in or out reads it.
  RK-04 a daily job erases it after 180 days. (`supabase/tests/test_registration_kept.py`, two live checks)
- [x] AIG-01 Crisis words typed into Ask or the card's words get the numbers on the phone, with no plan and signed out
  too. AIG-02 Without a paid plan or credit nothing typed is sent to the assistant, whatever the server would answer.
  AIG-03 a plan or credit may send. AIG-04 signed out, or a plan the app doesn't know, sends nothing.
  (`test/features/ai_gate_test.dart`)

## The welcome for doctors and partners (JOIN, 2026-12-28)

- [x] JOIN-01 Welcome's Join here opens JOIN; Join ApneDoctors goes on to joining, and both its Back circle and Back to
  ApneDoctors return to Welcome. (`test/features/join_welcome_test.dart`, PR-01, PR-02)
- [x] JOIN-02 A screen reader hears who it's for in one line ("Built for doctors, pharmacies, labs …"), never the
  rolling word alone.
- [x] JOIN-03 The headline rolls through every kind, and every word is a kind the ring shows (ten of each).
- [x] JOIN-04 On 360×640 and 390×844, at 100% and 200% text, by day and night, with motion and without: nothing
  overflows and Join is always reachable (the page scrolls when the text is big or the phone short); reduced motion is
  the settled frame.
- [x] JOIN-05 Between two words the threads, beads and light move on their own layers: two still frames redraw no words
  and at most 60 small pieces.

## What people pay for (MEM, 2026-12-28)

- [x] MEM-01 Every plan's member card (Plus, Family, Pro, compact) is whole on 360×640 and 390×844, at 100% and 200%
  text, by day and night, with motion and without; the plan's name stays on one line (it shrinks before it breaks) and
  the badge moves under the eyebrow when they don't fit side by side. (`test/features/members_test.dart`)
- [x] MEM-02 The light crosses on its own layer: frames mid-light redraw no words.
- [x] MEM-03 Reduced motion draws no light; a single pass ends by itself, and a press shines it again.
- [x] MEM-04 The plans promise only what's true: the assistant is what a plan adds; no booking fee or delivery is
  promised away (no plan has either today), no saving claimed, no hurry. Care and safety are free on every plan.
- [x] MEM-05 The member mark and badge read by day and night (the plan's `-deep` on its fill).
- [x] PF-L15 A member wears the plan's badge on Profile, opening Your plan; no plan, no badge.
- [x] PF-L16 Your plan is the account's own (`my_ai_usage`): its member card and limits, or Free and paying soon.
