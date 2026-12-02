# 6b. Find, book, the visit day and Care

Deep layers 03 and 04. Visits and tokens wear `sky`; payments ink; reports `mint`; red only for emergencies.

## Find and book (deep 03)

- **F1. Find care.** Map pattern (Map / List capsule toggle). Over the map: the search capsule and filter capsules (Near me, Open now, Video, Woman doctor); results as white cards that slide up in a sheet; each place a white map pin with a tiny live dot when queues are live. List view: list cards with distance and live wait.
- **F3. Pick a department.** Flow step: "What's it about?" input; emergency words → a full moment on `sos-soft` ("This needs help now", 108 and 112 capsules). Otherwise the matched department as a white card with its icon circle and "why" in its own words; a child is routed with a plain line.
- **F2/F4. The hospital.** Detail: name in `title`, the verified HFR line with a small `sky` check, open capsule; doctors as list rows with "about 20–35 min" (live dot), "Next free" capsule per doctor. No stars, ever.
- **F10. What a package includes.** Detail: two cards side by side "What's in" (mint check bullets) / "What's out" (grey); room, days, price in a `stack-1` card; "Against your insurance" as a list card (room limit, co-pay, waiting period), each value from the policy with its source.
- **F5. Doctor profile.** Detail: the doctor's initial in a large `sky` circle (photo if given), name, qualifications, languages as small capsules, the council link; ink "Next free: today 4:10".
- **F6. Who is this visit for?** Flow step: people as big white capsule rows with initials (You, Ba, Papa…), chosen one ink-ringed; teen note as a `stack-1` card.
- **F7. Confirm and pay.** Detail: the visit card (sky ticket icon, doctor, time), then a list card of the price lines (fee, booking fee, plan benefit in `mint` as minus, insurance OPD, free follow-up), total in `title`; ink "Pay ₹300" with Face ID; "Pay at the desk" white where allowed.
- **X8. Payment didn't go through.** Detail: `error` pill with the reason in plain words, a `lilac` countdown capsule "Slot held 9:12", three capsules: Try again (ink), Another UPI app, Pay at the desk.
- **F8. You're in: token 14.** Full moment: the token number in `display` inside a ticket outline (the ticket icon at 160px, sky print), "Leave by 10:20", live dot "Live on the day"; white capsules "Add to calendar", "Directions". The ticket tilts once on arrival.
- **F9. Book a video consult.** Flow step: slots as capsules; a connection test card first (camera, mic, speed beads that fill mint); in-person only → a card with in-person tokens.
- **F11. Book again.** Sheet from a past visit: the same doctor's card, a `mint` capsule "Free until 14 Dec", slots as capsules.
- **F12. Change or cancel.** Sheet: two big capsules Move / Cancel; Cancel shows the refund line first in a `mint` card ("₹300 back to your UPI in about 1 day"), ink "Cancel visit"; Move shows the next free slots.
- **F13. Refund status.** Detail: a vertical status line (started → sent to your bank → in your account) with beads (ink done, live current, hairline next) and the expected day.
- **F14. Payment history.** Detail: grouped list cards by person, then visit; each row with amount and an invoice capsule; "Export" white capsule with PDF and CSV in a sheet.
- **F15. Insurance.** Camera then read back (T15) of the policy; the policy as a hero card (insurer, number, sum insured, valid till); who's covered as initials; limits as a list card.

## The visit day (deep 04)

- **V1. On the way.** Home-like live screen: the front card is the leave-by ("Leave by 10:20", a route line drawn as a small riso path), "You can leave 20 minutes later" rolls in when the queue slows; lock screen Live Activity.
- **V2. You're at the hospital.** Sheet that rises on arrival: "You're at Rao Clinic" with the hospital pin, ink "Check in".
- **V3. Scan in at the desk.** Camera pattern with a square guide; success → a full moment with the check drawing and "Checked in. Token 14."
- **X7. Wrong QR code.** Sheet with the right place in words and a small map card ("Your token is at Rao Clinic, 2 km away"), Directions.
- **V5. The hospital asks to see your history.** Sheet: "Eye care asks to see" with the suggested kinds as toggle rows (on by suggestion, each switchable), "Ends after your visit" in `caption`, ink "Share", white "Not now".
- **PVQ. Pre-visit questions.** Flow step, one question at a time, white capsule answers (chosen fills ink), a "Skip" text link; the step dots grow as questions follow.
- **DESK. Show this to the desk now.** Full moment on `sos-soft`: the token number big, the flag in plain words in `error-deep` ("Chest pain now"), ink "Call 108" when the bank says so. The screen stays bright.
- **SUM. The summary the doctor sees.** Shown to the patient as "What Dr Mehta will see": a white card with lines, each with a small source capsule; tap a line to see its source.
- **V6. Your place, live.** Home-like live screen: front card "4 ahead", a range "25–40 min", the queue beads (board lock screen), live dot; minutes update with a soft count change (numbers roll).
- **X4. You're running late.** Sheet: "Running late?" the next free slot today and the earliest tomorrow as two capsules; with Allowed, a mint toast "Moved to 11:20. Undo".
- **X5. The doctor is running late.** Sheet before leave-by: "Dr Mehta is about 40 minutes late", three capsules (Leave later, Move my visit, Keep it).
- **X6. Missed your turn.** Card on V6: "You're next after the patient in the room", no penalty the first time; a second miss in 90 days says it kindly.
- **V10. It's your turn.** Full moment: "Room 3, Dr Mehta" in `display`, a soft pulse ring in `sky`; vibration and sound.
- **LQ. The queue on your lock screen.** Board **Lock screen**.
- **V11. You're with the doctor.** Home-like screen: the doctor and room card; a `mint` capsule "Your summary is open on her screen" pops in.
- **SCRIBE. Scribe consent.** Sheet that rises over anything: "Dr Mehta would like her scribe to take notes." two equal capsules Yes (ink) / No (white), "No changes nothing about your care."
- **V12. Your plan, arriving live.** Sheet card: lines slide in one by one as she confirms (each 16px up, fade, 0.5s), a live dot "Dr Mehta is writing".
- **V13. Here's your plan.** Detail with a **white** hero card (not vermilion): each medicine as a row with the pill drawing and the doctor's words, then tests, advice, "Come back straight away if" in an `error` tinted row, the next visit; the signature, council and registration at the foot.
- **EXPLAIN. Explain my plan.** Detail: line by line in plain words, a white play capsule at top for audio (a thin progress line under it).
- **V14. Medicines onto your day's arc.** The sun arc (board Medicines) with new beads dropping onto their moments one by one; unclear words → the bead waits off the arc in a "Check with your doctor" row.
- **V15. Get your medicines.** Detail: pharmacies as list cards ranked (stock capsule "Has all 3" mint or "Missing 1" warning, price with MRP, distance, delivery time); the drafted order card; ink "Order" → Approve.
- **M4. The pharmacy asks to swap.** Sheet: two medicine cards side by side (asked, offered) with salt and strength matched in `mint` capsules, the price of each; two equal capsules Yes / No; "Only you decide."
- **PICKUP. Ready to pick up.** Full moment: a QR in a white card with the 6 characters under it in tabular figures, "Works once, for this order".
- **W9. Delivery on your lock screen.** Lock screen Live Activity: the four-step beads (packed → on the way → near you → handed over), the arrival time; the map only while on the way.
- **V16. The blood test.** Detail: two big cards (At the lab today / At home), slots as capsules; the lab's instructions word for word in a `stack-1` card with the lab's name.
- **V18a. One bill for today.** Detail: one list card (consult, medicines, tests), insurance share as a `mint` minus line, 80D tag as a small grey capsule; total in `title`; ink "Pay once".
- **V18b. Rate your visit.** Sheet: three private questions with capsule answers; "Only shared as a summary of 5 or more"; no stars.
- **V19. Referral.** Detail: "Dr Mehta referred you to Dr Iyer (heart)" card; two actions: Send my records (→ Approve), Book (Dr Iyer's next tokens).
- **V20. All done, go rest.** Full moment: the a resting (eyes closed, slow breathing), "All done. Go rest."
- **V21. Next morning.** Full moment: the doctor's question ("Is the fever down?") and three big capsules Better / Same / Worse; Worse → a card "Dr Mehta will see this" and Care options.
- **CARE. Care home.** Board **Care**: ordered by what needs you.
- **MSG. Messages with your doctor.** Chat pattern with the doctor; three optional prompt capsules above the input (What's happening, Since when, What you tried); red-flag words → the emergency screen first.
- **READY. Getting ready for the follow-up.** Detail: three cards (your doses in the two-week grid of beads, your readings, your saved questions with "Add a question").
- **THREAD. A past visit, as a thread.** Detail: a vertical thread of white cards in time order (token, shared, plan, prescription, tests, reports, bills, messages, check-in), each with its pastel icon.
- **VWAIT. Video waiting room.** Full moment: the camera preview in a rounded card (radius 28) with framing hints as a white capsule ("Move into the light"), the doctor's status with a live dot, "Nothing is recorded".
- **VCALL. In the video call.** Full-bleed video, your preview as a small rounded card, live captions as a white capsule at the bottom, controls as white circles (mic, camera, end in `sos`); the plan arrives as a sheet.
- **MOVE. Move a visit.** Sheet: slots as capsules, ones that fit your calendar first with a small calendar mark.
