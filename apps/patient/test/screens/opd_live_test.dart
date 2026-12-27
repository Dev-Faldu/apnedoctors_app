// A token from a hospital's desk in the real app (OPD-L07 … OPD-L11): the slip's code typed any way, which hospital,
// doctor and number before anything links (never the name), the place read from the account, a move only with the
// patient's yes ("Saying no keeps your place"), stopping on this phone; every page at both sizes, 200% text, day and
// night.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/opd/opd.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p3_opd_live.dart';

import '../support/harness.dart';

class _World {
  _World(this.service);
  final MemoryOpdService service;
  final opened = <String>[];
  late final opd = LiveOpd(() => service);

  Widget at(String id, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Pooja', full: 'Pooja Patel', born: 'March 1996', phone: '+91 98••• ••214', gender: 'woman'),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      opd: opd,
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

Future<void> _open(WidgetTester tester, _World w, String id, {Size size = const Size(390, 844)}) async {
  setPhone(tester, size);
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

void main() {
  testWidgets('OPD-L07 G19-06 the slip’s code typed any way; who asks, never the name; then the place follows', (
    tester,
  ) async {
    final w = _World(MemoryOpdService());
    await _open(tester, w, 'G19');
    expect(find.text(OpdCopy.lead), findsOneWidget);
    // G19-06: a token's number alone is never the claim: typing someone's number shows nothing about their token
    await tester.enterText(find.byType(EditableText), '20');
    await _tap(tester, find.text(OpdCopy.find));
    expect(find.textContaining('Dr Karan Shah'), findsNothing);
    expect(find.textContaining('Sahyog'), findsNothing);
    await tester.enterText(find.byType(EditableText), 'nope12');
    await _tap(tester, find.text(OpdCopy.find));
    expect(find.text(OpdCopy.refusal('code_wrong')), findsOneWidget);
    expect(w.service.calls, isNot(contains('join')));
    await tester.enterText(find.byType(EditableText), 'k7m-2qp');
    await _tap(tester, find.text(OpdCopy.find));
    expect(find.text('Token 20 with Dr Karan Shah'), findsOneWidget);
    expect(find.text('Sahyog Hospital · Ahmedabad · Room 5'), findsOneWidget);
    expect(find.textContaining('Pooja'), findsNothing, reason: 'the preview never shows whose token it is');
    expect(find.text(OpdCopy.follows), findsOneWidget);
    await _tap(tester, find.text(OpdCopy.follow));
    expect(w.service.calls, containsAllInOrder(['preview', 'join', 'mine']));
    expect(w.opened, ['G19-yours']);
    expect(w.opd.openToken?.token, 20);
  });

  testWidgets('OPD-L08 a code another phone follows says ask the desk; Not my token starts again', (tester) async {
    final w = _World(MemoryOpdService(usedElsewhere: true));
    await _open(tester, w, 'G19');
    await tester.enterText(find.byType(EditableText), 'K7M2QP');
    await _tap(tester, find.text(OpdCopy.find));
    expect(find.text(OpdCopy.refusal('code_used')), findsOneWidget);
    final ok = _World(MemoryOpdService());
    await tester.pumpWidget(const SizedBox());
    await _open(tester, ok, 'G19');
    await tester.enterText(find.byType(EditableText), 'K7M2QP');
    await _tap(tester, find.text(OpdCopy.find));
    await _tap(tester, find.text(OpdCopy.notYours));
    expect(find.text(OpdCopy.lead), findsOneWidget);
    expect(ok.service.calls, isNot(contains('join')));
  });

  testWidgets('OPD-L09 your place: how many ahead, now seeing, the beads; a move asked, said yes once', (tester) async {
    final w = _World(MemoryOpdService.sample());
    await _open(tester, w, 'G19-yours');
    expect(find.text('20'), findsOneWidget);
    expect(find.text('Dr Karan Shah · Room 5'), findsOneWidget);
    expect(find.text('13 ahead of you, about 1 h 44 min.'), findsOneWidget);
    expect(find.text('Now seeing token 7'), findsOneWidget);
    expect(find.text('Dr Anjali Mehta can see you in about 24 min instead of 1 h 44 min.'), findsOneWidget);
    expect(find.textContaining('Saying no keeps your place'), findsOneWidget);
    await _tap(tester, find.text(OpdCopy.moveMe));
    expect(w.service.calls, contains('answer:true'));
    expect(find.text(OpdCopy.waitingFor(w.service.tokens.single.move!)), findsOneWidget);
    expect(find.text(OpdCopy.moveMe), findsNothing, reason: 'asked once');
  });

  testWidgets('OPD-L10 no keeps the place and the ask goes; stopping leaves the account and says how to follow again', (
    tester,
  ) async {
    final w = _World(MemoryOpdService.sample());
    await _open(tester, w, 'G19-yours');
    await _tap(tester, find.text(OpdCopy.keep));
    expect(w.service.calls, contains('answer:false'));
    expect(find.textContaining('can see you in about'), findsNothing);
    expect(find.text('13 ahead of you, about 1 h 44 min.'), findsOneWidget);
    expect(find.text(OpdCopy.stopLine), findsOneWidget);
    await _tap(tester, find.text(OpdCopy.stop));
    expect(w.service.calls, contains('leave'));
    expect(find.text(OpdCopy.noneTitle), findsOneWidget);
    await _tap(tester, find.text(OpdCopy.title));
    expect(w.opened, ['G19']);
  });

  testWidgets('OPD-L11 every page at both sizes, 200% text, day and night', (tester) async {
    for (final id in ['G19', 'G19-yours']) {
      for (final size in const [Size(360, 640), Size(390, 844)]) {
        for (final scale in const [1.0, 2.0]) {
          for (final mode in PorcelainMode.values) {
            final w = _World(id == 'G19' ? MemoryOpdService() : MemoryOpdService.sample());
            setPhone(tester, size);
            await tester.pumpWidget(w.at(id, textScale: scale, mode: mode));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 50));
            expect(tester.takeException(), isNull, reason: '$id $size $scale $mode');
          }
        }
      }
    }
  });
}
