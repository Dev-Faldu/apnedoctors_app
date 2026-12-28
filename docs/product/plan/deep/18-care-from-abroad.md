# Deep layer 18: care in India, from abroad

**The founder, 2026-12-14, word for word:** "Just for foreigners only who wants to take medical care from india are you
getting this … multi bullian dollar idea for our app to make it global and target foreigners to india"

The founder then sent a deep dive on the America → India corridor: market, costs, competitors, money, app, operations,
visa, law, risks and a 90-day test. **Its commercial parts (commission rates, unit economics, acquisition channels, kill
criteria) stay out of this public repository**; the founder keeps the full document. This file holds what the product
needs: who it's for, the screens, the rules that never bend, and what only the founder can decide or provide.

Figures checked by us are linked at the end. Figures from the founder's deep dive that we haven't checked at their source
are marked **to confirm**.

---

## Why it fits ApneDoctors

People abroad don't know which Indian doctor is real or what the trip will really cost, so they go through agents who
take a hidden cut. What we already build answers that: doctors checked at their register (deep 17), places never ranked
by who pays, prices shown up front, records that travel with you, the visit day, the plan, medicines and follow-up. The
abroad path reuses all of it and adds the trip around it.

## One app, two homes (founder, 2026-12-14)

**The founder, word for word:** "make like that when its india then this apnedoctors which we are building when they are
travellig or someone donwlaod outside or anything happens then it will switch to this abord one like mnc does using
location"

**Decided:** one ApneDoctors app with two homes, the way Uber or Airbnb work: one account, and what's local follows you.

- **Home is where you live.** India gets the ApneDoctors we're building (Today, Fam, her space, ABHA, rupees). Another
  country gets the abroad home (AB1–AB16: care in India, the trip, the case manager, dollars). It's chosen once, at the
  first open, and changed any time in your profile.
- **Where you are now changes only what's local:** the emergency numbers, the time zone, and what's near you. Travelling
  never swaps someone's home: an Indian on holiday keeps their medicines, records and her space, and an American who has
  landed in India for surgery stays on their trip (AB12–AB14), not the Indian home.

### How the app knows, without asking for location

At the first open it reads signals that need no permission:
- the phone's region setting;
- its time zone;
- the SIM's country (Android gives it without a permission; iOS stopped giving carrier details in iOS 16);
- the app store's country (StoreKit's storefront on iOS; Play Billing's country on Android);
- the country of the connection, read by our server and never kept with the address.

GPS stays "only when used" (the nearest emergency room), as everywhere in the app.

- **Every signal says India:** the Indian home opens with no question, so sign-up stays under a minute.
- **Any signal says somewhere else:** one question, **"Where do you live?"** (AB0): India, or the country we guessed
  ("United States"), or another. The person's answer wins over every signal.

### Edge cases

| ID | Case | What happens |
|---|---|---|
| AB0-01 | An Indian on holiday abroad | Home stays India. A calm line: "You're in London. In an emergency, call 999." The crisis screen uses the local numbers. |
| AB0-02 | An Indian living abroad (NRI) | They choose their home. Abroad, Fam can still look after parents in India (deep 07). |
| AB0-03 | Someone from abroad downloads while in India | The signals disagree (a US store, a US SIM, but in India), so AB0 asks. Their answer wins. |
| AB0-04 | A VPN, a borrowed phone, or signals that disagree | Never decided by one signal; AB0 asks. |
| AB0-05 | Location refused | Nothing changes: the home never needed GPS. |
| AB0-06 | An emergency anywhere | Help is by where you are now, never by home: 112 and 14416 in India, 911 and 988 in the US, the local number elsewhere, from a country table kept current. |
| AB0-07 | Changing home later | Profile → Where you live. Nothing is deleted. What changes: the home screen, how you prove it's you (Aadhaar or passport), and how you pay. |
| AB0-08 | The time zone changes with medicines due | The app asks once which clock to keep for reminders and never moves a dose by itself; for medicines with set hours, "ask your doctor or pharmacist before you change the times". |

**Said honestly (2026-12-28):** AB0-02 and AB0-07 are built (where you live is the person's answer; changing it
deletes nothing, a database test and ABL-01). AB0-05 holds by construction: no abroad page reads location. AB0-01
("You're in London, call 999") and AB0-08 (which clock to keep) wait for AB0's phone signals; AB0 is asked from Care and
Profile today, and the app keeps India's clock and never moves a dose by itself.

**The website stays the front door abroad:** people find us by search and word of mouth, then download the same app,
which opens on the abroad home.

## What the research says (2025–2026 only)

- **The flow today isn't American.** India counted 5,07,244 foreign arrivals for medical purposes in 2025, about 5.5% of
  all foreign arrivals (Ministry of Tourism, via IBEF). Bangladesh was about two-thirds of them (**to confirm**). The US
  corridor is mostly unbuilt: an opening and a warning.
- **The price gap is real for people who pay themselves.** Insured Americans often pay only a deductible, so the real
  customer is self-pay or underinsured. The deep dive cites the Urban Institute (June 2026): 46% of working-age adults
  had trouble affording care in 2025, and about 29% had family medical debt (**to confirm**).
- **It's crowded.** Facilitators (Vaidam, MediGence, HealthTrip, Lyfboat), global marketplaces (Bookimed and others),
  hospitals' own international desks, and the government's Heal in India single window all list hospitals and prices.
  Listings are not an edge; trust, all-in honesty and follow-up at home are.
- **The make-or-break risks:** reaching people abroad who trust us; care after they fly home (CDC: complications at home
  can be costly and may not be covered; flying soon after major surgery raises the risk of blood clots); and trust at
  every step.
- **The deep dive's recommendation:** a human-led concierge first, the app around it; one procedure, one community, one
  Indian city. Its first wedge: full-mouth dental work for US self-pay patients, Indian-Americans first; then hip and
  knee for the underinsured aged 45–64. Not at launch: heart surgery, cancer care, transplants, anything urgent or
  experimental.
- **English works for this first wedge.** "English only for now" holds; other languages come with other countries.

---

## The rules that never bend (on top of the three plan rules)

1. **We never diagnose and never say who needs surgery.** The doctor's opinion and the treating team's plan say what's
   done. The app carries, phrases and checks; it adds nothing clinical.
2. **Never ranked by who pays.** Every fee we take, from the patient or a hospital, is written on each quote, the same way
   for every hospital, and changes nothing about the order.
3. **The price is written and all-in.** The hospital's package and the whole trip (flights, stay, attendant, our fee) are
   shown separately, with what's included and what isn't. A price can change only when the in-person check changes the
   plan, and nothing changes without the patient's yes.
4. **A video call before the trip is an opinion, not treatment.** The treating decision comes after the team examines the
   patient in India (US state licensure and India's telemedicine rules: a lawyer confirms the wording).
5. **Emergencies go local.** The crisis and emergency screen works by where the person is: in the US, 911 and the 988
   Suicide & Crisis Lifeline; in India, 112 and Tele-MANAS 14416. The app never handles an emergency itself.
6. **No savings or outcome promises.** The calculator shows the person's own sums, never "save 80%" or "best surgeon".
7. **A real person on every case.** A named case manager answers in the app; never medical advice.
8. **Consent for every share** (each hospital, hotel, driver, insurer), a "who looked" list, and data kept to the
   standard US partners will ask for (HIPAA-grade) and India's DPDP Act. Never sold.
9. **Adults only at launch** (proposed; the founder decides).
10. **Recovery time is in the dates.** The trip isn't booked home before the treating team's fit-to-fly note, with the
    10–14 day buffer CDC suggests after major surgery.

---

## The screens (the abroad home, in the same app)

The IDs are new (AB). Each reuses what's built where it can.

| ID | Screen | What you see | What the intelligence does |
|---|---|---|---|
| AB0 | Where do you live? | Asked only when a signal points outside India: India, the country we guessed, or another | Reads the no-permission signals; the answer wins |
| AB1 | Care in India, from abroad | Where you live, what you're coming for in your words, your quote from home | Reads a quote photo into its numbers, as printed |
| AB2 | The real sums | Your home quote vs the hospital's package plus flights, stay, an attendant and our fee; your own sums | Fills flights and stay from your dates; never a savings claim |
| AB3 | Can you travel? | Passport valid 6+ months, 2–4 weeks free, someone to come with you | The hospital's own medical questions are read by a clinician, never judged by the app; a kind no when it doesn't fit |
| AB4 | Your case file | Scans, X-rays, dental scans, your medicines, your doctor's letter; who each one is shared with | Sorts and names each file; asks for what's missing |
| AB5 | Your case manager | A named person, their hours in your time zone, the chat | Drafts replies for the manager; red-flag words go to a clinician at once |
| AB6 | Meet your doctor before you fly | Two skies (your time, theirs), the doctor checked at the register, what they read first, free times in your time | Finds times that suit both; reminds both sides |
| AB7 | Quotes side by side | 2–3 hospitals: the named doctor and credentials, NABH or JCI, the package's inclusions and exclusions, the implant brand, the stay, the complication rule, the whole trip, every fee | Lines the quotes up field by field; never ranks by fee |
| AB8 | Your plan, in writing | The hospital's signed plan; what could change after the in-person check, and that you approve any change | Highlights what differs from the quote |
| AB9 | Pay in steps | Milestones, receipts, refund rules; paying the hospital directly where possible | Tells you before each step is due |
| AB10 | Visa and papers | The hospital's invitation letter, the e-Medical visa, attendants' visas, the passport | A checklist with dates; always "check the official portal", rules change |
| AB11 | Your care pass | The trip, doctor, hospital, plan, dates and price as one pass with a QR for the desk | Keeps it current; one tap to share with family |
| AB12 | Landing | Pickup, the stay near the hospital, a daily check-in | Tells the case manager if a check-in is missed |
| AB13 | In India | The same visit day, token, plan and medicines everyone in India has | Reuses the visit day (deep 04) |
| AB14 | Fit to fly | The treating team's note and the earliest safe date home | Moves the flight reminder to that date |
| AB15 | Records for home | One pack for your doctor at home: the operation note, implant card, imaging, medicines by generic name, in English | Builds the pack from the hospital's records |
| AB16 | Home, your doctor came too | Day N since the procedure, the follow-up path, today's video call, your home doctor has it all; 911 first in an emergency | Schedules follow-ups in your time zone; red flags go to the treating team and the case manager |

**Behind it:** the case manager's console (cases by stage, quote requests and deadlines, checklists) belongs with the
trust and safety console (deep 16); a hospital's international desk (quote requests with a turnaround, visa letters,
the signed plan) belongs in ApneDoctors OS (deep 15).

**Drawn in the app (2026-12-25):** AB0–AB16 in `p5_abroad.dart`, on a sample person and made-up hospitals, with the
three changes below made: the pass shows the package and the whole trip apart, "Written; changes only with your yes.";
AB6 says "an opinion, not treatment"; AB16 shows 911 and 988 first. Not connected yet.

**Drawn so far (2026-12-14):** three concept images (AB6, AB11, AB16) with the real Porcelain kit, sample people only.
Before they're built, three things change: the pass shows the hospital's package and the whole trip separately, with
"written; changes only with your yes" instead of a stamp that promises; AB6 says it's an opinion on video; and AB16
shows 911 first.

---

## When

Per the deep dive: the concierge runs by hand first, and the app is built around the steps that repeated after the first
journeys. In our order, the abroad screens come after the patient app's core (find, book, the visit day, records, a
second opinion), which they reuse.

## Built, part 1 (2026-12-27)

The founder's answers: every treatment; the metros with international flights first, then every hospital possible;
both fees written on each quote; every quote complete with its dates, times and every line. Live on
`20261227160000_abroad_care`: AB0, AB1–AB5, AB7, AB8, AB11 for the person; **OS27**, the hospital's international desk in
ApneDoctors OS (settings, requests, a quote written line by line with versions, the signed plan, a care pass looked up
by its code); **TS16**, the case manager's desk in the trust console. The fees are one setting set by SQL (kept out of
this repository), stamped on every quote, the same for every hospital, never changing the order (quotes in the order
they arrived). Waiting: video (AB6), payments (AB9), part 2 (AB10, AB12–AB16), sign-in for numbers outside India.

## Built, part 2 (2026-12-28)

Live on `20261228120000_abroad_trip` (AB-16–AB-25), all of it only after the person's yes to the plan: **AB10** the
passport name as printed (never its number), its expiry, up to two people coming with them, the e-Medical visa as they
have it, their flights in India's time, and the hospital's invitation letter in its own words for those names, shared
as a PDF; **AB12** who meets them and where they stay in the case manager's words, "I've landed", then one check-in a
day (not okay reaches the case manager at once; crisis words get the numbers first); **AB13** the ordinary visit day;
**AB14** fit to fly written and signed by the treating doctor alone, never before the plan, "I'm home" theirs and asked
first; **AB15** records for home, one pack signed by the treating doctor (the operation note, implants as printed,
images in the hospital's own viewer, medicines by generic name, come back straight away if), shared as a PDF and as
text; **AB16** home again with their country's numbers first and the follow-ups the hospital dated, each marked done by
them. The desk (OS27) writes the letter, fit to fly, the pack and the follow-ups; the case manager (TS16) writes the
landing and sees not okay and missed check-ins first. Still waiting: video (AB6), payments (AB9), sign-in for numbers
outside India, push to the case manager.

## What only the founder can decide

1. **The first wedge:** full-mouth dental for Indian-Americans (the deep dive's pick), or hip and knee.
2. **The first Indian city.** Our sample world is Ahmedabad.
3. **How we're paid,** within rule 2 above.
4. **Adults only at launch.**
5. **Concierge first:** case managers are people, so this has a cost.

## What only the founder can provide

- The registered company (already needed for ABDM).
- A lawyer in India and in the US (telemedicine wording, advertising, privacy, selling travel, referral rules), and the
  NABH facilitator empanelment if hospitals ask for it.
- Insurance: errors and omissions, cyber, and travel cover with medical evacuation for patients.
- Hospital partners in the first city, with written packages.
- Sign-in for numbers outside India (international SMS or WhatsApp, or Apple and Google sign-in), and international
  payments.
- Proving who someone from abroad is: the passport's chip (to research: reading it on a phone and checking its
  signature).
- US follow-up partners: dentists, physiotherapists, doctors.

## Sources

- Ministry of Tourism figures for 2025, via [IBEF](https://www.ibef.org/news/india-records-over-5-lakh-foreign-arrivals-for-medical-purposes-in-2025).
- 2023–2025 totals, via [Times of Oman](https://timesofoman.com//article/175083-over-1811-lakh-foreign-nationals-visited-india-for-medical-tourism-during-2023-25-govt).
- The 2026 slowdown tied to the Iran war, [Arab News](https://www.arabnews.pk/node/2654120).
- The government's push for 10 million a year, [PolicyEdge](https://www.policyedge.in/p/indias-medical-tourism-push-eyes-10-million-foreign-patients-a-year).
- NABH's [facilitator empanelment](https://nabh.co/?p=1651).
- The founder's deep dive (14 Dec 2026): CDC Travelers' Health and Yellow Book 2026, the Urban Institute (June 2026),
  the Indian e-Visa portal and FRRO guidance, PIB's May 2026 backgrounder, and facilitator price comparisons
  (vendor-reported). **To confirm** at each source before the screens are built.
