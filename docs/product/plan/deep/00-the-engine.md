# Deep layer 0: the intelligence engine under every screen

The plan puts intelligence behind almost every one of the 412 screens. Built screen by screen, that would be 412 small,
inconsistent AIs. Instead there is **one engine** with six abilities, one safety layer, one permission layer, one
memory, one log and one test bench. Every screen calls the engine; no screen talks to a model directly. This file is
the design every other deep file refers to.

---

## 0. How it behaves: one proactive agent, like Claude Duet (founder, 2026-12-16; read before any screen)

Founder: "I wanted my app to behave like Claude Duet, so the whole application is an AI agent … most important part,
the whole application should work on this … so it looks like an AI company, not a normal healthcare 1900s, make it 2026
future."

**The agent in full depth is [deep 19](19-the-agent.md)** (anatomy, signals, open loops, ranking, skills, jobs, agents
talking to agents, care threads, risk tiers, safety, a day hour by hour, how it's built). This section is its summary.

**ApneDoctors is an agent that looks after your health and your family's, not a hospital portal of menus and forms.** It
comes to you first, keeps work moving while you're away, tells you what needs you and when, and waits for your yes
before anything that matters. The six abilities below are how it works; this is how it behaves.

| Like Claude Duet | In ApneDoctors |
|---|---|
| Comes to you first: a morning brief | **Today is the agent's brief**, ranked, each card with why: today's doses at your times, your token and when to leave, a report your doctor released, Ba's missed dose, what's due this week. Nothing to say → "Nothing needs you yet." A night brief for tomorrow. |
| Prep before each meeting | **Visit prep**, the evening before: what changed since last time (readings, doses taken, how you've been, in your words), the questions you mentioned, drafted for you, the papers the doctor will want (shared only with your yes), when to leave, what to bring. |
| Keeps work moving while you're away | **Long tasks you hand over and close the app:** "a woman skin doctor near me on Saturday under ₹600" (it searches and shortlists, then one plan card); "get Ba's papers from City Hospital" (asks through ABHA, follows up, tells you when they're in); a refill drafted when 5 are left; a claim put together from the bills and papers; the follow-up the doctor asked for, with times found. |
| Knows what needs you, and when | **The inbox, ranked by time:** a report released, a doctor's reply, a parent's okay, a fam request, a consent ending. You said you'd do something ("I'll book the blood test") → it reminds you and has it drafted. |
| Turns a goal into tasks | **A goal becomes steps:** "sort out Mumma's knee" → the kind of doctor, places, a time, her papers, getting there, the follow-up; each step shown, done in order, a yes where needed. It never decides anything medical. |
| Approve before important actions | **The yes gate:** paying, sharing records and messaging a doctor always ask; booking and moving ask first by default. |
| Set your rules once | **AP, what your assistant may do:** Off / Ask first / Allowed per job, changed any time. |
| See what it's doing, steer it | **A live task card** with its steps ticking off, Stop, "I'll do this step", and the log ("What I did for you") with Undo. |
| Starts with context; teach it how you work | **Memory with its source:** your card, your day, your people, "I prefer women doctors", "don't call Ba before 10". Edit or delete any of it. Never her space unless she turns it on. |
| Channels for each work stream | **A thread per goal or person** ("Mumma's knee", "My skin", "Ba's medicines") in Care, everything about it in one place. |
| Works with your tools | Health Connect and Apple Health, ABHA, WhatsApp and texts (sent by you), the phone's calendar (with your yes), UPI. |

**Every screen gets its agent layer.** Before a screen is built, its deep section answers five questions, and the screen
shows the answers:
1. **Before you ask:** what does the agent bring here on its own?
2. **While you're away:** what does it keep doing, and how does it tell you when it's done?
3. **Your yes:** what waits for you, and what does the plan card say?
4. **You can see it:** where is the live state, Stop, Undo and the log line?
5. **It remembers:** what it learns here, with its source, and where you can delete it.

**For doctors (Pro) it's the same agent:** the morning brief of the day's patients, each patient's brief as the pre-read,
replies drafted in their voice (never sent without them), reports chased, the note drafted from the scribe. It never
signs and never writes a medicine or dose.

**What never bends, however agent-like:** the safety layer (section 2) runs first on every step; the agent never
diagnoses, names a condition, or suggests or doses a medicine; clinical words always come from a verified doctor; teens
are Ask first at most; the model sees only what the person allowed; health data goes only to a private endpoint
(section 6); no fake urgency, no streaks, no made-up numbers.

**The look:** the a is the agent's face (Porcelain): the brief, live "working on it" cards with their steps, plan cards
with Yes / Not now, the done line with Undo. Never a grid of hospital menus or a form where the agent can do the work.

**What it waits for (honestly):** the agent is drawn on every screen now with the sample world; it acts for real once a
private paid model endpoint exists (health data), push exists (Firebase, to come to you first) and each screen's server
work is wired. The server already runs automations every 10 minutes (wave A).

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
