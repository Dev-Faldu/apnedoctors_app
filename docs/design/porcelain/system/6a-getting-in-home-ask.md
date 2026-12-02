# 6a. Getting in, Home and Ask

Deep layers 01 and 02. Patient pastels; the a vermilion; ink actions.

## Getting in (deep 01)

- **OP0. Launch router.** No screen. While it decides, the app icon's white tile stays on screen (the native splash: white, the a at 96px) so there is never a blank frame.
- **OP1. Splash.** First open: the full opening (board O2, **Motion**). From the second open: 1 second, the tile, the a, "pneDoctors", while Today's brief loads underneath. Reduced motion: the lockup still for 0.8s.
- **OP2. Welcome.** Board **Welcome, final**. Links change the sheet, not the look: a hospital poster opens G18; a fam invite puts a white card above the glass sheet ("Priya invited you", her initial in `blush`, Join); a doctor's link opens that doctor. Doctors online: a small live-dot capsule above the headline, hidden at zero. States: OP2-01 hospital left (a white card "This hospital isn't on ApneDoctors any more", Find care), OP2-02 expired invite (who sent it, "Ask them for a new code").
- **G3. Sign up.** Board **G1**. Flow step 1. The live line under the number is `sub` muted while fine and `error-deep` with a small error dot when wrong, naming the exact problem. Android: a white capsule above the field "Use +91 98••• from this phone". Under the field: "or" rule, white "Continue with Google".
- **G4. Enter code.** Board **G2**. Six round cells; fills itself and turns mint with "Verified. Signing you in". After 30s two white capsules: "Send it on WhatsApp", "Call me with the code". Too many tries: the cells turn `stack-1`, a lilac card with the clock "Try again in 12 min". Wrong code: the cells shake once (8px, 0.3s) and clear.
- **TI. Talk instead.** Full moment: the a large in the centre with listening rings in `lilac`, your words appearing below in `body`; on the right half (tablet) or under (phone) the fields fill in as small white cards, each with "you said: 'born March 2001'" in `caption`. Then one confirm flow step per field.
- **G7. Your name.** Board **G3**. The short-name rule shows as a white card under the field: "We'll call you Priya" with a text link "Change". "Mary Ann Joseph" shows two capsules "Mary" / "Mary Ann".
- **BM. Birth month and year.** Board **G4**: two wheels. A flagged device skips this and shows G12.
- **GN. Gender.** Flow step: four white capsules in a column (Woman, Man, Non-binary, Prefer not to say) that fill `lilac` when chosen; a line that it only sets which spaces are offered.
- **G12. Under 13.** Full moment, calm, no red: the a in a white circle with closed eyes (the asleep state), "See you at 13", one line on why, a text link to show a grown-up.
- **G11. A parent says yes: the teen's side.** Board **G11**. After sending: the same screen becomes a waiting card with a live dot "Sent to your parent at 10:12" and "Send again" after 2 minutes; Discover and SOS work meanwhile.
- **PP. The parent's phone.** Board **parent's page**: a web page in Porcelain (same tokens, no bar), the lockup at top, "Opened from a text". After "I agree": a code step, then a full moment "Thank you. Priya can start." Refused: a calm card "Priya will be told you said not now."
- **G10. Your rules.** Detail: each rule a list row; "What does this mean?" opens the answer in place under the row (the card grows with `glide`), text from us. "Ask about this" (when the model is on) opens a small sheet that answers only from the notice. Ink "I agree" docked; the version and time in `caption` under it.
- **G8. Your health.** Flow step: allergies as chips that fill `peach`; the input autocompletes in a white dropdown card; a spelling catch shows as a question chip "Did you mean penicillin?" with Yes / Keep mine. Conditions: one text field "In your words". A preview of the medical ID card builds at the bottom as they type.
- **G9. Medicines and who to call.** Camera pattern for the strips (one after another, a counter capsule "3 strips"); then read back (one card per strip, `warning` "Check this" on unsure fields); then "how you take it" as chips in the doctor's words or "Not sure: ask your doctor"; then contacts as a list card with initials.
- **MD17. Tell us your day.** Flow step: three wheels in turn (wake, lunch, sleep) with a small sun arc at the top that redraws itself as each is set; a white capsule "Use my phone's sleep data".
- **G13–14. ABHA.** Flow steps: two big white cards "Find my ABHA" / "Make my ABHA"; the code step reuses G2's cells; ABHA address suggestions as capsules; the consent request as a Detail card listing hospitals, kinds and the time, ink "Bring them in".
- **HT. Your health, put together.** Detail: one vertical timeline (thin `hairline` line, a pastel bead per item by kind: visit sky, test mint, medicine peach, allergy blush); each item a white card with source and date in `caption` and three small capsules Tick / Fix / Remove; "2 copies, merged" as a `stack-1` pill. Ticked items get the mint check.
- **G15. Connect your apps.** Detail: a list card, one row per kind (steps, sleep, heart rate, blood pressure, glucose) with the apps that have it in `label`, an ink toggle each.
- **AP. What your assistant may do.** Detail: five rows, each with a three-part segmented capsule **Off / Ask first / Allowed** (the chosen part ink); "Ask first" is the default.
- **G16. Notifications.** Flow step: the system ask comes after a preview card of a real notification ("Your 9:00 one. Taken?" with Taken); quiet hours shown as a moon row with the times from MD17.
- **EN. Entering the app.** Transition: the setup's last ink button presses, the screen fades to white, Today's entrance plays (the parts rise in order, then the bar glides up).
- **G17. Today, first time.** The Home pattern with up to three cards in the float stack, each with "Why am I seeing this?"; nothing to show → the stack is not drawn and the greeting says "All set. Nothing needs you yet."
- **G5. Welcome back.** Board **O4**. After Face ID: a count-only capsule "3 new things" fades in under the greeting on Today, never on this screen. Session ended: a calm white banner "You were signed out to keep things safe" and the code flow.
- **G6. Sign in.** The same as G1 and G2, with the headline "Welcome back" and "I'm new here" as the text link.
- **G18. Hospital landing.** Detail: the hospital's name in `title`, an open capsule with a live dot "Open till 8 pm"; today's doctors as a list card, each with the live wait as a range and a `sky` icon circle; ink "Book with them". Signed out: the same, booking goes through sign-up and returns here.
- **G19. I have a token already.** Flow step: the hospital card on top, then six round cells for the token (G2 style, fewer cells); matched → the live queue (V6).
- **V4. Type the hospital code.** Flow step: a single wide capsule input with the code in tabular figures; wrong code → X7's messages.
- **LP. Location permission.** Sheet: a small map preview card with a soft approximate circle, "We use your area, not your exact spot", ink "Allow". Precise is asked later in its own sheet (at the hospital, SOS).
- **CP. Camera permission.** Sheet: a preview card of a strip being read, "Photos stay private", ink "Allow". Refused: the manual way.

## Home and Ask (deep 02)

- **BAR. Bottom bar.** The Porcelain bar: five equal slots, the white orb raised. Badges are a 7px `brand` dot on the icon, only for real items (a doctor's message, a released report, a fam note). The orb's soft ring pulse only while the log has something waiting.
- **TODAY. Today: your daily brief.** Board **1. Porcelain**. The float stack holds the ranked brief (1 of N); each card has "Why am I seeing this?". The rolling line under the greeting cycles the brief in one line each. Nothing left: the stack is replaced by a full moment inside the page, "That's everything for today."
- **DID. What I did for you.** Detail with three sections: "Waiting for your yes" (cards with ink Yes and white Not now), "Done" (list rows with what, for whom, why, Undo as a text button while possible), "Undone or failed" (rows with an `error` pill and the reason). Read only.
- **APPROVE. Approve.** Board **AI4**. Every action that pays, shares or messages ends here.
- **T3. Updates.** Sheet from the bell: threads as list cards (one per visit, prescription or report), the newest line and time; unread threads have the `brand` dot; muted duplicates never show.
- **T4. Search.** Sheet with the search capsule focused; results grouped in list cards (Doctors and hospitals, Your records, Medicines, Discover), each group's icon circle in its pastel. Nothing found: "Nothing for 'derma'. Try 'skin'?" with the suggestion as a capsule.
- **T14. Snap.** Camera pattern. After the edges lock (corner guides turn ink), a white capsule above the shutter: "This is a strip. Continue?" with the kind's icon.
- **T15. Read back.** Detail: the photo as a small rounded card at top; fields as white cards; unsure in `warning`; tap a field to show its crop over the photo. Ink "Looks right" docked; nothing saved before it.
- **T16. Speak instead.** Hold the orb: the orb grows 1.15×, lilac listening rings; words appear in a white bubble above the bar; then the plan card in a sheet.
- **NIGHT. Today at night.** Board **Today at night**.
- **W6. Simple home.** Board **Simple home**.
- **W4–W5. Widgets.** Board **Widgets** and the lock screen board; the live queue as a Live Activity / Live Update.
- **AI2. The Ask sheet.** Board **AI2** (white, not glass). The three suggestions change with the moment (during a visit "Explain my plan", a report just came "When will my report be released?", at night "Can't sleep?", a token tomorrow "When should I leave?").
- **AI3. Ask.** Chat pattern inside the sheet: the assistant's bubbles are white cards; questions from the bank show as capsule answers; a routing answer is a card with the department's icon circle and "here's why" plus a "Book" capsule; quoted doctor content shows the doctor's name with the verified check and a link. No verified answer: a card "No verified answer yet. A doctor can tell you" with Book.
- **AI4. Do it for me.** Board **AI4**; while running, the steps get beads that fill in turn (ink done, a live dot on the current one); a failed step shows `error` and the rest grey out with why.
- **VOICE. Voice mode.** Full moment on white: the a 120px in the centre; listening (lilac rings), thinking (the eyes glance), speaking (a soft scale with the voice); the live transcript in two lines below; a white capsule "Stop" and the SOS strip at the bottom.
- **CAMERA. Camera mode.** Camera pattern with an input capsule over the bottom of the camera ("Ask about this"); answers in a white sheet that rises halfway.
- **TASK. Task in progress.** A live white card (in Today's stack and in DID): the job in one line, the options it compared as small rows with a muted reason, the one it holds with a `lilac` countdown capsule "Held for 9:42", ink "Yes, book it".
- **CALL. Calling the clinic for you.** Detail: a white card with exactly what it will say (in quotes, `body`), "What it will share" as a list; ink "Yes, call". While calling: a full moment with the clinic's name, a live dot "Calling", and the transcript as chat bubbles (the clinic white, the assistant `stack-1`); then the outcome card.
- **AI5. Your automations.** Detail: a list card, each row with the rule's short name, "Last ran 9:05, next 9:00 tomorrow" in `label`, an ink toggle; tap opens Edit.
- **AI6. Make an automation.** Flow step: a big text input; under it the rule in plain words builds as a white card with its parts as capsules (When, Who, Then, Ask first); ink "Make it".
