// Reviewing partners (docs/product/specs/pro.md, PR6–PR7): the queue (waiting, nobody's waiting, can't load), one
// application (and with a registration already verified), the three decision sheets, and a photo document; plus the
// verified doctor's home online (PR8). At 360x640 and 390x844, text 100% and 200% (PR-40). Reduced motion.
//   flutter test --update-goldens test/goldens
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/doctor.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/features/review/review.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';
import '../support/review_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

final _waiting = [
  QueueItem(id: 'a1', kind: ProKind.doctor, title: 'Asha Rao', submittedAt: DateTime(2026, 11, 28, 10)),
  QueueItem(
    id: 'a2',
    kind: ProKind.pharmacy,
    title: 'Shree Medicals',
    submittedAt: DateTime(2026, 11, 29, 10),
    checking: Checking.someone,
  ),
  QueueItem(id: 'a4', kind: ProKind.hospital, title: 'Sunrise Clinic', submittedAt: DateTime(2026, 11, 30, 8)),
];

MemoryLaunchStore _store() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'});

Future<void> _queue(WidgetTester tester, Size size, double scale, GlobalKey key, FakeReviewService review) async {
  await pumpFlow(
    tester,
    initial: Routes.review,
    store: _store(),
    signedIn: true,
    review: review,
    size: size,
    textScale: scale,
    key: key,
  );
  await play(tester, 2);
}

Future<void> _open(WidgetTester tester, Size size, double scale, GlobalKey key, FakeReviewService review) async {
  await _queue(tester, size, scale, key, review);
  final asha = find.bySemanticsLabel(RegExp('^Asha Rao'));
  await tester.ensureVisible(asha);
  await tester.pump();
  await tester.tap(asha);
  await play(tester, 2);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await play(tester, 2);
}

final Map<String, _Setup> _states = {
  'queue': (tester, size, scale, key) => _queue(tester, size, scale, key, FakeReviewService(items: _waiting)),
  'queue_empty': (tester, size, scale, key) => _queue(tester, size, scale, key, FakeReviewService()),
  'queue_unreachable': (tester, size, scale, key) =>
      _queue(tester, size, scale, key, FakeReviewService(items: _waiting, unreachable: true)),
  'application': (tester, size, scale, key) => _open(tester, size, scale, key, FakeReviewService(items: _waiting)),
  'application_taken': (tester, size, scale, key) => _open(
    tester,
    size,
    scale,
    key,
    FakeReviewService(
      items: _waiting,
      opened: openedDoctor(
        id: 'a1',
        taken: true,
        history: const [
          Asked(decision: 'needs_changes', reason: 'The selfie is too dark.', fixFields: ['selfie']),
        ],
      ),
    ),
  ),
  'approve_sheet': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, FakeReviewService(items: _waiting));
    await _tap(tester, find.text(ReviewCopy.approve));
  },
  'changes_sheet': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, FakeReviewService(items: _waiting));
    await _tap(tester, find.text(ReviewCopy.askChanges));
    await _tap(tester, find.bySemanticsLabel('A selfie').last);
    await tester.enterText(find.byType(EditableText), 'The selfie is too dark to match the ID.');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await play(tester, 2);
  },
  'reject_sheet': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, FakeReviewService(items: _waiting));
    await _tap(tester, find.text(ReviewCopy.notApproved));
  },
  'decided': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, FakeReviewService(items: _waiting));
    await _tap(tester, find.text(ReviewCopy.approve));
    await _tap(tester, find.text(ReviewCopy.approve).last);
  },
  'doctor_online': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      initial: Routes.application,
      store: MemoryLaunchStore()
        ..openedBefore = true
        ..proKind = 'doctor',
      signedIn: true,
      pro: FakeProService(
        app: ProApplication(
          id: 'app-1',
          kind: ProKind.doctor,
          status: ProStatus.approved,
          documents: ProDoc.values.toSet(),
          details: const {
            'full_name': 'Asha Rao',
            'council': 'Gujarat Medical Council',
            'registration_number': 'G-28411',
            'registration_year': '2014',
            'speciality': 'General medicine',
          },
        ),
      ),
      doctor: FakeDoctorService(online: true),
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
    final here = find.bySemanticsLabel(DoctorCopy.title).last;
    await tester.ensureVisible(here);
    await play(tester, 1);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('review ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('review/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
