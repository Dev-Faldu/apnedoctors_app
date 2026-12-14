# Deep layer 17: real people, real doctors

**The founder, 2026-12-14, word for word:** "if someone is saying its name age or genger or anything which is fake dummy
or problematic you are the one find a way from govt to verify it please and also doctors portal same thing very real and
also every specitily of doctor portal should be diffent okay please"

This file says how the plan meets that request. It covers which government sources prove who someone is, when each check
runs, what it decides, and what only the founder can provide. It runs across getting in (deep 01), the parent's okay
(G11, PP), her space (deep 08), Pro's getting in (deep 11), the specialty tools (deep 12) and Partners (deep 14).

The researched facts were checked on 2026-12-14. Sources are at the end. Where a point couldn't be read at its source,
it is marked **to confirm**.

---

## What the government offers, and what each route needs

| Route | What it proves | What we need | Cost | Usable now? |
|---|---|---|---|---|
| **Aadhaar Secure QR** (the QR on the Aadhaar letter, e-Aadhaar or the mAadhaar app) | Name, birth date (or year), gender and photo, signed by UIDAI; only the last 4 digits of the number | Check UIDAI's signature with its public certificate. UIDAI says offline verification needs **no licence or approval**. We act as an offline verification seeking entity (OVSE) under the 2021 Regulations: consent, purpose and no Aadhaar number kept | Free | **Yes** |
| **Aadhaar paperless offline e-KYC** (the ZIP from myAadhaar with a share code) | The same fields, signed XML | The same as above. Already built for her space (`verify-woman`) | Free | **Yes** (built) |
| **DigiLocker** (one tap, the person's own locker) | The Aadhaar e-KYC fields and issued documents (degree certificates, licences), pulled with consent | Onboarding as a requester through API Setu. Private organisations are eligible; an onboarding committee approves; we need an official domain email and servers in India. Which identity fields a requester receives: **to confirm** in the current spec | Fees not published | After a company and approval |
| **ABHA** (ABDM, G13–G14) | Name, gender and birth date, verified by ABDM from Aadhaar | ABDM integrator onboarding (sandbox, certification, production) | Free | After a company and certification |
| **HPR** (ABDM's Healthcare Professionals Registry) | That a doctor or nurse is registered, their council, qualifications and status | The same ABDM onboarding; its search-doctor and registered-professional APIs | Free | After a company and certification |
| **NMC's National Medical Register** (launched August 2024, Aadhaar-verified, an NMR ID per doctor) | That a doctor is registered with NMC or a state council | A public search page with no official public API. Paid third-party lookups exist (Decentro, Surepass and others): check their terms and how they get the data before using one | Per lookup, if a vendor | A person checks it by hand today (built) |
| **Other councils** | Dentists (DCI), Ayurveda, Unani and Siddha (NCISM), homoeopathy (NCH), nurses (INC and state councils), pharmacists (PCI and state councils), allied professions (NCAHP) | Each council's own register; most have search pages only | Free | A person checks them |

**The DPDP Rules, 2025** were notified on 14 November 2025, and their obligations phase in. Rule 10 (a parent's
verifiable consent) requires checking that the person saying okay is an identifiable adult. The rule allows two ways:
reliable identity and age details we already hold, or details or a virtual token issued by a government-entrusted
entity, such as DigiLocker. Its date in force (reported as 13 May 2027) and its exact wording are **to confirm** against
the Gazette text. A lawyer confirms the method we use.

---

## The rule

1. **On the phone, always:** a clear fake is turned away as it's typed, before any server call.
2. **The government's record settles it.** Name, birth date and gender come from one government source, read once with
   consent. Where that record and what was typed disagree, the record wins for anything a doctor, a parent or the law
   relies on.
3. **We keep the least we can.** We keep the yes, the method and the time, plus the name as the record has it, the birth
   month and year, and the gender letter. One salted fingerprint gives one Aadhaar one account. We never keep the
   Aadhaar number, the file, the address or the photo. A doctor's selfie is the one exception, kept until the decision
   and then deleted (P3d).
4. **Real doctors only.** No one appears to patients as a doctor until the register, their documents, a live selfie
   and a person all agree. The register is checked again on a schedule.
5. **Every specialty gets its own Pro.** The specialty is read from the register, not chosen, and it shapes the whole
   portal.

---

## People

### On the phone (built, G7)

- **G7-02:** digits or emoji: "Use letters for your name."
- **G7-04:** a crisis phrase gets real help and is never shown back.
- **G7-05 (built 2026-12-14):** a stand-in name ("Test User", "Dummy", "asdf", "My Name"), one letter held down
  ("Aaaa") or an abuse word: "Use your real name. It goes on your doctor's papers." Only sure cases are turned away. A
  name that is a real name somewhere (Bar, Randi, Lauda, Dick) is never refused for looking unusual; the record settles
  the rest.
- **Born:** a future date or this year is refused; over 100 asks once.

**The server says the same (waits for the database layer):** `set_basics` refuses the same stand-ins, so an old app or
a direct call can't get past the phone's check.

### ID. Prove it's you (NEW)

**You see:** one Flow step page with one big idea: a card you hold up. "Prove it's you, once" has three ways, the
quickest first:
- **Scan your Aadhaar QR.** The camera opens on a frame. It works on the letter, e-Aadhaar on screen, or mAadhaar.
- **DigiLocker** (when we're onboarded). One tap, and the person says yes in DigiLocker.
- **ABHA** (when we're onboarded). If they already have one, it's found by mobile.

Under them, in mint: "We keep that it's you, your name as it's printed, your birth month and year, and your gender.
Never your Aadhaar number, address or photo."

**Checked:** the a stamps "It's you" on the card. Then the page reads back what the record says: "Priya Rameshbhai
Sharma, born March 2005".

**What it settles:**

| Field | Rule |
|---|---|
| **Name** | The record's name goes on doctors' papers. The short name stays for greetings. If what was typed shares no word with the record: "Your Aadhaar says Priya Rameshbhai Sharma. Doctors will see that." |
| **Age** | The record's birth month and year replace what was typed, and the lock moves to them. If the age band changes, its rules start at once: an adult found to be 15 needs a parent's okay (G11), and under 13 goes to G12. |
| **Gender** | The record's F, M or T. It decides her space (GN; see below). |
| **One person, one account** | A second account with the same Aadhaar is refused: "This Aadhaar already proves another account. Sign in to that one." The grievance officer handles a mistake. |

**When it is asked (the founder decides; recommended first):**
- **(a) Recommended:** before anything reaches a doctor or another person. That means the first booking, a message or
  video with a doctor, medicines, posting in Discover, her space, joining a fam, and a parent's okay. Sign-up stays
  under a minute, and Today shows "Prove it's you" as a card until it's done. Looking around, the emergency card and
  SOS never wait.
- **(b)** At sign-up, for everyone, right after the code.

**Edge cases:**
- **ID-01:** a QR that isn't UIDAI's, or whose signature fails: "That QR isn't from UIDAI. Try the one on your Aadhaar
  letter."
- **ID-02:** an old Aadhaar letter has a QR without a signature (the old, unsigned format). We ask for e-Aadhaar or
  mAadhaar instead.
- **ID-03:** the record's year makes them under 13. Nothing is kept, and the account goes to G12.
- **ID-04:** the record shows T. That person is welcome everywhere they choose; Indian law lets people self-identify.
- **ID-05:** a parent proving a teen's Aadhaar. Refused: everyone proves only themselves. A parent proves they're an
  adult on PP with their own.
- **ID-06:** no Aadhaar, for example an NRI or a foreign national. A passport check waits; until then they can look
  around and use SOS, but can't book.
- **ID-07:** the camera is refused. They get the paperless offline file instead (built).
- **ID-08:** offline. The QR is checked on the phone (the signature is offline by design) and sent when the phone is
  back.

**Technology:** the Secure QR is decompressed and its signature checked against UIDAI's public certificate, on the
phone and again on the server (an edge function beside `verify-woman`). DigiLocker and ABHA go through their OAuth and
consent flows.

### PP. The parent proves they're an adult

The parent's page (PP) adds one step before the code: "Prove you're an adult". The parent scans their own Aadhaar QR,
or uses DigiLocker once we're onboarded. Only "an adult, verified" and the time are kept, as Rule 10 asks. A lawyer
confirms the method.

### GN. Gender, answered

The founder's 2026-12-14 message asks for gender to be verified, so **her space stays behind the check**. That means
the record's F, or T if she chooses, as built on 2026-11-29 with the Aadhaar file and now also by the QR. The plan's
"anyone can turn her space on" is replaced. **To confirm with the founder** in one line.

---

## Doctors: very real

Every step below is already in the plan (P3–P4, deep 11). What changes is that each step now uses a government source.

| Step | What happens |
|---|---|
| **P3 Your registration** | Looked up by number and name. **HPR** when we're onboarded; until then **NMC's register** (or the state council, or the profession's council) is checked by a person, as built, or through a paid lookup if the founder approves one. |
| **P3b Found in the register** | "Is this you?" The register's name must match the doctor's own **Prove it's you** name (the same Aadhaar QR) and the names on the degree and registration certificates. A mismatch goes to a person, never straight through. |
| **P3c Three documents** | The degree and registration certificate, pulled from DigiLocker where issued there, or uploaded and read. Each is compared field by field with the register. |
| **P3d A quick selfie** | A liveness check, matched against the **photo signed by UIDAI in the Aadhaar QR** rather than a photo of an ID card. The selfie is deleted once the decision is made. |
| **P4 Under review** | A person approves (built: the review queue). The same registration is never verified twice (built: `registration_taken`). |
| **Kept true** | The register is checked again every month and before each payout. A suspended or removed registration takes the doctor off patients' screens at once, with a note to them and to the trust console (deep 16). |

**Edge cases:**
- **PV-01:** the register shows a different name, for example after marriage. That goes to a person, with both
  documents.
- **PV-02:** an AYUSH or dental registration trying to sign up as an MBBS doctor. Their Pro is their own council's (P2
  table), and they are never shown as an allopathic doctor.
- **PV-03:** a foreign degree without a licence to practise in India. They are refused, with what NMC requires.
- **PV-04:** a registration suspended after approval. They come off patients' screens the same day.

---

## Every specialty, its own Pro

- **S1 Read from the register.** The degree and every added qualification map to a specialty through a fixed table
  (deep 11). A doctor can't pick a specialty the register doesn't show. Added qualifications add their modules.
- **S2 How do you practise?** OPD, procedures, OT, rounds, video, home.
- **S3 Your Pro, built for you.** Not one portal with a menu, but a Pro that opens on its own home:
  - the ortho surgeon on today's OT list
  - the paediatrician on growth charts and vaccines due
  - the psychiatrist on locked notes
  - the dentist on the tooth chart
  - the gynaecologist on the pregnancy line

  Each specialty also has its own Today cards, its own brief fields, its own pad shortcuts, and its own drawn mark at
  the top. The look stays Pro's indigo, so it's still one product. The 39 sets are in deep 12, and each set becomes its
  own home when Pro is drawn.

---

## Partners

PT2 checks each licence at its source (deep 14):
- a pharmacy's drug licence with the state drug controller
- a lab's clinical establishment registration (NABL where it has it)
- a hospital's HFR entry (ABDM)

The owner proves it's them the same way as a person, and a person approves.

---

## What only the founder can provide

- **A registered company** (for DigiLocker requester onboarding, and for ABDM: ABHA, HPR and HFR).
- **A lawyer** to confirm three things: our use of Aadhaar offline verification as an OVSE (consent wording, what we
  keep), the Rule 10 method for a parent, and how long each record is kept.
- **The timing choice:** (a) at the moments that matter (recommended) or (b) at sign-up.
- **A paid NMC lookup** before HPR, or a person checking by hand (today).
- **One line on her space:** behind the check (this file's reading of the 2026-12-14 message).

## Sources

- UIDAI, [Aadhaar paperless offline e-KYC](https://uidai.gov.in/en/aadhaar-paperless-offline-e-kyc), [offline verification FAQ](https://uidai.gov.in/images/FAQ_OVSE.pdf), [OVSE playbook](https://www.uidai.gov.in/images/OVSE_Playbook.pdf), [Authentication and Offline Verification Regulations, 2021](https://www.uidai.gov.in/images/The_Aadhaar_Authentication_and_Offline_Verifications_Regulations_2021.pdf)
- DigiLocker, [API Setu partners](https://apisetu.gov.in/digilocker), [partner onboarding SOP](https://cf-media.api-setu.in/resources/Partners-SOP.pdf), [onboarding FAQ](https://www.digilocker.gov.in/assets/FAQ%20DL%20EL_onboarding.pdf)
- DPDP Rules, 2025, [PIB backgrounder](https://pib.gov.in/PressReleasePage.aspx?PRID=2190655), [DSCI insight brief](https://www.dsci.in/files/content/knowledge-centre/2025/Insight-Brief-on-DPDP-Rules.pdf)
- ABDM, [HIP/HIU guidelines (HPR enrolment and APIs)](https://abdm.gov.in:8081/uploads/HIP_HIU_Guidelines_f85df336ec.pdf), [HPR pathways](https://abdm.gov.in:8081/uploads/HPR_Pathways_a9031eb744.pdf), [developer forum: HPR APIs in the sandbox](https://devforum.abdm.gov.in/t/hpr-testcases-after-registration/8263)
- NMC's register, [Telangana Today on the NMR's launch](https://telanganatoday.com/nmc-begins-registration-of-doctors-eligible-to-practise-in-india); paid lookups, for example [Decentro](https://decentro.tech/api-hub/nmc-verification-api) and [Surepass](https://surepass.io/nmc-verification-api/)
