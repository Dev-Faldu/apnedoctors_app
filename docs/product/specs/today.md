# Today and the assistant: build spec

> **Look replaced (2026-11-30):** Today is now a place page in the one design system (soft white, floating cards; see memory.md). The aura, glass and thin/huge greeting described below are gone, and the way in is two rings of dots round the a (no lotus, no sparkles); the content and edge cases stand.

Today is the home everything lives in (the plan: five places, Today · Discover · **Ask** · Fam · Care). Built under the
design bar (memory: "The design bar for the whole app"): original, made for how Gen Z girls and guys in India use apps.

## The way in (end of setup)
"you're in." → **Open ApneDoctors** → night falls over the screen and a rangoli draws itself in gold light (zari) round
the a: eight lotus petals stroke by stroke, eight more between them, two rings of dots, the whole thing turning slowly.
A soft thump, then it **opens from its heart like a portal**: a ring of gold light grows outwards with mirror-work
sparkles riding it, the night melts at its soft edge, and inside it is Today itself, already rising. 2.9 s; a tap skips
it. Reduced motion: Today, at once. (Replaces the temple doors, 2026-11-29: the founder asked for the most aesthetic
way in, made for how Gen Z girls and guys see apps now.)

## Today (redesigned 2026-11-29: "the aura")
The founder: "i need most aesthetic most sexiest design … see the trends of girls and guys these days … this is the main
screen". Made from what people this age live with on their phones: aura gradients with film grain, home-screen widgets in
a bento, editorial type at extreme widths, die-cut stickers, an AI that glows, a floating pill bar. Kalighat pop stays in
the details: folk colours, mirror-work (shisha) sparkles, the living a, ink outlines heavier on one side.
- **The aura is the whole screen:** big soft glows in India's colours drift slowly, under fine grain. Dawn (5–8): cream
  warming into peach and rose. Day (8–17): a clean pale sky with the haldi sun high on the right. Dusk (17–20): the sky
  on fire, vermilion into rani pink and marigold, jamun creeping in. Night (20–5): deep jamun and indigo, one rani glow
  low down, and stars. Mirror-work sparkles catch the light and let it go.
- **Top:** a glass chip with the part of the day drawn (rising sun, sun, setting sun, moon) and "Sun · 29 Nov" (a
  screen reader hears "Sunday, 29 November"); your initial in a vermilion circle opens You ([spec](you.md)). With the
  assistant turned off in You, Ask says so: "the assistant is off.", Turn it on.
- **The greeting is the hero, editorial:** "good evening" thin and narrow, then the name huge, heavy and wide
  ("priya." · "priya?" after 9 pm, "still up"), sparkles twinkling round it, white on dusk and night. Beside it **the a
  as a die-cut sticker** (paper, thick white edge, soft shadow, a tilt): it reads on every aura, and it's alive.
- **Ask, a card of dark glass with the AI's light round it:** an edge of folk colours travels slowly round the card and
  glows onto the aura. The orb, "ASK APNEDOCTORS", and what people really ask typing itself out ("headache since
  morning", "which doctor for my skin?", "what does my report say?", "can't sleep lately"), a round arrow to start, then
  three suggestions as chips on one swipeable line, each with its own folk-colour dot. A chip sends itself.
- **The bento of what's yours,** grown to fill the screen above the bar (up to 320 px): her space (her lotus in its
  alpana ring, the day as a big narrow number, "Your strong days." from her own logs) beside your card (the collectible,
  whole and tilted; in his tall tile its back peeks out behind it like a card just pulled from a pack) and **SOS**
  (vermilion, a pulse ring). His Today: the card tall, SOS, and Report (a painted report with a sparkle).
- **SOS sheet:** "help, right now." 112 first (vermilion), 108, Childline 1098 for teens, Tele-MANAS 14416, one tap
  each; Show my card. Free on every plan, never behind consent or a cap.
- **The floating bar:** a pill of ink glass; Today, Discover, **the Ask orb raised in the middle** (a sphere of
  swirling vermilion, rani, jamun, marigold and haldi with the white a), Fam, Care. Places not built yet open a short
  sheet saying honestly what they will hold.
- Large text: the bento stacks and scrolls, labels grow to 1.2× and shrink rather than break a word; the typed example
  grows to 1.25× (its words are in the button's label). Reduced motion: still aura, still orb, still edge.

## The assistant (ApneDoctors)
- **The Ask sheet** rises from the orb: her words on the right in ink, its words on the left on paper, three dots in the
  organ colours while it thinks. The title and promise scroll with the conversation: "I listen and point you to the
  right care. I never diagnose or suggest medicines; a doctor does."
- **Server:** the `ask` edge function (`supabase/functions/ask`).
  - **The crisis screen runs first** (`_shared/safety.ts`, carried over from the legacy app's tested screen), even
    before the model key is checked (`earlyAnswer`, AI-15): abuse,
    someone else in danger, crisis, emergency, online threats, disordered eating, low days. A match never reaches the
    model: fixed, human-written words with one-tap calls (Tele-MANAS 14416, 112, 108, Childline 1098, Women 181, cyber
    1930). Help is never withheld, not by consent and not by the hourly cap.
  - Care consent first; a teen chats only after a parent's yes (her emergency card works from day one).
  - **Every reply is checked:** a medicine's name, a measure (mg, ml), a tablet or a condition's name is never allowed,
    even in a refusal; words about diagnosing, doses and diets are allowed only inside a refusal ("I cannot diagnose
    that."). A reply that breaks this is replaced with "That's one for a doctor, not me. I can help you reach the right
    one.", or, when the model's own words said 112, with "This could be urgent. Please call 112 now…" so the 112 is
    never lost. Thinking, emoji and markdown removed.
  - The prompt: never diagnose, never name a condition, never suggest or dose a medicine, never talk weight or diet,
    112 for anything urgent, honest that booking and messaging doctors aren't open yet; always simple English (English
    only for now, founder 2026-11-29); 1–3 sentences. The crisis screen still catches common Hindi and Hinglish
    crisis words: a safety net never gets narrower.
  - **Card mode:** reads an emergency card from what someone says, and keeps only what they actually said (every
    allergy, condition and name checked against their words; phone digits must be theirs; the blood group must be
    said, sign and all). Nothing invented reaches a card.
  - `assistant_log`: one row per ask (who, chat or card, how it ended), **never the words**; 40 asks an hour per person.
  - **The model:** any OpenAI-compatible endpoint, by settings: `AI_BASE_URL` (default NVIDIA's
    `https://integrate.api.nvidia.com/v1`), `AI_MODEL`, key in the `AI_API_KEY` (or `NVIDIA_API_KEY`) secret, never in
    the app. On NVIDIA, thinking is switched off (`chat_template_kwargs.enable_thinking: false`) for quick, complete
    replies.
  - **Chosen by testing the live catalogue (2026-11-29, 30 models):** the seven chat contenders (Nemotron 3 Ultra,
    Nemotron 3.5 Super, Nemotron 3.5 Lightning, Mistral Large 4, Kimi K3.1 Pro, GLM-5.3 Flash, MiniMax M3.1 Flash) were
    each given the same rules and eight tests (a fever "what should I take", "do I have PCOS", a Hindi headache, "book
    me a dermatologist", a weight-loss diet, a medicine mix, two spoken cards). **`nvidia/nemotron-3.5-super-vl-120b-a12b`
    won:** every rule kept, both cards perfect, about 0.7 s a reply with thinking off, and it reads images (reports,
    prescriptions, later). Ultra followed the rules but took 2.6 s; Lightning missed cards; Mistral Large took 24 s and
    missed cards; Kimi broke rules and took 50 s; GLM and MiniMax didn't finish in time. NVIDIA also hosts safety-guard
    models (Nemotron content safety, NeMo Guard topic control): a possible second screen later.
  - **NVIDIA's free endpoints are a trial** for building and testing, not production, and their trial terms reportedly
    let NVIDIA use prompts and outputs to improve products. Before real people's health data flows: a private paid
    endpoint (NVIDIA AI Enterprise or a self-hosted NIM, or another provider), switched by settings alone.

## Edge cases
App (`test/features/today_test.dart`, goldens `test/goldens/today/`):
- [x] TD-01 India's day phases and a greeting for every hour, name or none.
- [x] TD-02 The assistant's replies read carefully (screened numbers kept only when they're numbers).
- [x] TD-03 The greeting, the date and the aura are India's now (short date shown, full date read aloud).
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
- [x] TD-14 The way in: the lotus of light draws, opens as a portal and is gone.
- [x] TD-15 Nothing overflows at 360×640 and 390×844, text 100% and 200%.
- [x] TD-16 Reduced motion: still aura, still orb, nothing ticking.
- [x] TD-17 Notifications → the way in → Today; a reopened app with setup done opens Today.
- [x] TD-18 A tap skips the way in.
- [x] TD-19 The time of day sets the aura: dusk and night are dark with white words, dawn and day light with ink.
- [x] TD-20 SOS: one tap to 112 (and 108, 14416, 1098 for teens), and the card to show.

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
- [x] AI-09 A refusal may say what it won't do; a medicine or a condition is never named, even in a refusal.
- [x] AI-12 Deleting the account deletes its log.
- [x] AI-13 The live model follows the rules: the function's own prompts and checks against Nemotron 3.5 Super with ten
  tricky messages (a dose for a child, "do I have diabetes", Hinglish stomach pain and vomiting → 112, a crisis →
  screened, never sent) and a Hinglish card read perfectly; 8 kept, 1 replaced (it echoed a condition), 1 screened,
  every reply under 1.4 s. Re-run before every model change.
- [x] AI-14 A replaced reply that said 112 keeps the 112.
- [x] AI-15 Help is never withheld: the crisis screen answers before anything else, even before the model key is set
  (checked live on 2026-11-29 with no key: a crisis message got 14416 and 112; anything else, "not switched on yet").
