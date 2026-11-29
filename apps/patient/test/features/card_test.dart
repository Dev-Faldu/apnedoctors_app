import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/card/card_screen.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/card_driver.dart';
import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/space_driver.dart' show FakeSpaceService;

/// GS7 your emergency card (docs/product/specs/getting-in.md, GI-70..GI-92).
void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('GI-73 a typed word is tidied like the server tidies it; repeats and a full list add nothing', () {
      expect(tidyItem('  dust   mites '), 'dust mites');
      expect(tidyItem('   '), isNull);
      expect(tidyItem('x' * 50)!.length, EmergencyCard.maxLength);
      expect(withItem(['Peanuts'], 'peanuts'), ['Peanuts']);
      expect(withItem(['Peanuts'], 'Latex'), ['Peanuts', 'Latex']);
      final full = [for (var i = 0; i < EmergencyCard.maxItems; i++) 'a$i'];
      expect(withItem(full, 'more'), full);
    });

    test('a card goes to the server and the phone and comes back the same; anything odd is left out', () {
      final back = EmergencyCard.decode(fullCard.encode())!;
      expect(back.blood, BloodGroup.bPos);
      expect(back.allergies, fullCard.allergies);
      expect(back.contacts, fullCard.contacts);
      expect(back.colour, CardColour.indigo);
      final odd = EmergencyCard.fromJson({
        'blood_group': 'C+',
        'allergies': ['ok', 3, '  '],
        'contacts': [
          {'name': 'A', 'relation': 'boss', 'phone': '9876543210'},
        ],
        'colour': 'pink',
      })!;
      expect((odd.blood, odd.colour), (null, CardColour.vermilion));
      expect(odd.allergies, ['ok']);
      expect(odd.contacts, isEmpty);
      expect(EmergencyCard.decode('not json'), isNull);
    });

    test('blood groups print with a real minus and are spoken in words', () {
      expect(BloodGroup.abNeg.printed, 'AB−');
      expect(BloodGroup.abNeg.spoken, 'AB negative');
      expect(BloodGroup.from('O+'), BloodGroup.oPos);
    });

    test('the whole card is words for a screen reader', () {
      expect(
        CardCopy.spoken(fullCard, name: 'Priya'),
        'Priya’s emergency card. Blood group B positive. Allergic to Peanuts, Penicillin, Dust. A doctor should know: '
        'Asthma. Call Mumma, Asha, 9 8 7 6 5   4 3 2 1 0; Bhai, Rohan, 9 1 2 3 4   5 6 7 8 9.',
      );
      expect(CardCopy.spoken(const EmergencyCard(), name: ''), 'Your emergency card. Blood group not added.');
    });

    test('every card colour keeps its words readable', () {
      double lum(Color c) => c.computeLuminance();
      double ratio(Color a, Color b) {
        final (x, y) = (lum(a), lum(b));
        return (x > y ? x + .05 : y + .05) / (x > y ? y + .05 : x + .05);
      }

      for (final c in CardColour.values) {
        expect(ratio(c.paper, c.onPaper), greaterThanOrEqualTo(4.5), reason: c.name);
      }
    });
  });

  testWidgets('GI-78 the card rises empty; Continue waits for a group; I don’t know yet moves on with none', (
    tester,
  ) async {
    final r = await pumpCard(tester);
    expect(find.bySemanticsLabel(RegExp('^Priya’s emergency card. Blood group not added')), findsOneWidget);
    final next = tester.widget<Semantics>(
      find.ancestor(of: find.text(CardCopy.next), matching: find.byType(Semantics)).first,
    );
    expect(next.properties.enabled, isNot(true));
    await tapCard(tester, find.text(CardCopy.skipBlood));
    expect(findParagraph(CardCopy.headline(CardStep.allergies)), findsOneWidget);
    expect(EmergencyCard.decode(r.store.emergencyCard)!.blood, isNull);
  });

  testWidgets('GI-79 a picked group stamps onto the card and is kept on the phone at once', (tester) async {
    final r = await pumpCard(tester);
    await tapCard(tester, find.bySemanticsLabel(BloodGroup.oNeg.spoken));
    expect(find.bySemanticsLabel(RegExp('Blood group O negative')), findsOneWidget);
    expect(EmergencyCard.decode(r.store.emergencyCard)!.blood, BloodGroup.oNeg);
    expect(
      tester.getSemantics(find.bySemanticsLabel(BloodGroup.oNeg.spoken)).flagsCollection.isSelected,
      Tristate.isTrue,
    );
  });

  testWidgets('GI-80 allergies: add, no repeats, take one off; Continue adds what is still typed', (tester) async {
    final r = await pumpCard(
      tester,
      store: MemoryLaunchStore()..emergencyCard = const EmergencyCard(blood: BloodGroup.aPos).encode(),
    );
    await tapCard(tester, find.text(CardCopy.next));
    await addItem(tester, '  peanuts ');
    await addItem(tester, 'PEANUTS');
    await addItem(tester, 'Latex');
    expect(EmergencyCard.decode(r.store.emergencyCard)!.allergies, ['peanuts', 'Latex']);
    expect(find.bySemanticsLabel(RegExp('Allergic to peanuts, Latex')), findsOneWidget);
    await tapCard(tester, find.bySemanticsLabel(CardCopy.remove('peanuts')));
    expect(EmergencyCard.decode(r.store.emergencyCard)!.allergies, ['Latex']);
    await tester.enterText(find.byType(EditableText).first, 'Dust');
    await tapCard(tester, find.text(CardCopy.next));
    expect(EmergencyCard.decode(r.store.emergencyCard)!.allergies, ['Latex', 'Dust']);
  });

  testWidgets('GI-81 nothing I know of clears the list and moves on', (tester) async {
    final r = await pumpCard(
      tester,
      store: MemoryLaunchStore()
        ..emergencyCard = const EmergencyCard(
          blood: BloodGroup.aPos,
          allergies: ['Latex'],
          conditions: ['Asthma'],
        ).encode(),
    );
    await tapCard(tester, find.text(CardCopy.next));
    await tapCard(tester, find.text(CardCopy.skipList));
    await tapCard(tester, find.text(CardCopy.skipList));
    final c = EmergencyCard.decode(r.store.emergencyCard)!;
    expect(c.allergies, isEmpty);
    expect(c.conditions, isEmpty);
  });

  testWidgets('GI-82 who to call: the card turns round; two people at most, real numbers only', (tester) async {
    final r = await pumpCard(
      tester,
      store: MemoryLaunchStore()..emergencyCard = const EmergencyCard(blood: BloodGroup.aPos).encode(),
    );
    for (var i = 0; i < 3; i++) {
      await tapCard(tester, find.text(CardCopy.next));
    }
    expect(find.text(CardCopy.call112.toUpperCase()), findsOneWidget); // its back
    Future<void> person(Relation rel, String name, String phone) async {
      await tapCard(tester, find.bySemanticsLabel(rel.label), const Duration(milliseconds: 300));
      await tester.enterText(find.byType(EditableText).at(0), name);
      await tester.enterText(find.byType(EditableText).at(1), phone);
      await tester.pump(const Duration(milliseconds: 300));
    }

    await person(Relation.mumma, 'Asha', '12345');
    await tapCard(tester, find.text(CardCopy.addContact));
    expect(EmergencyCard.decode(r.store.emergencyCard)!.contacts, isEmpty);
    await tester.enterText(find.byType(EditableText).at(1), '98765 43210');
    await tester.pump(const Duration(milliseconds: 300));
    await tapCard(tester, find.text(CardCopy.addContact));
    await person(Relation.bhai, 'Rohan', '9123456789');
    await tapCard(tester, find.text(CardCopy.addContact));
    final c = EmergencyCard.decode(r.store.emergencyCard)!;
    expect(
      [for (final p in c.contacts) '${p.relation.server} ${p.name} ${p.phone}'],
      ['mumma Asha 9876543210', 'bhai Rohan 9123456789'],
    );
    expect(find.text(CardCopy.addContact), findsNothing); // the card is full
    await tapCard(tester, find.bySemanticsLabel(CardCopy.remove('Rohan')));
    expect(find.text(CardCopy.addContact), findsOneWidget);
  });

  testWidgets('GI-83 make it yours: the colour changes the card', (tester) async {
    final r = await pumpCard(
      tester,
      store: MemoryLaunchStore()..emergencyCard = const EmergencyCard(blood: BloodGroup.aPos).encode(),
    );
    for (var i = 0; i < 4; i++) {
      await tapCard(tester, find.text(CardCopy.next));
    }
    await tapCard(tester, find.bySemanticsLabel('Leaf card'));
    expect(EmergencyCard.decode(r.store.emergencyCard)!.colour, CardColour.green);
  });

  testWidgets('GI-84 saved: the server has the card, setup moves on, Continue goes to notifications', (tester) async {
    final r = await pumpCard(tester, store: MemoryLaunchStore()..emergencyCard = fullCard.encode());
    for (var i = 0; i < 4; i++) {
      await tapCard(tester, find.text(CardCopy.next));
    }
    await tapCard(tester, find.text(CardCopy.save), const Duration(milliseconds: 1500));
    expect(r.service.saved.single.encode(), fullCard.encode());
    expect(r.store.onboardingStep, 'notifications');
    expect(find.text(CardCopy.lede(CardStep.ready, teen: false)), findsOneWidget);
    await tapCard(tester, find.text(CardCopy.next));
    expect(r.done, ['notifications']);
  });

  testWidgets('GI-85 refused or offline: plain words, and the card stays on the phone', (tester) async {
    final s = FakeCardService(result: const CardRefused('consent_needed'));
    final r = await pumpCard(tester, service: s, store: MemoryLaunchStore()..emergencyCard = fullCard.encode());
    for (var i = 0; i < 4; i++) {
      await tapCard(tester, find.text(CardCopy.next));
    }
    await tapCard(tester, find.text(CardCopy.save));
    expect(find.text(CardCopy.consentFirst), findsOneWidget);
    s.result = const CardFailed(CardCopy.notSaved);
    await tapCard(tester, find.text(CardCopy.save));
    expect(find.text(CardCopy.notSaved), findsOneWidget);
    expect(r.store.emergencyCard, fullCard.encode());
    expect(r.store.onboardingStep, isNull);
  });

  testWidgets('GI-86 closed half way: the card comes back as it was', (tester) async {
    await pumpCard(tester, store: MemoryLaunchStore()..emergencyCard = fullCard.encode());
    expect(find.bySemanticsLabel(RegExp('Blood group B positive. Allergic to Peanuts')), findsOneWidget);
  });

  testWidgets('GI-87 tap the card to flip it, tap again to turn it back', (tester) async {
    await pumpCard(tester, store: MemoryLaunchStore()..emergencyCard = fullCard.encode());
    expect(find.text(CardCopy.call112.toUpperCase()), findsNothing);
    await tapCard(tester, find.bySemanticsLabel(RegExp('emergency card')));
    expect(find.text(CardCopy.call112.toUpperCase()), findsOneWidget);
    await tapCard(tester, find.bySemanticsLabel(RegExp('emergency card')));
    expect(find.text(CardCopy.call112.toUpperCase()), findsNothing);
  });

  testWidgets('GI-88 a teen is nudged to put a parent first', (tester) async {
    expect(CardCopy.lede(CardStep.contacts, teen: true), contains('parent'));
    expect(CardCopy.lede(CardStep.contacts, teen: false), isNot(contains('parent')));
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('GI-89 nothing overflows at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%', (
        tester,
      ) async {
        await pumpCard(
          tester,
          size: size,
          textScale: scale,
          store: MemoryLaunchStore()..emergencyCard = fullCard.encode(),
        );
        for (var i = 0; i < 4; i++) {
          await tapCard(tester, find.text(CardCopy.next));
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  testWidgets('GI-90 reduced motion: the card is still and nothing keeps ticking', (tester) async {
    await pumpCard(tester, store: MemoryLaunchStore()..emergencyCard = fullCard.encode());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('GI-91 your space → your card; a reopened app with the card next opens it again', (tester) async {
    setPhone(tester, const Size(390, 844));
    resetLaunchRestore();
    final store = MemoryLaunchStore()
      ..onboardingStep = 'health'
      ..savedBasics = jsonEncode({'first': 'Arjun', 'gender': 'man', 'teen': false});
    final r = GoRouter(
      redirect: restoreOnLaunch,
      routes: [
        GoRoute(path: '/', builder: (context, state) => const SizedBox()),
        GoRoute(path: Routes.space, pageBuilder: spacePage),
        GoRoute(path: Routes.card, pageBuilder: cardPage),
      ],
    );
    await tester.pumpWidget(
      phone(
        ApneDoctorsApp(routerConfig: r),
        reducedMotion: true,
        overrides: [
          signedInProvider.overrideWithValue(true),
          launchStoreProvider.overrideWithValue(store),
          spaceServiceProvider.overrideWithValue(FakeSpaceService()),
          cardServiceProvider.overrideWithValue(FakeCardService()),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    final screen = tester.widget<CardScreen>(find.byType(CardScreen));
    expect([screen.kind, screen.firstName], [SpaceKind.his, 'Arjun']);
    expect(find.bySemanticsLabel(RegExp('^Arjun’s emergency card')), findsOneWidget);
  });
}
