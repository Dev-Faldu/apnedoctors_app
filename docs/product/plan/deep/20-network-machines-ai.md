# 20. The network, the machines and the doctors' AI (founder, 2026-12-23)

The founder's words, as sent:

> 1. all the permutations combinations possible in between all th
> 2. Find how data will come from all the docotrs portal like though machines how will gou connext and all
> 3. Every possible screens and elements and components should be there in pro screens nothing should be left
> 4. If some machines are there find the most possible way to get all the data from wvery machine directly find it
>    anyhow thats why its called ai and automations apnedoctors
> 5. Cause i saw what you build in every personal screens is just i guess 1%
> 6. Also i have doubt that everythign is not coneect dtafbase backend with the frontend and every screens eunning
>    respecitvetyly in there own manner and connected to pateints sode of portal what yoh think talk to me be very very
>    very genuine and honest
> 7. All the pro once can form grps or dm make conversational so that if one patient have some diffent problem then
>    they can reach out directly to this doctor give something to doctors pro so that tjey can transfer and all
>    everythign thats happened in a hospotal
> 8. Whole indian doctors connected
> 9. Whole patents connected to each doctors
> 10. Patients cannot talk to other patients okay privacy reasons
> 11. Add ai so that for pro once is bestttttt for them to do anything and they trust ai more than thwmself like make
>     ai that strong that no one can beat that and if someone takes ai for subropron bases use normal ai which we will
>     build for normal pro users and normal patients side while they can take subrpipn based on api or a plan of
>     claude for advanced algorthims in healthcare gotit first talk to me okay on this all topics
> 12. And finaih pateints side accoudnly to this pro i want fome app now like really complelt we can makr it dint worry

Then: "Do you ahve any questions on entire things then ask me here cause from this point you will be doing completely
whole app at once".

## 0. Decided (the founder's answers, 2026-12-23)

| Question | Answer |
|---|---|
| Deploy a migration or server function without asking each time? | **Yes, once its tests pass.** Said in the update. |
| Which apps in this run? | **All five together:** patient, Pro, Partners, ApneDoctors OS, the trust console. |
| The assistant's model | **NVIDIA's trial for now.** Before real patients: a private paid endpoint (Claude's API proposed). |
| May the AI suggest a diagnosis or a medicine to a verified doctor? | **Yes, for verified doctors only,** with sources; the doctor decides. Never to patients. A lawyer and a doctors' panel before launch (section 4). |
| Fam | **Stays exactly as it is** ("its fucking most amazing feature for genz"). |
| Who joins the network | **Everyone verified:** doctors, pharmacists, lab staff, nurses and hospital desks, each seeing only their role's part. |
| Machines | **Built against standard simulators now;** live with the first lab or clinic the founder brings. |
| Plans | **Built at the proposed prices:** Free; Plus ₹99/month (₹999/year); Family ₹199/month (₹1,999/year, up to 5); Pro ₹499/month (₹4,990/year), each with a 7-day trial. Paying says "switches on soon" until Razorpay. |
| Dec 31 | **A closed test in one city** with real doctors and patients; the public release in January. |
| The company | **Being registered.** ABDM, DigiLocker, Razorpay and a Play company account follow it. |
| Signing in | **Both:** Google first (keys from the founder), SMS once DLT is approved. |

Rules that don't move: patients never talk to other patients; nothing about a patient moves between people without the
patient's yes (or the law's, in an emergency); the crisis screen first; no made-up numbers.

## 1. Who can reach whom (the map behind "every combination")

Every permutation can't be tested; every pair and every step can. The people:

- **P** a patient; **M** someone a patient manages (a child, Ba); **F** fam (someone with their own account who shares
  by choice)
- **D** a verified doctor; **Ph** a verified pharmacist; **L** verified lab staff; **N** a verified nurse or hospital
  desk; **R** a reviewer at ApneDoctors (the trust console)
- **A** the agent (yours, the clinic's, the doctor's, the lab's)

| From → to | Channel | Needs | Never |
|---|---|---|---|
| P → P | none | | **Never, in any form** (no messages, no groups, no comments, no anonymous replies) |
| P → F | Fam: shares of fixed kinds (appointments, today's doses, reports, I'm okay) | F's own yes on their phone; P stops any time | free text, a look that isn't logged |
| P → M | acting for them, through you | P manages M (adult manages a child or an elder) | M's private space |
| P → D | booking; the visit; the follow-up thread | a booking or a visit with that doctor; inside the doctor's window | cold messages to a doctor never seen; red-flag words get 112 first, never a wait |
| D → P | the plan; the follow-up thread; a referral's yes card | the visit | marketing |
| D → D | messages, groups, a case, a referral, a transfer | both verified | a patient's identity without the patient's yes (a referral) or de-identification (a case) |
| D → Ph | the prescription and its thread | the signed prescription | a change to a dose by anyone but the doctor |
| D → L | the lab order and its thread; a critical value back | the order | results released before the lab signs |
| N ↔ D | handover, internal consults, transfers | same hospital, or a transfer accepted | |
| Ph, L, N ↔ each other | the order's thread; the network | verified | patient identity outside an order |
| R → anyone | holds, approvals, grievances | a logged reason | reading health records (reviewers see documents and reports about conduct, never care) |
| A → A | typed messages (deep 19, agents talking to agents) | each side's people keep their yes | acting on words inside a paper (papers are data) |

**The steps of each thing that changes** (each with a test for every step and every wrong step):

- **Referral:** draft → waiting for the patient → (yes) waiting for the doctor → accepted with times → booked → seen →
  letter back. Off paths: not now (patient), declined with a reason (doctor), 7 days without an answer (expired, both
  told), withdrawn by the referring doctor before acceptance, the receiving doctor suspended (refused at the server).
- **Transfer of care:** asked (with the ISBAR handover) → bed offered → accepted → on the way → arrived → handed over.
  Off paths: declined, no bed, patient or family says no, the patient worse on the way (the receiving ER told first).
- **Message:** sent → delivered → read; a message about a patient is part of the record and is kept, never deleted on a
  whim (hidden from view by its sender only).
- **Group:** made → invited → joined → left or removed (by its makers); a group about a hospital is limited to that
  hospital's verified staff.
- **Lab result from a machine:** received → mapped → held if it jumps from the last value → signed by the lab →
  released to the doctor who asked and the patient (a critical value reaches the doctor first, with the 15-minute
  chain).

Journeys that cross every app: P books → D sees P → D refers to D2 → P says yes → D2 accepts and P books → D2 orders a
test → L's machine runs it → the result reaches D2 and P → D2's letter back reaches D. Tested end to end against the
stand-ins and, once deployed, on the live project with the test numbers.

## 2. The new screens

### Pro: the network

**NET1 The network.** Everyone verified, one search: name, specialty, city, hospital, kind (doctor, pharmacist, lab,
nurse, desk). Each person's card: their registration (council and number, or licence), where they work, what they
take (referrals open, video, home visits), "Message" and, for a doctor, "Refer a patient". States: loading (skeleton),
nobody yet in this city (said so, with Invite), offline (last read), the person suspended (not shown). Intelligence:
ranks by what you're doing (a patient open on the pad → the right specialty near the patient's area first), never by
who pays. Edge cases: NET-01 a non-verified account never appears and can't be messaged; NET-02 a doctor suspended at
their register leaves the network that day.

**NET2 Messages.** One thread per pair. Text, a photo or a paper with a patient's identity only inside a referral or a
transfer thread; elsewhere the composer warns before sending a name, a number or a face ("This looks like a patient's
name. Share it through a referral, or remove it.") Read marks. The agent drafts a reply only when asked, never for
anything that reads like an emergency. Edge cases: NET-03 a message with a patient's name outside a referral is
stopped on the phone and at the server; NET-04 the other person leaves the network: the thread stays read-only.

**NET3 Groups.** By specialty, city, hospital or one case. Made by anyone verified; makers add and remove. A hospital's
group admits only that hospital's verified staff. Edge cases: NET-05 a pharmacist can't see a doctors-only group;
NET-06 removing someone removes them from every future message, not the past.

**NET4 A case to discuss.** The doctor picks what to share (the visit, a report, images); the AI removes the name,
numbers, dates of birth, faces and addresses and shows what it removed; the doctor checks and sends to a person or a
group. Edge case: NET-07 nothing is sent until the doctor has looked at the removed version.

**NET5 Refer a patient.** Why, in the doctor's words; to whom (from NET1, or a kind of doctor near the patient); what to
share (nothing ticked); urgent or not. Sends the patient a yes card (REFYES). Edge cases: NET-08 nothing reaches the
other doctor before the patient's yes; NET-09 a teen's referral asks their parent too where the law needs it; NET-10
an urgent referral still waits for the yes, and says "If it can't wait, call 108".

**NET6 Referrals.** In and out, by where each stands (section 1). Accept with times from your own tokens; decline with
a reason; the letter back drafted from the visit for the doctor to sign. Edge case: NET-11 a referral not answered in 7
days expires and both are told.

**NET7 Transfer of care.** Ward to ward or hospital to hospital: the ISBAR handover drafted from the chart (the doctor
edits and signs), a bed asked of the receiving side, the ambulance, accepted, on the way, arrived. Edge cases: NET-12
the family's yes is recorded (or the emergency the law allows); NET-13 a transfer accepted with no bed is refused.

**NET8 Shift handover.** Nurses and doctors: drafted from the shift's notes, read and acknowledged by the next person;
anything not acknowledged in 30 minutes goes to the in-charge. Edge case: NET-14 an acknowledged handover can't be
edited, only added to.

### Patient: referrals

**REFYES A doctor wants to refer you.** Who (their registration), why in their words, exactly what goes, to whom;
Yes / Not now; "Saying no never changes your care with Dr Mehta." Edge case: NET-15 the yes covers only what was shown;
anything more asks again.

**REF Your referral.** Where it stands; the times offered; Book (F7 with the referral attached); the letter back when
signed. Edge case: NET-16 a referral names the doctor (their register entry), never their account: a card from NET1
carries both, and an account id sent as the doctor is refused, never sent somewhere else (found while building,
2026-12-23; migration `20261223110000_network_doctor_id`).

### Pro and patient: machines

**MC1 Your machines.** Every device in the clinic or ward the bridge found: kind, maker, model, how it talks (ASTM,
HL7, DICOM, a file, Bluetooth), last reading, healthy or not heard from. **MC2 A reading arrives.** From the ECG,
autorefractor, spirometer, audiometer, glucometer or BP machine onto the patient's page and the right specialty tool,
marked with the machine and the time, never changed. **MC3 Connect a machine.** Step by step: the bridge plugged in,
pick the machine from those found, a test reading, confirmed once by a person.

**DEV Your devices (patient).** A home BP cuff, glucometer, oximeter, scale or thermometer over standard Bluetooth
(Blood Pressure 0x1810, Glucose 0x1808, Pulse Oximeter 0x1822, Weight Scale 0x181D, Health Thermometer 0x1809), or
through Health Connect and Apple Health; readings saved as measured to M9, never judged.

### Partners and ApneDoctors OS: machines

**LM1 Lab machines.** Each analyser: connected, last result, its test codes mapped to LOINC (a person confirms each
mapping once). **LM2 A result held.** A value that jumps sharply from the patient's last is held for a person (the
plan's machine quality flags). **IM1 Imaging node.** The DICOM receiver: studies in, matched to the order, the
radiologist's worklist. **BR1 The bridge (ApneDoctors OS).** Every bridge box in the hospital, its machines, its health,
updates.

### Pro: the AI

**CDS1 Ask the evidence.** Verified doctors only. The doctor asks, with what the patient shared; the answer is a list
of things to consider, each with its source (the guideline or reference and its section); "consider", never "is";
never fills a dose into the pad; never shown to the patient; every answer logged; the doctor marks it useful or wrong.
Edge cases: CDS-01 a non-doctor account is refused at the server; CDS-02 an answer without a source for every line is
not shown; CDS-03 a dose typed by the AI is never copied into a prescription (the doctor types it); CDS-04 crisis words
in the doctor's question still get the patient-safety lines.

**AIPLAN The assistant's plan (Pro).** What the basic assistant does for every doctor, what the advanced one adds on the
Pro plan (whole-history reading, the scribe), and its fair use.

### Trust console

**NETMOD The network's reports.** Messages and groups reported by their members: a person decides (warn, hide, hold).
**CDSREV The doctors' AI review.** The panel's sign-off of every prompt and source set, the useful and wrong marks,
and the release gate (no change ships until it passes).

## 3. The bridge (how data comes from every machine)

Machines don't talk to the internet. A small program, **the bridge**, runs on a box at the lab, clinic or hospital (a
Raspberry Pi class computer or the lab's Windows PC) and speaks each machine's own language:

| Machine | Language | The bridge |
|---|---|---|
| Lab analysers | ASTM (CLSI LIS1-A framing, LIS2-A2 records) over serial or TCP; or HL7 v2 over MLLP | listens, answers each frame, reads results; can send orders down (host query) so nobody retypes |
| Imaging (X-ray, CT, MRI, ultrasound, dental) | DICOM (a C-STORE receiver), or the hospital's PACS by DICOMweb | receives studies, stores them privately, links them to the order |
| Clinic devices (ECG, autorefractor, spirometer, audiometer) | a file (PDF, XML, SCP-ECG), a serial line, or only paper | watches a folder or a port; paper goes through the camera |
| ICU monitors, ventilators, pumps | the maker's gateway (HL7 v2) | later, with each hospital's IT |
| Other hospitals' software | FHIR R4; ABDM (HIE-CM, NRCeS profiles) | once ApneDoctors is a registered, certified company |

Each reading goes to the server signed by the bridge's own key (an edge function checks it), lands as "from the
machine", is mapped to LOINC by the table a person confirmed, held if it jumps, and is released only when the lab
signs. "Anyhow" has one limit, and it stays: only with the lab's or hospital's permission and through the machine's
own interface; never around a maker's lock (the IT Act, and medical device rules).

Built now: the bridge in Python (`bridge/`: ASTM, HL7 MLLP and a DICOM receiver), tested against simulators of each;
the `bridge-ingest` function; LM1, LM2, MC1–MC3, IM1, BR1. Live with the first lab the founder brings (which machines
they have decides the first mapping tables).

**Built (2026-12-24):** the bridge in Python (`bridge/`, MC-01–MC-13 against an ASTM analyser, an HL7 sender and a
CT room, all simulated); `20261224120000_machines` (deployed, MA-01–MA-08); `bridge-ingest` (MC-13–MC-19; deployed
2026-12-24 and proved live); MC1–MC3 live in Pro, with LM1's code mapping and LM2's hold inside MC2 for a doctor's own
machines. The hold line is always the person's own (deep 12's rule); nothing is held by ours. Results stay with the
machine's owner until lab orders exist. IM1, BR1 and the lab's LM1/LM2 come with Partners and ApneDoctors OS; DEV with a
phone build that has Bluetooth.

## 4. The doctors' AI (decision support), and why it's careful

The founder allowed suggestions for verified doctors. What that means in the code:

- Only an account the server knows as a verified doctor (`my_doctor` approved, active) can call it; the patient side
  never shows a suggestion, a condition name or a medicine from the AI.
- Every line has a source from a fixed set the doctors' panel approved; no source, no line.
- It suggests what to consider; the doctor decides, types any dose and signs. The pad never takes a line from the AI
  without the doctor checking it, and never a dose.
- Every answer is logged with the question, the sources and the doctor's mark.
- **Before launch:** software that suggests a diagnosis or treatment is treated as a medical device in India (the
  Medical Devices Rules, 2017); a lawyer confirms its class and licence, and a doctors' panel signs off the prompts and
  sources. Until then it runs only with test accounts. It runs on NVIDIA's trial while building; real patients' data
  waits for a private endpoint.
- Drug interactions and allergy families come from a licensed drug database (the founder's choice of vendor), never
  the AI; until it's licensed they say "switches on soon".

## 5. Plans and the assistant's tiers

- **Free:** every care and safety feature; the basic assistant.
- **Plus ₹99/month or ₹999/year; Family ₹199/month or ₹1,999/year (up to 5):** the assistant's longer memory and
  record questions; everything for the people you manage.
- **Pro ₹499/month or ₹4,990/year (doctors):** 0% platform fee (5% on free), next-day payouts, own booking link and desk
  QR, the scribe and whole-history reading, unlimited templates, full insights.
- 7-day free trial each. Search ranking, badges and reviews are never for sale. Care and safety are free on every plan.
- Paying switches on with Razorpay; until then each plan says so and nothing is charged.

## 6. Done when

- Every screen above is drawn with every state, at both sizes, 100% and 200% text, day and night, and passes the
  monkey and the smoothness checks.
- Every server rule above has a database test (NET-, MC-, CDS- IDs) and a live check where it changes what the public
  can do.
- The cross-app journey in section 1 passes against the stand-ins and, after deploy, live on the test numbers.

## 7. Only the founder can provide

A lab or clinic to pilot the bridge (and which machines it has); a licensed drug database; a lawyer for the doctors' AI
and the network's terms; a doctors' panel; Google sign-in keys; an SMS sender on DLT; Razorpay; the company's
registration (ABDM, DigiLocker); a private AI endpoint before real patients.
