# Deep layer 1: the launch router, opening and sign-up, coming back and links

The founder's plan ([`../every-screen.md`](../every-screen.md)) gives the top layer. This file is the layer under it, for
the first 31 screens of the patient app. For every screen it covers:

- **Now:** what the code does today (built, different, partly built, missing).
- **You see:** every state, not only the happy one.
- **Intelligence:** what is decided for the person, by what, and what it never does.
- **Technology:** what runs where.
- **Data:** what is kept, where, for how long, and who sees it.
- **Edge cases:** IDs, named in tests and commits. Older GI IDs are kept where they already cover a case.
- **Done when:** the checks that prove the screen works.
- **Needs:** anything only the founder can provide. Until it arrives the screen is built fully and says what it is
  waiting for. Nothing is faked.

The three rules hold everywhere: the crisis screen runs first, the AI never diagnoses or suggests a medicine or diet
numbers, and paying, sharing and messaging need a yes.

---

## How the intelligence works in this part

Four of the engine's six abilities appear here.

| Ability | Where in this part | How |
|---|---|---|
| **Listen** | Talk instead | Speech becomes text **on the phone** (Android `SpeechRecognizer`, iOS `SFSpeechRecognizer`, Indian English, on-device mode where the phone has it). The audio never leaves the phone. |
| **Read** | Snap your strips (G9), your health put together | First the strip's own QR code: India's Schedule H2 puts one on the top 300 medicine brands, holding brand, name, batch, maker and dates exactly. Then on-device text recognition (ML Kit). Only the recognised text, never the photo, goes to the model, which puts it into fields with a confidence for each. Unsure fields are highlighted. Nothing is saved until the person confirms. |
| **Write** | Your name's short form; "what does this mean?" on your rules | Short names use plain rules, not a model. Rule explanations are written once by us and checked by a lawyer; a follow-up question is answered only from the notice's own text. |
| **Watch** | Fraud flags, under-13 device flags, guessing limits | Rules on the server with fixed thresholds and logs. A flag adds a check; it never silently blocks a real person. |

**The model.** Every model call goes through one server function behind the safety layer: crisis screen first, then the
model, then every output checked against the person's own words (an item must come from what they said or what was
printed) and against diagnosis, condition, medicine-advice and diet words. The endpoint is set by configuration. **Needs:
a private paid endpoint that does not train on or keep what we send** (for example Anthropic's API). Until then, every
screen that needs the model says "Reading and listening switch on soon" and offers the manual way.

---

## OP0. Launch router (no screen)

**Now:** `decideLaunch()` is a tested pure router (GI-01–GI-19): update needed, under-13 lock, session, account status, a
hospital QR, onboarding. Launch uses parts of it; the account check after sign-in (`landAfterSignIn`) is wired; forced
update, maintenance, links and notification opens are not yet wired to real inputs.

**What it does:** on every start, in this order, without waiting on the network for anything it already knows:
1. **Forced update:** the server's minimum version for this platform (cached from the last launch). Below it → Update
   required (X13). Android uses Play's in-app update flow (immediate mode); iOS opens the App Store page.
2. **Maintenance:** a server flag with a message and an end time → Down for maintenance (X14). SOS, the medical ID and
   breathing still work from the phone.
3. **Under-13 lock:** the phone's own lock and the device flag (see G12).
4. **Session:** none → the signed-out doors (first time or opened before). Ended by the system → Welcome back with its
   calm banner (GI-10).
5. **Account:** on hold → X16; set to be deleted → Keep my account; setup unfinished → the next setup step.
6. **How it was opened:** a hospital poster link → G18; an invite → the invite on their phone; a notification → the
   thing it was about (after the lock, if App lock is on); a link meant for another account → asks to switch, never
   switches silently (GI-18).
7. Otherwise → Today, from the brief already on the phone.

**Technology:** Android App Links and iOS Universal Links on our own domain (`assetlinks.json`,
`apple-app-site-association`); for a link opened before the app is installed, Android's Play Install Referrer carries it
through the install. iOS has no first-party way to do that, so the hospital landing also takes the hospital code (V4).
Remote config is a small server table read at launch and cached.

**Edge cases:** OP0-01 offline at launch: decide from what's cached; never a blank screen. OP0-02 the minimum version
can't be read: carry on, check again in the background. OP0-03 a notification for a signed-out account opens Welcome
back with "Sign in to see it", never its contents. OP0-04 a link for a teen's private area opened on a parent's phone:
nothing about it is shown. OP0-05 maintenance ends while the screen is open: it moves on by itself.

**Said honestly (2026-12-28):** OP0-05 is built (X14 asks again at its time, or every 3 minutes, J-187b). OP0-03 waits for push (Firebase):
no notification reaches the phone yet. OP0-04 waits for a link domain: no link opens the app yet. OP0-01 and OP0-02 are
built (GI-04, SYSF-02).

**Done when:** a table test covers every row (the existing GI table plus OP0-01–05); each real input (version, flag,
link, notification) is wired and tested on Android and iOS builds.

**Needs:** a domain for links, and store listings (forced update reads the store).

---

## OP1. Splash

**Now:** built and matched to the board frame by frame. The full opening plays on the first open; after that, Welcome's
own entrance; reduced motion gives the settled frame.

**Change:** from the second launch the opening is **1 second**: the tile, the a, the name. **While it plays, Today's
brief loads**: the last brief is read from the phone's encrypted store at once, and a fresh one is fetched in the
background and swapped in without a jump.

**Edge cases:** OP1-01 a tap skips it. OP1-02 the brief isn't on the phone yet (first sign-in on a new phone): Today
shows its skeleton for at most a second, never a spinner. OP1-03 reduced motion: no opening, the brief straight away.

**Done when:** a cold start to a usable Today takes under 1.5 s on a mid-range Android phone (measured on a real phone
in the build pipeline), and a test shows the second-launch opening ends at 1.0 s.

---

## OP2. Welcome

**Now:** built (three doors: Get started, I already have an account, For doctors; the live count of doctors online).

**Change:** a poster or invite link opens the right door: a hospital poster → that hospital's landing (G18); a fam
invite → "Priya invited you" with Join; a doctor's booking link → that doctor. The count of doctors online stays real,
and stays hidden when it is zero.

**Edge cases:** OP2-01 a link to a hospital that has left ApneDoctors: "This hospital isn't on ApneDoctors any more"
with Find care. OP2-02 an expired invite: who sent it and "ask them for a new code".

**Said honestly (2026-12-28):** OP2-02 is built for a fam code typed on INVITE ("Priya’s code ran out. Ask Priya for a new one.", the first
name from the server, J-56). OP2-01 and the invite link itself wait for a link domain.

---

## G3. Sign up

**Now:** built. Ten painted slots; pasting, +91, 0 and 0091 handled; anything not 10 digits starting 6–9 is refused;
another country's code is refused; the code is sent through Supabase. Google: a button that says to use the phone
number until keys arrive.

**You see:** the number as it's typed, with a live line under it that names the exact problem:
- 9 digits: "That's 9 digits. A mobile number has 10."
- a landline (an STD code, such as 079 26…): "That looks like a landline. We need a mobile for your code."
- starting with 0–5: "Indian mobile numbers start with 6, 7, 8 or 9."
- another country: "We can only send codes to Indian numbers for now."
- on Android, before typing: **Use +91 98••• from this phone**, one tap.

**Intelligence:**
- **The phone's own number in one tap:** Google's Phone Number Hint API. It shows the SIM's numbers and needs no phone
  permission; the app only sees the one tapped.
- **Fraud (Watch):** each install has a device key (an app key in the Keystore or Keychain, plus a Play Integrity or
  App Attest token). The server counts new accounts per device and per number range. More than 3 new accounts from one
  device in 24 hours, or a device that fails the integrity check, gets an extra check (Cloudflare Turnstile, invisible
  in most cases) before a code is sent. Every flag is logged for the trust console; nobody is blocked by a guess.

**Technology:** Supabase Auth phone sign-in with the **Send SMS hook**: our own function decides the channel (SMS, then
WhatsApp, then a voice call) and the provider. Google: `google_sign_in`, then Supabase `signInWithIdToken`. A Google
account still confirms a mobile number before its first booking, because desks and tokens need one.

**Edge cases:** G3-01 a 9-digit number. G3-02 a landline. G3-03 a number pasted with spaces, dashes or +91 (GI-20).
G3-04 the SIM number picked belongs to someone else (a shared phone): it's only a suggestion, and the code still goes to
it. G3-05 offline: "You're offline. We'll send the code when you're back", and the button waits. G3-06 the device check
fails three times: "We couldn't check this phone. Try again on Wi-Fi or mobile data", plus help from a person. G3-07 an
already-registered number on Get started: signed in to that account after the code (GI-33), never a second account.

**Said honestly (2026-12-28):** G3-06 waits for the device check itself (Play Integrity, App Attest; the founder's Play Console and Apple
account). G3-07 is built (GI-33).

**Done when:** a table test covers every number shape; the hint and integrity flows run on a real Android build; the
fraud threshold has a database test.

**Needs:** an SMS provider registered on DLT (India's rule for business SMS); Google keys.

---

## G4. Enter code

**Now:** built. Six tiles; checks on the sixth digit; 3 wrong tries per code; resend waits 1, 2 then 3 minutes;
"Didn't get it?" after 30 s; iOS fills the code from the message. Wrong and expired look the same to Supabase, so the app
calls a rejected code older than 60 s expired.

**Change and depth:**
- **Fills itself on Android:** the SMS Retriever API reads our message without any permission. The message must end with
  the app's hash, which the Send SMS hook adds. If the hash is missing, the SMS User Consent API asks once instead.
- **No SMS in 30 s:** "Send it on WhatsApp" (an approved WhatsApp authentication template) and "Call me with the code"
  (a voice call reading it twice, slowly, in English).
- **Guessing is blocked:** 3 wrong per code, 10 per number per hour, 20 per device per day. A new device that hits the
  limit gets the extra check from G3.
- **The code lives 5 minutes, not 60 seconds.** This is an auth setting, and it waits for the founder's yes.

**Edge cases:** G4-01 two codes sent and the older one typed: "That's an older code. Use the newest." G4-02 the app is
closed and reopened within 10 minutes: back on this screen (GI-29, built). G4-03 a code that arrives after "Change
number": ignored. G4-04 a WhatsApp code typed into the SMS flow: the same code works on any channel. G4-05 the number is
on hold: "This number can't sign in right now" and the appeal route.

**Needs:** the SMS provider (DLT), a WhatsApp Business account with an approved template, a voice OTP provider; the
founder's yes for 5 minutes.

---

## TI. Talk instead (NEW)

**Now:** not built. The nearest thing is "Say it in your words" on the card (GS7b), which takes typed or dictated words
and puts them on the card.

**You see:** a full-screen listening page with the a listening, your words appearing as you speak, and the next screens'
fields filling in live beside them: first name, birth month and year, allergies, medicines, who to call. Each filled
field shows the words it came from ("you said: 'born March 2001'"). Then **one confirm screen per field**, in the normal
order. Nothing is saved until each one is confirmed.

**Intelligence:**
- Speech to text on the phone (Listen).
- The model fills fields only from what was said, with a confidence each (Write, strict mode). It never infers: "I'm
  24" gives an age, not a birth month, so the birth step still asks for the month. A medicine is written as said; its
  dose is never filled in.
- The crisis screen runs on the words first. A crisis gets Tele-MANAS and 112 at once, before sign-up goes on.
- The server's said-check drops any item not present in the person's own words (built for the card, AI-16).

**Edge cases:** TI-01 the microphone is refused: "Type instead" with the same fields. TI-02 noise or no words in 10 s:
"I didn't catch that. Try again or type". TI-03 an under-13 birth month said aloud: the under-13 path, nothing kept.
TI-04 another person speaking ("my mother's name is…"): the field is filled only when the sentence is about the person
signing up; otherwise it goes to "who to call", unconfirmed. TI-05 a crisis phrase among the answers.

**Done when:** a test feeds transcripts (Indian English, with Hinglish phrases) and checks every field and every refusal;
a test proves no audio file is ever written or sent.

**Needs:** the private AI endpoint.

---

## G7. Your name

**Now:** built. The a says namaste, then your name as you type; all-lowercase names are capitalised; anything typed with
capitals is kept.

**Change and depth: the short name.** A rule, shown for the person to confirm ("We'll call you Priya. Change it?"):
- Titles are dropped (Dr, Mr, Mrs, Ms, Shri, Smt, Kumari, Sardar).
- "K. Priya", "K Priya" and "Priya K" give Priya, because a single letter is an initial.
- "Priya Sharma" gives Priya; "Mary Ann Joseph" asks "Mary or Mary Ann?".
- "Rameshbhai" and "Priyaben" are kept as typed, because the suffix is how people want to be called.
- A one-word name is used as it is.

**Edge cases:** G7-01 a name in Devanagari or Gujarati script: kept exactly, greeted exactly. G7-02 emoji or digits:
"Use letters for your name". G7-03 longer than 40 characters. G7-04 a name that is a crisis phrase or abuse: screened,
never shown back. G7-05 (built 2026-12-14) a stand-in name ("Test User", "Dummy", "asdf", "My Name"), one letter held
down ("Aaaa") or an abuse word: "Use your real name. It goes on your doctor's papers." Only sure cases; the government
record settles the rest (deep layer 17, Prove it's you).

---

## BM. Birth month and year

**Now:** built (the month and year wheel, or the age for adults, the confirm sheet, locked once saved, ages worked out in
India's time).

**Change:** **the device flag.** A device that tried an under-13 sign-up in the last 7 days is flagged on the server,
not only on the phone, so reinstalling doesn't clear it. iOS uses DeviceCheck (two bits per device kept by Apple, which
survive reinstalling). Android uses Play Integrity's device recall (bits that survive reinstalls and resets; in beta,
so we also keep the app key). A flagged device shows the "see you at 13" page again, not the birth wheel.

**Edge cases:** BM-01 the 13th birthday is this month: 13 from the 1st of the month (we never ask for the day). BM-02 a
year that makes them over 100: "Is that right?" once. BM-03 the confirm sheet dismissed: nothing saved.

---

## GN. Gender

**Now:** built: Woman and Man; a quiet "Other options" opens Transgender and "I'd rather not say" (founder,
2026-12-14). Each choice gets a warm line. Her space opens only after an Aadhaar check (founder, 2026-11-29).

**Founder, 2026-12-14, women and men first:** "majorly i only love female and male so do research on them before making
anything". Woman and Man are the two main paths; every screen is researched for Indian Gen Z women and men before it is
made. Transgender is saved as `another` (Aadhaar's T), so the server needs no change; "I'd rather not say" stays.
Transgender and "I'd rather not say" open your space (pick topics), as before. No LGBTQ+ sections or themes; the app
never asks about sexuality. Nobody is turned away: the Transgender Persons Act 2019 forbids worse treatment in
healthcare, the Mental Healthcare Act 2017 forbids discrimination by sexual orientation in mental care, and the stores
remove hateful apps. A lawyer confirms before launch.

**Plan:** gender only decides whether her space is **offered** later. It's never forced, and **anyone can turn her space
on**, with its own lock (H2).

**Founder, 2026-12-14:** gender is to be verified from a government source (deep layer 17), so her space stays behind
the check; to confirm in one line.

**Waits for the founder:** this replaces the Aadhaar-only rule. Once confirmed, her space's women-only parts that meet
other women (circles, women's live sessions) keep a check of their own; her own private space does not.

---

## G12. Under 13

**Now:** built (a kind "see you at 13", Childline 1098, nothing kept, the account waits 24 hours, this phone 7 days).

**Change:** the 7 days are also kept on the server through the device flag (BM), so a reinstall doesn't clear them.

---

## G11. A parent says yes: the teen's side

**Now:** built. The teen types a parent's number, then sends a ready message on WhatsApp or as a text. The parent signs
in with that number in the app and answers before anything about themselves. A thread of marigolds shows each step.

**Change and depth:** the message carries **a link**. The parent doesn't need the app: the link opens a small web page
on our domain (and the app, if installed).

---

## PP. The parent's phone

**Now:** the parent answers inside the app after signing in with their number. They see only the teen's first name and
age.

**You see (on the link):** who is asking (first name and age only), what a yes allows (chat with doctors, medicines,
posts) and what it never shows (her space, anonymous questions, consults); **verify with a code** sent to this number;
**I am their**: mother, father or legal guardian; Yes, or Not this time.

**Intelligence and law:** consent is **verifiable** in the DPDP sense. The verified number, the relationship stated, the
time, the notice version and how the parent was checked as an adult are all logged and can be exported. The DPDP Rules
allow checking the parent's age from reliable details or a DigiLocker age token. **A lawyer must confirm the method
before launch.**

**Edge cases:** PP-01 the link opened by someone other than that number: the code fails. PP-02 the parent says no:
"Not this time" reaches the teen kindly, with Ask again in 24 hours. PP-03 7 days without an answer: the request
expires (built: ran out). PP-04 the same parent for two teens: one answer each. PP-05 the teen turns 18: the yes is no
longer needed and the parent is told nothing (built: welcome to 18).

**Needs:** the domain; a lawyer's confirmation of the method.

---

## G10. Your rules

**Now:** built. Each promise is one card, the versioned notice, optional uses as switches, the seal.

**Change:** **What does this mean?** under each line opens an answer in place: written by us and checked by a lawyer,
not generated. **Ask about this** (later, with the model) answers a question only from the notice's own text and says
"The notice doesn't say" when it doesn't. The version and time are stored (built).

**Drawn (2026-12-14, `p1_your_rules.dart`):** the four rules in the person's own voice on one card, signed by
ApneDoctors already; their yes writes their name on the other line and ticks each rule.

**Edge cases:** G10-01 every "What does this mean?" answer comes from a named part of the notice. G10-02 the yes signs
once: a second tap while signing does nothing; with reduced motion it is signed at once. G10-03 a question the notice
doesn't answer gets "The notice doesn't say", never a guess.

---

## G8. Your health

**Now:** part of your card (GS7): blood group, allergies and what a doctor told you as free text, made into stickers.

**Change and depth:**
- **Allergies autocomplete from a standard list.** The allergen and drug-class terms come from SNOMED CT, which India
  makes available through its national release centre (NRCeS). The list is reviewed by a doctor before use.
- **Spelling is caught** ("penicilin" → "Did you mean penicillin?"), by matching on letter trigrams plus Indian
  spellings. It's always a question; what was typed is kept if they say no.
- **Conditions only in their words**, never from a list (built).
- This builds the **medical ID** (PF7) and the card on the lock screen.

**Edge cases:** G8-01 "no known allergies" is saved as said, never as "none". G8-02 an allergy not on the list is kept as
typed. G8-03 a teen: the same, and visible to the parent only if the teen shares the card.

**Drawn (2026-12-14, `p1_your_health.dart`):** the medical ID builds as you answer: the blood group stamps on big
beside its drop, each allergy pops on as a peach chip (tap it on the card to take it off), and what a doctor told you
appears in quotes, "IN MY WORDS". Allergies autocomplete from a sample list of 17 (medicine, food, around you) until
NRCeS and a doctor's review replace it; a slip of the keys two letters off asks "Did you mean penicillin?" with Yes and
Keep "penicilin"; nothing on the list fits: Add "…" keeps it exactly. "No known allergies" clears the others and is
kept as said. Tests: `test/screens/p1_your_health_test.dart` (G8-01, G8-02, the question, autocomplete, the card).

**Needs:** the NRCeS SNOMED CT release (free for use in India, registration needed); a doctor to review the allergen
list.

---

## G9. Medicines and who to call

**Now:** not in setup. Medicines arrive from the doctor's signed prescription or are added in the doctor's own words
(built). Who to call is on the card (built).

**You see:** **Snap all your strips**: a camera that takes one strip after another. Then the read-back, one card per
strip with name, strength, batch and expiry, and anything unsure highlighted in haldi with "Check this". Then **how
you take it, as your doctor told you**, in their words, or "Not sure: ask your doctor" (nothing placed on the arc
until it's known). Then **who to call** from your contacts.

**Intelligence:**
- **Read:** the Schedule H2 QR code first (exact data where the brand has one), then text recognition on the phone,
  then the model for structure.
- **An expired strip** says so plainly ("This strip expired in March 2026"), without advice.
- **A prescription-only medicine with no prescription on file** is kept in your list, and "Ask your doctor to add it to
  your plan" is shown before it goes on the arc.
- **Never a dose from us.**

**Technology:** the camera with live text detection; on Android and iOS the system contact picker, which needs no
contacts permission and gives us only the one contact picked.

**Edge cases:** G9-01 a cut strip with half the name: highlighted, typed by hand. G9-02 a bottle or tube: the same
flow, with the label. G9-03 the same medicine twice: merged, with "2 strips". G9-04 a contact without a mobile number:
"Pick a mobile number". G9-05 the person picks themselves as the contact: "Pick someone else".

**Said honestly (2026-12-28):** G9-02 waits for the camera's reading (the private AI endpoint); strips are typed as printed until then. G8-03:
a parent's yes opens nothing of a teen's card (a database test); the teen shares it from their own phone.

**Drawn (2026-12-14, `p1_your_medicines.dart`):** the camera collects your strips: each strip (drawn as it is, its pills
in their blisters, batch and expiry on the edge) slides in, the words it reads light up as a band of light passes,
it locks mint ("Got it: Amoxicillin 500 mg") and drops into a tray that counts them ("3 strips"); "Hold it flat. It
snaps by itself." Read back: one card per strip with the strip as a small sticker, batch and expiry as read (tap for
where from; unsure in `warning`, "Check this"), "2 strips" when merged, "This strip expired in March 2026." plainly, a
prescription-only one "on your list, not your day" until the doctor adds it, and how you take it as your doctor told
you, or "Not sure: ask your doctor". Who to call: the person picked from the phone's own list big in blush with rings
that ring, CALL FIRST, who they are to you; a landline or your own number asks again. G9-02 (a bottle or tube) waits
for its own drawing. Tests: `test/screens/p1_your_medicines_test.dart` (G9-01, G9-03, G9-04, G9-05).

**Needs:** the private AI endpoint.

---

## MD17. Tell us your day

**Now:** built inside medicines ("your day": wake, breakfast, lunch, dinner, sleep, a quarter hour at a time).

**Change:** it moves into setup. **Three quick questions** ("When do you wake?", "When's lunch?", "When do you
sleep?"), with breakfast and dinner offered from those, **or your phone's sleep data**: Health Connect on Android,
HealthKit on iOS, read once and only with a yes. It sets the arc's moments and the quiet hours (G16). Later, MD1 learns
your real meal times from when you tick doses off.

**Edge cases:** MD17-01 night shifts (sleep at 8 am): the arc runs across midnight. MD17-02 no sleep data: the
questions. MD17-03 the sleep data is unrealistic (asleep 3 hours a night): asks to confirm rather than using it.

**Drawn (2026-12-14):** `lib/screens/patient/p1_your_day.dart`; atlas MD17, MD17-lunch, MD17-sleep, MD17-done,
MD17-phone, MD17-none, MD17-unlikely, MD17-night. Your day drawn as a sky: one arc on a white card from when you wake
(the left horizon) to when you sleep (the right), an ink line printed over a dawn-peach, noon-sky, dusk-lilac band. The
sun rises at your wake time, climbs to lunch and turns into the moon at sleep, gliding as each wheel rolls, with the
time big under the dome. Breakfast and dinner drop in as dashed beads, marked "Guessed" until changed: an hour after
waking, and three hours before sleep. Breakfast can be "Usually skipped", and then morning medicines sit at waking. A moon
pill marks the quiet hours, never a count of hours. On "Your day, drawn" the day plays once, sunrise to moon. The phone's sleep is read once with a yes
(the last 14 nights, nothing else), and then lunch is the only question. The same for women and men: no default, word or
guess depends on gender, and sleep is never counted or judged. Tests: `test/screens/p1_your_day_test.dart`.

**Research, 2026 only (founder, 2026-12-14: "take survey of 2026 … dont use previuous"):**
- India's average weekday dinner is 8:14 pm (IKEA Cooking and Eating Report 2026). Hence dinner guessed three hours
  before sleep, not earlier.
- Nearly 60% go to bed after 11 pm and 12% before 10 pm (Wakefit Great Indian Sleep Scorecard 2026, 2,500+ urban,
  self-selected responses, January 2025 to March 2026). Hence "After midnight is fine too." and a sleep wheel to 6 am.
- 46% get under 6 hours of unbroken sleep (LocalCircles 2026, 89,000+ responses in 393 districts, 37% women). Hence a
  short night is asked about only when under 4 hours, and never judged.
- Women report more trouble sleeping than men: 38% struggle to fall asleep against 29% (Resmed Global Sleep Survey 2026,
  India, as reported; to check against the report); short sleep 36.3% of women against 28.3% of men (Loop Health WHI
  2026, metros). Hence no sleep count anywhere and nothing that assumes a woman's day.
- Skipping breakfast is common among Gen Z (FMCG Gurus, global; an India figure of 42% attributed to ICMR 2026 could
  not be checked). Hence "I usually skip it".
- No 2026 survey splits Indian Gen Z meal times by gender; none was used.

---

## G13–14. ABHA

**Now:** not built.

**You see:** **Find my ABHA** by mobile (a code to that number, then the ABHAs linked to it, pick one), or **Make my
ABHA** with Aadhaar (a code to the number on Aadhaar). Then the ABHA address, with suggestions made from your name that
are free, and **bring in my records**, with a consent request showing which hospitals, which kinds of record and for how
long.

**Technology:** ABDM's ABHA APIs (find by mobile, create with Aadhaar OTP, address suggestions) and the consent manager
for records (HIE-CM). Records arrive as FHIR bundles in India's profiles.

**Edge cases:** G13-01 several ABHAs on one mobile: pick, with the name and year of birth shown. G13-02 the Aadhaar
mobile is different from the sign-up number. G13-03 a teen: ABHA only with the parent's yes. G13-04 ABDM is down:
"ABHA isn't answering right now. Try later", and setup goes on without it.

**Needs:** a registered company, ABDM sandbox access and certification (M1 for ABHA, M2/M3 to bring in records).

**Drawn (2026-12-14):** `lib/screens/patient/p1_abha.dart`, one idea: **your records come home**. Your papers drift as
small sheets round a dashed, empty place for your ABHA; the pass lands in that place with a mint riso print, its
address is written on it live as it's typed, and with your yes the papers fly in one by one and settle behind it,
counted ("11 papers home").
- **Find by mobile:** six code tiles (G4's), "ABDM sent it to …", then **Which one is you?**: name, year of birth and
  the number masked 91-••••-••••-3456, nothing picked for you (G13-01); "Neither is me" makes one instead.
- **Make with Aadhaar:** the number typed in groups of four and checked on the phone: 12 digits, never 0 or 1 first,
  UIDAI's Verhoeff check digit (catches one wrong digit or two swapped), each fault named in words. ABDM's yes ("I agree
  to share my Aadhaar with ABDM to make my ABHA") is ticked before Send the code. Sent once, then forgotten on the phone
  at once (back shows an empty field). The code goes to the number on Aadhaar: "Not the number you signed up with?
  That's fine" (G13-02).
- **The address (G14):** "Like a username for your health." Rules said as you type: 4 to 32 letters or numbers, one dot
  and one underscore at most, never first or last (the 4–32 range is the API's own validation message on ABDM's
  developer forum; an older 8–18 rule also circulates, so the sandbox decides). Free ideas from the name and year
  (priya.sharma04, priyasharma2004, sharma.priya04, priya_sharma04); taken → "Taken. Try one below."; "Make it mine"
  brings a YOURS stamp down on the pass. A found ABHA's address is "Already yours."
- **Bring them in:** the places that linked papers (ticked; untick to leave one out), kinds as capsules, how far back (1,
  2, 5 years, everything), "Only you see them here. A doctor sees one only when you share it.", "This yes lasts a year."
  Then "Your records are home", place by place, and "Nothing joins your records till you tick it" (HT checks each).
  A new ABHA: "No papers yet: it's new."
- **G13-03** a teen: "First, a parent's okay", Ask a parent (G11) or Later. **G13-04**: "ABHA isn't answering. Try
  later. Setup goes on without it."
- The same for women and men: no word or step depends on gender (tested).

**2026 figures (only 2026):**
- About 93.95 crore ABHA numbers by July 2026; over 100 crore health records linked (PIB, Ministry of Health, 2026).
- Scan and Register (formerly Scan and Share) passed 25 crore OPD registrations on 7 August 2026, about 4 lakh a day
  (NHA via News On Air, August 2026); a PIB backgrounder (June 2026) counted 23.21 crore tokens and cites an IIHMR study
  of waits falling from about an hour to 2–5 minutes.
- A July 2026 study (International Journal of Community Medicine and Public Health) names data-privacy worry and
  digital literacy as barriers and asks for plain-language privacy words aimed at women and older people: hence the
  short lines on who sees what and the yes that ends.
- No 2026 survey of young Indian women or men on ABHA was found; none was used.

---

## HT. Your health, put together (NEW)

**Now:** not built. Your records (wave G) hold papers, vaccines and readings added by hand.

**You see:** one timeline of what came in: visits, tests, medicines, allergies. Each item shows **where it came from**
(the hospital, the lab, the date), duplicates already merged ("2 copies, merged"), and **tick, fix or remove** on each.
Nothing joins your records until it's ticked.

**Intelligence:**
- Structured data (FHIR) is read as it is.
- PDFs and photos go through Read.
- Duplicates are found by the same test, the same day and the same source, and are shown merged, never deleted.
- Values are copied as printed with the lab's range (the records rule: no verdicts).

**Needs:** ABHA, or Send reports in and Snap.

**Drawn (2026-12-15):** `lib/screens/patient/p1_put_together.dart`; atlas HT, HT-merge, HT-fix, HT-name, HT-done,
HT-none. One idea: **the pile becomes one line**. What came in sits as a pile of papers, fanned a little, read one at a
time the way you'd go through a folder: the top paper has its letterhead (who made it, the date), what it is (Visit,
Allergy, Medicine, Lab report, Vaccine, X-ray, each with its riso mark in its pastel), what it says as printed, and
"Came in through your ABHA". "1 of 7" and Later at the top; It's right, Fix and Remove docked under the thumb.
- **It's right** drops the paper down out of the pile, the next one rising through as it goes, and its row lands on **your timeline**, a thread of months
  (newest first) with a mint tick; "Visit with Dr Anjali Mehta is on your timeline." with Undo.
- **Copies (HT-01, HT-02):** exact copies (the same kind and test, maker, day, name and every value) arrive as one:
  the second copy slides in under the first and "2 copies, merged" pops on, with "From Neuberg Supratech and Shalby
  Hospital". Anything different (one value, another day) stays two, for the person to see both. Nothing is deleted.
- **Another name (HT-03):** "This paper says Priya Shah. You're Priya Sharma. Is it yours? A desk may have typed it
  differently." It's mine keeps it with "Name on the paper: Priya Shah"; Not mine sets it aside ("It stays at Neuberg
  Supratech and won't join your records"). The same words in another order are yours, so surname first, capitals and
  titles (Ms, Kumari, Shri) never ask; another surname or only initials always do.
- **Values as printed (HT-04):** the number big, then "Lab's range 12.0–15.5" and the lab's own mark ("Lab marked
  Low"); never a word of ours. Labs print different ranges for women and men; we copy theirs, never choose one.
  **Fix** opens each field beside "Make it match the paper. Your doctor sees what you changed."; an empty field can't be
  saved; saved, the paper shows "Changed by you" and the first thing the paper said is kept for the doctor, however
  often it's changed.
- **A medicine (HT-06):** written as the doctor wrote it, with "It goes in your records, not on your day. Only a doctor
  adds it there."
- **Remove (HT-07):** sets it aside, never deleted: "It stays at Shalby Hospital." with Undo, and Bring it back from
  the Set aside list, even after the end.
- **Nothing joins until it's right (HT-08):** Later leaves the rest waiting; they never reach the timeline unchecked.
- **Quick hands (HT-09):** Undo or Bring it back pressed while a paper is still flying off waits for it to land; the
  paper that flew is the one that moves, and nothing is ever on the timeline twice (found by the monkey test).
- **Done:** "It's all in one place", "A doctor sees it only when you share it." and the history drawn as **one line**
  from its first month to today: the line draws itself, each mint bead pops as it passes, things from the same weeks
  stack up, and the a stands at Today. "6 on your timeline · June 2025 to today · 1 set aside". Continue → G15.
- **Nothing came in (HT-05):** "Your timeline starts today": your medical ID, your medicines and who to call (G8, G9)
  are already on it, and a dashed place where papers land, with Snap a paper (R4) and Send one in (SEND).
- At 200% text the actions move under the paper and the white ones stack, so no word breaks; the pile's tilt shrinks
  with the paper's height. The same for women and men: no word or step depends on gender (tested).
- New riso marks: an allergy tag and a vaccine syringe (`RisoGlyph.allergy`, `RisoGlyph.vaccine`).

**2026 (only 2026):**
- Over 100 crore health records linked to ABHA by May 2026 (News On Air, May 2026); about 105 crore records and 93.95
  crore ABHA numbers by July 2026 (Organiser, 13 July 2026; PIB backgrounder, 2026). Records arrive in volume, from
  many places, so copies and other spellings of a name will be common: hence merging and asking.
- Aarogya Setu 2.0 was reported as launching on 29 June 2026 as the government's personal health records app (from
  search results; to confirm).
- DHN Bureau's 2026 patient listening (100+ patients, not a random sample): trust is the main theme, and blood reports
  reach people on WhatsApp: hence "Came in through your ABHA" on every paper, nothing joining without a yes, and "a
  report you forward" (SEND takes a lab's email or a WhatsApp PDF).
- No 2026 survey on how people in India keep their papers, and none comparing women and men, was found; none was used.

---

## G15. Connect your apps

**Now:** not built.

**You see:** each kind of data on its own switch (steps, sleep, heart rate, blood pressure, glucose), with the apps
that have it.

**Intelligence:** no double counting. Health Connect and HealthKit already merge sources by the priority the person
sets, and we read their merged totals, never two sources added together. Readings come in with their source ("from your
watch") and when, as the device recorded them; a device record carries no range, so none is shown, and no verdicts.

**Technology:** Health Connect (Android) and HealthKit (iOS), read-only, only the types switched on.

**Edge cases:**
- **G15-01** Two sources counted the same hour (a watch and the phone): only the one higher in the person's order
  counts; the next fills only the hours the first missed. The same rule as Health Connect's and HealthKit's own totals.
- **G15-02** Health Connect said no to a kind: the tile says so with "Turn it on there", and the app never asks again
  in a loop (Health Connect stops showing its ask after repeated no's, so we send people to its settings). An iPhone
  never tells an app it was told no: there it reads as "Nothing yet", with "If you said no, turn it on in Settings,
  then Health."
- **G15-03** No Health Connect on the phone (built into Android 14 and later; older Android gets it from Play): get it
  first; the kinds wait, dimmed.
- **G15-04** Nothing yet: said in words, never as a 0. No watch is normal: this phone alone is a whole source.
- **G15-05** Health Connect gives the last 30 days; older readings need their own yes (`READ_HEALTH_DATA_HISTORY`),
  asked only when the person taps "Bring in older too". HealthKit has no such limit.
- **G15-06** Sleep comes in only as usual times (the middle of the last nights, to the quarter hour; three nights at
  least), for your day (MD17) and quiet hours (G16). Never how long, never a score.
- **G15-07** Read only: every permission is a read, never a write; read only while the app is open, never in the
  background (`READ_HEALTH_DATA_IN_BACKGROUND` is never asked for).
- **G15-08** No ranges, verdicts, goals or colours that judge.

**Drawn (2026-12-15):** `lib/screens/patient/p1_connect_apps.dart`; atlas G15, G15-on, G15-some, G15-get, G15-empty,
G15-iphone. One idea: **what your phone already knows comes in as five tiles that wake up.**
- A bento: Steps across the top, then Heart rate and Blood pressure, then Glucose and Sleep times, each with its riso
  mark and where it usually comes from ("Your watch, this phone", "A BP monitor's app"). Nothing is picked to start:
  each is a dashed place with an empty tick. A tap turns it into a card: the dashes give way, the mark gets its
  pastel print, an ink tick, a small lift. "Pick what to bring in" waits until one is picked; then "Bring in 3".
  "Read only while ApneDoctors is open. Never written back." under them; Later goes on to AP.
- **Bring in:** the picked ticks turn into slowly turning lilac circles, "Waiting for Health Connect" (the yes is
  given in Health Connect's own screen, kind by kind). Back, the line changes to "Here's what came in. Each number
  says where it's from.", the pill to "Connected to Health Connect" with a live dot, and the tiles wake one after
  another: the steps count up to **7,830 steps today**, the heart's readings pop in as dots across the day, the blood
  pressure, the glucose and the sleep times rise into place, each with where it's from and when on its own line.
- **Counted once (G15-01):** under the steps, a thread from the total branches to each source: "Your watch 7,412" and
  "This phone 418, while your watch was off", then **"Counted once, not 14,392."** With one source it just says
  "From this phone, today".
- **Values as recorded (G15-08):** 68 bpm, 118/76 mmHg, 104 mg/dL "Before breakfast" (the meal the meter kept);
  sleep as "Asleep about 11:30 pm", "Up about 7:00 am", "Your usual, from your watch".
- A tap on a woken tile turns it off: "Heart rate off. What came in stays in your records." with Undo. A no shows "Health
  Connect said no" and "Turn it on there" (G15-02). "The last 30 days" with "Bring in older too", then "Everything
  Health Connect kept" (G15-05).
- On a phone under 340 px or at large text the tiles stand in one column. The same for women and men: no word or step
  depends on gender (tested).
- New riso marks: steps, heart, pressure (a gauge), drop, watch, mobile.

**2026 (only 2026):**
- India's wearables fell again in Q2 2026: 24.7 million units, down 7.4%; smartwatches about 6.4 million, a tenth
  quarter of decline, with prices up (IDC India, as reported by TelecomLead, Communications Today and IT Brief). Most
  people have no watch, so the phone alone is a whole source and nothing asks for a watch.
- Health Connect 1.1.0 is stable (August 2026); the 30-day default and the history permission are from its 2026
  developer documentation.
- No 2026 survey comparing how women and men in India use health apps or wearables was found; none was used.

---

## AP. What your assistant may do (NEW)

**Now:** You → AI and automation has two switches (use the assistant, automations) and the yes gate. Every step that
books, moves or cancels waits for a yes.

**You see:** five lines, each **Off / Ask first / Allowed**: read records, book visits, draft payments, message doctors
for you, call fam.

**Rules:**
- Message doctors for you is always **Ask first**: anything that sends health information to a person is clinical.
- Draft payments can be Allowed only to draft; paying always asks (rule 3).
- The server enforces it: each assistant step checks this table before it runs. Off means the assistant never offers
  it; Ask first shows the plan card; Allowed runs it, logs it in What I did for you, and gives Undo where possible.

**Edge cases:** AP-01 a teen: book visits is at most Ask first, and the parent's rules apply. AP-02 changed in the
middle of a task: the task stops before its next step.

**Drawn (2026-12-15)** (`p1_assistant_may.dart`; atlas AP, AP-teen, AP-stop): you try each one before you pick it. The
a sits in its white disc with a speech bubble above the five rows, and the bubble shows what the job would do at the
level you just tapped: Off tells ("I won't book. I'll show you who has time."), Ask first asks ("Book Dr Anjali Mehta,
Tue 10:30?" with Yes and Not now), Allowed did it ("Booked … Token 4." with Undo). The a is asleep for Off, listening
for Ask first, happy for Allowed. Each row is one ink thumb gliding along Off, Ask first and Allowed; a level that can't
be chosen is faint with a lock, says why and gives a firm buzz. Everything starts at Ask first. Records are copied as
printed, never judged; payments are only drafted. The bubble's space is always the tallest line's, so nothing below it
moves. A running booking stops before its next step when booking changes ("Stopped before step 3. Nothing was
booked."). The same for women and men. Tests: `test/screens/p1_assistant_may_test.dart`.

---

## G16. Notifications

**Now:** built (the living lock screen, four kinds, quiet nights from 10 pm to 7 am, the permission asked only after
seeing it).

**Change:** quiet hours come from **your sleep times** (MD17) instead of a fixed 10 to 7.

**Edge cases:** G16-01 the phone says no: the nudges wait in Today, with Open settings; never asked again from here,
never a loop. G16-02 a night shift: quiet hours fall in the day (8:00 am to 4:00 pm) and the nudges ride the day across
midnight. G16-03 in quiet hours a medicine time still comes, silently; everything else waits till you wake. G16-04 an
older Android has nothing to ask: "On already". G16-05 every kind off: "Continue without them", and the phone is never
asked.

**Drawn (2026-12-16)** (`lib/screens/patient/p1_notifications.dart`; atlas G16, -on, -no, -night, -old, -off): "A nudge,
never a nag. Here's tomorrow on your lock screen." A dark lock screen plays the next day once, the clock running from
waking to sleep as your day has them: Your 8:00 one (Taken), Token 4 at 10:30 am and Leave by 10:05, Ba tapped I'm
okay, Handled for you today: 3 things, A note for you., Your 8:30 one (Taken, then Undo), newest on top and older ones
folding into "3 earlier"; at sleep the moon comes up, "Quiet till 7:00 am". A bead line under the clock can be dragged
to any time (a slider for screen readers). The four kinds are switches whose cards fold away as you watch; "Say less on
the lock screen" turns every one into "A note for you." and hides Taken. Quiet hours are a moon row from MD17 with
Change. The ask comes only from the dock, after the preview. Why "Say less" sits here, for everyone: GSMA's Mobile Gender
Gap Report 2026 (June 2026) names India among the countries where women get online on someone else's phone noticeably
more often than men, so a lock screen is often seen by others. Tests: `test/screens/p1_notifications_test.dart`.

---

## EN. Entering the app

**Now:** built (two rings of dots round the a open onto Today).

**Change:** **your brief is ready**. The first brief is built while the doors open, from what was entered in setup.
**And it is the setup time for the whole app (founder, 2026-12-16: "there is no skip … its setup up time for whole app
take time load there but after then no issues except skeleton loading").** Every piece of work that makes the app ready
for good starts on its first frame and runs while the a reads: reminders set to your day, your medical ID and medicines
on the phone, who to call put on SOS, a teen's parent's okay watched for, the test you named noted, your papers brought
onto the phone, Today, help near you kept for offline (the nearest emergency rooms, the helplines), SOS working without
internet. EN moves at the pace of that work; after it, every screen opens from what's on the phone.

**Edge cases:** EN-01 entering after sleep time (MD17): the brief is for tomorrow, "Nothing rings tonight. Quiet till
7:00 am." EN-02 little entered: only the objects that exist float in, and no line is made up; nothing that needs them:
"All set, Priya. Nothing needs you yet." with no card. EN-03 offline or a new phone: the first brief is built on the
phone from the setup answers alone, in fixed sentences, never waiting for the network or a model. EN-04 reduced motion
or a screen reader: the same work, still (the a's beads fill as each piece is done, its words say what it's doing,
"Getting your app ready: 6 of 9"), and Open Today only once the app is ready; then the brief. EN-05 no skip: EN is the
setup time for the whole app and moves at the pace of the real work; each object waits at the end of its thread, a band
of its colour sweeping across it and its words under "All set" ("Bringing your 11 papers onto this phone"), until its
own work is done; the brief waits until the app's own work is too (a light runs round the ring, "Getting Today ready").
A tap changes nothing. EN-06 a teen: no fam or medicine line (fam is for adults, medicines wait for a
parent's okay); their parent's okay on its way comes first. EN-07 the same for women and men. At most three lines and
six objects; every line names what it came from. EN-08 work that can't finish (no network, an error, or still going 20
seconds after the press) is kept on the phone to finish by itself, never an error and never a wait without end: its
beads stay open in its colour and the brief says "3 things are still coming in. They finish on their own."; where it
shows in the app, a skeleton until it arrives.

**Drawn (2026-12-16)** (`lib/screens/patient/p1_entering.dart`; atlas EN, EN-orbit, EN-brief, EN-night, EN-none,
EN-teen, EN-wait, EN-later): **everything you gave becomes your day.** The screen clears to white and the a wakes in its white disc. What
you made in setup floats in round it as six small porcelain objects, each with its riso print: your day's little sky
(7:00 am), your blood group (B+, Medical ID), 3 strips, Mumma (Call first), the words you said ("Blood test"), 11 papers
home. "All set, Priya. Everything you gave us, in one place." Then the a reads them one by one: a thread draws from each
object to the a, the object follows it in, and the a's ring of 24 beads fills in that object's colour ("Reading what
you gave us: 3 of 6"); full, the ring pulses once and the a smiles. It rises and writes **Your brief is ready**: three
lines, each popping its object's picture and writing itself in, each saying where it came from (Add Mumma to your fam,
from who to call; Set a refill for Amoxicillin 500, from your strips, 6 days left; Book the blood test you mentioned,
from your words), "Only you see this." Then the a glides down to where the Ask orb will be, Today rises part by part, the
brief settles onto its float stack (G17), and the bar comes up last under the a, carrying it into place: one a, never
two. About 10 seconds when nothing has to wait, once in a life; longer only while the work is really going, and it says
what. In the frontend layer the work runs against the sample world (`enSampleSteps`: how long each piece takes; offline,
what needs the network waits); each piece gets its real work (`EnStep.run`) with the backend layer. Today's bar can now
be held back (`PorcelainBar.enterDelay`). Tests:
`test/screens/p1_entering_test.dart`.

**After EN: loading, the one waiting left (founder, 2026-12-16: "no issues except skeleton loading").** Every screen
opens from what's on the phone at once; a skeleton stands only where something new is arriving, in the screen's own
layout. Built (`lib/core/porcelain/skeleton.dart`, Porcelain 6-every-screen.md, Loading): `Skeleton` (one slow shimmer,
1.6 s, a soft diagonal band of light crossing every block on screen together, read from the frame's clock),
`SkeletonBlock`, `SkeletonLine` (as tall as the line of text it stands for, at the person's text size), `SkeletonRow`
(a list row with its icon circle), `Arriving` (the blocks fade as the real thing fades in and rises a few pixels into
place; the space eases if the words wrap), `BreathingDots` and `CapsuleButton(busy:)` (the words stay, three dots
breathe after them), and `NewDot` (vermilion, still, on what just came in). Used on: Today (TODAY-arriving: the token
and Ba's note from the phone, the lab's new report waiting as one row, landing with the new dot), places near you
(F1-list-loading: the filters work at once, each card waits as the same card), your records (R1-arriving: the papers EN
kept for later come in one by one, "1 of 3", then "Just came in"), and G3's Send code while it sends. SK-01 a skeleton
takes the room of what it stands for, line for line, at 100% and 200% text; nothing moves when it lands. SK-02 one slow
shimmer; still with reduced motion (it simply swaps when ready). SK-03 a screen reader hears one line for what's coming
("Finding care near you", "A paper is coming in"), never the blocks, and never the one fading out. SK-04 what's on the
phone shows at once; only the new thing waits, then lands with the new dot; offline it stays the saved copy with the
offline pill, never an error. SK-05 a busy button keeps its words and lets a tap wait. Never a full-screen spinner.
Tests: `test/screens/skeleton_test.dart`.

---

## G17. Today, first time

**Now:** drawn (2026-12-16), `lib/screens/patient/p1_first_today.dart` on Today (`TodayHome`); atlas G17, G17-none,
G17-teen.

**You see:** **The first three useful things**, each from something you entered and each with "why am I seeing this":
- add Ba to your fam (you picked Ba as who to call)
- set a refill (a strip you snapped has 6 days left)
- book the test you mentioned (only a test you named yourself, never one we pick)

Each can be done in one tap or put away. If nothing fits, nothing is shown; there are never filler cards.

**Drawn: your first day, made from what you told us.** EN's brief lands on Today's float stack as up to three cards,
each holding the very thing made in setup, so "why am I seeing this" is half answered before it's asked: who you picked
to call, their initial with two rings spreading ("CALL FIRST"); the strip you snapped, drawn with five pills left and
the rest pushed out; your own words in a bubble, "My doctor asked for a blood test", the test marked in mint as TI
marked it; for a teen, the okay slip on its way with its dashed circle turning. The headline is "Welcome, Priya",
"Three useful things to start." rolling to "Each from what you told us.".
- **Done in place, where the phone can:** "Remind me Saturday" sets the refill reminder on this phone (two days before
  the strips run out by the doctor's plan, 9:00 am); a mint tick pops onto the strip, "Set for Saturday, 9:00 am. Only
  on this phone.", Undo. Anything that reaches another person or a place opens its page: Ask Mumma goes through "Prove
  it's you" first (deep 17), Find a lab opens M6 (we never pick the test or the lab).
- **Not now** puts a card away for good ("Put away. It won't ask again."), with Bring it back while it's there.
- After a beat the stack moves on to the next open card; the dots under it show done in mint, put away hollow.
- **None left:** the stack folds away, the headline becomes "All set, Priya" with "Nothing needs you yet." in mint, and
  "Done today" keeps what was done with Undo (Undo brings its card back to the front).
- Under it, "Before your first booking": Prove it's you, once (Scan your Aadhaar QR. About a minute.) until it's done.
- Her space on day one says "Ready when you are. Yours only.", never a cycle day nobody gave us; his space for him.

**Edge cases (tested, `test/screens/p1_first_today_test.dart`):** G17-01 each card comes from an answer, and nothing
entered means no stack, no filler, "All set". G17-02 what each card does: a reminder on this phone is done in one tap
with Undo; reaching a person waits for Prove it's you; a lab is yours to choose. G17-03 Not now puts a card away for
good, Bring it back while it's there, the stack moves on by itself. G17-04 none left: the stack folds, all set, Done
today with Undo (with and without motion). G17-05 a teen: the parent's okay first, no fam or medicine card, his own
space. G17-06 no cycle day on the first day; Prove it's you waits on Today. G17-07 the same cards for women and men.

---

## G5. Welcome back

**Now:** built. A paper pass with your initial, name and masked number; Continue sends a code; Use another account; Not
you? Remove; a calm banner when the system signed you out.

**Change and depth:**
- **Recognises the device:** if the saved session is still valid, **Face ID or fingerprint** (`local_auth`, with the
  phone's PIN as the fallback) opens the account **without a code**. The session lives in the Keychain or Keystore and
  is released only by the biometric check. If the session has ended, it falls back to the code.
- **What changed while you were away**, as a count only ("3 new things": a report, a plan line, a fam note), shown after
  the unlock, never on the pass, which anyone holding the phone can see.

**Edge cases:** G5-01 biometrics changed on the phone (a new fingerprint added): the code instead, once. G5-02 no
biometrics set up: the code. G5-03 an account on hold: the hold screen after the unlock.

**Drawn (2026-12-16, `lib/screens/patient/p1_welcome_back.dart`; atlas G5, G5-unlock, G5-ended, G5-changed, G5-none,
G5-hold, and TODAY-back):** your face or fingerprint is the key. The a waits in its white disc inside a ring of sixty
fine ticks, like a lock's dial, a faint light travelling round it while its shadow breathes; "Welcome back, Priya", a
small capsule with the initial and the masked number, and "Nothing about your health shows until you sign in." Continue
with fingerprint (Face ID on an iPhone): the ticks light in ink one after another as the phone reads you, the a looks at
you; it's you, they turn mint from the top with their pastel print, a ring spreads, a check lands, the a smiles, "It's
you. Opening your day", and Today opens. Use my phone number sends a code; Not Priya? removes this account from the
phone (the account stays safe) or uses another. Signed out by the system: a calm white banner, "You were signed out to
keep things safe", and Send me a code. G5-01 and G5-02 say why in one line and send a code; G5-03 plays the unlock, then
the ticks turn lilac and the page says the account is on hold, with the grievance officer and 112, so nobody learns it
from a locked phone. On Today (TODAY-back), "3 new things while you were away" fades in under the greeting with the new
dot: the agent's core counts loops opened since you last looked (not the day's own doses) and what your fam did
(`Brief.away`); a count, never what, never on this page. Tests: `test/screens/p1_welcome_back_test.dart`,
`test/agent/brief_test.dart`. **Waits:** `local_auth` and the session in the Keychain or Keystore (the backend layer).

---

## G6. Sign in

**Now (2026-12-27):** live as the plan says. The code goes to any number (it may make an account), the code page says
"Sent to +91 …" to everyone, and after the code a number with no account opens the answer below; an account nobody set
up is swept after 24 hours (`sweep_unset_accounts`, hourly). Before: it never made an account and said "We've sent a
code if this number has an account".

**Plan:** an unknown number gets **"Sign up instead?"**.

**Depth: how to do this without telling a stranger who has an account.** The offer appears **only after the code proves
the number is theirs**. The code is sent to any number; after it's checked, a number with no account sees "There's no
account on this number yet. Set one up?", which carries on into setup. A half-made account that doesn't finish setup is
removed after 24 hours. Someone typing another person's number learns nothing.

**Edge cases:** G6-01 before the code, nothing says whether the number has an account ("If +91 … has an account, we've
sent it a code."). G6-02 a half-made account that isn't finished is forgotten after a day, and the page says so. G6-03
after the code, a number with no account carries straight on into setup at the name: the number and the code are done.

**Drawn (2026-12-16, `lib/screens/patient/p1_sign_in.dart`; atlas G6, G6-code, G6-none):** Sign in is the number and
code steps already in Porcelain ("Good to see you again.", New here? Get started), and in the atlas it can now be walked:
G6 → its code (any six digits, the atlas's `SampleCodes`, never in the app) → the answer. The answer is the moment: your
pass, already started. The number writes itself onto a white card and a mint Checked stamp comes down; the name and born
lines wait dashed with a caret blinking on the name; the a rises behind the card's top edge and looks over it at the
empty name. "No account on this number yet", "It's your number, so you're one step in. Setting up takes about two
minutes." Set one up goes on to your name (G7); Use another number goes back; "Not now? We forget this number after a
day." Only the number just proved is shown, nothing about anyone. Tests: `test/screens/p1_sign_in_test.dart`.
**Was waiting, now built (founder's yes, 2026-12-27):** Sign in never created an account, so a number with
no account got no code at all and couldn't reach this answer. Showing it for real needs Sign in to send a code that may
make an account, the account to land here when it has no setup yet, and a nightly sweep (a new migration) that removes
accounts with no setup after 24 hours.

---

## G18. Hospital landing

**Now:** the router sends a hospital's QR to a landing (GI-19), but the screen is not built. Places, doctors in today and
live waits exist from find and book.

**You see:** that hospital's name, open status and till when; **today's doctors with their live wait** (the same queue
maths as the visit day); then **Book with them**, which takes a signed-out person through sign-up and back to this
doctor's tokens, without losing the place.

**Edge cases:** G18-01 the hospital is closed today: when it opens, and Find care nearby. G18-02 the poster is from a
branch that moved: the new address. G18-03 opened on iOS before install: after install, "Came from a poster? Type the
hospital code" (V4). G18-04 nothing picked yet: Book never sits dead; pressed, the board gives a small shake and the
line under it says "Tap a doctor above to pick one." G18-05 the rows are ranked once when the page opens; the waits
inside them move, the rows never jump while you read. G18-06 the emergency desk and 112 are one tap on every state.

**Drawn (2026-12-16)** (`lib/screens/patient/p1_hospital.dart`; atlas G18, G18-closed, G18-moved): you scanned a poster,
and the poster becomes the page. The hospital's card is held in viewfinder corners that glide in and lock round it, as
if the camera just caught it: "FROM THE POSTER", Shalby Hospital, SG Highway, a mint capsule with a live dot "Open till
9 pm", "6 doctors in today". Under it the board, "In today, shortest wait first": each doctor a row with their kind and
fee, the wait as a range ("10–15 min", never a single made-up minute) and how many are ahead, and the queue drawn as
dots: seen in ink fading back, the Now dot, the people ahead hollow, your place ringed when you pick them. Every few
seconds the desk calls someone in or someone new takes a token, and the dots and waits change in place ("No wait, you'd
be next"). Picking a doctor lights their row in sky and the button says "Book with Dr Kavya Shah", with "New here?
Signing up takes a minute, then you're back at Dr Kavya Shah's tokens." Under the board: "Here with a token already?"
(G19) and the emergency line. Closed (G18-01): the capsule turns lilac, "No doctors in today", when they're in, the
emergency desk open day and night, Find care open now and Book for tomorrow. Moved (G18-02): a card above the poster,
"This poster is from the old address", where it is now and Directions. Large text: the button moves to the page's foot,
a doctor's wait sits under their name. The same for women and men. Tests: `test/screens/p1_hospital_test.dart`.
**Waits:** the poster's signed link (each place's code in a QR), the live queue from the place's server, and iOS
deferred links for G18-03.
**Live (2026-12-25):** in the real app G18 (and its states) opens V4, "Type the hospital code", as G18-03 says, until
posters carry a signed link; the code found opens the place's live page (F2): its doctors in today, shortest wait first,
and their tokens, read from the booking service.

---

## G19. I have a token already (NEW in the app)

**Now:** not built.

**You see:** the hospital (from the poster or the code), then **your token number**. It matches a token issued today at
that desk for your phone number and turns on the live queue (V6).

**Edge cases:**
- G19-01 the desk didn't take a number: "Show this screen at the desk" with a 4-character claim code the desk types.
- G19-02 a token for tomorrow: shown for tomorrow.
- G19-03 a token already claimed by someone else: "This token is linked to another phone. Ask the desk."
- G19-04 no such token today: "No token 41 today at Shalby. Check the slip, or ask the desk."; the keypad stays and the
  words clear as soon as you type again.
- G19-05 a slip printed 014 is token 14: a leading zero is never part of the number; three digits at most.
- G19-06 matching needs this phone's number on the token, or the desk typing the claim code: typing someone else's
  number never shows their doctor, time or place (G19-03 shows nothing about the token at all).

**Drawn (2026-12-16)** (`lib/screens/patient/p1_have_token.dart`; atlas G19, G19-yours, G19-tomorrow, G19-claim,
G19-other): the page is the paper slip the desk gave you. Its top edge torn from the printer, "SHALBY HOSPITAL · OPD",
TOKEN and three round cells; a keypad drawn in Porcelain (plain digits floating on white, Delete as a tag with a cross)
types onto it, each digit printing in from the top, the caret in the next cell. Under the slip's perforation, "Matched
with tokens given today to" and your number. Find my place: a band of light reads the slip, then yours: the digits turn
mint, the empty cell closes up, the keypad folds away and the stub tears off, turning a little, and becomes your place:
the doctor and room, "Now seeing token 11" with a live dot, the queue as beads on a thread (two seen, the Now dot, those
ahead, you in mint with "You"), "2 ahead of you, about 10–20 min", moving while you look and stopping at "You're next".
Below it, the agent's one next step: "While you wait, tell the doctor why you came" (PVQ). Tomorrow (G19-02): lilac
cells, the stub torn off with TOMORROW, the doctor, token time and be there by, "Your place goes live when the desk
opens at 9 am", never live today. No number (G19-01): sky cells and FOR THE DESK with the code in four big tiles (no
0/O/1/I), "Waiting for the desk", "Works today only". Another phone (G19-03): grey cells, a lock, "Linked to another
phone", "Nothing about it shows on this phone". Small phones keep the whole keypad above the button; at 200% the button
moves into the page. The same for women and men. Tests: `test/screens/p1_have_token_test.dart`.
**Waits:** the place's queue server (a token by number and this phone's number; the claim code the desk types), and
the signed-out path (the number and code first, G3 and G4, then straight back here with the token kept).

---

## V4. Type the hospital code

**Now:** desk codes exist (four letters of the place's name plus two characters, never 0, O, 1 or I) and check people
in.

**Depth:** typed in any case, with spaces or dashes, it's matched to an active code. 0 is read as O and 1 as I, because
codes never contain them. One wrong letter is tolerated and the closest code is offered **with the hospital's name and
address to confirm**. Lookups are rate-limited, so the codes can't be guessed through the app.

**Edge cases:** V4-01 any case, spaces, dashes and dots are read as the code (six characters at most). V4-02 0 is read
as O and 1 as I, and the page says so under the code ("Read 0 as O and 1 as I. Codes never use those digits."). V4-03
one wrong character: offered as "Did you mean SHAL7K?" with the changed letter marked and the typed one struck above
it, the place's name and address, and "No, type it again"; never taken without a yes. V4-04 two characters off, or two
places equally close: no guess, "No place has the code …". V4-05 an old code: "This code has changed. Type the one on
the desk now." (X7). V4-06 five codes in a row that match nothing: a minute's wait with the time left, the field
locked; the real limit lives on the server, per number and device.

**Drawn (2026-12-16)** (`lib/screens/patient/p1_hospital_code.dart`; atlas V4, V4-found, V4-fix, V4-wait, V4-desk): one
wide capsule holds the code as six places in two groups (SHAL · 7K), letters big in tabular figures, the caret in the
next place, the phone's own keyboard typing into an invisible field over it (no autocorrect, capitals). A character
typed as 0 or 1 shows the letter with a lilac dot under it. At the sixth character the capsule looks it up (three
breathing dots), then: found, it rings mint with a check, the keyboard goes down and the place rises under it, FOUND,
the name, the address, open till when and doctors in today, "Yes, this one" (to the place, G18); one letter off, it
rings lilac. Opened from the desk (V3, "Type the desk code"), the same screen says "Check me in here" (V3-done). The
same for women and men. Tests: `test/screens/p1_hospital_code_test.dart` (the reading rules on their own, then the
screen). **Waits:** the places' codes from the server, and the server's rate limit per number and device.

**Live (2026-12-25)** (`20261225160000_place_code`, `place_lookup`; PC-01–PC-06): in the real app the server reads the
code: any case, spaces, dashes and dots dropped, 0 as O and 1 as I; found gives the place's name, address and city and
how many of its doctors can be booked in the app; one character off exactly one place's code is offered with that
place ("Did you mean …", the character marked), never taken; two off or two equally close, nothing guessed; five codes
in a row that match nothing, then a minute between tries, counted per account on the server (the misses go with the
account, kept a day at most), the wait said in seconds. "Yes, this one" opens that place's live page with its doctors
and their tokens (F2), which is what the hospital landing shows; a place where nobody can be booked yet says "Nobody
here takes bookings in the app yet. Ask at the desk." with nothing to tap; offline says to check the connection and type
the last character again. Places near you (F1-list) has "Have a place’s code? Type it". The desk's check-in (V4-desk)
opens the live visit page, which checks in by the same code. Desk codes never change today, so V4-05 can't happen yet.
Tests: `test/features/place_code_test.dart` (PCF-01–PCF-03), `test/journeys/place_code_journey_test.dart`
(J-165–J-168), `supabase/tests/test_place_code.py`, live `test/live/place_code_live_test.dart`.

---

## LP. Location permission

**Now:** asked at first use in find and book and SOS; the distance is worked out on the phone and never sent.

**Change:** **approximate by default.** Precise location is asked only **during a visit** (arriving at the hospital,
V2) and for SOS. Android asks for coarse and fine location separately; iOS uses reduced accuracy with a temporary
full-accuracy request that gives its purpose.

**Edge cases:**
- LP-01: only a square of about 1 km leaves the phone, to fetch places (deep 03 F1): the middle of the square at two
  decimal places of a degree, the same for every spot in it, never the spot. How far each place is gets worked out on
  the phone. Android may still hand us a fine fix (the person picked Precise); it's squared before anything is sent.
- LP-02: refused, or location off on the phone: never asked again on our own (no loop, no nagging); "Type an area"
  works the same, and Settings is one tap. Android stops showing its dialog after two refusals, so asking again goes
  through Settings.
- LP-03: an area or a PIN code typed instead (any case and spacing; a name's start first, then anywhere in it; a PIN
  that two areas share shows both). No location at all; distances are from the area's middle and say so. A name we
  don't know says so and suggests a nearby one or the PIN.
- LP-04: the exact spot at a visit is its own sheet each time: one check when you're within about 150 m of the place,
  to check you in (deep 04 V2), and nothing after you're seen. iOS asks for temporary full accuracy with this purpose;
  Android asks for fine location separately. Refused: the desk code (V4-desk) checks you in instead.
- LP-05: in SOS the exact spot goes only to the people you tell, until you say you're safe (deep 09). Calling 112
  never waits for it; "Send without it" sends the text anyway.
- LP-06: the same for women and men. Nobody else sees where you are; your area is never shown to another person.

**Drawn (2026-12-16):** `lib/screens/patient/p1_location.dart` (atlas LP, -near, -area, -off, -exact, -sos), a sheet
over the map it's asked from. The picture says it: on a small map card (the Sabarmati, a garden, a few roads and a
bridge) your exact spot drops in as an ink dot, a faint grid of 1 km squares appears, and your square grows out of the
dot in soft lilac with a breathing glow while the dot melts away; "YOUR AREA" lands on it and an ink chip says "Exact
spot stays on this phone". "Your area, not your exact spot", ink Allow, "Type an area instead". Allowed: the square
takes its name with a mint tick ("Navrangpura · about 1 km") and the places near it pop in, "Show places near me".
Typed: a capsule field and the areas with their PIN codes; picked, the square takes that name and the chip says "No
location used". Off: the map washed out, a lock, "Type an area" and Open Settings. At a visit: the way to Shalby
dotted, you moving along it, a mint ring of about 150 m round the place. SOS: your dot with blush rings spreading, "To
Mumma", Call 112 under the buttons. Tests: `test/screens/p1_location_test.dart`. **Waits:** `geolocator`'s coarse and
fine asks wired to these sheets, the places search taking the square, and SOS's live location page.

**Live (2026-12-25):** in the real app LP comes before the phone's own ask when someone sorts places near you by
Nearest (F1-list): it says location only sorts places, roughly, and **nothing about where you are is sent** (`find_places`
takes no location at all, so LP-01's square isn't needed; distances are worked out on the phone); "Your exact spot only
in SOS, when you tap, and we ask each time." Allow asks the phone once, and the place stays on this phone for the next
sort. Refused or location off: "Location is off for ApneDoctors", Type an area, or Open Settings (the phone's own page for
the app); never asked again on our own. Typed instead: the areas are **the places' own cities and PIN codes** (never a
sample area), a PIN from its start or a name; picked, places near you shows only that area's places, "Places in
Ahmedabad 380015. No location used.", with Show everywhere. Nothing behind the sheet is a sample place or wait. LP-exact
opens the live visit page (check-in is by the desk's code; no exact spot is used at a visit yet); LP-sos opens SOS2,
which reads your spot only when you tap. Tests: journeys J-169–J-171 (`test/journeys/location_journey_test.dart`).
**CP** stays drawn: its idea is the camera reading what you show it, which waits for the private AI; photos in the real
app (R4) use the phone's own camera ask.

---

## CP. Camera permission

**Now:** asked by the system the first time a photo is taken.

**Change:** a short page first: what we'll scan and that photos stay private. Then the system's ask. Refused: the
manual way, and how to turn it on in Settings.

**Edge cases:**
- CP-01: asked once, the first time you scan, after this sheet: what the camera will read (your medicine strips, your
  doctor's papers, the desk's code) and "Photos stay private. Only you see them, and nothing is saved until you say so."
  (the read-back, T15, saves nothing until a yes).
- CP-02: refused, or turned off later: never asked again on our own. A photo you already took works the same (the
  phone's own photo picker needs no camera permission: Android's Photo Picker, iOS's PHPicker), or type it in, or
  Settings in one tap. iOS asks only once; Android stops showing its dialog after two refusals.
- CP-03: a strip typed in is written as printed: the strength is split off only with a unit (500 mg, 60000 IU), so a
  name with a number in it stays whole (Dolo 650); all lowercase gets capitals, anything with capitals is kept; never a
  dose from us. It goes to the read-back (G9) like a scanned strip.
- CP-04: the desk's code without a camera: type it (V4-desk). A paper without a camera: a photo you took (T15).
- CP-05: the same for women and men.

**Drawn (2026-12-16):** `lib/screens/patient/p1_camera.dart` (atlas CP, -refused, -type), a sheet over your
medicines. The picture says it: a viewfinder card reads, one after another, the three things you'll show it. Each
slides in with a tag (A medicine strip, Your doctor's paper, The desk's code), a band of light passes over it, the
words it found are ringed, the corners close in and turn mint and it says what it got ("Got it: Amoxicillin 500 mg",
"Got it: Dr Anjali Mehta", "Got it: Shalby Hospital"), 2.8 s each. "Let the camera read it", the mint lock and "Photos
stay private", ink Allow, "Type it in instead". Off: the strip faint behind a lock, "Pick a photo instead", "Type it
in", Open Settings. Typed: the strip drawn, "Name on the strip" waiting in a box on its foil, and the name printing
there as you type. Tests: `test/screens/p1_camera_test.dart`. **Waits:** `permission_handler`'s camera ask wired to
the sheet, the photo picker, and the camera itself (T14).

---

## Between screens (J-01–J-15)

Getting in is one path, so it's tested as one: `test/journeys/getting_in_journey_test.dart` drives the real routes
against one stand-in account that answers in the server's setup order (basics → parent → data_consent → space → health
→ notifications → done) and refuses what the server refuses.

- **J-01, J-02 a woman, a man:** first open to Today, each save reaching the server once and in order; her space only
  after the Aadhaar check; Welcome back remembers them.
- **J-03, J-14 a teen:** asks a parent, waits, the yes arrives (also while the app is shut), then their rules.
- **J-04 under 13:** See you at 13, nothing kept, signed out, the lock holds after reopening.
- **J-05 closed at any step:** reopening lands on the same step with what was typed; nothing saves twice.
- **J-06 no network at any save:** said in words, nothing half-saved, carries on when it's back.
- **J-07 Back and Change:** the number is kept; system back on About you stays on the page.
- **J-08 Sign in with a number that has no account:** never makes one; Create an account carries the number.
- **J-09, J-10 a new phone:** the account decides where it lands; a step finished on another phone is followed here.
- **J-11 sign out and back in:** Welcome back, one code, Today.
- **J-12 sizes:** the whole way in at 360×640 with 200% text and at 390×844 with 100%, motion on.
- **J-13 quick hands:** every button tapped twice fast moves one step and saves once. A step that has just arrived
  ignores taps for 400 ms and a page leaving hands off once (`StepPace`); before this, a double tap on Next skipped the
  birth step and asked "Born in March 2004?" about a date nobody picked.
- **J-15 Woman chosen, Aadhaar says man:** her space stays closed; his space opens.

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| OP0 Launch router | partly | wire update, maintenance, links, notifications |
| OP1 Splash | built | 1 s from the second launch; brief preloaded |
| OP2 Welcome | built | links open the right door |
| G3 Sign up | built | SIM hint, specific problems, fraud checks, Send SMS hook; needs SMS (DLT), Google keys |
| G4 Enter code | built | Android autofill, WhatsApp and call, limits; needs providers, 5-minute code |
| TI Talk instead | new | needs the private AI endpoint |
| G7 Your name | built | the short name |
| BM Birth month and year | built | server device flag |
| GN Gender | built, different | Woman and Man first, others under Other options (founder 2026-12-14); her space behind the check |
| G12 Under 13 | built | server device flag |
| G11 A parent says yes | built | the link |
| PP The parent's phone | built, different | a web page with a code and the relationship; a lawyer |
| G10 Your rules | built | what does this mean? |
| G8 Your health | drawn | the allergen list (a sample now); needs NRCeS and a doctor |
| G9 Medicines and who to call | drawn | reading the strips needs the private AI endpoint |
| MD17 Tell us your day | drawn | sleep data waits for Health Connect / HealthKit |
| G13–14 ABHA | drawn | needs a company and ABDM |
| HT Your health, put together | drawn | needs ABHA or Snap; reading PDFs and photos needs the private AI endpoint |
| G15 Connect your apps | drawn | Health Connect and HealthKit on a real phone; an Apple developer account for HealthKit |
| AP What your assistant may do | drawn | the server's table, checked before each assistant step |
| G16 Notifications | drawn | the phone's real ask (permission_handler) and the planner's quiet hours from your day |
| EN Entering the app | drawn | the first brief |
| G17 Today, first time | new | three suggestions |
| G5 Welcome back | drawn in Porcelain (2026-12-16) | Face ID or fingerprint, what changed (a count on Today) |
| G6 Sign in | built, different | "Sign up instead?" after the code |
| G18 Hospital landing | router only | the screen |
| G19 I have a token already | new | claim a desk token |
| V4 Type the hospital code | partly | typo matching with a confirm |
| LP Location permission | built | approximate by default |
| CP Camera permission | built | the page before the ask |
