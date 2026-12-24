// Care at home (plan "Partners": HC1 and HC2 seen from the patient). In the real app every screen here runs on
// `20261224190000_home_care` (deployed 2026-12-24, HC-01–HC-10): the patient asks the one agency they choose (by name,
// never by who pays) for one of its services, on a day and a two-hour window, at the address they type, a woman nurse if
// they want one, in their own words; what their doctor wrote goes only if they turn it on. A person at the agency places
// the visit with a nurse; the patient sees her first name and a one-time code to show at the door; the note she signs
// arrives here exactly as she wrote it. In the atlas Priya's visit with CareNest Home Nursing lives in memory.
//
// We copy, never interpret: the nurse's numbers and words as she wrote them, no verdicts. Paying happens at the door.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/partners/homecare.dart';
import '../../features/partners/orders.dart' show rupees;
import '../atlas.dart';
import '../kit.dart';

const _part = 'Care at home';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// HCARE and HCARE-mine, in the atlas with Priya's visit in each state.
final List<ScreenEntry> homeCarePatientScreens = [
  _e('HCARE', 'Ask for care at home', (c) => LiveAskCare(sample: LiveHomeCare.sample())),
  _e('HCARE-when', 'Care at home: when and where', (c) => LiveAskCare(sample: LiveHomeCare.sample(), when: true)),
  _e(
    'HCARE-mine',
    'Your visit, asked for',
    (c) => LiveCareVisitPage(sample: LiveHomeCare.sample(status: CareStatus.requested)),
  ),
  _e('HCARE-code', 'Your visit, confirmed: the code', (c) {
    return LiveCareVisitPage(sample: LiveHomeCare.sample(status: CareStatus.confirmed));
  }),
  _e(
    'HCARE-way',
    'Your nurse is on the way',
    (c) => LiveCareVisitPage(sample: LiveHomeCare.sample(status: CareStatus.onWay)),
  ),
  _e(
    'HCARE-done',
    'Your visit, with her note',
    (c) => LiveCareVisitPage(sample: LiveHomeCare.sample(status: CareStatus.done)),
  ),
  _e('HCARE-declined', 'Your visit, declined', (c) {
    return LiveCareVisitPage(sample: LiveHomeCare.sample(status: CareStatus.declined));
  }),
];

abstract final class CareCopy {
  static const title = 'Care at home';
  static const lead = 'A nurse or a physiotherapist from an agency, at your home. Pick the agency, then what and when.';
  static const search = 'Agency, city or what you need';
  static const byName = 'By name. Never by who pays.';
  static const none = 'No home care agency takes visits through ApneDoctors here yet.';
  static const noneLine = 'You can still call any agency yourself.';
  static String hasWoman(bool w) => w ? 'Has a woman nurse' : 'No woman nurse yet';
  static const next = 'Next';
  static const pickFirst = 'Pick an agency first.';
  static const what = 'What you need';
  static String service(CareService s) => '${s.name} · ${rupees(s.pricePaise)} · ${s.minutes} min';
  static const day = 'Day';
  static const window = 'Window';
  static const noWindow = 'Every window has passed today. Pick another day.';
  static const address = 'Your address';
  static const addressHint = 'House, street, area';
  static const pincode = 'PIN code';
  static const woman = 'A woman nurse';
  static const womanLine = 'Only a woman nurse is sent. If none is free then, the agency tells you.';
  static const words = 'Anything they should know (optional)';
  static const wordsHint = 'In your words';
  static String doctor(String doctor) => 'What Dr $doctor wrote';
  static String doctorLine(List<String> advice) => advice.join(' · ');
  static const doctorOff = 'Off unless you turn it on. Only the agency’s owner and your nurse see it.';
  static String whatGoes(String agency) =>
      'Only $agency gets this: what you need, when, your address and PIN code, your words above, and your doctor’s '
      'lines only if turned on. Never your card or your records.';
  static String ask(String agency) => 'Ask $agency';
  static const pay = 'Pay at the door. Paying in the app switches on soon.';

  static const yours = 'Your visits';
  static String state(CareStatus s) => switch (s) {
    CareStatus.requested => 'Asked',
    CareStatus.confirmed => 'Confirmed',
    CareStatus.onWay => 'On the way',
    CareStatus.arrived => 'There now',
    CareStatus.done => 'Done',
    CareStatus.declined => 'Declined',
    CareStatus.cancelled => 'Cancelled',
    CareStatus.missed => 'Didn’t happen',
  };
  static const steps = ['Asked', 'Confirmed', 'On the way', 'There', 'Done'];
  static String when(MyCareVisit v, DateTime now) =>
      '${BookCopy.day(v.day.add(const Duration(hours: 1)), now)}, ${slotLabel(v.slot)}';
  static String where(MyCareVisit v) => '${v.agency} · ${rupees(v.pricePaise)}';
  static const asked = 'A person at the agency picks who goes. You’ll see her name and your code here.';
  static String going(String? nurse) => '${nurse ?? 'Your nurse'} is coming';
  static String onWay(String? nurse) => '${nurse ?? 'Your nurse'} is on the way';
  static const yourCode = 'Your code';
  static String codeLine(String? nurse) =>
      'Show it to ${nurse ?? 'the nurse'} at the door; she types it. Don’t let anyone in who doesn’t know it.';
  static const unsafe = 'Someone at the door you don’t expect? Call 112.';
  static const locked = 'Five wrong tries locked the code. Make a new one and show her that.';
  static const newCode = 'Make a new code';
  static const there = 'She’s with you now. Her note comes here once she signs it.';
  static String declined(String? why) => why == null ? 'The agency couldn’t take this visit.' : 'The agency said: $why';
  static const askAgain = 'Ask again';
  static const cancelled = 'You cancelled this visit.';
  static const missed = 'This visit didn’t happen. Ask again when you can.';
  static const cancel = 'Cancel this visit';
  static const cancelAsk = 'Cancel this visit?';
  static const cancelLine = 'The agency is told. You can ask again, here or anywhere.';
  static const cancelYes = 'Yes, cancel';
  static const keep = 'Keep it';
  static const yourWords = 'What you told them';
  static const note = 'Her note';
  static const vitals = 'What she measured';
  static const care = 'Care she gave';
  static const notes = 'Anything else';
  static String signedBy(VisitNote n, DateTime now) => [
    if (n.signer case final s?) 'Signed by $s',
    ?n.signerRegistration,
    if (n.signedAt case final t?) BookCopy.when(t, now),
  ].join(' · ');
  static const asWritten = 'These are her own words and numbers. We don’t explain or judge them.';
  static const askDoctor = 'A doctor can tell you what this means';
  static const cantReach = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notFound = 'This visit isn’t here any more.';

  static String refusal(String? w) => switch (w) {
    'consent_needed' => 'Agree to your rules for care first (You → Your rules).',
    'parent_needed' => 'A parent’s okay comes first for this.',
    'agency_unavailable' => 'This agency can’t take visits right now. Pick another.',
    'agency_paused' => 'This agency has paused new visits. Pick another.',
    'slot_past' => 'That window has passed. Pick a later one.',
    'already_requested' => 'You’ve already asked for this then. Cancel it first to ask again.',
    'field_invalid:address' => 'Type your address: house, street and area.',
    'field_invalid:pincode' => 'Type your 6-digit PIN code.',
    'field_invalid:words' => 'Keep your words under 300 letters.',
    'field_invalid:slot' => 'Pick a day in the next two weeks and a window.',
    'not_signed' => 'Your doctor hasn’t signed this prescription yet.',
    'too_late' => 'It’s too late to change this one.',
    'off' => 'Care at home switches on soon.',
    _ => 'That didn’t go through. Check your connection and try again.',
  };
}

LiveHomeCare _careOf(BuildContext context, LiveHomeCare? sample) =>
    LiveWorld.maybeOf(context)?.homeCare ?? sample ?? LiveHomeCare.sample();

/// Reads the patient's visits, keeping the last good read when the server can't be reached.
mixin _Reads<T extends StatefulWidget> on State<T> {
  LiveHomeCare? _o;
  LiveHomeCare get o => _o!;
  bool get started => _o != null;
  bool reading = false;
  String? failed;
  Timer? _tick;

  void startReading(LiveHomeCare s, {bool repeat = true}) {
    _o = s;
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

  bool get waitingFirst => !started || (o.kept == null && failed == null);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------------------------------------------- HCARE

/// HCARE: pick one agency, then what you need, a day and a window, your address, a woman nurse if you want one, your
/// words, and your doctor's lines only if you turn them on; ask, and the visit opens as it moves (HCARE-mine).
class LiveAskCare extends StatefulWidget {
  const LiveAskCare({super.key, this.sample, this.when = false});
  final LiveHomeCare? sample;

  /// Open on the second step with the first agency picked (the atlas's HCARE-when).
  final bool when;

  @override
  State<LiveAskCare> createState() => _LiveAskCareState();
}

class _LiveAskCareState extends State<LiveAskCare> with _Reads {
  final _query = TextEditingController();
  final _address = TextEditingController();
  final _pin = TextEditingController();
  final _words = TextEditingController();
  List<CareAgency>? _agencies;
  String? _searchFailed;
  String? _picked;
  bool _second = false;
  String? _service;
  DateTime? _day;
  String? _slot;
  bool _woman = false;
  bool _withDoctor = false;
  String? _said;
  bool _busy = false;
  Timer? _typing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_careOf(context, widget.sample), repeat: false);
    unawaited(_search(first: widget.when));
  }

  @override
  void dispose() {
    _typing?.cancel();
    for (final c in [_query, _address, _pin, _words]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _search({bool first = false}) async {
    final q = _query.text.trim();
    final r = await o.service.agencies(q.isEmpty ? null : q);
    if (!mounted) return;
    setState(() {
      _searchFailed = r.word;
      if (r.value case final got?) {
        _agencies = got;
        if (!got.any((a) => a.id == _picked)) _picked = null;
      }
    });
    if (first && (_agencies?.isNotEmpty ?? false)) {
      _picked = _agencies!.first.id;
      _toSecond();
    }
  }

  CareAgency? get _agency => _agencies?.where((a) => a.id == _picked).firstOrNull;

  /// The first window of [day] that hasn't passed.
  String? _firstWindow(DateTime day) => labSlots.where((s) => !slotPast(day, s)).firstOrNull;

  void _toSecond() {
    final a = _agency;
    if (a == null) {
      setState(() => _said = CareCopy.pickFirst);
      return;
    }
    final today = istDay(clock.now());
    setState(() {
      _second = true;
      _said = null;
      _service ??= a.services.firstOrNull?.id;
      _day ??= _firstWindow(today) == null ? today.add(const Duration(days: 1)) : today;
      _slot ??= _firstWindow(_day!);
    });
  }

  Future<void> _ask() async {
    final a = _agency, service = _service, day = _day, slot = _slot;
    if (a == null || service == null || day == null || _busy) return;
    if (slot == null) {
      setState(() => _said = CareCopy.noWindow);
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final words = _words.text.trim();
    final r = await o.service.ask(
      CareAsk(
        service: service,
        day: day,
        slot: slot,
        address: _address.text,
        pincode: _pin.text,
        wantsWoman: _woman,
        words: words.isEmpty ? null : words,
        prescription: _withDoctor ? o.sending?.id : null,
      ),
    );
    if (!mounted) return;
    if (r.value case final id?) {
      o.open = id;
      await read();
      if (!mounted) return;
      setState(() => _busy = false);
      to(context, 'HCARE-mine');
      return;
    }
    setState(() {
      _busy = false;
      _said = CareCopy.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final agencies = _agencies;
    final rx = started ? o.sending : null;
    if (!_second) {
      return DetailScaffold(
        title: CareCopy.title,
        onBack: () => back(context),
        action: agencies == null || agencies.isEmpty ? null : dock(CareCopy.next, _toSecond),
        hero: Stacked([
          const Txt.sub(CareCopy.lead, muted: true),
          PzInput(
            controller: _query,
            hint: CareCopy.search,
            icon: RisoGlyph.search,
            onChanged: (_) {
              _typing?.cancel();
              _typing = Timer(const Duration(milliseconds: 350), () => unawaited(_search()));
            },
          ),
        ], gap: 10),
        sections: [
          if (o.kept case final mine? when mine.isNotEmpty)
            Section(
              CareCopy.yours,
              child: ListCard(
                children: [
                  for (final v in mine.take(5))
                    ListRow(
                      title: v.name,
                      subtitle: '${CareCopy.when(v, now)} · ${v.agency}',
                      leading: const IconCircle(glyph: RisoGlyph.heart, kind: PorcelainKind.fam),
                      below: StatePill(CareCopy.state(v.status), tone: v.status.live ? Tone.now : Tone.info),
                      onTap: () {
                        o.open = v.id;
                        to(context, 'HCARE-mine');
                      },
                    ),
                ],
              ),
            ),
          if (agencies == null && _searchFailed == null)
            const Skeleton(child: SkeletonBlock(height: 160))
          else if (agencies == null)
            Stacked([
              Txt.sub(_searchFailed == 'off' ? CareCopy.refusal('off') : CareCopy.neverRead, muted: true),
              if (_searchFailed != 'off')
                CapsuleButton(label: CareCopy.tryAgain, tone: CapsuleTone.white, onPressed: () => _search()),
            ])
          else if (agencies.isEmpty)
            const Stacked([Txt.title(CareCopy.none), Txt.sub(CareCopy.noneLine, muted: true)], gap: 4)
          else ...[
            const Txt.caption(CareCopy.byName),
            ListCard(
              children: [
                for (final a in agencies)
                  ListRow(
                    title: a.name,
                    subtitle: [
                      [for (final s in a.services) s.name].join(', '),
                      ?a.city,
                    ].join(' · '),
                    leading: const IconCircle(glyph: RisoGlyph.heart, kind: PorcelainKind.fam),
                    trailing: a.id == _picked ? StatePill('Picked', tone: Tone.done) : null,
                    below: Txt.caption(CareCopy.hasWoman(a.womanNurse)),
                    onTap: () => setState(() {
                      _picked = a.id;
                      _said = null;
                    }),
                  ),
              ],
            ),
          ],
          if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        ],
      );
    }
    final a = _agency;
    final today = istDay(now);
    final windows = _day == null
        ? const <String>[]
        : [
            for (final s in labSlots)
              if (!slotPast(_day!, s)) s,
          ];
    return DetailScaffold(
      title: a?.name ?? CareCopy.title,
      onBack: () => setState(() => _second = false),
      action: a == null ? null : dock(CareCopy.ask(a.name), () => unawaited(_ask()), busy: _busy),
      sections: [
        if (a != null) ...[
          const Txt.label(CareCopy.what),
          Wrapped([
            for (final s in a.services)
              PzChip(
                CareCopy.service(s),
                on: s.id == _service,
                kind: PorcelainKind.fam,
                onTap: () => setState(() => _service = s.id),
              ),
          ]),
          const Txt.label(CareCopy.day),
          Wrapped([
            for (var i = 0; i < 7; i++)
              PzChip(
                BookCopy.day(today.add(Duration(days: i, hours: 1)), now),
                on: today.add(Duration(days: i)) == _day,
                kind: PorcelainKind.fam,
                onTap: () => setState(() {
                  _day = today.add(Duration(days: i));
                  _slot = _firstWindow(_day!);
                }),
              ),
          ]),
          const Txt.label(CareCopy.window),
          if (windows.isEmpty)
            const Txt.sub(CareCopy.noWindow, muted: true)
          else
            Wrapped([
              for (final s in windows)
                PzChip(slotLabel(s), on: s == _slot, kind: PorcelainKind.fam, onTap: () => setState(() => _slot = s)),
            ]),
          const Txt.label(CareCopy.address),
          PzInput(
            controller: _address,
            hint: CareCopy.addressHint,
            lines: 2,
            keyboardType: TextInputType.streetAddress,
          ),
          const Txt.label(CareCopy.pincode),
          PzInput(controller: _pin, keyboardType: TextInputType.number),
          ToggleRow(CareCopy.woman, on: _woman, kind: PorcelainKind.fam, onChanged: (v) => setState(() => _woman = v)),
          const Txt.caption(CareCopy.womanLine),
          const Txt.label(CareCopy.words),
          PzInput(controller: _words, hint: CareCopy.wordsHint, lines: 2),
          if (rx != null) ...[
            ToggleRow(
              CareCopy.doctor(rx.doctor),
              on: _withDoctor,
              kind: PorcelainKind.fam,
              onChanged: (v) => setState(() => _withDoctor = v),
            ),
            if (rx.advice.isNotEmpty) Txt.caption(CareCopy.doctorLine(rx.advice)),
            const Txt.caption(CareCopy.doctorOff),
          ],
          Txt.caption(CareCopy.whatGoes(a.name)),
          const Txt.caption(CareCopy.pay),
        ],
        // last, just above the docked button
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- HCARE-mine

/// HCARE-mine: one visit as it moves: asked (a person picks who goes), confirmed (her first name and the code to show at
/// the door), on the way, there, done (her signed note exactly as written); declined with the agency's reason; cancel
/// before she leaves.
class LiveCareVisitPage extends StatefulWidget {
  const LiveCareVisitPage({super.key, this.sample});
  final LiveHomeCare? sample;

  @override
  State<LiveCareVisitPage> createState() => _LiveCareVisitPageState();
}

class _LiveCareVisitPageState extends State<LiveCareVisitPage> with _Reads {
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_careOf(context, widget.sample));
  }

  Future<void> _cancel(MyCareVisit v) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: CareCopy.cancelAsk,
      builder: (c) => Stacked([
        const Txt.sub(CareCopy.cancelLine, muted: true),
        CapsuleButton(label: CareCopy.cancelYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: CareCopy.keep,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    await _run(() => o.service.cancel(v.id));
  }

  Future<void> _run(Future<MAnswer<Object?>> Function() call) async {
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await call();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = CareCopy.refusal(r.word);
    });
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final v = started ? o.openVisit : null;
    if (v == null) {
      return DetailScaffold(
        title: CareCopy.title,
        onBack: () => back(context),
        sections: [
          if (waitingFirst)
            const Skeleton(child: SkeletonBlock(height: 160))
          else if (o.kept == null)
            Stacked([
              const Txt.sub(CareCopy.neverRead, muted: true),
              CapsuleButton(label: CareCopy.tryAgain, tone: CapsuleTone.white, onPressed: read),
            ])
          else
            const Txt.sub(CareCopy.notFound, muted: true),
        ],
      );
    }
    final step = switch (v.status) {
      CareStatus.requested => 0,
      CareStatus.confirmed => 1,
      CareStatus.onWay => 2,
      CareStatus.arrived => 3,
      CareStatus.done => 4,
      _ => -1,
    };
    final n = v.note;
    return DetailScaffold(
      title: v.name,
      onBack: () => back(context),
      hero: Stacked([
        KindPill(label: CareCopy.title, palette: PorcelainKind.fam.palette(c)),
        Txt.title(CareCopy.when(v, now)),
        Txt.sub(CareCopy.where(v), muted: true),
      ], gap: 6),
      sections: [
        if (failed != null) const Txt.sub(CareCopy.cantReach, muted: true),
        if (step >= 0)
          StatusLine(steps: [for (final x in CareCopy.steps) (x, null)], current: step)
        else
          Txt.sub(switch (v.status) {
            CareStatus.declined => CareCopy.declined(v.declinedReason),
            CareStatus.cancelled => CareCopy.cancelled,
            _ => CareCopy.missed,
          }, muted: true),
        if (step < 0)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: CareCopy.askAgain,
              tone: CapsuleTone.white,
              onPressed: () => to(context, 'HCARE'),
            ),
          ),
        if (v.status == CareStatus.requested) const Txt.sub(CareCopy.asked, muted: true),
        if (v.status == CareStatus.confirmed || v.status == CareStatus.onWay) ...[
          Txt.title(v.status == CareStatus.onWay ? CareCopy.onWay(v.nurse) : CareCopy.going(v.nurse)),
          if (v.codeLocked)
            Stacked([
              const Txt.sub(CareCopy.locked),
              CapsuleButton(
                label: CareCopy.newCode,
                tone: CapsuleTone.white,
                onPressed: _busy ? null : () => unawaited(_run(() => o.service.newCode(v.id))),
              ),
            ])
          else if (v.code case final code?)
            PorcelainCard(
              child: Stacked([
                const Txt.label(CareCopy.yourCode),
                Semantics(
                  label: code.split('').join(' '),
                  child: ExcludeSemantics(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${code.substring(0, 3)} ${code.substring(3)}',
                        maxLines: 1,
                        style: PorcelainText.display.copyWith(color: c.ink, letterSpacing: 4),
                      ),
                    ),
                  ),
                ),
                Txt.sub(CareCopy.codeLine(v.nurse), muted: true),
              ], gap: 6),
            ),
          const Txt.caption(CareCopy.unsafe),
        ],
        if (v.status == CareStatus.arrived) const Txt.sub(CareCopy.there, muted: true),
        if (n != null) ...[
          if (n.vitals.isNotEmpty)
            Section(
              CareCopy.vitals,
              child: ListCard(
                children: [for (final (k, val) in n.vitals) ListRow(title: val, subtitle: k)],
              ),
            ),
          if (n.care case final care?) Section(CareCopy.care, child: PorcelainCard(child: Txt.sub(care))),
          if (n.notes case final more?) Section(CareCopy.notes, child: PorcelainCard(child: Txt.sub(more))),
          Txt.caption(CareCopy.signedBy(n, now)),
          const Txt.caption(CareCopy.asWritten),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: CareCopy.askDoctor,
              tone: CapsuleTone.white,
              onPressed: () => to(context, 'F3'),
            ),
          ),
        ],
        if (v.words case final w?) Section(CareCopy.yourWords, child: PorcelainCard(child: Txt.sub(w))),
        if (v.status.live) const Txt.caption(CareCopy.pay),
        if (v.status.cancellable)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: CareCopy.cancel,
              tone: CapsuleTone.white,
              onPressed: _busy ? null : () => unawaited(_cancel(v)),
            ),
          ),
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
      ],
    );
  }
}
