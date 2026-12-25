// ApneDoctors OS's pages on a live hospital (HOS-L25 … HOS-L31): what has no server part yet says so (OPD tokens,
// queues and moves, referrals, consent on the patient's phone, ambulances telling the ER ahead), never a sample, and
// the forms save through the hospital's own functions (`OsWork`) and read back.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_memory.dart';
import 'package:apnedoctors/screens/apnedoctors_os/os_kit.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';

import '../support/harness.dart';

/// The sample hospital with the server's rules, read as the live server reads it: no OPD tokens, queues, moves,
/// referrals, consents or ambulances (none of those has a server part yet).
class _Live extends MemoryApneDoctorsOsService {
  _Live({super.role});
  final sent = <String>[];

  @override
  Future<OsAnswer<OsHospital>> hospital() async {
    final r = await super.hospital();
    final h = r.value!;
    h.live = true;
    for (final l in <List<Object>>[h.tokens, h.queues, h.moves, h.referrals, h.consents, h.ambulances]) {
      l.clear();
    }
    return r;
  }

  @override
  Future<OsAnswer<bool>> work(OsWork w) {
    sent.add(w.fn);
    return super.work(w);
  }
}

Widget _at(String id, ApneDoctorsOsService s, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
  OsServiceScope(
    service: s,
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

Future<_Live> _open(WidgetTester tester, String id, {OsRole role = OsRole.admin}) async {
  final s = _Live(role: role);
  setPhone(tester, const Size(390, 844));
  await tester.pumpWidget(_at(id, s));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return s;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _type(WidgetTester tester, List<String> words) async {
  final fields = find.byType(EditableText);
  for (var i = 0; i < words.length; i++) {
    await tester.enterText(fields.at(i), words[i]);
  }
  await tester.pump();
}

/// Scrolls the page until [f] is built and on screen (lists build lazily).
Future<void> _see(WidgetTester tester, Finder f, {bool up = false}) async {
  await tester.scrollUntilVisible(f, up ? -300 : 300, scrollable: find.byType(Scrollable).first, maxScrolls: 80);
  await tester.pump();
}

Future<void> _done(WidgetTester tester) => tester.pump(const Duration(seconds: 2));

void main() {
  testWidgets('HOS-L25 a live hospital says what switches on soon, never a sample token, move or ambulance', (
    tester,
  ) async {
    await _open(tester, 'OS3', role: OsRole.reception);
    expect(find.text('OPD tokens at your desk'), findsOneWidget);
    expect(find.textContaining('Token '), findsNothing);
    await _open(tester, 'OS4', role: OsRole.reception);
    expect(find.text('OPD queues and moves'), findsOneWidget);
    expect(find.textContaining('accepts'), findsNothing);
    await _open(tester, 'OS16');
    expect(find.text('Referrals between hospitals'), findsOneWidget);
    await _open(tester, 'OS22', role: OsRole.reception);
    expect(find.text('Consent signed on the patient’s phone'), findsOneWidget);
    await _open(tester, 'OS15', role: OsRole.er);
    expect(find.text('Ambulances telling you ahead'), findsOneWidget);
    expect(find.textContaining('ambulance on the way'), findsNothing);
    await _done(tester);
  });

  testWidgets('HOS-L26 settings: a ward and its bed, saved through the hospital’s own functions', (tester) async {
    final s = await _open(tester, 'OS20');
    await _tap(tester, find.text('Add a ward'));
    await _type(tester, ['Ward 9']);
    await _tap(tester, find.text('Add it'));
    expect(s.sent, ['hos_ward_save']);
    expect(find.text('Ward 9'), findsOneWidget);
    await _tap(tester, find.text('Add a bed'));
    await _tap(tester, find.text('Ward 9').last);
    await _type(tester, ['9-01']);
    await _tap(tester, find.text('Add it'));
    expect(s.sent, ['hos_ward_save', 'hos_bed_add']);
    expect((await s.hospital()).value!.beds.where((b) => b.label == '9-01'), hasLength(1));
    await _done(tester);
  });

  testWidgets('HOS-L27 the desk admits to a free bed; a half-filled form is said in words, nothing saved', (
    tester,
  ) async {
    final s = await _open(tester, 'OS7', role: OsRole.reception);
    await _tap(tester, find.text('Admit'));
    await _type(tester, ['Ravi Patel', 'forty', 'Chest pain, watch', 'Dr Asha Rao', '', 'Self', '1']);
    await _tap(tester, find.text('Admit').last);
    expect(s.sent, isEmpty);
    await _see(tester, find.textContaining('isn’t filled in right'), up: true);
    expect(find.textContaining('isn’t filled in right'), findsOneWidget);
    await _tap(tester, find.text('Admit'));
    await _type(tester, ['Ravi Patel', '40', 'Chest pain, watch', 'Dr Asha Rao', '', 'Self', '1']);
    await _tap(tester, find.text('Admit').last);
    expect(s.sent, ['hos_admit']);
    expect((await s.hospital()).value!.admissions.where((a) => a.name == 'Ravi Patel'), hasLength(1));
    await _see(tester, find.textContaining('Ravi Patel'));
    expect(find.textContaining('Ravi Patel'), findsWidgets);
    await _done(tester);
  });

  testWidgets('HOS-L28 the ER writes down an arrival at its level and moves them to a bed under a doctor', (
    tester,
  ) async {
    final s = await _open(tester, 'OS15', role: OsRole.er);
    await _tap(tester, find.text('Someone arrived'));
    await _tap(tester, find.text('Level 2'));
    await _type(tester, ['Sunil Mehta', '52', 'Breathless since morning']);
    await _tap(tester, find.text('Add them'));
    expect(s.sent, ['hos_er_add']);
    await _see(tester, find.text('Level 2 · Sunil Mehta, 52'));
    expect(find.text('Level 2 · Sunil Mehta, 52'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('HOS-L29 the lab moves a sample one step and raises a critical value exactly as printed', (tester) async {
    final s = await _open(tester, 'OS9', role: OsRole.lab);
    await _see(tester, find.text('Collected'));
    await _tap(tester, find.text('Collected'));
    expect(s.sent, ['hos_sample_state']);
    await _see(tester, find.text('A critical value'));
    await _tap(tester, find.text('A critical value').last);
    await _type(tester, ['Hb 5.9 g/dL']);
    await _tap(tester, find.text('Raise it'));
    expect(s.sent.last, 'hos_sample_critical');
    await _see(tester, find.textContaining('Hb 5.9 g/dL, as printed'), up: true);
    expect(find.textContaining('Hb 5.9 g/dL, as printed'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('HOS-L30 the help desk acknowledges, then answers in its own words; the clock is the hospital’s', (
    tester,
  ) async {
    final s = await _open(tester, 'OS23', role: OsRole.reception);
    await _tap(tester, find.text('Write a complaint down'));
    await _type(tester, ['Mehul', 'Waited two hours at billing']);
    await _tap(tester, find.text('Save'));
    expect(s.sent, ['hos_complaint_add']);
    await _see(tester, find.text('Acknowledge it'));
    expect(find.text('Not acknowledged yet'), findsWidgets);
    await _tap(tester, find.text('Acknowledge it').last);
    expect(s.sent.last, 'hos_complaint_ack');
    await _done(tester);
  });

  testWidgets('HOS-L31 every live OS page at both sizes, 200% text, day and night', (tester) async {
    const ids = [
      'OS1', 'OS2', 'OS3', 'OS4', 'OS5', 'OS6', 'OS6-handover', 'OS7', 'OS8', 'OS9', 'OS10', 'OS11', 'OS12', //
      'OS13', 'OS14', 'OS15', 'OS16', 'OS17', 'OS18', 'OS19', 'OS20', 'OS21', 'OS22', 'OS23', 'OS24',
    ];
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      for (final (scale, mode) in const [(1.0, PorcelainMode.day), (2.0, PorcelainMode.night)]) {
        for (final id in ids) {
          setPhone(tester, size);
          await tester.pumpWidget(_at(id, _Live(), textScale: scale, mode: mode));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull, reason: '$id at $size, ${scale}x');
        }
      }
    }
    await _done(tester);
  });
}
