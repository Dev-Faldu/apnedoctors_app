// For doctors and partners (docs/product/specs/pro.md): the partner welcome, "join as a partner.", the details with
// the practice card filling, the documents (one attached, one failed), and where it stands (sent, being checked,
// approved, a few things to fix, not approved), and the application unreachable; at 360x640 and 390x844, text 100% and
// 200% (PR-19). Reduced motion, so every frame is exact.
//   flutter test --update-goldens test/goldens
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/application_screen.dart';
import 'package:apnedoctors/features/pro/pro.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

MemoryLaunchStore _store() => MemoryLaunchStore()
  ..openedBefore = true
  ..proKind = 'doctor';

Future<void> _app(
  WidgetTester tester,
  Size size,
  double scale,
  GlobalKey key, {
  ProApplication? app,
  bool unreachable = false,
  FakePicker? picker,
  String? uploadError,
}) async {
  await pumpFlow(
    tester,
    initial: Routes.application,
    store: _store(),
    signedIn: true,
    pro: FakeProService(app: app, unreachable: unreachable, uploadError: uploadError),
    picker: picker,
    size: size,
    textScale: scale,
    key: key,
  );
  await play(tester, 2);
}

final Map<String, _Setup> _states = {
  'welcome': (tester, size, scale, key) async {
    await pumpFlow(tester, initial: Routes.partners, size: size, textScale: scale, key: key);
    await play(tester, 2);
  },
  'join': (tester, size, scale, key) async {
    await pumpFlow(tester, initial: Routes.partnersJoin, store: _store(), size: size, textScale: scale, key: key);
    await play(tester, 2);
  },
  'details_empty': (tester, size, scale, key) async => _app(tester, size, scale, key),
  'details_typed': (tester, size, scale, key) async {
    await _app(tester, size, scale, key, app: doctorApp(details: {'full_name': 'Asha Rao'}));
    final year = find.descendant(
      of: find.byWidgetPredicate((w) => w is ProFieldBox && w.field.key == 'registration_year'),
      matching: find.byType(EditableText),
    );
    await tester.ensureVisible(year);
    await tester.enterText(year, '1932');
    await tester.pump();
    await tester.tap(find.text(ProCopy.next));
    await play(tester, 1);
  },
  'documents': (tester, size, scale, key) async {
    await _app(
      tester,
      size,
      scale,
      key,
      app: doctorApp(documents: {ProDoc.certificate}),
      picker: FakePicker(
        file: PickedDoc(name: 'id.heic', bytes: Uint8List(9)),
      ),
    );
    final choose = find.text(ProCopy.chooseFile).first;
    await tester.ensureVisible(choose);
    await tester.pump();
    await tester.tap(choose);
    await play(tester, 1);
  },
  'sent': (tester, size, scale, key) async => _app(
    tester,
    size,
    scale,
    key,
    app: doctorApp(status: ProStatus.submitted, documents: ProDoc.values.toSet()),
  ),
  'checking': (tester, size, scale, key) async => _app(
    tester,
    size,
    scale,
    key,
    app: doctorApp(status: ProStatus.checking, documents: ProDoc.values.toSet()),
  ),
  'approved': (tester, size, scale, key) async => _app(
    tester,
    size,
    scale,
    key,
    app: doctorApp(status: ProStatus.approved, documents: ProDoc.values.toSet()),
  ),
  'needs_changes': (tester, size, scale, key) async => _app(
    tester,
    size,
    scale,
    key,
    app: doctorApp(
      status: ProStatus.needsChanges,
      documents: ProDoc.values.toSet(),
      fixFields: ['registration_number', 'selfie'],
      reason: 'The number doesn’t match the council’s register, and the selfie is too dark.',
    ),
  ),
  'rejected': (tester, size, scale, key) async => _app(
    tester,
    size,
    scale,
    key,
    app: doctorApp(status: ProStatus.rejected, reason: 'The registration couldn’t be found with the council.'),
  ),
  'unreachable': (tester, size, scale, key) async => _app(tester, size, scale, key, unreachable: true),
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('pro ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('pro/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
