// A hospital stay in the real app (HST-L07 … HST-L12): linked only with the patient's yes and only what they tick;
// the steps, forms, referrals, summary, medicines, bill and who looked read from the account; changing what they see or
// stopping takes effect at once; every page at both sizes, 200% text, day and night.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/stay/stay.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';

import '../support/harness.dart';

class _World {
  _World(this.service);
  final MemoryStayService service;
  final opened = <String>[];
  late final stays = LiveStays(() => service);

  Widget at(String id, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Priya', full: 'Priya Sharma', born: 'March 2005', phone: '+91 98••• ••214', gender: 'woman'),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      stays: stays,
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

Future<void> _open(WidgetTester tester, _World w, String id) async {
  setPhone(tester, const Size(390, 844));
  await tester.pumpWidget(w.at(id));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.last);
  await tester.pump();
  await tester.tap(f.last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _see(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first, maxScrolls: 80);
  await tester.pump();
}

void main() {
  testWidgets('HST-L07 linked with the desk’s code typed any way, only what they tick, for someone they manage', (
    tester,
  ) async {
    final w = _World(MemoryStayService());
    await _open(tester, w, 'Y7-join');
    await tester.enterText(find.byType(EditableText), 'nope');
    await _tap(tester, find.text('Check the code'));
    expect(find.text('That code isn’t right. Check it with the desk.'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'shy7-k2mq');
    await _tap(tester, find.text('Check the code'));
    expect(find.text('Sahyog Hospital, Ahmedabad asks to link a stay'), findsOneWidget);
    await _tap(tester, find.text('Link it'));
    expect(find.text('Pick at least one thing to see.'), findsOneWidget, reason: 'nothing is ticked for them');
    expect(w.service.calls.where((c) => c == 'join'), isEmpty);
    await _tap(tester, find.text('Kamla Sharma · through you'));
    await _tap(tester, find.text('Where things are'));
    await _tap(tester, find.text('Link it'));
    expect(w.opened, ['Y7']);
    final s = w.service.stays.single;
    expect(s.person, 'ba');
    expect(s.shares, {StayShare.steps});
    expect((s.bill, s.summary, s.medicines), (null, null, null));
  });

  testWidgets('HST-L08 the stay: where they are, what needs you, the steps, and who looked', (tester) async {
    final w = _World(MemoryStayService.sample());
    await _open(tester, w, 'Y7');
    expect(find.text('Ba, at Sahyog Hospital'), findsOneWidget);
    expect(find.text('Ward 2, bed 2-01'), findsOneWidget);
    expect(find.textContaining('Sign or say no: Photos of the wound'), findsOneWidget);
    expect(find.textContaining('A referral to Narmada Heart Institute waits'), findsOneWidget);
    await _see(tester, find.text('Medicines for home ready'));
    expect(find.text('In theatre'), findsOneWidget);
    await _see(tester, find.text('Who in the hospital looked'));
    await _tap(tester, find.text('Who in the hospital looked'));
    expect(w.opened, ['Y7-looked']);
  });

  testWidgets('HST-L09 a form signed with the name they type, or not at all with digits; kept once signed', (
    tester,
  ) async {
    final w = _World(MemoryStayService.sample());
    w.stays.form = 'f1';
    await _open(tester, w, 'Y7-form');
    expect(find.textContaining('I agree that the ward may take photos'), findsOneWidget);
    await _see(tester, find.byType(EditableText));
    await tester.enterText(find.byType(EditableText), 'Priya 2');
    await _tap(tester, find.text('Sign it'));
    expect(find.text('Type your full name as letters, 2 to 80 of them.'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Priya Sharma');
    await _tap(tester, find.text('Sign it'));
    expect(find.textContaining('Signed by Priya Sharma'), findsOneWidget);
    expect(find.text('Kept by the hospital as signed. It can’t be changed.'), findsOneWidget);
    expect(find.text('Sign it'), findsNothing);
  });

  testWidgets('HST-L10 a referral goes only with their yes; no keeps it here', (tester) async {
    final w = _World(MemoryStayService.sample());
    w.stays.referral = 'r1';
    await _open(tester, w, 'Y7-referral');
    expect(find.text('Dr Asha Rao wants to refer Ba to Narmada Heart Institute, Vadodara'), findsOneWidget);
    await _see(tester, find.text('Saying no never changes your care at this hospital.'));
    expect(find.textContaining('The discharge summary'), findsWidgets);
    await _tap(tester, find.text('No, keep it here'));
    expect(find.text('You said no. Nothing went.'), findsOneWidget);
    expect(w.service.stays.single.referrals.single.state, 'patient_no');
  });

  testWidgets('HST-L11 medicines for home as written, looks right once; the summary never explained by us', (
    tester,
  ) async {
    final w = _World(MemoryStayService.sample());
    await _open(tester, w, 'Y8b');
    expect(find.text('Tab. Paracetamol 650 mg, when in pain, at most 3 a day, 5 days'), findsOneWidget);
    await _tap(tester, find.text('Looks right'));
    await _see(tester, find.text('Add them to your day'));
    await _tap(tester, find.text('Add them to your day'));
    expect(w.opened, ['MD6']);

    await _open(tester, w, 'Y8a');
    expect(find.textContaining('Admitted after a fall at home'), findsOneWidget);
    await _see(tester, find.text('Explain it in plain words'));
    await _tap(tester, find.text('Explain it in plain words'));
    expect(find.textContaining('switches on with ApneDoctors’ private AI'), findsOneWidget);
  });

  testWidgets('HST-L12 what they see changes at once; stopping asks first and the stay leaves the account', (
    tester,
  ) async {
    final w = _World(MemoryStayService.sample());
    await _open(tester, w, 'Y7-shares');
    await _tap(tester, find.text('The bill'));
    expect(w.service.stays.single.shares.contains(StayShare.bill), isFalse);
    await _tap(tester, find.text('Stop following this stay'));
    expect(find.text('Stop following this stay?'), findsOneWidget);
    await _tap(tester, find.text('Yes, stop'));
    expect(w.service.stays, isEmpty);
  });

  testWidgets('HST-L13 every stay page at both sizes, 200% text, day and night', (tester) async {
    final reports = <String>[];
    final handler = FlutterError.onError;
    FlutterError.onError = (d) => reports.add(d.toString());
    try {
      for (final id in ['Y7', 'Y7-join', 'Y7-form', 'Y7-referral', 'Y7-bill', 'Y7-looked', 'Y7-shares', 'Y8a', 'Y8b']) {
        for (final size in const [Size(360, 640), Size(390, 844)]) {
          for (final mode in PorcelainMode.values.where((m) => m != PorcelainMode.auto)) {
            final w = _World(MemoryStayService.sample());
            setPhone(tester, size);
            await tester.pumpWidget(w.at(id, textScale: 2, mode: mode));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
          }
        }
      }
      final home = _World(MemoryStayService.sample(home: true, waiting: false));
      await tester.pumpWidget(home.at('HOME', textScale: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Ba is home.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      expect(reports, isEmpty, reason: reports.join('\n'));
    } finally {
      FlutterError.onError = handler;
    }
  });
}
