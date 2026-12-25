# The deep layer: every screen in depth

The founder's plan ([`../every-screen.md`](../every-screen.md)) is the top layer: 412 screens across five apps and the
intelligence in each. These files are the layer under it. For every screen they give:
- what the code does now
- every state you see
- what the intelligence does, and what it never does
- the technology
- the data, and who sees it
- the edge cases, with IDs
- how we prove it's done
- what only the founder can provide

| File | Covers |
|---|---|
| [`00-the-engine.md`](00-the-engine.md) | The one intelligence engine under every screen: read, listen, write, find and rank, do, watch; the safety layer; permissions; memory; the log; models and data; the test bench; offline |
| [`01-getting-in.md`](01-getting-in.md) | Patient 1: the launch router, opening and sign-up, coming back and links (31) |
| [`02-home-and-ask.md`](02-home-and-ask.md) | Patient 1: home and Ask (21) |
| [`03-find-and-book.md`](03-find-and-book.md) | Patient 2: find and book care (15) |
| [`04-visit-day-and-care.md`](04-visit-day-and-care.md) | Patient 2: the visit day and the Care tab (37) |
| [`05-medicines.md`](05-medicines.md) | Patient 3: medicines on the sun arc (19) |
| [`06-tests-and-records.md`](06-tests-and-records.md) | Patient 3: tests and records (27) |
| [`07-fam.md`](07-fam.md) | Patient 3: Fam (17) |
| [`08-her-space.md`](08-her-space.md) | Patient 3: her space, on her phone (15) |
| [`09-sos-insurance-mind-companion.md`](09-sos-insurance-mind-companion.md) | Patient 4: SOS, insurance, ApneDoctors Mind, the organ companion (21) |
| [`10-discover-profile-plans-system.md`](10-discover-profile-plans-system.md) | Patient 4: Discover, profile, plans, system (43) |
| [`11-pro-getting-in-and-the-day.md`](11-pro-getting-in-and-the-day.md) | Pro: getting in and the day (24) |
| [`12-pro-specialty-tools.md`](12-pro-specialty-tools.md) | Pro: 39 specialty tool sets |
| [`13-pro-pad-studio-money-assistant.md`](13-pro-pad-studio-money-assistant.md) | Pro: pad, studio, money, assistant, account (37) |
| [`14-partners.md`](14-partners.md) | The Partners app (36) |
| [`15-apnedoctors-os.md`](15-apnedoctors-os.md) | ApneDoctors OS, the hospital system (20) |
| [`16-trust-and-safety.md`](16-trust-and-safety.md) | The trust and safety console (15) |
| [`17-real-people-real-doctors.md`](17-real-people-real-doctors.md) | Real people, real doctors: names, ages and genders proved from a government source, doctors checked at their register, every specialty its own Pro (founder, 2026-12-14) |
| [`18-care-from-abroad.md`](18-care-from-abroad.md) | Care in India, from abroad: people from other countries find a verified doctor, an all-in written price and the whole trip, and the same doctor follows them home; one app with two homes, picked by where you live (AB0–AB16; founder, 2026-12-14) |
| [`19-the-agent.md`](19-the-agent.md) | **The agent: the whole app as one AI agent, like Claude Duet, in depth** (founder, 2026-12-16): its anatomy, the world model, every signal, open loops, ranking, the interruption budget, every skill, jobs that run while you're away, agents talking to agents, surfaces, care threads, memory, risk tiers and the yes, safety, Pro and partners, a day hour by hour, how it's built, what needs a paid model, measures, AG-01–AG-20 |
| [`20-network-machines-ai.md`](20-network-machines-ai.md) | **The network, the machines and the doctors' AI** (founder, 2026-12-23): the founder's answers, who can reach whom and every step of each change, the doctor network (NET1–NET8), referrals for patients (REFYES, REF), devices (DEV), machines and the bridge (MC1–MC3, LM1, LM2, IM1, BR1), decision support for verified doctors (CDS1), plans and AI tiers, NETMOD and CDSREV |

---

## Decisions only the founder can make (they change code already built)

1. **Her space:** the plan says it runs on her phone and anyone can turn it on with its own lock. What's built keeps it
   on our server, women-only with an Aadhaar check (founder, 2026-11-29). Which one?
2. **Setup's length:** the plan puts your health, snapping your strips, your day, ABHA, connecting apps and what your
   assistant may do inside sign-up. Each can be skipped. Confirm.
3. **ApneDoctors Mind:** what's built (check-ins, the journal, breathing, talk to someone) goes beyond the plan's "coming soon".
   We read "coming soon" as therapy sessions. Confirm.
4. **The organ companion:** the organs as painted characters with faces, or monoline marks (the newest icon rule says no
   faces)?
5. **Prices:** Plus, Family and Pro, still proposed.

---

## What only the founder can provide

| What | For |
|---|---|
| **A private paid AI endpoint** (and a private speech endpoint) | every read, listen and write screen; the scribe |
| An SMS provider on DLT, WhatsApp Business, voice OTP; Google keys | real sign-in |
| Firebase and APNs; an Apple developer account; Google Play | push, the lock screen, widgets, the stores, plans |
| A domain | links, posters, forwarding addresses, the parent's page |
| Razorpay with Route (KYC) | paying, refunds, one bill, payouts |
| A map and routes service | the map, leave by, collector routes |
| A licensed drug database | allergy alerts, swaps, generic first, medicine info, interactions |
| A video provider; video hosting and streaming | video consults, Discover, Studio |
| Telephony and a realtime voice model | calling a clinic, reception, Ba's voice call, masked calls |
| An eSign provider; a liveness and face-match provider | signed prescriptions; doctor checks |
| **A registered company** | ABDM (ABHA, HPR, HFR, records), NHCX (insurance) |
| Partners | pharmacies, labs, imaging, hospitals, home care, ambulances |
| **People** | a lawyer (DPDP, the parent check, scribe consent, calling rules, data abroad); a gynaecologist; a psychiatrist or psychologist; a paediatrician; doctors for the question bank, department words and each specialty tool; physiotherapists for the exercise library; a NABH consultant; a CDSCO regulatory check; an accountant (GST, TDS); outside red-teamers; a support and moderation person |

---

## Build order

The plan's flow order, in sprints of 15–30 screens. Each sprint ends with tests, goldens at 360×640 and 390×844
(100% and 200% text), an installable Android build for the founder, and the founder's look.

1. **Foundations:**
   - the engine's safety, permission, log and memory changes
   - an offline store on the phone
   - an Android build in CI on every push
2. **Patient Part 1** (needs nothing outside):
   - the router wired
   - the 1-second splash
   - specific number problems
   - the short name
   - setup additions
   - Today's first time
   - sign in after the code
   - hospital codes
   - permissions pages
3. **Home and Ask:**
   - the ranked brief
   - What I did, Approve
   - threads
   - one search
   - night
   - simple home
   - multi-step Do
   - make an automation
4. **Then on, in the plan's order:** find and book, the visit day, Care, medicines, records, fam, her space, SOS, the
   rest of Part 4. Then Pro, Partners, ApneDoctors OS and the console.

Screens that need something from the founder are built fully and say what they're waiting for. They switch on when it
arrives.
