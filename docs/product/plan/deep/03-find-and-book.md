# Deep layer 3: find and book care

Under the plan's "Find and book care", 15 screens. Much of this journey is built (find and book rebuilt to the canvas,
2026-12-01); this file says what each screen gains to match the plan, and how.

---

## F1. Find care

**Now:** built. Places near you, sorted by **shortest wait or nearest**:
- the distance is worked out on the phone and never sent
- open now and till when, the fee, the wait right now, doctors in today
- filters
- "never by who pays"
- nobody open → when they open

**Change:**

**A map and a list.** Map choices:
- **Mappls (MapmyIndia)** draws India's borders as Indian law requires.
- **Google Maps** has a free monthly credit.
- **MapLibre with OpenStreetMap** costs nothing to run.

Recommended: Mappls, or MapLibre styled in our paper colours.

**Ranking, in the open,** by:
- **distance**
- **real waiting time right now**: from our live queues (people ahead × that doctor's real pace today) and, for
  hospitals on ApneDoctors OS, from their own queue
- **language and doctor gender you prefer**: from the doctor's profile, gender as on their verified ID
- **price**
- **whether your insurance is accepted**: the hospital is in your insurer's network list (F15)

The person sees how it's sorted and can change it. **Ranking is never paid**, and a test proves no paid field exists
in the score.

**Location:**
- Only an approximate area (a grid of about 1 km) goes to the server to fetch nearby places.
- The exact distance is worked out on the phone, as now.
- No location at all → "Which area?" with a typed place.

**Nobody open:**
- **video** with a doctor online now (F9)
- **the nearest 24-hour emergency room** (SOS's list), always with 108

**Edge cases:**
- F1-01: a symptom that sounds like an emergency typed in the search. 112 or 108 first.
- F1-02: no places in the area yet. Says so, and offers video.
- F1-03: a place with no live queue. Its typical wait, marked "usual, not live".
- F1-04: insurance unknown. The filter asks to add your card (F15).

**Needs:** a map service.

---

## F3. Pick a department

**Now:** built. "Which kind of doctor" in plain words, with doctors in today; "Not sure?" starts with General medicine;
"it isn't a diagnosis"; Call 108 always.

**Change: from your words** ("eye", "skin", "child has fever"):
1. **The emergency screen first.** Words like chest pain, can't breathe, fits or heavy bleeding go to **108 or 112**
   before anything else. Doctors write and approve that list.
2. **Your words are matched to a department.** Common words come from a doctor-reviewed list. Free text goes to a small
   classifier over our 20 kinds of doctor, which may only choose from that list.
3. **It says why**, in the department's own words ("Eye care: for eyes and vision"). It never says what the person might
   have.
4. **A child is routed by age:** under 18 → the children's doctor when one is available, otherwise general medicine,
   said plainly.

**Edge cases:**
- F3-01: two departments fit ("skin rash and fever"). Both are shown, general medicine first.
- F3-02: a mental-health phrase. The crisis screen if it's a crisis; otherwise ApneDoctors Mind and a psychiatrist or
  psychologist.
- F3-03: a teen, a private topic. A woman doctor offered privately, as in her space.

**Needs:** a doctor to approve the word list and the emergency words.

---

## F2/F4. The hospital

**Now:** built. Open status, the wait right now, what's on site, kinds as chips, doctors in today with the shortest wait
first, directions.

**Change:**
- **A predicted wait for each doctor**, as a range ("about 20–35 min"). It's learned from this doctor's real pace
  today (the median minutes per patient over the last few seen) and how often people don't come. It's never earlier
  than the token's own time.
- **Verified place:** the hospital's ABDM facility ID (HFR) shown when it has one.

**Edge cases:**
- F2-01: the doctor hasn't started yet. "Starts at 10"; the wait counts from then.
- F2-02: the doctor paused new bookings (built). "Not taking new tokens today".

---

## F10. What a package includes

**Now:** not built.

**You see:** a package (a cataract operation, a maternity package, a health check) in plain words: **what's in**, **what's
out**, the room, the days, and the price. Then **checked against your insurance cover**:
- the room limit in your policy against this package's room
- co-pay
- waiting periods

All of it comes from what your policy says (F15).

**Rule:** "Your insurer decides". We show the facts side by side and never promise payment. Where the policy limits the
room rent, it says plainly that **you may pay more** if you choose a bigger room. In many Indian policies a dearer room
reduces what's paid for the whole bill.

**Data:** packages are entered by the hospital (Partners or ApneDoctors OS) in a fixed structure of items, each in or out.

**Edge cases:**
- F10-01: the policy isn't on file. "Add your insurance card to check".
- F10-02: the package changed after booking. The booked version is kept and shown.

---

## F5. Doctor profile

**Now:** built. Registration checked, years, today's queue, fee, the free follow-up window, room, no stars and why, 14
days of tokens.

**Change:**
- **Languages** are shown.
- **It finds that doctor's next free slot for you**: one tap on "Next free" jumps to it.
- The registration links to the council's public register where one exists (NMC's Indian Medical Register).

**Edge cases:**
- F5-01: a doctor with no slots in 14 days. "Fully booked till 16 Dec" and Find others like them.

---

## F6. Who is this visit for?

**Now:** built (me, people I manage, add a family member; 18 and over only).

**Change:**
- **It picks the person automatically** when you came from their page (fam or someone you manage).
- **Teen rules:**
  - A teen can book for themselves.
  - A gentle note says a grown-up can come along, and that a doctor may ask for a parent for some visits.
  - The parent sees teen visits only where the teen's sharing rules allow; a private visit stays private.
- **Guardian rules:** a guardian books for a teen (Y5); the teen's private areas stay excluded.

**Edge cases:**
- F6-01: booking for an adult fam member who hasn't shared visits. You can book, and they're told and can see it
  (their visit is theirs).
- F6-02: a child under 13. Booked only by their parent, as someone they manage.

**Said honestly (2026-12-28):** F6-01: booking for an adult with their own account isn't offered (only you and the people you manage); they
book on their own phone. It comes with fam's booking share, after the founder decides it. F6-02 is built (a database
test).

---

## F7. Confirm and pay

**Now:** built without payments. Token, time, be there by, a ₹0 booking fee, pay at the desk.

**Change:**
- **It checks your plan** (Plus or Family benefits, from Plans) and **insurance** (OPD cover, if your policy has it).
- It **applies a free follow-up** if one is due (built).
- It **pays by UPI**, approved with Face ID (APPROVE), then the UPI app's own check.
- Pay at the desk stays an option where the clinic allows it.

**Technology:** Razorpay.
- **One order per booking**, created on our server.
- **UPI intent** opens the person's UPI app.
- The result is confirmed by Razorpay's **webhook**, never by the app alone.
- An **idempotency key**, so a double tap can't make two payments.
- **The slot is held for 10 minutes** while paying.

**Edge cases:**
- F7-01: the app is closed during payment. The webhook finishes the booking; the app shows it when opened.
- F7-02: paid, but the slot was lost (two people at once). Refunded in full at once and told; another slot offered.
- F7-03: a teen paying. Parent's rules (the parent may pay).

**Said honestly (2026-12-28):** F7-01–F7-03 wait for payments (Razorpay); a token is paid at the desk until then.

**Needs:** Razorpay keys and a merchant account (KYC). Our platform fee carries 18% GST; a consultation by a clinic is
exempt. The founder's accountant confirms.

---

## X8. Payment didn't go through

**You see:** **why**, in plain words: you cancelled; the bank declined; the UPI app timed out; not enough balance. Then
what to do: try again, try another UPI app, or pay at the desk. **Your slot is held for 10 minutes**, with a countdown.

**Intelligence:** Razorpay's error codes mapped to plain reasons. **It retries only when that's safe:**
- A payment that is **pending** (status unknown) is **never** retried. It's checked until it settles.
- Only a definite failure offers Try again.

**"You're never charged twice":**
- one order, captured once
- any second payment on the same order is refunded automatically
- if money left your account but the payment failed, the RBI's rule reverses a failed UPI debit by the next working day,
  and we show that date

**Edge cases:**
- X8-01: the hold runs out. "The slot was released", plus the next free ones.
- X8-02: a failure three times. Pay at the desk, if allowed.

---

## F8. You're in: token 14

**Now:** built (the token as a ticket).

**Change:**
- **The visit goes into your calendar**, with permission. The title is private ("Visit, 10:30").
- **A "leave by" reminder** is set from travel time and the predicted wait (V1).
- **The live queue turns on that day** (V6), on the lock screen when push exists.

---

## F9. Book a video consult

**Now:** not built.

**You see:** video slots. **A connection test first** (camera, microphone, and a speed check: "Your connection is good
enough"). If the doctor marked this kind of visit as **in-person only**, it says so and offers in-person tokens.

**Rules (India's Telemedicine Practice Guidelines, 2020):**
- The doctor confirms who you are at the start.
- What can be prescribed on video follows the guidelines' medicine lists, which the doctor's pad enforces.
- Nothing is recorded.

**Technology:** WebRTC through a provider: 100ms (Indian), LiveKit or Agora, with relay servers for poor networks.

**Edge cases:**
- F9-01: the connection drops. Rejoin in one tap; the doctor waits 5 minutes, then it can move to a phone call.
- F9-02: an emergency on the call. The doctor's 112 button gives the patient's location (with consent).

**Needs:** a video provider (paid per minute).

---

## F11. Book again

**Now:** built in part (free follow-ups within the doctor's window).

**Change:** **Book again** on a past visit picks **the same doctor** and shows "**Free until 14 Dec**" when inside the
window. The next free slots are first.

---

## F12. Change or cancel

**Now:** built (move it, cancel, before the visit starts).

**Change:** **the refund is shown before you confirm** ("₹300 back to your UPI in about 1 day"), from the clinic's
cancellation rule, and **the next free slots are offered** when moving.

**Edge cases:**
- F12-01: cancelling within the no-refund window. Says so before the yes.
- F12-02: the doctor cancelled. A full refund, always, and an apology.

---

## F13. Refund status

**You see:** each refund's steps: **started → sent to your bank → in your account**, with the expected day, and the
**reference number** your bank can trace (the UTR for UPI, the ARN for cards).

**Technology:** Razorpay's refund API and webhooks. Expected days by method, from Razorpay's stated times: instant where
available, otherwise 5–7 working days.

**Edge cases:**
- F13-01: a refund failed (a closed account). Says so; asks for another UPI ID.
- F13-02: past the expected day. Show the reference, then help from a person (S6).

---

## F14. Payment history

**You see:** payments grouped **by person and by visit**, each with its invoice. **Export** as a PDF and a CSV, ready for
insurance claims and tax.

**80D, honestly:**
- We tag what **may** count under section 80D: preventive health check-ups (within the ₹5,000 limit), and medical
  expenses for senior citizens without insurance.
- We say "check with your tax adviser".
- We never call everything deductible.

**Invoices:** the hospital's bill is the hospital's own. Our fee has our invoice (with GST).

---

## F15. Insurance

**Now:** not built.

**You see:** **snap your policy card or PDF**. It reads:
- the **insurer** and the TPA
- the **policy number**
- **who's covered** (a family floater lists everyone)
- the **sum insured**
- **valid till**

From the policy schedule, where it's printed: the room limit, co-pay and waiting periods. Each field goes through Read
back (T15).

**Network hospitals** come from the insurer's or TPA's own list, not the card.

**Data:** private; used for F1's filter, F10, F7 and claims (insurance part).

**Edge cases:**
- F15-01: an employer's group policy. The TPA and employee ID.
- F15-02: an expired policy. "Expired on …"; nothing is checked against it.
- F15-03: two policies. Both, and "which first?" when claiming.

**Needs:** the private AI endpoint (Read); insurers' network lists (public on their sites, or through NHCX later).

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| F1 Find care | built | map; ranking by wait, language, gender, price, insurance; video or ER when closed |
| F3 Pick a department | built | from your words, emergency words first |
| F2/F4 The hospital | built | predicted wait per doctor; HFR |
| F10 Package | new | needs hospitals' packages |
| F5 Doctor profile | built | languages, next free, register link |
| F6 Who | built | automatic person, teen notes |
| F7 Confirm and pay | built (desk) | Razorpay UPI with holds and webhooks |
| X8 Payment failed | new | reasons, safe retries |
| F8 You're in | built | calendar, leave by, live queue |
| F9 Video consult | new | needs a video provider |
| F11 Book again | partly | same doctor, free window |
| F12 Change or cancel | built | refund shown first |
| F13 Refund status | new | Razorpay refunds |
| F14 Payment history | new | grouped, export, 80D tagged honestly |
| F15 Insurance | new | read the card and schedule |
