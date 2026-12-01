// The companion, wave A (docs/product/specs/companion.md): a step waiting for her yes in Ask, the step done, Today's
// Handled for you, the inbox, You → AI and automation, and SOS done properly. At 360x640 and 390x844, text 100% and
// 200%. Reduced motion.
//   flutter test --update-goldens test/goldens
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/companion/agent.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/practice.dart' show HoursRange;
import 'package:apnedoctors/features/today/today.dart';

import '../support/card_driver.dart' show fullCard;
import '../support/companion_driver.dart';
import '../support/fonts.dart';
import '../support/returning_driver.dart';
import '../support/today_driver.dart' show FakeAskService;

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

const _ba = Person(id: 'p-ba', name: 'Savitaben Shah', relation: 'grandmother', birthYear: 1948);
final _tomorrow = istDay(bookNow).add(const Duration(days: 1));

final _moments = [
  InboxMoment(
    id: 'm1',
    kind: AutoKind.newPlan,
    title: 'Asha Rao’s plan is here.',
    body: 'Its 2 medicines are placed in the day already. Check they look right.',
    at: bookNow.subtract(const Duration(minutes: 20)),
  ),
  InboxMoment(
    id: 'm2',
    kind: AutoKind.doseMissed,
    personId: 'p-ba',
    title: 'Savitaben’s breakfast medicines aren’t marked yet.',
    body: 'Breakfast was at 8:30. A quick call?',
    at: bookNow.subtract(const Duration(minutes: 31)),
    seen: true,
  ),
  InboxMoment(
    id: 'm3',
    kind: AutoKind.visitTomorrow,
    title: 'Tomorrow: token 4 with Asha Rao.',
    body: 'At 9:45, Rao Clinic. Be there by 9:30.',
    at: bookNow.subtract(const Duration(hours: 15)),
    seen: true,
  ),
];

FakeCompanionService _c() => FakeCompanionService(
  moments: _moments,
  memory: [MemoryFact(id: 'mem-a', text: 'Ba prefers mornings', at: bookNow)],
  actions: [
    AiAction(
      id: 'a1',
      intent: 'book',
      summary: 'Token 1 with Asha Rao · Tomorrow, 9:00 am · Rao Clinic, Ahmedabad',
      outcome: 'done',
      at: bookNow.subtract(const Duration(minutes: 4)),
    ),
  ],
  people: {'p-ba': 'Savitaben Shah'},
);

MemoryLaunchStore _store() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..emergencyCard = fullCard.encode()
  ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'});

const _civil = PlaceInfo(
  id: 'place-civil',
  name: 'Civil Hospital',
  kind: 'hospital',
  address: 'Asarwa',
  city: 'Ahmedabad',
  pincode: '380016',
  lat: 23.05,
  lng: 72.60,
  facilities: [Facility.emergency],
);

Future<void> _open(
  WidgetTester tester,
  Size size,
  double scale,
  GlobalKey key,
  String initial, {
  FakeAskService? ask,
}) async {
  await pumpFlow(
    tester,
    initial: initial,
    store: _store(),
    remembered: const Remembered(first: 'Priya', national: '9876543210'),
    ask: ask,
    companion: _c(),
    book: FakeBookService(
      people: [_ba],
      doctors: [
        ashaRao(),
        FakeDoctor(
          id: 'doc-er',
          name: 'Ravi Mehta',
          department: Department.general,
          place: _civil,
          hours: [for (var d = 1; d <= 7; d++) HoursRange(d, 0, 23 * 60)],
        ),
      ],
    ),
    size: size,
    textScale: scale,
    key: key,
  );
  await play(tester, 3);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await play(tester, 2);
}

Future<void> _planned(WidgetTester tester, Size size, double scale, GlobalKey key) async {
  final ask = FakeAskService(
    answer: AskPlan(
      AgentPlan(
        say: 'Let’s get Ba in with a general physician tomorrow morning.',
        intent: 'book',
        kind: 'general',
        who: 'Ba',
        day: _tomorrow,
        part: 'morning',
      ),
    ),
  );
  await _open(tester, size, scale, key, Routes.today, ask: ask);
  await _tap(tester, find.bySemanticsLabel(TodayCopy.askHint));
  await tester.enterText(find.byType(EditableText).last, 'book Ba a doctor tomorrow morning');
  await _tap(tester, find.bySemanticsLabel(TodayCopy.send));
  await play(tester, 2);
}

final Map<String, _Setup> _states = {
  'plan_book': (tester, size, scale, key) async {
    await _planned(tester, size, scale, key);
    await tester.ensureVisible(find.bySemanticsLabel(AgentCopy.bookIt));
    await play(tester, 1);
  },
  'plan_done': (tester, size, scale, key) async {
    await _planned(tester, size, scale, key);
    await _tap(tester, find.bySemanticsLabel(AgentCopy.bookIt));
    await tester.ensureVisible(find.textContaining('Booked.'));
    await play(tester, 1);
  },
  'handled_today': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.today);
    await tester.ensureVisible(find.text(CompanionCopy.handled(3)));
    await play(tester, 1);
  },
  'inbox': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.handled),
  'ai': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.ai),
  'sos': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.today);
    final sos = find.bySemanticsLabel(RegExp('^${TodayCopy.sos}\\.'));
    await tester.scrollUntilVisible(sos, 200, scrollable: find.byType(Scrollable).first);
    await _tap(tester, sos);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('companion ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('companion/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
