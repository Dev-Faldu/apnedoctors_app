# Today and the assistant: build spec

Today is the home everything lives in (the plan: five places, Today · Discover · **Ask** · Fam · Care). Built under the
design bar (memory: "The design bar for the whole app"): original, made for how Gen Z girls and guys in India use apps.

## The doors open (end of setup)
"you're in." → **Open ApneDoctors** → two painted temple doors cover the screen (deep vermilion leaves, three carved
panels each with a white dot border and haldi studs, ring handles, a marigold toran across the top), a beat, then they
swing open in 3D with light pouring through the gap, and Today rises behind them. Reduced motion: Today, at once.

## Today
- **India's sky right now** across the top: dawn's peach (5–8), day's haldi (8–17), dusk's vermilion (17–20), night's
  indigo with twinkling stars (20–5). A Kalighat sun (an ink-ringed haldi disc in a turning ring of white dots) or a
  crescent moon travels its arc by the hour, always in the upper sky; painted clouds drift by day.
- **The greeting is the hero:** "good morning, priya." · "good afternoon," · "good evening," · "still up, priya?" (21–5),
  with India's date above it; white on dusk and night. The a sits on the horizon, at the paper's edge.
- **Ask anything:** a pill with the orb, and three suggestions as stickers ("I don't feel well", "Find me the right
  doctor", "Explain my report"); a suggestion sends itself.
- **A bento of what's yours:** her space (her lotus in its alpana ring, "Day 13. Your strong days." from her own logs;
  opens her space) and your card (your emergency card, tilted, as a collectible; opens it to tilt and flip, or asks to
  make one). His and your space tiles come with their homes.
- **The bar:** Today, Discover, **the Ask orb raised in the middle** (the a in a vermilion orb, a slow ring in the four
  organ colours), Fam, Care. Places not built yet open a short sheet saying honestly what they will hold.
- Large text: the sky grows with the greeting; the bar's labels grow to 1.3×. Reduced motion: still sky, still orb.

## The assistant (ApneDoctors)
- **The Ask sheet** rises from the orb: her words on the right in ink, its words on the left on paper, three dots in the
  organ colours while it thinks. The title and promise scroll with the conversation: "I listen and point you to the
  right care. I never diagnose or suggest medicines; a doctor does."
- **Server:** the `ask` edge function (`supabase/functions/ask`).
  - **The crisis screen runs first** (`_shared/safety.ts`, carried over from the legacy app's tested screen): abuse,
    someone else in danger, crisis, emergency, online threats, disordered eating, low days. A match never reaches the
    model: fixed, human-written words with one-tap calls (Tele-MANAS 14416, 112, 108, Childline 1098, Women 181, cyber
    1930). Help is never withheld, not by consent and not by the hourly cap.
  - Care consent first; a teen chats only after a parent's yes (her emergency card works from day one).
  - **Every reply is checked** for diagnosis, condition, medicine, dose and diet words; a reply with one is replaced
    with "That's one for a doctor, not me. I can help you reach the right one." Thinking, emoji and markdown removed.
  - The prompt: never diagnose, never name a condition, never suggest or dose a medicine, never talk weight or diet,
    112 for anything urgent, honest that booking and messaging doctors aren't open yet; her language; 1–3 sentences.
  - **Card mode:** reads an emergency card from what someone says, and keeps only what they actually said (every
    allergy, condition and name checked against their words; phone digits must be theirs; the blood group must be
    said, sign and all). Nothing invented reaches a card.
  - `assistant_log`: one row per ask (who, chat or card, how it ended), **never the words**; 40 asks an hour per person.
  - **The model:** any OpenAI-compatible endpoint, by settings: `AI_BASE_URL` (default NVIDIA's
    `https://integrate.api.nvidia.com/v1`), `AI_MODEL` (default `nvidia/nemotron-3-super-120b-a12b`, NVIDIA's model
    for agent work with tool calling; to be confirmed against the live catalogue once the key is in), key in the
    `AI_API_KEY` (or `NVIDIA_API_KEY`) secret, never in the app.
  - **NVIDIA's free endpoints are a trial** for building and testing, not production, and their trial terms reportedly
    let NVIDIA use prompts and outputs to improve products. Before real people's health data flows: a private paid
    endpoint (NVIDIA AI Enterprise or a self-hosted NIM, or another provider), switched by settings alone.

## Edge cases
App (`test/features/today_test.dart`, goldens `test/goldens/today/`):
- [x] TD-01 India's day phases and a greeting for every hour, name or none.
- [x] TD-02 The assistant's replies read carefully (screened numbers kept only when they're numbers).
- [x] TD-03 The greeting, the date and the sky are India's now.
- [x] TD-04 Her lotus tile shows her day from her own logs and opens her space.
- [x] TD-05 His Today: no her space; his card opens.
- [x] TD-06 No card yet: the tile asks to make one.
- [x] TD-07 She types; it answers beside the orb.
- [x] TD-08 A suggestion sends itself; the conversation keeps its turns.
- [x] TD-09 The safety screen's words come with one-tap calls.
- [x] TD-10 The screened words never go back to the model.
- [x] TD-11 When it can't answer (not switched on, a parent's yes, consent, too many, failed), it says so plainly.
- [x] TD-12 Places not built yet say honestly what they will hold.
- [x] TD-13 The orb opens the assistant.
- [x] TD-14 Through the doors: they swing open and are gone.
- [x] TD-15 Nothing overflows at 360×640 and 390×844, text 100% and 200%.
- [x] TD-16 Reduced motion: still sky, still orb, nothing ticking.
- [x] TD-17 Notifications → the doors → Today; a reopened app with setup done opens Today.

Server (`supabase/functions/ask/assistant_test.ts`, `supabase/tests/test_assistant_log.py`):
- [x] AI-01 Crisis words never reach the model; each gets real help in India.
- [x] AI-02 A reply naming a condition, a medicine or a dose is replaced before anyone sees it.
- [x] AI-03 Replies cleaned: no thinking, no emoji, no markdown, short.
- [x] AI-04 The prompt carries the rules and says when it's a teen.
- [x] AI-05 A card is read from her words.
- [x] AI-06 Anything she didn't say never reaches her card.
- [x] AI-07 A broken answer leaves the card empty, never guessed.
- [x] AI-08 Blood groups read the ways people say them, never the opposite sign.
- [x] AI-10 Only the server writes and reads the log.
- [x] AI-11 The log holds no words.
- [x] AI-12 Deleting the account deletes its log.
- [ ] AI-13 The live model follows the rules (a set of tricky prompts run against the chosen NVIDIA model) — once the
  key is in.
