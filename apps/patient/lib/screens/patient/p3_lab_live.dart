// Tests from a lab (plan "Tests and records": M6, M7, DOOR, JOURNEY, REPORT, R16, R17; deep 06; look 6c). In the real
// app every screen here runs on `20261224170000_lab_orders` (deployed 2026-12-24, LB-01–LB-12): the patient sends the
// tests their doctor wrote to the one lab they pick (by how many it does in its own words, then price, then name; never
// by who pays), at home or at the lab, in a window of the day; the same code at the door; the sample's journey from the
// lab's own system; the report under the release rule. In the atlas Kamla's order at Pathcare Labs lives in memory with
// the server's own rules.
//
// We copy, never interpret: every value as the lab printed it, with the lab's own range and mark. Nothing is made up:
// the collector's live map, masked calls, paying in the app and a synonym list say they switch on soon.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../core/pdf/paper.dart';
import '../../core/pdf/share_pdf.dart' show PaperWords;
import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/partners/lab.dart';
import '../../features/partners/orders.dart' show codeShown, rupees;
import '../atlas.dart';
import '../kit.dart';

const _part = 'Tests and records';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// M6 … R17, in the atlas with Kamla's order in each state.
final List<ScreenEntry> labPatientScreens = [
  _e('M6', 'Book tests from the prescription', (c) => LiveBookTests(sample: LiveLabs.sample())),
  _e('M6-sent', 'Book tests: sent, the lab checks', (c) {
    return LiveBookTests(sample: LiveLabs.sample(status: LabStatus.sent));
  }),
  _e('M6-slot', 'Book tests: the slot', (c) => LiveBookTests(sample: LiveLabs.sample(), slot: true)),
  _e('M6-declined', 'Book tests: the lab couldn’t do them', (c) {
    return LiveBookTests(sample: LiveLabs.sample(status: LabStatus.declined));
  }),
  _e('M7', 'The collector on her way', (c) {
    return LiveLabVisit(sample: LiveLabs.sample(status: LabStatus.accepted, onWay: true));
  }),
  _e('DOOR', 'At the door', (c) => LiveLabDoor(sample: LiveLabs.sample(status: LabStatus.accepted))),
  _e('DOOR-no', 'At the door: codes don’t match', (c) {
    return LiveLabDoor(sample: LiveLabs.sample(status: LabStatus.accepted), mismatch: true);
  }),
  _e('JOURNEY', 'Your sample’s journey', (c) => LiveLabJourney(sample: LiveLabs.sample(status: LabStatus.testing))),
  _e('JOURNEY-redo', 'Your sample couldn’t be tested', (c) {
    return LiveLabJourney(sample: LiveLabs.sample(status: LabStatus.recollect));
  }),
  _e('REPORT', 'The report arrives', (c) {
    return LiveLabReport(sample: LiveLabs.sample(status: LabStatus.signed, day: true));
  }),
  _e('REPORT-booked', 'A report for tests you booked yourself', (c) {
    return LiveLabReport(sample: LiveLabs.sample(status: LabStatus.signed, self: true));
  }),
  _e('R16', 'Report in, waiting for the doctor', (c) {
    return LiveLabReport(sample: LiveLabs.sample(status: LabStatus.signed));
  }),
  _e('R17', 'Report with the doctor’s note', (c) {
    return LiveLabReport(sample: LiveLabs.sample(status: LabStatus.signed, noted: true));
  }),
];

abstract final class LabWords {
  static const title = 'Book your tests';
  static String fromDoctor(String doctor, String who, bool self) =>
      self ? 'From Dr $doctor’s prescription.' : 'From Dr $doctor’s prescription, for $who.';
  static const search = 'Lab name or city';
  static const byWhat = 'By how many of these tests each lab does in its own words, then price. Never by who pays.';
  static const none = 'No lab takes tests through ApneDoctors here yet.';
  static const noneLine = 'You can still take your prescription to any lab.';
  static String does(int n, int of) => n == of ? 'Does all $of' : 'Does $n of $of in its own words';
  static String checks(String test) => 'They check “$test” themselves';
  static const home = 'Home collection';
  static const atLab = 'At the lab';
  static String nabl(String number) => 'NABL $number';
  static const plusChecked = 'Plus the ones they check themselves, priced once they do.';
  static String total(int paise, bool more) => more ? '${rupees(paise)} and the ones they check' : rupees(paise);
  static const pickFirst = 'Pick a lab first.';
  static const next = 'Next';

  static const slotQuestionHome = 'When should they come?';
  static const slotQuestionLab = 'When will you go?';
  static const how = 'Where';
  static const day = 'Day';
  static const window = 'Time';
  static const address = 'Address';
  static const addressHint = 'House, street, area';
  static const pincode = 'PIN code';
  static String notHome(String test) => '$test can’t be collected at home. Go to the lab for these.';
  static String fast(String lab, int hours, DateTime from, DateTime now) =>
      '$lab asks for $hours hours without food before a fasting test. Stop eating by '
      '${BookCopy.when(from.subtract(const Duration(hours: 5, minutes: 30)), now)}.';
  static String whatGoes(String lab, String doctor) =>
      'Only $lab gets these tests: their names as Dr $doctor wrote them, whose they are and when. Never your words to '
      'the doctor, your card or the doctor’s notes.';
  static String send(String lab) => 'Send to $lab';

  static const steps = ['Sent', 'Checked', 'Collected', 'At the lab', 'Signed off'];
  static const sentLine = 'The lab checks your tests in its own words. The price and the time come here.';
  static String when(DateTime day, String slot, bool home, DateTime now) =>
      '${BookCopy.day(day.add(const Duration(hours: 1)), now)}, ${slotLabel(slot)}${home ? ', at home' : ''}';
  static const cantDo = 'They can’t do this one';
  static String pay(int paise, bool home) =>
      home ? 'Pay ${rupees(paise)} when the sample is taken.' : 'Pay ${rupees(paise)} at the lab.';
  static const payLater = 'Paying in the app switches on soon.';
  static String coming(String? who) => who == null ? 'They’ll tell you who’s coming.' : '$who is collecting.';
  static const showCode = 'Show my code';
  static const whoComing = 'Who’s coming';
  static const follow = 'Follow your sample';
  static const seeReport = 'See your report';
  static const another = 'Pick another lab';
  static const cancel = 'Cancel these tests';
  static const cancelAsk = 'Cancel these tests?';
  static const cancelLine = 'The lab stops. You can send them again to any lab.';
  static const cancelYes = 'Yes, cancel';
  static const keep = 'Keep them';
  static const cancelled = 'You cancelled these tests.';
  static String declined(String lab) => 'They couldn’t take these tests';
  static String reason(String? r) => switch (r) {
    'no_test' => 'They don’t do one of these tests.',
    'no_home' => 'They can’t collect at home then.',
    'slot_full' => 'That time is full.',
    _ => 'They said why below.',
  };

  static const visitTitle = 'Who’s coming';
  static String onWay(String who, DateTime at, DateTime now) => '$who left at ${BookCopy.time(at)}';
  static String willCome(String who) => '$who comes in your window';
  static const nobodyYet = 'The lab hasn’t said who’s coming yet.';
  static const mapSoon = 'Their live location and masked calls switch on soon.';
  static const theyreHere = 'They’re here';

  static const doorTitle = 'Check their code';
  static const doorLine = 'Their phone shows the same code. Only then is the sample taken.';
  static const doorLab = 'Show this code at the lab’s counter. They type it before taking the sample.';
  static const match = 'They match';
  static const noMatch = 'They don’t match';
  static const locked = 'Too many wrong tries. Make a new code.';
  static const newCode = 'Make a new code';
  static const noTitle = 'Don’t give a sample';
  static const noLine =
      'The codes don’t match. Close the door if you’re unsure. A new code stops the old one at once; the lab’s '
      'collector sees the new one on their phone.';
  static const call112 = 'Call 112';
  static const noCode = 'There’s no code for these tests right now.';

  static const journeyTitle = 'Your sample';
  static const journeySteps = ['Collected', 'At the lab', 'Testing', 'Signed off'];
  static const fromLab = 'From the lab’s own system, as it happens.';
  static const redoTitle = 'The lab couldn’t test this sample';
  static const redoLine = 'That happens; it isn’t about you.';
  static String why(String why) => switch (why) {
    'volume' => 'There wasn’t enough in the tube.',
    'tube' => 'It was in the wrong tube.',
    'haemolysed' => 'The blood cells broke in the tube.',
    'too_old' => 'It took too long to reach the lab.',
    _ => 'The lab said why.',
  };
  static String redoFree(String lab, bool home) => home
      ? '$lab takes a new sample, free. Show the new code when they come.'
      : 'Go back to $lab for a new sample, free. Show the new code at the counter.';
  static const notYet = 'Nothing has been collected yet.';

  static const reportTitle = 'Your report';
  static const waitingTitle = 'Your report is in';
  static String looking(String doctor) => 'Dr $doctor is looking at it';
  static String signedBy(String lab, String? signer, DateTime at, DateTime now) =>
      [lab, if (signer != null) 'signed by $signer', BookCopy.when(at, now)].join(' · ');
  static const readyNow = 'Ready now';
  static String waiting(int n, String doctor) =>
      n == 1 ? '1 value waits for Dr $doctor’s note' : '$n values wait for Dr $doctor’s note';
  static String releasedBy(DateTime at, DateTime now) => 'Shown by ${BookCopy.when(at, now)}';
  static const waitLine = 'Values outside the lab’s range show with your doctor’s note, or after 24 hours.';
  static String doctorFirst(String doctor) => 'Dr $doctor sees it first';
  static String note(String doctor) => 'Dr $doctor’s note';
  static const everyValue = 'Every value, as printed';
  static const asPrinted =
      'Exactly as the lab printed them, with its own range and marks. We don’t explain or interpret reports.';
  static const meaning = 'A doctor can tell you what this means';
  static const bookDoctor = 'Book a doctor';
  static const notSigned = 'Your report comes here once the lab signs it.';
  static String testFor(String test) => test;

  static String refusal(String? w) => switch (w) {
    'already_sent' => 'These tests are already with a lab. Cancel that first.',
    'lab_paused' => 'That lab isn’t taking tests right now. Pick another.',
    'lab_unavailable' => 'That lab isn’t on ApneDoctors any more. Pick another.',
    'slot_past' => 'That time has gone. Pick a later one.',
    'field_invalid:address' => 'Write the address they should come to (10 letters or more).',
    'field_invalid:pincode' => 'A PIN code is six numbers.',
    'field_invalid:slot' => 'Pick a day within the next two weeks.',
    'no_tests' => 'There are no tests on this prescription.',
    'not_signed' => 'Your doctor hasn’t signed this yet.',
    'parent_needed' => 'A parent’s okay comes first for tests.',
    'consent_needed' => 'Agree to your rules first, in You.',
    'test_unavailable' => 'That lab doesn’t do one of these any more.',
    'too_late' => 'The sample is already taken.',
    'off' => 'Booking tests switches on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

Widget _waiting() => PorcelainCard(
  child: Skeleton(
    child: Column(children: [for (var i = 0; i < 2; i++) SkeletonRow(seed: i)]),
  ),
);

LiveLabs _labsOf(BuildContext context, LiveLabs? sample) =>
    LiveWorld.maybeOf(context)?.labs ?? sample ?? LiveLabs.sample();

/// Reads the patient's lab orders, keeping the last good read when the server can't be reached.
mixin _Reads<T extends StatefulWidget> on State<T> {
  LiveLabs? _o;
  LiveLabs get o => _o!;
  bool get started => _o != null;
  bool reading = false;
  String? failed;
  Timer? _tick;

  void startReading(LiveLabs labs, {bool repeat = true}) {
    _o = labs;
    unawaited(read());
    if (repeat) _tick = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (reading) return;
    reading = true;
    final r = await o.service.mine();
    if (!mounted) return;
    setState(() {
      reading = false;
      if (r.value case final got?) {
        o.kept = got;
        failed = null;
      } else {
        failed = r.word;
      }
    });
  }

  /// The order this screen follows: the one open, else the live one for the prescription being sent.
  LabOrderMine? get order => o.openOrder ?? o.liveForSending;

  bool get waitingFirst => !started || (o.kept == null && failed == null);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

// -------------------------------------------------------------------------------------------------------------- M6

/// M6: pick one lab for the doctor's tests, then where and when (M6-slot), and send; then that order as it moves.
class LiveBookTests extends StatefulWidget {
  const LiveBookTests({super.key, this.sample, this.slot = false});
  final LiveLabs? sample;

  /// Open on the slot step with the first lab picked (the atlas's M6-slot).
  final bool slot;

  @override
  State<LiveBookTests> createState() => _LiveBookTestsState();
}

class _LiveBookTestsState extends State<LiveBookTests> with _Reads {
  final _query = TextEditingController();
  final _address = TextEditingController();
  final _pin = TextEditingController();
  List<LabChoice>? _labs;
  String? _picked;
  bool _slotStep = false;
  bool _home = true;
  DateTime? _day;
  String? _window;
  String? _said;
  bool _busy = false;
  bool _choosing = false;
  Timer? _typing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_labsOf(context, widget.sample));
    unawaited(_search(first: widget.slot));
  }

  @override
  void dispose() {
    _typing?.cancel();
    _query.dispose();
    _address.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _search({bool first = false}) async {
    final rx = o.sending;
    final q = _query.text.trim();
    final r = await o.service.labs(prescription: rx?.id, query: q.isEmpty ? null : q);
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) {
        _labs = got;
        if (!got.any((l) => l.id == _picked)) _picked = null;
        if (first && got.isNotEmpty) {
          _picked = got.first.id;
          _slotStep = true;
          _home = got.first.homeForAll;
        }
      }
    });
  }

  LabChoice? get _lab => _labs?.where((l) => l.id == _picked).firstOrNull;

  void _next() {
    final lab = _lab;
    if (lab == null) {
      setState(() => _said = LabWords.pickFirst);
      return;
    }
    setState(() {
      _said = null;
      _slotStep = true;
      _home = lab.homeForAll;
    });
  }

  List<DateTime> get _days {
    final today = istDay(clock.now());
    return [for (var i = 0; i < 7; i++) today.add(Duration(days: i))];
  }

  Future<void> _send() async {
    final rx = o.sending;
    final lab = _lab;
    if (rx == null || lab == null || _busy) return;
    final day = _day ?? _firstFree();
    final window = _window ?? (day == null ? null : _firstWindow(day));
    if (day == null || window == null) {
      setState(() => _said = LabWords.refusal('slot_past'));
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await o.service.send(
      prescription: rx.id,
      lab: lab.id,
      how: _home && lab.homeForAll ? 'home' : 'lab',
      day: day,
      slot: window,
      address: _home ? _address.text : null,
      pincode: _home ? _pin.text : null,
    );
    if (!mounted) return;
    if (r.value case final id?) {
      o.open = id;
      _choosing = false;
      _slotStep = false;
      await read();
      if (mounted) setState(() => _busy = false);
      return;
    }
    setState(() {
      _busy = false;
      _said = LabWords.refusal(r.word);
    });
  }

  DateTime? _firstFree() {
    for (final d in _days) {
      if (_firstWindow(d) != null) return d;
    }
    return null;
  }

  String? _firstWindow(DateTime day) => labSlots.where((s) => !slotPast(day, s)).firstOrNull;

  void say(String words) => setState(() => _said = words);

  void chooseAgain() => setState(() {
    _choosing = true;
    _slotStep = false;
    o.open = null;
  });

  Future<void> _cancel(LabOrderMine order) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: LabWords.cancelAsk,
      builder: (c) => Stacked([
        const Txt.sub(LabWords.cancelLine),
        CapsuleButton(label: LabWords.cancelYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: LabWords.keep,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    final r = await o.service.cancel(order.id);
    if (!mounted) return;
    if (!r.ok) say(LabWords.refusal(r.word));
    await read();
  }

  void _open(String id) {
    o.open = order?.id ?? o.open;
    to(context, id);
  }

  @override
  Widget build(BuildContext context) {
    if (waitingFirst) {
      return DetailScaffold(title: LabWords.title, onBack: () => back(context), sections: [_waiting()]);
    }
    final shown = order;
    if (shown != null && !_choosing && (shown.status.live || o.open == shown.id)) return _orderPage(shown);
    if (_slotStep && _lab != null) return _slot(_lab!);
    return _chooser();
  }

  // ---- choose a lab
  Widget _chooser() {
    final c = Porcelain.of(context).colors;
    final rx = o.sending;
    final labs = _labs;
    if (rx == null) {
      return DetailScaffold(
        title: LabWords.title,
        onBack: () => back(context),
        hero: const Txt.sub('Open your plan from a visit to book the tests your doctor wrote.', muted: true),
      );
    }
    Widget card(LabChoice l) {
      final on = l.id == _picked;
      final more = l.does < l.tests.length;
      return PorcelainCard(
        onTap: () => setState(() {
          _picked = l.id;
          _said = null;
        }),
        color: on ? PorcelainKind.report.palette(c).fill : null,
        child: Semantics(
          selected: on,
          child: Stacked([
            Row(
              children: [
                Expanded(child: Txt.row(l.name)),
                if (on) RisoIcon(RisoGlyph.check, size: 20, color: c.mintDeep),
              ],
            ),
            Txt.sub(
              [
                ?l.city,
                if (l.nabl case final n?) LabWords.nabl(n),
                l.homeForAll ? LabWords.home : LabWords.atLab,
              ].join(' · '),
              muted: true,
            ),
            Txt.label(LabWords.does(l.does, l.tests.length)),
            for (final t in l.tests)
              Txt.sub(
                t.name == null ? LabWords.checks(t.written) : '${t.name} · ${rupees(t.pricePaise ?? 0)}',
                muted: t.name == null,
              ),
            Line2('Total', rupees(l.totalPaise), bold: true),
            if (more) const Txt.caption(LabWords.plusChecked),
          ], gap: 4),
        ),
      );
    }

    return DetailScaffold(
      title: LabWords.title,
      onBack: () => back(context),
      action: labs == null || labs.isEmpty ? null : dock(LabWords.next, _next),
      hero: Stacked([
        Txt.caption(LabWords.fromDoctor(rx.doctor, rx.forName, rx.forSelf)),
        Wrapped([for (final t in rx.tests) PzChip(t, on: true, kind: PorcelainKind.report)]),
      ], gap: 10),
      sections: [
        PzInput(
          controller: _query,
          hint: LabWords.search,
          icon: RisoGlyph.search,
          onChanged: (_) {
            _typing?.cancel();
            _typing = Timer(const Duration(milliseconds: 350), () => unawaited(_search()));
          },
        ),
        const SizedBox(height: 12),
        if (_said case final s?) ...[
          Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
          const SizedBox(height: 8),
        ],
        if (labs == null)
          _waiting()
        else if (labs.isEmpty)
          const InfoCard(title: LabWords.none, lines: [LabWords.noneLine])
        else
          Stacked([for (final l in labs) card(l)], gap: 10),
        const SizedBox(height: 12),
        const Txt.caption(LabWords.byWhat),
      ],
    );
  }

  // ---- M6-slot: where and when
  Widget _slot(LabChoice lab) {
    final c = Porcelain.of(context).colors;
    final rx = o.sending!;
    final now = clock.now();
    final day = _day ?? _firstFree();
    final window = _window ?? (day == null ? null : _firstWindow(day));
    final home = _home && lab.homeForAll;
    final notHome = lab.tests.where((t) => t.name != null && t.home == false).map((t) => t.name!).firstOrNull;
    final fasting = lab.fastingHours;
    final from = day == null || window == null ? null : fastFrom(day, window, fasting);
    return FlowStepScaffold(
      question: home ? LabWords.slotQuestionHome : LabWords.slotQuestionLab,
      line: [
        lab.name,
        home ? LabWords.home : LabWords.atLab,
        LabWords.total(lab.totalPaise, lab.does < lab.tests.length),
      ].join(' · '),
      onBack: () => setState(() => _slotStep = false),
      body: Stacked([
        const Txt.label(LabWords.how),
        Wrapped([
          if (lab.homeForAll)
            PzChip(LabWords.home, on: home, kind: PorcelainKind.report, onTap: () => setState(() => _home = true)),
          PzChip(LabWords.atLab, on: !home, kind: PorcelainKind.report, onTap: () => setState(() => _home = false)),
        ]),
        if (!lab.homeForAll && notHome != null) Txt.caption(LabWords.notHome(notHome)),
        const Txt.label(LabWords.day),
        Wrapped([
          for (final d in _days)
            if (_firstWindow(d) != null)
              PzChip(
                BookCopy.day(d.add(const Duration(hours: 1)), now),
                on: d == day,
                kind: PorcelainKind.report,
                onTap: () => setState(() {
                  _day = d;
                  if (_window != null && slotPast(d, _window!)) _window = null;
                }),
              ),
        ]),
        const Txt.label(LabWords.window),
        Wrapped([
          for (final s in labSlots)
            if (day != null && !slotPast(day, s))
              PzChip(
                slotLabel(s),
                on: s == window,
                kind: PorcelainKind.report,
                onTap: () => setState(() => _window = s),
              ),
        ]),
        if (home) ...[
          const Txt.label(LabWords.address),
          PzInput(controller: _address, hint: LabWords.addressHint, lines: 2),
          const Txt.label(LabWords.pincode),
          PzInput(controller: _pin, hint: '380009', keyboardType: TextInputType.number),
        ],
        if (from != null) InfoCard(title: 'Fasting', lines: [LabWords.fast(lab.name, fasting, from, now)]),
        Txt.caption(LabWords.whatGoes(lab.name, rx.doctor)),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ], gap: 10),
      action: dock(LabWords.send(lab.name), () => unawaited(_send()), busy: _busy),
    );
  }

  // ---- the order as it moves
  int _step(LabOrderMine o) => switch (o.status) {
    LabStatus.sent => 0,
    LabStatus.accepted || LabStatus.recollect => 1,
    LabStatus.collected => 2,
    LabStatus.received || LabStatus.testing => 3,
    LabStatus.signed => 5,
    _ => 0,
  };

  Widget _orderPage(LabOrderMine order) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final Widget? action = switch (order.status) {
      LabStatus.accepted when order.atHome => dock(LabWords.whoComing, () => _open('M7')),
      LabStatus.accepted => dock(LabWords.showCode, () => _open('DOOR')),
      LabStatus.recollect => dock(LabWords.follow, () => _open('JOURNEY')),
      LabStatus.collected || LabStatus.received || LabStatus.testing => dock(LabWords.follow, () => _open('JOURNEY')),
      LabStatus.signed => dock(LabWords.seeReport, () => _open('REPORT')),
      LabStatus.declined || LabStatus.cancelled => dock(LabWords.another, chooseAgain),
      _ => null,
    };
    final checked = order.status != LabStatus.sent && order.status != LabStatus.declined;
    return DetailScaffold(
      title: order.lab.name,
      onBack: () => back(context),
      action: action,
      hero: Stacked([
        KindPill(label: 'Tests', palette: PorcelainKind.report.palette(c)),
        Txt.title(switch (order.status) {
          LabStatus.declined => LabWords.declined(order.lab.name),
          LabStatus.cancelled => LabWords.cancelled,
          LabStatus.sent => 'Sent for checking',
          _ => LabWords.when(order.day, order.slot, order.atHome, now),
        }),
        Txt.sub(
          [
            order.forName,
            if (order.doctor case final d?) 'from Dr $d',
            if (order.lab.nabl case final n?) LabWords.nabl(n),
          ].join(' · '),
          muted: true,
        ),
      ], gap: 6),
      sections: [
        if (failed != null && o.kept != null) const Txt.caption('Can’t reach ApneDoctors. Showing what was read last.'),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        if (order.status.live) StatusLine(steps: [for (final s in LabWords.steps) (s, null)], current: _step(order)),
        if (order.status == LabStatus.sent) const Txt.sub(LabWords.sentLine, muted: true),
        if (order.status == LabStatus.declined)
          InfoCard(title: LabWords.reason(order.declinedReason), lines: [?order.declinedWords]),
        Section(
          'Tests',
          child: ListCard(
            children: [
              for (final l in order.lines)
                kindRow(
                  l.title,
                  sub: l.canDo == false
                      ? LabWords.cantDo
                      : l.canDo == null
                      ? LabWords.checks(l.written ?? l.title)
                      : [
                          if (l.written != null && testKey(l.written!) != testKey(l.title)) '“${l.written}”',
                          if (checked) rupees(l.pricePaise ?? 0),
                        ].join(' · '),
                  glyph: RisoGlyph.tube,
                  kind: PorcelainKind.report,
                ),
            ],
          ),
        ),
        if (checked && order.status.beforeSample) ...[
          Txt.sub(LabWords.pay(order.totalPaise, order.atHome)),
          const Txt.caption(LabWords.payLater),
          if (order.atHome) Txt.sub(LabWords.coming(order.collector), muted: true),
          if (order.fastingHours > 0)
            if (fastFrom(order.day, order.slot, order.fastingHours) case final f?)
              InfoCard(title: 'Fasting', lines: [LabWords.fast(order.lab.name, order.fastingHours, f, now)]),
        ],
        if (order.status.beforeSample && order.status != LabStatus.recollect)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(label: LabWords.cancel, tone: CapsuleTone.white, onPressed: () => _cancel(order)),
          ),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- M7

/// M7: who's coming, and when; their live map and masked calls switch on soon.
class LiveLabVisit extends StatefulWidget {
  const LiveLabVisit({super.key, this.sample});
  final LiveLabs? sample;

  @override
  State<LiveLabVisit> createState() => _LiveLabVisitState();
}

class _LiveLabVisitState extends State<LiveLabVisit> with _Reads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) startReading(_labsOf(context, widget.sample));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final order = this.order;
    if (waitingFirst || order == null) {
      return DetailScaffold(
        title: LabWords.visitTitle,
        onBack: () => back(context),
        sections: [if (waitingFirst) _waiting() else const Txt.sub(LabWords.noCode)],
      );
    }
    final who = order.collector;
    return DetailScaffold(
      title: LabWords.visitTitle,
      onBack: () => back(context),
      action: order.status.beforeSample && order.code != null
          ? dock(LabWords.theyreHere, () {
              o.open = order.id;
              to(context, 'DOOR');
            })
          : null,
      hero: Stacked([
        if (who != null)
          Row(
            children: [
              Initial(who, kind: PorcelainKind.report, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Stacked([
                  Txt.row(who),
                  Row(
                    children: [
                      RisoIcon(RisoGlyph.check, size: 16, color: c.mintDeep),
                      const SizedBox(width: 6),
                      Expanded(child: Txt.label('${order.lab.name}’s team', muted: true)),
                    ],
                  ),
                ], gap: 2),
              ),
            ],
          )
        else
          const Txt.row(LabWords.nobodyYet),
        if (who != null)
          Row(
            children: [
              if (order.onWayAt != null) ...[const LiveDot(), const SizedBox(width: 8)],
              Expanded(
                child: Txt.title(
                  order.onWayAt != null ? LabWords.onWay(who, order.onWayAt!, now) : LabWords.willCome(who),
                ),
              ),
            ],
          ),
        Txt.sub(LabWords.when(order.day, order.slot, true, now), muted: true),
        const Txt.caption(LabWords.mapSoon),
      ], gap: 10),
      sections: [if (order.address case final a?) Section('Where', child: PorcelainCard(child: Txt.sub(a)))],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ DOOR

/// DOOR: the same code on both phones; only then is the sample taken. DOOR-no: don't give a sample, a new code.
class LiveLabDoor extends StatefulWidget {
  const LiveLabDoor({super.key, this.sample, this.mismatch = false});
  final LiveLabs? sample;
  final bool mismatch;

  @override
  State<LiveLabDoor> createState() => _LiveLabDoorState();
}

class _LiveLabDoorState extends State<LiveLabDoor> with _Reads {
  late bool _no = widget.mismatch;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) startReading(_labsOf(context, widget.sample));
  }

  Future<void> _newCode(LabOrderMine order) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await o.service.newCode(order.id);
    if (!mounted) return;
    await read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = r.ok ? null : LabWords.refusal(r.word);
      if (r.ok) _no = false;
    });
  }

  void _dial112() => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: '112')));

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final order = this.order;
    final code = order?.code;
    if (waitingFirst || order == null || code == null) {
      return DetailScaffold(
        title: LabWords.doorTitle,
        onBack: () => back(context),
        sections: [if (waitingFirst) _waiting() else const Txt.sub(LabWords.noCode)],
      );
    }
    if (_no) {
      return FullMoment(
        ground: c.sosSoft,
        hero: ACircle(size: 120, child: RisoIcon(RisoGlyph.lock, size: 52, color: c.sos)),
        title: LabWords.noTitle,
        line: LabWords.noLine,
        actions: [
          if (_said case final s?) Txt.sub(s, color: c.warningDeep),
          CapsuleButton(
            label: LabWords.newCode,
            onPressed: () => unawaited(_newCode(order)),
            busy: _busy,
            expand: true,
          ),
          CapsuleButton(label: LabWords.call112, tone: CapsuleTone.sos, onPressed: _dial112, expand: true),
        ],
        onClose: () => back(context),
      );
    }
    return FullMoment(
      hero: PorcelainCard(
        hero: true,
        child: Stacked([
          const Txt.caption('Your code', center: true),
          Semantics(
            label: 'Your code: ${code.split('').join(' ')}',
            excludeSemantics: true,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  codeShown(code),
                  style: PorcelainText.display.copyWith(
                    color: order.codeLocked ? c.muted : c.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    letterSpacing: 4,
                    decoration: order.codeLocked ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ),
          ),
          if (order.codeLocked) Txt.sub(LabWords.locked, color: c.warningDeep),
        ], gap: 6),
      ),
      title: LabWords.doorTitle,
      line: order.atHome ? LabWords.doorLine : LabWords.doorLab,
      actions: [
        if (_said case final s?) Txt.sub(s, color: c.warningDeep),
        if (order.codeLocked)
          CapsuleButton(label: LabWords.newCode, onPressed: () => unawaited(_newCode(order)), busy: _busy, expand: true)
        else if (order.atHome) ...[
          CapsuleButton(label: LabWords.match, icon: RisoGlyph.check, onPressed: () => back(context), expand: true),
          CapsuleButton(
            label: LabWords.noMatch,
            tone: CapsuleTone.white,
            onPressed: () => setState(() => _no = true),
            expand: true,
          ),
        ],
      ],
      onClose: () => back(context),
    );
  }
}

// --------------------------------------------------------------------------------------------------------- JOURNEY

/// JOURNEY: Collected → At the lab → Testing → Signed off, each with its time; JOURNEY-redo: why, and a free new sample.
class LiveLabJourney extends StatefulWidget {
  const LiveLabJourney({super.key, this.sample});
  final LiveLabs? sample;

  @override
  State<LiveLabJourney> createState() => _LiveLabJourneyState();
}

class _LiveLabJourneyState extends State<LiveLabJourney> with _Reads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) startReading(_labsOf(context, widget.sample));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final order = this.order;
    if (waitingFirst || order == null) {
      return DetailScaffold(
        title: LabWords.journeyTitle,
        onBack: () => back(context),
        sections: [if (waitingFirst) _waiting() else const Txt.sub(LabWords.notYet)],
      );
    }
    String? at(DateTime? t) => t == null ? null : BookCopy.when(t, now);
    final steps = order.journey;
    final current = order.signedAt != null ? 4 : steps.indexWhere((s) => s.at == null).clamp(0, 3);
    final redo = order.status == LabStatus.recollect;
    return DetailScaffold(
      title: LabWords.journeyTitle,
      onBack: () => back(context),
      action: switch (order.status) {
        LabStatus.signed => dock(LabWords.seeReport, () {
          o.open = order.id;
          to(context, 'REPORT');
        }),
        LabStatus.recollect when order.code != null => dock(LabWords.showCode, () {
          o.open = order.id;
          to(context, 'DOOR');
        }),
        _ => null,
      },
      hero: Stacked([
        KindPill(label: 'Tests', palette: PorcelainKind.report.palette(c)),
        Txt.title(
          redo ? LabWords.redoTitle : [for (final l in order.lines.where((l) => l.canDo == true)) l.title].join(', '),
        ),
        Txt.sub(redo ? LabWords.redoLine : order.lab.name, muted: true),
      ], gap: 6),
      sections: [
        if (redo)
          StatusLine(steps: [(LabWords.journeySteps[0], at(order.collectedAt)), ('Not tested', null)], current: 1)
        else if (order.collectedAt == null)
          const Txt.sub(LabWords.notYet)
        else
          StatusLine(steps: [for (final s in steps) (s.step, at(s.at))], current: current),
        const SizedBox(height: 14),
        if (redo) ...[
          for (final r in order.rejected) InfoCard(title: '${r.tube}: ${LabWords.why(r.why)}', lines: [?r.words]),
          const SizedBox(height: 10),
          Txt.sub(LabWords.redoFree(order.lab.name, order.atHome)),
        ] else
          const Txt.caption(LabWords.fromLab),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------- REPORT, R16, R17

/// REPORT, R16, R17: the values the release rule lets through, exactly as printed; how many wait and until when; the
/// doctor's note at the top. Booked without a doctor: every value at once, with "A doctor can tell you what this means".
class LiveLabReport extends StatefulWidget {
  const LiveLabReport({super.key, this.sample});
  final LiveLabs? sample;

  @override
  State<LiveLabReport> createState() => _LiveLabReportState();
}

class _LiveLabReportState extends State<LiveLabReport> with _Reads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) startReading(_labsOf(context, widget.sample));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final order = this.order;
    if (waitingFirst || order == null || order.status != LabStatus.signed) {
      return DetailScaffold(
        title: LabWords.reportTitle,
        onBack: () => back(context),
        sections: [if (waitingFirst) _waiting() else const Txt.sub(LabWords.notSigned)],
      );
    }
    final doctor = order.doctor ?? '';
    final values = [
      for (final r in order.results)
        LabValue(
          r.name,
          [r.value, ?r.unit].join(' '),
          range: r.range,
          mark: (r.flag ?? '').trim().isEmpty ? null : r.flag!.trim(),
        ),
    ];
    final waiting = order.waiting > 0;
    final noted = order.note != null;
    return DetailScaffold(
      title: waiting ? LabWords.waitingTitle : LabWords.reportTitle,
      onBack: () => back(context),
      hero: noted
          ? Stacked([
              Txt.caption(LabWords.note(doctor)),
              Txt.title('“${order.note}”'),
              Txt.sub(['Dr $doctor', if (order.notedAt case final t?) BookCopy.when(t, now)].join(' · '), muted: true),
            ], gap: 6)
          : Stacked([
              KindPill(label: 'Report', palette: PorcelainKind.report.palette(c)),
              Txt.title(waiting ? LabWords.looking(doctor) : [for (final l in order.lines) l.title].join(', ')),
              Txt.sub(LabWords.signedBy(order.lab.name, order.signer, order.signedAt!, now), muted: true),
              if (waiting)
                Align(
                  alignment: Alignment.centerLeft,
                  child: StatePill(
                    order.releaseAt != null && order.releaseAt!.isAfter(now)
                        ? LabWords.releasedBy(order.releaseAt!, now)
                        : LabWords.doctorFirst(doctor),
                    tone: Tone.waiting,
                  ),
                ),
            ], gap: 8),
      sections: [
        if (values.isNotEmpty) Section(noted ? LabWords.everyValue : LabWords.readyNow, child: ValueCard(values)),
        if (waiting) Section(LabWords.waiting(order.waiting, doctor), child: const Txt.caption(LabWords.waitLine)),
        const Txt.caption(LabWords.asPrinted),
        if (labReportDoc(order) case final d?)
          CapsuleButton(
            label: PaperWords.shareAsPdf,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => unawaited(LiveWorld.read(context)?.save(SharePdf(d))),
          ),
        if (order.self) ...[
          const SizedBox(height: 14),
          InfoCard(
            title: LabWords.meaning,
            lines: const [],
            footer: CapsuleButton(label: LabWords.bookDoctor, onPressed: () => to(context, 'F3')),
          ),
        ],
      ],
    );
  }
}

/// A signed lab report as a PDF made on the phone: every value released to you, exactly as printed with the lab's own
/// range and mark, the doctor's note if there is one, and who signed it. Values still with the doctor first are said,
/// never guessed (PDF-12). Null until it's signed.
PaperDoc? labReportDoc(LabOrderMine o, {DateTime? now}) {
  final at = o.signedAt;
  if (at == null || o.status != LabStatus.signed) return null;
  final made = now ?? clock.now();
  final doctor = o.doctor ?? '';
  return PaperDoc(
    kind: 'Lab report',
    tone: PaperTone.report,
    issuer: o.lab.name,
    issuerLines: [?o.lab.city, if (o.lab.nabl case final n?) '${LabWords.nabl(n)}, as the lab states'],
    reference: [for (final l in o.lines) l.title].join(', '),
    about: [
      ('For', o.forName),
      if (o.collectedAt case final c?) ('Collected', '${paperDay(c)}, ${BookCopy.time(c)}'),
      ('Signed', '${paperDay(at)}, ${BookCopy.time(at)}'),
      if (doctor.isNotEmpty) ('Asked for by', paperDoctor(doctor)),
    ],
    stamp: o.waiting > 0
        ? '${LabWords.waiting(o.waiting, doctor)}. They’re on your report once they’re shown to you.'
        : null,
    blocks: [
      const PaperHeading(LabWords.everyValue),
      PaperValues([
        for (final r in o.results)
          PaperValue(
            r.name,
            [r.value, ?r.unit].join(' '),
            range: r.range,
            mark: (r.flag ?? '').trim().isEmpty ? null : r.flag!.trim(),
          ),
      ]),
      if (o.note case final n?) ...[
        PaperHeading(LabWords.note(doctor)),
        PaperText('“$n”'),
        if (o.notedAt case final t?) PaperText('${paperDay(t)}, ${BookCopy.time(t)}', muted: true),
      ],
    ],
    sign: PaperSign(
      label: 'Signed by the lab',
      name: o.signer ?? o.lab.name,
      lines: [o.lab.name],
      at: '${paperWhen(at)} India time',
    ),
    small: const [LabWords.asPrinted],
    madeAt: made,
    fileName: paperFileName(['lab report', o.lab.name], made),
    title: 'Lab report from ${o.lab.name}',
  );
}
