# Deep layer 0: the intelligence engine under every screen

The plan puts intelligence behind almost every one of the 412 screens. Built screen by screen, that would be 412 small,
inconsistent AIs. Instead there is **one engine** with six abilities, one safety layer, one permission layer, one
memory, one log and one test bench. Every screen calls the engine; no screen talks to a model directly. This file is
the design every other deep file refers to.

---

## 1. The six abilities

| Ability | What it does | Runs where | Main technology |
|---|---|---|---|
| **Read** | Turns a photo, PDF, email or FHIR bundle into fields, each with a confidence and the place it came from | Phone first, then server | QR and barcodes (Schedule H2 pack QR, GS1, our own codes); on-device text recognition (ML Kit on Android, Vision on iOS); a vision model for layout and fields; FHIR parsing for structured records |
| **Listen** | Turns speech into text, then into fields or one action | Phone for patients; server for a doctor's scribe, with consent | On-device speech recognition (Android `SpeechRecognizer`, iOS `SFSpeechRecognizer`, Indian English); for the scribe, a medical speech model with speaker separation (Indian options such as Sarvam's speech models, or Whisper-class models on our own server) |
| **Write** | Writes a brief, a summary, an explanation or a draft **only from data it is given**, and cites where each line came from | Server | A large language model in strict mode: inputs are the records the person allowed, outputs are checked line by line against those inputs |
| **Find and rank** | Searches and orders: places, doctors, records, pharmacies, labs, cards on Today | Server, with distance on the phone | Postgres full-text and trigram search, vector search (`pgvector`) for "the skin doctor I saw in March", plus open scoring rules (no paid ranking, ever) |
| **Do** | Carries out steps: book, move, cancel, draft an order, fill a claim, call a clinic | Server | An agent that plans steps as tool calls against our own functions; each step passes the permission layer; the yes gate stops it where a yes is needed |
| **Watch** | Runs all the time: queues, doses not taken, reports released, critical values, licences, no-shows | Server | Database triggers, `pg_cron` jobs and Realtime; forecasting models where the plan says "predicts" (waits, no-shows, beds, demand) |

---

## 2. The safety layer (every call, no exceptions)

Every engine call passes the same five checks, in this order. A check that fails stops the call.

1. **Crisis screen first.** Built and tested (`_shared/safety.ts` on the server; `safety_screen.dart` on the phone for
   words that never leave it; a test keeps the two pattern lists identical). Suicide or self-harm goes to Tele-MANAS
   14416 and 112. Abuse goes to 1098 and 181. Sextortion goes to 1930. No model stands between a person and these
   numbers.
2. **Who is asking and what they agreed to:** the care consent, a parent's yes for a teen, and the assistant
   permissions (Off, Ask first or Allowed for each capability).
3. **What the model may see:** only the records this screen needs and the person allowed. Her space is never sent unless
   she turns that on. Names, numbers and addresses are replaced with placeholders before the call where the task
   doesn't need them, and put back afterwards.
4. **The output check.**
   - **Never diagnose, name a condition, suggest or dose a medicine, or give diet numbers:** a word and pattern check
     (built for the assistant) plus a second, smaller model trained only to catch these.
   - **Grounded:** every sentence in a summary must point to an input. A sentence that points to nothing is removed.
   - **No made-up numbers:** every number in an output must appear in the input.
5. **The yes gate:** paying, sharing and messaging always wait for a yes, whatever the permissions say.

**Done when:** the test bench (section 7) passes for that screen's cases, and a release can't ship without it.

---

## 3. The permission layer

One table, enforced on the server, read by the agent before every step:

| Capability | Off | Ask first | Allowed |
|---|---|---|---|
| Read records | never | asks each time | reads for the task |
| Book visits | never | plan card | books, logs, Undo |
| Draft payments | never | plan card | drafts only; paying always asks |
| Message doctors for you | never | plan card (locked here: clinical) | not offered |
| Call fam | never | plan card | calls, logs |

- **Teens (13–17):** at most Ask first everywhere, and the parent's rules apply.
- **People you manage (Ba):** the manager's permissions apply to steps for Ba, and Ba's own choices win where she has
  her own account.

---

## 4. Memory

- **What it keeps:** facts the person said or confirmed ("I prefer women doctors", "Ba lives in Rajkot"), each with
  its source and when it was last used. It never keeps feelings, crisis words, her space or anything the person didn't
  confirm.
- **What You → What ApneDoctors remembers shows:** every fact, its source and its last use, with Edit and Delete.
  Deleting a fact removes it from every future call at once.
- **Built:** `ai_memory` with Forget (wave A). **Change:** add the source and the last-used time.

---

## 5. The log ("What I did for you")

Every engine action is written to an append-only log:
- what was done, for whom, why (the trigger or the request), what it touched, and the outcome
- its state: waiting for a yes, done, undone or failed

The person can't edit it. Undo is a new entry, never a deletion. **Built:** `ai_actions` (wave A). **Change:** make it
append-only, add undo entries, and show it as its own screen.

---

## 6. Models and where data goes

- **One server function** (`engine`, growing out of today's `ask`) holds the model settings: base URL, model name per
  ability, and a key in Supabase secrets. The app never holds a key.
- **Health data only goes to a private endpoint** that doesn't train on or keep inputs, under a data-processing
  agreement. Before that exists, the engine runs only on text with no health data, as now.
- **Indian data residency:** the database is in Mumbai (ap-south-1). The model endpoint is chosen with India-region
  processing where available. DPDP lets data go abroad except to countries the government blocks; a lawyer confirms the
  chosen endpoint.
- **Cost control:** the cheapest model that passes the tests for each ability. Phone-side reading and listening wherever
  possible. Results are cached for repeated questions. Each person has a daily allowance (40 asks an hour is built).

---

## 7. The test bench (how we know the intelligence is right)

- **A case library for every screen:** normal cases, edge cases, adversarial cases (prompt injection inside a scanned
  report, a crisis phrase hidden in a long message, a request for a dose), and Indian English with Hinglish.
- **Automatic scoring on every change:**
  - crisis caught (must be 100%)
  - diagnosis or medicine slips (must be 0)
  - grounding (every sentence traced)
  - reading accuracy per field
  - routing accuracy
- **The release gate (Trust and safety console):** no new prompt or model ships until the bench passes. Built today:
  33 Deno tests for the assistant, including the crisis screen and the output check.
- **Red team:** a standing list of attacks, re-run before every release.

---

## 8. Offline and failure

- **Without the network, these still work from the phone:** medicines, the medical ID, SOS, breathing and the journal.
  Changes are queued and synced later.
- **The engine is down:** every screen falls back to its manual way and says so ("Reading isn't available right now.
  Type it instead."). Nothing pretends.

---

## 9. What this needs from the founder

- **A private paid model endpoint**, under a data-processing agreement. This is the one thing every read, listen and
  write screen needs.
- **For the doctor's scribe:** a speech model endpoint, private, with India-region processing if possible.
- **A lawyer:** cross-border processing under DPDP, and the consent wording for the scribe.
