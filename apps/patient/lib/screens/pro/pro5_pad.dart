// Pro: the prescription pad (deep 13, P12–P25; spec docs/product/specs/consult.md). The doctor writes; the app phrases
// the doctor's own fields for the patient, checks the stated allergy's word, and sends what was signed. It never
// suggests a medicine, fills a dose or adds advice. The same screens run in the real app (LiveWorld.pro.pad, the live
// pad service) and in the atlas (a sample pad in memory with the server's own rules and refusal words).

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../core/pdf/share_pdf.dart' show PaperWords;
import '../../features/book/book.dart' show BookCopy, DayVisit, MyDay, VisitStatus, istDay;
import '../../features/pad/pad_memory.dart';
import '../../features/pad/rx.dart';
import '../../features/pad/rx_pdf.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'The pad';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

/// "Dr Anjali Mehta" from the register's name, never "Dr Dr".
String drName(String name) =>
    RegExp(r'^dr\.?\s', caseSensitive: false).hasMatch(name.trim()) ? name.trim() : 'Dr ${name.trim()}';

/// The doctor's words with a capital to start, for display only (what they typed is kept as typed).
String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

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
    'steps' => 'Steps: 2 to 6, each its own amount for 1 to 90 days, 90 days in all. Two in a row can’t be the same.',
    'gap_seconds' => 'A gap from 15 seconds to 30 minutes, only for drops or puffs.',
    'sites' => 'Pick 2 to 6 sites, each once, only for a medicine in units or ml.',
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
  static const scanTitle = 'Scan their QR';
  static const scanSoon = 'Scanning a patient’s QR switches on soon';
  static const scanSoonLine = 'It needs ABDM’s consent requests. Until then, find them by name or today’s token.';

  // P15
  static const theirWords = 'In their words';
  static const lastVisit = 'Last visit with you';
  static const questions = 'Their questions for you';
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
  static const dictateSoon = 'Dictation switches on soon';
  static const dictateSoonLine =
      'It needs a private transcriber, so nothing you say leaves for a free one. Type it until then.';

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
  static const noSwap = 'No substitute';
  static const noSwapLine = 'A pharmacy can’t offer another brand of this one.';

  // MD7 doses in steps, MD8 the gap between drops, MD9 injection sites: written by the doctor, never filled in
  static const inSteps = 'Doses in steps';
  static const inStepsLine = 'The amount changes day by day, step by step. Their app follows it exactly.';
  static String step(int n) => 'Step $n';
  static const stepAmount = 'How much in this step';
  static const stepDays = 'For how many days';
  static const addStep = 'Add a step';
  static const removeStep = 'Take this step off';
  static String inAll(int d) => 'In all: ${d == 1 ? '1 day' : '$d days'}';
  static String gapTitle(String unit) => unit == 'puff' ? 'Wait between puffs' : 'Wait between drops';
  static const gapNone = 'None written';
  static const gapLine = 'None written: their app asks them for the gap you tell them. It never makes one up.';
  static const injected = 'It’s an injection';
  static const injectedLine = 'Pick the sites to take turns through, in order. Their app picks the next in turn.';
  static const sitesTitle = 'Sites, in turn';
  static String siteChip(int n, String label) => '$n · $label';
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
  _e('P13', 'Find a patient', (c) => FindPatientScreen(sample: _sample(visit: null))),
  _e('P13-none', 'Find a patient: nobody', (c) => FindPatientScreen(sample: _sample(visit: null), query: 'Zoya')),
  _e('P14', 'Scan their QR', (c) => const ScanPatientScreen()),
  _e('P14-wait', 'Scan: waiting for their yes', (c) => const ScanPatientScreen(waiting: true)),
  _e('P15', 'The brief', (c) => PadBriefScreen(sample: _sample())),
  _e('P15-first', 'The brief: a first visit', (c) => PadBriefScreen(sample: _sample(visit: PadSample.ananya))),
  _e(
    'P15-unshared',
    'The brief: not called in, nothing shared',
    (c) => PadBriefScreen(sample: _sample(visit: PadSample.rakesh)),
  ),
  _e('P16a', 'Dictate a line', (c) => DictateScreen(sample: _sample())),
  _e('P16a-heard', 'Dictate: what you said', (c) => DictateScreen(sample: _sample(), heard: true)),
  _e('P20', 'Tests and advice', (c) => PadRestScreen(sample: _sample(written: true))),
  _e('P21', 'Check it once', (c) => PadCheckScreen(sample: _sample(written: true))),
  _e('P21-signed', 'A signed prescription', (c) => PadCheckScreen(sample: _sample(signed: true))),
  _e('P22', 'Signed and sealed', (c) => PadSealedScreen(sample: _sample(signed: true))),
  _e('P23', 'Where it went', (c) => PadSentScreen(sample: _sample(signed: true))),
  _e('P24', 'Templates', (c) => PadTemplatesScreen(sample: _sample(written: true))),
  _e('P24-none', 'Templates: none yet', (c) => PadTemplatesScreen(sample: _sample(empty: true))),
  _e('P25', 'Every prescription', (c) => PadHistoryScreen(sample: _sample(visit: null))),
  _e('P25-none', 'Every prescription: none yet', (c) => PadHistoryScreen(sample: _sample(visit: null, empty: true))),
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
                  if (purpose != null) Txt.sub(_cap(purpose), muted: true),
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
  const _RestCard(this.rx);

  final Prescription rx;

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
      onBack: () => back(context),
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
                CapsuleButton(
                  label: PadWords.add,
                  icon: RisoGlyph.plus,
                  tone: r.items.isEmpty ? CapsuleTone.ink : CapsuleTone.white,
                  onPressed: _add,
                ),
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
      onBack: () => back(context),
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
                if (purpose.isNotEmpty) Txt.sub(_cap(purpose), color: pal.deep),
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

  /// "It's an injection" switched on before any site is picked (MD9).
  bool _injected = false;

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
    noSwap: _item.noSwap,
    steps: _item.needed ? const [] : _item.steps,
    gapSeconds: _item.dropLike ? _item.gapSeconds : null,
    sites: _item.injectable ? _item.sites : const [],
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
    if (MemoryPadService.detailIssue(item) ?? MemoryPadService.fieldIssue(item) case final what?) {
      setState(() => _said = PadWords.field(what));
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    var res = await pad.service.saveItem(r.id, item);
    // the doctor's "no substitute" goes with the saved line (a new line has its id only now)
    if (res.rx case final saved?
        when item.noSwap != (r.items.where((x) => x.id == item.id).firstOrNull?.noSwap ?? false)) {
      final id = item.id ?? saved.items.where((x) => !r.items.any((y) => y.id == x.id)).firstOrNull?.id;
      if (id != null) res = await pad.service.noSwap(id, item.noSwap);
    }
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
          if (!i.stepped)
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
          if (!needed)
            ListCard(
              children: [
                ToggleRow(
                  PadWords.inSteps,
                  subtitle: PadWords.inStepsLine,
                  on: i.stepped,
                  // the second step starts as the first: the doctor sets it, nothing is guessed
                  onChanged: (on) => _set(
                    on
                        ? _withSteps(i, [RxStep(i.amount, i.days ?? 5), RxStep(i.amount, i.days ?? 5)])
                        : _withSteps(i, const []),
                  ),
                ),
              ],
            ),
          if (i.stepped) _stepsEditor(i),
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
      if (i.dropLike)
        Section(
          PadWords.gapTitle(i.unit),
          child: Stacked([
            Wrapped([
              for (final g in gapChoices)
                _chip(
                  gapWord(g),
                  on: i.gapSeconds == g,
                  onTap: () => _set(i.copyWith(gapSeconds: g)),
                ),
              _chip(PadWords.gapNone, on: i.gapSeconds == null, onTap: () => _set(_noGap(i))),
            ]),
            if (i.gapSeconds == null) const Txt.caption(PadWords.gapLine),
          ], gap: 10),
        ),
      if (i.injectable)
        Stacked([
          ListCard(
            children: [
              ToggleRow(
                PadWords.injected,
                subtitle: PadWords.injectedLine,
                on: i.sites.isNotEmpty || _injected,
                onChanged: (on) => setState(() {
                  _injected = on;
                  if (!on) _item = i.copyWith(sites: const []);
                }),
              ),
            ],
          ),
          if (i.sites.isNotEmpty || _injected)
            Section(
              PadWords.sitesTitle,
              child: Wrapped([
                for (final site in injectionSites)
                  _chip(
                    i.sites.contains(site)
                        ? PadWords.siteChip(i.sites.indexOf(site) + 1, siteLabel(site))
                        : siteLabel(site),
                    on: i.sites.contains(site),
                    onTap: () => _set(
                      i.copyWith(sites: i.sites.contains(site) ? ([...i.sites]..remove(site)) : [...i.sites, site]),
                    ),
                  ),
              ]),
            ),
        ], gap: 10),
      if (!i.stepped)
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
      ListCard(
        children: [
          ToggleRow(
            PadWords.noSwap,
            subtitle: PadWords.noSwapLine,
            on: i.noSwap,
            onChanged: (on) => _set(i.copyWith(noSwap: on)),
          ),
        ],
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
    noSwap: i.noSwap,
    steps: i.steps,
    gapSeconds: i.gapSeconds,
    sites: i.sites,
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
    noSwap: i.noSwap,
    steps: i.steps,
    gapSeconds: i.gapSeconds,
    sites: i.sites,
  );

  /// The drop gap off: copyWith keeps it, this clears it (MD8).
  RxItem _noGap(RxItem i) => i.copyWith(clearGap: true);

  /// Steps set: the line's amount is the first step and its days their total, as the server keeps them (MX-01).
  RxItem _withSteps(RxItem i, List<RxStep> steps) => steps.isEmpty
      ? i.copyWith(steps: const [])
      : i.copyWith(steps: steps, amount: steps.first.amount, days: steps.fold<int>(0, (a, s) => a + s.days));

  /// MD7: each step its own amount and days, set with Less and More; 2 to 6 steps; the total shown.
  Widget _stepsEditor(RxItem i) {
    final steps = i.steps;
    return Stacked([
      for (final (n, st) in steps.indexed)
        PorcelainCard(
          key: ValueKey('step-$n'),
          child: Stacked([
            Row(
              children: [
                Expanded(child: Txt.row(PadWords.step(n + 1))),
                if (steps.length > 2)
                  TextLink(label: PadWords.removeStep, onPressed: () => _set(_withSteps(i, [...steps]..removeAt(n)))),
              ],
            ),
            _Stepper(
              label: '${PadWords.step(n + 1)}, ${PadWords.stepAmount}',
              value: '${amountWord(st.amount)} ${unitWord(i.unit, st.amount)}',
              onLess: st.amount <= .25
                  ? null
                  : () => _set(_withSteps(i, [...steps]..[n] = RxStep(_amountStep(st.amount, up: false), st.days))),
              onMore: st.amount >= 50
                  ? null
                  : () => _set(_withSteps(i, [...steps]..[n] = RxStep(_amountStep(st.amount, up: true), st.days))),
            ),
            _Stepper(
              label: '${PadWords.step(n + 1)}, ${PadWords.stepDays}',
              value: PadWords.days(st.days),
              onLess: st.days <= 1 ? null : () => _set(_withSteps(i, [...steps]..[n] = RxStep(st.amount, st.days - 1))),
              onMore: st.days >= 90
                  ? null
                  : () => _set(_withSteps(i, [...steps]..[n] = RxStep(st.amount, st.days + 1))),
            ),
          ], gap: 10),
        ),
      Row(
        children: [
          Expanded(child: Txt.sub(PadWords.inAll(steps.fold<int>(0, (a, s) => a + s.days)), muted: true)),
          if (steps.length < 6)
            CapsuleButton(
              label: PadWords.addStep,
              icon: RisoGlyph.plus,
              tone: CapsuleTone.white,
              onPressed: () => _set(_withSteps(i, [...steps, RxStep(steps.last.amount, steps.last.days)])),
            ),
        ],
      ),
    ], gap: 10);
  }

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
        onBack: () => unawaited(Navigator.maybePop(context)),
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

// ---------------------------------------------------------------------------------------------------------- P20

/// One list on P20: the doctor's own often-written lines as chips, those on the prescription chosen, and a field to
/// write a new one.
class _Lines extends StatelessWidget {
  const _Lines({
    required this.title,
    required this.offered,
    required this.chosen,
    required this.hint,
    required this.field,
    required this.onToggle,
    required this.onAdd,
  });

  final String title;
  final List<String> offered;
  final List<String> chosen;
  final String hint;
  final TextEditingController field;
  final ValueChanged<String> onToggle;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final all = [
      ...chosen,
      for (final o in offered)
        if (!chosen.contains(o)) o,
    ];
    return Section(
      title,
      child: Stacked([
        const Txt.label(PadWords.yours, muted: true),
        if (all.isNotEmpty) Wrapped([for (final l in all) _chip(l, on: chosen.contains(l), onTap: () => onToggle(l))]),
        Row(
          children: [
            Expanded(
              child: PzInput(controller: field, hint: hint),
            ),
            const SizedBox(width: 12),
            CapsuleButton(label: PadWords.addWord, tone: CapsuleTone.white, onPressed: onAdd),
          ],
        ),
      ], gap: 12),
    );
  }
}

/// P20: tests, advice, when to see them again, come back sooner if, and a note: the doctor's own words, tapped or
/// typed. Nothing is offered that the doctor hasn't written before.
class PadRestScreen extends StatefulWidget {
  const PadRestScreen({super.key, this.sample});

  final LivePad? sample;

  @override
  State<PadRestScreen> createState() => _PadRestScreenState();
}

class _PadRestScreenState extends State<PadRestScreen> with _ReadsRx {
  @override
  late final LivePad pad = _padOf(context, widget.sample);
  final _test = TextEditingController();
  final _advice = TextEditingController();
  final _sign = TextEditingController();
  final _note = TextEditingController();
  List<String> _tests = [];
  List<String> _adviceLines = [];
  List<String> _signs = [];
  int? _review;
  bool _filled = false;
  bool _busy = false;
  String? _said;

  @override
  void initState() {
    super.initState();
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
    _test.dispose();
    _advice.dispose();
    _sign.dispose();
    _note.dispose();
    super.dispose();
  }

  void _fill(Prescription r) {
    if (_filled) return;
    _filled = true;
    _tests = [...r.tests];
    _adviceLines = [...r.advice];
    _signs = [...r.comeBackIf];
    _review = r.reviewDays;
    _note.text = r.note ?? '';
  }

  List<String> _toggle(List<String> l, String v) => l.contains(v) ? ([...l]..remove(v)) : [...l, v];

  List<String> _typed(List<String> l, TextEditingController f) {
    final t = f.text.trim();
    f.clear();
    return t.isEmpty || l.contains(t) ? l : [...l, t];
  }

  Future<void> _save() async {
    final r = rx;
    if (r == null || _busy) return;
    // a line typed and not yet added still counts: nothing the doctor wrote is dropped
    final tests = _typed(_tests, _test), advice = _typed(_adviceLines, _advice), signs = _typed(_signs, _sign);
    setState(() {
      _busy = true;
      _said = null;
      _tests = tests;
      _adviceLines = advice;
      _signs = signs;
    });
    final res = await pad.service.saveRest(
      r.id,
      advice: advice,
      tests: tests,
      reviewDays: _review,
      comeBackIf: signs,
      note: _note.text,
    );
    if (!mounted) return;
    if (res.rx case final got?) {
      pad
        ..rx = got
        ..changed();
      final nav = Navigator.maybeOf(context);
      if (nav != null && nav.canPop()) nav.pop();
      return;
    }
    setState(() {
      _busy = false;
      _said = res.word == 'field_invalid' ? PadWords.field(res.what) : PadWords.refused(res.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = pad.words ?? const DoctorWords();
    return DetailScaffold(
      onBack: () => back(context),
      title: PadWords.restTitle,
      sections: [
        readOr((r) {
          _fill(r);
          return Stacked([
            Txt.sub(PadWords.forWhom(r.patient.name, r.patient.age), muted: true),
            _Lines(
              title: PadWords.tests,
              offered: w.tests,
              chosen: _tests,
              hint: PadWords.addTest,
              field: _test,
              onToggle: (v) => setState(() => _tests = _toggle(_tests, v)),
              onAdd: () => setState(() => _tests = _typed(_tests, _test)),
            ),
            _Lines(
              title: PadWords.advice,
              offered: w.advice,
              chosen: _adviceLines,
              hint: PadWords.addAdvice,
              field: _advice,
              onToggle: (v) => setState(() => _adviceLines = _toggle(_adviceLines, v)),
              onAdd: () => setState(() => _adviceLines = _typed(_adviceLines, _advice)),
            ),
            Section(
              PadWords.seeAgain,
              child: Wrapped([
                for (final d in const [null, 2, 7, 14, 28])
                  _chip(PadWords.review(d), on: _review == d, onTap: () => setState(() => _review = d)),
              ]),
            ),
            _Lines(
              title: PadWords.comeBack,
              offered: w.comeBackIf,
              chosen: _signs,
              hint: PadWords.addSign,
              field: _sign,
              onToggle: (v) => setState(() => _signs = _toggle(_signs, v)),
              onAdd: () => setState(() => _signs = _typed(_signs, _sign)),
            ),
            Section(
              PadWords.note,
              child: PzInput(controller: _note, hint: PadWords.noteHint, lines: 3),
            ),
            if (_said case final s?) _saidNote(s),
            const Txt.label(PadWords.restSoon, muted: true),
          ], gap: 4);
        }),
      ],
      action: rx == null
          ? null
          : CapsuleButton(
              label: PadWords.saveRest,
              large: true,
              expand: true,
              busy: _busy,
              onPressed: () => unawaited(_save()),
            ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P21

/// The prescription as paper: the doctor and their registration, the patient, the stated allergy, the medicines as
/// the patient will read them, tests, advice, when to come back. An italic "Rx": the font has no ℞.
class RxSheet extends StatelessWidget {
  const RxSheet(this.rx, {super.key});

  final Prescription rx;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final d = rx.doctor, p = rx.patient, place = rx.place;
    Widget rule() => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(height: 1, color: c.hairline),
    );
    Widget list(String title, List<String> lines) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Txt.label(title, muted: true), const SizedBox(height: 6), for (final l in lines) Txt(l)],
    );
    final reg = [?d.council, ?d.registrationNumber].join(' · ');
    final where = [if (place.name.isNotEmpty) place.name, if (place.where.isNotEmpty) place.where].join(', ');
    final day = [if (p.day != null) BookCopy.date(p.day!), if (p.token != null) PadWords.token(p.token!)].join(' · ');
    return Semantics(
      container: true,
      label: 'Prescription from ${drName(d.fullName)} for ${p.name}',
      child: PorcelainCard(
        child: Stacked([
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.row(drName(d.fullName)),
              if (d.speciality case final s?) Txt.sub(s, muted: true),
              if (reg.isNotEmpty) Txt.sub(reg, muted: true),
              if (where.isNotEmpty) Txt.sub(where, muted: true),
            ],
          ),
          rule(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Txt.row(_who(p.name, p.age)), if (day.isNotEmpty) Txt.sub(day, muted: true)],
          ),
          _AllergyLine(p),
          rule(),
          if (rx.items.isNotEmpty) ...[
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 10,
              children: [
                Text(
                  'Rx',
                  style: PorcelainText.title.copyWith(color: c.ink, fontStyle: FontStyle.italic),
                  semanticsLabel: 'Medicines',
                ),
                const ExcludeSemantics(child: Txt.label(PadWords.medicines, muted: true)),
              ],
            ),
            for (final (n, i) in rx.items.indexed)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.row('${n + 1}. ${i.name}'),
                  Txt(i.howToRead),
                  if (i.purpose case final pu?) Txt.sub(_cap(pu), muted: true),
                  if (rx.allergyKept.contains(i.name)) Txt.label(PadWords.allergyKeptLine, color: c.warningDeep),
                ],
              ),
            rule(),
          ],
          if (rx.tests.isNotEmpty) list(PadWords.tests, rx.tests),
          if (rx.advice.isNotEmpty) list(PadWords.advice, rx.advice),
          if (rx.reviewDays != null) list(PadWords.seeAgain, [PadWords.review(rx.reviewDays)]),
          if (rx.comeBackIf.isNotEmpty) list(PadWords.comeBack, rx.comeBackIf),
          if (rx.note case final n?) list(PadWords.note, [n]),
          if (rx.signedAt case final at?) ...[
            rule(),
            Txt.row('Signed by ${drName(d.fullName)}'),
            Txt.sub(PadWords.signedAt(at), muted: true),
          ],
        ], gap: 12),
      ),
    );
  }
}

/// P21: check it once, on paper, then sign and send; or save it as a template. A signed one opens read-only (from
/// the pad, history or find a patient).
class PadCheckScreen extends StatefulWidget {
  const PadCheckScreen({super.key, this.sample});

  final LivePad? sample;

  @override
  State<PadCheckScreen> createState() => _PadCheckScreenState();
}

class _PadCheckScreenState extends State<PadCheckScreen> with _ReadsRx {
  @override
  late final LivePad pad = _padOf(context, widget.sample);
  late final String? _other = pad.signedVisit;
  Prescription? _signed;
  bool _otherDone = false;
  bool _busy = false;
  String? _said;

  @override
  void initState() {
    super.initState();
    final other = _other;
    if (other == null) {
      startRead(ifMissing: true);
      return;
    }
    unawaited(
      pad.service.open(other).then((r) {
        if (mounted) {
          setState(() {
            _signed = r.rx;
            _otherDone = true;
            _said = r.rx == null ? PadWords.refused(r.word) : null;
          });
        }
      }),
    );
  }

  @override
  void dispose() {
    if (_other != null) pad.signedVisit = null;
    super.dispose();
  }

  Future<void> _sign() async {
    final r = rx;
    if (r == null || _busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final res = await pad.service.sign(r.id);
    if (!mounted) return;
    if (res.rx case final got?) {
      pad
        ..rx = got
        ..changed();
      pad.onChanged?.call();
      setState(() => _busy = false);
      to(context, 'P22');
      return;
    }
    setState(() {
      _busy = false;
      _said = PadWords.refused(res.word);
    });
  }

  Future<void> _template() async {
    final r = rx;
    if (r == null) return;
    final name = TextEditingController();
    final saved = await showPorcelainSheet<String?>(
      context,
      title: PadWords.saveTemplate,
      builder: (sheet) => _TemplateName(pad: pad, rx: r, field: name),
    );
    name.dispose();
    if (mounted && saved != null) setState(() => _said = saved);
  }

  @override
  Widget build(BuildContext context) {
    if (_other != null) {
      final s = _signed;
      return DetailScaffold(
        onBack: () => back(context),
        title: PadWords.historyTitle,
        sections: [
          if (s != null)
            Stacked([
              RxSheet(s),
              const Txt.label(PadWords.signedLine, muted: true),
              if (prescriptionDoc(s) case final d?)
                CapsuleButton(
                  label: PaperWords.shareAsPdf,
                  tone: CapsuleTone.white,
                  expand: true,
                  onPressed: () async {
                    final w = await LiveWorld.read(context)?.save(SharePdf(d));
                    if (mounted && w != null) setState(() => _said = w);
                  },
                ),
              if (_said case final w? when s.signed) _saidNote(w),
            ])
          else if (!_otherDone)
            _skeleton(PadWords.historyTitle)
          else
            _saidNote(_said ?? PadWords.notSaved),
        ],
        action: CapsuleButton(
          label: PadWords.close,
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () => back(context),
        ),
      );
    }
    final r = rx;
    final signed = r?.signed ?? false;
    return DetailScaffold(
      onBack: () => back(context),
      title: signed ? PadWords.historyTitle : PadWords.checkTitle,
      sections: [
        readOr(
          (r) => Stacked([
            RxSheet(r),
            if (_said case final s?) _saidNote(s),
            if (r.signed)
              const Txt.label(PadWords.signedLine, muted: true)
            else
              Align(
                alignment: Alignment.centerLeft,
                child: TextLink(label: PadWords.saveTemplate, onPressed: () => unawaited(_template())),
              ),
          ]),
        ),
      ],
      action: r == null
          ? null
          : signed
          ? CapsuleButton(
              label: PadWords.close,
              tone: CapsuleTone.white,
              large: true,
              expand: true,
              onPressed: () => back(context),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CapsuleButton(
                  label: PadWords.sign,
                  large: true,
                  expand: true,
                  busy: _busy,
                  onPressed: r.allChecked && r.hasSomething ? () => unawaited(_sign()) : null,
                ),
                const SizedBox(height: 12),
                CapsuleButton(
                  label: PadWords.edit,
                  tone: CapsuleTone.white,
                  large: true,
                  expand: true,
                  onPressed: () => back(context),
                ),
              ],
            ),
    );
  }
}

/// Naming a template in the sheet; the sheet closes with what to say.
class _TemplateName extends StatefulWidget {
  const _TemplateName({required this.pad, required this.rx, required this.field});

  final LivePad pad;
  final Prescription rx;
  final TextEditingController field;

  @override
  State<_TemplateName> createState() => _TemplateNameState();
}

class _TemplateNameState extends State<_TemplateName> {
  bool _busy = false;
  String? _said;

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final word = await widget.pad.service.saveTemplate(widget.rx.id, widget.field.text);
    if (!mounted) return;
    if (word == null) {
      widget.pad.templates = null;
      Navigator.of(context).pop(PadWords.templateSaved);
      return;
    }
    setState(() {
      _busy = false;
      _said = PadWords.templateRefused(word);
    });
  }

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.label(PadWords.templateName, muted: true),
    PzInput(controller: widget.field, hint: PadWords.templateHint, autofocus: true),
    if (_said case final s?)
      Semantics(liveRegion: true, child: Txt.sub(s, color: Porcelain.of(context).colors.warningDeep)),
    CapsuleButton(label: PadWords.save, large: true, expand: true, busy: _busy, onPressed: () => unawaited(_save())),
  ], gap: 12);
}

// ---------------------------------------------------------------------------------------------------------- P22

/// The seal: a ring drawn with its tick, once (nothing loops); in place at once with reduced motion.
class _Seal extends StatelessWidget {
  const _Seal();

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final seal = Container(
      width: 132,
      height: 132,
      decoration: BoxDecoration(
        color: p.palette.fill,
        shape: BoxShape.circle,
        border: Border.all(color: c.ink, width: 3),
      ),
      alignment: Alignment.center,
      child: RisoIcon(RisoGlyph.check, size: 56, color: c.ink, printed: false),
    );
    if (!porcelainMotion(context)) return seal;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: PorcelainTimes.glide,
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(scale: .6 + .4 * t, child: child),
      ),
      child: seal,
    );
  }
}

/// P22: signed and sealed, by whom, with their council and registration; eSign and the check QR are said to come soon.
class PadSealedScreen extends StatelessWidget {
  const PadSealedScreen({super.key, this.sample});

  final LivePad? sample;

  @override
  Widget build(BuildContext context) {
    final pad = _padOf(context, sample);
    final r = pad.rx;
    final line = r?.signedAt == null
        ? PadWords.signSoon
        : '${PadWords.sealLine(r!.doctor, r.signedAt!)}\n\n${PadWords.signSoon}';
    return FullMoment(
      hero: const _Seal(),
      title: PadWords.sealed,
      line: line,
      onClose: () => backTo(context, 'P5'),
      actions: [
        CapsuleButton(label: PadWords.whereWent, large: true, expand: true, onPressed: () => to(context, 'P23')),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P23

/// P23: where it went. To the patient's phone now; a pharmacy and their health record switch on soon. "Seen, back to
/// Today" marks the token seen; or back to Today with them still in the room.
class PadSentScreen extends StatefulWidget {
  const PadSentScreen({super.key, this.sample});

  final LivePad? sample;

  @override
  State<PadSentScreen> createState() => _PadSentScreenState();
}

class _PadSentScreenState extends State<PadSentScreen> {
  late final LivePad pad = _padOf(context, widget.sample);
  bool _busy = false;
  String? _said;

  Future<void> _seen() async {
    final id = pad.visitId;
    final mark = LiveWorld.read(context)?.pro?.seen;
    if (id != null && mark != null) {
      setState(() => _busy = true);
      final word = await mark(id);
      if (!mounted) return;
      if (word != null) {
        setState(() {
          _busy = false;
          _said = PadWords.refused(word);
        });
        return;
      }
      pad.onChanged?.call();
    }
    pad.clear();
    if (mounted) backTo(context, 'P5');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final r = pad.rx;
    final first = r == null ? '' : _first(r.patient.name);
    return DetailScaffold(
      onBack: () => back(context),
      title: PadWords.sentTitle,
      sections: [
        ListCard(
          children: [
            ListRow(
              title: PadWords.toPatient(first.isEmpty ? 'Their' : first),
              subtitle: PadWords.toPatientLine,
              leading: const ProIconCircle(RisoGlyph.check),
              chevron: false,
            ),
            ListRow(
              title: PadWords.toPharmacy,
              subtitle: PadWords.toPharmacyLine,
              leading: ProIconCircle(RisoGlyph.capsule, kind: PorcelainKind.later),
              chevron: false,
              trailing: KindPill(label: 'Soon', palette: PorcelainKind.later.palette(p.colors)),
            ),
            ListRow(
              title: PadWords.toRecord,
              subtitle: PadWords.toRecordLine,
              leading: ProIconCircle(RisoGlyph.records, kind: PorcelainKind.later),
              chevron: false,
              trailing: KindPill(label: 'Soon', palette: PorcelainKind.later.palette(p.colors)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Txt.label(PadWords.sameDocument, muted: true),
        if (_said case final s?) ...[const SizedBox(height: 12), _saidNote(s)],
      ],
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CapsuleButton(
            label: PadWords.seenBack,
            large: true,
            expand: true,
            busy: _busy,
            onPressed: () => unawaited(_seen()),
          ),
          const SizedBox(height: 12),
          CapsuleButton(
            label: PadWords.stillWithThem,
            tone: CapsuleTone.white,
            large: true,
            expand: true,
            onPressed: () => backTo(context, 'P5'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P13

/// P13: find a patient, only among people on your list today and people you've signed for before (the server's
/// rule: nobody else can be found). Today's open the pad; seen before opens what you signed.
class FindPatientScreen extends StatefulWidget {
  const FindPatientScreen({super.key, this.sample, this.query = ''});

  final LivePad? sample;
  final String query;

  @override
  State<FindPatientScreen> createState() => _FindPatientScreenState();
}

class _FindPatientScreenState extends State<FindPatientScreen> {
  late final LivePad pad = _padOf(context, widget.sample);
  late final _q = TextEditingController(text: widget.query);
  bool _read = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await Future.wait<void>([
      pad.today().then((d) => pad.day = d, onError: (_) {}),
      pad.service.history().then((h) => pad.history = h, onError: (_) {}),
    ]);
    if (mounted) setState(() => _read = true);
  }

  bool _match(String name, int? token) {
    final q = _q.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    final n = int.tryParse(q);
    if (n != null) return token == n;
    return name.toLowerCase().split(RegExp(r'\s+')).any((w) => w.startsWith(q)) || name.toLowerCase().startsWith(q);
  }

  @override
  Widget build(BuildContext context) {
    final today = [
      for (final v in pad.day?.visits ?? const <DayVisit>[])
        if (v.status.open && _match(v.visitorName, v.token)) v,
    ];
    final todayNames = {for (final v in pad.day?.visits ?? const <DayVisit>[]) v.visitorName};
    // seen before: the newest signed one per person, not anyone on today's list
    final seen = <String, RxHistoryRow>{};
    for (final h in pad.history ?? const <RxHistoryRow>[]) {
      if (todayNames.contains(h.name) || !_match(h.name, null)) continue;
      final had = seen[h.name];
      if (had == null || h.signedAt.isAfter(had.signedAt)) seen[h.name] = h;
    }
    final nobody = _read && today.isEmpty && seen.isEmpty;
    return DetailScaffold(
      onBack: () => back(context),
      title: PadWords.find,
      sections: [
        PzInput(
          controller: _q,
          hint: PadWords.findHint,
          icon: RisoGlyph.search,
          autofocus: widget.sample == null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        const Txt.label(PadWords.onlyYours, muted: true),
        const SizedBox(height: 16),
        if (!_read && pad.day == null)
          _skeleton(PadWords.find)
        else if (nobody)
          ProNote(title: PadWords.nobodyFound, glyph: RisoGlyph.search)
        else ...[
          if (today.isNotEmpty)
            Section(
              PadWords.today,
              child: ListCard(
                children: [
                  for (final v in today)
                    ListRow(
                      title: _who(v.visitorName, v.visitorAge),
                      subtitle: '${PadWords.token(v.token)} · ${PadWords.status(v.status)}',
                      live: v.status == VisitStatus.inRoom,
                      leading: Initial(v.visitorName, kind: PorcelainKind.later, size: 44),
                      onTap: () {
                        pad.open(v.id);
                        to(context, v.status == VisitStatus.inRoom || v.status == VisitStatus.called ? 'P12' : 'P15');
                      },
                    ),
                ],
              ),
            ),
          if (seen.isNotEmpty)
            Section(
              PadWords.before,
              child: ListCard(
                children: [
                  for (final h in seen.values)
                    ListRow(
                      title: _who(h.name, h.age),
                      subtitle: PadWords.lastSigned(h.signedAt),
                      leading: Initial(h.name, kind: PorcelainKind.visit, size: 44),
                      onTap: () {
                        pad.signedVisit = h.visitId;
                        to(context, 'P21');
                      },
                    ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: PadWords.scanTitle,
            icon: RisoGlyph.camera,
            tone: CapsuleTone.white,
            onPressed: () => to(context, 'P14'),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P14

/// P14: their QR, scanned; nothing opens until they say yes on their own phone, for this visit only. The scan needs
/// the camera's reading and a consent request (ABDM); in the real app it says it switches on soon.
class ScanPatientScreen extends StatelessWidget {
  const ScanPatientScreen({super.key, this.waiting = false});

  final bool waiting;

  @override
  Widget build(BuildContext context) {
    if (waiting) {
      return DetailScaffold(
        onBack: () => back(context),
        title: PadWords.scanTitle,
        sections: [
          PorcelainCard(
            child: Stacked([
              Row(
                children: [
                  const Initial('Priya Sharma', kind: PorcelainKind.later, size: 44),
                  const SizedBox(width: 14),
                  Expanded(child: Txt.row(PadWords.waiting('Priya'))),
                  const LiveDot(),
                ],
              ),
              const Txt.sub(PadWords.waitingLine, muted: true),
            ], gap: 12),
          ),
          const SizedBox(height: 16),
          const SoonCard(title: PadWords.scanSoon, line: PadWords.scanSoonLine),
        ],
        action: CapsuleButton(
          label: PadWords.typeInstead,
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () => back(context),
        ),
      );
    }
    return CameraScaffold(
      hint: PadWords.scanHint,
      subject: CameraSubject.qr,
      found: PadWords.scanFound,
      locked: true,
      bottom: Stacked([
        const SoonCard(title: PadWords.scanSoon, line: PadWords.scanSoonLine),
        CapsuleButton(
          label: PadWords.typeInstead,
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () => back(context),
        ),
      ], gap: 12),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P15

/// P15: the brief before the pad: their words, what they shared today, your last visit and how they were the morning
/// after, how they took your medicines. Only what they shared and what you wrote; nothing is added or explained.
class PadBriefScreen extends StatefulWidget {
  const PadBriefScreen({super.key, this.sample});

  final LivePad? sample;

  @override
  State<PadBriefScreen> createState() => _PadBriefScreenState();
}

class _PadBriefScreenState extends State<PadBriefScreen> {
  late final LivePad pad = _padOf(context, widget.sample);
  Brief? _brief;
  bool _read = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final id = pad.visitId;
    if (id == null) {
      setState(() => _read = true);
      return;
    }
    try {
      final b = await pad.service.brief(id);
      if (mounted) {
        setState(() {
          _brief = b;
          _read = true;
          _failed = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _read = true;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _brief;
    final status = VisitStatus.of(b?.status);
    final canWrite = status == VisitStatus.inRoom || status == VisitStatus.called;
    final signed = b?.plan == 'signed';
    return DetailScaffold(
      onBack: () => back(context),
      title: PadWords.brief,
      sections: [
        if (b != null)
          _BriefBody(b)
        else if (!_read)
          _skeleton(PadWords.brief)
        else if (_failed)
          Stacked([
            const OfflinePill(label: PadWords.cantReach),
            const Txt.sub(PadWords.cantReachLine),
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: PadWords.tryAgain,
                tone: CapsuleTone.white,
                onPressed: () {
                  setState(() => _read = false);
                  unawaited(_load());
                },
              ),
            ),
          ])
        else
          ProNote(title: PadWords.nobody, body: PadWords.nobodyLine, glyph: RisoGlyph.patients),
      ],
      action: b == null
          ? null
          : signed
          ? CapsuleButton(
              label: PadWords.seeSigned,
              tone: CapsuleTone.white,
              large: true,
              expand: true,
              onPressed: () => to(context, 'P21'),
            )
          : canWrite
          ? CapsuleButton(
              label: b.plan == 'draft' ? PadWords.keepWriting : PadWords.write,
              large: true,
              expand: true,
              onPressed: () {
                pad.open(b.visitId);
                to(context, 'P12');
              },
            )
          : Txt.label(PadWords.writeLater, muted: true, center: true),
    );
  }
}

class _BriefBody extends StatelessWidget {
  const _BriefBody(this.b);

  final Brief b;

  @override
  Widget build(BuildContext context) {
    final status = VisitStatus.of(b.status);
    final patient = RxPatient(name: b.name, age: b.age, token: b.token, reason: b.reason, allergies: b.allergies);
    final taking = b.taking;
    return Stacked([
      PorcelainCard(
        child: Row(
          children: [
            Initial(b.name, kind: PorcelainKind.later, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.row(_who(b.name, b.age)),
                  Txt.sub(
                    [PadWords.token(b.token), if (status != null) PadWords.status(status)].join(' · '),
                    muted: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      Section(
        PadWords.theirWords,
        child: PorcelainCard(
          child: Txt(b.reason == null ? PadWords.noWords : '“${b.reason}”', muted: b.reason == null),
        ),
      ),
      if (b.questions.isNotEmpty)
        Section(
          PadWords.questions,
          child: PorcelainCard(child: Stacked([for (final q in b.questions) Txt('“$q”')], gap: 8)),
        ),
      _AllergyLine(patient, shared: b.shared),
      if (b.shared && b.conditions.isNotEmpty) PorcelainCard(child: Txt.sub(PadWords.doctorTold(b.conditions))),
      Section(
        PadWords.lastVisit,
        child: PorcelainCard(
          child: b.lastDay == null
              ? const Txt.sub(PadWords.firstVisit, muted: true)
              : Stacked([
                  Txt.label(PadWords.day(b.lastDay!), muted: true),
                  if (b.lastReason case final r?) Txt('“$r”'),
                  if (b.lastMedicines.isNotEmpty) Txt.sub(b.lastMedicines.join(', ')),
                  if (b.lastCheckin case final c?) Txt.sub(PadWords.dayAfter(c), muted: true),
                ], gap: 6),
        ),
      ),
      if (taking != null)
        Section(
          PadWords.taking,
          child: PorcelainCard(
            child: Stacked([
              Txt(PadWords.takingLine(taking)),
              Txt.sub(PadWords.skipped(taking.skippedAt), muted: true),
              for (final (day, words) in taking.notes) Txt.sub('$day: “$words”', muted: true),
            ], gap: 6),
          ),
        ),
      const Txt.label(PadWords.briefRule, muted: true),
    ]);
  }
}

// ---------------------------------------------------------------------------------------------------------- P16a

/// P16a: dictate one line; it writes only what was said and leaves the rest empty. Needs a private transcriber, so
/// the real app says it switches on soon; the atlas shows the screen as drawn.
class DictateScreen extends StatefulWidget {
  const DictateScreen({super.key, this.sample, this.heard = false});

  final LivePad? sample;
  final bool heard;

  @override
  State<DictateScreen> createState() => _DictateScreenState();
}

class _DictateScreenState extends State<DictateScreen> {
  late final LivePad pad = _padOf(context, widget.sample);
  late bool _heard = widget.heard;

  static const _line = RxItem(name: 'Paracetamol 500 mg', morning: true, afternoon: true, night: true, food: 'after');

  @override
  Widget build(BuildContext context) {
    final fields = <(String, String?)>[
      (PadWords.addTitle, _line.name),
      (PadWords.howMuch, '${amountWord(_line.amount)} ${unitWord(_line.unit, _line.amount)}'),
      (PadWords.when, '${PadWords.morning}, ${PadWords.afternoon}, ${PadWords.night}'),
      (PadWords.food, PadWords.after),
      (PadWords.howLong, null),
    ];
    return DetailScaffold(
      onBack: () => back(context),
      title: PadWords.dictateTitle,
      sections: [
        Center(child: ProListening(on: !_heard)),
        const SizedBox(height: 12),
        Txt.sub(_heard ? PadWords.heard : PadWords.holdLine, muted: true, center: true),
        if (_heard) ...[
          const SizedBox(height: 16),
          PorcelainCard(child: Txt(PadWords.heardWords)),
          const SizedBox(height: 12),
          PorcelainCard(
            child: Stacked([
              for (final (k, v) in fields)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Txt.label(k, muted: true)),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: Txt.sub(v ?? PadWords.notSaid, muted: v == null)),
                  ],
                ),
            ], gap: 10),
          ),
        ],
        const SizedBox(height: 12),
        const Txt.label(PadWords.dictateRule, muted: true),
        const SizedBox(height: 16),
        const SoonCard(title: PadWords.dictateSoon, line: PadWords.dictateSoonLine),
      ],
      action: _heard
          ? CapsuleButton(
              label: PadWords.checkAndAdd,
              large: true,
              expand: true,
              onPressed: () {
                pad
                  ..editing = null
                  ..name = _line.name;
                to(context, 'P18');
              },
            )
          : CapsuleButton(
              label: PadWords.hold,
              icon: RisoGlyph.mic,
              large: true,
              expand: true,
              onPressed: () => setState(() => _heard = true),
            ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P24

/// P24: your templates. Using one copies its lines into the open pad, each unchecked until you check it again.
class PadTemplatesScreen extends StatefulWidget {
  const PadTemplatesScreen({super.key, this.sample});

  final LivePad? sample;

  @override
  State<PadTemplatesScreen> createState() => _PadTemplatesScreenState();
}

class _PadTemplatesScreenState extends State<PadTemplatesScreen> {
  late final LivePad pad = _padOf(context, widget.sample);
  bool _read = false;
  bool _failed = false;
  String? _busy;
  String? _said;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final t = await pad.service.templates();
      if (mounted) {
        setState(() {
          pad.templates = t;
          _read = true;
          _failed = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _read = true;
          _failed = true;
        });
      }
    }
  }

  Future<void> _use(RxTemplate t) async {
    final r = pad.rx;
    if (r == null || r.signed || _busy != null) return;
    setState(() {
      _busy = t.id;
      _said = null;
    });
    final res = await pad.service.useTemplate(r.id, t.id);
    if (!mounted) return;
    if (res.rx case final got?) {
      pad
        ..rx = got
        ..templates = null
        ..changed();
      final nav = Navigator.maybeOf(context);
      if (nav != null && nav.canPop()) nav.pop();
      return;
    }
    setState(() {
      _busy = null;
      _said = PadWords.refused(res.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = pad.templates;
    final canUse = pad.rx != null && !(pad.rx?.signed ?? true);
    return DetailScaffold(
      onBack: () => back(context),
      title: PadWords.templatesTitle,
      sections: [
        const Txt.sub(PadWords.templatesLede, muted: true),
        const SizedBox(height: 16),
        if (!canUse) ...[const Txt.label(PadWords.openFirst, muted: true), const SizedBox(height: 12)],
        if (_said case final s?) ...[_saidNote(s), const SizedBox(height: 12)],
        if (list == null && !_read)
          _skeleton(PadWords.templatesTitle)
        else if (list == null && _failed)
          Stacked([
            const OfflinePill(label: PadWords.cantReach),
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: PadWords.tryAgain,
                tone: CapsuleTone.white,
                onPressed: () => unawaited(_load()),
              ),
            ),
          ])
        else if (list == null || list.isEmpty)
          ProNote(title: PadWords.noTemplates, glyph: RisoGlyph.records)
        else
          ListCard(
            children: [
              for (final t in list)
                ListRow(
                  title: t.name,
                  subtitle: [
                    PadWords.counts(t.medicines, t.tests),
                    PadWords.used(t.used),
                  ].where((s) => s.isNotEmpty).join(' · '),
                  leading: const ProIconCircle(RisoGlyph.records),
                  chevron: canUse,
                  onTap: canUse ? () => unawaited(_use(t)) : null,
                ),
            ],
          ),
        const SizedBox(height: 16),
        const SoonCard(title: PadWords.suggestSoon, line: PadWords.suggestSoonLine),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P25

/// P25: every prescription you signed, by day, newest first; opened by the patient or not yet.
class PadHistoryScreen extends StatefulWidget {
  const PadHistoryScreen({super.key, this.sample});

  final LivePad? sample;

  @override
  State<PadHistoryScreen> createState() => _PadHistoryScreenState();
}

class _PadHistoryScreenState extends State<PadHistoryScreen> {
  late final LivePad pad = _padOf(context, widget.sample);
  bool _read = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final h = await pad.service.history();
      if (mounted) {
        setState(() {
          pad.history = h;
          _read = true;
          _failed = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _read = true;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final rows = [...?pad.history]..sort((a, b) => b.signedAt.compareTo(a.signedAt));
    final days = <DateTime, List<RxHistoryRow>>{};
    for (final r in rows) {
      (days[istDay(r.signedAt)] ??= []).add(r);
    }
    return DetailScaffold(
      onBack: () => back(context),
      title: PadWords.historyTitle,
      sections: [
        if (pad.history == null && !_read)
          _skeleton(PadWords.historyTitle)
        else if (pad.history == null && _failed)
          Stacked([
            const OfflinePill(label: PadWords.cantReach),
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: PadWords.tryAgain,
                tone: CapsuleTone.white,
                onPressed: () => unawaited(_load()),
              ),
            ),
          ])
        else if (rows.isEmpty)
          ProNote(title: PadWords.noHistory, glyph: RisoGlyph.records)
        else
          for (final MapEntry(key: day, value: list) in days.entries)
            Section(
              PadWords.day(day),
              child: ListCard(
                children: [
                  for (final r in list)
                    ListRow(
                      title: _who(r.name, r.age),
                      subtitle: '${BookCopy.time(r.signedAt)} · ${PadWords.rxCounts(r)}',
                      leading: Initial(r.name, kind: PorcelainKind.visit, size: 44),
                      below: Align(
                        alignment: Alignment.centerLeft,
                        child: KindPill(
                          label: r.opened ? PadWords.opened : PadWords.notOpened,
                          palette: (r.opened ? PorcelainKind.report : PorcelainKind.later).palette(p.colors),
                        ),
                      ),
                      onTap: () {
                        pad.signedVisit = r.visitId;
                        to(context, 'P21');
                      },
                    ),
                ],
              ),
            ),
      ],
    );
  }
}
