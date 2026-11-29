// The assistant's checks: the crisis screen first, replies never carrying diagnosis or medicine words, and a card read
// from someone's words keeping only what they actually said. Run:
//   deno test --allow-env --allow-read supabase/functions
import { assertEquals, assert } from 'jsr:@std/assert@1';
import { screen } from '../_shared/safety.ts';
import { chatPrompt, checkReply, earlyAnswer, readCard } from './assistant.ts';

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
