// R14 letters from your doctors and R8 who looked, in the real app (LT-L01 … LT-L04): only signed letters, exactly as
// signed, each marked opened once and shared on from your own phone; a draft never shows; the doctors who opened your
// page, a look at night marked; every page at both sizes, 200% text, day and night.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/pdf/share_pdf.dart' show PaperWords;
import 'package:apnedoctors/features/pro/followups.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p3_letters_live.dart';

import '../support/harness.dart';

class _World {
  _World(this.service);
  final MemoryFollowupsService service;
  final saved = <LiveSave>[];
  final opened = <String>[];
  late final followups = LiveFollowups(() => service);

  Widget at(String id, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Arjun', full: 'Arjun Nair', born: 'May 1988', phone: '+91 98••• ••214', gender: 'man'),
      setup: LiveSetup(),
      save: (s) async {
        saved.add(s);
        return null;
      },
      go: (context, id) {
        opened.add(id);
        return true;
      },
      followups: followups,
      child: Navigator(
        key: ValueKey('$id-$textScale-$mode'),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => PorcelainScope(
            mode: mode,
            child: Builder(builder: screenById(id)!.build),
          ),
        ),
      ),
    ),
    textScale: textScale,
  );
}

Future<void> _open(WidgetTester tester, _World w, String id, {Size size = const Size(390, 844), double t = 1}) async {
  setPhone(tester, size);
  await tester.pumpWidget(w.at(id, textScale: t));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('LT-L01 only signed letters, exactly as signed, each marked opened once; a draft never shows', (
    tester,
  ) async {
    final w = _World(sampleFollowups());
    await _open(tester, w, 'R14');
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text(LiveLetterWords.title), findsOneWidget);
    expect(find.text('Fitness certificate'), findsOneWidget);
    expect(find.text('About Arjun Nair, 38'), findsOneWidget);
    expect(find.text('Monday, 4 January 2027'), findsOneWidget);
    expect(find.text('Referral'), findsNothing, reason: 'Priya’s referral is still a draft: it never reaches anyone');
    expect(find.text('The visit'), findsOneWidget, reason: 'the source in the patient’s words');
    expect(w.service.calls, containsAllInOrder(['my_letters', 'letter_opened']));
    // shared on from your own phone: exactly what was signed
    await tester.scrollUntilVisible(
      find.text(LiveLetterWords.shareText),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text(LiveLetterWords.shareText));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(LiveLetterWords.shareText));
    await tester.pump();
    final share = w.saved.single as ShareText;
    expect(share.text, contains('Fit to return to work or study from: Monday, 4 January 2027'));
    // R14-PDF: the letter as signed, made as a PDF on the phone
    await tester.tap(find.text(PaperWords.shareAsPdf).first);
    await tester.pump();
    final pdf = (w.saved.last as SharePdf).doc;
    expect(pdf.words, contains('Monday, 4 January 2027'));
  });

  testWidgets('LT-L02 nothing signed yet says so; discharge summaries come with a hospital stay', (tester) async {
    final w = _World(sampleFollowups(none: true));
    await _open(tester, w, 'R14');
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text(LiveLetterWords.noneTitle), findsOneWidget);
    await tester.ensureVisible(find.text(LiveLetterWords.discharge));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(LiveLetterWords.discharge));
    await tester.pump();
    expect(w.opened, ['Y7']);
  });

  testWidgets('LT-L03 the doctors who opened your page, a look at night marked; fam and stays one tap away', (
    tester,
  ) async {
    final night = DateTime(2026, 12, 27, 2, 14);
    final w = _World(
      MemoryFollowupsService(
        looks: [
          DoctorLook(doctor: 'Anjali Mehta', speciality: 'General medicine', at: DateTime(2026, 12, 27, 10, 31)),
          DoctorLook(doctor: 'Dr Suresh Iyer', at: night),
        ],
      ),
    );
    await _open(tester, w, 'R8');
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('Dr Anjali Mehta'), findsOneWidget);
    expect(find.text('Dr Suresh Iyer'), findsOneWidget, reason: 'a name that already says Dr isn’t doubled');
    expect(find.text(LiveLetterWords.look(DoctorLook(doctor: 'x', at: night))), findsOneWidget);
    expect(find.text(LiveLetterWords.night), findsOneWidget);
    await tester.ensureVisible(find.text(LiveLetterWords.fam));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(LiveLetterWords.fam));
    await tester.pump();
    expect(w.opened, ['FAMHOME']);
  });

  testWidgets('LT-L04 R14 and R8 at both sizes, 200% text, day and night; offline says what to do', (tester) async {
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      for (final mode in const [PorcelainMode.day, PorcelainMode.night]) {
        for (final id in const ['R14', 'R8']) {
          final w = _World(sampleFollowups());
          setPhone(tester, size);
          await tester.pumpWidget(w.at(id, textScale: 2, mode: mode));
          await tester.pump(const Duration(milliseconds: 1500));
          expect(tester.takeException(), isNull, reason: '$id at $size, $mode');
        }
      }
    }
    final off = _World(sampleFollowups()..offline = true);
    await _open(tester, off, 'R14');
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text(LiveLetterWords.cantRead), findsOneWidget);
    expect(find.text(LiveLetterWords.tryAgain), findsOneWidget);
  });
}
