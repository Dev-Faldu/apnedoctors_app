import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/card/card_screen.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/parent/parent.dart' show openerProvider;
import 'package:apnedoctors/features/space/space.dart' show SpaceKind;

import 'harness.dart';

/// Stands in for the server's side of the card: answers [result] and remembers every card saved.
class FakeCardService implements CardService {
  FakeCardService({this.result = const CardSaved('notifications')});
  CardResult result;
  final saved = <EmergencyCard>[];

  @override
  Future<CardResult> save(EmergencyCard card) async {
    saved.add(card);
    return result;
  }

  @override
  Future<EmergencyCard?> load() async => saved.isEmpty ? null : saved.last;
}

/// Stands in for the assistant reading someone's words: answers [answer] (or holds until [pending] completes), and
/// remembers every read.
class FakeCardReader implements CardReader {
  FakeCardReader({this.answer = const CardHeard(EmergencyCard()), this.hold = false});
  CardRead answer;
  bool hold;
  final reads = <String>[];
  Completer<CardRead>? pending;

  @override
  Future<CardRead> read(String words) {
    reads.add(words);
    if (hold) {
      pending = Completer<CardRead>();
      return pending!.future;
    }
    return Future.value(answer);
  }
}

/// Opens the card builder on its own, the card risen into place.
Future<
  ({MemoryLaunchStore store, FakeCardService service, List<String> done, FakeCardReader reader, List<Uri> dialled})
>
pumpCard(
  WidgetTester tester, {
  SpaceKind kind = SpaceKind.her,
  bool teen = false,
  String name = 'Priya',
  Size size = const Size(390, 844),
  FakeCardService? service,
  MemoryLaunchStore? store,
  FakeCardReader? reader,
  bool reduced = true,
  double textScale = 1,
  Key? key,
}) async {
  setPhone(tester, size);
  final st = store ?? MemoryLaunchStore();
  final s = service ?? FakeCardService();
  final done = <String>[];
  final rd = reader ?? FakeCardReader();
  final dialled = <Uri>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        CardScreen(kind: kind, teen: teen, firstName: name, onDone: done.add),
        overrides: [
          cardServiceProvider.overrideWithValue(s),
          launchStoreProvider.overrideWithValue(st),
          porcelainHomeProvider.overrideWithValue(false),
          cardReaderProvider.overrideWithValue(rd),
          openerProvider.overrideWithValue((uri) async {
            dialled.add(uri);
            return true;
          }),
        ],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 1400));
  return (store: st, service: s, done: done, reader: rd, dialled: dialled);
}

Future<void> tapCard(WidgetTester tester, Finder f, [Duration d = const Duration(milliseconds: 900)]) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(d);
}

/// Types into the field that has focus (or the first one) and adds it.
Future<void> addItem(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText).first, text);
  await tester.pump();
  await tapCard(tester, find.bySemanticsLabel(CardCopy.add), const Duration(milliseconds: 500));
}

/// A filled card, for renders.
const fullCard = EmergencyCard(
  blood: BloodGroup.bPos,
  allergies: ['Peanuts', 'Penicillin', 'Dust'],
  conditions: ['Asthma'],
  contacts: [
    CardContact(name: 'Asha', relation: Relation.mumma, phone: '9876543210'),
    CardContact(name: 'Rohan', relation: Relation.bhai, phone: '9123456789'),
  ],
  colour: CardColour.indigo,
);
