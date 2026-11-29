import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/card/card.dart';

import '../support/card_driver.dart';
import '../support/fonts.dart';

const _heard = EmergencyCard(
  blood: BloodGroup.bPos,
  allergies: ['Penicillin', 'Dust'],
  contacts: [CardContact(name: 'Asha', relation: Relation.mumma, phone: '9876543210')],
);

Future<void> openSheet(WidgetTester tester) => tapCard(tester, find.bySemanticsLabel(RegExp('^${WordsCopy.pill}')));

Future<void> say(WidgetTester tester, String words) async {
  await tester.enterText(find.byType(EditableText).last, words);
  await tester.pump();
  await tapCard(tester, find.text(WordsCopy.fill));
}

/// Your card, from your words (docs/product/specs/getting-in.md, GS7b, GI-121–GI-134).
void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('GI-130 the assistant\'s answer read carefully: only Indian mobiles with a name; words tidied', () {
      final r = cardReadFrom({
        'kind': 'card',
        'card': {
          'blood_group': 'O-',
          'allergies': ['  peanuts  ', '', 7],
          'conditions': ['asthma'],
          'contacts': [
            {'name': 'Asha', 'relation': 'mumma', 'phone': '98765 43210'},
            {'name': 'Ravi', 'relation': 'chacha', 'phone': '9123456780'},
            {'name': '', 'relation': 'papa', 'phone': '9988776655'},
            {'name': 'Bad', 'relation': 'papa', 'phone': '1234567890'},
          ],
        },
      });
      final h = (r as CardHeard).heard;
      expect(h.blood, BloodGroup.oNeg);
      expect(h.allergies, ['peanuts']);
      expect(h.conditions, ['asthma']);
      expect(
        [for (final c in h.contacts) '${c.name} ${c.relation.name} ${c.phone}'],
        ['Asha mumma 9876543210', 'Ravi other 9123456780'],
      );
    });

    test('GI-123 GI-124 GI-125 GI-131 the other answers', () {
      final s = cardReadFrom({
        'kind': 'screen',
        'reply': 'Please talk to someone now.',
        'call': ['14416', 112, '112'],
      });
      expect((s as CardScreened).call, ['14416', '112']);
      for (final w in ['not_ready', 'consent_needed', 'slow_down']) {
        expect((cardReadFrom({'kind': w}) as CardReadProblem).word, w);
      }
      expect((cardReadFrom({'kind': 'weird'}) as CardReadProblem).word, 'failed');
      expect((cardReadFrom('nope') as CardReadProblem).word, 'failed');
      expect((cardReadFrom({'kind': 'card'}) as CardReadProblem).word, 'failed');
    });

    test('GI-128 what was heard joins the card: nothing removed, once each, within the card\'s limits', () {
      const card = EmergencyCard(
        blood: BloodGroup.aPos,
        allergies: ['dust'],
        contacts: [CardContact(name: 'Ravi', relation: Relation.papa, phone: '9123456780')],
      );
      final m = mergeHeard(card, _heard);
      expect(m.blood, BloodGroup.bPos, reason: 'a blood group they said replaces the one picked');
      expect(m.allergies, ['dust', 'Penicillin'], reason: 'Dust was there already, in any case');
      expect([for (final c in m.contacts) c.name], ['Ravi', 'Asha']);
      // no blood group said: the one picked stays
      expect(mergeHeard(card, const EmergencyCard(allergies: ['latex'])).blood, BloodGroup.aPos);
      // two people already: nobody more; the same number never twice
      final two = card.copyWith(
        contacts: [
          ...card.contacts,
          const CardContact(name: 'Didi', relation: Relation.didi, phone: '9000011111'),
        ],
      );
      expect(mergeHeard(two, _heard).contacts.length, 2);
      expect(mergeHeard(card, EmergencyCard(contacts: [card.contacts.first])).contacts.length, 1);
      // still at most twelve
      final full = EmergencyCard(allergies: [for (var i = 0; i < 12; i++) 'a$i']);
      expect(mergeHeard(full, _heard).allergies.length, 12);
      expect(heardNothing(const EmergencyCard()), isTrue);
      expect(heardNothing(_heard), isFalse);
    });
  });

  testWidgets('GS7b on the card\'s first step: say it, see what was heard, put it on the card', (tester) async {
    final r = await pumpCard(tester, reader: FakeCardReader(answer: const CardHeard(_heard)));
    await openSheet(tester);
    expect(find.text(WordsCopy.mic), findsOneWidget);
    await say(tester, 'I am B+, allergic to penicillin and dust. Call my mumma Asha 98765 43210');
    expect(r.reader.reads.single, contains('penicillin'));
    expect(find.text('Penicillin'), findsOneWidget);
    expect(find.text('Mumma · Asha · 98765 43210'), findsOneWidget);
    await tapCard(tester, find.text(WordsCopy.apply));
    final card = EmergencyCard.decode(r.store.emergencyCard)!;
    expect(card.blood, BloodGroup.bPos);
    expect(card.allergies, ['Penicillin', 'Dust']);
    expect(card.contacts.single.phone, '9876543210');
    // blood and someone to call are there: on to making it yours
    expect(find.text(CardCopy.save), findsOneWidget);
  });

  testWidgets('GI-127 something heard that isn\'t right is removed before it touches the card', (tester) async {
    final r = await pumpCard(tester, reader: FakeCardReader(answer: const CardHeard(_heard)));
    await openSheet(tester);
    await say(tester, 'B+ penicillin dust, mumma Asha 9876543210');
    await tapCard(tester, find.bySemanticsLabel(WordsCopy.remove('Dust')), const Duration(milliseconds: 300));
    await tapCard(tester, find.bySemanticsLabel(WordsCopy.remove('B positive')), const Duration(milliseconds: 300));
    await tapCard(tester, find.text(WordsCopy.apply));
    final card = EmergencyCard.decode(r.store.emergencyCard)!;
    expect(card.allergies, ['Penicillin']);
    expect(card.blood, isNull);
    // no blood group: the builder stays on it
    expect(find.text(CardCopy.skipBlood), findsOneWidget);
  });

  testWidgets('GI-127 everything removed: nothing to put on the card', (tester) async {
    await pumpCard(
      tester,
      reader: FakeCardReader(answer: const CardHeard(EmergencyCard(allergies: ['Dust']))),
    );
    await openSheet(tester);
    await say(tester, 'dust');
    await tapCard(tester, find.bySemanticsLabel(WordsCopy.remove('Dust')), const Duration(milliseconds: 300));
    await tapCard(tester, find.text(WordsCopy.apply));
    expect(find.text(WordsCopy.heardTitle.replaceAll('\n', ' ')), findsNothing);
    expect(find.text(WordsCopy.apply), findsOneWidget, reason: 'still on the sheet: nothing happened');
  });

  testWidgets('GI-122 nothing for a card: says so; the words stay', (tester) async {
    await pumpCard(tester, reader: FakeCardReader());
    await openSheet(tester);
    await say(tester, 'hello there');
    expect(find.text(WordsCopy.nothing), findsOneWidget);
    expect(find.text('hello there'), findsOneWidget);
  });

  testWidgets('GI-123 crisis words: real help with one-tap calls; nothing goes on the card', (tester) async {
    final r = await pumpCard(
      tester,
      reader: FakeCardReader(answer: const CardScreened('Please talk to someone right now.', ['14416', '112'])),
    );
    await openSheet(tester);
    await say(tester, 'i dont want to live');
    expect(find.text('Please talk to someone right now.'), findsOneWidget);
    await tapCard(tester, find.bySemanticsLabel(WordsCopy.call('14416')));
    expect(r.dialled, [Uri(scheme: 'tel', path: '14416')]);
    expect(r.store.emergencyCard, isNull);
  });

  for (final (word, line) in [
    ('not_ready', WordsCopy.notReady),
    ('consent_needed', WordsCopy.consent),
    ('slow_down', WordsCopy.slowDown),
    ('failed', WordsCopy.failed),
  ]) {
    testWidgets('GI-124 GI-125 GI-131 when it can\'t read it ($word): plainly, the words kept', (tester) async {
      await pumpCard(tester, reader: FakeCardReader(answer: CardReadProblem(word)));
      await openSheet(tester);
      await say(tester, 'B+ allergic to dust');
      expect(find.text(line), findsOneWidget);
      expect(find.text('B+ allergic to dust'), findsOneWidget);
    });
  }

  testWidgets('GI-126 a teen fills their card the same way', (tester) async {
    final r = await pumpCard(tester, teen: true, reader: FakeCardReader(answer: const CardHeard(_heard)));
    await openSheet(tester);
    await say(tester, 'B+ penicillin dust, mumma Asha 9876543210');
    await tapCard(tester, find.text(WordsCopy.apply));
    expect(EmergencyCard.decode(r.store.emergencyCard)?.blood, BloodGroup.bPos);
  });

  testWidgets('GI-129 the words stop at 600 characters', (tester) async {
    await pumpCard(tester);
    await openSheet(tester);
    await tester.enterText(find.byType(EditableText).last, 'a' * 700);
    await tester.pump();
    final field = tester.widget<EditableText>(find.byType(EditableText).last);
    expect(field.controller.text.length, WordsCopy.maxLength);
  });

  testWidgets('GI-132 Fill my card tapped twice reads once', (tester) async {
    final reader = FakeCardReader(hold: true);
    await pumpCard(tester, reader: reader);
    await openSheet(tester);
    await tester.enterText(find.byType(EditableText).last, 'B+');
    await tester.pump();
    await tester.tap(find.text(WordsCopy.fill));
    await tester.pump();
    await tester.tap(find.byType(EditableText).last, warnIfMissed: false);
    await tester.tap(find.text(WordsCopy.reading), warnIfMissed: false);
    await tester.pump();
    expect(reader.reads.length, 1);
    reader.pending!.complete(const CardHeard(EmergencyCard(blood: BloodGroup.bPos)));
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Close leaves the card as it was', (tester) async {
    final r = await pumpCard(tester);
    await openSheet(tester);
    await tapCard(tester, find.text(WordsCopy.close));
    expect(find.text(WordsCopy.fill), findsNothing);
    expect(r.store.emergencyCard, isNull);
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('GI-133 nothing overflows at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%', (
        tester,
      ) async {
        await pumpCard(
          tester,
          size: size,
          textScale: scale,
          reader: FakeCardReader(answer: const CardHeard(_heard)),
        );
        expect(tester.takeException(), isNull);
        await openSheet(tester);
        expect(tester.takeException(), isNull);
        await say(tester, 'B+ penicillin dust, mumma Asha 9876543210');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('GI-134 reduced motion: the sheet is simply there, nothing keeps ticking', (tester) async {
    await pumpCard(tester);
    await openSheet(tester);
    expect(find.text(WordsCopy.fill), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
