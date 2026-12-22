import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';

import 'dart:ui' show Tristate;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/get_started/pz_number.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/application_screen.dart';
import 'package:apnedoctors/features/pro/doctor.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/features/pro/pro_art.dart';
import 'package:apnedoctors/screens/pro/pro_sample.dart' show ProStage, SampleProDesk;

import '../support/code_driver.dart' show codeInput;
import '../support/fonts.dart';
import '../support/returning_driver.dart';
import '../support/review_driver.dart';

MemoryLaunchStore partnerStore({String? kind = 'doctor'}) => MemoryLaunchStore()
  ..openedBefore = true
  ..proKind = kind;

/// Opens the application of the kind chosen on this phone, signed in.
Future<AppFlow> openApplication(
  WidgetTester tester, {
  FakeProService? pro,
  FakePicker? picker,
  MemoryLaunchStore? store,
  FakeAccountService? account,
  FakeDoctorService? doctor,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final f = await pumpFlow(
    tester,
    initial: Routes.application,
    store: store ?? partnerStore(),
    signedIn: true,
    pro: pro ?? FakeProService(),
    picker: picker,
    account: account,
    doctor: doctor,
    size: size,
    textScale: textScale,
  );
  await play(tester, 2);
  return f;
}

Finder field(String label) => find.bySemanticsLabel(label);

Future<void> type(WidgetTester tester, String label, String text) async {
  final f = find.descendant(
    of: find.byWidgetPredicate((w) => w is ProFieldBox && w.field.label == label),
    matching: find.byType(EditableText),
  );
  await tester.ensureVisible(f);
  await tester.enterText(f, text);
  await tester.pump();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await play(tester, 2);
}

Future<void> tapLabel(WidgetTester tester, String label) async {
  final f = find.bySemanticsLabel(label).last;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await play(tester, 2);
}

/// For doctors and partners (docs/product/specs/pro.md, PR-01–PR-21).
void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('PR-04 the app checks every field with the server\'s own rule, character for character', () {
      // the newest definition of the fields (PRO-01 added a doctor's profession and degrees)
      final sql = File('../../supabase/migrations/20261209090000_pro_in_depth.sql').readAsStringSync();
      final rows = RegExp(r"\('(\w+)',\s+'(\w+)',\s+(true|false),\s+'([^']+)'\)").allMatches(sql).toList();
      expect(rows, hasLength(20), reason: 'every field the server knows');
      for (final r in rows) {
        final kind = ProKind.from(r[1])!;
        final f = proFields[kind]!.singleWhere((x) => x.key == r[2], orElse: () => fail('${r[2]} missing'));
        expect(f.required, r[3] == 'true', reason: f.key);
        expect(f.pattern, r[4], reason: f.key);
      }
      expect(proFields.values.expand((x) => x).length, rows.length, reason: 'nothing the server doesn\'t know');
    });

    test('PR-04 PR-06 plain words for what to fix; optional fields may stay empty', () {
      final doc = {for (final f in proFields[ProKind.doctor]!) f.key: f};
      expect(doc['registration_year']!.check('2014'), isNull);
      expect(doc['registration_year']!.check('1949'), 'A year like 2014.');
      expect(doc['full_name']!.check('  '), 'Needed.');
      expect(doc['hpr_id']!.check(''), isNull, reason: 'optional, left empty');
      expect(doc['hpr_id']!.check('1234567890123'), 'An HPR ID is 14 digits.');
      expect(doc['hpr_id']!.check('12345678901234'), isNull);
      expect(doc['registration_number']!.check('G-28411 '), isNull, reason: 'the server trims too');
      expect(doc['registration_number']!.check('G#28'), 'Use letters, numbers and / . - only.');
      final gst = proFields[ProKind.pharmacy]!.singleWhere((f) => f.key == 'gstin');
      expect(gst.check('24ABCDE1234F1Z5'), isNull);
      expect(gst.check('24abcde1234f1z5'), isNotNull, reason: 'GSTINs are capitals (the field types them so)');
    });

    test('PR-08 a file is checked on the phone first: PDF, JPG or PNG, not empty, 10 MB at most', () {
      expect(pdf.problem, isNull);
      expect(PickedDoc(name: 'scan.JPEG', bytes: Uint8List(3)).mime, 'image/jpeg');
      expect(PickedDoc(name: 'a.png', bytes: Uint8List(3)).extension, 'png');
      expect(PickedDoc(name: 'notes.docx', bytes: Uint8List(3)).problem, ProCopy.wrongType);
      expect(PickedDoc(name: 'blank.pdf', bytes: Uint8List(0)).problem, ProCopy.emptyFile);
      expect(PickedDoc(name: 'big.pdf', bytes: Uint8List(0), knownSize: 10485761).problem, ProCopy.tooBig);
      expect(PickedDoc(name: 'edge.pdf', bytes: Uint8List(10485760)).problem, isNull);
    });

    test('PR-07 PR-15 the server\'s rows read carefully', () {
      expect(proApplicationFrom({'kind': 'doctor'}, null), isNull);
      expect(proApplicationFrom({'id': 'a', 'kind': 'dentist'}, null), isNull);
      final a = proApplicationFrom(
        {
          'id': 'a',
          'kind': 'doctor',
          'status': 'needs_changes',
          'details': {'full_name': 'Asha Rao', 'odd': 3},
          'fix_fields': ['registration_number', 'selfie', 4],
          'reason': 'The number doesn’t match the council’s register.',
          'decided_at': '2026-11-30T08:00:00Z',
        },
        [
          {'kind': 'certificate', 'uploaded_at': '2026-11-29T08:00:00Z'},
          {'kind': 'selfie', 'uploaded_at': '2026-11-30T09:00:00Z'},
          {'kind': 'tattoo'},
        ],
      )!;
      expect(a.status, ProStatus.needsChanges);
      expect(a.details, {'full_name': 'Asha Rao'});
      expect(a.fixFields, ['registration_number', 'selfie']);
      expect(a.documents, {ProDoc.certificate, ProDoc.selfie});
      expect(a.fresh, {ProDoc.selfie}, reason: 'only what came after the decision is new');
      expect(a.canEdit('registration_number'), isTrue);
      expect(a.canEdit('full_name'), isFalse);
    });

    test('PR-05 a refusal names its field', () {
      final r = proRefusal(const PostgrestException(message: 'field_invalid', details: 'gstin'));
      expect([r.word, r.what], ['field_invalid', 'gstin']);
    });

    test('PR-21 the practice card in words', () {
      expect(CardLayout.lines(ProKind.doctor, asha), [
        'General medicine',
        'Gujarat Medical Council · Reg. G-28411',
        'Since 2014',
      ]);
      expect(CardLayout.lines(ProKind.lab, {'lab_name': 'Sai Path Lab'}), isEmpty);
      final spoken = CardLayout.spoken(ProKind.doctor, asha, {ProDoc.certificate}, ProStatus.submitted);
      expect(spoken, contains('Asha Rao'));
      expect(spoken, contains('Your registration certificate: attached'));
      expect(spoken, contains('A selfie: not yet'));
      expect(spoken, contains('Being checked'));
    });
  });

  group('getting there', () {
    testWidgets('PR-01 For doctors on Welcome opens the partner welcome; Back to ApneDoctors returns', (tester) async {
      final f = await pumpFlow(tester);
      await tester.pump(const Duration(seconds: 6)); // Welcome has arrived
      await tester.tap(find.bySemanticsLabel('Join as a doctor or partner'));
      await play(tester, 2);
      expect(where(f), Routes.partners);
      expect(find.bySemanticsLabel('care for patients, your way.'), findsOneWidget);
      await tapText(tester, ProCopy.back);
      expect(where(f), '/');
    });

    testWidgets('PR-02 a kind chosen is kept on this phone, and the flow resumes there', (tester) async {
      final f = await pumpFlow(tester, initial: Routes.partners);
      await play(tester, 1);
      await tapText(tester, ProCopy.join);
      expect(find.bySemanticsLabel('join as a partner.'), findsOneWidget);
      await tapLabel(tester, '${ProKind.lab.label}. ${ProKind.lab.asks}');
      await tapText(tester, ProCopy.next);
      expect(f.store.proKind, 'lab');
      expect(where(f), Routes.partnersSignIn);
      expect(find.text(PzNumberCopy.question), findsOneWidget);
      expect(find.text(PzNumberCopy.partnerLine), findsOneWidget);
      expect(find.bySemanticsLabel('Already have an account? Sign in'), findsNothing, reason: 'no other door here');

      // closed and opened again, not signed in: back on "join as a partner.", Lab still chosen
      final again = await pumpFlow(tester, store: f.store, restore: true, key: UniqueKey());
      await play(tester, 2);
      expect(where(again), Routes.partnersJoin);
      final lab = tester.getSemantics(find.bySemanticsLabel('${ProKind.lab.label}. ${ProKind.lab.asks}'));
      expect(lab.flagsCollection.isSelected, Tristate.isTrue);
    });

    testWidgets('PR-03 PRO-15 a partner\'s number can make an account; after the code, a doctor\'s Pro', (
      tester,
    ) async {
      final store = partnerStore()
        ..pendingCode = PendingCode(e164: '+919876543210', sentAt: clock.now(), door: 'partner');
      final f = await pumpFlow(
        tester,
        initial: Routes.code,
        store: store,
        account: FakeAccountService(answer: AccountLoaded(account())),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(codeInput, '482913');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1700));
      await play(tester, 5);
      // a doctor's Pro (deep 11): the switch, then where they stand (nothing yet: what they practise)
      expect(where(f), '/s/P2', reason: 'not About you');
      expect(find.text('What do you practise?'), findsOneWidget);
    });

    testWidgets('PR-03 PRO-15 a number that already has a patient account: the same account, their Pro', (
      tester,
    ) async {
      final store = partnerStore()
        ..pendingCode = PendingCode(e164: '+919876543210', sentAt: clock.now(), door: 'partner');
      final f = await pumpFlow(
        tester,
        initial: Routes.code,
        store: store,
        account: FakeAccountService(answer: AccountLoaded(doneAccount())),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(codeInput, '482913');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1700));
      await play(tester, 5);
      expect(where(f), '/s/P2');
      expect(f.store.onboardingStep, 'done', reason: 'their patient side is kept as it is');
    });

    testWidgets('PR-18 signing in on a new phone with an application and no patient setup: the application', (
      tester,
    ) async {
      final store = MemoryLaunchStore()
        ..openedBefore = true
        ..pendingCode = PendingCode(e164: '+919876543210', sentAt: clock.now(), door: 'sign_in');
      final f = await pumpFlow(
        tester,
        initial: Routes.code,
        store: store,
        account: FakeAccountService(
          answer: AccountLoaded(
            account(
              pro: const ProApplicationState(kind: 'pharmacy', status: ProStatus.checking),
            ),
          ),
        ),
        pro: FakeProService(
          app: ProApplication(id: 'p', kind: ProKind.pharmacy, status: ProStatus.checking),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(codeInput, '482913');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1700));
      await play(tester, 5);
      expect(where(f), Routes.application);
      expect(f.store.proKind, 'pharmacy');
      expect(find.bySemanticsLabel('where it stands.'), findsOneWidget);
    });

    testWidgets('PR-18 reopened, signed in, with an application on its way: where it stands, from the server', (
      tester,
    ) async {
      final desk = SampleProDesk(ProStage.review);
      final f = await pumpFlow(tester, store: partnerStore(), signedIn: true, restore: true, proDesk: desk);
      await play(tester, 3);
      // reopened: the switch into Pro, then where it stands, read from the server
      expect(where(f), '/s/P4');
      expect(desk.calls, contains('application'));
      expect(find.text('With a person now'), findsOneWidget);
      // let the last reads land before the page goes
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('your details (PR3)', () {
    testWidgets('PR-04 a field typed wrong is said under it, before anything is saved', (tester) async {
      final pro = FakeProService();
      await openApplication(tester, pro: pro);
      for (final e in asha.entries.where((e) => e.key != 'registration_year')) {
        final label = proFields[ProKind.doctor]!.singleWhere((f) => f.key == e.key).label;
        await type(tester, label, e.value);
      }
      await type(tester, 'Year of registration', '1932');
      await tapText(tester, ProCopy.next);
      expect(find.text('A year like 2014.'), findsOneWidget);
      expect(pro.saves, isEmpty);
      await type(tester, 'Year of registration', '2099');
      await tapText(tester, ProCopy.next);
      expect(find.text('That year hasn’t come yet.'), findsOneWidget);
      expect(pro.saves, isEmpty);
    });

    testWidgets('PR-04 PR-06 everything right, the HPR ID left empty: saved as a draft, on to documents', (
      tester,
    ) async {
      final pro = FakeProService();
      await openApplication(tester, pro: pro);
      for (final f in proFields[ProKind.doctor]!.where((f) => asha.containsKey(f.key))) {
        await type(tester, f.label, asha[f.key]!);
      }
      expect(find.text('Asha Rao'), findsWidgets, reason: 'it lands on the card as you type');
      await tapText(tester, ProCopy.next);
      expect(pro.saves.single, {...asha, 'hpr_id': null, 'profession': null, 'qualifications': null});
      expect(find.bySemanticsLabel('three documents.'), findsOneWidget);
    });

    testWidgets('PR-05 the server refuses a field anyway: its words land on that field', (tester) async {
      final pro = FakeProService(
        app: doctorApp(),
        saveRefusal: const ProSaveRefused('field_invalid', field: 'registration_number'),
      );
      await openApplication(tester, pro: pro);
      await tapLabel(tester, 'Back');
      // a draft with everything filled opens on documents; back to the details
      await tapText(tester, ProCopy.next);
      expect(find.text('Use letters, numbers and / . - only.'), findsOneWidget);
    });

    testWidgets('PR-07 closed half way: the draft comes back from the server', (tester) async {
      await openApplication(
        tester,
        pro: FakeProService(app: doctorApp(details: {'full_name': 'Asha Rao'})),
      );
      expect(find.bySemanticsLabel('your registration.'), findsOneWidget);
      final name = tester.widget<EditableText>(
        find.descendant(
          of: find.byWidgetPredicate((w) => w is ProFieldBox && w.field.key == 'full_name'),
          matching: find.byType(EditableText),
        ),
      );
      expect(name.controller.text, 'Asha Rao');
    });

    testWidgets('the application can\'t be reached: said, with Try again; never a guess', (tester) async {
      final pro = FakeProService(unreachable: true);
      await openApplication(tester, pro: pro);
      expect(find.text(ProCopy.couldNotLoad), findsOneWidget);
      pro.unreachable = false;
      await tapText(tester, ProCopy.tryAgain);
      expect(pro.loads, 2);
      expect(find.bySemanticsLabel('your registration.'), findsOneWidget);
    });
  });

  group('documents (PR4)', () {
    testWidgets('PR-08 a wrong file is refused on the phone with why; nothing is sent', (tester) async {
      final pro = FakeProService(app: doctorApp());
      await openApplication(
        tester,
        pro: pro,
        picker: FakePicker(
          file: PickedDoc(name: 'notes.docx', bytes: Uint8List(9)),
        ),
      );
      await tapText(tester, ProCopy.chooseFile);
      expect(find.text(ProCopy.wrongType), findsOneWidget);
      expect(pro.uploads, isEmpty);
    });

    testWidgets('PR-09 an upload fails: that document says so with Try again; the others stay', (tester) async {
      final pro = FakeProService(
        app: doctorApp(documents: {ProDoc.governmentId}),
        uploadError: ProCopy.uploadFailed,
      );
      await openApplication(
        tester,
        pro: pro,
        picker: FakePicker(file: pdf),
      );
      await tapText(tester, ProCopy.chooseFile);
      expect(find.text(ProCopy.uploadFailed), findsOneWidget);
      expect(find.text(ProCopy.attached), findsOneWidget, reason: 'the ID is still attached');
      pro.uploadError = null;
      await tapText(tester, ProCopy.tryAgain);
      expect(pro.uploads.map((u) => u.$2), ['registration.pdf', 'registration.pdf'], reason: 'the same file again');
      expect(find.text(ProCopy.attached), findsNWidgets(2));
    });

    testWidgets('PR-10 a document replaced: the newest is sent; still one stamp for it', (tester) async {
      final pro = FakeProService(app: doctorApp(documents: {ProDoc.certificate}));
      await openApplication(
        tester,
        pro: pro,
        picker: FakePicker(file: pdf),
      );
      await tapText(tester, ProCopy.replace);
      expect(pro.uploads.single.$1, ProDoc.certificate);
      expect(pro.app!.documents, {ProDoc.certificate});
    });

    testWidgets('a selfie is taken with the front camera', (tester) async {
      final picker = FakePicker(photo: jpg);
      final pro = FakeProService(app: doctorApp(documents: {ProDoc.certificate, ProDoc.degree, ProDoc.governmentId}));
      await openApplication(tester, pro: pro, picker: picker);
      await tapText(tester, ProCopy.takePhoto);
      expect(picker.fronts, [true]);
      expect(pro.uploads.single, (ProDoc.selfie, 'IMG_2041.jpg'));
    });

    testWidgets('PR-11 Send for checking with something missing: it says which; nothing is sent', (tester) async {
      final pro = FakeProService(app: doctorApp(documents: {ProDoc.certificate, ProDoc.degree, ProDoc.governmentId}));
      await openApplication(tester, pro: pro);
      await tapText(tester, ProCopy.send);
      expect(find.text('Still needed: a selfie.'), findsOneWidget);
      expect(pro.submits, 0);
    });

    testWidgets('PR-12 PR-13 sent once, however often it\'s tapped; then where it stands, locked', (tester) async {
      final pro = FakeProService(app: doctorApp(documents: ProDoc.values.toSet()))..holdSubmit = Completer();
      final f = await openApplication(tester, pro: pro);
      await tester.tap(find.text(ProCopy.send));
      await tester.pump();
      await tester.tap(find.text(ProCopy.sending), warnIfMissed: false);
      await tester.pump();
      expect(pro.submits, 1);
      pro.holdSubmit!.complete(const ProSubmitted());
      await play(tester, 2);
      expect(find.bySemanticsLabel('where it stands.'), findsOneWidget);
      expect(find.bySemanticsLabel('Sent. Checking comes next.'), findsOneWidget);
      expect(find.byType(ProFieldBox), findsNothing, reason: 'nothing can change while it\'s checked');
      expect(where(f), Routes.application);
    });
  });

  group('where it stands (PR5)', () {
    testWidgets('PR-14 being checked, then approved: the line moves; the tick, and the honest next line', (
      tester,
    ) async {
      final pro = FakeProService(
        app: doctorApp(status: ProStatus.checking, documents: ProDoc.values.toSet()),
      );
      await openApplication(tester, pro: pro);
      expect(find.bySemanticsLabel('Sent. Being checked now.'), findsOneWidget);
      pro.app = pro.app!.copyWith(status: ProStatus.approved);
      await tapText(tester, 'Check again');
      expect(find.bySemanticsLabel('you’re verified.'), findsOneWidget);
      // a verified doctor's home goes on: booking is honestly next, and the switch that puts them online (PR8)
      expect(find.text(DoctorCopy.next), findsOneWidget);
      expect(find.bySemanticsLabel('Sent, checked and approved.'), findsOneWidget);
      await tester.pump();
      expect(find.bySemanticsLabel(DoctorCopy.title), findsWidgets);
    });

    testWidgets('PR-35 a verified doctor goes online and off; on, they say so every minute', (tester) async {
      final doctor = FakeDoctorService();
      await openApplication(
        tester,
        pro: FakeProService(
          app: doctorApp(status: ProStatus.approved, documents: ProDoc.values.toSet()),
        ),
        doctor: doctor,
      );
      await tester.pump();
      expect(find.text(DoctorCopy.offLine), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(DoctorCopy.title).last);
      await tester.pump();
      expect(doctor.sent, [true]);
      expect(find.text(DoctorCopy.onLine), findsOneWidget);
      await tester.pump(presenceBeat);
      await tester.pump(presenceBeat);
      expect(doctor.sent, [true, true, true]);
      await tester.tap(find.bySemanticsLabel(DoctorCopy.title).last);
      await tester.pump();
      expect(doctor.sent.last, false);
      await tester.pump(presenceBeat * 2);
      expect(doctor.sent, [true, true, true, false], reason: 'off: nothing more is sent');
    });

    testWidgets('PR-36 leaving the screen or the app going to the background: away at once; back on return', (
      tester,
    ) async {
      final doctor = FakeDoctorService();
      await openApplication(
        tester,
        pro: FakeProService(
          app: doctorApp(status: ProStatus.approved, documents: ProDoc.values.toSet()),
        ),
        doctor: doctor,
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel(DoctorCopy.title).last);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(doctor.sent.last, false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(doctor.sent.last, true);
      // leaving the screen
      await tester.pumpWidget(const SizedBox());
      expect(doctor.sent.last, false);
    });

    testWidgets('PR-39 the switch can\'t reach the server: it stays as it was, with Try again words', (tester) async {
      final doctor = FakeDoctorService(works: false);
      await openApplication(
        tester,
        pro: FakeProService(
          app: doctorApp(status: ProStatus.approved, documents: ProDoc.values.toSet()),
        ),
        doctor: doctor,
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel(DoctorCopy.title).last);
      await tester.pump();
      expect(find.text(DoctorCopy.failed), findsOneWidget);
      expect(find.text(DoctorCopy.offLine), findsOneWidget);
    });

    testWidgets('PR8 pharmacies, labs and hospitals: no switch yet, their home comes next', (tester) async {
      await openApplication(
        tester,
        store: partnerStore(kind: 'pharmacy'),
        pro: FakeProService(
          app: ProApplication(
            id: 'p',
            kind: ProKind.pharmacy,
            status: ProStatus.approved,
            documents: ProDoc.values.toSet(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text(ProCopy.verifiedNext), findsOneWidget);
      expect(find.bySemanticsLabel(DoctorCopy.title), findsNothing);
    });

    testWidgets('PR-15 needs changes: the reason; only what was named opens; sending again works', (tester) async {
      final pro = FakeProService(
        app: doctorApp(
          status: ProStatus.needsChanges,
          documents: ProDoc.values.toSet(),
          fixFields: ['registration_number'],
          reason: 'The number doesn’t match the council’s register.',
        ),
      );
      await openApplication(tester, pro: pro);
      expect(find.text('The number doesn’t match the council’s register.'), findsOneWidget);
      expect(find.text('Registration number'), findsOneWidget, reason: 'named, as a thing to fix');
      await tapText(tester, ProCopy.fix);
      final name = find.byWidgetPredicate((w) => w is ProFieldBox && w.field.key == 'full_name');
      expect(tester.widget<ProFieldBox>(name).locked, isTrue);
      await type(tester, 'Registration number', 'G-28414');
      await tapText(tester, ProCopy.next);
      expect(pro.saves.single, {'registration_number': 'G-28414'}, reason: 'only what may change is sent');
      await tapText(tester, ProCopy.send);
      expect(pro.submits, 1);
      expect(find.bySemanticsLabel('where it stands.'), findsOneWidget);
    });

    testWidgets('PR-15 a new document asked for: Send waits for it', (tester) async {
      final pro = FakeProService(
        app: doctorApp(
          status: ProStatus.needsChanges,
          documents: ProDoc.values.toSet(),
          fixFields: ['selfie'],
          reason: 'The selfie is too dark.',
        ),
      );
      await openApplication(
        tester,
        pro: pro,
        picker: FakePicker(photo: jpg),
      );
      await tapText(tester, ProCopy.fix);
      expect(find.text('A new one was asked for.'), findsOneWidget);
      await tapText(tester, ProCopy.send);
      expect(find.text('Still needed: a selfie.'), findsOneWidget);
      expect(pro.submits, 0);
      await tapText(tester, ProCopy.takePhoto);
      await tapText(tester, ProCopy.send);
      expect(pro.submits, 1);
    });

    testWidgets('PR-16 not approved: the reason, and how to ask about it', (tester) async {
      await openApplication(
        tester,
        pro: FakeProService(
          app: doctorApp(status: ProStatus.rejected, reason: 'The registration couldn’t be found.'),
        ),
      );
      expect(find.bySemanticsLabel('not approved.'), findsOneWidget);
      expect(find.text('The registration couldn’t be found.'), findsOneWidget);
      expect(find.text(ProCopy.rejectedAsk), findsOneWidget);
    });

    testWidgets('PR-17 Use ApneDoctors as a patient: the patient path, where it stands', (tester) async {
      final f = await openApplication(
        tester,
        pro: FakeProService(app: doctorApp(status: ProStatus.submitted)),
        account: FakeAccountService(answer: AccountLoaded(account())),
      );
      await tapText(tester, ProCopy.asPatient);
      await play(tester, 2);
      expect(f.store.proKind, isNull);
      expect(where(f), Routes.aboutYou);
    });

    testWidgets('signing out forgets the partner choice on this phone', (tester) async {
      final store = partnerStore();
      await clearPhone(store);
      expect(store.proKind, isNull);
    });
  });

  group('every phone', () {
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      for (final scale in const [1.0, 2.0]) {
        testWidgets(
          'PR-19 ${size.width.toInt()}x${size.height.toInt()} at ${(scale * 100).toInt()}%: nothing overflows',
          (tester) async {
            final pro = FakeProService(app: doctorApp(details: {'full_name': 'Asha Rao'}));
            await openApplication(tester, pro: pro, size: size, textScale: scale);
            await tapText(tester, ProCopy.next);
            expect(tester.takeException(), isNull);
            pro.app = doctorApp(documents: {ProDoc.certificate});
            await tapLabel(tester, 'Back');
            await tester.pump();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('PR-21 every field and document is labelled', (tester) async {
      await openApplication(tester, pro: FakeProService());
      for (final f in proFields[ProKind.doctor]!) {
        expect(field(f.label), findsWidgets, reason: f.label);
      }
      expect(find.bySemanticsLabel(RegExp('^Your practice card, Doctor')), findsOneWidget);
    });

    testWidgets('PR-20 reduced motion: nothing ticking on where it stands', (tester) async {
      await openApplication(
        tester,
        pro: FakeProService(app: doctorApp(status: ProStatus.checking)),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
