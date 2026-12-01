// Wave B, You → Reminders on this phone (docs/product/specs/reminders.md): what comes next, and the phone saying no.
// At 360x640 and 390x844, text 100% and 200%. Reduced motion.
//   flutter test --update-goldens test/goldens
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart';

import '../support/fonts.dart';
import '../support/reminders_driver.dart';
import '../support/returning_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

Future<void> _open(WidgetTester tester, Size size, double scale, GlobalKey key, {bool allowed = true}) async {
  final book = FakeBookService();
  await book.book(doctorId: 'doc-asha', startsAt: atMinute(istDay(bookNow).add(const Duration(days: 1)), 10 * 60 + 30));
  await pumpFlow(
    tester,
    initial: Routes.reminders,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'}),
    reminders: FakeReminderScheduler(isAllowed: allowed),
    book: book,
    meds: FakeMedsService(medicines: [docMed(orsItem), docMed(cetItem)], days: {null: MedDay.defaults}),
    size: size,
    textScale: scale,
    key: key,
  );
  await play(tester, 3);
}

void main() {
  setUpAll(loadAppFonts);

  for (final size in _sizes) {
    for (final scale in _scales) {
      testWidgets('reminders coming_up ${_name(size, scale)}', (tester) async {
        final key = GlobalKey();
        await _open(tester, size, scale, key);
        await expectLater(find.byKey(key), matchesGoldenFile('reminders/coming_up_${_name(size, scale)}.png'));
      });
    }
  }
  testWidgets('reminders phone_off 390x844_text100', (tester) async {
    final key = GlobalKey();
    await _open(tester, const Size(390, 844), 1, key, allowed: false);
    await expectLater(find.byKey(key), matchesGoldenFile('reminders/phone_off_390x844_text100.png'));
  });
}
