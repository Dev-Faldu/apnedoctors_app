// Your emergency card (GS7) and filling it from your words (GS7b): each step at 360x640 and 390x844, text at 100% and 200% (GI-60). Reduced motion, so every
// frame is exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/space/space.dart' show SpaceKind;

import '../support/card_driver.dart';
import '../support/fonts.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

Future<void> _top(WidgetTester tester) async {
  tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
  await tester.pump();
}

MemoryLaunchStore _with(EmergencyCard c) => MemoryLaunchStore()..emergencyCard = c.encode();

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

final Map<String, _Setup> _states = {
  'blood': (tester, size, scale, key) async {
    await pumpCard(tester, size: size, textScale: scale, key: key);
  },
  // GS7b: your card, from your words
  'words': (tester, size, scale, key) async {
    await pumpCard(tester, size: size, textScale: scale, key: key);
    await tapCard(tester, find.bySemanticsLabel(RegExp('^${WordsCopy.pill}')));
  },
  'words_heard': (tester, size, scale, key) async {
    await pumpCard(
      tester,
      size: size,
      textScale: scale,
      key: key,
      reader: FakeCardReader(
        answer: const CardHeard(
          EmergencyCard(
            blood: BloodGroup.bPos,
            allergies: ['Penicillin', 'Peanuts'],
            contacts: [CardContact(name: 'Asha', relation: Relation.mumma, phone: '9876543210')],
          ),
        ),
      ),
    );
    await tapCard(tester, find.bySemanticsLabel(RegExp('^${WordsCopy.pill}')));
    await tester.enterText(
      find.byType(EditableText).last,
      'I am B+, allergic to penicillin and peanuts. Mumma Asha 98765 43210',
    );
    await tester.pump();
    await tapCard(tester, find.text(WordsCopy.fill));
  },
  'words_screened': (tester, size, scale, key) async {
    await pumpCard(
      tester,
      size: size,
      textScale: scale,
      key: key,
      reader: FakeCardReader(
        answer: const CardScreened(
          "I'm really glad you told me. You don't have to carry this alone. Please talk to someone right now: "
          'Tele-MANAS is free, day and night, and private: 14416. If you\'re in danger, call 112.',
          ['14416', '112'],
        ),
      ),
    );
    await tapCard(tester, find.bySemanticsLabel(RegExp('^${WordsCopy.pill}')));
    await tester.enterText(find.byType(EditableText).last, 'i feel like i cant do this');
    await tester.pump();
    await tapCard(tester, find.text(WordsCopy.fill));
  },
  'blood_picked': (tester, size, scale, key) async {
    await pumpCard(tester, size: size, textScale: scale, key: key);
    await tapCard(tester, find.bySemanticsLabel(BloodGroup.bPos.spoken));
    await _top(tester);
  },
  'allergies': (tester, size, scale, key) async {
    await pumpCard(
      tester,
      size: size,
      textScale: scale,
      key: key,
      store: _with(const EmergencyCard(blood: BloodGroup.oNeg, allergies: ['Peanuts', 'Latex'])),
    );
    await tapCard(tester, find.text(CardCopy.next));
    await _top(tester);
  },
  'contacts': (tester, size, scale, key) async {
    await pumpCard(
      tester,
      size: size,
      textScale: scale,
      key: key,
      store: _with(fullCard.copyWith(contacts: [fullCard.contacts.first], colour: CardColour.vermilion)),
    );
    for (var i = 0; i < 3; i++) {
      await tapCard(tester, find.text(CardCopy.next));
    }
    await _top(tester);
  },
  'colour': (tester, size, scale, key) async {
    await pumpCard(
      tester,
      size: size,
      textScale: scale,
      key: key,
      store: _with(fullCard),
      kind: SpaceKind.his,
      name: 'Arjun',
    );
    for (var i = 0; i < 4; i++) {
      await tapCard(tester, find.text(CardCopy.next));
    }
    await _top(tester);
  },
  'ready': (tester, size, scale, key) async {
    await pumpCard(
      tester,
      size: size,
      textScale: scale,
      key: key,
      store: _with(fullCard.copyWith(colour: CardColour.haldi)),
    );
    for (var i = 0; i < 4; i++) {
      await tapCard(tester, find.text(CardCopy.next));
    }
    await tapCard(tester, find.text(CardCopy.save), const Duration(milliseconds: 1500));
    await _top(tester);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('your card ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('card/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
