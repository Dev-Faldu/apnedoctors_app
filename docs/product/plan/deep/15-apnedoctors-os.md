# Deep layer 15: ApneDoctors OS, the hospital system

Under the plan's "ApneDoctors OS (hospital, on the phone)", 26 screens, all new (founder, 2026-12-25: on the phone, no laptop or PC).

**What ApneDoctors OS is:** a hospital's whole operation on the phone (a tablet works too), in the same app and on the same backend, so that:
- the patient's queue, plan, arc, bill and claim
- the doctor's pad and scribe
- the partner's lab and pharmacy

are all the same records, live.

**How it's built:**
- **In the same Flutter app, on the phone**, sharing the design system and the engine; staff sign in by phone number, one role each.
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

**Live (2026-12-25, `20261225150000_ambulance_er_ahead`, AE-01–AE-10):** an ApneDoctors ambulance crew leaving for this
hospital picks it by name and writes a short note in their own words, how old and their own minutes; OS15 shows it
coming (`hos_er_ahead`: the service, vehicle, crew's first name, the person's name, when they're due; the note and the
medical ID, if sent, only for doctors, nurses, emergency staff and the admin), **We're ready** (once; the crew and the
person see when) and **They're here** (on the board at the hospital's own level, with the crew's note; the crew's job
closes). OS1 leads with it for the ER.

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

## OS21–OS26 (NEW, 2026-12-25): what hospitals buy CRM and HMS software for

From what the founder shared (LeadSquared's healthcare CRM, Zoho for Healthcare, MocDoc's brochure):
- **OS21 Patient enquiries:** every question (app, call, WhatsApp, desk) with the time it waited and the time to reply;
  follow-ups only to people who asked for them; never ranked by what someone might spend (no "lead scoring" by value).
- **OS22 Consent forms:** the hospital's own form, sent to the patient's phone, signed there; the copy in both records.
- **OS23 Help desk:** complaints acknowledged within a day, answered within the hospital's own days.
- **OS24 Cost estimates:** from the hospital's rate plan per payer (cash, insurer, company, government scheme), a range of
  days; changes only with the patient's yes.
- **OS25 Attendance:** a shift starts by scanning the desk code with the person's own phone (typed works too).
- **OS26 Who looked:** every open of a record kept and shown to the patient.
- Folded into the 20: the intake and output chart (OS6), the bill past its deposit told to the desk and the patient
  (OS13), co-payments and a second policy (OS14), multi-store purchase and goods received (OS11, OS18), end-of-day
  close (OS19), rate plans (OS20). **Never built:** referral payments to doctors ("incentive management"): the NMC's
  professional conduct rules forbid fee-splitting and commissions.

**Built (2026-12-25, drawn on the sample hospital in memory, `MemoryApneDoctorsOsService`):** OS1 command centre (alerts
ranked safety first), Everything by role, asking about the hospital (fixed rules, no model reads a patient), OS2–OS26.
Tests OSF-01–OSF-09. Connected next: its migration, tests and deploy.

## Where this part stands

All 20 screens are **new**.

**Needs:**
- a first hospital as a design partner
- ABDM registration (HFR, health information provider)
- NHCX registration
- an interface engine for machines and existing systems
- telephony and voice for reception
- a NABH consultant to check the forms

## On the server (2026-12-25)

`20261225090000_hospital_os` (deployed): the hospital's team roles by phone, wards and beds, admissions with their
blockers (each cleared by whose it is), vitals with NEWS2 as published, enquiries on the hospital's clock, attendance by
the desk code, and who looked (kept, never changed). Tests HOS-01–HOS-12 in `supabase/tests/test_hospital_os.py`. Not
yet on the server: OT, claims, stores, the pharmacy's registers, billing, consent forms, the help desk, estimates.
