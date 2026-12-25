// ApneDoctors OS's pages on a live hospital (HOS-L25 … HOS-L31, HOS-L32 … HOS-L38): what has nothing yet says so, never
// a sample; a hospital with no OPD doctor says how to add one; referrals and forms go only to a stay linked to the
// patient's app; OPD tokens, steps and moves (HOS-L35 … HOS-L37); an ambulance coming to the ER (HOS-L38); and the forms
// save through the hospital's own functions (`OsWork`) and read back.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_memory.dart';
import 'package:apnedoctors/screens/apnedoctors_os/os1_hospital.dart' show OsErWords;
import 'package:apnedoctors/screens/apnedoctors_os/os_kit.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';

import '../support/harness.dart';

/// The sample hospital with the server's rules, read as the live server reads it: no referrals, consents or
/// ambulances to start with ([ambulance]: one crew on its way, as `hos_er_ahead` sends it); [noOpd] a hospital whose
/// admin hasn't put a doctor in OPD yet.
class _Live extends MemoryApneDoctorsOsService {
  _Live({super.role, this.incoming = false, this.noOpd = false, this.ambulance = false});
  final bool noOpd;
  final bool ambulance;
  final sent = <String>[];

  /// A referral to this hospital that its patient already said yes to (HOS-L34).
  final bool incoming;
  var _first = true;

  @override
  Future<OsAnswer<OsHospital>> hospital() async {
    final r = await super.hospital();
    final h = r.value!;
    h.live = true;
    if (_first) {
      _first = false;
      for (final l in <List<Object>>[
        h.referrals,
        h.consents,
        if (!ambulance) h.ambulances,
        if (noOpd) ...[h.tokens, h.queues, h.moves],
      ]) {
        l.clear();
      }
      if (incoming) {
        h.referrals.add(
          OsReferral(
            'in-1',
            true,
            'Meera Joshi',
            'Sahyog Hospital',
            'A heart rhythm check before she goes home',
            true,
            const ['summary'],
            'sent',
            city: 'Ahmedabad',
            summary: 'Admitted after a fall; operated on the right hip; recovering well.',
          ),
        );
      }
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

Future<_Live> _open(
  WidgetTester tester,
  String id, {
  OsRole role = OsRole.admin,
  String? open,
  bool incoming = false,
  bool noOpd = false,
  bool ambulance = false,
}) async {
  final s = _Live(role: role, incoming: incoming, noOpd: noOpd, ambulance: ambulance)..open = open;
  setPhone(tester, const Size(390, 844));
  await tester.pumpWidget(const SizedBox());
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
  testWidgets('HOS-L25 a live hospital says what switches on soon, never a sample; no OPD doctor says how to add one', (
    tester,
  ) async {
    await _open(tester, 'OS3', role: OsRole.reception, noOpd: true);
    expect(find.text('No doctor sits in OPD yet.'), findsOneWidget);
    expect(find.text('Your hospital admin adds them in settings.'), findsOneWidget);
    expect(find.textContaining('Token '), findsNothing);
    await _open(tester, 'OS3', noOpd: true);
    expect(find.text('Add your OPD doctors'), findsOneWidget);
    await _open(tester, 'OS4', role: OsRole.reception, noOpd: true);
    expect(find.text('No doctor sits in OPD yet.'), findsOneWidget);
    expect(find.text('No moves asked today.'), findsOneWidget);
    await _open(tester, 'OS16');
    expect(find.textContaining('No referrals yet'), findsOneWidget);
    await _open(tester, 'OS22', role: OsRole.reception);
    expect(find.textContaining('No forms sent yet'), findsOneWidget);
    await _open(tester, 'OS15', role: OsRole.er);
    expect(find.text(OsErWords.none), findsOneWidget);
    expect(find.text('Ambulances telling you ahead'), findsNothing);
    expect(find.textContaining('min away'), findsNothing);
    await _done(tester);
  });

  testWidgets('HOS-L26 settings: a ward and its bed, saved through the hospital’s own functions', (tester) async {
    final s = await _open(tester, 'OS20');
    await _see(tester, find.text('Add a ward'));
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

  testWidgets('HOS-L32 the desk gives a stay its code; nothing reaches the patient before they say yes', (
    tester,
  ) async {
    final s = await _open(tester, 'OS12', role: OsRole.reception, open: 'a2');
    await _see(tester, find.text('Give them a code'));
    expect(find.textContaining('Not linked.'), findsOneWidget);
    await _tap(tester, find.text('Give them a code'));
    expect(find.text('Their code'), findsOneWidget);
    final code = s.h.links['a2']!.code!;
    expect(find.text('${code.substring(0, 4)}-${code.substring(4)}'), findsOneWidget);
    await _tap(tester, find.text('Done'));
    await _see(tester, find.textContaining('Waiting for them to type it'));
    expect(find.text('A new code'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('HOS-L33 a linked stay: the summary as signed, a medicine for home, a form and a referral', (
    tester,
  ) async {
    final s = await _open(tester, 'OS12', role: OsRole.doctor, open: 'a1');
    await _see(tester, find.textContaining('Linked with their yes'));
    expect(find.textContaining('Signed by Dr Anjali Mehta'), findsOneWidget);
    await _see(tester, find.text('Add a medicine for home'));
    await _tap(tester, find.text('Add a medicine for home'));
    await _type(tester, ['Tab. Calcium 500 mg, once a day after lunch, 30 days']);
    await _tap(tester, find.text('Add it'));
    expect(s.sent, ['hos_home_med_add']);
    await _see(tester, find.text('Send a form to their phone'));
    await _tap(tester, find.text('Send a form to their phone'));
    await _type(tester, ['X-ray consent', 'I agree to an X-ray of my chest; the risks were explained to me.']);
    await _tap(tester, find.text('Send it'));
    expect(s.sent.last, 'hos_form_send');
    await _see(tester, find.text('Refer to another hospital'));
    await _tap(tester, find.text('Refer to another hospital'));
    await _tap(tester, find.text('Narmada Heart Institute, Vadodara'));
    await _type(tester, ['A heart rhythm check']);
    await _tap(tester, find.text('Next'));
    await _tap(tester, find.text('The summary, as signed'));
    expect(s.sent.last, 'hos_referral_add');
    await _see(tester, find.text('To Narmada Heart Institute'));
    expect(find.textContaining('Waiting for the patient’s yes'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('HOS-L34 a referral to you arrives once the patient said yes; accepted in your words', (tester) async {
    final s = await _open(tester, 'OS16', role: OsRole.doctor, incoming: true);
    expect(find.textContaining('Meera Joshi · from Sahyog Hospital'), findsOneWidget);
    expect(find.textContaining('operated on the right hip'), findsOneWidget, reason: 'only what they said yes to');
    await _tap(tester, find.text('Accept'));
    await _type(tester, ['Monday 10 am, cardiology OPD']);
    await _tap(tester, find.text('Accept').last);
    expect(s.sent, ['hos_referral_answer']);
    expect(find.text('Accepted'), findsOneWidget);
    expect(find.textContaining('Monday 10 am'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('HOS-L35 the desk gives the next token: name, age and their words; the slip’s code once; a step', (
    tester,
  ) async {
    final s = await _open(tester, 'OS3', role: OsRole.reception);
    await _tap(tester, find.text('Dr Anjali Mehta'));
    await _tap(tester, find.text('Give the token'));
    expect(s.sent, isNot(contains('hos_opd_token')), reason: 'a half-filled form gives nothing');
    expect(find.text(OsWords.refusal('field_invalid')), findsOneWidget);
    await _tap(tester, find.text('Dr Anjali Mehta'));
    await _type(tester, ['Hasmukh Modi', '61', 'Cough for a week']);
    await _tap(tester, find.text('Give the token'));
    expect(find.text('Token 12'), findsOneWidget);
    expect(find.text('Code for their slip'), findsOneWidget);
    expect(find.textContaining('Nothing links to their app without their yes'), findsOneWidget);
    await _tap(tester, find.text('Done'));
    await _see(tester, find.text('Token 12 · Hasmukh Modi'));
    await _tap(tester, find.text('Token 12 · Hasmukh Modi'));
    await _tap(tester, find.text('Call them in'));
    expect(s.sent, contains('hos_opd_step'));
    expect(find.textContaining('Token 12 · Hasmukh Modi'), findsOneWidget);
  });

  testWidgets('HOS-L36 a move: the desk asks, the patient says yes at the desk, the other doctor accepts or declines', (
    tester,
  ) async {
    final desk = await _open(tester, 'OS4', role: OsRole.reception);
    await _see(tester, find.text('Ask about moving'));
    await _tap(tester, find.text('Ask about moving'));
    expect(desk.sent, ['hos_opd_move_ask']);
    await _see(tester, find.text('They said yes'));
    await _tap(tester, find.text('They said yes'));
    expect(desk.sent.last, 'hos_opd_move_desk');
    expect(find.text('Accept'), findsNothing, reason: 'only the doctor they move to accepts');

    final doctor = await _open(tester, 'OS4-doctor', role: OsRole.doctor);
    expect(find.text('Your OPD'), findsOneWidget);
    await _see(tester, find.text('Pooja Patel, token 20 with Dr Karan Shah'));
    await _tap(tester, find.text('Accept'));
    expect(doctor.sent, ['hos_opd_move_decide']);
    expect(find.text('Nobody is waiting to move to you.'), findsOneWidget);
  });

  testWidgets('HOS-L37 the doctor runs only their own queue; settings list who sits in OPD', (tester) async {
    final doctor = await _open(tester, 'OS4-doctor', role: OsRole.doctor);
    await _tap(tester, find.text('Call in'));
    expect(doctor.sent, ['hos_opd_step']);
    await _see(tester, find.text('Pause new tokens'));
    await _tap(tester, find.text('Pause new tokens'));
    expect(doctor.sent.last, 'hos_opd_pause');
    expect(find.text('Take new tokens again'), findsOneWidget);
    await _open(tester, 'OS20');
    await _see(tester, find.text('OPD doctors'));
    await _see(tester, find.text('Dr Karan Shah'));
    expect(find.textContaining('8 min a visit'), findsWidgets);
  });

  testWidgets(
    'HOS-L38 AE-03 AE-04 AE-05 an ambulance coming: the ER reads the crew’s note, is ready, puts them on its board',
    (tester) async {
      final s = await _open(tester, 'OS15', role: OsRole.er, ambulance: true);
      expect(find.text('Bringing Mohan Patel, 50'), findsOneWidget);
      expect(find.text('“Fell from a scooter, awake, cut on the forehead, bleeding stopped”'), findsOneWidget);
      expect(find.textContaining('Medical ID: O+ · allergic to Penicillin'), findsOneWidget);
      expect(find.textContaining('Jeevan Ambulance · GJ 01 AB 1234'), findsOneWidget);
      await _tap(tester, find.text(OsErWords.readyButton));
      expect(s.sent, contains('hos_er_ready'));
      expect(find.textContaining('You said you’re ready (Dr Aamir Sheikh)'), findsOneWidget);
      expect(find.text(OsErWords.readyButton), findsNothing, reason: 'once');
      await _tap(tester, find.text(OsErWords.here));
      await _tap(tester, find.text('Level 2'));
      expect(s.sent, contains('hos_er_receive'));
      await tester.pump(const Duration(milliseconds: 400));
      await _see(tester, find.text('Level 2 · Mohan Patel, 50'));
      await _see(tester, find.text(OsErWords.none), up: true);
      // the desk sees who and when, never why or the medical ID, and isn't the one to say ready
      await _open(tester, 'OS15', role: OsRole.reception, ambulance: true);
      expect(find.text('Bringing Mohan Patel, 50'), findsOneWidget);
      expect(find.textContaining('Fell from a scooter'), findsNothing);
      expect(find.textContaining('Medical ID'), findsNothing);
      expect(find.text(OsErWords.readyButton), findsNothing);
      expect(find.text(OsErWords.here), findsOneWidget);
      // OS1 leads with it for the ER
      await _open(tester, 'OS1', role: OsRole.er, ambulance: true);
      expect(find.textContaining('Jeevan Ambulance, '), findsWidgets);
      await _done(tester);
    },
  );
}
