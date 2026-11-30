// In the room and after, and the doctor's pad (docs/product/specs/consult.md): sharing for today, in the room, the plan
// arriving, your plan and its medicines across the day, the next few days, at the chemist, the next morning, Today's
// care card; the brief, the pad, a medicine and its dose, the allergy check, check it once, sent, the pad's home,
// templates and every prescription. At 360x640 and 390x844, text 100% and 200%. Reduced motion.
//   flutter test --update-goldens test/goldens
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/features/pad/rx_paper.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';
import '../support/review_driver.dart' show FakePracticeService;
import '../features/practice_test.dart' show approved;

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Visit _visit(VisitStatus s, {String? plan, DateTime? inRoomAt}) => visitOf(
  ashaRao(),
  indiaTime(1, 10, 30),
  token: 14,
  status: s,
  plan: plan,
  inRoomAt: inRoomAt,
  reason: 'Fever since two days, body ache',
);

DayVisit _inRoom({String? plan}) => DayVisit(
  id: 'visit-1',
  token: 3,
  startsAt: indiaTime(1, 9, 30),
  endsAt: indiaTime(1, 9, 45),
  visitorName: 'Meera Shah',
  visitorAge: 34,
  reason: 'Fever since two days, body ache',
  status: VisitStatus.inRoom,
  shared: true,
  plan: plan,
);

final _brief = Brief(
  visitId: 'visit-1',
  token: 3,
  name: 'Meera Shah',
  age: 34,
  reason: 'Fever since two days, body ache',
  status: 'in_room',
  checkedIn: true,
  allergies: const ['Penicillin'],
  conditions: const ['Asthma'],
  shared: true,
  lastDay: DateTime.utc(2026, 11, 2),
  lastReason: 'Cough and a runny nose',
  lastMedicines: const ['Cetirizine 10 mg'],
  lastCheckin: 'better',
);

Future<void> _care(
  WidgetTester tester,
  Size size,
  double scale,
  GlobalKey key,
  String initial, {
  Object? extra,
  FakeBookService? book,
  FakePlanService? plan,
}) async {
  await pumpFlow(
    tester,
    initial: initial,
    extra: extra,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'}),
    remembered: const Remembered(first: 'Priya', national: '9876543210'),
    book: book ?? FakeBookService(),
    plan: plan,
    size: size,
    textScale: scale,
    key: key,
  );
  await play(tester, 2);
}

Future<void> _pro(
  WidgetTester tester,
  Size size,
  double scale,
  GlobalKey key,
  String initial, {
  Object? extra,
  FakeBookService? book,
  FakePadService? pad,
}) async {
  await pumpFlow(
    tester,
    initial: initial,
    extra: extra,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'doctor',
    signedIn: true,
    pro: FakeProService(app: approved),
    practice: FakePracticeService(),
    book: book ?? FakeBookService(),
    pad: pad,
    size: size,
    textScale: scale,
    key: key,
  );
  await play(tester, 2);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await play(tester, 2);
}

Future<void> _top(WidgetTester tester) async {
  for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
    if (s.position.axis == Axis.vertical) s.position.jumpTo(0);
  }
  await tester.pump();
}

/// Scrolls the page until [f] is in view (for the parts of a long page further down).
Future<void> _down(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await play(tester, 1);
}

FakePlanService _signed() => FakePlanService(byVisit: {'visit-1': signedPlan()});

final Map<String, _Setup> _states = {
  // the patient
  'share_ask': (tester, size, scale, key) => _care(
    tester,
    size,
    scale,
    key,
    Routes.visit,
    extra: _visit(VisitStatus.checkedIn),
    book: FakeBookService(visits: [_visit(VisitStatus.checkedIn)]),
  ),
  'in_room': (tester, size, scale, key) {
    final v = _visit(VisitStatus.inRoom, plan: 'draft', inRoomAt: bookNow.subtract(const Duration(minutes: 6)));
    return _care(
      tester,
      size,
      scale,
      key,
      Routes.visit,
      extra: v,
      book: FakeBookService(visits: [v]),
      plan: FakePlanService(
        byVisit: {
          'visit-1': rxOf(items: const [paracetamol], tests: const ['CBC']),
        },
      ),
    );
  },
  'your_words': (tester, size, scale, key) async {
    final v = _visit(VisitStatus.inRoom, inRoomAt: bookNow.subtract(const Duration(minutes: 6)));
    await _care(
      tester,
      size,
      scale,
      key,
      Routes.visit,
      extra: v,
      book: FakeBookService(visits: [v]),
    );
    await _tap(tester, find.text(RxCopy.showWords));
  },
  'plan': (tester, size, scale, key) => _care(
    tester,
    size,
    scale,
    key,
    Routes.plan,
    extra: _visit(VisitStatus.done, plan: 'signed'),
    plan: _signed(),
  ),
  'plan_medicines': (tester, size, scale, key) async {
    await _care(
      tester,
      size,
      scale,
      key,
      Routes.plan,
      extra: _visit(VisitStatus.done, plan: 'signed'),
      plan: _signed(),
    );
    await _down(tester, find.text(RxCopy.dosesOnly('Asha Rao')));
  },
  'plan_next_days': (tester, size, scale, key) async {
    await _care(
      tester,
      size,
      scale,
      key,
      Routes.plan,
      extra: _visit(VisitStatus.done, plan: 'signed'),
      plan: _signed(),
    );
    await _down(tester, find.text(RxCopy.heardPrivate));
  },
  'chemist': (tester, size, scale, key) async {
    await _care(tester, size, scale, key, Routes.chemist, extra: signedPlan());
  },
  'checkin': (tester, size, scale, key) => _care(
    tester,
    size,
    scale,
    key,
    Routes.checkin,
    extra: const Checkin(visitId: 'visit-1', doctor: 'Asha Rao', doctorId: 'doc-asha'),
  ),
  'checkin_worse': (tester, size, scale, key) async {
    await _care(
      tester,
      size,
      scale,
      key,
      Routes.checkin,
      extra: const Checkin(visitId: 'visit-1', doctor: 'Asha Rao', doctorId: 'doc-asha'),
      plan: FakePlanService(),
    );
    await _tap(tester, find.bySemanticsLabel(RxCopy.worse));
  },
  'today_care_card': (tester, size, scale, key) =>
      _care(tester, size, scale, key, Routes.today, book: FakeBookService(visits: [_visit(VisitStatus.checkedIn)])),
  // the doctor
  'brief': (tester, size, scale, key) => _pro(
    tester,
    size,
    scale,
    key,
    Routes.brief,
    extra: 'visit-1',
    pad: FakePadService(brief_: _brief),
  ),
  'pad': (tester, size, scale, key) => _pro(
    tester,
    size,
    scale,
    key,
    Routes.pad,
    extra: 'visit-1',
    pad: FakePadService(
      rx: {
        'visit-1': rxOf(items: [paracetamol, _copied], tests: const ['CBC'], reviewDays: 7),
      },
      words_: const DoctorWords(advice: ['Drink plenty of water', 'Rest for two days']),
    ),
  ),
  'pad_dose': (tester, size, scale, key) async {
    await _pro(tester, size, scale, key, Routes.pad, extra: 'visit-1', pad: FakePadService());
    await _tap(tester, find.text(RxCopy.addMedicine));
  },
  'pad_allergy': (tester, size, scale, key) async {
    await _pro(
      tester,
      size,
      scale,
      key,
      Routes.pad,
      extra: 'visit-1',
      pad: FakePadService(
        rx: {
          'visit-1': rxOf(items: const [_penicillin]),
        },
      ),
    );
    await _tap(tester, find.text(RxCopy.addMedicine));
    await tester.enterText(find.byType(EditableText).first, 'Penicillin V 250 mg');
    await tester.pump();
    await _tap(tester, find.bySemanticsLabel(RxCopy.done));
  },
  'pad_check': (tester, size, scale, key) async {
    await _pro(
      tester,
      size,
      scale,
      key,
      Routes.pad,
      extra: 'visit-1',
      pad: FakePadService(rx: {'visit-1': signedPlan().withoutSignature()}),
    );
    await _tap(tester, find.bySemanticsLabel(RxCopy.checkOnce));
    await _top(tester);
  },
  'pad_sent': (tester, size, scale, key) async {
    await _pro(
      tester,
      size,
      scale,
      key,
      Routes.pad,
      extra: 'visit-1',
      pad: FakePadService(
        rx: {
          'visit-1': rxOf(items: const [paracetamol]),
        },
      ),
    );
    await _tap(tester, find.bySemanticsLabel(RxCopy.checkOnce));
    await _tap(tester, find.bySemanticsLabel(RxCopy.sign));
  },
  'pad_home': (tester, size, scale, key) => _pro(
    tester,
    size,
    scale,
    key,
    Routes.padHome,
    book: FakeBookService(day: [_inRoom(plan: 'draft')]),
    pad: FakePadService(
      templates_: const [
        RxTemplate(id: 't1', name: 'Viral fever', medicines: 2, tests: 1, used: 4),
        RxTemplate(id: 't2', name: 'Acidity', medicines: 1, used: 1),
      ],
      history_: [
        RxHistoryRow(
          id: 'h',
          visitId: 'v0',
          signedAt: bookNow,
          name: 'Kamla Sharma',
          age: 62,
          opened: true,
          medicines: 1,
        ),
      ],
    ),
  ),
  'prescriptions': (tester, size, scale, key) async {
    await _pro(
      tester,
      size,
      scale,
      key,
      Routes.prescriptions,
      pad: FakePadService(
        history_: [
          RxHistoryRow(
            id: 'h1',
            visitId: 'v1',
            signedAt: bookNow,
            name: 'Kamla Sharma',
            age: 62,
            opened: true,
            medicines: 1,
          ),
          RxHistoryRow(
            id: 'h2',
            visitId: 'v2',
            signedAt: DateTime.utc(2026, 11, 28, 5),
            name: 'Ravi Patel',
            age: 34,
            medicines: 2,
            tests: 1,
          ),
        ],
      ),
    );
  },
  'doctor_today_room': (tester, size, scale, key) =>
      _pro(tester, size, scale, key, Routes.myDay, book: FakeBookService(day: [_inRoom()])),
};

const _copied = RxItem(
  id: 'item-9',
  name: 'Cetirizine 10 mg',
  night: true,
  days: 5,
  purpose: 'for the runny nose',
  checked: false,
);

const _penicillin = RxItem(
  id: 'item-p',
  name: 'Paracetamol 650 mg',
  morning: true,
  night: true,
  food: 'after',
  days: 3,
);

extension on Prescription {
  /// The same prescription, still being written.
  Prescription withoutSignature() => Prescription(
    id: id,
    visitId: visitId,
    items: items,
    tests: tests,
    advice: advice,
    reviewDays: reviewDays,
    comeBackIf: comeBackIf,
    note: note,
    allergyKept: allergyKept,
    patient: patient,
    doctor: doctor,
    place: place,
  );
}

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('consult ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('consult/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
