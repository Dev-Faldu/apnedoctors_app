# 6f. Partners, ApneDoctors OS, the trust console

Deep layers 14 to 16. Partners wear their type's pair (pharmacy pink, lab orange, imaging blue, home care green, ambulance red-soft, blood bank wine, equipment stone, optician teal; values in **Colours for every part**). ApneDoctors OS wears `hospital` blue; the trust console `trust` graphite. Phones use the Home pattern; counter tablets scale components 1.15×; ApneDoctors OS and the console use the Board pattern (no floating motion; entrances and live dots only).

Partner bars: **Today, Orders or Samples or Bookings or Visits (by type), Assistant (orb), Stock or Reports (by type), Money.**

## Partners (deep 14)

**Joining**
- **PT1. What do you run?** Flow step: eight big white capsules, each with its type's icon circle in its fill; "A hospital" → ApneDoctors OS onboarding.
- **PT2. Let's verify you.** Flow step: the licences for that type as cards with a camera capsule; register lookup shows a mint "Found in the register" row; "A person approves" with a live dot.
- **PT3. Your team.** Detail: invite by phone; each person a row with a role capsule (owner, pharmacist, counter, delivery, collector, technician, pathologist, nurse, driver); "Each role sees only its own part" line.

**Pharmacy** (pink)
- **Q1. Welcome.** Board **Partner Today, pharmacy**.
- **Q2. Licences.** Detail: each licence with its expiry; 90 / 30 / 7 days turn the row `warning`; lapsed pauses new orders (a `sos-soft` banner).
- **Q3. Orders.** Detail: orders by promised time; each card with the signed prescription (verify QR capsule), items, substitution allowed or not, pickup or delivery.
- **Q4. An order with a swap.** Sheet: the proposed swap checked (same salt, strength, form as mint capsules); "No substitution" blocks with a grey disabled button and the reason.
- **Q5. Pack and hand over.** Flow: scan batch and expiry (camera), H1 register filled (a mint row), the patient's code check (G2 cells), done.
- **Q6. Stock.** Detail: medicines as rows with a days-left bead bar; "likely to run out in about 4 days" in `warning`; reorder drafts → PAI4.
- **EXPIRY. Expiry radar.** Detail: 90 and 30 day groups; "Return to distributor" drafted with the window's countdown.
- **Q7. Payouts.** As PPAY.

**Lab** (orange)
- **L1. Today.** Board **Partner Today, lab**.
- **L2. Home collection, live.** Map pattern: collectors as initials on the map, visit status as capsules, late ones first.
- **COLROUTE. Collector routes.** Map with each route as a riso line in the collector's colour; ink "Approve routes".
- **L3. Receive tubes.** Camera scan of each tube; a quality row (volume, tube, haemolysed, time since collection); rejected → `warning` "Free re-collection asked".
- **L4. Results from the machines.** Board on the lab computer: results arriving as live rows by machine.
- **QFLAG. Machine quality flags.** Held results in `warning` rows with the rule that held them; a failing QC run holds the machine (machine card greyed with the reason).
- **L5. A critical value.** The front card with `sos-soft` "Critical value", the doctor's name and Call.
- **CHAIN. Critical value chain.** Inside the card: the status line (found → doctor told → acknowledged → patient told by the doctor), red only on the waiting step, the 15-minute escalation shown as the next name.
- **L6. The signed report.** Full moment: the signature, four rows with checks drawing (doctor, patient under the release rule, record, hospital).

**Imaging** (blue)
- **I1. Every machine, every slot.** Board/tablet: columns per machine (ultrasound, X-ray, CT, MRI), slots as white cards, the radiologist on duty.
- **I2. PCPNDT Form F.** Detail: the form filled ahead, signed by the doctor; the baby's sex has no field anywhere.
- **I3. Images and report delivered.** Full moment like L6, with a viewer link row.

**Other partners**
- **HC1. Home care: shifts.** Detail: visits matched to staff (initials) with distance and skill capsules; ink "Confirm".
- **HC2. Home care: the visit note.** Hold to speak; the note's fields fill (vitals as numbers she said); she checks and signs.
- **A1. Ambulance: a request from SOS.** Full moment on `ambulance` fill: the location card, the medical ID if allowed, ink "Accept"; "Never instead of 112 or 108" line.
- **A2. Ambulance: on the way.** Map pattern: the route, the arrival time, "Hospital alerted" mint row.
- **BB1. Blood bank: stock and cross-match.** Detail: groups as tiles (A+, B−…) with units and expiries; cross-match requests as rows.
- **E1. Equipment rentals.** Detail: items as cards (free, out, cleaning) with deposit and return dates; cleaning record row.
- **O1. Optician.** Detail: the glasses prescription card (S42), frames and lenses, ready date, pickup code.

**Shared**
- **B1. Switch between your businesses.** Sheet: businesses as rows with their type badge.
- **B2. Go to ApneDoctors OS.** A row that opens the hospital's ApneDoctors OS.
- **PAI4. Forecast and reorder.** Detail: drafted reorders as cards; ink "Send to distributor" → Approve.
- **PPAY. Payouts.** Detail: per order, fees, GST, TDS, bank, statements (as P11a to P11d).
- **PSET. Settings.** Detail: hours, delivery area (a map card), prices, team, licences, linked accounts.
- **PNOTE. Notifications.** Detail: critical values always on (locked toggle), new orders, licence expiries, stock alerts.

## ApneDoctors OS, the hospital system (deep 15)

Board pattern, `hospital` blue for badges, icon circles and the one line on charts. Desktop first, tablet too.

- **OS1. Command centre.** A grid of white cards: beds (free, occupied, cleaning, expected to free, as tiles), OT (rooms with now and next), OPD (queues as bars, the slowest flagged), ER (triage columns, ambulances with arrival times), staff vs needed; alerts as a strip of `warning` and `sos-soft` cards at the top.
- **OS2. Admissions forecast and discharge by noon.** A forecast range chart (ink line, blue band); the discharge board as a table with one column per blocker, each cell a bead and the owner's initials; IRDAI's 3-hour clock as a capsule.
- **OS3. Reception.** Token queue table, walk-in form, the rotating desk QR card, check-ins; the voice agent's calls as live rows.
- **OS4. OPD queue balancer.** Two queues side by side; a suggestion card ("Move 3 patients to Dr Shah") showing each patient's yes and the doctor's accept as beads.
- **OS5. Doctor console.** The Pro ROOM on desktop with ward and order sets.
- **OS6. Nursing.** Each nurse's patients as rows; vitals charting; medication rounds with band and medicine scan; the SBAR handover draft for signing.
- **OS7. Beds.** A floor plan of bed tiles by state with "likely free at 2 pm"; cleaning timers; requests matched.
- **OS8. OT scheduler.** A timeline per room (cases as blocks sized by predicted length), the proposed schedule in a lilac tint until the manager approves; changes show who's affected.
- **OS9. Lab desk.** The lab's L1 to L6 inside the hospital.
- **OS10. Radiology.** Worklist ordered by urgency with each study's turnaround clock.
- **OS11. Hospital pharmacy.** Indents, dispensing, returns; FEFO stock; the NDPS narcotics register and H1 register as locked tables.
- **OS12. Discharge.** One checklist per patient (summary, medicines, bill, insurance, transport) with beads; what the family sees mirrored (Y7).
- **OS13. Billing.** Packages and itemised bills, deposits, refunds, insurance split, GST where it applies.
- **OS14. Insurance claims.** Cashless packs, NHCX claims, queries with drafted replies.
- **OS15. ER board.** Triage columns with time waiting, ambulances coming with summaries and arrival times, ER beds free.
- **OS16. Referrals.** In and out tables with consent, records shared and status capsules.
- **OS17. Staff and rosters.** A week grid; coverage rules; the solver's roster in lilac until approved; registrations with expiry in `warning` when close.
- **OS18. Inventory forecast.** Consumables and implants with forecast bars and reorder drafts.
- **OS19. Management.** Revenue, NABH quality indicators, waiting times as counts and rates; ink charts with one blue line.
- **OS20. Hospital settings.** Grouped list cards: departments, beds, rooms, OTs, roles, tariffs, integrations, desk codes.

## The trust and safety console (deep 16)

Board pattern, `trust` graphite. Two-person actions show both approvers as small initial circles.

- **TS1. Sign in.** Full moment: the lockup, "Trust console", security key or authenticator code (G2 cells), known devices only.
- **TS2. Doctor approvals.** A queue table; each case a Detail with the pre-check findings as rows (mint pass, `warning` look), the median time and backlog on top; Approve (ink) / Ask to fix / Refuse.
- **TS3. Partner approvals.** The same, with the licences by type.
- **TS4. Hospital onboarding.** Each hospital's go-live checklist with beads (HFR, contract, DPA, departments and beds, integrations, staff, go-live).
- **TS5. Moderation.** The content with the pre-screen result; Keep / Remove / Ask the doctor to change, each with a reason; appeals go to a second person.
- **TS6. Grievances.** A table with legal clocks as capsules (24 h, 15 days, DPDP timelines); overdue on top in `sos-soft`.
- **TS7. Account holds and appeals.** Holds with why; appeals with the second person's decision.
- **TS8. Clinician sign-off for movement drops.** Exercise cards waiting; the clinician's name and registration recorded on sign-off.
- **TS9. Payouts and fees.** Payouts, failures, fee settings, TDS and GST reports.
- **TS10. Overview.** Count cards (sign-ups, verified doctors and partners, visits and orders, engine use and cost, open grievances, incidents, holds).
- **TS11. Safety incidents.** Each incident as a Detail: severity capsule, what happened, root cause, fix, the guarding test; a severe one shows "Ability paused" in `sos-soft`.
- **TS12. Safety test results.** The bench as rows: crisis caught (must be 100%), diagnosis and medicine slips (must be 0), grounding, reading accuracy, routing accuracy; a pass is mint, a fail `error`; trends as small ink lines.
- **TS13. Release gate.** Proposed changes as cards; blocked by a failing case (shown); two approver circles.
- **TS14. Red-team findings.** Findings with status, fix and guarding test.
- **TS15. Transparency report.** A public page in Porcelain: numbers only, sections as white cards.
