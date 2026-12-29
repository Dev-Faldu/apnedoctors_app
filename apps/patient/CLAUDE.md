# ApneDoctors patient app (Flutter)

Flutter 3.50 stable, Dart 3.14. iOS and Android from one codebase, identical design on both.

## Run

```bash
flutter pub get
flutter run                 # a connected phone, simulator or emulator
flutter run --dart-define=ATLAS=true   # opens on "Every screen": every drawn screen of the plan, by its ID
```

**The frontend layer** (founder, 2026-12-07): every screen of the five apps is drawn first in `lib/screens/`
(`kit.dart` the pieces, `sample.dart` the sample people, `atlas.dart` the list and `/s/<ID>` routes, one file per part
of the plan exporting a `List<ScreenEntry>`). Build a screen from its deep-layer section (behaviour, states) and its
Porcelain 6a–6f section (look); buttons call `to(context, '<next ID>')`. Add each part's list to `allScreens`.
`test/screens/every_screen_test.dart` opens all of them at both sizes, 100% and 200% text, day and night: keep it green.

Supabase config is public and has defaults in `lib/core/config/env.dart`; override with
`--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`. Never put a secret in the app.

## Check before every commit

```bash
flutter analyze             # must be clean
flutter test                # logic, layout and golden tests
```

Every push to `flutter-v1` runs `.github/workflows/android.yml`: analyze, every test and golden, and an APK (debug
key, for testing) to download from the run's Artifacts; once the Play upload key is in the repository's secrets, also
the app bundle for Google Play (`docs/product/launch.md`). Locally, `android/key.properties` (never committed) signs
release builds with it. Goldens are rendered on Linux (the CI platform). After an approved design change:
`flutter test --update-goldens test/goldens`, then look at every changed image before committing.

## Backend

`lib/core/backend/backend.dart` starts Supabase at launch (local only, never waits on the network) and exposes
`supabaseProvider`. Features read live data through small sources (e.g. `DoctorsOnlineSource` calls
`public.doctors_online()`). Live tests run the app's own code against the real project:

```bash
flutter test --dart-define=LIVE=true test/live
```

## Layout

```
lib/
  agent/               the agent's core (plan/deep/19-the-agent.md §19), pure Dart, no Flutter or network: `signals.dart`
                       (what it senses), `loops.dart` and `world.dart` (signals → open loops, fixed sentences),
                       `rank.dart` (safety first, then stakes × time × readiness ÷ effort; why), `brief.dart` (what
                       Today shows, day and night), `voice.dart` (when and how loudly it speaks), `tiers.dart` (run, ask,
                       needs a parent, never); `agent.dart` exports them all. Screens draw what it decides.
  screens/             the frontend layer: kit, sample world (`sample_agent.dart`: the same day as signals for the
                       agent), atlas, one file per part (patient/p1_…); `live.dart`: `LiveWorld`, what a screen reads in
                       the real app (none in the atlas and screen tests, which keep the sample world);
                       `patient/p2_book_live.dart`: booking F3→F8 on the live service (when a LiveWorld carries `book`);
                       its part `p2_visit_live.dart`: the visit day (V6 and its states, MOVE, V13, V21) and Care on the
                       live booking and plan services, following `LiveBook.following`;
                       `patient/p1_hospital_code.dart` (V4) asks the server for a place's code (`BookService.lookupCode`,
                       `place_lookup`) when a LiveWorld carries `book`, and Yes opens that place's F2; G18 opens V4;
                       `patient/p1_location.dart` (LP) comes before the phone's own ask for Nearest on F1-list (Allow
                       asks `LiveBook.where` once; an area typed from the places' own PIN codes sets `LiveBook.area`);
                       `patient/p1_home_live.dart`: Home and Ask on the account (T3 updates as threads from
                       `my_companion`, `updateThreads`; T4 one search from Today's pill: crisis first, kinds in our words,
                       places from `find_places`, your records on the phone; W6 simple home from PF5, never under 150%);
                       `patient/p2_ready_live.dart`: READY, questions saved for the doctor's brief (`my_questions`,
                       `save_question`, `delete_question` on `BookService`; the doctor reads `brief_questions` in P15),
                       and the doses and readings to bring; X5 (`doctorLateBy`) and X7 live on V6;
                       `patient/p2_messages_live.dart`: MSG messages with your doctor (MSG the doctors who have seen
                       you, MSG-one a conversation; `msg_doctors`, `msg_thread`, `msg_send` on `BookService`, models
                       and words in `features/book/messages.dart`); the doctor's side is `pro/pro13_messages.dart`
                       (the inbox's patients' messages and INBOX-msg: `doctor_threads`, `doctor_thread`,
                       `doctor_reply`, `doctor_set_messages`);
                       `patient/p4_system_live.dart`: System in the real app, as 6d draws it (X12 signed out by the
                       system: Welcome back (G5) with its banner, from the launch gate; X13 update needed and X14
                       paused, from the launch check, the a in its white disc on soft rings; X15 the router's error
                       page; OFF from Today's offline capsule, tapped);
                       `patient/p3_meds_live.dart`:
                       medicines (MD1 your day on the arc, MD4, MD5, MD6 in your doctor's words, MD10, MD13, MD15,
                       MD16) on the live `MedsService` (when a LiveWorld carries `meds`, `LiveMeds`: whose day, the
                       medicine open, the last read kept per person);
                       `patient/p3_records_live.dart`: your records (R1 the thread, R2, R3, R4 add a paper as printed,
                       REPORT-self, R12 over the years, R5, M9, R9) on the live `RecordsService` and booking (when a
                       LiveWorld carries `records`, `LiveRecords`: whose records, the paper, visit and test open, the
                       last read kept per person; `RecordsView.on` false until the records migration is deployed);
                       `patient/p3_fam_live.dart`: fam (FAMHOME ranked by what needs you, MEMBER for someone who shares
                       or someone you manage, ADDFAM and its code, INVITE to join or change what someone sees, FAMREC,
                       FAMREP, Y5c, WEEKLY your fam's week from `fam_weekly`) on the live `FamService`, booking and
                       medicines (when a LiveWorld carries `fam`, `LiveFam`; `FamView.on` false only for an account
                       that can't reach fam's functions);
                       `patient/p3_her_live.dart`: her space (H2 turn on or why it doesn't open, H1 her ring with Undo,
                       H3–H6, H8–H14; H7 asks a woman doctor anonymously; H15 soon) on the live `HerService`,
                       `HerDeepService`, the door (`my_gender_check`: `opens`, `needs_check`) and the `improve` opt-in
                       (when a LiveWorld carries `her`, `LiveHer`); kept private in her account, never "never leaves
                       your phone";
                       `pro/pro1_getting_in_live.dart` (a part of the drawn file): a doctor's application in Porcelain
                       (P3, S1, P3c, P3d, P4/P4b) on the live `ProService`; `pro/pro2_the_day_live.dart`: P5 the day
                       from `my_day` (`BookService`), the doctor's presence (`DoctorService`), and PLIST her patients from `my_patients`
                       (`LiveProPatients`, `features/pro/patients.dart`); its part `pro2_the_day_followups.dart`: after
                       the visit (WATCH the next-morning answers, PPAGE a patient's page logged in their Who looked,
                       LETTERS a referral or fitness letter, every judgement a blank she writes) on `FollowupsService`
                       (`features/pro/followups.dart`) through `LivePro.after`; the patient's side is
                       `patient/p3_letters_live.dart` (R14 letters, R8 who looked) through `LiveWorld.followups`, and
                       `screens/letter_paper.dart` draws a letter the same on both sides; both when a LiveWorld
                       carries `pro` (`LivePro`); the real app's `Routes.application` and `Routes.myDay` land there for
                       a doctor; `pro/pro4_network.dart`: the network (NET1, NET2 and one conversation, NET3, NET5,
                       NET6) and `patient/p2_referral.dart`: REFYES and REF, on the live `NetworkService` when a LiveWorld
                       carries `net` (`LiveNet`), a sample network in memory otherwise; `pro/pro5_pad.dart`: the
                       prescription pad (P12 and its home, P13 find, P14 scan, P15 brief, P16a dictate, P16b copied
                       lines, P17–P19 a medicine, its dose and the allergy word, P20 tests and advice, P21 the paper,
                       P22 sealed, P23 where it went, P24 templates, P25 every prescription) on the live `PadService`
                       when a LiveWorld carries `pro` (`LivePad`: the token open, the prescription, the line being
                       edited; it notifies open screens when a line or the rest is saved), `MemoryPadService` otherwise;
                       `pro/pro6_account.dart`: the doctor's account (PROSET the profile, P10a insights from `my_practice_weeks` through
                       `InsightsService` in `features/pro/insights.dart`, P10b, L13 the desk code, PROPLAN, P11a–P11d
                       money, PRONOTE); live when a LiveWorld carries `pro` (`practiceRead` and `weeks` kept on
                       `LivePro`), money and PRONOTE say soon in the real app; `pro/pro7_assistant.dart`: the
                       doctor's assistant (PAI1 by fixed rules on the phone over her day and weeks, `features/pro/
                       assistant.dart`; PAILOG over `my_pro_log`; CDS1's rules in `features/pro/cds.dart`, no answers
                       yet; PAI2, PAI3 drawn; AIPLAN); `pro/pro8_studio.dart`: Studio (P6 questions by the asker's
                       topic, P7 the answer checked as she writes by `features/pro/studio.dart`, P8a–P8c a short and
                       its one line, P9a–P9c live); in the real app P6 reads the anonymous questions waiting
                       (`doctor_anon_questions`) and P7 answers one for real (`doctor_anon_answer`) through
                       `LiveWorld.anon`; the patient's side is `patient/p4_anon_live.dart` (ANON and H7 ask with what
                       points to you taken out first, `anonStrip`; ANSWER your answers; DOC a doctor's page; Discover's
                       shared answers) on `AnonService` (`features/anon/anon.dart`, `MemoryAnonService` with the
                       server's rules);
                       `pro/pro9_machines.dart`: machines (MC1 your machines, MC2 one machine with its held results and
                       codes, MC3 connect a machine) on `MachinesService` (`features/pro/machines.dart`), live when a
                       LiveWorld carries `pro` (`bridgesRead`, `machineOpen` on `LivePro`), a sample box otherwise;
                       `partners/`: the Partners app (deep 14): `partner_kit.dart` (each kind's pair, mark, bar and
                       home, every word), `partners1_core.dart` (PT1 what you run, PT2 your licences, PT3 the team and
                       its code, PT3-join, Q1/L1/PTODAY the homes, Q2 licences, B1 your businesses) on
                       `PartnersService` (`features/partners/partners.dart`, `my_orgs` … `save_org_licence`), live
                       through `LivePro.partners` (`LivePartners`, cache-first), a sample pharmacy and lab otherwise;
                       `partners2_pharmacy.dart` (Q3 orders, Q4 check and price with the swap and can't-fill sheets, Q5
                       pack and hand over at the counter or the door, Q5-register) on `OrdersService`
                       (`features/partners/orders.dart`: `org_orders` … `org_h1_register`, `MemoryOrdersService` with
                       the server's rules) through `LivePartners.orders`; the patient's side is
                       `patient/p2_medicines_order.dart` (V15 send to one pharmacy and the order as it moves, M4 the
                       swap, PICKUP the code) on the same service through `LiveWorld.orders` (`LiveOrders`);
                       `partners3_stock.dart` (Q6 stock and Q6-med one medicine, EXPIRY the radar and returns, PAI4
                       reorder drafts, Q7 money) on the same `OrdersService` (`org_stock` … `org_money`), the rules in
                       `features/partners/stock.dart` (the guess from the shop's own sales, the radar, the drafts and
                       the list's words), kept per shop in `LivePartners.stockViews` and `money`;
                       `partners4_lab.dart` (L2 samples, L1-order check an order in the lab's words, L2-visit and
                       COLROUTE home collection, L3 tubes in) and `partners5_lab_results.dart` (L4 results from the
                       machines, QFLAG holds and Westgard's rules, L5 a critical value, CHAIN, L6 reports, L6-one the
                       pathologist signs, L1-tests the catalogue) on `LabService` (`features/partners/lab.dart`, the
                       deployed `lab_orders` functions; `lab_memory.dart`: `MemoryLabService` with the server's rules)
                       through `LivePartners.labs`; the patient's side is `patient/p3_lab_live.dart` (M6 → R17 through
                       `LiveWorld.labs`, `LiveLabs`) and the doctor's `pro/pro10_lab_inbox.dart` (INBOX critical values
                       and reports, INBOX-report her note, through `LivePro.doctorLabs`; scan reports and INBOX-scan
                       through `LivePro.doctorImaging`); `partners6_imaging.dart` (I1 every machine, every slot,
                       I-booking one scan, I2 Form F, I3 and I3-one reports, I-setup rooms and studies) on
                       `ImagingService` (`features/partners/imaging.dart`, the deployed `imaging` functions;
                       `imaging_memory.dart`: `MemoryImagingService` with the server's rules) through
                       `LivePartners.imaging`; the patient's side is `patient/p3_scan_live.dart` (SCAN → SCAN-mine
                       through `LiveWorld.scans`, `LiveScans`). No field for a baby's sex anywhere (`tellsSex`);
                       `partners7_homecare.dart` (HC1 the day and who goes, HC-visit one visit, HC2 and HC2-one the
                       visit note, HC-setup services and nurses) on `HomeCareService` (`features/partners/homecare.dart`,
                       `homecare_memory.dart`: `MemoryHomeCareService` with the server's rules) through
                       `LivePartners.homecare`; the patient's side is `patient/p3_homecare_live.dart` (HCARE →
                       HCARE-mine through `LiveWorld.homeCare`, `LiveHomeCare`); `partners8_ambulance.dart` (A1 requests
                       near you and on duty, A2 jobs, A2-one one job and its steps, a hospital on ApneDoctors OS telling
                       its ER with the crew's note and minutes (`hospitals`, `toEr`; ApneDoctors OS's OS15 reads them through
                       `hos_er_ahead`, `OsWork.erReady`, `OsWork.erReceive`), A-setup vehicles) on
                       `AmbulanceService` (`features/partners/ambulance.dart`, `ambulance_memory.dart`:
                       `MemoryAmbulanceService` with the server's rules) through `LivePartners.ambulance` and its
                       `where`; the patient's side is `patient/p3_ambulance_live.dart` (SOS's ambulance row → AMB →
                       AMB-mine through `LiveWorld.ambulance`, `LiveAmbulance`; 112 and 108 first on every state); `partners9_bloodbank.dart`
                       (BB1 the shelf by group, BB1-req requests, BB1-one one request and its steps) on
                       `BloodBankService` (`features/partners/bloodbank.dart`, `bloodbank_memory.dart`:
                       `MemoryBloodBankService` with the server's rules) through `LivePartners.bloodbank`; the doctor's
                       side is `pro/pro11_blood.dart` (XM1, XM-new, XM-one through `LivePro.doctorBlood`); `partners10_equipment.dart` (E1
                       the items and their cleaning, E1-req rentals, E1-one one rental and its steps) on
                       `EquipmentService` (`features/partners/equipment.dart`, `equipment_memory.dart`:
                       `MemoryEquipmentService` with the server's rules) through `LivePartners.equipment`; the patient's
                       side is `patient/p3_equipment_live.dart` (Care's Equipment at home → EQUIP → EQUIP-mine through
                       `LiveWorld.equipment`, `LiveEquipment`);
                       `patient/p5_abroad_live.dart`: care in India from abroad (AB0 where you live, AB1 the abroad
                       home, AB1-new, AB2 your own sums, AB3, AB4 the case file, AB4-send, AB5 the case manager, AB7 and
                       AB7-one the quote as paper, AB8 the plan, AB11 the care pass; its part
                       `p5_abroad_trip_live.dart`: AB10 visa and papers, AB12 landing and a check-in a day, AB13, AB14
                       fit to fly, AB15 records for home, AB16 home again, `invitationDoc`, `recordsHomeDoc`; the trip's
                       models and words in `features/abroad/abroad_trip.dart`) on `AbroadService`
                       (`features/abroad/abroad.dart`, `abroad_memory.dart`: `MemoryAbroadService` with the server's
                       rules) through `LiveWorld.abroad` (`LiveAbroad`); the hospital's side is
                       `apnedoctors_os/os4_abroad.dart` (OS27 the international desk, a quote line by line, the plan,
                       the pass by its code; its part `os4_abroad_trip.dart`: the trip once agreed, the invitation, fit
                       to fly and records for home by a doctor, follow-ups), the case manager's `trust/trust2_abroad.dart` (TS16, TS16-one). Both fees
                       are written on every quote; quotes in the order they arrived, never by who pays;
                       `patient/p1_desk_live.dart`: DID what I did for you (`my_ai_log`: yours, then each person you
                       manage; Undo on the server, `undo_ai_step`; why it failed, Try again) and WORK the agent's desk
                       (`workDesk` in `features/companion/work.dart`: needs you, moving with who it waits on, done this
                       week, from the account's own reads) and CT care threads (`careThreads` in
                       `features/companion/threads.dart`: one per doctor and per person you manage, from the account's
                       visits, plans and messages; the person's names, closes and merges on `my_care_threads`);
                       `DeskSample` and `ThreadSample` are Priya's in the atlas;
                       `patient/p4_shorts_live.dart`: Discover's shorts (today's five on For you, SHORT playing, T7 what
                       you reported, T9 who you follow, DOC's Follow and her shorts) on `ShortsService`
                       (`features/discover/shorts.dart`, `shorts_memory.dart`; `video.dart`: the phone's camera, the
                       drawn one for tests, the player) through `LiveWorld.shorts` (`LiveShorts`); the doctor's side is
                       `pro/pro14_shorts.dart` (P8a–P8c one page: script, record with it beside the lens, captions
                       checked, sent; P8-mine) and the team's `trust/trust3_shorts.dart` (TS5's review). Video is
                       recorded on the phone, kept in the `shorts` bucket and played as a file; no video service;
                       `pro/pro15_tools.dart`: the specialty tools on the live server (S3 her tools from the server's
                       table per specialty and her choices, P5's Your tools, S7 reviews due with a reminder in her
                       words) on `ToolsService` (`features/pro/tools.dart`: `toolCatalogue`, `liveTools`, one store
                       for what every tool keeps about her own patients, `MemoryToolsService` with the server's rules)
                       through `LivePro.toolsLive` (`LiveTools`); each tool adds its own fields as it opens; its part
                       `pro16_growth.dart`: S8 growth and vaccines for one child (from PPAGE's `PatientTools`), z-scores
                       worked out on the phone in `features/pro/growth.dart` from WHO's own LMS tables
                       (`who_growth_2006.g.dart`, written by `tool/gen_who_growth.py`), every table named, and IAP's
                       2023 timetable as printed in its source (`features/pro/iap_2023.dart`), never matched to doses;
                       its part `pro17_pregnancy.dart`: S9 the pregnancy line for one patient (`features/pro/pregnancy.dart`:
                       the weeks from her due date, Naegele's rule, her plan's stops, done marks, the line closed; no
                       field or word for the baby's sex), the beads drawn by `PregnancyBeadsPainter` in `pro_kit.dart`;
                       `patient/p3_quit_live.dart`: QUIT, quit tobacco for anyone from Care (`quit_set`, `quit_again`,
                       `my_space_home` on `SpaceHomeService`; the quit line, a slow minute, "had one?" asked first).
                       His space is gone (founder, 2026-12-27): no space tile or row for a man
  app/                 app shell and routes; `account_flow.dart`: landing after the code, signing out, and
                       `SessionWatch` (the launch check, and sign-outs the system made, GI-10; it follows the account
                       through the live setup, `accountAhead`); `live_host.dart`: `LiveHost`, which makes the drawn
                       screens the real app (the person, setup kept on the phone, each save to its real service, plan IDs
                       to real places, `liveResume`; Today's agent read from the account, cache-first, and the
                       `LiveBook` booking state); `live_agent.dart`: `liveAgentFrom`, the account (visits, today's doses,
                       signed plans) as the agent's signals, in India's time; `frame_meter.dart`: the frame meter in the
                       "Every screen" build (refresh rate, frames on time, the slowest)
  core/
    theme/             tokens.dart (every colour, type style, size); css_paragraph.dart (CSS line boxes)
    motion/            keyframes.dart: CSS keyframes and animations, evaluated from one clock
    brand/             the living "a" painter
    config/            public env
    pdf/               every PDF the app makes, on the phone from the record (`pdf` package, pure Dart): `paper.dart`
                       (the model: `PaperDoc`, its blocks, `paperFileName`, `paperDay`, `paperDoctor`), `paper_pdf.dart`
                       (`paperPdf`: A4 letterhead in the kind's print colour, page numbers, the a and the made line;
                       static Plus Jakarta Sans cuts in `assets/fonts/pdf/`; a word the font lacks is drawn by the phone
                       and placed as an image), `share_pdf.dart` (`pdfSharerProvider`, the words). Builders sit beside
                       their screens (`quoteDoc`, `prescriptionDoc`, `letterDoc`, `staySummaryDoc` …); a draft is never
                       a paper. The screens send `SharePdf(doc)` through the LiveWorld
    porcelain/         Porcelain, the look of every app (docs/design/porcelain/system): `members.dart` (what people pay
                       for: `MemberCard` the plan as a foil object, `MemberMark`, `MemberBadge`, `MemberLine`,
                       `MemberRing` for Welcome to Plus; the light on its own layer, none with reduced motion);
                       `porcelain_tokens.g.dart`
                       (generated from tokens.json by tool/gen_porcelain_tokens.py: colours by day and night, shadows,
                       spacing, radii, sizes, type), `porcelain.dart` (`PorcelainScope`: day, night or auto, and the
                       role; kinds, curves, times), `riso_icon.dart` (the riso icons from the boards' own paths, each
                       with its one move), `svg_path.dart`, `widgets.dart` (capsules, cards, rows, pills, live dots,
                       Taken with Undo, status beads, "switches on soon"), `moving.dart` (the floating stack, the
                       rotating pill, the rolling line), `scaffolds.dart` (the bar and the Ask orb, Home, Flow step,
                       Detail, Full moment, the sheet), `skeleton.dart` (loading: blocks in the screen's own layout,
                       one slow shimmer, `Arriving`, `BreathingDots`; the only waiting after EN)
  features/
    launch/            decide_launch.dart: the pure launch router (GI-01..19, G17), launch_state.dart: its inputs;
                       requirements.dart: what the server asks of every app (`app_requirements()`: the oldest safe
                       version, a pause for planned work), `thisAppVersion` (kept equal to pubspec's), read first by
                       `SessionWatch` (`checkRequirements` → X13 or X14; unreadable never blocks);
                       launch_gate.dart: which opening plays (first open, returning, reduced motion)
    welcome/           JOIN, the welcome for doctors and partners (`pz_join.dart`, from Welcome's Join here);
                       OP1 → OP2 Welcome in Porcelain (`pz_welcome.dart`, board WelcomeD): the first open's white disc
                       and the a's glide into the lockup, the floating porcelain objects, the rolling last words, the
                       glass sheet; `doctors_online.dart`: the live count (hidden at zero: never a made-up number)
    get_started/       G3 the number in Porcelain (`pz_number.dart`, board SignNumber) for Get started, Sign in (SI1)
                       and partners (PR2) by `Door`; `phone_hint.dart`: "Use a number from this phone" (Google's Phone
                       Number Hint through `smart_auth`, Android only); G4 the code in Porcelain (`pz_code.dart`, board
                       SignCode: six tiles, the live line, resend, "Call me instead" → switches on soon, the fill note);
                       `sms_code.dart`: the code from the text (Android's SMS User Consent through `smart_auth`, one tap
                       on Allow; iOS: the keyboard's own suggestion); `google_auth.dart`: Continue with Google
                       (google_sign_in 7, then Supabase's `signInWithIdToken`), on only when `Env.googleWebClientId` is
                       built in (CI's repository variables), else the button says soon; the real code sender and
                       checker (Supabase phone OTP; every door may make an account, and after Sign in's code an
                       account with nothing set up opens G6, `NoAccountYet` at `Routes.noAccount`; `user_banned` is
                       VerifyBlocked, G4-05), CodeArrival. What's wrong with a number is named by `numberIssue` in
                       `shared/indian_phone.dart` (G3-01, G3-02, GI-21, GI-23)
    account/           the account as the server knows it (`account.dart`: `AccountService` reading `my_launch_state`,
                       the own profile row, `my_space`, `my_emergency_card`; `landingFor`; `applyAccount` /
                       `clearPhone`; the remembered account in secure storage), Welcome back (WB1, the pass), and the
                       account screens (opening your account, on hold, set to be deleted)
    about_you/         About you in Porcelain (`pz_about.dart`, boards SignName and SignBorn): G7 your name with the
                       short name (`short_name.dart`: the plan's rule, titles, initials, "Mary or Mary Ann?"), Today's
                       greeting live, BM born (month and year wheels, or just your age), the sheet that asks, GN gender
                       (Woman and Man; Transgender and "I'd rather not say" under Other options), G12 See you at 13 (a
                       Full moment, Childline 1098); the rules (`basics.dart`: ages in IST, names), the real saver
                       (`public.set_basics`), the draft kept until saved;
                       `helpline.dart`: the dialler
    consent/           GS5 Your health, your rules: promises, living icons, the seal (mohar), switches, Not now,
                       the versioned privacy notice, the real saver (`public.agree_to_care`)
    parent/            GS4 a parent's yes: the teen's steps (ask, send on WhatsApp or as a text, waiting, the yes, not
                       this time, ran out, welcome to 18), the marigold thread, the message bubble, the parent's answer
                       screen, and the real service (`request_parent_consent`, `my_parent_status`, `my_parent_requests`,
                       `answer_parent_request`)
    space/             GS6 your space: her space and your space (his space is gone, 2026-12-27; its `SpaceKind.his`
                       stays only to read older accounts), each a ring of dots in its colour; the
                       pictures (`space_art.dart`: `SpaceSymbol`, `SpaceColours`, `LotusBloom` (now a small ring) for
                       the gender step, promise icons), the
                       welcome → where are you / topics → ready, and the real service (`set_my_space`)
                       and his space / your space's home (`space_home.dart`: his day, quit plan, `my_space_home` …;
                       `space_home_screen.dart`: the home and quitting tobacco)
    card/              GS7 your emergency card: the model and rules (`card.dart`: blood groups, relations, the five
                       colours, tidy lists, the real service `save_emergency_card` / `my_emergency_card`), the card
                       itself (`card_art.dart`: `CardStage` with tilt, flip and foil, the painted paper, front and
                       back, drop tokens, colour swatches) and the builder screen; `card_words.dart`: GS7b, the card
                       filled from your words (`CardReader` → the `ask` function's card mode, `mergeHeard`)
    notify/            GS8 notifications: the choices and the real service (`save_notification_choices`), the phone's
                       permission ask (`permission_handler`), the living lock screen (`notify_art.dart`) and the screen
    today/             Today, a place page on soft white: the date with its small sun/moon mark, the greeting as the one
                       headline with the a beside it, the ink Ask card and its chips, "for you" cards (her space, your
                       card), SOS, the ink bar with the raised vermilion Ask button (tabs drawn with `AdIcon`);
                       `aura.dart` keeps only `AuraEntrance` (the way in: two rings of dots round the a, on soft
                       white), the Ask sheet and the assistant client (`ask` edge function)
    you/               You (the screen behind your photo on Today): the data side (`you.dart`: `YouService` reading the
                       profile, consents and notification choices, saving switches, the export; `fileSharerProvider`)
                       and the screen (`you_screen.dart`)
    pro/               For doctors and partners (PR0–PR5): the kinds, fields (the server's own patterns), documents and
                       the real service (`pro.dart`: `save_pro_application`, `pro-docs` + `attach_pro_document`,
                       `submit_pro_application`; `DocPicker` for files and photos), the paintings (`pro_art.dart`: the
                       stethoscope the a wears, kind and document icons from `AdIcon`, the practice card with its
                       stamps and the gold medallion), the
                       partner page (`pro_kit.dart`: soft white, indigo actions), the welcome and "join as a partner." (`partner_screens.dart`), and the
                       application: details, documents, where it stands (`application_screen.dart`); the verified
                       doctor (`doctor.dart`: `my_doctor`, `set_doctor_presence`, `HereForPatients`, the switch that
                       says "I'm here" every minute while their home is open and the app is in front); their practice
                       and hours (PR9: `practice.dart`, the rules and `my_practice` / `save_my_practice` /
                       `save_my_hours`; `practice_screen.dart`, the two steps and the home's YOUR PRACTICE card)
    review/            PR6–PR7 reviewing partners (reviewers only; the server decides who): the data side
                       (`review.dart`: `review_queue`, `open_application`, `decide_application`, one-minute document
                       links) and the screens (`review_screens.dart`: the queue, one application, the decision
                       sheets, a photo document, You's For the team row)
    book/              the care journey (docs/product/specs/book.md): which kind of doctor, places near you, the place,
                       the doctor and their tokens, who, confirm, your token, the visit day (live place, check in, your
                       turn, and now the sharing ask, in the room and the plan arriving), your care; the doctor's Today
                       (`day_screen.dart`, with each token's brief and pad); `book.dart` holds the models and the service
    pad/               in the room and after, and the doctor's prescription pad (docs/product/specs/consult.md): `rx.dart`
                       (prescriptions, lines in plain words, the allergy word match, `PadService`, `PlanService`),
                       `rx_paper.dart` (every string, and the prescription as paper with a drawn ℞), `pad_screens.dart`
                       (the brief, the pad, a medicine and its dose, the allergy sheet, check it once, sign, sent),
                       `pad_home.dart` (the pad's home, templates, every prescription, the home's tile),
                       `plan_screens.dart` (sharing for today, in the room, the plan arriving, your plan with the day's
                       arc, at the chemist, the next morning), `care_now.dart` (Today's one care card). Every medicine and
                       dose comes from the doctor; the app phrases their own fields and adds nothing.
    meds/              medicines on a sun arc (docs/product/specs/medicines.md): `meds.dart` (your day, medicines, doses, the
                       day's moments, the strip, two weeks, course done, every string, `MedsService`), `sun_arc.dart`
                       (the arc, the a on its orbit, the katori), `meds_screens.dart` (the home: Taken, Later, still open,
                       when needed, Ba; large type), `med_screens.dart` (one medicine, your day, add one in your
                       doctor's words, two weeks, course done). A dose only ever comes from a doctor.
    companion/         the companion, wave A (docs/product/specs/companion.md): `companion.dart` (settings, memory,
                       automations, inbox notes, the log, every string, `CompanionService`; the assistant comes with
                       a paid plan: `AiUse` and `AiPlanCopy` over `my_ai_usage`, shown on PF6), `agent.dart` (the server's
                       step matched on the phone against her own visits, medicines and people; proposals that wait for
                       a yes), `plan_card.dart` (the step in the Ask sheet), `companion_screens.dart` (Today's Handled
                       card, the inbox, You → AI and automation), `sos_sheet.dart` (hold to call 112, tell my people,
                       I'm safe, nearest emergency rooms). The model never sees her records.
    reminders/         wave B, reminders on this phone (docs/product/specs/reminders.md): `reminders.dart` (the planner:
                       medicine moments, Later, tokens; private lock-screen words, quiet nights; `ReminderScheduler` over
                       flutter_local_notifications; `ReminderSync` and `ReminderKeeper`, which keep them right) and
                       `reminders_screen.dart` (You → Reminders)
    her/               HS1 her space: her rhythm learned only from her logs (`her.dart`: rhythm, copy,
                       helplines, the real service `my_her_space`, `her_period_started`/`ended`/`undo`, `her_log_day`),
                       the pictures (`her_art.dart`: `CycleRing`, a ring of day dots with her day in the middle;
                       `FeelingChip`; the shield, phone and lock marks), the home with its day sheet and safe circle
                       sheet and its MORE FOR YOU tiles; wave F, her space in depth (docs/product/specs/her-space-deep.md):
                       `her_deep.dart` (the parts, models, the fertile-day and pregnancy-week maths, every word with
                       `gynaeReview` lines marked, the real service `my_her_more` …), `her_deep_screens.dart` (one
                       screen per part at `/her-space/:part`)
    records/           your records, wave G part 1 (docs/product/specs/records.md): `records.dart` (papers with values as
                       printed, vaccines, readings, the thread, search the way you remember it, every word,
                       `RecordsService` over `my_records` … and the private `records` bucket) and `records_screens.dart`
                       (the thread, add a paper, a paper as printed, vaccines, readings, your health ID)
    fam/               fam, wave G part 2 (docs/product/specs/fam.md): `fam.dart` (shares, links, what a member shares,
                       who looked, every word, `FamService` over `my_fam` / `fam_invite` / `fam_join` …) and
                       `fam_screens.dart` (your fam, add, join with a code, someone in your fam, who looked, Today's
                       "I'm okay" card)
    stay/              a hospital stay, the patient's side (`stay.dart`: the stay as `my_stays` sends it, the code typed any
                       way, `StayService` over `stay_preview` … `stay_referral_answer`, `MemoryStayService` with the
                       server's rules); its screens are `screens/patient/p3_stay_live.dart` (Y7 and its pages, Y8a, Y8b,
                       HOME) through `LiveWorld.stays` (`LiveStays`); the hospital's side is ApneDoctors OS's OS12, OS16
                       and OS22. Linked only with the patient's yes and only what they tick
    opd/               an OPD token from a hospital's desk, the patient's side (`opd.dart`: the token as `my_opd_tokens`
                       sends it, the slip's code typed any way, `OpdService` over `opd_preview` … `opd_leave`,
                       `MemoryOpdService` with the server's rules); its screens are `screens/patient/p3_opd_live.dart`
                       (G19 the code, G19-yours the place and a move asked) through `LiveWorld.opd` (`LiveOpd`); the
                       hospital's side is ApneDoctors OS's OS3, OS4 and OS20. A move only with the patient's yes and the
                       receiving doctor's
    network/           the network (plan/deep/20-network-machines-ai.md): `network.dart` (people, conversations,
                       messages, groups, referrals and their steps as the server sends them, `looksLikePatient` (NET-03
                       on the phone), every word, `NetworkService` over `net_people` … `refer` … `my_referrals`) and
                       `network_memory.dart` (`MemoryNetworkService`, the server's own rules in memory, and `NetSample`)
    mind/              ApneDoctors Mind, wave F part 2 (docs/product/specs/mind-and-his-space.md): `mind.dart` (moods, what it's
                       about, your week, heavy days, every word, `MindService` over `my_mind` / `mind_check_in` /
                       `mind_forget`, the journal kept only on the phone: `SecureJournalStore`, cleared on sign out) and
                       `mind_screens.dart` (the home, one slow minute, the journal, talk to someone)
  shared/
    indian_phone.dart  parses Indian mobile numbers as people type and paste them (GI-20..23)
    safety_screen.dart the crisis screen on the phone, pattern for pattern the server's (`_shared/safety.ts`; a test
                       compares the two), for words that never leave the phone (the journal)
    headline_fit.dart  headline sizes that never break a word (narrow phones, large text)
    widgets/           the Getting-in kit: PhoneField (painted dot slots), PrimaryButton,
                       GoogleButton, LivingA (moods), KpScaffold, FillColumn, HoldScroll, kp_icons, page_moves
                       (HideWhile, StepLeft, SlideIn: the moves between screens), DockedAction (the one main action,
                       docked), SeatFlight (the a painted on top, hopping onto a sheet; follows its slot as the page
                       settles), PaperCard (the dotted card), `ad_icon.dart` (`AdIcon`, the one icon set),
                       `ask_mark.dart` (the vermilion a button, wherever you can ask)
test/                  unit, widget and golden tests (edge-case IDs in names)
tool/
  gen_porcelain_tokens.py  writes lib/core/porcelain/porcelain_tokens.g.dart from Porcelain's tokens.json
  gen_who_growth.py    writes lib/features/pro/who_growth_2006.g.dart from WHO's tables (UNICEF's pygrowup 0.8.2, BSD)
  frames/              renders the app frame by frame (code_flow_test: phone → code → verified; consent_flow_test: About
                       you → sealed; parent_flow_test: a teen asks, the parent says yes; space_flow_test: her path to her
                       space, then his and yours; her_home_flow_test: ready → her space → a start → safe circle;
                       card_flow_test: the card built, made yours and saved; notify_flow_test: the lock screen,
                       taps dropping in, you're in; today_flow_test: the rings of dots open onto Today, the
                       assistant answers; returning_flow_test: Welcome back → code → Today → sign out; card_words_flow_test: your card from your
                       words; you_flow_test: Today → You → back; pro_flow_test: For doctors → join → number → the
                       practice card filled, stamped, sent, approved; for videos)
  brand/               brand_png.js: the native splash's a and every app icon file, from one drawing (Porcelain)
  store/               store_art.js: Google Play's icon (512) and feature graphic (1024 × 500) into docs/store/
```

## The look: Porcelain (founder, 2026-12-01; replaces everything below that names an older look)

The look of every app is **Porcelain**: `docs/design/porcelain/system/` (start with its README; `5-flutter.md` says how
to carry it into this app) and the drawn boards in `docs/design/porcelain/canvas/`. Tokens come from its `tokens.json`
(day and night); nine pattern scaffolds (Home, Flow step, Detail, Sheet, Full moment, Chat, Camera, Map, Board) build
every screen. Screens still in the older soft-white system (`AdColors.paper`, Anek Latin, vermilion buttons, `AdIcon`)
are rebuilt in Porcelain one section at a time; the notes below describe what is built today.

The kit lives in `lib/core/porcelain/`. Never type a colour, size or shadow: read `Porcelain.of(context)` (colours,
shadows, the role's palette) and the `Porcelain*` constants. Plus Jakarta Sans is bundled (`PlusJakartaSans`, OFL).
Goldens of the kit rebuilding the boards: `test/goldens/porcelain/` (Today, the number step, a full moment, a detail
page; day and night; 360×640 and 390×844; text 100% and 200%). Shadows are drawn soft in those goldens
(`debugDisableShadows = false`, restored after). Regenerate tokens after the system changes:
`python3 tool/gen_porcelain_tokens.py`.

## The one design system (2026-11-30, being replaced by Porcelain)

Soft white pages (`AdColors.paper`), pure white cards with no border on `AdShadow.card`, the ink objects on
`AdShadow.deep`; three kinds of page (flow, place, detail); one headline style; section labels in caps. The partner side
uses the same layout in its own palette (`AdColors.proIndigo`, `ButtonTone.pro`). Board:
https://claude.ai/artifact/VyT6arKEitTWw8DwEmfDoD. Don't add a page-wide colour, gradient or new card style.

**Icons: one set, `AdIcon` (`lib/shared/widgets/ad_icon.dart`).** A 24-unit grid, one even line (1.8) with round
ends, one colour, no faces and no fills beyond a small dot. Every small picture in the app comes from it: partner kinds
and documents, moods, promises, notification kinds, tabs, phone, lock, shield. Need a new one? Add a glyph there; never
draw an illustrated, filled or face-wearing icon in a screen. Spaces show as a ring of fine dots in their colour
(`SpaceSymbol`, `SpaceColours`: her rani, his indigo, your haldi), the same dots as her cycle ring; no lotus, feather,
diya, petals or stickers.

## Moving between screens

**Every Porcelain page has its one entrance** (Porcelain's motion, rule 1): Home, Flow step, Full moment, Detail
(`DetailScaffold`) and plain pages (`PlainPage`) rise in part by part (`Entrance`: 16 px up and a fade, 0.7 s, 80 ms
apart). Detail and plain pages sit in an `EntranceWindow`, so only what's built as the page opens rises; what's scrolled
into view or arrives later is simply there. A plan ID opened with `to()` fades in over the last page, covering it in the
first half of `glide` (`/s/:id` in `atlas.dart`); reduced motion, at once. A new page pattern gets its entrance too.

Each door on Welcome opens its own path. Welcome (Porcelain) pushes the number screen (Get started, Sign in) and the
partner page. The number screen fades in (0.55 s) while its parts rise in reading order (`Entrance`, the Flow step's
moves in `5-flutter.md`); Back fades it out (0.25 s). With reduced motion everything is in place at once. The rest of
getting in is rebuilt in Porcelain next, in the plan's order.

Number → Code: a beat of "Code sent" (0.42 s), then the code screen glides in (`PorcelainTimes.glide`, a fade) and the
keyboard comes up once it has arrived; Back fades it out (`quick`). Both are Porcelain, so nothing flies between them.

Code → About you: once "Verified. Signing you in" has played (1.3 s; 0.9 s with reduced motion), the code screen calls
`onVerified` and the account decides where to go (`landAfterSignIn`). About you fades in (`glide`) and the keyboard
comes up once it has arrived. Inside, one Flow step page changes its words: the question, its line and the body cross
over (`FlowStepScaffold.page`, `quick`) while the back circle, the step dots and Next stay still. Born → the sheet that
asks rises from the bottom (`showPorcelainSheet`). Under 13 → See you at 13 replaces the page.

About you → Your health, your rules, or a parent's yes (teens): a beat of "Saved" on the capsule (0.45 s), then the
next screen opens on its own (`ConsentArrival`, `ParentArrival` with the first name and age); both are still the old
look until they are rebuilt, so nothing flies between them. Inside a parent's yes, the steps cross over beside the
still a, and the docked action fades out before the next one arrives, so two buttons never overlap. The code screen sends a parent with requests waiting to their answer first
(`ParentAnswerArrival`), then to their own About you.

Your rules → your space: the page turns around the still toran; the space's ring of dots arrives and the a comes down
from its seat to sit beside the headline under it (`SeatFlight` to a slot beside each hero step's headline); picking
where you are, it goes back to its seat; ready, it comes down again among petals.

Your space is ready → her space (HS1): the route pushes her space, which rises out of the paper with a soft bloom;
her day dots arrive round the ring one after another and her day fades in at its middle. Back sinks it into the paper
again.

Your space → your card (GS7): the page turns around the still toran while the card rises from below and turns into
place; the a perches on its top edge. Inside, the steps slide in beside the still card, which flips round for who to
call and back for its colour.

Your card → notifications (GS8): the page turns around the still toran and the lock screen rises; taps drop in on
a loop. Saved, a welcome lands on top of them.

Sign in and Get started swap places with the number kept (GI-117). Welcome back → code: the code screen opens on its own (Porcelain, no flight). After any code the
account decides where to go (`landAfterSignIn`); signing out goes back to Welcome back, or Welcome, never the full
opening again (`WelcomeArrival`).

Welcome → Join here (doctor or partner): JOIN (`pz_join.dart`) fades in over Welcome (`glide`) and plays its own
entrance: the a's white disc grows on Pro's soft rings, an indigo ring draws round it, the ten kinds (a doctor, each
partner, a hospital) fly out from the middle to their places on an oval and drift, threads run from the disc to each,
small glazed beads travel the threads (the network), a champagne hairline ring has a light going round it, and the
headline's last word rolls through the kinds ("Built for doctors.", "pharmacies." …) with a brushstroke in that kind's
print colour, its medallion lifting and its thread darkening. One ticker; the loop moves only painters and `Drift`, so
nothing rebuilds between two words (JOIN-05). Reduced motion: the settled frame, "doctors.". Join ApneDoctors then
goes to "join as a partner." (the real app's PT1). "join as a partner." slides in from the right; their number is the account's own
phone screen (`Door.partner`); after the code, the application fades in. Inside it the steps fade through each other
(the old one leaves before the new one arrives), and the practice card stays pinned at the top, shrinking as the page
scrolls.

Notifications → Today: the page clears to soft white and two rings of dots arrive round the a (vermilion, then haldi),
turning slowly; then it opens from its heart like a portal, a ring growing outwards, and Today rises inside it (`AuraEntrance`, started by
`TodayArrival(doors: true)`; a tap skips it). Later launches go straight to Today with a soft rise.

## Smooth, and clear of the island (founder, 2026-12-22)

**A loop never rebuilds the page.** A widget rebuilt by an `AnimatedBuilder` inside a `LayoutBuilder` (which most of our
pages are) makes the LayoutBuilder lay out again, and every parent up to the page repaints with it, whatever
`RepaintBoundary`s sit between. So anything that moves forever (an icon's one move, the Now and live dots, a floating
card, a ring, a caret) moves at paint time: `CustomPaint(painter: …, repaint: clock)`, `FadeTransition`, `BlinkCaret`
for carets, `Drift` (a paint-time shift), each in its own `RepaintBoundary`, with what it moves cached in another. A
one-time moment may rebuild while it plays; once it has played, nothing rebuilds. `test/screens/smooth_test.dart` holds
every screen to it (SM-01: two still frames redraw no words and at most 60 small pieces; getting in's one-time moments
and the arriving demos are left out on purpose).

**Clear of the phone's edges.** Pages draw under the island, notch or camera and the gesture bar, and keep their words
and buttons out of them from `MediaQuery.padding` (never a fixed number). SM-02 opens every screen on an iPhone with the
island (59/34) and an Android with a camera hole and three buttons (32/48) at 200% text: nothing readable or tappable
under the top, nothing fixed under the bottom. `PorcelainPage` sets the status bar for its ground (`statusBarFor`: dark
icons on light, light on night and dark grounds, SM-04). Phones stay in portrait (`main.dart`; iPhone's Info.plist).

**On the phone:** Android asks for the screen's fastest refresh rate (`MainActivity.kt`), iOS has ProMotion on
(`CADisableMinimumFrameDurationOnPhone`). The "Every screen" build has a frame meter (Every screen → Show the frame
meter): the refresh rate, the share of frames drawn in time and the slowest, from the phone's own timings (SM-03).
Measure smoothness only in a release build; a debug build is always slow.

## Large text (GI-60)

Every screen is checked at 200% text. The body scrolls; buttons grow taller. Fields whose content must stay on
one line (the phone number, the code digits) grow as far as their width allows and no further
(`fitScaler`, `digitScaler`). Labels and messages around them keep the person's full size.

## How Welcome matches the board

- `_T` in `pz_welcome.dart` is board WelcomeD's timeline: each moving part a `CssAnim` + `Keyframes` with the board's own
  delays, durations and cubic-béziers (the disc, the rings, the glide, the word wipe, the pops, the lines, the push-up,
  the sheet, the rolling word every 2.6 s). One clock, seconds from the first frame.
- First open plays from 0; opened before starts at 2.9 s with the a already in the lockup; reduced motion is the
  settled frame (GI-62). The objects shrink to fit and hide below 90 px, so 360×640 keeps the headline and the sheet.
- Checked by rendering the board in Chromium at 1.5 s, 4 s and 9 s beside the app's own frames; the goldens keep the
  settled page and three moments of the first open (`test/goldens/welcome_golden_test.dart`).

## The website (apnedoctors.in)

`lib/features/consent/web_pages.dart` writes every page of `site/` from the app's own notice and words (the front page,
the privacy notice, the deletion page); `test/legal` fails when they differ. After the notice changes:
`flutter test --dart-define=UPDATE_LEGAL=true test/legal`.

## Phone permissions

Notifications use `permission_handler` (`Permission.notification`). Android declares `POST_NOTIFICATIONS` in the
manifest. iOS: when the iOS project is first set up on a Mac, add `'PERMISSION_NOTIFICATIONS=1'` to the Podfile's
`GCC_PREPROCESSOR_DEFINITIONS` (permission_handler's documented setup); every other permission stays off.

Reminders use `flutter_local_notifications`: Android has core library desugaring on, the scheduled and boot
receivers in the manifest, and the status-bar mark `res/drawable/ic_stat_a.xml` (kept in release by `res/raw/keep.xml`);
iOS sets the notification centre's delegate in `AppDelegate.swift`.

## Native splash and icon (OP0, Porcelain)

Generated by `dart run flutter_native_splash:create` and `dart run flutter_launcher_icons` from the config at the end of
`pubspec.yaml`, after `node tool/brand/brand_png.js assets/brand` draws the art. The splash is white with the a alone,
its bounds centred on the screen, `PzWelcome.splashA` (76.8 dp) wide: Welcome's first frame draws the a in exactly that
place and size and then lifts it into its disc (first open) or glides it into the lockup (opened before), so the
hand-over has no blink (a test checks the place and size). Day only for now, like Welcome. The icon is the board
AppIcon: a porcelain tile (white to #F7F6F3), the a 0.57 of its width; Android's adaptive icon has the tile as its
background layer and a monochrome a for themed icons.
