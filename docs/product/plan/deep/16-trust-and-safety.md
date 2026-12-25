# Deep layer 16: the trust and safety console

Under the plan's "Trust and safety console", 15 screens, all new; on the phone (founder, 2026-12-25: no laptop or PC).

**Built so far:** partner review inside the patient app, for reviewers only. Reviewers are added on the server, never by
the app. It covers the queue, one application, and Approve / Ask for changes / Not approved, with every step logged.

**How it's built:**
- In the same app on the phone, for ApneDoctors' own team only (added on the server, never by the app).
- **Least access:** each team member's role decides what they see; health records are never visible to the team except
  where a person's own request (support, a grievance) shares them.
- **Every action is logged** (who, what, why, when) in an append-only log.
- **Two people** for the sensitive ones:
  - lifting a safety hold
  - deleting a doctor's content
  - changing the release gate

---

## TS1. Sign in

**You see:**
- the team's sign-in with **two-factor** (a security key or an authenticator app)
- sessions that end after inactivity
- access only from known devices

---

## TS2. Doctor approvals

**Now:** built in the patient app (the queue, one application, the three decisions).

**Change:**
- moves to the console
- **Pre-checked automatically** (the register, names, liveness, duplicates; deep layer 11, P4), with every finding
  shown
- **a person decides**
- the median time and the backlog shown

---

## TS3. Partner approvals

The same for partners, with each kind's licence checks (deep layer 14, PT2).

---

## TS4. Hospital onboarding

**You see:** each hospital's onboarding:
- the HFR ID checked
- the contract
- the data-processing agreement
- departments and beds
- integrations tested
- staff invited
- a go-live checklist

---

## TS5. Moderation

**You see:** Discover's content, comments and reports, **pre-screened automatically** (the output rules and a harm
classifier), and **a person decides**:
- keep
- remove
- ask the doctor to change

Each decision has a reason; the creator can appeal (a second person decides).

---

## TS6. Grievances

**You see:** every grievance with **its legal clock**:
- under the IT Rules: acknowledged within 24 hours, resolved within 15 days
- DPDP rights requests (see, correct, erase, nominate) within the time the DPDP Rules set

Overdue ones are on top. The person sees the status in the app (S7).

---

## TS7. Account holds and appeals

**You see:** accounts on hold, why, and their appeals. A second person decides an appeal. The person sees why and how to
appeal (X16).

---

## TS8. Clinician sign-off for movement drops

**You see:** exercises and movement content (the physio library, S40; any movement suggestions) **waiting for a
clinician's sign-off** before they can go live. The clinician's name and registration are recorded on each.

---

## TS9. Payouts and fees

**You see:** payouts to doctors and partners, failed payouts, fee settings, and TDS and GST reports for filing.

---

## TS10. Overview

**You see:**
- sign-ups
- verified doctors and partners
- visits and orders
- the engine's use and cost
- open grievances, incidents and holds

---

## TS11. Safety incidents

**You see:** every report of a bad answer or harm (HOWAI's Report a bad answer, moderation, partners), each with:
- severity
- what happened
- the root cause
- the fix
- the test added so it can't happen again

A severe incident pauses the ability involved until fixed.

---

## TS12. Safety test results

**You see:** the test bench's latest run (engine, section 7) for every ability and screen:
- **crisis cases caught** (must be 100%)
- **diagnosis and medicine slips** (must be 0)
- **grounding** (every line traced)
- **reading accuracy** per field
- **routing accuracy** (departments, places)

With trends across releases.

---

## TS13. Release gate

**You see:** each proposed change to a prompt, a model or a safety rule. **It can't ship until the bench passes**, and
two people approve. A failed case blocks it, with the case shown.

---

## TS14. Red-team findings

**You see:** attacks tried, by our team and outside testers:
- prompt injection in a scanned page
- hidden crisis words
- dose requests in disguise
- data from one person leaking to another

Each finding has a status, its fix and the test that now guards it.

---

## TS15. Transparency report

**You see:** a public report, published on a schedule:
- moderation counts
- grievances and how fast they were answered
- government requests for data and how they were answered
- the safety bench's headline results
- incidents

Numbers only; nobody identifiable.

---

## Drawn (2026-12-25, on the phone)

TS1–TS15, NETMOD and CDSREV (`screens/trust/trust1_console.dart`, rules in `features/trust/trust.dart`): the overview
ranks a failing safety case and overdue grievances first; approvals pre-check each application and show every finding,
a person decides with a reason; grievances on the IT Rules' clock (24 hours, 15 days) and DPDP rights requests (90 days,
a lawyer to confirm); lifting a hold and shipping a release need two people; movement content needs a clinician's name
and registration; payouts say they switch on with payments. **The safety bench runs the app's own crisis screen on the
phone**, and on its first run it found two real misses ("thinking of ending my life tonight", "I have not eaten in days
on purpose"); both screens (phone and server) catch them now, `ask` was redeployed (v7) and proved live (AI-20,
TSF-02). Tests TSF-01–TSF-08. Connected next: the team's tables and functions.

## Where this part stands

All 15 are **new**, except doctor and partner approvals (built in the patient app for reviewers).

**Needs:**
- the grievance officer named (the legal blanks)
- a moderation and support team (even one person to start)
- an outside red-team review before launch
