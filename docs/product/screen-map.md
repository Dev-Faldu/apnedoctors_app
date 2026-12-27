# ApneDoctors: every screen

The whole application: the 186 screens of the final screen list
([doc](https://claude.ai/artifact/LYyrcac8LcojBTMXrSQkd7)), her space, and the team's tools. `[x]` built, `[~]` partly
built (what's missing is said), `[ ]` not yet. Specs: [getting in](specs/getting-in.md), [today](specs/today.md),
[her space](specs/her-space.md), [you](specs/you.md), [partners](specs/pro.md), [find and book](specs/book.md),
[in the room and after](specs/consult.md), [medicines](specs/medicines.md), [the companion](specs/companion.md), [reminders](specs/reminders.md),
[her space in depth](specs/her-space-deep.md), [ApneDoctors Mind and his space](specs/mind-and-his-space.md), [your records](specs/records.md), [fam](specs/fam.md).


## Opening and getting in (19 screens)
- [x] **G1 Splash**: Tap the icon; the a wakes, the alpana blooms, the name writes itself
- [x] **G2 Welcome**: "Health that feels like home.", Get started, I already have an account, Doctor or partner? Join here *(Porcelain, board WelcomeD, 2026-12-06)*
- [~] **G3 Sign up**: Phone number or Google *(Porcelain, board SignNumber, 2026-12-06: the number named exactly, this phone's number on Android, offline waits and sends; Google waits for keys)*
- [~] **G4 Enter code**: 6-digit code, autofill, resend timer, "Having trouble? Go to the reception desk" *(Porcelain, board SignCode, 2026-12-06: fills from the text on Android with one tap, the keyboard on iOS; wrong, expired, the wait and on hold said in words; offline checks when back; WhatsApp and a call wait for providers)*
- [x] **G5 Welcome back**: Signed out before: "welcome back, Priya", continue in one tap
- [x] **G6 Sign in**: Existing account only, never creates one *(the number screen in Porcelain, its own words)*
- [x] **G7 Basics**: Name, date of birth or just your age, gender *(Porcelain, boards SignName and SignBorn, 2026-12-07: the short name by the plan's rule with Change, "Mary or Mary Ann?", Today's greeting live; month and year wheels or just your age, the sheet that asks; four capsules for gender. BM-01 and GN wait for the founder; the device flag waits for DeviceCheck and Play Integrity)*
- [ ] **TI Talk instead**: Say your name, birth month, allergies and who to call; each field confirmed *(next; waits for speech to text and the private AI endpoint)*
- [x] **G8 Health**: Blood group, allergies, conditions you already know, all optional *(in your emergency card)*
- [x] **G9 Medicines and contact**: What you take now, an emergency contact *(who to call, on your card; what you take now, in your doctor's words, in your medicines)*
- [x] **G10 Your data, your rules**: What we keep, who sees it, consent per purpose (DPDP)
- [x] **G11 Parent consent**: Ages 13–17: a parent says yes before consults or medicines
- [x] **G12 Under 13**: Can't join alone; a parent adds them as family *(Porcelain full moment, 2026-12-07: the a asleep, Childline 1098, Show a grown-up)*
- [ ] **G13 Link ABHA**: Link your national health ID, or skip for now
- [ ] **G14 Create ABHA**: Make one with Aadhaar inside the app
- [ ] **G15 Connect your apps**: Health Connect or Apple Health, read only
- [~] **G16 Permissions**: Notifications, location, camera, each with its one job *(notifications; camera and location ask at first use)*
- [~] **G17 Home, first time**: One clear first action, nothing empty-looking *(Today)*
- [ ] **G18 Hospital landing**: Opened by scanning a hospital's QR: the hospital's name, Check in, I have a token already. Works as a web page too
- [ ] **G19 I have a token already**: Token from the desk + phone number, then follow it live

## The companion (wave A, [spec](specs/companion.md))
- [x] **Ask does it**: one step from your words, a card with Yes / Not now, the outcome, a link, Undo
- [x] **Handled for you (Today)**: today's count and the newest note, only when there's something
- [x] **Handled for you (inbox)**: notes and actions, today first; each opens where it belongs
- [x] **AI and automation (You)**: what it may use, its memory, automations for you and each person, everything it did
- [x] **Reminders on this phone (You)**: what comes next, turn on notifications, a test reminder
- [ ] **Make an automation in a sentence**, **Needs your yes** (paying, sharing), push for every note (wave B)

## Today, Discover and the living a (16 screens)
- [x] **T1 Today**: The home: one primary action, then your day
- [~] **T2 The a sheet**: See a doctor, find a hospital, scan in, order medicines, book a test, ask a doctor, SOS *(the Ask sheet does the step with your yes: find, book, move, cancel, mark a dose, remember; the SOS sheet)*
- [~] **T3 Updates**: Notifications and inbox in one list: visits, reports, orders, family *(Handled for you: what the automations noticed and the assistant did; push comes next)*
- [~] **T4 Search**: Doctors, hospitals, departments, medicines, tests *(doctors, in find a doctor)*
- [ ] **T5 Discover feed**: Shorts from verified doctors only, every claim stamped "doctor checked"
- [ ] **T6 Comments**: On a short; screened for crisis and abuse
- [ ] **T7 Report a post**: Two taps
- [ ] **T8 Doctor channel**: Their shorts and answers, follow, book them
- [ ] **T9 Following**: Doctors you follow
- [ ] **T10 Watch live**: A doctor live, send a question
- [ ] **T11 Ask a doctor**: Ask anonymously: one free a month, unlimited on Plus. A verified doctor answers
- [ ] **T12 Answers**: Your question with doctors' answers, book the one who answered
- [ ] **T13 You're caught up**: The feed ends, with one useful next step
- [ ] **T14 Snap camera**: Point at a medicine strip, a prescription or a report to add it
- [ ] **T15 Snap the strip**: A strip read and added to your list; you confirm it
- [ ] **T16 Speak instead**: Talk rather than type, in any language, on every text box

## Find care and book (15 screens)
- [~] **F1 Find a hospital**: Map and list near you: open now, shortest wait, nearest *(places near you: by shortest wait or distance (worked out on the phone), open now and till when, fees, doctors in today, filters; the drawn map waits for a map service)*
- [x] **F2 Hospital info**: Departments, timings, emergency 24×7, pharmacy, parking, wheelchair access, directions *(the place: open status, the wait right now, doctors in today, fee range, what’s on site, kinds of doctor as chips, directions)*
- [~] **F3 Pick a department**: Plain-word department cards. If you type what's wrong, it suggests a department and says "Not a diagnosis" (see conflict 2) *(which kind of doctor, in plain words, with doctors in today; "not sure" starts with General medicine; a suggestion from what you type comes with the pre-visit questions)*
- [x] **F4 Pick a doctor**: Who is in today, queue length, wait *(doctors in today, shortest wait first, each with their queue and fee)*
- [x] **F5 Doctor profile**: Verified registration, qualifications, languages, fee, timings. Facts only, no public star rating *(registration checked, years, languages, today’s queue, fee, free follow-up, room, no stars and why, tokens for 14 days)*
- [x] **F6 Who is visiting?**: You or anyone on your number; their details go with the token, not yours *(me, the people I manage, add a family member; adults who approve on their own phone come with Fam)*
- [~] **F7 Pay and confirm token**: Walk-in token or a slot, fee, pay by UPI app (one tap, no card form) *(confirm: token, time, be there by, ₹0 booking fee, pay at the desk; UPI waits for Razorpay keys)*
- [~] **F8 Payment done**: Token number, refund rule, what to do next *(you’re in: the token as a ticket and what to do next; payment receipts come with UPI)*
- [ ] **F9 Video consult: book**: Follow-ups, reports and small worries, in your language
- [ ] **F10 What a package includes**: A hospital's fixed-price package (delivery, surgery): what's in, what's extra
- [~] **F11 Book again**: The follow-up the doctor asked for; join the queue the moment it opens *(book again from a seen visit; free within the doctor’s follow-up window)*
- [x] **F12 Change or cancel visit**: New slot, or cancel with the refund rule shown first *(move to another token with the same doctor, or cancel; nothing is paid in the app yet, so no refund rule)*
- [ ] **F13 Refund status**: Where your money is, and when
- [ ] **F14 Payment history**: Every payment, for the whole family
- [ ] **F15 Insurance**: Your policy or scheme card, cashless at the desk
- [x] **Your care (Care)**: Everyone or one person; the next token as a ticket; your doctors; past visits (messages, getting ready and video later)

## The visit day (21 screens)
- [~] **V1 On the way**: Directions, time to reach, your place held *(your token today: be there by, bring along, directions, running late; travel time and the route need a map service)*
- [~] **V2 You're here**: At the gate: one button, scan in *(I’m here opens check-in; the geofence comes later)*
- [~] **V3 Scan to check in**: Scan the hospital's QR; the screen says scanning shares nothing from your record *(typing the desk code works now; the camera scan comes next)*
- [x] **V4 Type hospital code**: When the camera can't scan *(the desk code, six letters and numbers; it only ever checks you in)*
- [x] **V5 Sharing request**: The hospital asks to see your history: what, why, how long; saying no never affects care *(after check-in: your card's allergies and conditions, for today's doctor, today only)*
- [x] **V6 Your token**: Token as the hero, place in line, a wait from how fast this clinic is moving today, "as of 2 minutes ago" when offline *(token big, now seeing, ahead, about how long, the day as beads, read again every 10 seconds, "as of")*
- [ ] **V7 Pre-screening**: About six questions in your language, speak or tap, Skip any, "Question 3 of about 6", the brief builds live as you answer, with the line that it is not a diagnosis
- [ ] **V8 What the doctor reads**: The brief from your answers, every line traced to what you said
- [ ] **V9 Step out**: Tell the desk you need to leave for a bit; your place is kept or moved, and you see which
- [x] **V10 It's your turn**: Room number and the way there; the doctor has read your answers *(full vermilion with slow rays, the room and the doctor, I’m going in)*
- [~] **V11 In the consultation**: Live timeline of today's visit, the doctor's name and registration *(in the room: minutes since it began, your words for the doctor, the plan arriving line by line; the registration is on the plan)*
- [ ] **V12 Video call**: Doctor, live captions, drops to audio on a weak network
- [x] **V13 Lab results**: Values with the lab's own ranges, signed, never interpreted *(live 2026-12-24: REPORT, R16 and R17 under the release rule; V13's tests get Book these tests)*
- [x] **V14 Prescription**: Every line, who signed it and when, as the doctor wrote it *(your plan, at the chemist, Share)*
- [x] **V15 Pharmacy**: Received, packing, ready, collected; pickup code *(Porcelain, live 2026-12-24: from your plan to the one pharmacy you pick by name, pickup or delivery, each line priced per pack by its pharmacist, pay at the pharmacy; PICKUP the six-character code)*
- [ ] **V16 Final bill**: One bill for the whole visit, pay in the app, receipt PDF
- [~] **V17 Visit done**: Visit summary in plain words: each medicine as a card (what, when, how long), follow-up, reminders on *(your plan: medicines across the day, tests, advice, come back straight away if, the next few days, book the follow-up; reminders wait for push)*
- [x] **V18 Rate your visit**: About the visit, never a public score of the doctor *(did you feel heard: private to the clinic; and the next morning's check-in)*
- [ ] **V19 Referral**: The doctor sends you to a specialist; book from here
- [ ] **V20 Ask your doctor**: Follow-up questions within the doctor's free window
- [ ] **V21 Medicine delivery**: Prescription medicines to your door (see conflict 1)

## Medicines and lab tests (9 screens)
- [x] **M1 Medicine reminders**: Set from the prescription; mark taken or skipped *(your day on a sun arc: placed by your meals, Taken into the katori, Later, skipped, still open with the doctor's note, when needed with their limit, the strip counted down, two weeks for your doctors, course done, large type, Ba's; phone reminders wait for push)*
- [~] **M2 Medicine info**: How the doctor said to take it and common side effects, in plain words (see conflict 6) *(one medicine: the doctor's words, 1–0–1, the course, a missed one, the strip, how it's going; side effects wait for a doctor-written source)*
- [ ] **M3 Order from a pharmacy**: Nearby licensed pharmacies, price, delivery time (see conflict 1)
- [x] **M4 Substitute?**: Same salt, same strength, other brand: you approve or say no *(live: written beside offered, both as the pharmacist typed them; no keeps what the doctor wrote)*
- [ ] **M5 Track delivery**: Rx checked, packed, out, delivered
- [x] **M6 Book a lab test**: Tests your doctor ordered, home collection or walk-in *(live: one lab, by how many of the tests it does in its own words, then price, never by who pays; India's windows; the time to stop eating from the lab's own hours)*
- [~] **M7 Home collection tracking**: Collector on the way with a code to check at the door *(live: who's coming, DOOR the same code on both phones, JOURNEY from the lab's own system; the live map waits)*
- [~] **M8 Report detail**: One report in full, share PDF *(live: every value as printed with the lab's range and mark, the doctor's note; a PDF waits)*
- [x] **M9 Health trends**: Your own readings over time (BP, sugar), as recorded, no verdicts *(and pulse)*

## Records, sharing and consent (11 screens)
- [x] **R1 Records**: Visits, reports, trends, vaccines, from every hospital *(one thread of your visits, papers and vaccines, in Porcelain on the account since 2026-12-22, papers waiting for the records migration's deploy; hospitals through ABHA wait for ABDM)*
- [x] **R2 Visit detail**: One visit: what the doctor found and prescribed *(in Porcelain on the account: the visit as it happened, the signed plan, papers from that day, see them again)*
- [x] **R3 Search records**: Search the way you remember it: "that BP report from summer"
- [~] **R4 Upload a report**: Old paper reports in; you check what was read before it's saved *(typed as printed with its photos; reading the photo for you comes next)*
- [x] **R5 Vaccinations**: Yours and your kids' immunisation schedule: due, overdue, done *(as your doctor set it, reminders a week before; India's schedule waits for a paediatrician)*
- [~] **R6 Sharing**: Consent centre: who can see what, per category; withdraw any time *(your rules (care and two optional uses))*
- [ ] **R7 Share with any doctor**: A QR that shares chosen records for a set time, even with a doctor not on ApneDoctors
- [~] **R8 Who's looked**: Every read of your record, including emergency access, kept forever *(every look by your fam, the last 90 days on screen)*
- [~] **R9 Your health ID**: ABHA, blood group, allergies, profile *(from your card; ABHA waits for ABDM)*
- [ ] **R10 Edit health ID**: Change what you're allowed to change
- [x] **R11 Your data**: Download everything, correct it, delete my data (DPDP) *(download it all, delete my account)*

## Ghar: family (8 screens)
- [~] **Y1 Ghar**: Family feed: "Ba took her tablet", "Papa's report is ready" *(your fam: who you look out for and who looks out for you, I'm okay, the notes in your inbox)*
- [~] **Y2 Family members**: Everyone on your phone, and what you manage for each *(fam links with what each shares; people you manage stay in Care)*
- [x] **Y3 Add family member**: Child, parent or partner; adults approve on their own phone *(a code they send themselves; nothing pre-ticked)*
- [ ] **Y4 Home, managing Ba**: The whole app switched to act for one person, "Back to me"
- [ ] **Y5 Guardian access**: Who can act for you or your child, and how to take it back
- [ ] **Y6 Pregnancy visits**: The antenatal visit schedule, booked one by one
- [ ] **Y7 Admitted: family view**: Ward, doctor, today from the care team, with the patient's permission
- [ ] **Y8 Discharge summary**: What was done, medicines to take home, follow-up booked

## Safety and the companion (6 screens)
- [x] **E1 Emergency card**: Blood group, allergies, medicines, who to call; works offline and from the lock screen
- [~] **E2 SOS in progress**: Calling 108, family told your live location, emergency card on the lock screen *(hold to call 112, tell my people with a map link, I'm safe now, nearest emergency rooms; live location and the lock screen wait for wave B)*
- [x] **E3 Help in one tap**: 112, ambulance 108, Tele-MANAS 14416 *(the SOS sheet)*
- [ ] **C1 Companion**: Check-in chat with the organs, on by default; can be turned off in settings
- [x] **C2 Crisis support**: Helplines first, before any reply *(the assistant screens crisis words first)*
- [ ] **C3 Talk to a doctor**: The companion hands you to a real doctor

## Insurance ([plan](plan/deep/09-sos-insurance-mind-companion.md))
- [~] **INS1 Cashless approval**: the request as a ticket, what goes and to whom, your yes, the insurer's hour as a dial, approved, past the hour, not approved *(atlas, sample world; the real app says it switches on soon until ApneDoctors OS admissions and NHCX; INS1-01–INS1-04)*
- [~] **INS2 Your claim, in progress**: the claim as a pack, six papers found or asked for, three yeses (the papers, the form line by line with the amount exactly the bill's, the send through NHCX or a pack you send), filed, two policies *(atlas, sample world; the real app says it switches on soon until NHCX and ApneDoctors OS; INS2-01–INS2-05)*
- [~] **INS3 Claim status**: the insurer's date on a tear-off calendar page, the claim's line of stops with when and where each came from, asked, past their date, paid, paid less (their reasons in their words), not paid *(atlas, sample world; the real app says it switches on soon until NHCX; INS3-01–INS3-06)*
- [~] **INS4 The insurer asks for something**: their question big in their words, Ba's reply as a letter with the papers clipped on (one from records, one asked of the hospital through ApneDoctors OS, or its desk asked by you, or the pages added by you), the words yours to change, stamped SENT only with your yes *(atlas, sample world; the real app says it switches on soon until NHCX; INS4-01–INS4-05)*

## You, settings, lock screen and widgets (18 screens)
- [x] **S1 You and settings**: Profile, health ID, family, emergency card, privacy, help *(You)*
- [ ] **S2 Switch account**: Personal, pro and work profiles in one switcher
- [x] **S3 Notifications**: App, WhatsApp or SMS for each kind; quiet hours; nothing clinical in the text
- [ ] **S4 Accessibility and display**: Text size, contrast, dark mode, read aloud
- [ ] **S5 App lock**: Fingerprint, face or PIN; emergency card still opens
- [ ] **S6 Help**: Chat, and a phone number a person answers
- [~] **S7 Grievance officer**: Name, contact, response time (DPDP and IT Rules) *(the line is there; the name and email are legal blanks)*
- [x] **S8 Terms and privacy**: The fine print, made plain *(the privacy notice)*
- [x] **S9 Delete my account**: Statutory, and it actually works
- [ ] **W1 Lock screen: live queue**: Token and wait as a Live Activity
- [ ] **W2 Dynamic Island**: Token and turn alert on iPhone
- [~] **W3 Lock screen: medicine**: Next dose, Took it, In 15 min *(reminders on this phone at your moments and for Later, private words; Took it from the lock screen comes with notification actions)*
- [ ] **W4 Home screen widgets**: Token, next dose, blood group and allergy
- [ ] **W5 Widget gallery**: Pick the widgets you want
- [ ] **W6 Home, large text**: The home at the largest text size
- [ ] **W7 Prescription, large text**: Readable for parents and grandparents, read aloud
- [ ] **W8 Dark mode**: Home, token and prescription in dark
- [ ] **W9 Lock screen: on its way**: Medicines or the sample collector, live

## States and edge screens (16 screens)
- [x] **X1 Wrong code**: The code didn't match; tries left, send a new one
- [x] **X2 Age only**: No birth certificate; "about 52" is enough
- [ ] **X3 No doctors free**: Token for later today, or another place
- [ ] **X4 Running late**: Your spot held till a time; the desk gets your ETA, not your location
- [ ] **X5 Doctor running late**: Queue paused, place kept, the real new wait
- [ ] **X6 Missed your turn**: Rejoin today's queue, and where you'd land
- [ ] **X7 Wrong QR code**: Another hospital's code, or an expired one
- [ ] **X8 Payment failed**: Spot safe for 10 min; try again or pay at the desk
- [~] **X9 Empty records**: Bring old ones in with ABHA or a photo *(add a paper with its photos; ABHA waits for ABDM)*
- [~] **X10 Offline**: Token, emergency card and saved prescriptions still work *(your card works offline)*
- [ ] **X11 Permission off**: Why we need it, how to turn it on, or type the code
- [x] **X12 Signed out**: After 30 days or a new phone; everything is still there *(Welcome back with the banner)*
- [ ] **X13 Update required**: Why, what's new, nothing gets lost
- [ ] **X14 Down for maintenance**: Back by a time; what still works
- [x] **X15 Something went wrong**: What happened and what to do
- [x] **X16 Account on hold**: Reason and how to appeal

## Pro mode and partners (34 screens)
- [~] **P1 The switch into Pro**: in Porcelain, a full moment: the patient bar slides away, a thin indigo ring draws once round the a, Pro's bar rises (Today, Patients, the orb, Inbox, Studio), the two sides kept apart said plainly, back to your own health one tap *(atlas P1, P1-back; P1-01–P1-03; the real app still opens the older Pro welcome until the switch in You is wired)*
- [~] **P2 Who are you?**: in Porcelain: six clinicians as big white capsules, the chosen one indigo and saying which council is next, an AYUSH doctor's system (NCISM or NCH), partners to the Partners app *(atlas P2, P2-doctor, P2-ayush, P2-ayurveda; P2-01–P2-03; the real app still runs the older four kinds)*
- [~] **P3 Your registration**: in Porcelain: the registration builds on a certificate card as it's typed, her state's council or NMC, the server's own rule for the number, looked up in the register, two states kept, suspended or taken refused in words *(atlas P3 and six states; P3-01–P3-03; the register lookup needs HPR through ABDM, a person checks NMC until then; the real app still runs the older application)*
- [~] **P3b Found in the register**: in Porcelain: the register's words as printed in one card, its FOUND stamp landing once, her name matched allowing for order and initials (mint) or not hers (a person checks), Yes or Not me *(atlas P3b, P3b-differs; P3b-01–P3b-02)*
- [~] **P3c Three papers**: in Porcelain: the certificate, degree and photo ID as cards whose papers fill in as they're taken, read line by line with mint checks against the register, another name asks for the paper that shows the change, another number never taken quietly, an Aadhaar masked on the phone, a file too big refused *(atlas P3c and six states; P3c-01–P3c-04; reading needs the private AI endpoint; the real app still uploads the older way)*
- [~] **P3d A quick selfie**: in Porcelain: asked first with what happens to the photo, the front camera with an oval and a mint ring drawn once while she holds still, live and matched, too dark asked again, a doubtful match to a person, a video check with a person instead *(atlas P3d and six states; P3d-01–P3d-04; liveness and face match need a provider)*
- [~] **P4 Under review**: in Porcelain: a Full moment, the a with an indigo arc turning while a person looks, the pre-checks as beads filling once, a flag for the person (never a decision), "A person decides" with the last 30 reviews' median, past it said plainly, set up your Pro while you wait, approved *(atlas P4 and four states; P4-01–P4-03; the real app still shows the older status page)*
- [~] **P4b One thing to fix**: in Porcelain: who asked and their words, the paper as it came in beside what's wanted, only that paper opens, read before it goes, everything else kept as sent *(atlas P4b, P4b-read, P4b-still; P4b-01–P4b-03)*
- [~] **S1 We read it from your registration**: in Porcelain: her qualifications as printed, a line down to the specialty they mean in Pro's indigo, the table's own line shown, unknown ones to a person, wrong or newer told to a person *(atlas S1, S1-ortho, S1-unknown; S1-01–S1-03; the table waits for a doctor's check)*
- [~] **S2 How do you practise?**: in Porcelain: six switches (OPD, procedures, OT, ward rounds, video, home visits), each with what it brings, OPD on with why, at least one, nothing shown to patients until its hours *(atlas S2, S2-video, S2-none; S2-01–S2-02)*
- [~] **S3 Your Pro, built for you**: in Porcelain: her Pro on a card with its bar, her specialty's and practice's tools as switches, tools from other specialties added, the core always on, kept while a person checks *(atlas S3, S3-added, S3-waiting; S3-01–S3-04)*
- [~] **P5 Pro home**: in Porcelain from board ProToday: the clinic pill, the day's line, the next patient in the float stack with the brief inside (Open brief, Call in), Needs you, arrivals by the desk code as a live row, the day as beads, the desk code, pause new bookings; the card follows the patient in place with Undo *(atlas P5, -called, -room, -paused, -first, -done; P5-01–P5-04; the older Today runs on the live queue until wired)*
- [~] **MBRIEF Morning brief**: in Porcelain: a sheet over Today at her time: anyone worse first, reports waiting with their release clocks, today's patients with since-last-visit chips, when it comes; never a diagnosis *(atlas MBRIEF, MBRIEF-quiet; MBRIEF-01–MBRIEF-03)*
- [~] **SCHED Schedule and hours**: in Porcelain: the day as a time column, tokens as white cards, likely to miss in lilac (never a number) with why and Ask them to confirm, free slots dashed with Fill from waitlist or walk-ins, your hours by day *(atlas SCHED, SCHED-offered, SCHED-hours; SCHED-01–SCHED-03)*
- [~] **PLIST Patient list**: in Porcelain, Pro's Patients tab: needs you first (worse, report, review due, message, each from its source), then everyone, search by name or token, nothing found in words, a first day *(atlas PLIST, PLIST-none, PLIST-first; PLIST-01–PLIST-03)*
- [~] **PPAGE A patient's page**: in Porcelain: the share in a band with Who looked, their card, a report as printed with your note signed and sent, doses as marked, a standing grant's review and readings, sharing stopped keeps only your visits *(atlas PPAGE, PPAGE-standing, PPAGE-ended; PPAGE-01–PPAGE-03)*
- [~] **PBRIEF Patient brief**: in Porcelain: a sheet over Today, the allergy band only from a shared card (never "no allergies"), lines in 20 seconds each with its source capsule, the pre-visit answers, two weeks of doses, Call in *(atlas PBRIEF, PBRIEF-first, PBRIEF-unshared; PBRIEF-01–PBRIEF-03)*
- [~] **ROOM Consult room**: in Porcelain: brief, scribe and pad as three tabs on a phone, side by side from 840 px; sign waits for every line checked *(atlas ROOM, ROOM-pad; ROOM-01–ROOM-02)*
- [~] **SCRIBE-P Scribe, live**: in Porcelain, inside ROOM: the listening rings with her yes, Pause, drafted lines by who said them muted until kept, a medicine said aloud an unchecked pad line, waiting and a no *(atlas SCRIBE-P, SCRIBE-P-wait, SCRIBE-P-no; SCRIBE-01–SCRIBE-03)*
- [~] **SIGN Review and sign**: in Porcelain: the note drafted from what she said, every part hers to change (marked), the checked lines, eSign and a certificate switch on soon, the seal stamps once with council and time, sent, audio deleted *(atlas SIGN, SIGN-signed; SIGN-01–SIGN-03)*
- [~] **PVIDEO Video consult**: in Porcelain, VCALL's look dark at every hour: confirm who this is from the booking first, captions and scribe with their yes, the pad for video with the prohibited list as a grey row *(atlas PVIDEO, PVIDEO-call, PVIDEO-pad; PVIDEO-01–PVIDEO-03)*
- [~] **INBOX Inbox**: live 2026-12-24 for lab results and scans: critical values first with no draft and I've seen it, reports waiting for her note (INBOX-report, INBOX-scan); a row to Messages; patients' messages switch on soon. In Porcelain, Pro's Inbox tab: a red flag first with Call and no draft (shown the emergency screen), replies drafted in her voice that never make the clinical call, Edit, Send with Undo, nothing waiting in words *(atlas INBOX, INBOX-clear; INBOX-01–INBOX-03)*
- [~] **WATCH Follow-up watchlist**: in Porcelain: worse first with Call, Message and Book earlier, Same, Better, no answer (asked once), her own questions; Call says calls switch on soon *(atlas WATCH, WATCH-quiet; WATCH-01–WATCH-03, CALL-01)*
- [~] **LETTERS Letters and certificates**: in Porcelain: drafts on her letterhead, a source on every line, every judgement a blank only she fills, signing waits for each, discharge summaries soon *(atlas LETTERS, LETTERS-none; LETTERS-01–LETTERS-03)*
- [~] **S4 Ortho surgeon: today's OT**: in Porcelain: a case per card in the OT's order, anything missing first in warning with what the agent did and one next step, five beads, every check with what proves it, the WHO checklist ticked in theatre *(atlas S4, S4-who, S4-none; S4-01–S4-03)*
- [~] **S5 Ortho surgeon: op note**: in Porcelain: her dictation in its parts (nothing filled in for her), implants logged by GS1 barcode, signing waits for every part and implant, a recall finds every patient with the lot *(atlas S5, S5-scan, S5-done, S5-recall; S5-01–S5-03)*
- [~] **S6 Ortho, no surgery: joint clinic**: in Porcelain: range of movement per joint and direction over visits, ink dots and one indigo line, her goal only if she set it, today's measurement as typed, Send physio plan *(atlas S6, S6-first; S6-01–S6-03)*
- [~] **S7 General medicine: reviews due**: in Porcelain: only the reviews she set, past first with how far past and what the agent noticed, Remind (her draft, sent by her) and Book (a free token offered), coming up, closed on their own *(atlas S7, S7-none; S7-01–S7-03)*
- [~] **S8 Paediatrics: growth and vaccines**: in Porcelain: WHO curves as hairlines, the child's points in ink with one indigo line, a z-score on every measurement with the standard named, vaccines due on her chosen schedule (national or IAP) against the record *(atlas S8, S8-iap, S8-first; S8-01–S8-03)*
- [~] **S9 OB-GYN: the pregnancy line**: in Porcelain: forty week beads with today's Now dot, every stop from her plan at its week, a missed visit flagged first with Remind or Book, the PCPNDT line (no tool records or shows the baby's sex) *(atlas S9; S9-01–S9-03)*
- [~] **S10 Geriatrics: every medicine from every doctor**: in Porcelain: one list as written with who and when, the same salt twice flagged with both sources (write to the other doctor or mark checked), interactions switching on with a licensed database *(atlas S10, S10-one; S10-01–S10-03)*
- [~] **S11 Endocrinology: the 14-day profile**: in Porcelain: one day from 14 days of sensor readings (median in ink, the middle half in indigo, 5th and 95th as hairlines), time in range only in the range she sets, coverage from the readings, too few days said *(atlas S11, S11-unset, S11-few; S11-01–S11-03)*
- [~] **S12 Pulmonology: a breathing test**: in Porcelain: the spirometer's export before and after the bronchodilator, percent predicted and LMS z-scores on the GLI equation she chooses, each z on a ruler, no interpretation words *(atlas S12, S12-2012; S12-01–S12-03)*
- [~] **S13 Infectious disease: a culture with the hospital's rules**: in Porcelain: the culture as printed (the lab's letters and MICs, never coloured), flags only from CIMS's own rules tagged with their version, a restricted start waiting for his yes *(atlas S13, S13-norules, S13-growing; S13-01–S13-03)*
- [~] **S14 Rheumatology: the 28-joint count**: in Porcelain: a body figure facing you and the hands as rows, each joint tapped through tender, swollen, both (shapes, not colours), DAS28-ESR, DAS28-CRP and CDAI live from their formulas as a trend with each scale's own bands *(atlas S14, S14-cdai; S14-01–S14-03)*
- [~] **S15 Cardiology: ECGs, home pressure, the stent card**: in Porcelain: ECGs as cards with no reading of ours, his home pressures as typed with the mean named, the stent card from the implant scan on his medical ID, his watch only with his yes *(atlas S15, S15-watch; S15-01–S15-04)*
- [~] **S16 Cardiothoracic: the ICU handover in SBAR**: in Porcelain: situation and background from the chart with every line's time, a newer chart value shown before it's used, assessment and recommendation blank for him alone, the handover waiting for both *(atlas S16; S16-01–S16-03)*
- [~] **S17 Neurology: the seizure diary**: in Porcelain: every entry as logged in his words with who logged it, counts by week or month from the dates as ink bars, zero said honestly, her prescription change at its real day *(atlas S17, S17-month, S17-none; S17-01–S17-03)*
- [~] **S18 Neurosurgery: scans side by side**: in Porcelain: the one dark viewer card in Pro, two studies named with where and when, scrolling locked by position in the head, one study shown alone *(atlas S18, S18-one; S18-01–S18-03)*
- [~] **S19 Nephrology: the dialysis week and kidney tests**: in Porcelain: seven columns as the unit recorded each session, a record not sent never filled in, eGFR by CKD-EPI 2021 not worked out once dialysis starts, weights doctor-side *(atlas S19, S19-this, S19-pre; S19-01–S19-04)*
- [~] **S20 Haematology: blood counts and transfusion plans**: in Porcelain: counts as printed with the lab's range and her own line, plans with the blood bank's cross-match steps as reported, a draft sent only on her yes, a shortfall in the bank's words *(atlas S20, S20-ready, S20-short; S20-01–S20-03)*
- [~] **S21 Oncology: the cycle calendar, labs and her diary**: in Porcelain: cycles on a line as he set them, the labs her protocol asks with a slip sent on his yes, her diary with severe answers on top, words screened with the app's own screen and Call her *(atlas S21, S21-crisis, S21-done; S21-01–S21-04)*
- [~] **S22 Critical care: the bed board and monitor alerts**: in Porcelain: beds as tiles with key lines as charted and their times (late ones in words), monitor alerts as live rows in the monitors' own words, I'm on it, the gateway not connected said so *(atlas S22, S22-quiet, S22-off; S22-01–S22-04)*
- [~] **S23 General surgery: the pre-op checklist**: in Porcelain: tomorrow's list with a bead per item, each patient's WHO and hospital items with the event that proved each in caption, his own tick where none can, a reminder that ticks nothing, a missing consent in warning, ready when every item is proved *(atlas S23, S23-missing, S23-ready; S23-01–S23-04)*
- [~] **S24 Urology: the stent register**: in Porcelain: every stent on one line from the day it went in to the date he set, days past in warning, chased by his own rule with every reminder kept, handed back past his limit (the desk or his call), today's stent with no date until he picks one, removed ones with who and when *(atlas S24, S24-none; S24-01–S24-04)*
- [~] **S25 ENT: hearing tests overlaid and compared**: in Porcelain: the audiogram as audiologists draw it, right O solid and left X dashed, one ear over time with the older test muted, changes as signed numbers, gaps said in warning, the four-frequency average named with no grade *(atlas S25, S25-compare, S25-one; S25-01–S25-05)*
- [~] **S26 Ophthalmology: vision and pressure for each eye**: in Porcelain: two columns, OD and OS, vision as recorded or logMAR by the named formula, pressure with its method (another method hollow and said), her own dashed target per eye, fundus and OCT tiles as DICOM, one not sent said in warning *(atlas S26, S26-logmar, S26-first; S26-01–S26-05)*
- [~] **S27 Plastic surgery: six guided angles, side by side**: in Porcelain: her yes for today first (asked on her phone, a no kept), the six angles as a grid, the camera with the last outline and a level line in degrees, side by side at one angle with two dates and no score *(atlas S27, S27-consent, S27-camera, S27-first; S27-01–S27-05)*
- [~] **S28 Gastroenterology: the scope report in MST terms**: in Porcelain: each MST term with his words beside it, two fitting terms offered never chosen, a site not dictated said in warning never filled as normal, the scope's images placed by site, signing after every line, his conclusion his words, the dictation untouched *(atlas S28, S28-said, S28-signed; S28-01–S28-05)*
- [~] **S29 Anaesthesia: the pre-anaesthetic check**: in Porcelain: her history with its sources, the airway only as entered (gaps in warning), results as printed with the lab's range and mark, the ECG hers to read, fasting clock times from her rule sent only with her yes, the ASA grade as capsules she chooses, never computed, signing after both *(atlas S29, S29-signed; S29-01–S29-05)*
- [~] **S30 Emergency: the triage board**: in Porcelain: from the ApneDoctors OS ER in the hospital's own scale (ESI), each level the triage nurse's with who and when, a re-triage showing both, ambulances with the crew's words, a wait past the ER's own time in warning, I'll see them with Undo, the board as last read when the ER doesn't answer *(atlas S30, S30-stale; S30-01–S30-05)*
- [~] **S31 Dermatology: pins and their photo timeline**: in Porcelain: the body front and back with numbered pins in her words, each pin's photos in date order with how they were taken (dermoscopy marked), first and latest side by side (his phone's said so, no score), sizes only as she measured, a new pin where she taps *(atlas S31, S31-back, S31-none; S31-01–S31-05)*
- [~] **S32 Psychiatry: questionnaires over time**: in Porcelain: PHQ-9 and GAD-7 he filled in, scored as the scales say over time (one left blank not scored), item 9 above zero at once in an SOS-soft band until marked seen, the scales' own cut-offs only in their sheets, private notes behind her own lock *(atlas S32, S32-item9, S32-notes; S32-01–S32-05)*
- [~] **S33 Rehab: the Barthel Index over time**: in Porcelain: the ten items in the index's own words, each level chosen by the person who saw her do it (who and when), not scored yet in warning, the total only once all ten are in and added to her line, the FIM only with its licence *(atlas S33, S33-done; S33-01–S33-05)*
- [~] **S34 Sports medicine: return to play, stage by stage**: in Porcelain: the six stages she set as beads she clears one by one (sooner than 24 hours asks first), full contact only with her signed clearance, his words from each stage, words that it came back put to her (back a stage or keep him), his coach told only the stage *(atlas S34, S34-back; S34-01–S34-05)*
- [~] **S35 Radiology: dictation to report**: in Porcelain: RadReport's template with each part's source, her dictation landing as said and unchecked, the earlier scan side by side with slices together, a critical finding only when she marks it through the hospital's chain until read back, signing after every part is checked *(atlas S35, S35-critical, S35-signed; S35-01–S35-05)*
- [~] **S36 Pathology: the sign-off queue**: in Porcelain: reports with a jump from last time first, each jump the lab director's own delta check with both values and the rule in warning, values as the analyser gave them with the lab's ranges and marks, checked or rerun before signing and releasing, nothing waiting said plainly *(atlas S36, S36-empty; S36-01–S36-05)*
- [~] **S37 Dentistry: the tooth chart, plan and estimate**: in Porcelain: both arches as she faces the patient with FDI numbers (removed teeth dashed), a tooth tapped to plan from her own fees, the estimate added up (not the bill), sent for the patient's yes and asked again after a change *(atlas S37, S37-sent; S37-01–S37-05)*
- [~] **S38 Ayurveda: Prakriti and the pad**: in Porcelain: her answers to the questionnaire the vaidya chose, added up as it says, the Prakriti recorded as the vaidya's own choice, a pad that writes only formulations from the Ayurvedic Formulary of India (anything else refused in words), every line in the vaidya's words before signing, NAMASTE codes soon *(atlas S38, S38-signed; S38-01–S38-05)*
- [~] **S39 Homoeopathy: case notes and the potency log**: in Porcelain: her case notes by section, the potency log by date with his words as written (never read for meaning), today's remedy only from the Homoeopathic Pharmacopoeia of India (anything else refused in words), earlier potencies beside it, the potency hers to pick and her own words before signing *(atlas S39, S39-signed; S39-01–S39-05)*
- [~] **S42 Optometry: refraction to a glasses prescription**: in Porcelain: each eye's sphere, cylinder and axis in standard steps with last time beside each, add and PD, a new cylinder waiting for her axis, the prescription in its written form with the plus-cylinder form by transposition and the reading power as sphere plus add, signed and then fixed, and the optician he picks only with his yes *(atlas S42, S42-sent; S42-01–S42-05)*
- [~] **S41 Clinical psychology: therapy notes locked with her key**: in Porcelain: session notes encrypted with her own key (nobody else, the assistant included, reads them), locked until opened and again after 5 minutes or Lock now, today's note saved and locked, no pad and a referral to a psychiatrist only with the patient's yes, the recovery code shown once, her RCI registration, the patient seeing times never notes *(atlas S41, S41-open, S41-key; S41-01–S41-05)*
- [~] **S40 Physiotherapy: home exercises and his ticks**: in Porcelain: his week as beads for each morning and evening (no streaks, nothing said about days without a tick), his words as written, the plan as video cards from the library (videos soon, steps in words), sets, reps and when hers, sent to him and asked again after a change *(atlas S40, S40-new; S40-01–S40-05)*
- [x] **Your practice and hours (PR9)**: Fee, clinic, kind of doctor, languages, visit length, free follow-up, room, what’s on site, the clinic on the map, the desk code; each day closed or one or two times
- [x] **Today's patients (P5)**: The day's tokens with their words, checked in, running late; call them in, start, seen, didn't come
- [ ] **P6 Question inbox**: Patients' free questions to answer
- [ ] **P7 Answer a question**: Write or record an answer
- [ ] **P8 Record a short**: Film a short for Discover; checked before it goes out
- [ ] **P9 Go live**: Start a live session
- [~] **P10 Insights**: Views, followers, questions answered *(P10a your practice by week, counts only, live from `my_practice_weeks`; P10b how patients find you says it switches on soon, and that ranking is never for sale; views and followers come with Discover)*
- [~] **P11 Earnings**: Consults and payouts *(P11a–P11d drawn with sample numbers in the atlas; the real app says payments switch on soon and patients pay at the desk, until Razorpay)*
- [x] **P12 Pad home**: The prescription pad *(in your room now, your templates, signed today)*
- [~] **P13 Find patient**: By phone or name *(by name or today's token, among today's list and those signed for before; no phone search yet)*
- [~] **P14 Scan patient QR**: Open a patient who shared with you *(drawn; switches on soon: ABDM consent requests)*
- [x] **P15 Patient summary**: The brief in the patient's own words, and the history they shared *(allergies and conditions shared for today, the last visit with you and the day after)*
- [~] **P16 New prescription**: Repeat the last one, dictate in Gujarati, Hindi or English, or type *(repeat last, templates, type; dictation waits for a transcriber)*
- [~] **P17 Add medicine**: Search the formulary *(the doctor's own often-written names; no formulary yet, so nothing is looked up)*
- [x] **P18 Dosage**: Dose, timing, duration *(with how the patient will read it, live)*
- [x] **P19 Allergy alert**: Shows the stated allergy; the doctor decides, nothing blocks
- [x] **P20 Advice and follow-up**: Instructions and the next visit *(tests, advice, see again in, come back sooner if, a note)*
- [x] **P21 Preview**: What the patient will be handed
- [~] **P22 Sign**: Signed once, released to patient and pharmacy together *(to the patient; pharmacies come with medicines)*
- [x] **P23 Sent**: Done, with what happens next
- [x] **P24 Templates**: The doctor's own reusable advice
- [x] **P25 History**: Past prescriptions *(opened or not)*
- [x] **PT1 What do you run?**: Eight kinds, each in its own pair; a hospital applies and its home is ApneDoctors OS (soon); I have a team code; I'm a doctor *(Porcelain, live, 2026-12-24)*
- [x] **PT2 Let's verify you**: The kind's licences as typed, checked with the server's own patterns, a person approves; then P3c, P3d and P4 as for doctors *(live)*
- [x] **PT3 Your team**: Invite by phone with one role (the code works only from that number, sent by the owner on WhatsApp or as a text), change a role, take someone off, cancel an invite, leave; what each role sees; join with a code *(live on `org_team` … `org_join`)*
- [x] **B1 Switch between your businesses**: Every business you're in, its kind and your role *(live on `my_orgs`)*
- [ ] **B2 Business welcome**: Hospitals and clinics: run it on ApneDoctors OS on the web
- [x] **Q1 Partner welcome**: The pharmacy's Today from board PartnerPharmacy: only what's real (a lapsed licence, one running out, someone invited); orders say they switch on soon *(live on `org_home`; L1 the lab's, PTODAY every other kind's)*
- [x] **Q2 Store details and documents**: Licences with their expiry, amber 90, 30 and 7 days before, a required one lapsed pauses new orders; the owner changes number and date *(live on `org_licences`, `save_org_licence`)*
- [x] **Q3 Orders**: Incoming prescription orders *(live on `org_orders`: what needs you, packing, ready, on its way, earlier; a rider sees only theirs, with the amount to collect)*
- [x] **Q4 Order detail**: Verify the Rx, offer a same-salt substitute *(live: the prescription as signed, priced per pack never above the MRP, ready by, can't fill with a reason, another brand asked once and never against No substitute)*
- [x] **Q5 Packing and rider handover**: Pack, hand over, logged *(live: batch and expiry as printed, Schedule H1 marked, the patient's code typed at the counter or the door, five wrong tries lock it; Q5-register the H1 register)*
- [x] **Q6 Stock**: On hand, add stock *(live on `org_stock`, `stock_save`, `stock_move`: batches as printed, running low from the shop's own sales, every move with its reason, an order handed over comes off the shelf; EXPIRY the radar and returns, PAI4 reorder drafts the owner approves and sends from their phone)*
- [x] **Q7 Payouts**: Money owed and paid *(live on `org_money`, owner only: what patients paid for orders handed over, by week; fees and payouts switch on with payments)*
- [x] **Partners' L1 Lab: Today**: The lab's day: a critical value first, orders to check, late visits, tubes at the desk *(live on `org_lab_orders`, `org_criticals`)*
- [x] **Partners' L2 Samples and home collection**: By where each order stands; a collector sees only their own visits *(live: L1-order checked in the lab's own words and matched by hand, L2-visit given to a collector and collected with each label as printed, COLROUTE by collector and window; the map waits)*
- [x] **Partners' L3 Receive tubes**: Each tube checked on arrival; a rejected one re-collected free *(live)*
- [x] **Partners' L4 Results from the machines**: Pulled by barcode and the machine's code, or typed as printed *(live; QFLAG delta holds and Westgard's rules, released only by a person)*
- [x] **Partners' L5 A critical value**: The ordering doctor first, then the pathologist, the owner and a call to the patient, every 15 minutes nobody has seen it *(live; CHAIN who was told)*
- [x] **Partners' L6 The signed report**: The pathologist signs; delivered under the release rule *(live; L1-tests the lab's own catalogue)*
- [x] **Partners' I1 Every machine, every slot**: Each room's day, the radiologist reporting *(live on `org_imaging_day`: who's here, scans to report and sign, Form F to file; I-booking one scan; I-setup rooms and studies in the centre's own words)*
- [x] **Partners' I2 PCPNDT Form F**: Filled in ahead, signed by the doctor, filed *(live; no field for the baby's sex, words that would tell it refused; signed before the report)*
- [x] **Partners' I3 Images and report delivered**: The signed report, the images in the centre's own viewer *(live; to the doctor at once, the patient with her note or 24 hours after signing; patient SCAN → SCAN-mine, doctor INBOX-scan)*
- [x] **Partners' HC1 Home care: shifts**: Visits by window; the rules propose a nurse (her service, a woman when asked, free then, nearest, fewest visits), the coordinator confirms *(live on `org_homecare_day`, `homecare_assign`: HC-visit one visit, decline with a reason; a nurse sees only her own, I'm on my way, I'm here with the patient's code; HC-setup services and nurses in the agency's own words; patient HCARE → HCARE-mine)*
- [x] **Partners' HC2 Home care: the visit note**: Vitals as the numbers she took, the care she gave, her notes; signed with her registration *(live; typed for now, the spoken note waits for the private AI; the counter never reads a note; the patient sees it exactly as written)*
- [x] **Partners' A1 Ambulance: a request from SOS**: Requests within 30 km of a vehicle on duty, only how far and what's needed; the first to take it gives their own minutes *(live on `ambulance_board`, `ambulance_accept`, `ambulance_duty`: A-setup vehicles as registered; patient SOS → AMB, 112 and 108 first, the medical ID only if turned on; never instead of 112 or 108)*
- [x] **Partners' A2 Ambulance: on the way**: Who, where, their number and words, the medical ID if sent; with them, to a hospital named by the crew, handed over or not taken anywhere *(live on `ambulance_job`, `ambulance_step`; patient AMB-mine: the service, vehicle, crew's first name, their estimate, how far as the crow flies and as of when, cancel before arrival; a map and road times wait for a map service, the ER told ahead for ApneDoctors OS)*
- [x] **Partners' BB1 Blood bank: stock and cross-match**: The shelf by group and component, bags as printed, those running out; cross-match requests from doctors, each step by the centre's staff, the bags they pick *(live on `blood_stock` … `blood_request_step`; the doctor's XM1, XM-new, XM-one from P5; never decides which blood suits whom; e-RaktKosh sync waits)*
- [x] **Partners' E1 Equipment rentals**: What's free, rentals asked, handed over with the deposit and back with their condition, each item's cleaning record before it goes out again *(live on `equipment_board` … `equipment_step`; the patient's EQUIP and EQUIP-mine from Care; the rent and deposit at the door until payments switch on)*

## Plans, prices and how we sell them (13 screens)
- [ ] **L1 Plans**: Free, Plus and Family, monthly or yearly toggle, "Try 7 days free"
- [ ] **L2 Checkout**: 7 days free, UPI autopay or card, reminder 3 days before the charge
- [ ] **L3 Subscribe on iPhone**: The App Store sheet where Apple requires it
- [ ] **L4 Welcome to Plus**: What you just got, and one next step
- [ ] **L5 Your plan**: Renewal date, monthly or yearly, change plan, payment method, receipts
- [ ] **L6 Family plan members**: Who's on it, add or remove, up to 5
- [ ] **L7 Trial ends soon**: 3 days before the first charge: what you've used, keep or cancel
- [ ] **L8 Cancel plan**: What you keep and the day it ends; no guilt screens
- [ ] **L9 Renewal didn't go through**: Grace days left, pay now
- [ ] **L10 Plan ended**: Back on Free; nothing in your records is lost
- [ ] **L11 Give a month, get a month**: Your invite link and who joined
- [~] **L12 Pro plan**: For doctors: Free and Pro side by side, ₹499 a month, pays for itself above ₹10,000 *(PROPLAN: ₹499 a month or ₹4,990 a year, the 7-day trial, what's in it; starting the trial charges nothing and says paying switches on soon)*
- [~] **L13 Booking link and desk QR**: Pro: share your link, print the QR for your clinic *(the desk code from the practice, shared by the doctor; the booking link and printable QR need ApneDoctors' own link address, so they say soon)*

## Her space (the whole app, decided)
- [x] **HS1 Her space home**: her ring of days, period started/ended, how's today, safe circle
- [x] **More for you** on her home: the parts for where she is (HD-13)
- [x] **Log today**: flow, cramps, what she used; the cup's private nudge (HD-01)
- [x] **Her first period**: what's happening, what to use, Childline, tell someone (HD-03)
- [x] **Tell someone**: a draft she changes, sent by her on WhatsApp or as a text (HD-02)
- [x] **Worth a doctor's look**: the signs, 108, a women's doctor near her (HD-03)
- [x] **Where you are now**: her stages for her age; I lost my pregnancy (HD-14)
- [x] **Trying**: her likely fertile days from her own cycles, an ovulation test (HD-04, HD-05)
- [x] **Pregnant, week by week**: from her doctor's due date, PMSMA on the 9th (HD-06, HD-08)
- [x] **After the birth**: you matter too, her week, Tele-MANAS close (HD-09)
- [x] **Gentle days** after a loss, and a message for her (HD-10)
- [x] **Her changes**: four changes a day, her week, her cycles, share with her doctor (HD-07)
- [x] **Yours, only yours**: the lock screen, the promises, delete all my cycle data (HD-12)
- [ ] Ask anonymously and a woman doctor answering (needs verified women doctors), a plain-box period kit
  (pharmacies), lock with face or fingerprint

## ApneDoctors Mind ([spec](specs/mind-and-his-space.md))
- [x] **MN0 The tile on Today**: How are you, really? One tap
- [x] **Check in**: one tap a day, what it's about, a calm reply, Tele-MANAS close when it's heavy (MN-01, MN-03)
- [x] **Your week**: seven days of your own marks (MN-02)
- [x] **MN2 One slow minute**: breathe with the a, nothing logged (MN-04)
- [x] **Your journal**: only on this phone, screened for crisis words on the phone (MN-05)
- [x] **Talk to someone**: Tele-MANAS, Childline for a teen, 112, a psychologist near you (MN-06)
- [x] **MN3 What's coming and our promise** (on the home)
- [ ] A therapist by video, sleep from a watch, calm sessions

## His space and your space ([spec](specs/mind-and-his-space.md))
- [x] **His space home**: his week, today's three taps, head full → ApneDoctors Mind, his parts, yours only yours (HM-01, HM-02, HM-07)
- [x] **Quit tobacco**: what he uses, his quit day, the national quit line, had one? (HM-04, HM-05)
- [x] **Your space**: the same home in haldi, your topics first
- [ ] Ask a verified doctor anonymously (needs doctors answering)

## ApneDoctors OS, the hospital on the phone ([plan](plan/deep/15-apnedoctors-os.md), founder 2026-12-25: no laptop or PC)
- [~] **OS1–OS26**: command centre, everything by role, ask about the hospital, discharge by noon and the forecast,
  reception, OPD moves, doctor's round, nursing (NEWS2, rounds, fluids, SBAR handover), beds, OT day, lab, radiology,
  pharmacy, discharge, billing, claims, ER, referrals, staff, stores, management, settings, enquiries, consent forms, help
  desk, cost estimates, attendance, who looked *(drawn on a sample hospital in memory with the server's rules,
  OSF-01–OSF-09; connected next)*

## The trust and safety console, on the phone ([plan](plan/deep/16-trust-and-safety.md))
- [~] **TS1–TS15, NETMOD, CDSREV**: sign in for the team, overview, approvals pre-checked, hospital onboarding,
  moderation, the network's reports, grievances on their clocks, holds (two people), movement sign-off, payouts (soon),
  incidents, the safety bench (live, the app's own crisis screen), the release gate (two people), red-team findings,
  the transparency report, the doctors' AI review *(drawn; TSF-01–TSF-08; connected next)*

## Drawn 2026-12-25 (sample data in memory, connected next)
- [~] **O1, O1-one** the optician's glasses orders; **B2** to ApneDoctors OS; **PPAY** payouts (soon); **PSET**; **PNOTE**
- [~] **NET4** a case to discuss (NET-07), **NET7** transfer of care, **NET8** shift handover
- [~] **DEV** your devices (pairing soon); **IM1** the imaging node; **BR1** the bridge in the hospital
- [~] **Patient Part 4:** SOS1–SOS8, GANG1–GANG6, MN2, MN3, Discover (T1/DISCOVER, SHORT, LIVE, ANON, ANSWER, DONE, DOC,
  T6, T7, T9), Profile (PF1–PF8, REMEMBER, HOWAI, PS2, PS5–PS8), Plans (PL1–PL11), System (X12–X16, OFF)
- [~] **Patient Part 5, care from abroad:** AB0 (and AB0-away), AB1–AB16 (and AB3-no), sample data
- [x] **Care from abroad, part 1, live (2026-12-27):** AB0, AB1, AB1-new, AB2, AB3, AB4, AB4-send, AB5, AB7, AB7-one, AB8,
  AB11 on `20261227160000_abroad_care`; **OS27** the hospital's international desk (OS27-one, -quote, -plan, -pass);
  **TS16** the case manager's desk (TS16-one). AB6, AB9, AB10, AB12–AB16 stay drawn (video, payments, part 2)

## The team's tools (HQ console)
- [x] **Review partners**: the queue, one application with its documents, approve / ask for changes / not approved
- [ ] Reports, users and roles, orders, partners overview

## The network, the machines and the doctors' AI ([plan](plan/deep/20-network-machines-ai.md), founder 2026-12-23)
- [x] NET1 The network · NET2 Messages (and one conversation) · NET3 Groups · NET5 Refer a patient · NET6 Referrals (Pro;
  everyone verified; live, `pro4_network.dart`, J-87–J-93)
- [ ] NET4 A case to discuss (the private AI endpoint) · NET7 Transfer of care · NET8 Shift handover (ApneDoctors OS)
- [x] REFYES A doctor wants to refer you · REF Your referral (patient; live, `p2_referral.dart`, Care)
- [ ] DEV Your devices (patient)
- [ ] MC1 Your machines · MC2 A reading arrives · MC3 Connect a machine (Pro)
- [ ] CDS1 Ask the evidence (verified doctors only) · AIPLAN The assistant's plan (Pro)
- [ ] LM1 Lab machines · LM2 A result held (Partners) · IM1 Imaging node · BR1 The bridge (ApneDoctors OS)
- [ ] NETMOD The network's reports · CDSREV The doctors' AI review (trust console)

### Pro on the live services (2026-12-23)
- [x] P3 your registration, S1 your specialty, P3c two papers, P3d the selfie and Send, P4/P4b where it stands: live
  (`pro1_getting_in_live.dart`)
- [x] P5 your day from `my_day`: live (`pro2_the_day_live.dart`); PBRIEF and P12 open the brief and pad in Porcelain;
  S2/SCHED open the live practice and hours (older look)
- [x] The pad P12–P25 in Porcelain on the live pad service (`pro5_pad.dart`, `LivePad`; 2026-12-24); P14 and P16a say
  they switch on soon
- [x] The account in Porcelain (`pro6_account.dart`, 2026-12-24): PROSET your profile (council details from the
  application, read only; what patients see from the practice), P10a live, P10b, L13 live, PROPLAN, P11a (says
  payments switch on soon); P11b–P11d and PRONOTE drawn, soon in the real app (Razorpay, push)
- [x] The assistant on the phone (`pro7_assistant.dart`, 2026-12-24): PAI1 (answers from her day and weeks, pauses
  bookings with her yes), PAILOG live (`my_pro_log`), CDS1's rules (answers nothing yet), AIPLAN; PAI2 and PAI3 drawn,
  soon in the real app
- [~] Studio (`pro8_studio.dart`, 2026-12-24): P6–P9c drawn; the answer checks real (ST-01–ST-06); in the real app P6
  says questions switch on soon and P7 is practice; shorts and live wait for video hosting
- [x] PLIST on the live server (`my_patients`, 2026-12-24): a Worse and reviews due first, then everyone, search by name
  or today's token; reports, messages and PPAGE wait
- [ ] The rest of Pro on the live services (#121): INBOX (patients' messages), PPAGE
- [x] MC1 your machines, MC2 one machine (LM1 codes and LM2 held for a doctor's own), MC3 connect a machine: live on
  `20261224120000_machines` (2026-12-24); the box in `bridge/`; `bridge-ingest` deployed
- [ ] IM1, BR1, the lab's LM1 and LM2 (Partners, ApneDoctors OS); DEV (a phone build with Bluetooth)
