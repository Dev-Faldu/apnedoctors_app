# ApneDoctors: Indian law and the stores, checked (28 December 2026)

**Not legal advice.** This register was written by an AI assistant from the laws' own text and published summaries, for a
founder who can't yet pay a lawyer. Nobody can promise that no authority will ever act: what this does is make the app
follow every written rule we could find, say plainly where it doesn't yet, and name what only a lawyer, a doctor or the
founder can settle. Laws change; check the dates below before relying on any line.

Who runs it today: **Dev Faldu, an individual, Rajkot, Gujarat** (no company yet). Grievance officer: Dev Faldu,
dev.faldu@apnedoctors.in (`apps/patient/lib/shared/legal.dart`).

## Summary

**Proceed with conditions.** The app itself follows the written rules on privacy, children, health safety, prescriptions,
scans and grievances, and now has Terms of use, a 180-day keep of sign-up details and a breach runbook. Before a public
release, four things are still open, and none of them is in the code:

1. **Google Play may want an organisation account for a health app.** Google's pages disagree: its policy summaries say
   developers of health apps should register as an organisation (which needs a D-U-N-S number, so a registered business),
   while its account-type page lists only government apps. A limited distribution account can't publish on Google Play
   at all. Settle this before paying for anything.
2. **The assistant's live server** (`ask`, v7) still runs on NVIDIA's free trial. The app now sends nothing to it without
   a paid plan (AIG-01–AIG-04), and nobody has a plan, so no one's words reach it from this version; older installed apps
   could. The founder deploys the plan-gated `ask` (or switches it off) before anyone installs an older build.
3. **Doctor-side calculators** (NEWS2 in ApneDoctors OS, growth z-scores in S8, pregnancy weeks in S9) may be medical
   device software under CDSCO's 2026 guidance. They show published formulas with their sources and decide nothing, but
   classification is a lawyer's call (and possibly CDSCO's).
4. **A lawyer reads the Terms and the privacy notice** once one can be afforded; free routes are listed at the end.

## Applicable laws and policies

| Law or policy | Why it applies | What it asks of us |
|---|---|---|
| Digital Personal Data Protection Act, 2023 and DPDP Rules, 2025 (notified November 2025; most duties from about May 2027) | Every person's data, much of it about health | Notice, consent per purpose, withdrawal as easy as giving it, rights, children's parental consent and no tracking or targeted ads to them, security safeguards, breach notice, erasure |
| IT Act, 2000 and SPDI Rules, 2011 (in force until the DPDP Rules' later duties start) | Health data is sensitive personal data | A published privacy policy, consent for sensitive data, reasonable security |
| IT (Intermediary Guidelines and Digital Media Ethics Code) Rules, 2021 | We host what doctors, partners and patients add | A user agreement and privacy policy published (3(1)(a)); prohibited content told to users (3(1)(b)); remove on a lawful order; keep sign-up details 180 days after an account goes (3(1)(h)); a grievance officer, acknowledging in 24 hours and resolving in 15 days |
| CERT-In Directions under s.70B(6), 28 April 2022 | Every service provider in India | Report a cyber incident within 6 hours; keep system logs for 180 days, in India; sync clocks |
| Consumer Protection Act, 2019; E-Commerce Rules, 2020; CCPA's guidelines on misleading ads (2022) and dark patterns (2023) | Pharmacy orders, rentals, scans, plans, care from abroad | A grievance officer shown, acknowledging in 48 hours and resolving within a month; sellers' details; true prices; no fake urgency, false scarcity or tricks |
| Telemedicine Practice Guidelines, 2020 (Board of Governors in supersession of the MCI) | Messages with doctors; video when it comes | Only registered doctors; the patient's identity and consent; prescriptions with registration; no narcotic or psychotropic medicines by teleconsultation; AI may assist, never counsel or prescribe |
| National Medical Commission Act, 2019; the professional conduct regulations in force | Doctors on the app | No commission or fee for referrals; advertising limits; registration shown |
| Drugs and Cosmetics Act, 1940 and Rules, 1945 | Pharmacy partners | A licensed pharmacist dispenses; prescription medicines only on a prescription; Schedule H1 register kept 3 years |
| Drugs and Magic Remedies (Objectionable Advertisements) Act, 1954 | Doctors' shorts and answers | No claims to cure the listed diseases, no magic remedies |
| PCPNDT Act, 1994 and Rules | Scan centres; S9 | No word or field for a baby's sex; Form F for every pregnant woman's ultrasound; registered centres only |
| Medical Devices Rules, 2017; CDSCO guidance on medical device software (July 2026) | Anything that informs a diagnosis or treatment | Software that does may need classification and a licence |
| Mental Healthcare Act, 2017 | Crisis words, ApneDoctors Mind | Confidentiality; no discrimination; help routed to the right service |
| POCSO Act, 2012 (s.19, s.21) | Teens 13–17 | Anyone who knows of a sexual offence against a child must report it to the police or the Special Juvenile Police Unit; not reporting is an offence |
| Transgender Persons (Protection of Rights) Act, 2019 | The gender step, care for everyone | No denial or worse treatment in healthcare |
| Rights of Persons with Disabilities Act, 2016 | Every screen | Accessible to people with disabilities |
| Aadhaar Act, 2016 (s.8A) and offline verification regulations | Her space's offline check | Offline verification only, with consent; never keep the Aadhaar number or photo |
| ABDM's health data management policy | Only once we're onboarded | Nothing claims ABDM until then |
| GST Acts, Income Tax Act s.194-O | Once payments flow through the app | Registration; tax collected and deducted on partners' sales |
| Payment and Settlement Systems Act, 2007 (RBI's payment aggregator rules) | Payments | Only through a licensed aggregator (Razorpay) |
| Trade Marks Act, 1999 | The name | Filing protects "ApneDoctors" |
| Google Play policies (health apps, data safety, user data, account deletion) and Apple's App Review Guidelines (1.4.1, 5.1) | Publishing | Declarations, a deletion web page, true data safety answers, medical disclaimers |

## Requirements

| # | Requirement | Status | Where, or what to do |
|---|---|---|---|
| 1 | A privacy notice in plain words, every purpose and right, versioned | Met | Notice version 4; in the app (`NoticeScreen`) and at `site/privacy.html` |
| 2 | Consent per purpose; withdrawing as easy as giving | Met | Care, "help make ApneDoctors better" and research, each separate, off unless turned on; Profile → Privacy and data |
| 3 | Rights: see, correct, erase, take back consent, name someone | Met | Download it all, delete, take back your yes; grievance officer; 90-day clock on rights requests (TS) |
| 4 | Children: a parent's verifiable consent before chat, posts or medicines | Partly | The parent says yes from their own number with a code (PP). DPDP Rule 10's check that the parent is an identifiable adult (reliable details or a DigiLocker token) isn't built; it applies from about May 2027. Build it before then |
| 5 | No tracking, behavioural monitoring or targeted ads for anyone under 18 | Met | No analytics or ad SDK in the app; no ads anywhere; Discover's order uses only follows and stage, a teen only teen topics |
| 6 | Erase when consent ends, unless a law says keep | Met | 30 days after asking, everything goes (`erase_due_accounts`, `erase-accounts`); what partners must keep by law stays with them |
| 7 | Keep sign-up details 180 days after an account goes (IT Rules 3(1)(h)) | Met (new) | `20261229120000_registration_kept`: phone, email, name, when made and when gone, locked in `private.closed_accounts`, erased daily after 180 days (RK-01–RK-04); said in the notice and the deletion page |
| 8 | Reasonable security | Partly | Row-level security on every table, checked functions only, encryption in transit and at rest (Supabase), no secrets in the app. Missing: a written security policy, an access review, logs kept long enough (below) |
| 9 | Logs: 180 days in India (CERT-In); a year for personal data access (DPDP Rule 6, from about May 2027) | Not met | Supabase's own log retention on the current plan is days, not months. Before launch: a paid plan with longer retention, or export logs daily to storage in India |
| 10 | Breach: CERT-In in 6 hours; the Board and each person told (DPDP) | Met (process) | `docs/legal/incident-response.md` |
| 11 | A user agreement with prohibited content (IT Rules 3(1)(a), (b)) | Met (new) | Terms of use version 1; in the app (Welcome's and the number screen's Terms) and at `site/terms.html` (LEGAL-07) |
| 12 | Grievance officer shown; 24 hours to acknowledge, 15 days to resolve; 48 hours and a month for consumers | Met | Shown in the app, the notice, the Terms and the website; the trust console's clocks are the stricter ones |
| 13 | Remove content on a court's or the government's order, and give information to an authorised agency when lawfully asked | Partly | The trust console removes and holds; there's no written process for orders. The grievance officer handles them, logged (add to the runbook when the first comes) |
| 14 | Sellers' and providers' details shown | Partly | Each partner by name and address; licences checked by a person. Show each pharmacy's licence number on its page before orders go live |
| 15 | No dark patterns, no fake urgency, no made-up numbers | Met | Porcelain's rules; nothing ranked by who pays; counts hidden at zero |
| 16 | Only registered doctors; registration on every paper | Met | A person checks the council register; prescriptions carry the council and number |
| 17 | No narcotic or psychotropic medicines by teleconsultation | Met for now | Prescriptions today follow an in-person token. Before video visits: block List-listed medicines on a video prescription |
| 18 | Prescription medicines only on a prescription; H1 register | Met | Orders only from a signed prescription; the pharmacist checks; `org_h1_register` |
| 19 | Schedule X and NDPS medicines not sold online | Partly | The pharmacist can refuse. Add a server rule that no order line can be Schedule X before orders go live |
| 20 | No commissions for referrals; no promotion | Met | Never built; Studio's checks refuse promotion and cure claims |
| 21 | PCPNDT | Met | No field for a baby's sex anywhere, words that tell it refused (`tellsSex`, `private.tells_sex`); Form F before the report |
| 22 | Patient-side AI never diagnoses or doses | Met | Crisis screen first; replies checked; the assistant only with a paid plan, and now gated on the phone too (AIG) |
| 23 | Doctor-side tools | Review | CDS1 (suggestions) is off and stays off until a lawyer and a doctors' panel sign it off. NEWS2, z-scores and the weeks are published formulas shown with sources: classification to confirm |
| 24 | Crisis and abuse routing | Met | 14416 and 112 first; abuse 1098 and 181; sextortion 1930 |
| 25 | POCSO reporting | Partly | A teen is sent to 1098. The team's duty to report what it learns is written in the runbook; a lawyer confirms the steps |
| 26 | Aadhaar offline check | Review | `verify-woman` keeps a salted hash of the identity to stop one Aadhaar opening two accounts, never the number or photo. A lawyer confirms this fits s.8A and the regulations. It isn't live (UIDAI's certificate) |
| 27 | Accessibility | Met | WCAG AA by day and night, 200% text, screen readers, reduced motion |
| 28 | Transfers abroad disclosed | Met (new) | Data in Mumbai; the paid assistant's words go to Anthropic (USA), said in the notice |
| 29 | Payments, GST, TDS | Not yet | Payments are off. Before switching on: GST registration and tax collected at source on partners' sales, TDS under 194-O, Razorpay's agreements. A chartered accountant should set these up |
| 30 | The name protected | Not met | File "ApneDoctors" with IP India (classes 9, 42 and 44 at least) |
| 31 | Google Play: deletion page, data safety, health declaration, disclaimer | Met in the repo | `site/delete-account.html`; `docs/store/play-console.md` (data safety, health apps declaration, "not a medical device" in the description) |
| 32 | Google Play account type | Founder | See the Summary, point 1 |
| 33 | Care from abroad: fees and visas | Met | Both fees written on every quote; we never apply for a visa; e-Visa rules point to the official portal |

## Risk areas

| Risk | Severity | Mitigation |
|---|---|---|
| Publishing a health app from an individual account that Google wants as an organisation | High | Confirm Google's rule first; if it holds, register a business (a sole proprietorship with Udyam and GST, or a company), get a D-U-N-S number, then open the Play Console account |
| Older app builds sending words to NVIDIA's trial | High | Deploy the plan-gated `ask` (or turn the function off) before any wider install |
| Logs not kept 180 days (CERT-In) | Medium | Longer retention or a daily export to storage in India |
| Doctor-side calculators classed as medical devices | Medium | Keep them as published formulas with sources and no verdicts; a lawyer's opinion; keep CDS1 off |
| Marketplace rules for an individual operator | Medium | A lawyer confirms whether the e-commerce rules' duties need a registered entity; payments stay off until then |
| A teen's disclosure of abuse | Medium | 1098 first; the team follows the runbook's POCSO step |
| Schedule X sold through an order | Medium | A server block before pharmacy orders go live |
| No trademark | Low | File early; it's cheap for an individual or a startup |

## Recommended actions

1. Settle Google Play's account type for a health app (Play Console help, or Google's developer support), then register a
   business if it's needed. Nothing else in publishing waits on code.
2. Deploy the plan-gated `ask`, or switch the function off.
3. Before public sign-ups: log retention for 180 days in India.
4. File the trademark.
5. Before pharmacy orders: block Schedule X on the server; show each pharmacy's licence number.
6. Before video visits: block narcotic and psychotropic medicines on a video prescription.
7. Before May 2027: DPDP Rule 10's check of the parent; log retention for a year; notices in the Rules' final form.
8. Before payments: a chartered accountant for GST, TCS and TDS; Razorpay's agreements; a refund policy in the Terms.

## Approvals needed

| Who | Why | Status |
|---|---|---|
| A lawyer (Indian health and technology law) | The Terms, the notice, the Aadhaar hash, the calculators' classification, the e-commerce question | Pending |
| A doctors' panel | CDS1 before it opens; the doctor-side tools' wording | Pending |
| A gynaecologist and an obstetrician | Her space's `gynaeReview` lines; S9's stops | Pending |
| A paediatrician | S8's tables and timetables | Pending |
| A chartered accountant | GST, TCS, TDS before payments | Pending |

## Further review, and getting it for little or no money

- **Law school legal aid clinics** (many national law universities run them) and **Nyaaya** (free plain-language guides to
  Indian law) can read a Terms page or answer a scoped question.
- **Startup India** (DPIIT recognition) gives startups help with intellectual property filings at reduced fees, and lists
  empanelled facilitators.
- **IP India's** e-filing for trademarks has lower fees for individuals and startups.
- **Google's Play Console help** and developer support answer the account-type question for free.

## Sources (checked 28 December 2026)

- Google Play Console Help, account types and required information:
  [10788890](https://support.google.com/googleplay/android-developer/answer/10788890),
  [13628312](https://support.google.com/googleplay/android-developer/answer/13628312),
  health apps [13996823](https://support.google.com/googleplay/android-developer/answer/13996823),
  contact information [10840893](https://support.google.com/googleplay/android-developer/answer/10840893).
- IT Rules, 2021, as published: [Tripura High Court's copy](https://www.thc.nic.in/Central%20Governmental%20Rules/IT(Intermediary%20Guidelines%20and%20Digital%20Media%20Ethics%20Code)%20Rules,%202021.pdf);
  [PRS India's review](https://prsindia.org/files/bills_acts/bills_parliament/2021/Rules%20and%20Regulations%20Review-IT%20Rules_2021.pdf);
  the 2026 draft on the 180 days as a minimum, [JSA, April 2026](https://www.jsalaw.com/wp-content/uploads/2026/04/JSA-Prism-Infotech-April-2026-IT-Rules.pdf).
- Consumer Protection (E-Commerce) Rules, 2020: [the notified text](https://taxguru.in/wp-content/uploads/2020/07/Consumer-Protection-E-Commerce-Rules-2020.pdf);
  the timelines in a [Lok Sabha reply](https://eparlib.nic.in/bitstream/123456789/1468044/1/AU2383.pdf).
- The DPDP Act, 2023 and DPDP Rules, 2025 (MeitY, Gazette of India); CERT-In Directions of 28 April 2022 (cert-in.org.in);
  Telemedicine Practice Guidelines, 2020; CDSCO's guidance on medical device software (CDSCO/MD/GD/MDSW/01/2026), each from
  the issuing body's own site, read in this project's earlier research.
