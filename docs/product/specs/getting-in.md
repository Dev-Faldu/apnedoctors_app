# Getting in: every way into ApneDoctors (Flutter build spec)

> **Look replaced (2026-11-30):** every page is in the one design system (soft white, floating cards, one icon set). The
> space welcome (GS6) shows each space as a ring of dots in its colour with a lock in the middle, and the a sits beside
> the headline (it no longer hops into a lotus); the parent's yes (GS4) is a bead timeline, not marigolds; the card's
> seal is a medical cross. The flows and edge cases stand.

> **2026-11-29: the setup order is decided in "ApneDoctors: the whole app, decided"** (https://claude.ai/artifact/GwXDjXXm2TzFph2pU9F6YA): after your rules come the space welcome (her, his, your space), the emergency card (G8 health and G9's contact on one screen), notifications and entering the app. Medicines, ABHA and Connect your apps move out of setup. The sections below for those screens are kept as reference until each is rewritten when it is built.

Status: approved direction, to build (founder, 2026-11-24). Revision 2 (2026-11-24): matched to the final screen
list ("ApneDoctors: the final screen list", section 1, G1–G19, and section 11, P1–P5) and the founder's answers.
Patient app, Flutter, `apps/patient/` in `Dev-Faldu/apnedoctors_app`, Supabase project `yljfnbudjdijwjshqaba`.
Design language: Kalighat pop (see `docs/design/kalighat-pop/N00Splash.dc.html` and `N01Welcome.dc.html`).
Edge cases have IDs `GI-xx`; screens have this spec's IDs (GS, SI, WB, HL, PR) and the final list's IDs (G, P).
Name both in tests and commits (`GS3 · G7`, `GI-41`). The older `EC-AUTH` and `EC-AGE` lists were for the Expo app;
this spec replaces them for Flutter, and keeps their lessons.

What changed in revision 2:
- About you (G7) asks gender, and adults may give just their age ("about 52"). Teens and under-13s still give birth
  month and year.
- After the data consent: Health (G8), Medicines and emergency contact (G9), ABHA (G13–G14), Connect your apps (G15),
  all optional with Skip.
- Permissions (G16): only notifications during onboarding; camera and location are asked at first use.
- After "you're in": First-time home (G17), not the regular Today.
- New: Hospital landing (G18), I have a token already (G19), and a launch row for a hospital's QR (GI-19).
- Pro: Pro mode welcome (P1) comes before "Who are you?".
- GI-01: `openedBefore` is set once Welcome is shown (not when the opening starts).
- GI-34: Sign in never reveals whether a number has an account.
- Get started is renumbered GS1–GS12 to fit the new screens.

---

## 1. What happens when the app opens (the launch router)

One pure function decides the first screen: `decideLaunch(LaunchState) -> LaunchRoute`. It is unit-tested against every row below. Nothing else in the app decides where launch goes.

`LaunchState` is built from:
- **Device flags** (shared_preferences): `openedBefore`, `remembered`, `under13LockUntil`, `lastWakeAt`, `pendingPhone`, `otpResendAt`, `proIntent`.
  - `remembered` holds first name, last method (phone or google), masked phone `+91 98•••••210` or masked email `p•••@gmail.com`. Keep it in flutter_secure_storage, because it is personal.
- **Session** (Supabase, kept in secure storage): none, valid, refresh failed, or offline with a stored session.
- **Profile from the server** (`public.my_launch_state()`): onboarding step reached, age band, parent consent status, roles (patient, doctor, pharmacy, lab, hospital), pro application status, account status (active, deletion scheduled, suspended), whether First-time home was seen, last mode (patient or pro).
- **Remote config** (`public.app_requirements()`): minimum supported app version.
- **Launch link**: deep link, notification target or a hospital's QR link, if any.

| # | Situation | First screen |
|---|---|---|
| GI-01 | App never opened on this device | Native splash → full animated splash (G1, N00) → handoff → **Welcome** (G2, N01). Set `openedBefore` only once Welcome is shown. |
| GI-02 | Opened before, signed out, a remembered account exists | Native splash → short brand moment (the "a" opens its eyes and blinks, ≤ 0.8 s, no writing animation) → **Welcome back, {name}** (G5). |
| GI-03 | Opened before, signed out, nothing remembered (the user tapped "Not you?", or was never signed in) | Short brand moment → **Welcome** (N01) with its normal entrance. No full splash. |
| GI-04 | Signed in, profile complete, adult or teen with consent | Native splash → **quick wake** (the "a" wakes: eyes open, one blink, ≤ 1 s) → **Today**. If 3 h or more since `lastWakeAt`, Today opens with a time-of-day greeting ("Good morning, Priya"). At night (22:00–05:00 IST) the wake is dimmer and quieter. If First-time home (G17) has not been seen yet, it opens instead of Today. |
| GI-05 | Signed in, onboarding not finished (app killed mid-way) | Resume at the first missing step (About you, Your data, Health, Medicines, ABHA, Apps, Notifications). Never restart from Sign up. |
| GI-06 | Signed in, teen, waiting for a parent | **Waiting for your parent** screen. |
| GI-07 | Signed in, teen, parent said no or the link expired | **Parent consent didn't go through** screen (ask again, or change parent number). |
| GI-08 | Signed in, pro application pending, rejected or needs changes | **Pro status** screen, with "Use ApneDoctors as a patient" always available. |
| GI-09 | Signed in, approved pro, last used mode was pro | Pro home (placeholder screen for now: "Pro home is coming next"). |
| GI-10 | Stored session but the refresh failed (revoked, expired, account deleted elsewhere) | **Welcome back, {name}** with a calm banner: "You were signed out to keep your account safe. Sign in again." Clear the dead session first. |
| GI-11 | Offline with a stored session | Open **Today** from cache with an offline strip ("You're offline. Showing what we saved."). Never sign out for being offline. With no cache, show an **Offline** screen with Retry. |
| GI-12 | Offline, no session | Welcome / Welcome back as usual. "Send code" and Google show "You're offline. Connect and try again." |
| GI-13 | Account scheduled for deletion (inside the grace period) | **Your account is set to be deleted on {date}**: "Keep my account" or "Continue deletion" (which signs out). |
| GI-14 | Account suspended | **Account on hold**: reason in plain words and how to appeal (grievance officer contact). No crash loop, no retry loop. |
| GI-15 | App version below the minimum | **Update needed** screen that blocks everything, with a store button. Checked before anything else. |
| GI-16 | Under-13 lock active on this device or account | **See you at 13** (G12) until the lock has passed. Childline 1098 shown. |
| GI-17 | Opened from a deep link or notification while signed out | Normal sign-in path. After sign-in, go to the link target (if the user may see it), not Today. |
| GI-18 | Opened from a deep link while signed in as someone else (e.g. a family link meant for another account) | Ask "This link is for another account. Switch?" Never switch silently. |
| GI-19 | Opened from a hospital's QR (signed in or out) | **Hospital landing** (HL1 · G18) for that hospital: its name, Check in, I have a token already. Signed out, Check in goes through sign-up or sign-in and comes back. No splash, no Welcome in between. |

Order of checks: update needed → under-13 lock → session and refresh → account status → hospital QR → onboarding → teen consent → pro → First-time home → Today.
While the router waits on the network, the native splash stays up for at most 1.5 s. After that, show the brand moment and decide from cache.

---

## 2. The doors on Welcome (G2 · N01)

Welcome has three doors, and each is its own path:
1. **Get started** → new patient (section 3).
2. **I already have an account** → returning patient signing in (section 4).
3. **For doctors ›** → pro mode (section 6).

The signed-out returning case (GI-02) skips Welcome and gets its own screen (section 5). A hospital's QR opens
its own landing (section 7).

---

## 3. Get started (new patient)

### GS1 · G3 Sign up
Built 2026-11-26. Reference board: `docs/design/kalighat-pop/G03GetStarted/` (a reference, not a copy: the founder
asked for the best design, not the board's exact pixels).
- **Arriving (the walk through the doorway):** from Welcome's Get started, Welcome's doorway grows towards you and
  dissolves, the living "a" steps out of it and glides on one curve to sit beside the headline, the toran drops in
  across the top and the page rises in (0.9 s). Back plays it in reverse (0.7 s). Reduced motion: a cross-fade.
- Headline: **"let's get you in."** Line: "Your number keeps your care in one place. We'll text you a code."
- The "a" beside the headline: *listening* (leans in, eyes follow the digits), *happy* (a good number, code sent),
  *worried* (starts with 0–5, offline, a failed send), *thinking* (sending).
- **Phone field:** fixed `+91`, then ten slots in the shape of an Indian mobile (five, a breath, five). An empty slot
  is a painted dot; each digit drops into its slot and takes the dot's place; a paste fills slot after slot. A tick pops
  in when the number looks right. Numeric keyboard, autofill `telephoneNumber`, one real (invisible) text field for
  typing, pasting, autofill and screen readers ("Mobile number, plus 91").
- **Help line** (16 px, under the field): "We'll text a 6-digit code to this number." when valid; "Indian mobiles start
  with 6, 7, 8 or 9." as soon as a number starts with 0–5 (GI-21); the server's answers (GI-26, GI-66, GI-67).
- **Send code**: primary vermilion, resting until the number is valid; "Sending code" with three dots while it works;
  then an ink "Code sent · change number" and "Code sent to +91 98765 43210." (GS2 takes over here once built).
- A divider ("or"), then **Continue with Google** (Google's own G, the app's type). Until the keys arrive it says
  GI-37's "Google sign-in isn't working right now. Use your phone number instead."
- Offline (GI-12): an ink pill slides in under the toran ("You're offline. Connect and try again."), both buttons rest,
  nothing on the page moves.
- Keyboard open (GI-63): Send code stays above it. On a short phone the line folds away and the "a" glides up into the
  top bar.
- Footer: "By continuing you agree to our Terms and Privacy Policy" (both links), and "Already have an account?
  **Sign in**".
- Android back goes to Welcome.

### GS2 · G4 Code (OTP)
Built 2026-11-27. Reference board: `docs/design/kalighat-pop/G04Code/` (a reference, not a copy).
- **Arriving from GS1:** after a beat of "Code sent", the page changes around a still toran, back button and "a": the
  phone page steps aside to the left, the code page slides in from the right, and the phone number lifts out of its
  field and flies up into the line below the headline (0.7 s). Back reverses it and the number flies home.
- Headline: **"check your messages."** (sized to sit beside the "a"; with large text the "a" moves to the top bar and
  the headline grows only as far as its longest word fits).
- Line: "We texted a 6-digit code to" and a pill **+91 98765 43210 · Change** (tap to change, GI-31).
- **Code tiles:** six painted tiles (3 + 3) in the language of the number field: an empty tile holds a dot, the next
  one the vermilion caret, digits drop in. One invisible text field types, pastes and autofills (`oneTimeCode`);
  screen readers hear one field, "6-digit code".
- It checks by itself when the 6th digit lands, exactly once (no button). Checking: the tiles ripple in a slow wave,
  the "a" looks up, "Checking…".
- **Verified:** the tiles turn green one after another, the "a" jumps for joy twice, marigold petals go up,
  "Verified. You're signed in." (Supabase `verifyOTP`; the session is saved). About you (GS3) comes next.
- **Wrong (GI-25):** red tiles shake, then the digits drop out (the wrong code stays visible for 0.7 s, reduced motion
  too). "That code didn't match. 2 tries left." Our own cap of 3 per code; then "That's 3 tries. Send a new code to try
  again." with a Send a new code button.
- **Expired (GI-27):** Supabase answers the same for wrong and expired codes, so a rejected code older than the code's
  life (60 s, as set in Supabase) is called expired: "That code has expired. Send a new one." with one tap.
- **Too many tries (GI-26):** the server's real wait, counting down; tiles locked.
- **A new code:** "Send a new code in 0:42", then a pill to send it. Waits grow: 1, 2, then 3 minutes (the server allows
  one a minute).
- **Didn't get it? (GI-28):** after 30 s a card offers Send it again (with the live countdown until allowed), Check the
  number (back to GS1, GI-31) and Use Google instead (GI-37's line until the keys arrive).
- Keyboard open on a short phone (GI-63): the "a" glides into the top bar, the headline folds to one line, and the
  tiles and the line under them stay above the keyboard.
- The sent code is kept for 10 minutes (number, time, sends); reopening the app returns here (GI-29). Back keeps the
  number on GS1 (GI-30).
- Android SMS User Consent API: not wired yet (needs a native plugin, tested on a real phone).
- When the person came from a hospital's QR (GI-19), the trouble line also says "Having trouble? Go to the reception desk."

### GS3 · G7 About you
Built 2026-11-27. Reference board: `docs/design/kalighat-pop/G05AboutYou/` (a reference, not a copy).
- **Arriving from GS2:** once "Verified" has played (the a jumps, petals, 1.6 s), the page changes around a still toran
  and a: the code page steps aside, the step dots and the question slide in, Continue rises, and the a says
  **"namaste!"** in a speech bubble. The code screen is gone from the stack: no way back to it.
- Three steps (dots: done vermilion, current a long ink dash), always in this order, so a child is stopped before being
  asked anything else: name, when you were born, which fits you best. Continue is docked in one place for every step,
  above the keyboard when it is open (GI-63). Back goes to the previous step and keeps every answer (GI-64).
- **"what should we call you?"**: First name (required) and Last name · optional, labels inside the boxes. The bubble
  says the name back as it is typed ("namaste, Priya!", the name in vermilion) and the a hops when it first hears it.
  Letters in any script, with spaces, dots, apostrophes and hyphens between them; a digit or symbol: "Just letters,
  please. Names don't have numbers or symbols." A name typed all in small letters is saved with capitals ("priya" →
  "Priya"); anything typed with capitals is kept exactly. With the keyboard open on a short phone, the a and its bubble
  glide into the top bar and the question folds to one line.
- **"when were you born?"**: month and year wheels (a vermilion band with a painted white dot border; a soft tick per
  row; screen readers get two adjustable controls). Why: "Doctors need your age. We never show it to anyone else."
  Under it: "That makes you 22." (the number rolls). This year: "That's this year. Pick the year you were born." A
  month still to come: "That date hasn't happened yet." Both keep Continue off (GI-40).
  - **"Only know your age?"** → **"about how old are you?"**: a big age between − and + (hold to run, drag the number),
    18–120. "Doctors will see "about 52", so they know it's an estimate. Under 18, we need the birth month and year."
    Below 18 the note turns to: "For anyone under 18 we need the birth month and year, so we can follow the law on
    consent." with **I know my birth month and year** (GI-46). Saved as an age, never a made-up month.
- **Confirm (a sheet):** "born in March 2004?" (or "about 52?"); "You can't change this later, so every doctor sees the
  right age. If it's wrong, our support team can fix it." Over 100 it starts "That makes you 104." and the second yes
  is sent (GI-40). The a hops down onto the sheet and back. **Yes, that's right** / **Change it**.
- **"which fits you best?"**: Woman, Man, Something else, I'd rather not say. "Some care depends on it, like which tests
  a doctor suggests. Only you and your doctors see it. You can change it any time." The chosen one turns ink with a
  painted dot border.
- **Saving:** everything at once through `public.set_basics` (the server checks every rule again and counts the age in
  IST); "Saving" on the button, "This is taking longer than usual." after 10 s (GI-66), "We can't reach ApneDoctors
  right now. Try again in a minute." on failure (GI-67). A refusal goes back to its question with plain words (birth
  date already saved: GI-42; an estimate under 18: GI-46).
- **Saved:** "nice to meet you, Priya!", marigold petals, a card of what was saved (the birth date with a lock), and the
  next step in words: adults "Next: how we look after your health data." (GS5); teens "You're 15, so next a parent
  says yes before you see doctors or order medicines." (GS4). Continue leads there once those screens are built.
- Until it is saved, what was typed and the step are kept on the phone (`BasicsDraft`); closing the app and opening it
  again, signed in, comes back here (GI-05). A code still waiting wins (GI-29); an under-13 lock wins over both (GI-16).

### G12 See you at 13
- After "Yes, that's right" with a birth date under 13, only the birth date is sent (no name, no gender), the server
  keeps nothing and makes the account wait 24 h, this phone waits 7 days, the draft is deleted and the phone signs out.
  Even with no network, this phone stops here. If the server counts 13 or more (the phone's clock is off, GI-54), the
  steps carry on (GI-41).
- **"see you at 13."** "ApneDoctors is for people 13 and up. Until then, a parent can add you to their family here and
  book care for you." A card: "Want to talk to someone? Childline, free, any time. 1098" (tap to call). No button to
  carry on, and never a hint of which year would pass.
- At launch, while this phone's lock lasts, the app opens here (GI-16).

### GS4 · G11 A parent's yes (13–17 only)
Built 2026-11-28; matched 2026-11-29 to the canvas board G11 (`ParentYes`) and the guardian board Y5. The free way (founder,
2026-11-28): the teen sends the request themselves on WhatsApp or as a text; the parent signs in to ApneDoctors with
their own number and answers. Paid SMS only with the founder's yes.
- **Arriving from About you:** a teen's saved card says "You're 15, so next a parent says yes before you see doctors or
  order medicines."; Continue changes the page around the still toran and a (`ParentArrival` carries the clock and the
  teen's first name). A teen sent away by GS5 without a yes comes here too.
- **A thread of three marigolds** (a small toran of the request) under every step: Asked · Sent · Their yes. Done is a
  full marigold, the one being waited on breathes as a bud, the next is an outline; screen readers hear it in words
  (GI-61). The thread sways gently; still with reduced motion.
- **Ask: "one quick yes from a parent."** "You're 15, so a parent or guardian says yes before you chat with doctors,
  post or order medicines." (canvas G11: booking visits with the parent, records and the emergency card already work;
  chat, posts and medicines wait.) The parent's mobile number (the painted dot field from GS1), "Next, you'll send them a message on
  WhatsApp or by text." **Ask my parent** saves the request through `public.request_parent_consent` (a code is not sent
  by us). Refusals in plain words: the teen's own number (GI-43), not an Indian mobile, asked a minute ago ("You can
  ask again in 42 seconds."), unreachable (GI-67). Already 18 → "welcome to 18" (GI-45); already granted → the yes.
- **Send: "now send it to them."** "Here's the message. It opens ready to send, so you just tap send." The message as a
  chat bubble: "Hi! I'm setting up ApneDoctors, a health app. I'm under 18, so India's privacy law needs a parent's
  okay first. Could you open ApneDoctors, sign in with this number (+91 98765 43210) and say yes or no? Thank you!
  – Aarav". **Send on WhatsApp** (wa.me, the parent's chat with the message typed in), **Send as a text message**
  (the phone's own Messages, free) and **I've sent it**. No WhatsApp or no texts on this phone: said, with the other way.
- **Waiting: "waiting for your parent."** (GI-06) "This page checks by itself. Chats with doctors, posts and medicines
  wait for their yes." "Asked +91 98765 43210". An envelope travels the dashed stretch of the thread from Sent to Their
  yes, again and again (canvas G11). A card: "While you wait, you can already: Book visits with them · See your
  records · Use your emergency card" and "They'll see what they approve, and what's done for you. You see it too."
  The page checks every 8 s and when the teen comes back from WhatsApp (`public.my_parent_status`). **Send it again**
  (the message again, free) and **Change the number**.
- **The yes: "your parent said yes!"** The last bud blooms into a marigold, petals, the a celebrates, a haptic.
  "You can chat with doctors and order medicines now. Next: your health, your rules." **Continue** → GS5.
- **Not this time / the request ran out** (GI-07, GI-44): "Your parent said no for now. Talk to them, and ask again
  whenever you're both ready." / "Requests last 7 days. Ask again whenever you're ready." The a is worried, never
  scolding. **Ask again**. **Welcome to 18** (GI-45): "You don't need a parent's yes any more." **Continue** → GS5.
- Until a parent says yes, a teen's health details are not collected: GS5–GS9 follow straight after the yes. Closing
  the app reopens the request where it stands (GI-05).
- **The parent's side ("Aarav asked you to say yes."):** a parent signs in with the number their teen gave (Get
  started → code). Before anything about themselves, the requests waiting for that number (`public.my_parent_requests`:
  only the teen's first name and age) open one after another. A card: "Aarav, 15, is setting up ApneDoctors and asked
  for your yes." "Your yes lets Aarav chat with doctors, post and order medicines." "You can book and pay for Aarav,
  and see their visits and reports. Aarav sees everything you do." "It ends on Aarav's 18th birthday. Then Aarav
  decides who sees what." (canvas Y5, a guardian for a 15-year-old; her space stays hidden from a parent.)
  **Yes, I'm the parent** / **No**, through
  `public.answer_parent_request` (only that number, once, before it runs out). Then "thank you." (petals) or "okay."
  ("We've let Aarav know."), and **Set up ApneDoctors for yourself** → their own About you. Answered already or run
  out: "This request has already been answered, or it ran out."
- Large text (GI-60): the page scrolls, the buttons stay docked, and the headlines flow instead of keeping their set
  line breaks (which would leave a word alone).

### GS5 · G10 Your health, your rules (DPDP consent)
Built 2026-11-28. Reference board: `docs/design/kalighat-pop/G06Consent/` (a reference, not a copy).
- **Arriving from About you:** Continue on the saved card; the page changes around the still toran, and the card of
  what you told us lifts and becomes the card of promises (0.8 s); the a glides up to its seat beside the headline.
  Teens come here only after a parent's yes (GS4).
- **"your health, your rules."** "Three promises, in plain words." A white card with a painted dot border:
  - **What we keep:** "Visits, prescriptions, reports. Never sold or used for ads." (the heart on the file beats)
  - **Who sees it:** "Only the doctors you choose and the family you add." (the eye blinks and glances)
  - **Your control:** "See who looked, download it all, or delete it, any time." (the clock's hand goes round)
- Over the card's corner a dashed circle waits: "sealed when you agree".
- "Optional. Off unless you turn them on." **Help make ApneDoctors better** (your name taken off) and **Approved
  health research** (an ethics board approved, your name taken off). Never pre-switched.
- **I agree** (docked, with Read the full notice and Not now under it): saved first, through
  `public.agree_to_care(notice_version, improve, research)`, one transaction: care, and each optional use as its switch
  stands (a switch off takes back an earlier yes). Then the a hops into the circle and becomes the seal (mohar,
  "YOUR HEALTH · YOUR RULES · APNEDOCTORS"): a thump (haptic), a ring of ink, the dots glint round the card, the a
  pops back happy. The button becomes **Continue** (ink) with "Sealed 28 November 2026. Change it any time in
  Settings, Privacy." After agreeing, a switch saves as it is flipped (and flips back if that fails).
- **Not now:** a sheet: "without this, we can't keep your care in one place." "To book, keep your records or share
  them, ApneDoctors needs your yes. You can agree whenever you're ready." **Go back**. Nothing is recorded.
  ("Just look around" comes with Discover.)
- **The privacy notice** (`Notice.version` = `privacy-v1-2026-11-28`, recorded with every consent): who we are, what we
  collect and why, who sees it, the optional uses, how long we keep it, your rights, something wrong (grievance
  officer, Data Protection Board). Blanks to fill before launch are marked: legal entity name, city and state,
  grievance officer name and email, days to erase. A lawyer reads it before launch.
- Saving shows "Saving", "This is taking longer than usual." after 10 s (GI-66), and the unreachable line on failure
  (GI-67). A teen without a parent's yes is sent to GS4. Short phones: the page scrolls, the button stays docked.
- Closing the app after About you reopens here (GI-05); after agreeing, the next step (Health, GS6) once built.

### GS6 your space, the welcome (built 2026-11-29)
Decided in "ApneDoctors: the whole app, decided": every person gets a private space, shaped by the gender they chose
(a default, never a lock). Her space for girls and women is built first and deepest.
- **On the gender step (GS3):** choosing Woman opens a small lotus on her row, petal by petal. Every choice gets a
  warm line under the list with its symbol: "A space just for you is waiting." (Woman), "A space of your own is
  waiting too." (Man), "You'll choose what your space is about." (Something else), "That's okay. Your space is still
  yours." (I'd rather not say). The line above the choices says gender "shapes a private space made for you".
- **Arriving from your rules:** the page turns around the still toran; the space's symbol opens (her: a lotus, eight
  heart-red petals then eight rose, a haldi heart, a ring of painted white dots; his: a peacock feather unfurls; your:
  a diya is lit) and the a hops from its seat into it (into the lotus's heart; beside the feather or the diya).
- **"this space is yours."** (your space: "a space for you.") A lede with her name: "from your periods to every stage
  of life" (under 18: "from your first period on"). Three promises on the dotted card, each with a living icon: what
  it is about; "Locked with your face. Never in your family view." (under 18: "Hidden from your parent too."); "A woman
  doctor answers anything. Your name never shows." (his: a male doctor; your: a verified doctor).
- **Open my space** (her) → "where are you right now?" Adults: My periods, Trying for a baby, Pregnant, Just had a
  baby, My cycle is changing, Just care, no tracking. Under 18: My periods, My first period hasn't come yet, Just care,
  no tracking (no fertility, pregnancy or menopause content). Continue waits for a choice; Skip for now opens the
  space without one. His space opens straight away. Your space → "what should it be about?": Periods, Pregnancy (not
  under 18), Men's health, Mind, Questions about my body.
- **"your space is ready."** The symbol opens again, petals, the a celebrates in it. "It waits for you on Today. Only
  you can open it." Continue → the emergency card (GS7).
- **Not now** keeps nothing and setup goes straight on.
- **Her space is only for women** (founder, 2026-11-29). Under her promises: "Only women can open it. You confirm it
  once, privately, with Aadhaar." Open my space checks `public.my_gender_check()`: a confirmed woman goes on to where
  you are; anyone not yet confirmed sees **"only for women."** — "Confirm it once with Aadhaar. We read only that
  you're a woman, then delete the file. We never keep your Aadhaar number." Three numbered steps (open myAadhaar and
  choose Offline eKYC; enter the Aadhaar number and UIDAI's code; pick a 4-digit share code and download the file),
  Open myAadhaar, Choose the file, the share code, **Confirm**. The `verify-woman` edge function opens the ZIP with
  her code, checks UIDAI's signature over the whole document, refuses files older than 3 days, checks the birth year
  against About you (a year either way; two for an estimate), and records only F, M or T and a salted identity hash
  (one Aadhaar, one account) through `public.record_gender_check` (service role only). F and T open her space; M sees
  **"this space is for women."** — "Your Aadhaar says otherwise, so her space stays closed. A space of your own is
  waiting." — and Open my space opens his space. Every refusal is said plainly (already used, birth year, share code,
  not a UIDAI file, too old, can't check now). The server refuses `set_my_space('her')` to anyone unconfirmed
  (`her_needs_check`), whatever the app does.
- Saved through `public.set_my_space(kind, stage, topics)`: care consent first (`consent_needed`), age-right stages
  (`stage_not_for_age`), and it moves setup from `space` to `health`. Not now: `public.finish_onboarding_step('space')`.
  The `spaces` table has no grants and no policies; only the person reaches it, through these functions.
- Closing the app reopens the welcome (GI-05); which space opens comes from what About you saved on this phone.

### GS7 your emergency card (built 2026-11-29; replaces the old G8 Health and G9 screens)
The card that speaks for you when you can't: blood group, allergies, what a doctor already told you, who to call. One
screen, after your space; medicines move out of setup to Today. **Designed from scratch** (founder, 2026-11-29: "don't
copy the design from the artifact … world's most beautiful … for aesthetic girls and guys these days, whole app").

- **The concept: a collectible card you build and make your own.** Like a premium card in your wallet: painted paper
  in the colour you pick, a fine grain, a Kalighat white dot border, a soft lotus-petal sweep in its corner, a foil
  shine in the card's own palette that drifts slowly and follows your finger, the emblem of your space (lotus, feather
  or diya) in a white seal, the a pressed into its back. Drag it to tilt it in 3D; tap it to flip it. The a perches on
  its top edge and watches it fill.
- **Every answer lands on the card as you give it.** The card rises and turns into place, empty ("?", "nothing
  added"). Five steps, five small bars filling under it:
  1. **your blood group?** Eight painted drops (A+ … O−, a real minus sign); a tap stamps the group onto the card. Not
     sure: *I don't know yet*. Continue waits for a group or the skip.
  2. **allergic to anything?** Type one, add it: it becomes a die-cut sticker below and a pill on the card (two shown,
     then "+n"). Repeats (any case) are ignored; a cross takes one off; Continue adds what's still typed. *Nothing I
     know of* clears the list.
  3. **anything a doctor should know?** The same, for what a doctor has already told you. The app never suggests one.
  4. **who should they call?** The card turns round: its back has a stripe ("in an emergency, call 112") and the people
     to call. Who they are to you (Mumma, Papa, Didi, Bhai, Partner, Friend, Someone else), their name, their number
     (the painted phone field), *Add to my card*. Two people at most; Indian mobile numbers only. A teen is nudged to
     put a parent first.
  5. **make it yours.** Five colours: vermilion, haldi, indigo, leaf, ink (each keeps its words at WCAG AA). Tap to
     flip, drag to tilt. **Save my card.**
- **Saved:** "it speaks for you now." A bright shine sweeps across the card, petals fall, the a jumps for joy.
  Continue → notifications (GS8).
- **Kept twice:** on the phone at every change (closing the app loses nothing; the card works without internet) and in
  the account through `public.save_emergency_card` (care consent first; it moves setup from `health` to
  `notifications`). `public.my_emergency_card()` reads it back. The `emergency_cards` table has no grants and no
  policies: only its owner reaches it. Sharing it with SOS, a helper or a doctor comes later, always by choice.
- Large text: the card is a picture with its words spoken (one label with everything on it), so it never grows; the
  builder's words do. Reduced motion: it rises, flips and shines without moving.

| ID | Case | Handled |
|---|---|---|
| GI-70 | Saving before the care consent | refused (`consent_needed`), said plainly; the card stays on the phone |
| GI-71 | Saved during setup / changed later | setup moves on once; later saves never move it |
| GI-72 | An empty card | fine: every part is optional |
| GI-73 | Lists | trimmed, spaces squeezed, repeats (any case) dropped, 12 at most, 40 letters each |
| GI-74 | Something that can't be kept | `blood_group_unknown`, `allergy_not_kept`, `condition_not_kept`, `colour_unknown` |
| GI-75 | Who to call | two at most, a known relation, a name, a ten-digit Indian mobile |
| GI-76 | Anyone else | can't read or write it (signed in or not) |
| GI-77 | The account is deleted | the card goes with it |
| GI-78 | Nothing picked | Continue waits; *I don't know yet* moves on with no group |
| GI-79 | A group picked | stamps onto the card; kept on the phone at once |
| GI-80 | Allergies | add, no repeats, take off, Continue adds what's typed |
| GI-81 | Nothing I know of | clears the list |
| GI-82 | Who to call | the card turns round; a bad number can't be added; the form goes once two are on |
| GI-83 | A colour | the card changes and keeps it |
| GI-84 | Saved | the server has it, setup moves to notifications |
| GI-85 | Refused or offline | plain words, the card stays on the phone, setup doesn't move |
| GI-86 | Closed half way | the card comes back as it was |
| GI-87 | Tap the card | it flips, and back |
| GI-88 | A teen | nudged to put a parent first |
| GI-89 | 360×640 and 390×844, text 100% and 200% | nothing overflows |
| GI-90 | Reduced motion | still, nothing ticking |
| GI-91 | Your space → your card; reopened with `health` next | the card opens, for the right person |

### GS7b your card, from your words (built 2026-11-29)
Phase 1's last piece (memory, "The whole app is AI and automation"): the assistant fills the card from what someone
says. Server: the deployed `ask` function's card mode. The crisis screen runs first; the model reads the words; then
**every item is checked against what they wrote** (`readCard`: allergies and conditions must be words they used, the
blood group must be said sign and all, a phone number must be digits they typed); nothing invented reaches a card.
- On the card's first step, under the words: a pill of dark glass with the Ask orb, **Say it in your words**, "I'll
  fill your card. Only what you say goes on it."
- The sheet: **"tell me, like you'd tell a friend."** A roomy field ("I'm B+. Allergic to penicillin. Call Mumma,
  98765 43210."), and "To talk instead, tap the mic on your keyboard." (the phone's own dictation; no microphone
  permission is asked). Up to 600 characters; the count shows only near the end. **Fill my card**.
- **"here's what I heard."** Each thing as a die-cut chip in its colour (blood vermilion, allergies haldi, what a doctor
  told you indigo, who to call leaf), each with a cross to remove it. **Put it on my card**: it lands with a shine, and
  the builder goes on to what's still missing (the blood group, then who to call, otherwise the colour). **Say it
  again** keeps their words.
- Merging: a blood group they said replaces the one picked; allergies and conditions are added once each (any case),
  up to 12; people to call up to two, a number never twice; nothing already on the card is removed.

| ID | Case | What happens |
|---|---|---|
| GI-121 | Words that aren't English (the app is English only for now) | nothing is offered in other languages; whatever is written still passes the same said-check, so nothing invented reaches the card |
| GI-122 | Nothing for a card in the words | "I couldn't find anything for your card in that…", the words kept |
| GI-123 | Crisis words in the words | real help with one-tap calls (14416, 112…), nothing goes on the card |
| GI-124 | The model isn't switched on (no key) | "Filling your card from your words isn't switched on yet. Tap your answers below for now." |
| GI-125 | Offline, slow or failed | "I couldn't read that just now. Try again in a moment.", the words kept |
| GI-126 | A teen | works without a parent's yes (the card works from day one) |
| GI-127 | Something heard is wrong | removed with its cross before anything touches the card; all removed, nothing to put on |
| GI-128 | The card already has things | merged as above; nothing removed; still at most 12 items and 2 people |
| GI-129 | Very long words | stops at 600 characters |
| GI-130 | A number that isn't an Indian mobile, or a person with no name | left out |
| GI-131 | Too many asks in an hour, or the rules not agreed | said plainly, the words kept |
| GI-132 | Fill my card tapped twice | read once |
| GI-133 | 360×640 and 390×844, text 100% and 200% | nothing overflows |
| GI-134 | Reduced motion | the sheet simply appears; still orb |

### GS8 · G13–G14 ABHA (optional)
- **"link your health ID."** Link an existing ABHA (number or address, then a code), or create one with Aadhaar
  inside the app (G14). **Skip for now**.
- Records the consent purpose `abha_link` when the person links.

### GS9 · G15 Connect your apps (optional)
- **"bring your steps and sleep."** Health Connect (Android) or Apple Health (iOS), read only, chosen types.
  **Skip**. Records the consent purpose `connected_apps` when the person connects.

### GS8 notifications (built 2026-11-29; the last step of setup, replaces the old G16 screen)
Designed from scratch under the design bar (memory: "The design bar for the whole app").

- **The concept: her own lock screen, alive.** The hero is a lock screen at night: deep indigo, painted white dots for
  stars (a few twinkling), a haldi crescent, a white dot border, the **real time in India** and today's date. Taps drop
  in one after another the way they would on her phone, newest on top, three shown, on a slow loop. **The private one
  always reads "A note for you."** with a small lock: the privacy promise shown, not told. The a leans on the corner.
- **"a nudge, never a nag."** "Only what matters, when it matters. Your lock screen never says what's private."
- **What can tap you:** four tiles, all on: Visits and doctors ("Your doctor is ready. Room 4."), Medicine times ("Your
  8 pm one. Tap when done." — never a medicine's name), Family ("Ba checked in. All good."), Handled for you ("Refill
  ordered. Handled."). Turning one off takes its taps off the lock screen at once. **Quiet nights** (on): nothing
  between 10 pm and 7 am.
- **Turn on notifications** asks the phone (Android 13+, iOS), saves the choices with what the phone said, and finishes
  setup: a welcome lands on the lock screen ("You're in, Priya. Welcome."), petals fall, the a jumps for joy, **"you're
  in."** with a line for each answer (on; the phone said no, with how to turn them on; not now). **Not now** saves the
  defaults without asking the phone and finishes setup too. **Open ApneDoctors** → Today (next).
- Saved through `public.save_notification_choices` (moves `notifications` → `done`, stamps `onboarded_at`); read with
  `public.my_notification_choices()`. The table has no grants and no policies.
- Camera is asked the first time someone scans, location the first time someone looks for care. Never in setup.
- iOS: `permission_handler` needs `PERMISSION_NOTIFICATIONS=1` in the Podfile's preprocessor definitions when the iOS
  project is first built on a Mac (the Podfile isn't in the repo yet).

| ID | Case | Handled |
|---|---|---|
| GI-100 | Turn on, the phone says yes | choices saved with `os_allowed`, setup `done`, a welcome lands, Open ApneDoctors |
| GI-101 | Not now | the phone is never asked; the kind defaults saved; setup `done` |
| GI-102 | Changed later | never moves setup |
| GI-103 | Anyone else; reopened with notifications next | can't read or write them; the screen opens again for the right person |
| GI-104 | Defaults | every kind on, quiet nights on |
| GI-105 | What a lock screen says | never a medicine's name or a private topic; private taps read "A note for you." |
| GI-106 | The lock screen | the real time and date in India |
| GI-107 | A kind turned off | its taps leave the lock screen at once; the private one stays |
| GI-108 | The phone says no | setup still finishes; she's told how to turn them on |
| GI-109 | Not saved | plain words, setup stays, try again |
| GI-110 | A quick double tap | the phone is asked once |
| GI-111 | 360×640 and 390×844, text 100% and 200% | nothing overflows |
| GI-112 | Reduced motion | the taps are simply there, nothing ticking |

### GS11 You're in
- **"you're in, Priya."** The "a" celebrates, a soft confetti of marigold petals falls, then First-time home.
- "Let's go" button, or it moves on by itself after 1.6 s.
- With reduced motion: no confetti, just a cross-fade.

### GS12 · G17 First-time home
- One clear first action, nothing empty-looking. Placeholder for now ("Today is coming next"), with the real first
  action designed with Today.

### Google path
- Google gives name and email. Prefill the name in GS3, but still ask for gender and birth month and year (or age).
- Phone verification is not asked at sign-up. It is asked later, at the first booking or order.

---

## 4. I already have an account (returning patient) (built 2026-11-29)

Facts this section is built on, checked against the live project on 2026-11-29 (not assumed):
- Asking for a code with account creation off (`shouldCreateUser: false`) for a number with no account answers
  `422 otp_disabled` ("Signups not allowed for otp"); no SMS is sent and no account is made.
- Checking any code for such a number answers `403 otp_expired` ("Token has expired or is invalid"), exactly what a
  wrong code for a real account answers. So the code screen behaves the same either way.
- After signing in, the app can read: `public.my_launch_state()` (first name, setup step, age band, parent consent,
  account status, deletion date, hold reason, under-13 block), its own row of `public.profiles` (gender),
  `public.my_space()` and `public.my_emergency_card()`. No new migration is needed.

### SI1 · G6 Sign in
- From Welcome's **I already have an account** (the same walk through the doorway as Get started) or from
  Get started's "Already have an account? Sign in" (the number typed so far comes along).
- **"good to see you again."** Same painted number field, Send code and Google button as GS1; the a is *happy*.
- Since 2026-12-27 (G6): the code is asked for like Get started's, so it may make an account; nothing says before the
  code whether the number has one (GI-34 holds). After the code, a number with no account sees "No account on this number
  yet" with Set one up; an account nobody sets up is swept after 24 hours.
- Footer: "New here? Get started" (the number comes along, GI-117).

### SI2 · G4 Code (sign-in words)
- The same screen as GS2: six tiles, our cap of 3 tries, resend waits, Didn't get it?.
- Under the number: "Sent to +91 …", the same line for every number (G6-01). No "Create an account" any more: the code
  works for any number, and G6 offers setup after it.

### After the code (both doors): the account decides where you land
Signed in, the app asks the server (one try, 8 s, then a retry button; never a guess):
1. Under-13 block on the account → See you at 13 and sign out (GI-16).
2. On hold → **Account on hold** (GI-14). Deletion scheduled → **Set to be deleted** (GI-13).
3. Setup not finished → its first missing step: About you, a parent's yes, your rules, your space, your card,
   notifications (GI-05, GI-06, GI-07).
4. Setup done → Today. From Get started, Today first says **"you already had an account, so we signed you in."**
   (GI-33); from Sign in, simply Today.
- What this phone remembers is refreshed from the account: name, space, age band, setup step and the emergency card
  (a new phone gets everything back, GI-115). The number is remembered for Welcome back (GI-118).

## 5. Welcome back (signed out, opened before) (built 2026-11-29)

### WB1 · G5 Welcome back
- Shown at launch when this phone remembers an account and nobody is signed in (GI-02). Nothing remembered: Welcome
  with its own entrance (GI-03).
- **"welcome back,\npriya."** The a wakes in the doorway: eyes open slowly, then a smile.
- **Your pass:** a die-cut paper pass with your initial in vermilion, your name and your masked number
  (`+91 98•••••210`), torn along a dotted line. The full number stays in the phone's secure storage.
- **Continue as +91 98•••••210** sends the code at once (account creation off) and opens SI2; one tap sends once
  (GI-24); offline says "You’re offline. Connect and try again." (GI-12).
- **Use another account** → SI1. **Not you? Remove** forgets the account on this phone → Welcome (GI-52).
- Footer: "New here? Get started".
- Signed out by the system (the session expired or was revoked): a calm ink banner, "You were signed out to keep your
  account safe. Sign in again." (GI-10).

### Signing out (You)
- The You sheet (your photo on Today) shows your name and masked number, **Sign out** and **Sign out and forget me**,
  and says honestly what You will hold later.
- Signing out clears the session and everything personal this phone kept: setup answers, the emergency card's copy,
  any code waiting (GI-50, GI-116). The account itself, its card and her space stay safe in the account.
- **Sign out** keeps the number for Welcome back; **Sign out and forget me** forgets it too (GI-50, GI-52).
- Offline: the phone's session is deleted at once; the server is told if it can be reached (GI-51). A session that
  couldn't be revoked can't be used from this phone, because its keys are gone.

### Launch checks (signed in)
- Launch never waits on the network: Today (or the step) opens from what the phone saved (GI-04, GI-11).
- Then, quietly, the account is asked once. If it says on hold, set to be deleted, or a different setup step (finished
  on another phone), the app goes there. A session the server no longer accepts → Welcome back with the banner (GI-10).
- Can't reach it: Today shows "Can’t reach ApneDoctors right now. Showing what’s saved on this phone." (GI-11).

### Edge cases (this section)
| ID | Case | What happens |
|---|---|---|
| GI-02 | Signed out, an account remembered | Welcome back, {name}, with the pass |
| GI-03 | Signed out, nothing remembered | Welcome |
| GI-04 | Signed in, setup done | Today at once, from the phone; no network wait |
| GI-05 | Signed in on a new phone, setup unfinished | its first missing step, from the account |
| GI-10 | The session expired or was revoked | Welcome back with "You were signed out to keep your account safe." |
| GI-11 | Signed in, offline | Today from the phone, with the offline line; never signed out |
| GI-12 | Signed out, offline, Continue | "You’re offline. Connect and try again." |
| GI-13 | Account set to be deleted | the date; Keep my account (`keep_my_account`) or Continue deletion (signs out) |
| GI-14 | Account on hold | the reason in the server's words; how to ask (the grievance officer, a legal blank until filled); Sign out |
| GI-16 | The account has an under-13 block | See you at 13, signed out |
| GI-24 | Continue tapped twice | one code sent |
| GI-33 | Get started with a number that has an account, setup done | signed in, "you already had an account", Today; nothing redone |
| GI-34 | Sign in with any number | the same words whether or not it has an account; Create an account offered |
| GI-50 | Sign out | session and this phone's personal copies cleared; the number kept for Welcome back |
| GI-51 | Sign out offline | cleared on the phone at once; the server told when reachable |
| GI-52 | Not you? / Sign out and forget me | the remembered account is gone; Welcome |
| GI-53 | Signed in on a new phone | the old phone stays signed in (nothing signs other phones out) |
| GI-113 | Sign in with a number that has no account | no account made, no SMS; every code "didn't match"; Create an account there |
| GI-114 | After the code the account can't be reached | "We couldn’t open your account just now." with Try again; never sent to About you by guess |
| GI-115 | A new phone | name, space, age band, setup step and the emergency card come back from the account |
| GI-116 | Sign out on a shared phone | nothing personal stays: card copy, answers, drafts, waiting code |
| GI-117 | Switching between Get started and Sign in | the number typed so far comes along |
| GI-118 | The remembered number | kept in secure storage (Keychain / Keystore); only the masked form is ever shown |
| GI-119 | 360×640 and 390×844, text 100% and 200% | nothing overflows on Sign in, its code, Welcome back, You, on hold, set to be deleted |
| GI-120 | Reduced motion | no wake, no flights; everything simply there |

Not yet (each needs something first): Google (the founder's keys, GI-35–37), push tokens on sign-out (no push yet,
GI-52's push half), Update needed (no store listing yet, GI-15), links (none exist yet, GI-17, GI-18).

---

## 6. For doctors (pro mode)

Pro screens use **ink** as the main colour, with each partner type's colour as an accent:

| Partner type | Accent colour |
|---|---|
| doctors | ink `#0E0E0E` |
| pharmacy | pink `#FFB8E0` |
| labs | orange `#FF9F5A` |
| hospitals | blue `#A9D6FF` |

Same Kalighat pop base, calmer: no mascot jokes.

### PR0 · P1 Pro mode welcome
- The switch into ink: the screen settles into ink and the "a" puts on its stethoscope.
- **"care for patients, your way."** with **Join as a partner** and **Back to ApneDoctors**.
- The verified tick on the "a" appears only once an application is approved (PR5), never before.

### PR1 · P2 Who are you?
- **"join as a partner."**
- Four large choices: **Doctor**, **Pharmacy**, **Lab**, **Hospital or clinic**, each with one line on what they get.

### PR2 Sign in
- Phone or Google (the same components).
- One person, one account. A doctor can also be a patient; pro is a role added to that account.

### PR3 · P3 Your details (per type)
- **Doctor:**
  - full name as registered;
  - medical council (NMC or state);
  - registration number and year;
  - speciality;
  - HPR ID, optional (ABDM).
- **Pharmacy** (Q2):
  - store name;
  - drug licence numbers (Form 20 and 21);
  - GSTIN;
  - pharmacist registration number.
- **Lab:**
  - lab name;
  - licence or registration;
  - NABL number, optional.
- **Hospital or clinic:**
  - name;
  - HFR ID, optional;
  - registration number;
  - contact person.

### PR4 · P3 Documents
- Certificate, government ID and a selfie (camera or file; PDF, JPG or PNG up to 10 MB).
- Each file shows its own progress and retry.
- Files go to the private `pro-docs` bucket, in the person's own folder.

### PR5 · P4 Under review
- Timeline: Submitted → Checking → Approved.
- "We'll tell you as soon as it's done." Never promise a time we can't keep.
- **Needs changes:** the reason in plain words, and "Fix and resubmit" opens only the fields that need fixing.
- **Rejected:** the reason and how to appeal.
- Always offer: "Use ApneDoctors as a patient meanwhile".

---

## 7. From a hospital's QR

### HL1 · G18 Hospital landing
- Opened by scanning a hospital's QR (GI-19): the hospital's name and place, **Check in**, **I have a token already**.
- The same link works as a web page for people without the app (built with the website, not here).
- Check in signed out → GS1/SI1 with the hospital kept, then back to check-in.

### HL2 · G19 I have a token already
- Token from the desk + phone number, then follow the token live (queue position, called, done).

---

## 8. Edge cases (each needs handling and a test)

### Phone number
- **GI-20** Input with spaces, dashes, a leading 0, +91 or 91 → normalised to `+91XXXXXXXXXX`.
- **GI-21** Must be 10 digits starting 6–9. As soon as a number starts with 0–5: "Indian mobiles start with 6, 7, 8 or 9."
  (and "That doesn't look like an Indian mobile number." wherever a whole number is judged at once).
- **GI-22** Pasting a number with a country code or spaces → parsed correctly.
- **GI-23** International and premium-rate numbers are blocked (SMS fraud). India-only for the beta.
- **GI-24** Double-tapping Send code sends only one request.

### OTP
- **GI-25** Wrong code → the boxes shake, haptic: "That code didn't match. {n} tries left."
- **GI-26** Too many wrong codes or too many sends (server limits) → show the actual wait: "Too many tries. Try again in 12 minutes." Never a raw error.
- **GI-27** Code expired → "That code has expired." with a one-tap resend.
- **GI-28** SMS doesn't arrive → after 30 s show "Didn't get it?" with three options: resend, check the number, use Google.
- **GI-29** App killed or backgrounded on the code screen → reopening returns to the code screen with the number and the resend timer kept (`pendingPhone`, `otpResendAt`, 10-minute life).
- **GI-30** Back from the code screen → the phone screen with the number still filled.
- **GI-31** Change number → back to the phone screen, the old code is ignored.
- **GI-32** An old SMS autofilled after the number changed → ignored.

### Account exists or not
- **GI-33** Get started with a number that already has an account → after the code, sign in with "Welcome back! You already had an account, so we signed you in." No duplicate, no onboarding redo.
- **GI-34** I already have an account with any number → the code screen says "We've sent a code if this number has an account." with **Create an account** beside it (Get started with the number prefilled). The app never says whether a number is registered, and never reveals a role (doctor, pharmacy). Supabase rate-limits the sends.
- **GI-35** Google email already used by a phone account → link to the same user (Supabase identity linking), never a duplicate. *Waits (2026-12-28): the founder's Google client IDs; GI-36 (closed) and GI-37 are built.*
- **GI-36** Google sign-in cancelled → stay on the screen, no error.
- **GI-37** Google fails (no Play Services, network, misconfigured SHA-1) → "Google sign-in isn't working right now. Use your phone number instead."
- **GI-38** Account deleted earlier, signing up again → a fresh account; nothing old comes back.

### Age and teens
- **GI-40** Future, current or absurd birth year → friendly rejection. Age over 100 needs a confirm.
- **GI-41** Under 13 → See you at 13 with Childline 1098. Nothing is saved. The account is blocked for 24 h and the device for 7 days. Never hint which year would pass.
- **GI-42** Birth date is locked after saving. Changes go through support only.
- **GI-43** Parent number is the same as the teen's → "This needs to be your parent's own number."
- **GI-44** Parent link expired (7 days) or declined → GI-07 screen.
- **GI-45** Teen turns 18 while waiting → consent is no longer needed (a daily server job), with a "welcome to 18" moment.
- **GI-46** "Only know your age?" with an age under 18 → back to month and year; an estimate never decides a teen's or child's path.

### Sessions and devices
- **GI-50** Sign out → clears the session, cache and push token binding. Remembers the account for Welcome back unless the user chooses "Sign out and forget me".
- **GI-51** Sign out while offline → clear locally now, revoke on the server when back online.
- **GI-52** Two people share one phone → "Not you?" fully clears the remembered account. The push token re-registers on every sign-in, so A's notifications never reach B.
- **GI-53** Signed in on a new phone → the old phone stays signed in (no surprise sign-outs), unless the user signs out of all devices from Settings.
- **GI-54** The device clock is wrong → codes and sessions rely on server time, never device time.

### The phone itself
- **GI-60** Text size up to 200% → no clipping. Headlines wrap, buttons grow taller, screens scroll.
- **GI-61** Screen reader → every control labelled. The "a" is decorative except where it means something. The code boxes read as one field.
- **GI-62** Reduced motion → no splash writing animation and no confetti; cross-fades only.
- **GI-63** Small screen (360×640) and keyboard open → the primary button stays visible above the keyboard. Nothing hides under it.
- **GI-64** Android back on Welcome → leaves the app. On every other screen → the previous step, keeping what was typed.
- **GI-65** Portrait only, on both phones. Day, Night or Auto (PF5), following the phone by default (Porcelain, 2026-12-25); the earlier "light theme only" is replaced.
- **GI-66** Poor network → every call has a timeout and a retry. Spinners never run forever. After 10 s: "This is taking longer than usual." with Retry.
- **GI-67** Server or Supabase down → "We can't reach ApneDoctors right now. Try again in a minute."

### Hospital QR
- **GI-70** A QR for a hospital we don't know, or one no longer on ApneDoctors → "We couldn't find this hospital. Ask at the desk." No crash.
- **GI-71** Token not found or for another day → "We couldn't find that token. Check it with the desk."

---

## 9. Backend work (Supabase project `yljfnbudjdijwjshqaba`)

- Clean new migrations in `supabase/migrations/` (append-only), with none of the old game columns (xp, streaks, buddy,
  handle, goals). The old project's `profiles`, `pro_applications` and age rules are the reference for the rules,
  not for the schema.
- Tables and functions (each with RLS, explicit grants and tests in `supabase/tests/test_database.py`):
  - `profiles`: names, gender, birth year and month (or an estimated year), age band, parent consent status,
    onboarding step, account status, last mode, First-time home seen;
  - `consents`: user, purpose, notice version, granted at, withdrawn at;
  - `parent_consent_requests`: teen, parent phone, status, expiry (7 days), resend wait;
  - the under-13 account block (24 h);
  - `pro_applications`, `pro_documents`, `user_roles`, the private `pro-docs` bucket (10 MB, PDF/JPG/PNG, own folder);
  - `app_requirements()` (minimum app version) and `my_launch_state()` (everything the router needs, one call).
- Clients never write age, consent status, roles or pro status directly. They call `security definer` RPCs that check
  the rules; internal functions are revoked from `public, anon, authenticated`.
- Auth providers:
  - **Phone (SMS).** On, with Supabase **test phone numbers** (fixed codes, no SMS sent, free) for development. The
    numbers are in `memory.md`; the codes are never committed.
    - Real SMS in India costs money and needs DLT registration (sender ID and template, TRAI rules). **Ask the founder before setting up any paid SMS provider.**
  - **Google.** Native `google_sign_in`, then `signInWithIdToken`. Needs the iOS client ID, the web client ID, the Android SHA-1 and SHA-256 of the debug and release keys, and a Supabase provider config. The founder sends the keys; never commit secrets.
- Don't deploy migrations or change auth config without asking.

---

## 10. Build notes (Flutter)

- go_router with one redirect that calls `decideLaunch`. Riverpod for state. supabase_flutter for auth. flutter_secure_storage for the session and the remembered account; shared_preferences for harmless flags.
- `smart_auth` or `sms_autofill` for the Android SMS User Consent API.
- Shared widgets:
  - `PhoneField`, `OtpBoxes`, `GoogleButton`, `PrimaryButton`;
  - `LivingA` (the logo character with moods: listening, happy, waking, asleep, celebrating, worried; built with CustomPainter);
  - `KpScaffold` (paper, margins, keyboard-safe bottom area).
- Every screen gets:
  - a widget test for its states (empty, invalid, loading, error, success);
  - golden tests at 360×640 and 390×844, with text at 100% and 200%.
- `decideLaunch` gets a table-driven unit test covering GI-01 to GI-19.
- One integration test per path (Get started, Sign in, Welcome back, pro sign-up), using Supabase test phone numbers.
- Copy: short, friendly, lowercase headlines as on Welcome, sentence case elsewhere. Errors always say what to do next. No emoji; draw icons.
