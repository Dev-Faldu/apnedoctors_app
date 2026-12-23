// Pro, getting in (plan/deep/11-pro-getting-in-and-the-day.md).
// P1, the switch into Pro: the moment ends in Pro with Pro's bar, the two sides kept apart said plainly (P1-01);
// nothing can be tapped until the switch has landed (P1-02); back to her own health is one tap, the same moment in
// reverse (P1-03).
// P2, who are you: Next waits for a clinician (and an AYUSH doctor's system), and the chosen one says which council's
// registration comes next (P2-01); each system's own commission (P2-02); partners go to the Partners app (P2-03).
// P3, your registration: the server's own rule for the number, the register looked up, then P3b; registered in two
// states, both kept (P3-01); suspended or lapsed, refused in the register's words (P3-02); verified on another
// account, refused, and a person checks if it's hers (P3-03).
// P3b, found in the register: the register's words as printed, her name matched (order and initials aside), another
// name said and a person checks (P3b-01); yes goes on to the documents, not me back to her number (P3b-02).
// P3c, three papers: each read and checked as it comes in; Continue waits for all three; another name asks for the
// paper that shows the change (P3c-01); another number on the certificate is never taken quietly (P3c-02); an Aadhaar
// is masked on the phone (P3c-03); a file too big is refused with what to do (P3c-04).
// P3d, a quick selfie: asked first, and a video check with a person instead (P3d-01); too dark is said with what to do
// (P3d-02); deleted once we decide, said on the ask and the camera (P3d-03); a doubtful match goes to a person (P3d-04).
// P4, under review: a pre-check never decides, what it found goes to the person (P4-01); the time is a median, never a
// promise, and past it is said (P4-02); she sets up her Pro meanwhile, shown to no patient until approved (P4-03).
// P4b, one thing to fix: only what was named opens (P4b-01); Send waits for a new photo (P4b-02); the new one is read
// before it goes, and still wrong is said with what to do (P4b-03).
// S1, read from your registration: the specialty only from the fixed table, the line shown (S1-01); a qualification
// the table doesn't know goes to a person, core tools meanwhile (S1-02); wrong or newer, a person corrects it (S1-03).
// S2, how do you practise: at least one way of seeing patients (S2-01); switching one on shows nothing to patients
// until its hours are set (S2-02).
// S3, your Pro: the core always on, her tools on and each a switch (S3-01); a tool from another specialty added, her
// specialty unchanged (S3-02); set up while waiting, Pro opens once approved (S3-03); no tool judges (S3-04).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/screens/kit.dart' show PzToggle, SelfieState;
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart';
import 'package:apnedoctors/screens/pro/pro_kit.dart';

import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/pro_harness.dart';

Future<void> _tap(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('P1-01: the switch lands in Pro, with Pro’s bar and the two sides kept apart', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProSwitch()));
    await tester.pumpAndSettle();

    expect(find.text(SwitchWords.inPro), findsOneWidget);
    expect(find.text(SwitchWords.apart), findsOneWidget);
    for (final tab in ['Today', 'Patients', 'Inbox', 'Studio']) {
      expect(find.text(tab), findsOneWidget, reason: tab);
    }
    expect(find.text('Discover'), findsNothing);
    await _tap(tester, SwitchWords.openToday);
    expect(find.text('opened P5'), findsOneWidget);
  });

  testWidgets('P1-02: nothing can be tapped until the switch has landed', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProSwitch(), reduced: false));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text(SwitchWords.toPro), findsOneWidget);
    expect(find.text(SwitchWords.inPro), findsNothing);
    await tester.tap(find.text(SwitchWords.openToday), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('opened P5'), findsNothing);

    await tester.pump(ProSwitch.length);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(SwitchWords.inPro), findsOneWidget);
    await tester.tap(find.text(SwitchWords.openToday));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('opened P5'), findsOneWidget);
  });

  testWidgets('P1-03: back to her own health is one tap, the same moment in reverse', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProSwitch(toPro: false)));
    await tester.pumpAndSettle();

    expect(find.text(SwitchWords.inYou), findsOneWidget);
    for (final tab in ['Today', 'Discover', 'Fam', 'Care']) {
      expect(find.text(tab), findsOneWidget, reason: tab);
    }
    expect(find.text('Patients'), findsNothing);
    await _tap(tester, SwitchWords.backToPro);
    expect(find.text('opened P1'), findsOneWidget);
  });

  testWidgets('P2-01: Next waits for a clinician, and the chosen one says which council is next', (tester) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProWho()));
    await tester.pumpAndSettle();

    final next = find.widgetWithText(CapsuleButton, WhoWords.go);
    expect(tester.widget<CapsuleButton>(next).onPressed, isNull);
    await _tap(tester, Profession.dentist.label);
    expect(find.text(WhoWords.next(Profession.dentist.council)), findsOneWidget);
    await _tap(tester, Profession.doctor.label);
    expect(find.text(WhoWords.next(Profession.dentist.council)), findsNothing);
    expect(find.text(WhoWords.next(Profession.doctor.council)), findsOneWidget);
    await _tap(tester, WhoWords.go);
    expect(find.text('opened P3'), findsOneWidget);
  });

  testWidgets('P2-02: an AYUSH doctor says which system first; each has its own commission', (tester) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProWho()));
    await tester.pumpAndSettle();

    await _tap(tester, Profession.ayush.label);
    expect(find.text(WhoWords.pickSystem), findsOneWidget);
    expect(tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, WhoWords.go)).onPressed, isNull);
    await _tap(tester, AyushSystem.homoeopathy.label);
    expect(find.text(WhoWords.next('NCH or your state board')), findsOneWidget);
    await _tap(tester, AyushSystem.ayurveda.label);
    expect(find.text(WhoWords.next('NCISM or your state board')), findsOneWidget);
    expect(tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, WhoWords.go)).onPressed, isNotNull);
    // Choosing another clinician puts the system away.
    await _tap(tester, Profession.physio.label);
    expect(find.text(AyushSystem.ayurveda.label), findsNothing);
  });

  testWidgets('P2-03: anyone who runs a pharmacy, lab or other service goes to the Partners app', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProWho()));
    await tester.pumpAndSettle();
    await _tap(tester, WhoWords.partners);
    expect(find.text('opened PT1'), findsOneWidget);
  });

  testWidgets('P3: the number follows the register’s own rule; Look it up searches, then shows what it found', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProRegistration(stage: Reg.wrong)));
    await tester.pumpAndSettle();

    Finder look() => find.widgetWithText(CapsuleButton, RegWords.look);
    expect(find.text(RegWords.wrong), findsOneWidget);
    expect(tester.widget<CapsuleButton>(look()).onPressed, isNull);
    await tester.enterText(find.byType(EditableText).first, 'G-24518');
    await tester.pumpAndSettle();
    expect(find.text(RegWords.wrong), findsNothing);
    expect(find.text('G-24518'), findsNWidgets(2), reason: 'typed, and written on the certificate');

    await tester.tap(look());
    await tester.pump();
    expect(find.text(RegWords.looking(RegWords.stateCouncil('Gujarat'))), findsOneWidget);
    expect(tester.widget<CapsuleButton>(look()).busy, isTrue);
    await tester.pump(ProRegistration.lookup);
    await tester.pumpAndSettle();
    expect(find.text('opened P3b'), findsOneWidget);
  });

  testWidgets('P3-01: registered in two states, both are kept and Look it up waits for both', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProRegistration(stage: Reg.typed)));
    await tester.pumpAndSettle();

    await _tap(tester, RegWords.addAnother);
    expect(find.text(RegWords.both), findsOneWidget);
    expect(tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, RegWords.look)).onPressed, isNull);

    await tester.pumpWidget(proPage(const ProRegistration(stage: Reg.two)));
    await tester.pumpAndSettle();
    expect(find.text(RegWords.alsoLabel), findsOneWidget);
    expect(find.text('${RegWords.stateCouncil('Maharashtra')} · MMC-2011-08812'), findsOneWidget);
    expect(tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, RegWords.look)).onPressed, isNotNull);
  });

  testWidgets('P3-02: a registration the register lists as suspended is refused, in its own words', (tester) async {
    setPhone(tester, const Size(390, 1000));
    await tester.pumpWidget(proPage(const ProRegistration(stage: Reg.suspended)));
    await tester.pumpAndSettle();

    expect(find.text(RegWords.suspendedTitle), findsOneWidget);
    expect(find.textContaining('“Suspended from 3 October 2026.”'), findsOneWidget);
    expect(find.text(RegWords.look), findsNothing);
  });

  testWidgets('P3-03: one already verified on another account is refused; a person checks if it’s hers', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1000));
    await tester.pumpWidget(proPage(const ProRegistration(stage: Reg.taken)));
    await tester.pumpAndSettle();

    expect(find.text(RegWords.takenTitle), findsOneWidget);
    expect(find.text(RegWords.look), findsNothing);
    await _tap(tester, RegWords.tellUs);
    expect(find.text('opened S6'), findsOneWidget);
  });

  testWidgets('P3b-01: the register’s own words; another name is said, and a person checks', (tester) async {
    setPhone(tester, const Size(390, 1400));
    await tester.pumpWidget(proPage(const ProFound()));
    await tester.pumpAndSettle();
    expect(find.text(ProFound.registerName), findsOneWidget);
    expect(find.text(FoundWords.match), findsOneWidget);
    expect(find.text(FoundWords.differsTitle), findsNothing);
    for (final (q, year, _) in ProSample.qualifications) {
      expect(find.textContaining('$q, $year'), findsOneWidget, reason: q);
    }

    await tester.pumpWidget(proPage(const ProFound(differs: true)));
    await tester.pumpAndSettle();
    expect(find.text(ProFound.otherName), findsOneWidget);
    expect(find.text(FoundWords.notYours), findsOneWidget);
    expect(find.text(FoundWords.differsTitle), findsOneWidget);
    expect(find.text(FoundWords.match), findsNothing);
    expect(find.text(FoundWords.yesCheck), findsOneWidget);
  });

  testWidgets('P3b-02: yes goes on to the documents; not me goes back to her number', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProFound()));
    await tester.pumpAndSettle();
    await _tap(tester, FoundWords.yes);
    expect(find.text('opened P3c'), findsOneWidget);

    await tester.pumpWidget(proPage(const ProFound()));
    await tester.pumpAndSettle();
    await _tap(tester, FoundWords.notMe);
    expect(find.text('opened P3'), findsOneWidget);
  });

  Finder goOn() => find.widgetWithText(CapsuleButton, PaperWords.go);

  testWidgets('P3c: each paper is read as it comes in; Continue waits for all three', (tester) async {
    setPhone(tester, const Size(390, 1500));
    await tester.pumpWidget(proPage(const ProPapers()));
    await tester.pumpAndSettle();
    expect(tester.widget<CapsuleButton>(goOn()).onPressed, isNull);
    expect(find.text(PaperWords.take), findsNWidgets(3));

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text(PaperWords.take).first);
      await tester.pump();
      expect(find.textContaining('Reading your'), findsOneWidget);
      await tester.pump(ProPapers.read);
      await tester.pumpAndSettle();
    }
    expect(find.text(PaperWords.numberTyped), findsOneWidget);
    expect(find.text(PaperWords.degreeRead), findsOneWidget);
    expect(tester.widget<CapsuleButton>(goOn()).onPressed, isNotNull);
    await tester.tap(goOn());
    await tester.pumpAndSettle();
    expect(find.text('opened P3d'), findsOneWidget);
  });

  testWidgets('P3c-01: another name on a paper asks for the paper that shows the change', (tester) async {
    setPhone(tester, const Size(390, 1500));
    await tester.pumpWidget(proPage(const ProPapers(stage: Papers.name)));
    await tester.pumpAndSettle();
    expect(find.text(PaperWords.otherName), findsOneWidget);
    expect(find.text(PaperWords.otherNameWhat), findsOneWidget);
    await tester.tap(find.text(PaperWords.addChange));
    await tester.pump(ProPapers.read);
    await tester.pumpAndSettle();
    expect(find.text(PaperWords.changeAdded), findsOneWidget);
    expect(find.text(PaperWords.otherName), findsNothing);
  });

  testWidgets('P3c-02: another number on the certificate is never taken quietly', (tester) async {
    setPhone(tester, const Size(390, 1500));
    await tester.pumpWidget(proPage(const ProPapers(stage: Papers.number)));
    await tester.pumpAndSettle();
    expect(find.text(PaperWords.otherNumber), findsOneWidget);
    expect(tester.widget<CapsuleButton>(goOn()).onPressed, isNull);
    await tester.tap(find.text(PaperWords.changeNumber));
    await tester.pumpAndSettle();
    expect(find.text('opened P3'), findsOneWidget);
  });

  testWidgets('P3c-03 and P3c-04: an Aadhaar is kept masked; a file too big is refused with what to do', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1500));
    await tester.pumpWidget(proPage(const ProPapers(stage: Papers.done)));
    await tester.pumpAndSettle();
    expect(find.text(PaperWords.masked), findsOneWidget);
    expect(find.text(PaperWords.maskRule), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d{4} \d{4} \d{4}')), findsNothing, reason: 'never a whole Aadhaar number');

    await tester.pumpWidget(proPage(const ProPapers(stage: Papers.big)));
    await tester.pumpAndSettle();
    expect(find.text(PaperWords.tooBig), findsOneWidget);
    expect(tester.widget<CapsuleButton>(goOn()).onPressed, isNull);
  });

  testWidgets('P3d-01: the selfie is asked first; a video check with a person instead is always there', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProSelfieAsk()));
    await tester.pumpAndSettle();
    expect(find.text(SelfieWords.kept), findsOneWidget, reason: 'P3d-03: said before the camera opens');
    await _tap(tester, SelfieWords.open);
    expect(find.text('opened P3d-camera'), findsOneWidget);

    await tester.pumpWidget(proPage(const ProSelfieAsk()));
    await tester.pumpAndSettle();
    await _tap(tester, SelfieWords.person);
    expect(find.text('opened P3d-person'), findsOneWidget);

    await tester.pumpWidget(proPage(const ProVideoCheck()));
    await tester.pumpAndSettle();
    Finder book() => find.byWidgetPredicate((w) => w is CapsuleButton && w.label.startsWith(VideoCheckWords.book));
    expect(tester.widget<CapsuleButton>(book()).onPressed, isNull);
    await _tap(tester, VideoCheckWords.times[2]);
    expect(tester.widget<CapsuleButton>(book()).label, '${VideoCheckWords.book}: ${VideoCheckWords.times[2]}');
    await tester.tap(book());
    await tester.pumpAndSettle();
    expect(find.text('opened P4'), findsOneWidget);
  });

  testWidgets('P3d: hold still while the ring draws, then live and matched; Continue to review', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProSelfie()));
    await tester.pumpAndSettle();
    expect(find.text(SelfieWords.note), findsOneWidget, reason: 'P3d-03: kept in view on the camera');
    expect(find.text(SelfieWords.go), findsNothing);
    await tester.tap(find.bySemanticsLabel('Take the selfie'));
    await tester.pump();
    expect(find.text(SelfieWords.hold), findsOneWidget);
    expect(find.text(SelfieWords.person), findsNothing, reason: 'nothing else to tap while it’s held');
    await tester.pump(ProSelfie.hold);
    await tester.pumpAndSettle();
    expect(find.text(SelfieWords.done), findsOneWidget);
    await _tap(tester, SelfieWords.go);
    expect(find.text('opened P4'), findsOneWidget);
  });

  testWidgets('P3d-02 and P3d-04: too dark asks again; a doubtful match goes to a person, never refused', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProSelfie(stage: SelfieState.again)));
    await tester.pumpAndSettle();
    expect(find.text(SelfieWords.dark), findsOneWidget);
    expect(find.bySemanticsLabel('Take the selfie'), findsOneWidget);

    await tester.pumpWidget(proPage(const ProSelfie(stage: SelfieState.unsure)));
    await tester.pumpAndSettle();
    expect(find.text(SelfieWords.unsure), findsOneWidget);
    await _tap(tester, SelfieWords.go);
    expect(find.text('opened P4'), findsOneWidget);
  });

  testWidgets('P4-01: a pre-check never decides; what it found goes to the person', (tester) async {
    setPhone(tester, const Size(390, 1300));
    await tester.pumpWidget(proPage(const ProReview(stage: Review.flag)));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.namesFlag), findsOneWidget);
    expect(find.text(ReviewWords.person), findsOneWidget);
    expect(find.text(ReviewWords.decided), findsNothing);
    expect(find.textContaining('refused'), findsNothing);

    await tester.pumpWidget(proPage(const ProReview(stage: Review.video)));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.liveVideo), findsOneWidget);
    expect(find.text(ReviewWords.liveVideoSub), findsOneWidget);
  });

  testWidgets('P4-02: the time is the last 30 reviews’ median, never a promise; past it, said plainly', (tester) async {
    setPhone(tester, const Size(390, 1300));
    await tester.pumpWidget(proPage(const ProReview()));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.usually), findsOneWidget);
    expect(find.textContaining('guarantee'), findsNothing);

    await tester.pumpWidget(proPage(const ProReview(stage: Review.late)));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.lateLine), findsOneWidget);
    expect(find.text(ReviewWords.usually), findsNothing);
  });

  testWidgets('P4-03: she sets up her Pro while she waits; approved, it goes on to the same set-up', (tester) async {
    setPhone(tester, const Size(390, 1300));
    await tester.pumpWidget(proPage(const ProReview()));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.meanwhileLine), findsOneWidget);
    await _tap(tester, ReviewWords.meanwhile);
    expect(find.text('opened S1'), findsOneWidget);

    await tester.pumpWidget(proPage(const ProReview(stage: Review.yes)));
    await tester.pumpAndSettle();
    expect(find.text(ReviewWords.yesTitle), findsOneWidget);
    expect(find.text(ReviewWords.decided), findsOneWidget);
    await _tap(tester, ReviewWords.setUp);
    expect(find.text('opened S1'), findsOneWidget);
  });

  testWidgets('P4b-01 and P4b-02: only the named paper opens; Send waits for a new photo, then goes back to review', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1300));
    await tester.pumpWidget(proPage(const ProFix()));
    await tester.pumpAndSettle();
    expect(find.text('“${FixWords.ask}”'), findsOneWidget);
    for (final k in FixWords.keptItems) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    expect(find.text(FixWords.take), findsOneWidget, reason: 'one paper opens, nothing else');
    Finder send() => find.widgetWithText(CapsuleButton, FixWords.send);
    expect(tester.widget<CapsuleButton>(send()).onPressed, isNull);

    await _tap(tester, FixWords.take);
    expect(find.text(FixWords.reading), findsOneWidget);
    await tester.pump(ProFix.read);
    await tester.pumpAndSettle();
    expect(find.text(FixWords.read), findsOneWidget);
    await tester.tap(send());
    await tester.pumpAndSettle();
    expect(find.text('opened P4'), findsOneWidget);
  });

  testWidgets('P4b-03: still cut off is said again with what to do, and Send still waits', (tester) async {
    setPhone(tester, const Size(390, 1300));
    await tester.pumpWidget(proPage(const ProFix(stage: Fix.still)));
    await tester.pumpAndSettle();
    expect(find.text(FixWords.still), findsOneWidget);
    expect(tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, FixWords.send)).onPressed, isNull);
    expect(find.text(FixWords.take), findsOneWidget);
  });

  test('S1-01: the specialty comes only from the table; a postgraduate qualification wins over the first degree', () {
    List<String> names(List<String> q) => [for (final (_, s) in readSpecialties(q).read) s.name];
    expect(names(['MD (General Medicine)', 'MBBS']), ['General medicine']);
    expect(names(['MBBS']), ['General practice']);
    expect(names(['DM (Cardiology)', 'MD (General Medicine)', 'MBBS']), ['Cardiology', 'General medicine']);
    expect(names(['BDS']), ['Dentistry']);
    expect(names(['MDS', 'BDS']), ['Dentistry'], reason: 'each specialty once');
    final odd = readSpecialties(['MD (Aviation Medicine)', 'MBBS']);
    expect(odd.read, isEmpty, reason: 'never falls back to the first degree when a higher one is unknown');
    expect(odd.unknown, ['MD (Aviation Medicine)']);
  });

  testWidgets('S1-01 and S1-02: what the register says, the line it used; an unknown one goes to a person', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProSpecialty()));
    await tester.pumpAndSettle();
    expect(find.text('MD (General Medicine), 2013'), findsOneWidget);
    expect(find.text('General medicine'), findsOneWidget);
    expect(find.text('We’ve set you up as a general physician.'), findsOneWidget);
    expect(find.text('MD (General Medicine) → General medicine'), findsOneWidget);
    await _tap(tester, SpecialtyWords.go);
    expect(find.text('opened S2'), findsOneWidget);

    await tester.pumpWidget(
      proPage(const ProSpecialty(qualifications: [('MD (Aviation Medicine)', '2015'), ('MBBS', '2011')])),
    );
    await tester.pumpAndSettle();
    expect(find.text(SpecialtyWords.unknown('MD (Aviation Medicine)')), findsOneWidget);
    expect(find.text(SpecialtyWords.coreOnly), findsOneWidget);
    expect(find.text('General practice'), findsNothing);
  });

  testWidgets('S1-03: wrong or newer than the register is told to a person; nothing changes until then', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1200));
    await tester.pumpWidget(proPage(const ProSpecialty()));
    await tester.pumpAndSettle();
    await _tap(tester, SpecialtyWords.change);
    final send = find.widgetWithText(CapsuleButton, SpecialtyWords.change);
    expect(tester.widget<CapsuleButton>(send).onPressed, isNull);
    await _tap(tester, SpecialtyWords.newer);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text(SpecialtyWords.sent), findsOneWidget);
  });

  testWidgets('S2-01 and S2-02: at least one way of seeing patients; nothing reaches patients until its hours', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1100));
    await tester.pumpWidget(proPage(const ProPractise()));
    await tester.pumpAndSettle();
    Finder next() => find.widgetWithText(CapsuleButton, PractiseWords.go);
    expect(find.textContaining(PractiseWords.fromClinic), findsOneWidget, reason: 'OPD on, with why');
    expect(find.text(PractiseWords.nothingYet), findsOneWidget);
    expect(tester.widget<CapsuleButton>(next()).onPressed, isNotNull);

    await tester.tap(find.text('OPD'));
    await tester.pumpAndSettle();
    expect(find.text(PractiseWords.none), findsOneWidget);
    expect(tester.widget<CapsuleButton>(next()).onPressed, isNull);

    await tester.tap(find.text('Video'));
    await tester.pumpAndSettle();
    expect(find.text(PractiseWords.none), findsNothing);
    await tester.tap(next());
    await tester.pumpAndSettle();
    expect(find.text('opened S3'), findsOneWidget);
  });

  testWidgets('S3-01 and S3-04: the core is always on; her tools start on and switch off; no tool judges', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProBuilt()));
    await tester.pumpAndSettle();
    expect(find.text(BuiltWords.always), findsNWidgets(BuiltWords.coreTools.length));
    final first = BuiltWords.yourTools.first.name;
    PzToggle toggle(String name) =>
        tester.widget<PzToggle>(find.byWidgetPredicate((w) => w is PzToggle && w.label == name));
    expect(toggle(first).on, isTrue);
    await tester.tap(find.text(first));
    await tester.pumpAndSettle();
    expect(toggle(first).on, isFalse);
    expect(find.text(BuiltWords.rule), findsOneWidget);
    await _tap(tester, BuiltWords.open);
    expect(find.text('opened P5'), findsOneWidget);
  });

  testWidgets('S3-02 and S3-03: a tool from another specialty is added, the specialty unchanged; kept while waiting', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 1700));
    await tester.pumpWidget(proPage(const ProBuilt(approved: false)));
    await tester.pumpAndSettle();
    expect(find.text(BuiltWords.addedTitle), findsNothing);
    await _tap(tester, BuiltWords.add);
    expect(find.text(BuiltWords.addNote), findsOneWidget);
    await tester.tap(find.textContaining('Geriatrics: '));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text(BuiltWords.addedTitle), findsOneWidget);
    expect(find.text(BuiltWords.others['Geriatrics']!.name), findsOneWidget);
    expect(find.text(BuiltWords.specialty), findsOneWidget, reason: 'her specialty stays as the register says');
    expect(find.text(BuiltWords.waitingLine), findsOneWidget);
    await _tap(tester, BuiltWords.backToReview);
    expect(find.text('opened P4'), findsOneWidget);
  });
}
