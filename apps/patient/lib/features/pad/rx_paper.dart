import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import '../book/book.dart' show BookCopy;
import 'rx.dart';

/// The words of the pad and the plan.
abstract final class RxCopy {
  // the doctor's pad
  static const label = 'THE PAD';
  static const briefLabel = 'THE BRIEF';
  static const theirWords = 'IN THEIR WORDS';
  static const noWords = 'They didn’t write anything when booking.';
  static String allergyBand(List<String> a) => 'Allergy: ${a.join(', ')} (their card, shared today)';
  static const noAllergyShared = 'No allergies shared. Ask them.';
  static String conditions(List<String> c) => 'A doctor told them: ${c.join(', ')}';
  static const lastVisit = 'LAST VISIT WITH YOU';
  static const taking = 'YOUR MEDICINES, LAST 2 WEEKS';
  static String takingLine(Taking t) => '${t.taken} of ${t.due} taken, as they marked them.';
  static String skippedAt(Map<String, int> s) => s.isEmpty
      ? 'None skipped.'
      : 'Skipped: ${[for (final e in s.entries) '${e.value} at ${switch (e.key) {
            'morning' => 'breakfast',
            'afternoon' => 'lunch',
            _ => 'dinner',
          }}'].join(', ')}.';
  static const takingNote = 'Exactly as they logged it. Nothing is added or explained.';
  static const firstVisit = 'Their first visit with you.';
  static String dayAfter(String a) => 'The day after: ${a == 'worse' ? 'worse' : a}';
  static const write = 'Write prescription';
  static const keepWriting = 'Keep writing';
  static const seeSigned = 'See what you signed';
  static const medicines = 'MEDICINES';
  static const addMedicine = 'Add a medicine';
  static const repeatLast = 'Repeat last';
  static const useTemplate = 'Use a template';
  static const copiedCheck = 'Copied: check it';
  static const checkIt = 'I’ve checked it';
  static const remove = 'Remove';
  static const tests = 'TESTS';
  static const advice = 'ADVICE';
  static const seeAgain = 'SEE THEM AGAIN';
  static const comeBack = 'COME BACK SOONER IF';
  static const note = 'Your note (optional)';
  static const noteHint = 'In your words, for them. Up to 600 letters.';
  static const addTest = 'Add a test';
  static const addAdvice = 'Add advice';
  static const addSign = 'Add a sign';
  static const add = 'Add';
  static String review(int? d) => switch (d) {
    null => 'Not needed',
    1 => 'Tomorrow',
    7 => 'In 1 week',
    14 => 'In 2 weeks',
    _ => 'In $d days',
  };
  static const reviews = [2, 7, 14, null];
  static const checkOnce = 'Check it once';
  static const checkCopied = 'Check the copied lines first';
  static const writeSomething = 'Add a medicine, a test or advice';
  static const nothingToRepeat = 'Nothing to repeat: you haven’t signed one for them before.';
  static const noTemplates = 'No templates yet. Save one from a prescription’s check.';

  // P17, P18
  static const medicineLabel = 'ADD A MEDICINE';
  static const name = 'Medicine, as you’d write it';
  static const nameHint = 'Generic name first, as the NMC asks, with its strength.';
  static const youOften = 'You often write';
  static const howMuch = 'How much';
  static const when = 'When';
  static const onSchedule = 'On a schedule';
  static const whenNeeded = 'When needed';
  static const morning = 'Morning';
  static const afternoon = 'Afternoon';
  static const night = 'Night';
  static const onlyIf = 'Only if';
  static const onlyIfHint = 'Like “temperature above 100°F”.';
  static const atMost = 'At most a day';
  static const gap = 'Hours apart, at least';
  static const food = 'Food';
  static const after = 'After food';
  static const before = 'Before food';
  static const any = 'Any time';
  static const forDays = 'For';
  static const untilStop = 'Until I say stop';
  static const purpose = '“For …” (optional)';
  static const purposeHint = 'In your words, like “for fever”.';
  static const missedLabel = 'If a dose is missed (optional)';
  static const missedHint = 'Your words. They see this when they miss one, and nothing else is said.';
  static String howTheyRead(String name) => 'HOW ${name.split(' ').first.toUpperCase()} WILL READ IT';
  static const done = 'Done';
  static const saving = 'Saving';
  static String days(int d) => d == 1 ? '1 day' : '$d days';
  static String unit(String u) => switch (u) {
    'tablet' => 'Tablets',
    'capsule' => 'Capsules',
    'ml' => 'ml',
    'sachet' => 'Sachets',
    'drop' => 'Drops',
    'puff' => 'Puffs',
    'application' => 'Apply',
    _ => 'Units',
  };
  static String field(String what) => switch (what) {
    'name' => 'Write the medicine’s name, 2 to 80 letters.',
    'amount' => 'An amount from ¼ to 50.',
    'times' => 'Pick at least one time of day.',
    'when_needed' => 'Say when it’s needed, 2 to 80 letters.',
    'purpose' => 'Keep “for …” to 60 letters.',
    _ => 'Check this line and try again.',
  };

  // P19
  static const allergyTitle = 'check their\nallergy.';
  static String allergyWhy(String name, String allergy, String medicine) =>
      '${name.split(' ').first} said they’re allergic to $allergy (their card, shared today). You added $medicine.';
  static const chooseAnother = 'Choose another';
  static const keepIt = 'Keep it, I’ve checked';
  static const allergyNoted = 'Kept by the doctor despite a stated allergy';

  // P21–P23
  static const previewLabel = 'CHECK IT ONCE';
  static const sign = 'Sign and send';
  static const signing = 'Signing';
  static const edit = 'Edit';
  static const saveTemplate = 'Save as a template';
  static const templateName = 'Template name';
  static const templateSaved = 'Saved as a template.';
  static const sent = 'sent.';
  static String sentLine(DateTime at, String name) =>
      'Signed at ${BookCopy.time(at)}. ${name.split(' ').first} has it on their phone now.';
  static const seenBack = 'Seen, back to Today';
  static const backToday = 'Back to Today';
  static const stillWithThem = 'Back to Today, still with them';
  static const notSaved = 'That didn’t save. Check your connection, then try again.';
  static String refused(String word) => switch (word) {
    'already_signed' => 'It’s signed already, so it can’t change.',
    'lines_unchecked' => checkCopied,
    'nothing_to_sign' => writeSomething,
    'nothing_to_repeat' => nothingToRepeat,
    'visit_not_open' => 'This visit isn’t open for a prescription now.',
    'too_many' => 'That’s as many as one prescription can hold.',
    _ => notSaved,
  };

  // P12, P24, P25
  static const homeTitle = 'the pad.';
  static const inRoom = 'IN YOUR ROOM NOW';
  static const nobodyInRoom = 'Nobody’s in your room. Start a consult from Today.';
  static const templates = 'YOUR TEMPLATES';
  static String used(int n) => n == 1 ? 'used once' : 'used $n times';
  static const signedToday = 'SIGNED TODAY';
  static const noneToday = 'Nothing signed yet today.';
  static const allPrescriptions = 'All prescriptions';
  static const templatesLede =
      'Yours only. Save one from a prescription’s check; using one copies its lines, and you check each again.';
  static const noHistory = 'Nothing signed yet. What you sign shows here, newest first.';
  static const padTileTitle = 'THE PAD';
  static const padTileLine = 'Who’s in your room, your templates and what you’ve signed.';
  static const historyTitle = 'prescriptions.';
  static const opened = 'Opened';
  static const notOpened = 'Not opened yet';
  static String counts(int m, int t, int a) => [
    if (m > 0) m == 1 ? '1 medicine' : '$m medicines',
    if (t > 0) t == 1 ? '1 test' : '$t tests',
    if (m == 0 && t == 0 && a > 0) 'advice only',
  ].join(', ');

  // the patient's plan
  static const planLabel = 'YOUR PLAN';
  static String planTitle(String first) => first.isEmpty ? 'here’s your\nplan.' : 'here’s your\nplan, $first.';
  static String medicinesTile(int n) => n == 1 ? '1 medicine' : '$n medicines';
  static String testsTile(int n) => n == 1 ? '1 test' : '$n tests';
  static String backOn(DateTime day) => 'Back ${BookCopy.date(day)}';
  static const noReview = 'No follow-up needed';
  static String watchFor(int n) => n == 1 ? 'Watch for 1 sign' : 'Watch for $n signs';
  static const doctorsNote = 'THE DOCTOR’S NOTE';
  static String signedBy(RxDoctor d, DateTime at) =>
      'Signed ${BookCopy.date(at)} · ${[d.council, d.registrationNumber].whereType<String>().join(' · ')}';
  static const comeBackNow = 'COME BACK STRAIGHT AWAY IF';
  static const yourMedicines = 'YOUR MEDICINES';
  static const inYourDay = 'See them in your day';
  static String dosesOnly(String doctor) => 'Doses only change if $doctor changes them.';
  static const yourTests = 'YOUR TESTS';
  static const testsLater = 'Booking a lab from here comes soon. Show this plan at any lab.';
  static const theirAdvice = 'ADVICE';
  static const showChemist = 'Show at the chemist';
  static const share = 'Share it';
  static String bookFollowUp(DateTime day) => 'Book the follow-up, ${BookCopy.date(day)}';
  static const nextDays = 'THE NEXT FEW DAYS';
  static const firstDoses = 'Your first doses, as the doctor wrote them';
  static const checkTomorrow = 'We ask how you are tomorrow';
  static const testsToDo = 'The tests on your plan';
  static String followUp(DateTime day) => 'Your follow-up, around ${BookCopy.date(day)}';
  static const heardQuestion = 'Did you feel heard?';
  static const heardYes = 'Yes';
  static const heardSomewhat = 'Somewhat';
  static const heardNo = 'Not really';
  static const heardPrivate = 'Only the clinic sees this. It never ranks anyone.';
  static const heardThanks = 'Thank you. The clinic will see it.';
  static const writing = 'your plan is\ncoming together.';
  static String writingLine(String doctor) => 'Each part appears the moment $doctor adds it.';
  static String onlyDoctor(String doctor) => 'Only $doctor can add to your plan.';
  static String inRoomTitle(String doctor) => 'you’re with\n$doctor.';
  static const quiet = 'We’ll stay quiet. What the doctor writes arrives here.';
  static const showWords = 'Show the doctor my words';
  static const yourWords = 'your words.';
  static String minutes(int m) => m < 1 ? 'just now' : (m == 1 ? '1 minute' : '$m minutes');
  static const seePlan = 'See your plan';

  // sharing for today (V5)
  static String shareTitle(String doctor) => '$doctor would\nlike to prepare.';
  static const shareWhat = 'What';
  static const shareWhatLine = 'Your allergies and what a doctor told you, from your emergency card';
  static const shareWhy = 'Why';
  static const shareWhyLine = 'So the doctor knows before you sit down';
  static const shareHow = 'How long';
  static const shareHowLine = 'Today’s visit only, then it ends';
  static const shareNo = 'Saying no never changes your place or your care.';
  static const shareYes = 'Share for today';
  static const shareNotNow = 'Not this time';
  static const shared = 'Shared with the doctor for today.';
  static const nothingShared = 'Your card has no allergies or conditions yet, so nothing was shared.';

  // the check-in (V21)
  static const checkinLabel = 'A QUICK QUESTION';
  static String checkinTitle(String first, String doctor) => 'how are you\nfeeling${first.isEmpty ? '' : ', $first'}?';
  static String checkinLede(String doctor) => 'Since seeing $doctor. They’ll see your answer.';
  static const better = 'Better';
  static const same = 'Same';
  static const worse = 'Worse';
  static const thanksBetter = 'Good to hear. Keep going with your plan.';
  static const thanksSame = 'Thanks. The doctor will see it. Keep going with your plan.';
  static String thanksWorse(String doctor) =>
      'We’ve told $doctor. If you’re very unwell, call 108 now. You can book an earlier visit too.';
  static const bookEarlier = 'Book an earlier visit';
  static const call108 = 'Call 108';
  static String checkinCard(String doctor) => 'How are you since seeing $doctor?';

  // the chemist, and the plan's states
  static const chemistLabel = 'AT THE CHEMIST';
  static const chemistLine = 'Hand this over or turn the phone round. It’s the prescription as the doctor signed it.';
  static const notSignedYet = 'The doctor hasn’t signed your plan yet. It shows here the moment they do.';
  static const planCouldNotLoad = 'Your plan couldn’t load. Check your connection, then try again.';
  static const whenNeededLabel = 'When needed';
  static const nothingYet = 'Nothing written yet.';
  static String arriving(String doctor) => 'YOUR PLAN, AS $doctor WRITES IT'.toUpperCase();
  static String seeAgainIn(int d) => d == 1 ? 'See the doctor again in 1 day' : 'See the doctor again in $d days';
  static const emergency = 'If it’s an emergency, call 108.';
  static const shareFailed = 'Sharing didn’t open. Try again, or show the chemist this screen.';

  // Today's card
  static const todayToken = 'YOUR TOKEN TODAY';
  static const todayCheckin = 'A QUICK QUESTION';
  static const todayPlan = 'YOUR PLAN';
  static const todayDose = 'YOUR MEDICINES';
  static String planCard(RunningPlan p) =>
      '${p.items.length == 1 ? '1 medicine' : '${p.items.length} medicines'} from ${p.doctor}';
}

/// The prescription as paper (P21, the chemist's view): the clinic and the doctor with their registration, the
/// patient, the date and token, the allergy line in vermilion, ℞ and each line in plain words, tests, advice, review,
/// come back sooner if, and the signature once signed.
class RxPaper extends StatelessWidget {
  const RxPaper({super.key, required this.rx, this.big = false});
  final Prescription rx;

  /// Bigger words, to read across a chemist's counter.
  final bool big;

  @override
  Widget build(BuildContext context) {
    final p = rx.patient, d = rx.doctor;
    final body = big ? KpType.why.copyWith(fontSize: KpType.ticketDay.fontSize) : KpType.why;
    return Semantics(
      container: true,
      label: 'Prescription from ${d.fullName} for ${p.name}',
      child: Container(
        decoration: const BoxDecoration(
          color: AdColors.white,
          borderRadius: BorderRadius.all(Radius.circular(18)),
          boxShadow: AdShadow.deep,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // the vermilion dot row along the top
            SizedBox(height: 14, child: CustomPaint(painter: _DotRow())),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(rx.place.name, style: KpType.rowTitle),
                  if (rx.place.where.isNotEmpty) Text(rx.place.where, style: KpType.help),
                  const SizedBox(height: 8),
                  Text(d.fullName, style: KpType.tileTitle),
                  Text(
                    [d.speciality, d.council, d.registrationNumber].whereType<String>().join(' · '),
                    style: KpType.help,
                  ),
                  const SizedBox(height: 12),
                  Container(height: 1, color: AdColors.softLine),
                  const SizedBox(height: 10),
                  Text(
                    [
                      p.name,
                      if (p.age != null) '${p.age}',
                      if (p.day != null) BookCopy.date(p.day!),
                      if (p.token != null) 'Token ${p.token}',
                    ].join(' · '),
                    style: KpType.rowTitle,
                  ),
                  if (p.allergies.isNotEmpty)
                    Text(
                      'Allergy: ${p.allergies.join(', ')}',
                      style: KpType.helpBad.copyWith(color: AdColors.vermilion),
                    ),
                  const SizedBox(height: 14),
                  const RxMark(),
                  const SizedBox(height: 4),
                  for (final i in rx.items) ...[
                    Text(i.name, style: big ? KpType.tileTitle : KpType.rowTitle),
                    Text(i.howToRead, style: body),
                    if (i.purpose != null) Text(_cap(i.purpose!), style: KpType.help),
                    if (rx.allergyKept.contains(i.name))
                      Text(RxCopy.allergyNoted, style: KpType.help.copyWith(color: AdColors.vermilion)),
                    const SizedBox(height: 10),
                  ],
                  if (rx.tests.isNotEmpty) _Line(label: 'Tests', value: rx.tests.join(', '), style: body),
                  if (rx.advice.isNotEmpty) _Line(label: 'Advice', value: rx.advice.join(', '), style: body),
                  if (rx.reviewDays != null)
                    _Line(label: 'See again', value: RxCopy.review(rx.reviewDays).toLowerCase(), style: body),
                  if (rx.comeBackIf.isNotEmpty)
                    _Line(label: 'Come back sooner if', value: rx.comeBackIf.join(', '), style: body),
                  if (rx.note != null) ...[const SizedBox(height: 4), Text('“${rx.note}”', style: body)],
                  if (rx.signedAt != null) ...[
                    const SizedBox(height: 14),
                    Container(height: 1, color: AdColors.softLine),
                    const SizedBox(height: 8),
                    Text('Signed by ${d.fullName}', style: KpType.rowTitle),
                    Text(RxCopy.signedBy(d, rx.signedAt!), style: KpType.help),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, required this.style});
  final String label;
  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: style.copyWith(fontWeight: FontWeight.w800),
          ),
          TextSpan(text: value),
        ],
      ),
      style: style,
    ),
  );
}

class _DotRow extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = AdColors.vermilion;
    for (var x = 14.0; x < size.width - 10; x += 12) {
      canvas.drawCircle(Offset(x, size.height / 2 + 2), 2.4, p);
    }
  }

  @override
  bool shouldRepaint(_DotRow old) => false;
}

/// The prescription mark, drawn: an R whose leg is crossed (neither font has ℞). Vermilion on the older pad; Pro's
/// Porcelain paper draws it in its own indigo.
class RxMark extends StatelessWidget {
  const RxMark({super.key, this.color = AdColors.vermilion, this.size = 30});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Prescription',
    child: SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _RxPainter(color)),
    ),
  );
}

class _RxPainter extends CustomPainter {
  _RxPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 24;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * u
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // the R: its stem, its bowl, its leg
    final r = Path()
      ..moveTo(5 * u, 21 * u)
      ..lineTo(5 * u, 3 * u)
      ..lineTo(11 * u, 3 * u)
      ..cubicTo(15.5 * u, 3 * u, 15.5 * u, 11 * u, 11 * u, 11 * u)
      ..lineTo(5 * u, 11 * u)
      ..moveTo(9 * u, 11 * u)
      ..lineTo(20 * u, 22 * u);
    canvas.drawPath(r, p);
    // the cross through its leg
    canvas.drawLine(Offset(13 * u, 21 * u), Offset(20 * u, 14 * u), p);
  }

  @override
  bool shouldRepaint(_RxPainter old) => old.color != color;
}
