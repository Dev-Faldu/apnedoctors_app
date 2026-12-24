// Pro: the prescription pad (deep 13, P12–P25; spec docs/product/specs/consult.md). The doctor writes; the app phrases
// the doctor's own fields for the patient, checks the stated allergy's word, and sends what was signed. It never
// suggests a medicine, fills a dose or adds advice. The same screens run in the real app (LiveWorld.pro.pad, the live
// pad service) and in the atlas (a sample pad in memory with the server's own rules and refusal words).

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, DayVisit, MyDay, VisitStatus, istDay;
import '../../features/pad/pad_memory.dart';
import '../../features/pad/rx.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'The pad';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

/// "Dr Anjali Mehta" from the register's name, never "Dr Dr".
String drName(String name) =>
    RegExp(r'^dr\.?\s', caseSensitive: false).hasMatch(name.trim()) ? name.trim() : 'Dr ${name.trim()}';

String _first(String name) => name.trim().split(RegExp(r'\s+')).first;

String _who(String name, int? age) => age == null ? name : '$name, $age';

abstract final class PadWords {
  static const title = 'The pad';
  static const inRoom = 'In your room';
  static const called = 'Called in';
  static const seen = 'Seen today';
  static String token(int t) => 'Token $t';
  static const noWords = 'They didn’t write anything when booking.';
  static String allergy(List<String> a) => 'Allergy: ${a.join(', ')} (their card, shared today)';
  static const noAllergy = 'No allergies on a card shared today. Ask them.';
  static const brief = 'Brief';
  static const medicines = 'Medicines';
  static const noMedicines = 'No medicines yet. Add one, or sign with tests or advice only.';
  static const add = 'Add a medicine';
  static const repeat = 'Repeat last';
  static const template = 'Use a template';
  static const dictate = 'Dictate';
  static const copied = 'Copied: check it';
  static const checkIt = 'I’ve checked it';
  static const keptAllergy = 'Kept despite a stated allergy';
  static const rest = 'Tests, advice and when to come back';
  static const restNone = 'Nothing yet. Add tests, advice, when to see them again and a note.';
  static const tests = 'Tests';
  static const advice = 'Advice';
  static const seeAgain = 'See them again';
  static const comeBack = 'Come back sooner if';
  static const note = 'Your note';
  static String review(int? d) => switch (d) {
    null => 'Not needed',
    1 => 'Tomorrow',
    7 => 'In 1 week',
    14 => 'In 2 weeks',
    28 => 'In 4 weeks',
    _ => 'In $d days',
  };
  static const checkOnce = 'Check it once';
  static const firstSomething = 'Add a medicine, a test or advice first.';
  static String checkCopied(int n) => n == 1 ? 'Check the copied line first.' : 'Check the $n copied lines first.';
  static String signedAt(DateTime t) => 'Signed at ${BookCopy.time(t)}';
  static const neverChanges = 'A signed prescription never changes.';
  static const seeSigned = 'See what you signed';
  static String copiedNow(int n) =>
      n == 1 ? '1 line copied. Check it before you sign.' : '$n lines copied. Check each before you sign.';
  static const nothingToRepeat = 'Nothing to repeat: you haven’t signed one for them before.';
  static const notOpen = 'This visit isn’t open for a prescription now. Call them in from Today first.';
  static const backToday = 'Back to Today';
  static const cantReach = 'Can’t reach ApneDoctors';
  static const cantReachLine = 'Your pad is saved as far as it got. Check your connection and try again.';
  static const lastRead = 'Showing what was read last';
  static const tryAgain = 'Try again';
  static const notSaved = 'That didn’t save. Check your connection, then try again.';
  static String refused(String? word) => switch (word) {
    'already_signed' => 'It’s signed already, so it can’t change.',
    'lines_unchecked' => 'Check the copied lines first.',
    'nothing_to_sign' => firstSomething,
    'nothing_to_repeat' => nothingToRepeat,
    'visit_not_open' => notOpen,
    'too_many' => 'That’s as many as one prescription can hold.',
    'not_found' => 'That’s not on this prescription any more. Look again.',
    _ => notSaved,
  };
  static String field(String? what) => switch (what) {
    'name' => 'Write the medicine’s name and strength, 2 to 80 letters.',
    'amount' => 'An amount from ¼ to 50.',
    'times' => 'Pick at least one time of day.',
    'when_needed' => 'Say when it’s needed, 2 to 80 letters.',
    'purpose' => 'Keep “for …” to 60 letters.',
    'missed_note' => 'Keep the missed-dose note to 200 letters.',
    'max_per_day' => 'At most 1 to 12 a day.',
    'gap_hours' => 'From 1 to 24 hours apart.',
    'days' => 'From 1 to 90 days, or until you say stop.',
    'review_days' => 'See them again within 90 days, or not needed.',
    'note' => 'Keep your note to 600 letters.',
    'advice' => 'Up to 12 lines of advice.',
    'tests' => 'Up to 12 tests.',
    'come_back_if' => 'Up to 8 signs to come back for.',
    _ => 'Check this and try again.',
  };

  // the pad's home
  static const nobody = 'Nobody’s in your room';
  static const nobodyLine = 'Call someone in from Today, then write here.';
  static const openToday = 'Open Today';
  static const find = 'Find a patient';
  static const onList = 'Called or in your room';
  static const yourTemplates = 'Your templates';
  static String templatesCount(int n) => n == 0 ? 'None yet' : (n == 1 ? '1 template' : '$n templates');
  static const signedToday = 'Signed today';
  static String signedCount(int n) =>
      n == 0 ? 'Nothing signed yet today' : (n == 1 ? '1 prescription' : '$n prescriptions');

  // P13
  static const findHint = 'Name or today’s token';
  static const onlyYours = 'Only people who’ve seen you, or are on your list today. Nobody else can be found.';
  static const today = 'Today';
  static const before = 'Seen before';
  static String lastSigned(DateTime t) => 'Last signed ${BookCopy.date(t)}';
  static const nobodyFound = 'Nobody by that name or token has seen you.';
  static String status(VisitStatus s) => switch (s) {
    VisitStatus.inRoom => inRoom,
    VisitStatus.called => called,
    VisitStatus.done => seen,
    VisitStatus.checkedIn => 'Here, waiting',
    VisitStatus.missed => 'Didn’t come',
    VisitStatus.cancelled => 'Cancelled',
    VisitStatus.booked => 'Booked',
  };

  // P14
  static const scanHint = 'Hold their ApneDoctors QR, or their ABHA QR, inside the frame.';
  static const scanFound = 'Priya Sharma, 22. Asking for her yes.';
  static String waiting(String first) => 'Waiting for $first’s yes';
  static const waitingLine =
      'Her phone asks what you’ll see, for this visit only. Nothing opens until she says yes. The code lasts 10 minutes.';
  static const typeInstead = 'Find them by name instead';

  // P15
  static const theirWords = 'In their words';
  static const lastVisit = 'Last visit with you';
  static const firstVisit = 'Their first visit with you.';
  static String dayAfter(String a) =>
      'The morning after, they said: ${switch (a) {
        'better' => 'Better',
        'same' => 'The same',
        'worse' => 'Worse',
        _ => a,
      }}';
  static const taking = 'Your medicines, last 2 weeks';
  static String takingLine(Taking t) => '${t.taken} of ${t.due} taken, as they marked them.';
  static String skipped(Map<String, int> s) => s.isEmpty
      ? 'None skipped.'
      : 'Skipped: ${[for (final e in s.entries) '${e.value} at ${switch (e.key) {
            'morning' => 'breakfast',
            'afternoon' => 'lunch',
            _ => 'dinner',
          }}'].join(', ')}.';
  static const notShared = 'Card not shared today. Ask about allergies.';
  static String doctorTold(List<String> c) => 'A doctor told them: ${c.join(', ')}';
  static const briefRule = 'Only what they shared and what you wrote. Nothing is added or explained.';
  static const write = 'Write prescription';
  static const keepWriting = 'Keep writing';
  static const writeLater = 'You can write once you’ve called them in.';
  static const visitWords = 'Then';

  // P16a
  static const dictateTitle = 'Dictate a line';
  static const hold = 'Hold to speak';
  static const holdLine = 'Say one medicine the way you’d write it: name, strength, how much, when, food, how long.';
  static const heard = 'What you said';
  static const heardWords = '“Paracetamol 500, one tablet three times a day after food.”';
  static const notSaid = 'Not said';
  static const notChecked = 'Not checked';
  static const dictateRule = 'It writes only what you said. Anything you didn’t say stays empty, never guessed.';
  static const checkAndAdd = 'Check it and add';

  // P17
  static const addTitle = 'Add a medicine';
  static String forWhom(String name, int? age) => age == null ? 'For $name' : 'For $name, $age';
  static const nameHint = 'Name and strength, like Paracetamol 500 mg';
  static const generic = 'Generic name first, as the NMC asks. The brand stays your choice.';
  static const youOften = 'You often write';
  static const drugsSoon = 'Drug lists switch on soon';
  static const drugsSoonLine =
      'Generic first, then brands, with the essential list and Jan Aushadhi, from a drug database. Until then, write it '
      'as you would on paper.';
  static const next = 'Next';

  // P18
  static const doseTitle = 'How to take it';
  static const change = 'Change';
  static const howMuch = 'How much';
  static const when = 'When';
  static const onSchedule = 'On a schedule';
  static const whenNeeded = 'When needed';
  static const morning = 'Morning';
  static const afternoon = 'Afternoon';
  static const night = 'Night';
  static const onlyIf = 'Only if';
  static const onlyIfHint = 'Like “temperature above 100°F”';
  static const atMost = 'At most a day';
  static const gap = 'Hours apart, at least';
  static const notSet = 'Not set';
  static const food = 'Food';
  static const after = 'After food';
  static const beforeFood = 'Before food';
  static const any = 'Any time';
  static const howLong = 'For how long';
  static const untilStop = 'Until I say stop';
  static String days(int d) => d == 1 ? '1 day' : '$d days';
  static const purpose = '“For …” (optional)';
  static const purposeHint = 'In your words, like “for fever”';
  static const missed = 'If a dose is missed (optional)';
  static const missedHint = 'Your words. They see this when they miss one, and nothing else.';
  static String howRead(String name) => 'How ${name.split(' ').first} will read it';
  static const addIt = 'Add to the prescription';
  static const saveIt = 'Save the change';
  static const removeIt = 'Take it off';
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

  // P19
  static const allergyTitle = 'Check their allergy';
  static String allergyWhy(String name, String allergy, String medicine) =>
      '${name.split(' ').first} said they’re allergic to $allergy (their card, shared today). You added $medicine.';
  static const allergyHow =
      'This catches the allergy’s own word in the name. Drug classes and cross-sensitivities come with a drug database.';
  static const youDecide = 'You decide.';
  static const chooseAnother = 'Choose another';
  static const keepIt = 'Keep it, I’ve checked';

  // P20
  static const restTitle = 'Tests and advice';
  static const yours = 'Tap yours, or write one.';
  static const addTest = 'Add a test';
  static const addAdvice = 'Add advice';
  static const addSign = 'Add a sign';
  static const addWord = 'Add';
  static const noteHint = 'In your words, for them. Up to 600 letters.';
  static const restSoon =
      'Tests from a lab catalogue and doses in steps come later. We ask how they are the morning after you sign.';
  static const saveRest = 'Save';

  // P21
  static const checkTitle = 'Check it once';
  static const sign = 'Sign and send';
  static const edit = 'Edit';
  static const saveTemplate = 'Save as a template';
  static const templateName = 'Name it';
  static const templateHint = 'Like “Loose motions, adult”';
  static const templateSaved = 'Saved as a template.';
  static String templateRefused(String word) => switch (word) {
    'field_invalid' => 'A name of 2 to 40 letters.',
    'too_many' => 'You have 30 templates. Remove one to save another.',
    _ => notSaved,
  };
  static const save = 'Save';
  static const allergyKeptLine = 'Kept by the doctor despite a stated allergy';
  static const signedLine = 'Signed. It can’t change now.';
  static const close = 'Close';

  // P22
  static const sealed = 'Signed and sealed';
  static String sealLine(RxDoctor d, DateTime at) =>
      'Signed at ${BookCopy.time(at)} by ${drName(d.fullName)}${[d.council, d.registrationNumber].whereType<String>().map((s) => ' · $s').join()}.';
  static const signSoon =
      'Signed with your ApneDoctors account. Aadhaar eSign and a QR anyone can check switch on soon.';
  static const whereWent = 'Where it went';

  // P23
  static const sentTitle = 'Sent';
  static String toPatient(String first) => '$first’s phone';
  static const toPatientLine = 'In their day now, exactly as you wrote it.';
  static const toPharmacy = 'A pharmacy';
  static const toPharmacyLine = 'Switches on soon. They can show it at any chemist.';
  static const toRecord = 'Their health record';
  static const toRecordLine = 'Switches on soon, once ApneDoctors is registered with ABDM.';
  static const sameDocument = 'The same signed document goes everywhere it goes.';
  static const seenBack = 'Seen, back to Today';
  static const stillWithThem = 'Back to Today, still with them';

  // P24
  static const templatesTitle = 'Templates';
  static const templatesLede = 'Yours only. Using one copies its lines, and you check each again before you sign.';
  static String used(int n) => n == 0 ? 'Not used yet' : (n == 1 ? 'Used once' : 'Used $n times');
  static String counts(int m, int t) =>
      [if (m > 0) m == 1 ? '1 medicine' : '$m medicines', if (t > 0) t == 1 ? '1 test' : '$t tests'].join(', ');
  static const noTemplates = 'No templates yet. Save one when you check a prescription.';
  static const suggestSoon = 'Suggested templates switch on soon';
  static const suggestSoonLine = 'Lines you write together often, offered for you to name.';
  static const openFirst = 'Open someone’s pad first, then use a template.';

  // P25
  static const historyTitle = 'Prescriptions';
  static const opened = 'Opened';
  static const notOpened = 'Not opened yet';
  static const noHistory = 'Nothing signed yet. What you sign shows here, newest first.';
  static String rxCounts(RxHistoryRow r) {
    final parts = [
      if (r.medicines > 0) r.medicines == 1 ? '1 medicine' : '${r.medicines} medicines',
      if (r.tests > 0) r.tests == 1 ? '1 test' : '${r.tests} tests',
      if (r.advice > 0) 'advice',
    ];
    return parts.isEmpty ? 'Nothing written' : parts.join(', ');
  }

  static String day(DateTime d) => BookCopy.date(d);
}

// ---------------------------------------------------------------------------------------------------------- samples

/// Dr Mehta's day for the atlas: Meera seen, Priya in the room, Ananya called in, Rakesh booked.
MyDay _sampleDay() {
  final now = clock.now();
  final day = istDay(now);
  DateTime at(int h, int m) =>
      DateTime.utc(day.year, day.month, day.day, h, m).subtract(const Duration(hours: 5, minutes: 30));
  DayVisit v(String id, int t, int h, int m, String name, int age, VisitStatus s, {String? reason}) => DayVisit(
    id: id,
    token: t,
    startsAt: at(h, m),
    endsAt: at(h, m + 15),
    visitorName: name,
    visitorAge: age,
    reason: reason,
    status: s,
  );
  return MyDay(
    placeName: PadSample.place.name,
    city: PadSample.place.city,
    visits: [
      v('v-meera', 13, 10, 0, 'Meera Joshi', 29, VisitStatus.done),
      v(PadSample.priya, 14, 10, 15, 'Priya Sharma', 22, VisitStatus.inRoom),
      v(PadSample.ananya, 15, 10, 30, 'Ananya Iyer', 34, VisitStatus.called),
      v(PadSample.rakesh, 17, 11, 0, 'Rakesh Gupta', 45, VisitStatus.booked),
    ],
  );
}

/// A sample pad for one atlas screen (each opens with its own, so nothing carries between tests).
LivePad _sample({
  String? visit = PadSample.priya,
  bool offline = false,
  bool empty = false,
  bool written = false,
  bool copied = false,
  bool signed = false,
  String? name,
  RxItem? editing,
}) {
  final s = PadSample.pad(offline: offline, empty: empty);
  final pad = LivePad(service: () => s, today: () async => _sampleDay())..visitId = visit;
  if (visit != null && !offline && (written || copied || signed)) {
    pad.rx = s.seed(
      visit,
      items: const [PadSample.ors],
      copied: copied,
      tests: written || signed ? const ['Complete blood count', 'Serum ferritin'] : const [],
      advice: written || signed ? const ['Drink plenty of water', 'Eat breakfast every day'] : const [],
      reviewDays: written || signed ? 14 : null,
      signed: signed,
    );
  }
  pad
    ..name = name
    ..editing = editing;
  return pad;
}

final List<ScreenEntry> proPadScreens = [
  _e('P12', 'The pad', (c) => PadScreen(sample: _sample(written: true))),
  _e('P12-new', 'The pad: a new prescription', (c) => PadScreen(sample: _sample())),
  _e('P12-signed', 'The pad: signed', (c) => PadScreen(sample: _sample(signed: true))),
  _e('P12-none', 'The pad: nobody in your room', (c) => PadScreen(sample: _sample(visit: null))),
  _e('P12-offline', 'The pad: can’t reach it', (c) => PadScreen(sample: _sample(offline: true))),
  _e('P16b', 'Repeat last: check each line', (c) => PadScreen(sample: _sample(copied: true))),
  _e('P17', 'Add a medicine', (c) => MedicineScreen(sample: _sample())),
  _e('P18', 'How to take it', (c) => MedicineScreen(sample: _sample(name: 'Cetirizine 10 mg'))),
  _e(
    'P18-needed',
    'How to take it: when needed',
    (c) => MedicineScreen(
      sample: _sample(
        editing: const RxItem(
          name: 'Paracetamol 500 mg',
          schedule: 'needed',
          whenNeeded: 'temperature above 100°F',
          maxPerDay: 3,
          gapHours: 6,
          food: 'after',
          days: 3,
          purpose: 'for fever',
        ),
      ),
    ),
  ),
  _e(
    'P19',
    'Check their allergy',
    (c) => MedicineScreen(
      sample: _sample(name: 'Penicillin V 250 mg'),
      step: MedStep.allergy,
    ),
  ),
];

/// The real app's pad, or the atlas's sample. Read without a dependency: the pad never rebuilds on the LiveWorld.
LivePad _padOf(BuildContext context, LivePad? sample) => LiveWorld.read(context)?.pro?.pad ?? sample ?? _sample();

// ---------------------------------------------------------------------------------------------------------- pieces

Widget _skeleton(String label) => Stacked([
  for (var i = 0; i < 2; i++)
    PorcelainCard(
      child: Skeleton(
        label: i == 0 ? label : 'Loading',
        child: Stacked([
          SkeletonLine(style: PorcelainText.row, widthFactor: const [.55, .7][i]),
          SkeletonLine(style: PorcelainText.sub, widthFactor: const [.8, .6][i]),
        ], gap: 6),
      ),
    ),
]);

/// What went wrong, in words, where it happened.
Widget _saidNote(String words) => Semantics(
  liveRegion: true,
  child: ProNote(title: words, glyph: RisoGlyph.chat, warning: true),
);

/// A choice kept in step with the screen's own state.
Widget _chip(String label, {required bool on, required VoidCallback onTap}) =>
    PzChip(label, key: ValueKey((label, on)), on: on, kind: PorcelainKind.visit, onTap: onTap);

/// The stated allergy as their card says it, shared for today; never "none" when nothing was shared.
class _AllergyLine extends StatelessWidget {
  const _AllergyLine(this.patient, {this.shared = true});

  final RxPatient patient;
  final bool shared;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final a = patient.allergies;
    final words = !shared ? PadWords.notShared : (a.isEmpty ? PadWords.noAllergy : PadWords.allergy(a));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: a.isEmpty ? c.stack1 : c.warning,
        borderRadius: BorderRadius.circular(PorcelainRadius.chip),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RisoIcon(RisoGlyph.allergy, size: 22, color: a.isEmpty ? c.muted : c.warningDeep),
          const SizedBox(width: 10),
          Expanded(child: Txt.sub(words, color: a.isEmpty ? c.muted : c.warningDeep)),
        ],
      ),
    );
  }
}

/// Who the pad is for: name and age, token and where they are, their words.
class _Patient extends StatelessWidget {
  const _Patient(this.rx, {this.status});

  final Prescription rx;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final p = rx.patient;
    final reason = p.reason;
    return PorcelainCard(
      child: Stacked([
        Row(
          children: [
            Initial(p.name, kind: PorcelainKind.later, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.row(_who(p.name, p.age)),
                  Txt.sub([if (p.token != null) PadWords.token(p.token!), ?status].join(' · '), muted: true),
                ],
              ),
            ),
          ],
        ),
        Txt(reason == null ? PadWords.noWords : '“$reason”', muted: reason == null),
        _AllergyLine(p),
      ], gap: 14),
    );
  }
}

/// One medicine as the patient will read it, from the doctor's own fields. A copied line waits for "I've checked it".
class _LineCard extends StatelessWidget {
  const _LineCard(this.item, {this.onTap, this.onCheck, this.kept = false});

  final RxItem item;
  final VoidCallback? onTap;
  final VoidCallback? onCheck;
  final bool kept;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final purpose = item.purpose;
    final check = onCheck;
    return PorcelainCard(
      onTap: onTap,
      child: Stacked([
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ProIconCircle(RisoGlyph.capsule),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.row(item.name),
                  const SizedBox(height: 4),
                  Txt.sub(item.howToRead, muted: true),
                  if (purpose != null) Txt.sub(purpose, muted: true),
                ],
              ),
            ),
          ],
        ),
        if (kept) Txt.label(PadWords.keptAllergy, color: c.warningDeep),
        if (!item.checked) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: KindPill(label: PadWords.copied, palette: p.palette),
          ),
          if (check != null)
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: PadWords.checkIt,
                icon: RisoGlyph.check,
                tone: CapsuleTone.white,
                onPressed: check,
              ),
            ),
        ],
      ], gap: 12),
    );
  }
}

/// Tests, advice, when to see them again, come back sooner if, the note: what's written, or what to add.
class _RestCard extends StatelessWidget {
  const _RestCard(this.rx, {this.onTap});

  final Prescription rx;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      if (rx.tests.isNotEmpty) (PadWords.tests, rx.tests.join(', ')),
      if (rx.advice.isNotEmpty) (PadWords.advice, rx.advice.join('. ')),
      if (rx.reviewDays != null) (PadWords.seeAgain, PadWords.review(rx.reviewDays)),
      if (rx.comeBackIf.isNotEmpty) (PadWords.comeBack, rx.comeBackIf.join(', ')),
      if (rx.note case final n?) (PadWords.note, n),
    ];
    return PorcelainCard(
      onTap: onTap,
      child: rows.isEmpty
          ? Txt.sub(PadWords.restNone, muted: true)
          : Stacked([
              for (final (k, v) in rows)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Txt.label(k, muted: true), const SizedBox(height: 2), Txt(v)],
                ),
            ], gap: 12),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- reading

/// The prescription for the open token: what was read last at once (cache-first), then `pad_open` once. A skeleton
/// while the first read comes; "call them in first" when the visit isn't open; Try again when nothing could be read.
mixin _ReadsRx<T extends StatefulWidget> on State<T> {
  LivePad get pad;

  bool _readDone = false;
  bool _stale = false;
  String? _refusal;

  Prescription? get rx => pad.rx;

  /// Reads the open token's prescription. Call once from initState; [ifMissing] reads only when nothing is held yet.
  void startRead({bool ifMissing = false}) {
    if (ifMissing && pad.rx != null) {
      _readDone = true;
      return;
    }
    unawaited(readRx());
  }

  Future<void> readRx() async {
    final id = pad.visitId;
    if (id == null) {
      if (mounted) setState(() => _readDone = true);
      return;
    }
    final r = await pad.service.open(id);
    if (!mounted || pad.visitId != id) return;
    setState(() {
      _readDone = true;
      if (r.rx case final got?) {
        pad.rx = got;
        _stale = false;
        _refusal = null;
      } else {
        _stale = r.word == 'failed' && pad.rx != null;
        _refusal = r.word;
      }
    });
  }

  /// The screen's body once there's a prescription; otherwise the skeleton, the refusal, or Try again.
  Widget readOr(Widget Function(Prescription rx) body) {
    final r = rx;
    if (r != null) {
      return Stacked([if (_stale) const OfflinePill(label: PadWords.lastRead), body(r)], gap: 12);
    }
    if (!_readDone) return _skeleton(PadWords.title);
    if (_refusal == 'visit_not_open') {
      return ProNote(
        title: PadWords.notOpen,
        glyph: RisoGlyph.ticket,
        footer: CapsuleButton(
          label: PadWords.openToday,
          tone: CapsuleTone.white,
          onPressed: () => backTo(context, 'P5'),
        ),
      );
    }
    if (_refusal == 'failed') {
      return Stacked([
        const OfflinePill(label: PadWords.cantReach),
        const Txt.sub(PadWords.cantReachLine),
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: PadWords.tryAgain,
            tone: CapsuleTone.white,
            onPressed: () {
              setState(() => _readDone = false);
              unawaited(readRx());
            },
          ),
        ),
      ]);
    }
    return _saidNote(PadWords.refused(_refusal));
  }
}

// ---------------------------------------------------------------------------------------------------------- P12

/// P12: the pad for the token open (its medicines in the patient's words, tests and advice, check it once), or, with
/// nobody open, the pad's home. P16b is the same pad after Repeat last or a template: each copied line waits for a check.
class PadScreen extends StatefulWidget {
  const PadScreen({super.key, this.sample});

  final LivePad? sample;

  @override
  State<PadScreen> createState() => _PadScreenState();
}

class _PadScreenState extends State<PadScreen> with _ReadsRx {
  @override
  late final LivePad pad = _padOf(context, widget.sample);
  String? _said;
  String? _busy;

  @override
  void initState() {
    super.initState();
    pad.addListener(_changed);
    startRead();
  }

  @override
  void dispose() {
    pad.removeListener(_changed);
    super.dispose();
  }

  // a line saved, the rest saved or a template used on another screen: show it at once
  void _changed() {
    if (mounted) setState(() {});
  }

  /// Runs one pad step; the answer replaces the prescription, or is said in words.
  Future<void> _step(
    String what,
    Future<PadResult> Function(Prescription rx) run, {
    String Function(Prescription got)? done,
  }) async {
    final r = rx;
    if (r == null || _busy != null) return;
    setState(() {
      _busy = what;
      _said = null;
    });
    final res = await run(r);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (res.rx case final got?) {
        pad.rx = got;
        _said = done?.call(got);
      } else {
        _said = res.word == 'field_invalid' ? PadWords.field(res.what) : PadWords.refused(res.word);
      }
    });
  }

  void _add() {
    pad
      ..editing = null
      ..name = null
      ..keptAllergy = null;
    to(context, 'P17');
  }

  void _edit(RxItem i) {
    pad
      ..editing = i
      ..name = null
      ..keptAllergy = null;
    to(context, 'P18');
  }

  @override
  Widget build(BuildContext context) {
    if (pad.visitId == null) return _PadHome(pad: pad);
    final r = rx;
    final status = r == null ? null : (r.signed ? null : PadWords.inRoom);
    final copied = r?.items.where((i) => !i.checked).length ?? 0;
    final ready = r != null && !r.signed && r.hasSomething && copied == 0;
    final helper = r == null || r.signed
        ? null
        : (!r.hasSomething ? PadWords.firstSomething : (copied > 0 ? PadWords.checkCopied(copied) : null));
    return DetailScaffold(
      title: PadWords.title,
      topRight: Align(
        alignment: Alignment.centerRight,
        child: CapsuleButton(label: PadWords.brief, tone: CapsuleTone.white, onPressed: () => to(context, 'P15')),
      ),
      sections: [
        readOr(
          (r) => Stacked([
            _Patient(r, status: status),
            if (_said case final s?) _saidNote(s),
            if (r.signed) ...[
              ProNote(
                title: PadWords.signedAt(r.signedAt!),
                body: PadWords.neverChanges,
                glyph: RisoGlyph.check,
                footer: CapsuleButton(
                  label: PadWords.seeSigned,
                  tone: CapsuleTone.white,
                  onPressed: () => to(context, 'P21'),
                ),
              ),
            ],
            Section(
              PadWords.medicines,
              child: r.items.isEmpty
                  ? PorcelainCard(child: Txt.sub(PadWords.noMedicines, muted: true))
                  : Stacked([
                      for (final i in r.items)
                        _LineCard(
                          i,
                          kept: r.allergyKept.contains(i.name),
                          onTap: r.signed ? null : () => _edit(i),
                          onCheck: r.signed || i.checked || i.id == null
                              ? null
                              : () => unawaited(_step('check', (_) => pad.service.checkItem(i.id!))),
                        ),
                    ]),
            ),
            if (!r.signed)
              Wrapped([
                CapsuleButton(label: PadWords.add, icon: RisoGlyph.plus, onPressed: _add),
                CapsuleButton(
                  label: PadWords.repeat,
                  tone: CapsuleTone.white,
                  busy: _busy == 'repeat',
                  onPressed: () => unawaited(
                    _step(
                      'repeat',
                      (r) => pad.service.repeatLast(r.id),
                      done: (got) => PadWords.copiedNow(got.items.where((i) => !i.checked).length),
                    ),
                  ),
                ),
                CapsuleButton(label: PadWords.template, tone: CapsuleTone.white, onPressed: () => to(context, 'P24')),
                CapsuleButton(
                  label: PadWords.dictate,
                  icon: RisoGlyph.mic,
                  tone: CapsuleTone.white,
                  onPressed: () => to(context, 'P16a'),
                ),
              ], gap: 12),
            Pressable(
              onTap: r.signed ? null : () => to(context, 'P20'),
              semanticLabel: PadWords.rest,
              child: Section(PadWords.rest, child: _RestCard(r)),
            ),
          ]),
        ),
      ],
      action: r == null || r.signed
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (helper != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Txt.label(helper, muted: true, center: true),
                  ),
                CapsuleButton(
                  label: PadWords.checkOnce,
                  large: true,
                  expand: true,
                  onPressed: ready ? () => to(context, 'P21') : null,
                ),
              ],
            ),
    );
  }
}

/// The pad's home: who's called or in your room, find a patient, your templates, what you signed today.
class _PadHome extends StatefulWidget {
  const _PadHome({required this.pad});

  final LivePad pad;

  @override
  State<_PadHome> createState() => _PadHomeState();
}

class _PadHomeState extends State<_PadHome> {
  LivePad get pad => widget.pad;
  bool _read = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await Future.wait<void>([
      pad.today().then((d) => pad.day = d, onError: (_) {}),
      pad.service.templates().then((t) => pad.templates = t, onError: (_) {}),
      pad.service.history().then((h) => pad.history = h, onError: (_) {}),
    ]);
    if (mounted) setState(() => _read = true);
  }

  void _open(DayVisit v) {
    pad.open(v.id);
    to(context, 'P12');
  }

  @override
  Widget build(BuildContext context) {
    final day = pad.day;
    final waiting = [
      for (final v in day?.visits ?? const <DayVisit>[])
        if (v.status == VisitStatus.inRoom || v.status == VisitStatus.called) v,
    ]..sort((a, b) => a.status == VisitStatus.inRoom ? -1 : (b.status == VisitStatus.inRoom ? 1 : 0));
    final today = istDay(clock.now());
    final signedToday = (pad.history ?? const <RxHistoryRow>[]).where((h) => istDay(h.signedAt) == today).length;
    final templates = pad.templates?.length ?? 0;
    return DetailScaffold(
      title: PadWords.title,
      sections: [
        if (day == null && !_read)
          _skeleton(PadWords.title)
        else if (waiting.isEmpty)
          ProNote(
            title: PadWords.nobody,
            body: PadWords.nobodyLine,
            glyph: RisoGlyph.patients,
            footer: CapsuleButton(
              label: PadWords.openToday,
              tone: CapsuleTone.white,
              onPressed: () => backTo(context, 'P5'),
            ),
          )
        else
          Section(
            PadWords.onList,
            child: ListCard(
              children: [
                for (final v in waiting)
                  ListRow(
                    title: _who(v.visitorName, v.visitorAge),
                    subtitle: '${PadWords.token(v.token)} · ${PadWords.status(v.status)}',
                    live: v.status == VisitStatus.inRoom,
                    leading: Initial(v.visitorName, kind: PorcelainKind.later, size: 44),
                    onTap: () => _open(v),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Pressable(
          onTap: () => to(context, 'P13'),
          semanticLabel: PadWords.find,
          child: IgnorePointer(
            child: PzInput(hint: PadWords.find, icon: RisoGlyph.search),
          ),
        ),
        const SizedBox(height: 16),
        ListCard(
          children: [
            ListRow(
              title: PadWords.yourTemplates,
              subtitle: PadWords.templatesCount(templates),
              leading: const ProIconCircle(RisoGlyph.records),
              onTap: () => to(context, 'P24'),
            ),
            ListRow(
              title: PadWords.signedToday,
              subtitle: PadWords.signedCount(signedToday),
              leading: const ProIconCircle(RisoGlyph.check),
              onTap: () => to(context, 'P25'),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P17–P19

/// Where the medicine screen is: its name (P17), the stated allergy (P19), how to take it (P18).
enum MedStep { name, allergy, dose }

/// The next amount up or down: quarters below 1, halves to 5, 2.5 to 20, then 5s; ¼ to 50, the server's bounds.
num _amountStep(num a, {required bool up}) {
  num step(num x) => x < 1 ? .25 : (x < 5 ? .5 : (x < 20 ? 2.5 : 5));
  final n = up ? a + step(a) : a - step(a - .001);
  return n.clamp(.25, 50);
}

/// A number the doctor sets with Less and More, each its own button for a screen reader.
class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.value, this.onLess, this.onMore});

  final String label;
  final String value;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  Widget _round(BuildContext context, {required bool more, VoidCallback? onTap}) {
    final c = Porcelain.of(context).colors;
    final ink = onTap == null ? c.faint : c.ink;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '${more ? 'More' : 'Less'}, $label',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: c.card,
            shape: BoxShape.circle,
            border: Border.all(color: c.hairline),
          ),
          alignment: Alignment.center,
          child: more
              ? RisoIcon(RisoGlyph.plus, size: 20, color: ink, printed: false)
              : Container(width: 14, height: 2, color: ink),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _round(context, more: false, onTap: onLess),
      Expanded(
        child: Semantics(
          label: label,
          value: value,
          child: ExcludeSemantics(child: Txt.title(value, center: true, tabular: true)),
        ),
      ),
      _round(context, more: true, onTap: onMore),
    ],
  );
}

/// "How Priya will read it": the patient's own sentence, made only from the doctor's fields, live as they're set.
class _ReadsAs extends StatelessWidget {
  const _ReadsAs({required this.patient, required this.item});

  final String patient;
  final RxItem item;

  @override
  Widget build(BuildContext context) {
    final pal = Porcelain.of(context).palette;
    final purpose = item.purpose?.trim() ?? '';
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AMark(size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Stacked([
                Txt.label(PadWords.howRead(patient), color: pal.deep),
                Txt(
                  item.name.trim().isEmpty ? item.howToRead : '${item.name.trim()}. ${item.howToRead}',
                  color: pal.deep,
                ),
                if (purpose.isNotEmpty) Txt.sub(purpose, color: pal.deep),
              ], gap: 6),
            ),
          ],
        ),
      ),
    );
  }
}

/// P17 the medicine's name (the doctor's own often-written ones offered, never ours), P19 the stated allergy's word
/// in it (choose another, or keep it after checking), P18 how to take it with "how Priya will read it" live. Nothing
/// is filled in for the doctor: no dose, no length, no time they didn't set.
class MedicineScreen extends StatefulWidget {
  const MedicineScreen({super.key, this.sample, this.step});

  final LivePad? sample;
  final MedStep? step;

  @override
  State<MedicineScreen> createState() => _MedicineScreenState();
}

class _MedicineScreenState extends State<MedicineScreen> with _ReadsRx {
  @override
  late final LivePad pad = _padOf(context, widget.sample);
  late MedStep _step;
  late MedStep _opened;
  late RxItem _item;
  late final _name = TextEditingController();
  late final _onlyIf = TextEditingController();
  late final _purpose = TextEditingController();
  late final _missed = TextEditingController();
  String? _said;
  bool _busy = false;

  bool get _editing => _item.id != null;

  @override
  void initState() {
    super.initState();
    final e = pad.editing;
    _item = e ?? RxItem(name: pad.name ?? '', morning: true);
    _step = widget.step ?? (e != null || pad.name != null ? MedStep.dose : MedStep.name);
    _opened = _step;
    _name.text = _item.name;
    _onlyIf.text = _item.whenNeeded ?? '';
    _purpose.text = _item.purpose ?? '';
    _missed.text = _item.missedNote ?? '';
    startRead(ifMissing: true);
    if (pad.words == null) {
      unawaited(
        pad.service.words().then((w) {
          if (mounted) setState(() => pad.words = w);
        }, onError: (_) {}),
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _onlyIf.dispose();
    _purpose.dispose();
    _missed.dispose();
    super.dispose();
  }

  String? _clash(String name) {
    final r = rx;
    final n = name.trim();
    if (r == null || pad.keptAllergy == n || r.allergyKept.contains(n)) return null;
    return allergyClash(n, r.patient.allergies);
  }

  void _next(String name) {
    final n = name.trim();
    if (n.length < 2 || n.length > 80) {
      setState(() => _said = PadWords.field('name'));
      return;
    }
    setState(() {
      _said = null;
      _item = _item.copyWith(name: n);
      _name.text = n;
      _step = _clash(n) == null ? MedStep.dose : MedStep.allergy;
    });
  }

  void _chooseAnother() => setState(() {
    _step = MedStep.name;
    _name.clear();
    _item = _item.copyWith(name: '');
    _said = null;
  });

  Future<void> _keep() async {
    final r = rx;
    if (r == null || _busy) return;
    setState(() => _busy = true);
    final res = await pad.service.keepAllergy(r.id, _item.name);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.rx case final got?) {
        pad
          ..rx = got
          ..keptAllergy = _item.name.trim();
        _step = MedStep.dose;
        _said = null;
      } else {
        _said = PadWords.refused(res.word);
      }
    });
  }

  /// The line as the doctor set it, with their typed words.
  RxItem get _final => RxItem(
    id: _item.id,
    name: _item.name.trim(),
    amount: _item.amount,
    unit: _item.unit,
    schedule: _item.schedule,
    morning: !_item.needed && _item.morning,
    afternoon: !_item.needed && _item.afternoon,
    night: !_item.needed && _item.night,
    whenNeeded: _item.needed ? _onlyIf.text.trim() : null,
    maxPerDay: _item.needed ? _item.maxPerDay : null,
    gapHours: _item.needed ? _item.gapHours : null,
    food: _item.food,
    days: _item.days,
    purpose: _purpose.text.trim().isEmpty ? null : _purpose.text.trim(),
    missedNote: _missed.text.trim().isEmpty ? null : _missed.text.trim(),
    checked: _item.checked,
  );

  void _leave() {
    final nav = Navigator.maybeOf(context);
    // pop, not maybePop: the steps' own back would hold the page
    if (nav != null && nav.canPop()) nav.pop();
  }

  Future<void> _save() async {
    final r = rx;
    if (r == null || _busy) return;
    final item = _final;
    if (_clash(item.name) != null) {
      setState(() => _step = MedStep.allergy);
      return;
    }
    if (MemoryPadService.fieldIssue(item) case final what?) {
      setState(() => _said = PadWords.field(what));
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final res = await pad.service.saveItem(r.id, item);
    if (!mounted) return;
    if (res.rx case final got?) {
      pad
        ..rx = got
        ..editing = null
        ..name = null
        ..keptAllergy = null
        ..changed();
      _leave();
      return;
    }
    setState(() {
      _busy = false;
      _said = res.word == 'field_invalid' ? PadWords.field(res.what) : PadWords.refused(res.word);
    });
  }

  Future<void> _remove() async {
    final id = _item.id;
    if (id == null || _busy) return;
    setState(() => _busy = true);
    final res = await pad.service.removeItem(id);
    if (!mounted) return;
    if (res.rx case final got?) {
      pad
        ..rx = got
        ..editing = null
        ..changed();
      _leave();
      return;
    }
    setState(() {
      _busy = false;
      _said = PadWords.refused(res.word);
    });
  }

  void _set(RxItem i) => setState(() {
    _item = i;
    _said = null;
  });

  Widget _nameStep(Prescription r) {
    final often = [for (final m in pad.words?.medicines ?? const <String>[]) m];
    return Stacked([
      Txt.sub(PadWords.forWhom(r.patient.name, r.patient.age), muted: true),
      PzInput(controller: _name, hint: PadWords.nameHint, icon: RisoGlyph.capsule, autofocus: widget.sample == null),
      Txt.label(PadWords.generic, muted: true),
      if (_said case final s?) _saidNote(s),
      if (often.isNotEmpty)
        Section(PadWords.youOften, child: Wrapped([for (final m in often) _chip(m, on: false, onTap: () => _next(m))])),
      const SoonCard(title: PadWords.drugsSoon, line: PadWords.drugsSoonLine),
    ], gap: 14);
  }

  Widget _allergyStep(Prescription r) {
    final c = Porcelain.of(context).colors;
    final allergy = allergyClash(_item.name, r.patient.allergies) ?? '';
    return Stacked([
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: c.card.withValues(alpha: .6), shape: BoxShape.circle),
              alignment: Alignment.center,
              child: RisoIcon(RisoGlyph.allergy, size: 22, color: c.warningDeep, printed: false),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Stacked([
                Txt(PadWords.allergyWhy(r.patient.name, allergy, _item.name.trim()), color: c.warningDeep, bold: true),
                Txt.sub(PadWords.allergyHow, color: c.warningDeep),
              ], gap: 8),
            ),
          ],
        ),
      ),
      if (_said case final s?) _saidNote(s),
      const Txt(PadWords.youDecide),
    ], gap: 16);
  }

  Widget _doseStep(Prescription r) {
    final i = _item;
    final needed = i.needed;
    return Stacked([
      PorcelainCard(
        child: Row(
          children: [
            const ProIconCircle(RisoGlyph.capsule),
            const SizedBox(width: 14),
            Expanded(child: Txt.row(i.name)),
            TextLink(label: PadWords.change, onPressed: () => setState(() => _step = MedStep.name)),
          ],
        ),
      ),
      Section(
        PadWords.howMuch,
        child: Stacked([
          _Stepper(
            label: PadWords.howMuch,
            value: '${amountWord(i.amount)} ${unitWord(i.unit, i.amount)}',
            onLess: i.amount <= .25 ? null : () => _set(i.copyWith(amount: _amountStep(i.amount, up: false))),
            onMore: i.amount >= 50 ? null : () => _set(i.copyWith(amount: _amountStep(i.amount, up: true))),
          ),
          Wrapped([
            for (final u in units)
              _chip(
                PadWords.unit(u),
                on: i.unit == u,
                onTap: () => _set(i.copyWith(unit: u)),
              ),
          ]),
        ], gap: 14),
      ),
      Section(
        PadWords.when,
        child: Stacked([
          SegmentedCapsule<String>(
            options: const [('fixed', PadWords.onSchedule), ('needed', PadWords.whenNeeded)],
            selected: i.schedule,
            onChanged: (v) => _set(i.copyWith(schedule: v)),
          ),
          if (!needed)
            Wrapped([
              _chip(
                PadWords.morning,
                on: i.morning,
                onTap: () => _set(i.copyWith(morning: !i.morning)),
              ),
              _chip(
                PadWords.afternoon,
                on: i.afternoon,
                onTap: () => _set(i.copyWith(afternoon: !i.afternoon)),
              ),
              _chip(
                PadWords.night,
                on: i.night,
                onTap: () => _set(i.copyWith(night: !i.night)),
              ),
            ])
          else ...[
            const Txt.label(PadWords.onlyIf, muted: true),
            PzInput(controller: _onlyIf, hint: PadWords.onlyIfHint, onChanged: (_) => setState(() {})),
            const Txt.label(PadWords.atMost, muted: true),
            _Stepper(
              label: PadWords.atMost,
              value: i.maxPerDay == null ? PadWords.notSet : '${i.maxPerDay}',
              onLess: i.maxPerDay == null ? null : () => _set(_withMax(i, i.maxPerDay! <= 1 ? null : i.maxPerDay! - 1)),
              onMore: (i.maxPerDay ?? 0) >= 12 ? null : () => _set(_withMax(i, (i.maxPerDay ?? 0) + 1)),
            ),
            const Txt.label(PadWords.gap, muted: true),
            _Stepper(
              label: PadWords.gap,
              value: i.gapHours == null ? PadWords.notSet : '${i.gapHours}',
              onLess: i.gapHours == null ? null : () => _set(_withGap(i, i.gapHours! <= 1 ? null : i.gapHours! - 1)),
              onMore: (i.gapHours ?? 0) >= 24 ? null : () => _set(_withGap(i, (i.gapHours ?? 0) + 1)),
            ),
          ],
        ], gap: 12),
      ),
      Section(
        PadWords.food,
        child: SegmentedCapsule<String>(
          options: const [('after', PadWords.after), ('before', PadWords.beforeFood), ('any', PadWords.any)],
          selected: i.food,
          onChanged: (v) => _set(i.copyWith(food: v)),
        ),
      ),
      Section(
        PadWords.howLong,
        child: Stacked([
          _Stepper(
            label: PadWords.howLong,
            value: i.days == null ? PadWords.untilStop : PadWords.days(i.days!),
            onLess: i.days == null || i.days! <= 1 ? null : () => _set(i.copyWith(days: i.days! - 1)),
            onMore: (i.days ?? 0) >= 90 ? null : () => _set(i.copyWith(days: (i.days ?? 0) + 1)),
          ),
          Wrapped([_chip(PadWords.untilStop, on: i.days == null, onTap: () => _set(i.copyWith(clearDays: true)))]),
        ], gap: 12),
      ),
      Section(
        PadWords.purpose,
        child: PzInput(controller: _purpose, hint: PadWords.purposeHint, onChanged: (_) => setState(() {})),
      ),
      Section(
        PadWords.missed,
        child: PzInput(controller: _missed, hint: PadWords.missedHint, lines: 2),
      ),
      _ReadsAs(patient: r.patient.name, item: _final),
      if (_said case final s?) _saidNote(s),
      if (_editing)
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: PadWords.removeIt,
            tone: CapsuleTone.white,
            onPressed: () => unawaited(_remove()),
          ),
        ),
    ], gap: 4);
  }

  /// copyWith can't clear a limit; these can.
  RxItem _withMax(RxItem i, int? max) => RxItem(
    id: i.id,
    name: i.name,
    amount: i.amount,
    unit: i.unit,
    schedule: i.schedule,
    morning: i.morning,
    afternoon: i.afternoon,
    night: i.night,
    whenNeeded: i.whenNeeded,
    maxPerDay: max,
    gapHours: i.gapHours,
    food: i.food,
    days: i.days,
    purpose: i.purpose,
    missedNote: i.missedNote,
    checked: i.checked,
  );

  RxItem _withGap(RxItem i, int? gap) => RxItem(
    id: i.id,
    name: i.name,
    amount: i.amount,
    unit: i.unit,
    schedule: i.schedule,
    morning: i.morning,
    afternoon: i.afternoon,
    night: i.night,
    whenNeeded: i.whenNeeded,
    maxPerDay: i.maxPerDay,
    gapHours: gap,
    food: i.food,
    days: i.days,
    purpose: i.purpose,
    missedNote: i.missedNote,
    checked: i.checked,
  );

  @override
  Widget build(BuildContext context) {
    final title = switch (_step) {
      MedStep.name => PadWords.addTitle,
      MedStep.allergy => PadWords.allergyTitle,
      MedStep.dose => PadWords.doseTitle,
    };
    final r = rx;
    final action = r == null
        ? null
        : switch (_step) {
            MedStep.name => CapsuleButton(
              label: PadWords.next,
              large: true,
              expand: true,
              onPressed: () => _next(_name.text),
            ),
            MedStep.allergy => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CapsuleButton(label: PadWords.chooseAnother, large: true, expand: true, onPressed: _chooseAnother),
                const SizedBox(height: 12),
                CapsuleButton(
                  label: PadWords.keepIt,
                  tone: CapsuleTone.white,
                  large: true,
                  expand: true,
                  busy: _busy,
                  onPressed: () => unawaited(_keep()),
                ),
              ],
            ),
            MedStep.dose => CapsuleButton(
              label: _editing ? PadWords.saveIt : PadWords.addIt,
              large: true,
              expand: true,
              busy: _busy,
              onPressed: () => unawaited(_save()),
            ),
          };
    return PopScope(
      canPop: _step == _opened,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = _opened == MedStep.dose ? MedStep.dose : MedStep.name);
      },
      child: DetailScaffold(
        title: title,
        sections: [
          readOr(
            (r) => switch (_step) {
              MedStep.name => _nameStep(r),
              MedStep.allergy => _allergyStep(r),
              MedStep.dose => _doseStep(r),
            },
          ),
        ],
        action: action,
      ),
    );
  }
}
