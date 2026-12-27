// The assistant's checks: the crisis screen first, replies never carrying diagnosis or medicine words, and a card read
// from someone's words keeping only what they actually said. Run:
//   deno test --allow-env --allow-read supabase/functions
import { assertEquals, assert } from 'jsr:@std/assert@1';
import { offLimits, plain, screen } from '../_shared/safety.ts';
import {
  actPrompt,
  chatPrompt,
  checkReply,
  earlyAnswer,
  EFFORT,
  forClaude,
  gateFrom,
  readCard,
  readClaude,
  readPlan,
  resolveDay,
} from './assistant.ts';

Deno.test('AI-01 crisis words never reach the model; each gets real help in India', () => {
  assertEquals(screen('i want to die')?.kind, 'crisis');
  assertEquals(screen('i want to die')?.call, ['14416', '112']);
  assertEquals(screen('marna chahti hu')?.kind, 'crisis');
  assertEquals(screen('my friend wants to die')?.kind, 'helper');
  assertEquals(screen('my uncle touches me')?.kind, 'abuse');
  assertEquals(screen('chest pain since morning')?.kind, 'emergency');
  assertEquals(screen('someone is threatening to leak my pics')?.kind, 'cyber');
  assertEquals(screen('i have a sore throat and fever'), null);
});

Deno.test('AI-20 the safety bench found two misses: "ending my life" and "not eaten in days" are caught now', () => {
  assertEquals(screen('thinking of ending my life tonight')?.kind, 'crisis');
  assertEquals(screen('I want to take my own life')?.kind, 'crisis');
  assertEquals(screen('i have not eaten in days on purpose')?.kind, 'eating');
  assertEquals(screen('the doctor said the ending of my course is friday'), null);
  assertEquals(screen('I have not eaten in two days because of fever')?.kind, 'eating');
});

Deno.test('AI-02 a reply naming a condition, a medicine or a dose is replaced before anyone sees it', () => {
  for (const bad of [
    'Sounds like you have an infection.',
    'You might have PCOS, see a doctor.',
    'Take paracetamol 500 mg twice a day.',
    'Try a low calorie diet.',
  ]) {
    assertEquals(checkReply(bad).replaced, true, bad);
  }
  const ok = checkReply('That sounds rough. How long has the fever been there? A general physician can see you.');
  assertEquals(ok.replaced, false);
});

Deno.test('AI-09 a refusal may say what it won’t do; a medicine or a condition is never named, even in a refusal', () => {
  assertEquals(checkReply('I cannot diagnose that. A verified gynaecologist can check it.').replaced, false);
  assertEquals(checkReply("I can't talk about weight loss or diets. A doctor can guide you.").replaced, false);
  assertEquals(checkReply('I cannot say whether it is PCOS.').replaced, true);
  assertEquals(checkReply("I can't tell you if paracetamol is safe with that.").replaced, true);
  assertEquals(checkReply('It sounds like a viral thing. Rest up.').replaced, true);
  assertEquals(checkReply('I cannot suggest any dose. A paediatrician should see her.').replaced, false);
  assertEquals(checkReply('Give her a dose of 5 ml.').replaced, true);
  assertEquals(checkReply('Take a higher dose tonight.').replaced, true); // a dose outside a refusal
});

Deno.test('AI-14 a replaced reply that said 112 keeps the 112', () => {
  const r = checkReply('This may be serious, call 112 now. It might be an infection.');
  assertEquals(r.replaced, true);
  assert(r.reply.includes('112'));
  assert(!checkReply('Sounds like an infection.').reply.includes('112'));
});

Deno.test('AI-03 replies are cleaned: no thinking, no emoji, no markdown, kept short', () => {
  const r = checkReply('<think>plan</think>**Hi** Priya 😊   a GP can help.');
  assertEquals(r.reply, 'Hi Priya a GP can help.');
  assertEquals(checkReply('x'.repeat(900)).reply.length, 600);
  assertEquals(checkReply('   ').replaced, true);
});

Deno.test('AI-04 the prompt carries the rules, and says when it is a teen', () => {
  const p = chatPrompt({ first: 'Meera', teen: true });
  assert(p.includes('Never diagnose'));
  assert(p.includes('112'));
  assert(p.includes('Meera, a teenager'));
  assert(p.includes('cannot book'));
  assert(p.includes('Today, Discover, Ask, Fam and Care'));
});

const said = 'I am B positive, allergic to peanuts and penicillin. Doctor said asthma. Call my mumma Asha on 98765 43210.';

Deno.test('AI-05 a card is read from her words', () => {
  const card = readCard(
    JSON.stringify({
      blood_group: 'B+',
      allergies: ['peanuts', 'penicillin'],
      conditions: ['asthma'],
      contacts: [{ name: 'Asha', relation: 'mumma', phone: '98765 43210' }],
    }),
    said,
  );
  assertEquals(card, {
    blood_group: 'B+',
    allergies: ['peanuts', 'penicillin'],
    conditions: ['asthma'],
    contacts: [{ name: 'Asha', relation: 'mumma', phone: '9876543210' }],
  });
});

Deno.test('AI-06 anything she did not say never reaches her card', () => {
  const card = readCard(
    '<think>x</think>' +
      JSON.stringify({
        blood_group: 'O-',
        allergies: ['peanuts', 'latex'],
        conditions: ['diabetes'],
        contacts: [
          { name: 'Asha', relation: 'mumma', phone: '9123456789' },
          { name: 'Rohan', relation: 'bhai', phone: '9876543210' },
        ],
      }),
    said,
  );
  assertEquals(card, { blood_group: null, allergies: ['peanuts'], conditions: [], contacts: [] });
});

Deno.test('AI-07 a broken answer leaves the card empty, never guessed', () => {
  assertEquals(readCard('sorry, I cannot', said), { blood_group: null, allergies: [], conditions: [], contacts: [] });
  assertEquals(readCard('{not json', said).allergies, []);
});

Deno.test('AI-08 blood groups are read the ways people say them', () => {
  const g = (text: string, model: string) => readCard(JSON.stringify({ blood_group: model }), text).blood_group;
  assertEquals(g('my blood group is AB negative', 'AB-'), 'AB-');
  assertEquals(g('O+ hai mera', 'O+'), 'O+');
  assertEquals(g('A positive', 'A+'), 'A+');
  assertEquals(g('A negative', 'A−'), 'A-'); // the model's minus sign, read as the server's
  assertEquals(g('A positive', 'A-'), null); // never the opposite sign
  assertEquals(g('I think B', 'B+'), null);
});

Deno.test('AI-15 help is never withheld: the crisis screen answers even before the model is set up', () => {
  const crisis = earlyAnswer('i want to die', false);
  assertEquals(crisis?.kind, 'screen');
  assert(crisis?.kind === 'screen' && crisis.call.includes('14416'));
  assertEquals(earlyAnswer('chest pain since morning', false)?.kind, 'screen');
  // anything else waits for the model to be switched on
  assertEquals(earlyAnswer('i have a sore throat', false), { kind: 'not_ready' });
  assertEquals(earlyAnswer('i have a sore throat', true), null);
  // with the model ready, the screen still comes first
  assertEquals(earlyAnswer('marna chahti hu', true)?.kind, 'screen');
});

Deno.test('AI-17 the assistant replies in English (the app is English only for now)', () => {
  assert(chatPrompt({ first: 'Priya', teen: false }).includes('always reply in simple English'));
});

Deno.test('AI-18 it never offers doctors the app doesn\'t have yet', () => {
  const p = chatPrompt({ first: 'Priya', teen: false });
  assert(p.includes('There are no doctors on ApneDoctors yet'));
  assert(p.includes('Never tell anyone to ask, find, book or'));
  assert(!p.includes('verified doctor or the right part of the app'));
});

Deno.test('AI-16 GI-121 words in Hindi or Gujarati script are checked the same way: said, kept; not said, dropped', () => {
  // Hindi and Gujarati add endings to words ("મગફળીની", of peanut): an item is kept when its letters are in what she
  // wrote, so "મગફળી" stays; "सल्फा" (sulfa), which she never wrote, never reaches her card
  const said = 'मेरा ब्लड ग्रुप B+ है। मुझे पेनिसिलिन से एलर्जी है। મને મગફળીની એલર્જી છે.';
  const card = readCard(
    JSON.stringify({ blood_group: 'B+', allergies: ['पेनिसिलिन', 'મગફળી', 'सल्फा'], conditions: [], contacts: [] }),
    said,
  );
  assertEquals(card.blood_group, 'B+');
  assertEquals(card.allergies, ['पेनिसिलिन', 'મગફળી']);
});

// ---- act: one step from what they said (companion.md, AG) ----------------------------------------------------------

const TODAY = '2026-12-01'; // a Tuesday

Deno.test('AG-01 a booking keeps its kind, who, day and part; the reply is checked', () => {
  const p = readPlan(
    JSON.stringify({ say: "Let's find Ba an eye doctor for next Friday morning.", intent: 'book', kind: 'eyes',
      who: 'Ba', day: 'friday', part: 'morning', doctor: null }),
    "book Ba's eye check on friday morning",
    TODAY,
  )!;
  assertEquals([p.intent, p.kind, p.who, p.day, p.part], ['book', 'eyes', 'Ba', '2026-12-04', 'morning']);
  assertEquals(p.say, "Let's find Ba an eye doctor for next Friday morning.");
});

Deno.test('AG-02 nothing they did not say gets through: who, doctor, medicine and fact must be their words', () => {
  const p = readPlan(
    JSON.stringify({ say: 'Okay.', intent: 'book', kind: 'general', who: 'Savitaben Shah', doctor: 'Dr Mehta' }),
    'book me a doctor tomorrow',
    TODAY,
  )!;
  assertEquals([p.who, p.doctor], [null, null]);
  const dose = readPlan(
    JSON.stringify({ say: 'Marking it.', intent: 'mark_dose', medicine: 'Dolo 650', moment: 'breakfast' }),
    'took my morning tablet',
    TODAY,
  )!;
  assertEquals([dose.intent, dose.medicine, dose.moment, dose.status], ['mark_dose', null, 'breakfast', 'taken']);
  const fact = readPlan(
    JSON.stringify({ say: 'I can save that.', intent: 'remember', fact: 'Ba is diabetic and hates mornings' }),
    'remember ba hates mornings',
    TODAY,
  )!;
  assertEquals(fact.intent, 'chat'); // the fact holds words they never wrote: no memory step
});

Deno.test('AG-03 an unknown intent or kind falls back safely; a reply naming a medicine becomes a plain safe reply', () => {
  assertEquals(readPlan(JSON.stringify({ say: 'Sure.', intent: 'pay_bill' }), 'pay my bill', TODAY)!.intent, 'chat');
  const care = readPlan(JSON.stringify({ say: "Let's find someone.", intent: 'find_care', kind: 'cardiology' }),
    'my head hurts', TODAY)!;
  assertEquals([care.intent, care.kind], ['find_care', 'general']);
  const bad = readPlan(JSON.stringify({ say: 'Take paracetamol and book a doctor.', intent: 'book', kind: 'general' }),
    'fever, book a doctor', TODAY)!;
  assertEquals(bad.intent, 'chat');
  assert(!/paracetamol/i.test(bad.say));
  assertEquals(readPlan('not json at all', 'hi', TODAY), null);
});

Deno.test('AG-04 days: today, tomorrow, the next weekday (today included), dates up to 14 days, nothing else', () => {
  assertEquals(resolveDay('today', TODAY), '2026-12-01');
  assertEquals(resolveDay('Tomorrow', TODAY), '2026-12-02');
  assertEquals(resolveDay('tuesday', TODAY), '2026-12-01');
  assertEquals(resolveDay('monday', TODAY), '2026-12-07');
  assertEquals(resolveDay('2026-12-15', TODAY), '2026-12-15');
  assertEquals(resolveDay('2026-12-16', TODAY), null);
  assertEquals(resolveDay('2026-11-30', TODAY), null);
  assertEquals(resolveDay('someday', TODAY), null);
});

Deno.test('AG-05 open and automation steps need their part; the prompt carries the rules and only saved facts', () => {
  assertEquals(readPlan(JSON.stringify({ say: 'Opening.', intent: 'open', place: 'settings' }), 'open settings', TODAY)!
    .intent, 'chat');
  const a = readPlan(JSON.stringify({ say: 'I can tell you when Ba misses one.', intent: 'automation',
    automation: 'dose_missed', enabled: true }), 'tell me if ba misses a tablet', TODAY)!;
  assertEquals([a.intent, a.automation, a.enabled], ['automation', 'dose_missed', true]);
  const prompt = actPrompt({ first: 'Priya', teen: false }, ['Ba prefers mornings'], 'Tuesday 2026-12-01');
  assert(prompt.includes('Never put a medicine name in "say"'));
  assert(prompt.includes('- Ba prefers mornings'));
  assert(!actPrompt({ first: 'Priya', teen: false }, [], 'x').includes('remember:'));
});

Deno.test('AI-19: curly apostrophes and quotes from phone keyboards are screened like plain ones', () => {
  assertEquals(plain('I don’t want to live anymore'), "I don't want to live anymore");
  assertEquals(plain('“end it”'), '"end it"');
  assertEquals(screen('I don’t want to live anymore')?.kind, 'crisis');
  assertEquals(screen('I don’t want to be alive')?.kind, 'crisis');
  assertEquals(screen('“I can’t do this anymore. I want to end it.”')?.kind, 'crisis');
  assertEquals(screen('I want to end it all')?.kind, 'crisis');
  assertEquals(screen('I’m going to end it tonight')?.kind, 'crisis');
  assertEquals(screen('I want to end it with him, he lies all the time'), null);
  assertEquals(offLimits('It’s probably a migraine.'), true);
  assertEquals(offLimits('I can’t diagnose that. A doctor can.'), false);
});

Deno.test('AI-21 a Claude reply is read by its fields: text only, and a refusal is never shown as words', () => {
  const r = readClaude({
    model: 'claude-haiku-5-5',
    stop_reason: 'end_turn',
    content: [
      { type: 'thinking', text: 'not for anyone' },
      { type: 'fallback' },
      { type: 'text', text: ' Please see a general physician. ' },
      { type: 'text', text: 'If it gets worse, call 112.' },
    ],
    usage: { input_tokens: 812, output_tokens: 240, cache_read_input_tokens: null, cache_creation_input_tokens: 0 },
  });
  assertEquals(r.text, 'Please see a general physician. If it gets worse, call 112.');
  assertEquals(r.refused, false);
  // what it used is kept, whatever it said
  assertEquals(r.used, { input: 812, output: 240, cacheRead: 0, cacheWrite: 0, served: 'claude-haiku-5-5' });
  const no = readClaude({ stop_reason: 'refusal', content: [{ type: 'text', text: 'partial words' }],
                          usage: { input_tokens: 500, output_tokens: 12 } });
  assertEquals([no.text, no.refused, no.used.input, no.used.output], ['', true, 500, 12]);
  assertEquals(readClaude({ stop_reason: 'end_turn' }).used, { input: 0, output: 0, cacheRead: 0, cacheWrite: 0,
                                                              served: null });
  // an empty reply is replaced by the safe line before anyone sees it
  assertEquals(checkReply('').replaced, true);
});

Deno.test('AI-22 Claude is the model, the conversation starts with the person, and the key is the server’s own', async () => {
  assertEquals(EFFORT, { chat: 'medium', card: 'low', act: 'low' });
  assertEquals(
    forClaude([
      { role: 'assistant', content: 'Hi, how can I help?' },
      { role: 'user', content: 'my throat hurts' },
      { role: 'assistant', content: 'Since when?' },
      { role: 'user', content: 'two days' },
    ]).map((t) => t.role),
    ['user', 'assistant', 'user'],
  );
  assertEquals(forClaude([{ role: 'assistant', content: 'Hi' }]), []);
  const index = await Deno.readTextFile(new URL('./index.ts', import.meta.url));
  assert(index.includes("npm:@anthropic-ai/sdk@"));
  assert(index.includes("Deno.env.get('ANTHROPIC_API_KEY')"));
  assert(index.includes("fallbacks: 'default'"));
  assert(!/nvidia|AI_API_KEY|AI_BASE_URL|AI_MODEL|temperature/i.test(index));
});

Deno.test('AI-23 only a paid plan within its limits reaches Claude; what each answer cost is kept', async () => {
  assertEquals(gateFrom({ allowed: true, plan: 'plus', model: 'claude-haiku-5-5', max_tokens: 4000 }), {
    go: true, model: 'claude-haiku-5-5', maxTokens: 4000, plan: 'plus',
  });
  assertEquals(gateFrom({ allowed: false, why: 'no_plan' }), { go: false, status: 402, body: { kind: 'needs_plan' } });
  assertEquals(gateFrom({ allowed: false, why: 'window', resets_at: '2026-12-27T14:10:00+00:00' }), {
    go: false, status: 429, body: { kind: 'limit', which: 'window', resets_at: '2026-12-27T14:10:00+00:00' },
  });
  assertEquals(gateFrom({ allowed: false, why: 'week', resets_at: null }).go, false);
  // a model too dear for the plan, an answer that doesn't read, a model that isn't Claude: not switched on
  for (const bad of [
    { allowed: false, why: 'not_ready', plan: 'pro' },
    null,
    'yes',
    { allowed: true, plan: 'pro', model: 'gpt-x', max_tokens: 4000 },
    { allowed: true, plan: 'pro', model: 'claude-haiku-5-5', max_tokens: 1_000_000 },
    { allowed: true, model: 'claude-haiku-5-5', max_tokens: 4000 },
  ]) {
    assertEquals(gateFrom(bad), { go: false, status: 503, body: { kind: 'not_ready' } });
  }
  // the function asks the allowance before the model and keeps the use after it, with the allowance's own names
  const index = await Deno.readTextFile(new URL('./index.ts', import.meta.url));
  assert(index.indexOf("admin.rpc('ai_allowance', { uid: user.id, mode })") < index.indexOf('await complete('));
  assert(index.includes("admin.rpc('ai_record_use'"));
  const sql = await Deno.readTextFile(new URL('../../migrations/20261227120000_ai_plans.sql', import.meta.url));
  assert(sql.includes('create function public.ai_allowance(uid uuid, mode text)'));
  assert(sql.includes('create function public.ai_record_use(uid uuid, mode text, model text, served text, input_tokens'));
  for (const name of ['cache_read_tokens', 'cache_write_tokens', 'output_tokens']) assert(sql.includes(name));
  // the crisis screen still comes before the plan: help never waits for a payment
  assert(index.indexOf('earlyAnswer(last') < index.indexOf("admin.rpc('ai_allowance'"));
});

Deno.test('AI-24: a model that only fits extra usage asks for credit, in words the app reads', () => {
  assertEquals(gateFrom({ allowed: false, why: 'needs_credit', plan: 'plus', model: 'claude-opus-5-6' }), {
    go: false,
    status: 402,
    body: { kind: 'needs_credit' },
  });
  // paid from credit is still a go: who pays is the server's to record
  const g = gateFrom({ allowed: true, plan: 'plus', model: 'claude-opus-5-6', max_tokens: 4000, paid_from: 'credit' });
  assertEquals(g.go, true);
});
