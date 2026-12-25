# Every screen, start to end

How each part of the app wears Porcelain. Screen codes match the 412-screen plan and the "Get started" canvas. Content, safety rules and edge cases come from those; this section only says how each screen looks and moves. Five patterns cover almost everything.

## The five patterns

| Pattern | Shape | Used for |
|---|---|---|
| **Home** | top pills → date line → greeting → float stack → "Later today" list card → tiles → "That's everything for today." → bottom bar | Today, Pro Today, Partner Today, Fam home, Care home |
| **Flow step** | back button (white circle, `float-chrome`) top left, step dots top right, greeting-size question, one card or one input, ink capsule docked at the bottom | sign-up, booking, pre-visit questions, any form |
| **Detail** | white page, a title card (hero radius), sections as list cards, one ink action at the bottom | a doctor, a medicine, a report, a visit |
| **Sheet** | white sheet from the bottom, `radius-hero` top corners, grab handle, title, content, actions | Ask, Approve, filters, share, change or cancel |
| **Full moment** | one big centred thing on white (the a, a token number, a check), one line, one action | opening, token confirmed, taken, all done, SOS calling, crisis screen |

## Patient app

### 1. Opening and getting in
- **Launch router:** no screen. First time → opening; opened before signed out → Welcome back; signed in → Today with its entrance.
- **Opening:** full moment, see **Motion**.
- **Welcome (final, board "Welcome, final"; replaces O3):** nothing from inside the app. Top bar: the lockup at left (the a arrived from the intro), and at right plain text, not floating: "Doctor or partner?" (12px `muted`) over "Join here" (15px bold, underlined 3px in lilac). Upper half: the **still life** (white sphere 140 at left, arch 108 × 156 beside it, lilac-and-white capsule floating between, a ring top left, a tiny vermilion sphere, a peach ball at right, on soft contact shadows). Below: the **rolling text** headline "Health that / feels like / home." (46/52, weight 800, −2px) and "Care for you and everyone you love." (17px `muted`). Bottom: the **glass sheet** (262px, top corners 34, grab handle) with ink "Get started", glass "I already have an account" and the Terms line. The intro and timings are in **Motion**.
- **Welcome back (O4):** the a in a floating white circle (blinks, glances), "Welcome back, Priya", ink "Continue with Face ID", white "Use my phone number", link "Not Priya?", the line "Nothing about your health shows until you sign in."
- **G3 to G17 (sign-up to first Today):** flow steps, drawn as G1 to G4 on the canvas (number, code that fills itself and turns mint with "Verified", name with a preview card of how Today will greet you, born month and year on two wheels with the 13+ note). Each question is `greeting` size ("What's your number?"), one input in a white card with `hairline-strong` border that turns ink on focus, the ink capsule docked above the keyboard. Code entry: six round cells. About you, your health, medicines: one question per screen; chips are white capsules that fill with the right pastel when chosen. "Talk instead" is a floating white capsule with a mic. ABHA and connect apps: detail cards with a check drawing itself when linked. G11 parent consent (drawn): the teen enters a parent's number and sees two cards, "They'll see" (grey) and "Stays yours" (mint: questions, consults, her space); the parent opens a page from a text, sees what they'll see and what stays hers, and agrees with a code. G12 under-13: a full moment, calm, no red.
- **Permissions:** a sheet that shows the value first (a small preview card) and then the ink "Allow".

### 2. Home
- **Today (T1, AI1):** the Home pattern exactly as the Porcelain board. Top: the rotating pill at left (weather and air, fam, search, place) and the capsule with bell and profile at right. Under the greeting, a **rolling text** line cycles the day's brief in one line each ("4 things today. Swipe through them." → "Ba took her 9:00 tablets." → "Leave by 10:20 for Dr Mehta." → "Your blood test is in."), each with its pastel brushstroke.
- **T3 updates, T4 search:** sheets. Search results group into list cards by kind.
- **T14 snap, T15 read back:** the camera is full screen with a white capsule shutter; read back is a detail page where unsure fields wear the `warning` pill "Check this".
- **Night (drawn: Today at night):** same layout, night tokens, a moon in the pill and the date line, "Good night, Priya", floating stops, "Can't sleep?" tile leads to one slow minute.
- **W6 Simple home (drawn):** "Good afternoon, Ba" at 42, one huge dose card with a 68px "I took it" (turns mint: "Done. Priya knows." with Undo), two big cards (next visit, call family), and "Read it to me" with a red Help capsule at the bottom. Text never under 17px.

### 3. Ask
- **AI2 sheet (drawn):** a white sheet over the dimmed screen: the a in a small floating circle and "Ask anything, or tell me what to do.", a segmented capsule (Ask, Do, Automations), the input capsule with an ink mic, three suggestion capsules with riso icons, a "waiting for your yes" card with Review, and the SOS strip pinned at the bottom (`sos-soft` ground, `error-deep` text, a red SOS capsule).
- **AI3 answers:** chat bubbles: yours ink on the right, the assistant's white cards on the left with a source line ("From Dr Rao, verified").
- **AI4 and Approve (drawn):** "Here's my plan. Nothing happens until you say yes." A hero card with the steps joined by a thin line, each with a riso icon; two grey cards for what you pay and who sees what; ink "Yes, do it" with Face ID; "Change something".
- **Voice mode:** full moment: the a large in the centre, listening rings in `lilac`, live transcript below.
- **Task in progress, calling the clinic:** a float stack of options with a live status line; the call transcript as a white card list.
- **AI5, AI6 automations:** list card rows with a toggle; "make one" is a flow step with the rule shown in plain words in a white card.

### 4. Find and book
- **F1 find care:** a map with white floating cards over it; a capsule toggle Map / List; filter chips as white capsules.
- **F2 hospital, F5 doctor:** detail pattern; facts as list rows; no stars, ever.
- **F6 to F8:** flow steps; **F8 token** is a full moment: a big token number in `display`, the ticket icon, "Leave by 10:20", live dot.
- **X8 payment failed:** detail with an `error` pill, the reason, the slot hold countdown in a capsule.
- **F12 to F15:** detail pages and sheets.

### 5. Visit day
- **V1 to V6:** a Home-like live screen: the front card is your place in the queue (minutes as a range, live dot), "leave by" in the top pill, the lock-screen Live Activity mirrors it.
- **Pre-visit questions:** flow steps; one question, white capsule answers; a red-flag answer opens the "Show this to the desk now" full moment on `sos-soft`.
- **V10 your turn:** full moment: "Room 3, Dr Mehta", a soft pulse.
- **V12 plan arriving:** lines slide in one by one inside a white sheet card.
- **V13 plan, Explain my plan:** detail; Explain has a play capsule for audio.
- **V15 to V18:** detail pages; the swap ask is a sheet with two equal capsules (Yes / No); one bill is a list card with the total in `title`.
- **V20 all done:** full moment with the a resting. **V21 next morning:** three big capsules Better / Same / Worse.

### 6. Care tab
Home pattern (drawn): today's visit as the front card (live token, "I'm on my way", Directions), then "Your care": messages, your plan, records, find a doctor; messages are a chat with the doctor (white bubbles left, ink right), red flags show the SOS card first.

### 7. Medicines (sun arc)
- **MD1 (drawn: Medicines):** the day as a thin arc (hairline-strong), doses as beads in ink, the a riding the arc at now, the arc's done part in `peach-print`. The front card below is the dose due.
- **MD2 taken:** the pill drops into a small white bowl (katori) drawn in the riso style; the Taken pill.
- **MD5 to MD16:** detail pages; changing doses as steps in a list card; drop and inhaler gap timers as a full moment ring.

### Lock screen and widgets (drawn)
The live token is a Live Activity: the a, "Dr Mehta", live dot, token number big, "4 ahead / Leave by 10:20", a row of beads for the queue; the Dynamic Island shows the a and the token. Notifications are short and plain. Widgets: next dose (mini sun arc), fam (faces, "All okay"), today (three rows). Health details show only if turned on; otherwise "1 thing at 2:00".

### 8. Tests and records
- **M6 to report:** the sample's journey as a vertical line with four beads (collected → at lab → testing → signed off).
- **R1 records:** one list card per month; **R12 over the years:** dots on the lab's range band, no colours that judge.
- **R7 share for 30 minutes:** full moment with a QR in a white card and a countdown capsule.

### 9. Fam
Home pattern (drawn): "your fam" with the bow, the next thing for someone as the front card (Call, Act for), then People; each person is a row with their initial in a pastel circle; acting for someone shows a thin `blush` band at the top of every screen ("Acting for Ba").

### 10. Her space
Its own lock, then (drawn) the rhythm ring: 28 beads, past days filled, today larger and breathing, future days as hairline rings, "Day 12 / of your cycle" in the middle, "This never leaves your phone." under it, "How's today?" chips that fill rose, and the anonymous ask tile. Quiet mode removes baby content everywhere.

### 11. SOS
(Drawn: SOS hold and the crisis screen.) SOS is the one place red leads: a big `sos` hold circle that fills as you hold (3s), calling screen with what to say in white cards, "I'm safe now" ink capsule. The crisis screen: white page, no decoration, Tele-MANAS 14416 and 112 as large capsules.

### 12 to 18. Insurance, ApneDoctors Mind, the body's chat, Discover, Profile, plans, system
- **Insurance claims:** a vertical status line like the sample journey.
- **ApneDoctors Mind:** `mind` touches; one slow minute is a full moment on `mind-night` with a breathing circle.
- **The body's chat (drawn):** a group chat; organs speak in white bubbles with their pastel marks, yours are ink; a grey line on top says it's for fun and a real doctor is one tap away; quick replies above the input. Crisis screen first, always.
- **Discover (drawn):** title and search, filter capsules, one live row, then one big card per screen (riso illustration on `stack-1`, play capsule, title, doctor with the verified check), five a day, then "You're caught up." as a full moment. Shorts play full screen with white capsule controls.
- **Profile (PF1 to PF8):** grouped list cards like iOS Settings; toggles ink when on.
- **Plans:** three white cards; the member card wears the champagne `plus` badge; "Free is right for you" is said when true.
- **System screens (X12 to X16, offline):** full moments; offline is a small capsule at the top ("Offline. Your medicines still work.").

## Pro app (doctors)
Role pair `pro`. P1 the switch is a full moment where the orb ring turns indigo. Getting in (P2 to S3) are flow steps. P5 Today (drawn: Pro Today) is the Home pattern: top pill shows the clinic with a live dot, a small `pro` badge by the date, "Good morning, Dr Mehta", the next patient as the front card with the brief inside, then "Needs you" (drafted replies to check, reports to sign). The bar reads Today, Patients, Assistant, Inbox, Studio; the orb pulses while drafts wait. The consult room, scribe and sign are a three-part layout on tablets, three capsule tabs on phones. The Rx pad is a white sheet card. Studio, money and insights use detail pages and list cards; charts in ink with one indigo line.

## Partners app
Role pair by business type (drawn: pharmacy and lab). Today is the Home pattern: the shop or lab in the top pill with a live dot, the type badge by the date, the next order or the critical value as the front card. A pharmacy order says "the pharmacist decides" before Accept. A critical value shows its chain inside the card (found, doctor told, patient told by the doctor), red only while it waits. Counter tablets scale components 1.15×. The critical-value chain is a vertical status line that turns `sos` only while unacknowledged.

## ApneDoctors OS (hospitals, desktop)
Role pair `hospital`. Left rail of capsule nav items; the command centre is a grid of tiles; boards (OPD queue, beds, OT, ER) are white cards with tabular rows and live dots. No floating motion; entrances and live dots only.

## Trust and safety console (web)
Role pair `trust`. The same desktop shell as ApneDoctors OS. Release gate and safety results use mint / error pills; two-person actions show both approvers as small initial circles.
