import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../book/book_kit.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../launch/launch_store.dart';
import '../pad/plan_screens.dart' show textSharerProvider;
import '../parent/parent.dart' show openerProvider;
import '../reminders/reminders.dart' show reminderSyncProvider;
import '../space/space.dart' show HerStage;
import 'her.dart';
import 'her_deep.dart';

enum _Sheet { none, lost, delete }

/// Her space, in depth (HD): one screen per part, in the app's one system (Back and HER SPACE in rani, the headline
/// with the a, cards, one docked action). Parts that need nothing from the server (her first period, telling someone,
/// worth a doctor's look, yours only yours) open at once; the rest read her space first.
class HerDeepScreen extends ConsumerStatefulWidget {
  const HerDeepScreen({super.key, required this.part, this.onBack, this.onOpen, this.onSwitch, this.onFindWomen});
  final HerPart part;
  final VoidCallback? onBack;

  /// Opens another part on top of this one.
  final ValueChanged<HerPart>? onOpen;

  /// Opens another part in place of this one (after "I lost my pregnancy").
  final ValueChanged<HerPart>? onSwitch;

  /// Find a women's doctor near her (Find, women's health).
  final VoidCallback? onFindWomen;

  @override
  ConsumerState<HerDeepScreen> createState() => _HerDeepScreenState();
}

class _HerDeepScreenState extends ConsumerState<HerDeepScreen> {
  HerMore? _more;
  HerSpaceData? _space;
  bool _failed = false;
  bool _busy = false;
  String? _bad;
  String? _good;
  _Sheet _sheet = _Sheet.none;

  // log today
  HerFlow? _flow;
  Pain? _pain;
  Product? _product;
  TestResult? _test;
  bool _dirty = false;

  // her changes today
  Map<Change, int> _levels = {};

  // a date her doctor gave, or her baby's day
  DateTime? _date;
  bool _editDate = false;

  // tell someone
  TellWho? _who;
  final _draft = TextEditingController();
  final _draftFocus = FocusNode();
  bool _edited = false;

  bool get _needsServer => switch (widget.part) {
    HerPart.first || HerPart.tell || HerPart.tellLoss || HerPart.doctor || HerPart.private || HerPart.loss => false,
    _ => true,
  };

  bool get _needsRhythm => widget.part == HerPart.trying || widget.part == HerPart.change;

  /// Whether she's under 18, from what this phone kept after About you (for the parts that don't read the server).
  bool get _teenOnPhone {
    try {
      final b = jsonDecode(ref.read(launchStoreProvider).savedBasics ?? '{}');
      return b is Map && b['teen'] == true;
    } catch (_) {
      return false;
    }
  }

  DateTime get _today => _more?.today ?? herToday(ref.read(herClockProvider)());

  @override
  void initState() {
    super.initState();
    if (widget.part == HerPart.tell || widget.part == HerPart.tellLoss) {
      _who = TellWho.mumma;
      _draft.text = tellDraft(TellWho.mumma, loss: widget.part == HerPart.tellLoss);
    }
    if (_needsServer) _load();
  }

  @override
  void dispose() {
    _draft.dispose();
    _draftFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final deep = ref.read(herDeepServiceProvider);
    final r = await Future.wait<Object?>([
      deep.more(),
      if (_needsRhythm) ref.read(herServiceProvider).load() else Future<Object?>.value(),
    ]);
    if (!mounted) return;
    final more = r[0] as HerMore?;
    final space = r[1] as HerSpaceData?;
    if (more == null || (_needsRhythm && space == null)) {
      setState(() => _failed = true);
      return;
    }
    setState(() {
      _more = more;
      _space = space;
      final t = more.todayLog;
      if (!_dirty) {
        _flow = t?.flow;
        _pain = t?.pain;
        _product = t?.product;
        _test = t?.test;
      }
      _levels = {...?t?.change};
      _date = widget.part == HerPart.pregnant ? more.life.dueOn : more.life.bornOn;
    });
  }

  Future<bool> _write(Future<String?> Function() w, {String? good}) async {
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _bad = null;
      _good = null;
    });
    final word = await w();
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _bad = word == null ? null : HerDeepCopy.notSaved;
      _good = word == null ? (good ?? HerDeepCopy.savedHere) : null;
    });
    return word == null;
  }

  // ---- actions ------------------------------------------------------------------------------------------------

  Future<void> _saveLog() async {
    final ok = await _write(
      () => ref.read(herDeepServiceProvider).logBody(_today, flow: _flow, pain: _pain, product: _product, test: _test),
    );
    if (!ok) return;
    _dirty = false;
    // her cup's nudge lives on this phone, 8 hours on, in private words
    final store = ref.read(launchStoreProvider);
    final was = _more?.todayLog?.product == Product.cup;
    if (_product == Product.cup && !was) {
      await store.setCupAt(ref.read(herClockProvider)().toUtc());
    } else if (_product != Product.cup && store.cupAt != null) {
      await store.setCupAt(null);
    }
    await ref.read(reminderSyncProvider).sync();
    await _load();
  }

  Future<void> _saveTest(TestResult? t) async {
    setState(() => _test = t);
    final l = _more?.todayLog;
    if (await _write(
      () =>
          ref.read(herDeepServiceProvider).logBody(_today, flow: l?.flow, pain: l?.pain, product: l?.product, test: t),
    )) {
      await _load();
    }
  }

  Future<void> _saveChange(Change c, int level) async {
    final next = {..._levels, c: level};
    setState(() => _levels = next);
    if (await _write(() => ref.read(herDeepServiceProvider).logChange(_today, next))) await _load();
  }

  Future<void> _saveDate() async {
    final d = _date;
    if (d == null) return;
    final life = _more?.life ?? const HerLife();
    final pregnant = widget.part == HerPart.pregnant;
    if (await _write(
      () => ref
          .read(herDeepServiceProvider)
          .setLife(dueOn: pregnant ? d : life.dueOn, bornOn: pregnant ? life.bornOn : d),
    )) {
      _editDate = false;
      await _load();
    }
  }

  Future<void> _saveMood(AfterMood m) async {
    if (await _write(() => ref.read(herDeepServiceProvider).afterMood(m), good: '')) await _load();
  }

  Future<void> _saveStage(HerStage s) async {
    if (await _write(() => ref.read(herDeepServiceProvider).setStage(s))) await _load();
  }

  Future<void> _lost() async {
    setState(() => _sheet = _Sheet.none);
    if (await _write(() => ref.read(herDeepServiceProvider).lostPregnancy(), good: '')) {
      widget.onSwitch?.call(HerPart.loss);
    }
  }

  Future<void> _delete() async {
    setState(() => _sheet = _Sheet.none);
    if (await _write(() => ref.read(herDeepServiceProvider).clearAll(), good: HerDeepCopy.deleted)) {
      final store = ref.read(launchStoreProvider);
      if (store.cupAt != null) {
        await store.setCupAt(null);
        await ref.read(reminderSyncProvider).sync();
      }
    }
  }

  void _call(String n) => ref.read(openerProvider)(Uri(scheme: 'tel', path: n));
  void _send(Uri u) => ref.read(openerProvider)(u);

  // ---- drawing ------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final p = widget.part;
    final more = _more;
    final Widget? overlay = switch (_sheet) {
      _Sheet.none => null,
      _Sheet.lost => CareSheet(
        title: HerDeepCopy.lostConfirmTitle,
        onClose: () => setState(() => _sheet = _Sheet.none),
        children: [
          const SizedBox(height: 8),
          Text(HerDeepCopy.lostConfirmWhy, style: KpType.why),
          const SizedBox(height: 18),
          PrimaryButton(label: HerDeepCopy.lostConfirm, onPressed: _lost),
          Center(
            child: CareQuiet(label: HerDeepCopy.notNow, onTap: () => setState(() => _sheet = _Sheet.none)),
          ),
        ],
      ),
      _Sheet.delete => CareSheet(
        title: HerDeepCopy.deleteTitle,
        onClose: () => setState(() => _sheet = _Sheet.none),
        children: [
          const SizedBox(height: 8),
          Text(HerDeepCopy.deleteWhy, style: KpType.why),
          const SizedBox(height: 18),
          PrimaryButton(label: HerDeepCopy.deleteYes, onPressed: _delete),
          Center(
            child: CareQuiet(label: HerDeepCopy.notNow, onTap: () => setState(() => _sheet = _Sheet.none)),
          ),
        ],
      ),
    };

    // a teen never sees an adult part's name, not even while it loads (HD-11)
    final blocked = p.adult && (more?.teen ?? _teenOnPhone);
    final (title, mood) = blocked
        ? (HerDeepCopy.notForAgeTitle, GsMood.happy)
        : switch (p) {
            HerPart.log => (HerDeepCopy.logTitle, GsMood.happy),
            HerPart.first => (HerDeepCopy.firstTitle, GsMood.happy),
            HerPart.tell => (HerDeepCopy.tellTitle, GsMood.listening),
            HerPart.tellLoss => (HerDeepCopy.tellLossTitle, GsMood.listening),
            HerPart.doctor => (HerDeepCopy.doctorTitle, GsMood.listening),
            HerPart.where => (HerDeepCopy.whereTitle, GsMood.happy),
            HerPart.trying => (HerDeepCopy.tryingTitle, GsMood.happy),
            HerPart.pregnant => (HerDeepCopy.pregnantTitle, GsMood.happy),
            HerPart.after => (HerDeepCopy.afterTitle, GsMood.listening),
            HerPart.loss => (HerDeepCopy.lossTitle, GsMood.listening),
            HerPart.change => (HerDeepCopy.changeTitle, GsMood.listening),
            HerPart.private => (HerDeepCopy.privateTitle, GsMood.happy),
          };

    Widget? dock;
    List<Widget> content;
    if (blocked) {
      content = [Text(HerDeepCopy.notForAge, style: KpType.why)];
    } else if (_needsServer && more == null) {
      content = [
        if (_failed)
          CareRetry(text: HerDeepCopy.couldNotLoad, onRetry: _load, retryLabel: HerDeepCopy.tryAgain)
        else
          const CareSkeleton(cards: 3),
      ];
    } else {
      (content, dock) = switch (p) {
        HerPart.log => _log(more!),
        HerPart.first => _first(),
        HerPart.tell || HerPart.tellLoss => _tell(),
        HerPart.doctor => _doctor(),
        HerPart.where => _where(more!),
        HerPart.trying => _trying(more!),
        HerPart.pregnant => _pregnant(more!),
        HerPart.after => _after(more!),
        HerPart.loss => _loss(),
        HerPart.change => _change(more!),
        HerPart.private => _private(),
      };
    }

    return CarePage(
      label: HerDeepCopy.label,
      labelColor: AdColors.raniText,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      overlay: overlay,
      dock: dock,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(title, time: time, mood: _busy ? GsMood.thinking : mood),
          const SizedBox(height: 18),
          ...content,
          if (_bad != null) ...[
            const SizedBox(height: 14),
            Semantics(liveRegion: true, child: Text(_bad!, style: KpType.helpBad)),
          ],
          if (_good != null && _good!.isNotEmpty) ...[const SizedBox(height: 14), CareGood(_good!)],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ---- HD-01 log today --------------------------------------------------------------------------------------

  (List<Widget>, Widget?) _log(HerMore more) {
    void set(VoidCallback f) => setState(() {
      f();
      _dirty = true;
      _good = null;
    });
    final trying = more.stage == HerStage.trying && !more.teen;
    return (
      [
        Text(HerDeepCopy.logWhy, style: KpType.why),
        const SizedBox(height: 22),
        const CareLabel(HerDeepCopy.flow),
        const SizedBox(height: 10),
        _Chips(
          labels: [for (final f in HerFlow.values) f.label],
          on: _flow?.index,
          onTap: (i) => set(() => _flow = _flow == HerFlow.values[i] ? null : HerFlow.values[i]),
        ),
        const SizedBox(height: 22),
        const CareLabel(HerDeepCopy.cramps),
        const SizedBox(height: 10),
        _Chips(
          labels: [for (final x in Pain.values) x.label],
          on: _pain?.index,
          onTap: (i) => set(() => _pain = _pain == Pain.values[i] ? null : Pain.values[i]),
        ),
        if (_pain == Pain.stopsDay) ...[
          const SizedBox(height: 12),
          _NoteLink(
            text: HerDeepCopy.painStops,
            link: HerDeepCopy.doctorTile,
            onTap: () => widget.onOpen?.call(HerPart.doctor),
          ),
        ],
        const SizedBox(height: 22),
        const CareLabel(HerDeepCopy.using),
        const SizedBox(height: 10),
        _Chips(
          labels: [for (final x in Product.values) x.label],
          on: _product?.index,
          onTap: (i) => set(() => _product = _product == Product.values[i] ? null : Product.values[i]),
        ),
        if (_product == Product.cup) ...[const SizedBox(height: 12), Text(HerDeepCopy.cupNudge, style: KpType.help)],
        if (trying) ...[
          const SizedBox(height: 22),
          const CareLabel(HerDeepCopy.testLabel),
          const SizedBox(height: 10),
          _Chips(
            labels: [for (final x in TestResult.values) x.label],
            on: _test?.index,
            onTap: (i) => set(() => _test = _test == TestResult.values[i] ? null : TestResult.values[i]),
          ),
        ],
      ],
      PrimaryButton(label: HerDeepCopy.saveToday, loading: _busy, onPressed: _dirty && !_busy ? _saveLog : null),
    );
  }

  // ---- HD-03 her first period -------------------------------------------------------------------------------

  (List<Widget>, Widget?) _first() => (
    [
      Text(HerDeepCopy.firstWhy, style: KpType.why),
      const SizedBox(height: 22),
      const CareLabel(HerDeepCopy.whatsHappening),
      const SizedBox(height: 10),
      CareCard(child: Text(HerDeepCopy.whatsHappeningText, style: KpType.why)),
      const SizedBox(height: 22),
      const CareLabel(HerDeepCopy.whatYouCanUse),
      const SizedBox(height: 10),
      CareCard(
        child: Column(
          children: [
            for (final (i, (name, line)) in HerDeepCopy.products.indexed)
              CareFact(glyph: AdGlyph.drop, title: name, sub: line, last: i == HerDeepCopy.products.length - 1),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _OpenCard(
        glyph: AdGlyph.stethoscope,
        title: HerDeepCopy.whenDoctor,
        line: HerDeepCopy.whenDoctorLine,
        onTap: () => widget.onOpen?.call(HerPart.doctor),
      ),
      const SizedBox(height: 14),
      _HelpLine(helpline: Helpline.childline, onCall: _call),
    ],
    PrimaryButton(label: HerDeepCopy.tellSomeoneYouTrust, onPressed: () => widget.onOpen?.call(HerPart.tell)),
  );

  // ---- HD-02 tell someone -----------------------------------------------------------------------------------

  (List<Widget>, Widget?) _tell() {
    final loss = widget.part == HerPart.tellLoss;
    final who = [
      for (final w in TellWho.values)
        if (!(loss && w == TellWho.teacher)) w,
    ];
    final text = _draft.text.trim();
    return (
      [
        Text(HerDeepCopy.tellWhy, style: KpType.why),
        const SizedBox(height: 20),
        _Chips(
          labels: [for (final w in who) w.label],
          on: _who == null ? null : who.indexOf(_who!),
          onTap: (i) => setState(() {
            _who = who[i];
            if (!_edited) _draft.text = tellDraft(who[i], loss: loss);
          }),
        ),
        const SizedBox(height: 18),
        CareField(
          label: HerDeepCopy.draftLabel,
          controller: _draft,
          focusNode: _draftFocus,
          lines: 4,
          max: 400,
          onChanged: (_) => setState(() => _edited = true),
          last: true,
        ),
        if (!loss) ...[
          const SizedBox(height: 22),
          const CareLabel(HerDeepCopy.otherWays),
          const SizedBox(height: 10),
          for (final line in tellOthers) ...[
            CareCard(
              label: line,
              onTap: () => setState(() {
                _draft.text = line.replaceAll(RegExp('[“”]'), '');
                _edited = true;
              }),
              child: Text(line, style: KpType.why),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(
            label: HerDeepCopy.sendWhatsApp,
            onPressed: text.isEmpty ? null : () => _send(Uri.https('wa.me', '/', {'text': text})),
          ),
          Center(
            child: CareQuiet(
              label: HerDeepCopy.sendText,
              onTap: text.isEmpty ? null : () => _send(Uri(scheme: 'sms', queryParameters: {'body': text})),
            ),
          ),
        ],
      ),
    );
  }

  // ---- HD-03 worth a doctor's look --------------------------------------------------------------------------

  (List<Widget>, Widget?) _doctor() => (
    [
      Text(HerDeepCopy.doctorWhy, style: KpType.why),
      const SizedBox(height: 20),
      CareCard(
        child: Column(
          children: [
            for (final (i, s) in HerDeepCopy.signs.indexed) _Bullet(text: s, last: i == HerDeepCopy.signs.length - 1),
          ],
        ),
      ),
      if (_teenOnPhone) ...[const SizedBox(height: 12), Text(HerDeepCopy.takeSomeone, style: KpType.help)],
      const SizedBox(height: 18),
      Call108(onCall: () => _call('108'), question: HerDeepCopy.urgentQ, action: HerDeepCopy.call108),
    ],
    PrimaryButton(label: HerDeepCopy.findWomen, onPressed: widget.onFindWomen),
  );

  // ---- HD-14 where you are now ------------------------------------------------------------------------------

  (List<Widget>, Widget?) _where(HerMore more) => (
    [
      Text(HerDeepCopy.whereWhy, style: KpType.why),
      const SizedBox(height: 20),
      for (final s in HerStage.forAge(teen: more.teen)) ...[
        _StageCard(
          title: s.label,
          line: HerDeepCopy.lines[s]!,
          on: more.stage == s,
          onTap: _busy || more.stage == s ? null : () => _saveStage(s),
        ),
        const SizedBox(height: 10),
      ],
      if (more.stage == HerStage.pregnant && !more.teen)
        CareQuiet(label: HerDeepCopy.lostPregnancy, onTap: () => setState(() => _sheet = _Sheet.lost)),
      if (more.gentle) ...[
        const SizedBox(height: 4),
        _OpenCard(
          glyph: AdGlyph.heart,
          title: HerDeepCopy.lossTile,
          line: HerDeepCopy.talkNowLine,
          onTap: () => widget.onOpen?.call(HerPart.loss),
        ),
      ],
    ],
    null,
  );

  // ---- HD-05 trying -----------------------------------------------------------------------------------------

  (List<Widget>, Widget?) _trying(HerMore more) {
    final rhythm = HerRhythm.of(_space!);
    final f = fertileDays(rhythm, teen: more.teen);
    return (
      [
        CareCard(
          child: f == null
              ? Text(HerDeepCopy.tryingNeedsMore, style: KpType.why)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      label: HerDeepCopy.tryingDays(f.from, f.to),
                      excludeSemantics: true,
                      child: _CycleDots(length: rhythm.cycleLength!, from: f.from, to: f.to, today: rhythm.day),
                    ),
                    const SizedBox(height: 14),
                    Text(HerDeepCopy.tryingDays(f.from, f.to), style: KpType.tileTitle),
                    const SizedBox(height: 4),
                    Text(HerDeepCopy.tryingRange(f.cycles), style: KpType.why),
                    if (rhythm.day != null) ...[
                      const SizedBox(height: 6),
                      Text(HerDeepCopy.todayIs(rhythm.day!), style: KpType.help),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 22),
        const CareLabel(HerDeepCopy.testLabel),
        const SizedBox(height: 10),
        _Chips(
          labels: [HerDeepCopy.testNotYet, for (final x in TestResult.values) x.label],
          on: _test == null ? 0 : _test!.index + 1,
          onTap: (i) => _busy ? null : _saveTest(i == 0 ? null : TestResult.values[i - 1]),
        ),
        const SizedBox(height: 22),
        Text(HerDeepCopy.tryingDoctor, style: KpType.why),
      ],
      PrimaryButton(label: HerDeepCopy.findWomen, onPressed: widget.onFindWomen),
    );
  }

  // ---- HD-06 pregnant ---------------------------------------------------------------------------------------

  (List<Widget>, Widget?) _pregnant(HerMore more) {
    final due = more.life.dueOn;
    final week = due == null ? null : pregnancyWeek(due, more.today);
    final asking = due == null || _editDate || week == null;
    return (
      [
        if (asking) ...[
          Text(HerDeepCopy.dueWhy, style: KpType.why),
          const SizedBox(height: 18),
          _DatePick(
            label: HerDeepCopy.dueAsk,
            value: _date ?? more.today.add(const Duration(days: 180)),
            first: more.today.subtract(const Duration(days: 7)),
            last: more.today.add(const Duration(days: 300)),
            onChanged: (d) => setState(() => _date = d),
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: HerDeepCopy.save,
            loading: _busy,
            onPressed: _busy
                ? null
                : () {
                    _date ??= more.today.add(const Duration(days: 180));
                    _saveDate();
                  },
          ),
        ] else ...[
          CareCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(HerDeepCopy.weeks(week.weeks, week.days), style: KpType.tileTitle),
                const SizedBox(height: 2),
                Text(HerDeepCopy.toGo(week.toGo), style: KpType.why),
                const SizedBox(height: 14),
                ExcludeSemantics(child: _WeekBeads(weeks: week.weeks)),
                const SizedBox(height: 10),
                Text(HerDeepCopy.dueOn(due), style: KpType.help),
              ],
            ),
          ),
          CareQuiet(
            label: HerDeepCopy.changeDate,
            onTap: () => setState(() {
              _editDate = true;
              _date = due;
            }),
          ),
        ],
        const SizedBox(height: 14),
        CareCard(
          child: Column(
            children: [
              const CareFact(glyph: AdGlyph.calendar, title: HerDeepCopy.pmsmaTitle, sub: HerDeepCopy.pmsma),
              const CareFact(glyph: AdGlyph.stethoscope, title: HerDeepCopy.yourVisits, last: true),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Call108(onCall: () => _call('108'), question: HerDeepCopy.urgentQ, action: HerDeepCopy.call108),
        const SizedBox(height: 6),
        CareQuiet(
          label: HerDeepCopy.lostPregnancy,
          color: AdColors.muted,
          onTap: () => setState(() => _sheet = _Sheet.lost),
        ),
      ],
      asking ? null : PrimaryButton(label: HerDeepCopy.findWomen, onPressed: widget.onFindWomen),
    );
  }

  // ---- HD-09 after the birth --------------------------------------------------------------------------------

  (List<Widget>, Widget?) _after(HerMore more) {
    final born = more.life.bornOn;
    final asking = born == null || _editDate;
    AfterMood? week;
    for (var i = 0; i < 7; i++) {
      week ??= more.logs[more.today.subtract(Duration(days: i))]?.afterMood;
    }
    return (
      [
        if (asking) ...[
          _DatePick(
            label: HerDeepCopy.bornAsk,
            value: _date ?? more.today,
            first: more.today.subtract(const Duration(days: 400)),
            last: more.today,
            onChanged: (d) => setState(() => _date = d),
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: HerDeepCopy.save,
            loading: _busy,
            onPressed: _busy
                ? null
                : () {
                    _date ??= more.today;
                    _saveDate();
                  },
          ),
        ] else ...[
          Text(HerDeepCopy.sinceBaby(daysBetween(born, more.today)), style: KpType.why),
          const SizedBox(height: 22),
          const CareLabel(HerDeepCopy.weekLabel),
          const SizedBox(height: 10),
          _Chips(
            labels: [for (final m in AfterMood.values) m.label],
            on: week?.index,
            onTap: (i) => _busy ? null : _saveMood(AfterMood.values[i]),
          ),
          if (week != null) ...[
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: Text(switch (week) {
                AfterMood.okay => HerDeepCopy.moodOkay,
                AfterMood.upDown => HerDeepCopy.moodUpDown,
                _ => HerDeepCopy.moodCare,
              }, style: KpType.why),
            ),
            if (week.needsCare) ...[const SizedBox(height: 12), _HelpLine(helpline: Helpline.teleManas, onCall: _call)],
          ],
        ],
        const SizedBox(height: 18),
        _CrisisLine(onCall: _call),
        const SizedBox(height: 14),
        _OpenCard(
          glyph: AdGlyph.stethoscope,
          title: HerDeepCopy.checkUp,
          line: HerDeepCopy.checkUpLine,
          onTap: widget.onFindWomen,
        ),
        if (!asking)
          CareQuiet(
            label: HerDeepCopy.changeDate,
            color: AdColors.muted,
            onTap: () => setState(() {
              _editDate = true;
              _date = born;
            }),
          ),
      ],
      null,
    );
  }

  // ---- HD-10 a loss -----------------------------------------------------------------------------------------

  (List<Widget>, Widget?) _loss() => (
    [
      Text(HerDeepCopy.lossWhy, style: KpType.why),
      const SizedBox(height: 22),
      _OpenCard(
        glyph: AdGlyph.phone,
        title: HerDeepCopy.talkNow,
        line: HerDeepCopy.talkNowLine,
        onTap: () => _call(Helpline.teleManas.number),
      ),
      const SizedBox(height: 10),
      _OpenCard(
        glyph: AdGlyph.chat,
        title: HerDeepCopy.tellForMe,
        line: HerDeepCopy.tellForMeLine,
        onTap: () => widget.onOpen?.call(HerPart.tellLoss),
      ),
      const SizedBox(height: 10),
      _OpenCard(
        glyph: AdGlyph.stethoscope,
        title: HerDeepCopy.yourDoctor,
        line: HerDeepCopy.yourDoctorLine,
        onTap: widget.onFindWomen,
      ),
      const SizedBox(height: 18),
      _CrisisLine(onCall: _call),
    ],
    null,
  );

  // ---- HD-07 her changes ------------------------------------------------------------------------------------

  (List<Widget>, Widget?) _change(HerMore more) {
    final cycles = lastCycles(_space!.periods);
    final week = {for (final c in Change.values) c: weekOf(more.logs, c, more.today)};
    return (
      [
        Text(HerDeepCopy.changeWhy, style: KpType.why),
        const SizedBox(height: 22),
        const CareLabel(HerDeepCopy.todayLabel),
        const SizedBox(height: 10),
        for (final c in Change.values) ...[
          Text(c.label, style: KpType.rowTitle),
          const SizedBox(height: 8),
          _Chips(
            labels: Change.levels,
            on: _levels[c],
            semantics: (i) => '${c.label}: ${Change.levels[i]}',
            onTap: (i) => _busy ? null : _saveChange(c, i),
          ),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 6),
        const CareLabel(HerDeepCopy.weekDotsLabel),
        const SizedBox(height: 10),
        CareCard(
          child: Column(
            children: [
              for (final (i, c) in Change.values.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                Semantics(
                  label: HerDeepCopy.weekSemantics(c.label, week[c]!),
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(c.label, style: KpType.help.copyWith(color: AdColors.ink)),
                      ),
                      for (final x in week[c]!) ...[const SizedBox(width: 6), _LevelDot(level: x)],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        const CareLabel(HerDeepCopy.cyclesLabel),
        const SizedBox(height: 10),
        if (cycles.isEmpty)
          Text(HerDeepCopy.noCycles, style: KpType.why)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in cycles)
                CarePill(HerDeepCopy.cycleDays(c), fill: AdColors.herBlush, ink: AdColors.raniText),
            ],
          ),
      ],
      PrimaryButton(
        label: HerDeepCopy.shareDoctor,
        onPressed: () => ref.read(textSharerProvider)(HerDeepCopy.shareText(cycles, week)),
      ),
    );
  }

  // ---- HD-12 yours, only yours ------------------------------------------------------------------------------

  (List<Widget>, Widget?) _private() => (
    [
      Text(HerDeepCopy.privateWhy, style: KpType.why),
      const SizedBox(height: 14),
      const _LockPreview(),
      const SizedBox(height: 22),
      CareCard(
        child: Column(
          children: [
            for (final (i, (glyph, line)) in [
              (AdGlyph.shield, HerDeepCopy.promises[0]),
              (AdGlyph.family, HerDeepCopy.promises[1]),
              (AdGlyph.sparkle, HerDeepCopy.promises[2]),
              (AdGlyph.lock, HerDeepCopy.promises[3]),
            ].indexed)
              CareFact(glyph: glyph, title: line, last: i == 3),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text(HerDeepCopy.lockLater, style: KpType.help),
      const SizedBox(height: 18),
      CareQuiet(label: HerDeepCopy.deleteAll, onTap: _busy ? null : () => setState(() => _sheet = _Sheet.delete)),
    ],
    null,
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// small parts

/// Choices as chips that wrap; the chosen one in the haldi wash. A tap on the chosen one clears it where that makes sense
/// (the caller decides).
class _Chips extends StatelessWidget {
  const _Chips({required this.labels, required this.on, required this.onTap, this.semantics});
  final List<String> labels;
  final int? on;
  final void Function(int i) onTap;
  final String Function(int i)? semantics;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (i, l) in labels.indexed)
        CareChip(label: l, on: on == i, semantics: semantics?.call(i), onTap: () => onTap(i)),
    ],
  );
}

/// A card that opens something: a drawn icon in a blush round, its name, a line, and the chevron.
class _OpenCard extends StatelessWidget {
  const _OpenCard({required this.glyph, required this.title, required this.line, required this.onTap});
  final AdGlyph glyph;
  final String title;
  final String line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CareCard(
    label: '$title. $line',
    onTap: onTap,
    child: HerRow(glyph: glyph, title: title, line: line, chevron: true),
  );
}

/// A drawn icon on blush, a name and a line (and the chevron when it opens something). With very large text the icon
/// sits above the words, so they keep the card's whole width.
class HerRow extends StatelessWidget {
  const HerRow({super.key, required this.glyph, required this.title, required this.line, this.chevron = false});
  final AdGlyph glyph;
  final String title;
  final String line;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: KpType.rowTitle),
        Text(line, style: KpType.help),
      ],
    );
    if (MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HerRound(glyph: glyph),
              const Spacer(),
              if (chevron) const CareChevron(),
            ],
          ),
          const SizedBox(height: 10),
          words,
        ],
      );
    }
    return Row(
      children: [
        HerRound(glyph: glyph),
        const SizedBox(width: 14),
        Expanded(child: words),
        if (chevron) ...[const SizedBox(width: 8), const CareChevron()],
      ],
    );
  }
}

/// Her icon round: a drawn icon on blush, in rani.
class HerRound extends StatelessWidget {
  const HerRound({super.key, required this.glyph});
  final AdGlyph glyph;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: AdColors.herBlush, shape: BoxShape.circle),
    child: AdIcon(glyph, size: 22, color: AdColors.raniText),
  );
}

/// One of the stages as a card she can choose; chosen, it wears the haldi wash and an ink edge.
class _StageCard extends StatelessWidget {
  const _StageCard({required this.title, required this.line, required this.on, required this.onTap});
  final String title;
  final String line;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    label: '$title. $line',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: AnimatedContainer(
        duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 180),
        padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
        decoration: BoxDecoration(
          color: on ? AdColors.tileOn : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          border: Border.all(color: on ? AdColors.ink : AdColors.whiteClear, width: 2),
          boxShadow: on ? null : AdShadow.card,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: KpType.rowTitle),
                  Text(line, style: KpType.help),
                ],
              ),
            ),
            if (on) ...[const SizedBox(width: 8), const AdIcon(AdGlyph.check, size: 20, weight: 2.6)],
          ],
        ),
      ),
    ),
  );
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.text, this.last = false});
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: MediaQuery.textScalerOf(context).scale(9)),
          child: Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: AdColors.rani, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: KpType.why.copyWith(color: AdColors.ink)),
        ),
      ],
    ),
  );
}

/// A gentle line with a link under it ("Pain that stops your day …", Worth a doctor's look).
class _NoteLink extends StatelessWidget {
  const _NoteLink({required this.text, required this.link, required this.onTap});
  final String text;
  final String link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    decoration: const BoxDecoration(color: AdColors.herBlush, borderRadius: BorderRadius.all(Radius.circular(18))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: KpType.help.copyWith(color: AdColors.ink)),
        CareQuiet(label: link, color: AdColors.raniText, onTap: onTap),
      ],
    ),
  );
}

/// A helpline as one tap to call.
class _HelpLine extends StatelessWidget {
  const _HelpLine({required this.helpline, required this.onCall});
  final Helpline helpline;
  final ValueChanged<String> onCall;

  @override
  Widget build(BuildContext context) => CareCard(
    label: '${helpline.name}, ${helpline.number}. ${helpline.why}',
    onTap: () => onCall(helpline.number),
    child: HerRow(glyph: AdGlyph.phone, title: '${helpline.name} · ${helpline.number}', line: helpline.why),
  );
}

/// Always there after a birth or a loss: Tele-MANAS 14416 and 112, each one tap.
class _CrisisLine extends StatelessWidget {
  const _CrisisLine({required this.onCall});
  final ValueChanged<String> onCall;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
    decoration: const BoxDecoration(color: AdColors.noteFill, borderRadius: BorderRadius.all(Radius.circular(18))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(HerDeepCopy.crisis, style: KpType.help.copyWith(color: AdColors.ink)),
        Wrap(
          spacing: 18,
          children: [
            CareQuiet(label: HerDeepCopy.callTeleManas, color: AdColors.errorText, onTap: () => onCall('14416')),
            CareQuiet(label: HerDeepCopy.call112, color: AdColors.errorText, onTap: () => onCall('112')),
          ],
        ),
      ],
    ),
  );
}

/// A date, a day or a week at a time (a screen reader turns each up and down).
class _DatePick extends StatelessWidget {
  const _DatePick({
    required this.label,
    required this.value,
    required this.first,
    required this.last,
    required this.onChanged,
  });
  final String label;
  final DateTime value;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    DateTime clamp(DateTime d) => d.isBefore(first) ? first : (d.isAfter(last) ? last : d);
    VoidCallback? by(int days) {
      final next = clamp(value.add(Duration(days: days)));
      return next == value ? null : () => onChanged(next);
    }

    return CareCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: KpType.help),
          const SizedBox(height: 6),
          Text(HerDeepCopy.longDate(value), style: KpType.tileTitle),
          const SizedBox(height: 14),
          _Step(label: HerDeepCopy.byDay, value: HerDeepCopy.longDate(value), onMinus: by(-1), onPlus: by(1)),
          const SizedBox(height: 10),
          _Step(label: HerDeepCopy.byWeek, value: HerDeepCopy.longDate(value), onMinus: by(-7), onPlus: by(7)),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.value, required this.onMinus, required this.onPlus});
  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: value,
    increasedValue: onPlus == null ? null : '+',
    decreasedValue: onMinus == null ? null : '−',
    onIncrease: onPlus,
    onDecrease: onMinus,
    excludeSemantics: true,
    child: Row(
      children: [
        _Round(glyph: '−', onTap: onMinus),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: KpType.help.copyWith(color: AdColors.ink),
          ),
        ),
        _Round(glyph: '+', onTap: onPlus),
      ],
    ),
  );
}

class _Round extends StatelessWidget {
  const _Round({required this.glyph, required this.onTap});
  final String glyph;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            onTap!();
          },
    child: Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: onTap == null ? AdColors.lockedFill : AdColors.herBlush, shape: BoxShape.circle),
      child: Text(glyph, style: KpType.tileTitle.copyWith(color: onTap == null ? AdColors.muted : AdColors.raniText)),
    ),
  );
}

/// Her cycle as a row of dots: her likely fertile days in rani, the rest faint, today ringed.
class _CycleDots extends StatelessWidget {
  const _CycleDots({required this.length, required this.from, required this.to, required this.today});
  final int length;
  final int from;
  final int to;
  final int? today;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 28,
    width: double.infinity,
    child: CustomPaint(painter: _CycleDotsPainter(length, from, to, today)),
  );
}

class _CycleDotsPainter extends CustomPainter {
  const _CycleDotsPainter(this.length, this.from, this.to, this.today);
  final int length;
  final int from;
  final int to;
  final int? today;

  @override
  void paint(Canvas canvas, Size size) {
    final n = math.max(length, 1);
    final step = size.width / n;
    final r = math.min(step * .34, 6.0);
    for (var i = 1; i <= n; i++) {
      final c = Offset(step * (i - .5), size.height / 2);
      final fertile = i >= from && i <= to;
      canvas.drawCircle(c, fertile ? r * 1.25 : r * .8, Paint()..color = fertile ? AdColors.rani : AdColors.line);
      if (i == today) {
        canvas.drawCircle(
          c,
          r * 1.25 + 4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = AdColors.ink,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CycleDotsPainter old) =>
      old.length != length || old.from != from || old.to != to || old.today != today;
}

/// Forty beads, two rows of twenty: the weeks so far filled in rani.
class _WeekBeads extends StatelessWidget {
  const _WeekBeads({required this.weeks});
  final int weeks;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    width: double.infinity,
    child: CustomPaint(painter: _WeekBeadsPainter(weeks)),
  );
}

class _WeekBeadsPainter extends CustomPainter {
  const _WeekBeadsPainter(this.weeks);
  final int weeks;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / 20;
    final r = math.min(step * .32, 6.0);
    for (var w = 0; w < 40; w++) {
      final c = Offset(step * (w % 20 + .5), w < 20 ? size.height * .25 : size.height * .75);
      final done = w < weeks;
      canvas.drawCircle(c, done ? r : r * .7, Paint()..color = done ? AdColors.rani : AdColors.line);
    }
  }

  @override
  bool shouldRepaint(_WeekBeadsPainter old) => old.weeks != weeks;
}

/// One day of a change: an empty ring (not said), faint (none), half rani (a little), full rani (a lot).
class _LevelDot extends StatelessWidget {
  const _LevelDot({required this.level});
  final int? level;

  @override
  Widget build(BuildContext context) => Container(
    width: 14,
    height: 14,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: switch (level) {
        null => AdColors.whiteClear,
        0 => AdColors.line,
        1 => AdColors.rani.withValues(alpha: .45),
        _ => AdColors.rani,
      },
      border: level == null ? Border.all(color: AdColors.line, width: 1.5) : null,
    ),
  );
}

/// How a reminder from her space looks on her lock screen: nothing but "A note for you."
class _LockPreview extends StatelessWidget {
  const _LockPreview();

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${HerDeepCopy.lockApp}: ${HerDeepCopy.lockPreview}',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(color: AdColors.night, borderRadius: BorderRadius.all(Radius.circular(24))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: AdColors.white.withValues(alpha: .14),
          borderRadius: const BorderRadius.all(Radius.circular(16)),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AdColors.vermilion,
                borderRadius: BorderRadius.all(Radius.circular(9)),
              ),
              child: Text('a', style: KpType.rowTitle.copyWith(color: AdColors.white, height: 1)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(HerDeepCopy.lockApp, style: KpType.help.copyWith(color: AdColors.white.withValues(alpha: .8))),
                  Text(HerDeepCopy.lockPreview, style: KpType.rowTitle.copyWith(color: AdColors.white)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
