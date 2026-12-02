# Deep layer 15: ApneOS, the hospital system

Under the plan's "ApneOS (hospital, desktop and tablet)", 20 screens, all new.

**What ApneOS is:** a hospital's whole operation on desktop and tablet, on the same backend as the apps, so that:
- the patient's queue, plan, arc, bill and claim
- the doctor's pad and scribe
- the partner's lab and pharmacy

are all the same records, live.

**How it's built:**
- **A web app for desktop and tablet**, sharing the design system and the engine.
- **Each hospital is its own tenant.** Every table carries the hospital and is checked by row-level security on every
  read. Staff roles decide what each person sees.
- **Integrations:** an interface engine for the hospital's existing machines and systems (HL7 v2 and FHIR); ABDM as a
  health information provider (the hospital's HFR ID); NHCX for insurance.
- **Standards:** NABH (India's hospital accreditation). Its required elements (for example a discharge summary's
  contents) are built into the forms, and its quality indicators into Management.
- **Data stays in India** (Mumbai region).

---

## OS1. Command centre

**You see:** **a live picture of the whole hospital**:
- beds (free, occupied, cleaning, expected to free)
- OT (in use, next case, running late)
- OPD (waiting, being seen, the slowest queues)
- ER (patients by triage level, ambulances coming)
- staff on shift against what's needed

Alerts at the top.

**Technology:** Realtime aggregates from every module; nothing typed twice.

---

## OS2. Admissions forecast and the discharge-by-noon board

**Admissions forecast:** expected admissions by day for the next two weeks, from the hospital's own history (day of the
week, season, ER inflow, planned surgeries), as a range.

**Discharge by noon:** everyone expected to go home today, with **each blocker** in its own column:
- the summary not signed
- the bill not final
- the insurance discharge not authorised (IRDAI's 3-hour clock)
- medicines not ready
- transport not arranged

Each blocker shows who owns it.

---

## OS3. Reception

**You see:** tokens and walk-ins in the same token system as the app (deep layer 4), the desk QR, check-ins, and **a
voice agent that answers calls and books**.

**The voice agent:**
- it says it's an AI
- it books, moves and cancels
- it hands over to a person at any time
- it never gives clinical advice
- red-flag words go straight to "Call 108 now" and a person

**Needs:** telephony, a realtime voice model.

---

## OS4. OPD queue balancer

**You see:** suggestions to **move waiting patients between doctors** of the same department when one queue is far
longer. **The patient is asked on their phone** ("Dr Shah can see you in 10 minutes instead of 50. Move?") and the
receiving doctor accepts. Nobody is moved without both.

---

## OS5. Doctor console

The Pro pad and scribe on a desktop (deep layers 11 and 13), with the hospital's ward and order sets.

---

## OS6. Nursing

**You see:**
- each nurse's patients
- vitals charting
- medication rounds (the doctor's orders, ticked as given, with a scan of the patient's band and the medicine)
- **the shift handover drafted from the notes**, in SBAR, checked and signed by the nurse

**Early warning scores** (such as NEWS2, free to use with attribution) are worked out from the vitals as numbers with
their published bands. **The nurse and doctor decide.**

---

## OS7. Beds

**You see:** every bed's state and **when each bed is likely to free up**, from the expected length of stay for the
procedure and today's discharge blockers. Cleaning turnaround tracked. Bed requests from the ER and OT matched to the
next free bed.

---

## OS8. OT scheduler

**You see:** **the day built from case lengths and who's available**:
- each surgeon's own past durations for that procedure
- the anaesthetists, rooms and equipment
- the cleaning times

A constraint solver (OR-Tools) proposes a schedule; **the OT manager approves**. Changes in the day re-plan and show who
is affected.

---

## OS9. Lab desk

The Partners lab (deep layer 14) inside the hospital: samples from wards, the bridge to the machines, critical values to
the ward doctor first.

---

## OS10. Radiology

**You see:** **the worklist ordered by the referring doctor's urgency** (stat, urgent, routine) and each study's clock
against the hospital's turnaround target. The report is dictated (S35), and critical findings go through the chain.

---

## OS11. Hospital pharmacy

**You see:**
- indents from wards, dispensing and returns
- stock with first-expiry-first-out
- **the narcotics register** (NDPS: stock, double-locked, every dose accounted for) and the H1 register, filled from
  dispensing

---

## OS12. Discharge

**You see:** **one checklist** per patient:
- **the summary drafted** from the chart with NABH's elements, signed by the doctor
- **medicines** (to the patient's arc, Y8b)
- **the bill** (final)
- **insurance** (discharge authorisation)
- **transport**

The patient and their fam see the steps (Y7).

---

## OS13. Billing

**You see:**
- packages and itemised bills
- deposits and refunds
- the insurance share split
- GST where it applies (most healthcare services are exempt)

One bill to the patient (V18a).

---

## OS14. Insurance claims

**You see:**
- **cashless approval packs** built from the admission (INS1)
- claims through NHCX
- queries answered

**Claims likely to be rejected are flagged before they're sent**, each with **the reason** (a missing document, a
policy waiting period, a sub-limit, a code mismatch), from fixed rules and the hospital's own past outcomes. Never a
silent score.

---

## OS15. ER board

**You see:**
- patients by triage level and time waiting
- **ambulances on the way, with their summaries** (A2), with the arrival time
- beds free in the ER

Triage uses the hospital's own scale.

---

## OS16. Referrals

**You see:** referrals in and out, each with the patient's consent, the records shared, and the status (booked, seen,
closed).

---

## OS17. Staff and rosters

**You see:**
- shifts, leave and swaps
- **coverage rules set by the hospital** (for example nurses per patient in each unit)
- a roster suggested by a solver for the manager to approve
- registrations and their expiries for every clinician

---

## OS18. Inventory forecast

**You see:** consumables and implants, with demand forecasts from planned surgeries and past use, and reorder drafts for
approval.

---

## OS19. Management

**You see:**
- **revenue** (by department, payer mix, collection days)
- **quality** (NABH's quality indicators: infection rates, returns to OT, mortality, patient feedback summaries)
- **waiting times** (OPD, ER, discharge)

Counts and rates only; no patient details.

---

## OS20. Hospital settings

**You see:**
- departments, beds, rooms and OTs
- roles and people
- tariffs and packages
- integrations (machines, existing systems, ABDM's HFR, NHCX)
- the desk codes

---

## Where this part stands

All 20 screens are **new**.

**Needs:**
- a first hospital as a design partner
- ABDM registration (HFR, health information provider)
- NHCX registration
- an interface engine for machines and existing systems
- telephony and voice for reception
- a NABH consultant to check the forms
