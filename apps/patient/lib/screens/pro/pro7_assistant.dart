// Pro: the doctor's assistant (deep 13; deep 20 section 4). PAI1 your assistant: it answers about her own day and
// weeks by fixed rules on the phone (no model sees a patient), pauses new bookings with her yes, and says honestly
// what waits for ApneDoctors' private AI. PAI2 drafted replies and PAI3 automations are drawn and wait for patients'
// messages and the doctor's automations. PAILOG what it did, from the server, codes only. CDS1 ask the evidence: its
// rules (every line sourced, nothing copied into a prescription, crisis words first) are real; answers wait for the
// private endpoint, a sourced reference set and the doctors' panel. AIPLAN what the assistant does on each plan.

import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show DayVisit, MyDay, VisitStatus, istDay;
import '../../features/pro/assistant.dart';
import '../../features/pro/cds.dart';
import '../../features/pro/insights.dart';
import '../../shared/safety_screen.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'Assistant';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

abstract final class AssistantWords {
  static const title = 'Your assistant';
  static const sub = 'From your day and your weeks';
  static const hello =
      'I answer from your day and your weeks, on this phone, and I pause new bookings when you say yes. Anything '
      'else switches on with ApneDoctors’ private AI.';
  static const pause = 'Pause new bookings';
  static const resume = 'Take bookings again';
  static const pauseAsk = 'Pause new bookings till 11:45 tonight?';
  static const pauseWhy = 'Patients already booked keep their tokens. Nobody new can book you today.';
  static const resumeAsk = 'Take new bookings again?';
  static const resumeWhy = 'Patients can book your free tokens from now on.';
  static const yesPause = 'Yes, pause';
  static const yesResume = 'Yes, take them';
  static const notNow = 'Not now';
  static const paused = 'Paused till 11:45 tonight. Patients already booked keep their tokens.';
  static const resumed = 'New bookings are open again.';
  static const left = 'Left as it was.';
  static const failed = 'Can’t reach ApneDoctors. Nothing was changed. Try again.';
  static const cantAnswer =
      'I can answer about your day and your weeks for now: try one of these. Anything else switches on with '
      'ApneDoctors’ private AI.';
  static const stale = 'Can’t reach ApneDoctors. This is from what was read last.';
  static const write = 'Ask about your day';
  static const send = 'Ask';
  static const thinking = 'Reading your day';
  static const did = 'What it did';
  static const more = 'More from your assistant';
  static const cds = 'Ask the evidence';
  static const cdsLine = 'For you only, each line with its source. Switches on soon';
  static const drafts = 'Drafted replies';
  static const draftsLine = 'Switches on with patients’ messages';
  static const automations = 'Automations that ask first';
  static const automationsLine = 'Switches on soon';
  static const plan = 'What it does on each plan';
  static String call(String n) => 'Call $n';

  // PAILOG
  static const logTitle = 'What your assistant did';
  static const logLine = 'Everything it answered or did, newest first. Kept as it happened; nothing here is changed.';
  static const logNone = 'Nothing yet';
  static const logNoneLine = 'Ask it something about your day and it shows here.';
  static const logOffline = 'Can’t reach ApneDoctors right now.';
  static const logNoWords = 'It keeps what it did, never your words.';

  // PAI2
  static const draftsTitle = 'Drafted replies';
  static const draftsSoon = 'Drafted replies switch on with patients’ messages';
  static const draftsSoonLine = 'Each draft in your voice, sent only by you. Never for a red flag.';
  static const draftFor = 'A draft, for you to change or send';
  static const redFlag = 'No draft for this one';
  static const redFlagLine = 'It’s marked for you first. Call them, or tell them to call 112.';
  static const sendDraft = 'Send it';
  static const sample = 'Sample messages';

  // PAI3
  static const autoTitle = 'Automations that ask first';
  static const autoSoon = 'Your automations switch on soon';
  static const autoSoonLine = 'Each one asks you first before it does anything for a patient.';
  static const asksFirst = 'Asks you first';

  // CDS1
  static const cdsTitle = 'Ask the evidence';
  static const cdsSoon = 'Asking the evidence switches on soon';
  static const cdsSoonLine =
      'It needs ApneDoctors’ private AI, a licensed reference with its sections, and a panel of doctors to sign it off. '
      'Until then nothing answers here.';
  static const cdsRules = 'How every answer will work';
  static const cdsRuleList = [
    'For verified doctors only. Never shown to a patient.',
    'Things to consider, each with its source and section. A line without one isn’t shown.',
    'Nothing goes into a prescription. You type every dose yourself.',
    'Every answer is kept, and you mark it useful or wrong.',
  ];
  static const cdsHint = 'What would you like to check?';
  static const cdsNotYet = 'Nothing answers here yet. Your question wasn’t sent anywhere.';

  // AIPLAN
  static const planTitle = 'Your assistant’s plan';
  static const free = 'Free';
  static const pro = 'Pro';
  static const freeList = [
    'Answers about your day and your weeks',
    'Pauses new bookings with your yes',
    'Keeps what it did',
  ];
  static const proList = [
    'Everything on Free',
    'Reads a patient’s whole history they shared with you, when it switches on',
    'The scribe in your room, when it switches on',
    'Drafted replies in your voice, when patients’ messages do',
  ];
  static const fairUse = 'Fair use: it’s for your own practice. It never reads a patient’s records they didn’t share.';
  static const seePlan = 'See the Pro plan';
}

// ---------------------------------------------------------------------------------------------------------- samples

/// Dr Anjali Mehta's day for the atlas: two seen, one in the room, two here, two booked.
MyDay _sampleDay() {
  final t = istDay(clock.now());
  DateTime at(int token) => DateTime.utc(t.year, t.month, t.day, 4, 30).add(Duration(minutes: 15 * (token - 1)));
  DayVisit v(int token, String name, int age, VisitStatus s) => DayVisit(
    id: 'a$token',
    token: token,
    startsAt: at(token),
    endsAt: at(token).add(const Duration(minutes: 15)),
    visitorName: name,
    visitorAge: age,
    status: s,
  );
  return MyDay(
    placeName: 'Mehta Clinic',
    city: 'Ahmedabad',
    visits: [
      v(1, 'Ravi Patel', 61, VisitStatus.done),
      v(2, 'Kiran Shah', 34, VisitStatus.done),
      v(3, 'Meera Joshi', 29, VisitStatus.inRoom),
      v(4, 'Ishaan Desai', 22, VisitStatus.checkedIn),
      v(5, 'Kamla Sharma', 70, VisitStatus.checkedIn),
      v(6, 'Arjun Nair', 41, VisitStatus.booked),
      v(7, 'Fatima Shaikh', 36, VisitStatus.booked),
    ],
  );
}

List<PracticeWeek> _sampleWeeks() {
  final t = istDay(clock.now());
  final monday = t.subtract(Duration(days: t.weekday - 1));
  return [
    PracticeWeek(week: monday.subtract(const Duration(days: 7)), booked: 52, seen: 49, missed: 2, followUps: 9),
    PracticeWeek(week: monday, booked: 33, seen: 31, missed: 2, followUps: 6, waitMinutes: 12),
  ];
}

MemoryProAssistantService _sampleLog() {
  final now = clock.now();
  return MemoryProAssistantService(
    log: [
      ProLogEntry(ProDid.resumed, now.subtract(const Duration(minutes: 20))),
      ProLogEntry(ProDid.paused, now.subtract(const Duration(hours: 1))),
      ProLogEntry(ProDid.answeredNext, now.subtract(const Duration(hours: 1, minutes: 5))),
      ProLogEntry(ProDid.answeredFollowUps, now.subtract(const Duration(days: 1))),
    ],
  );
}

final List<ScreenEntry> proAssistantScreens = [
  _e('PAI1', 'Your assistant', (c) => const AssistantScreen()),
  _e('PAI1-asked', 'Your assistant: answered, and a pause waiting for your yes', (c) {
    return const AssistantScreen(asked: ['Who’s next?', AssistantWords.pause]);
  }),
  _e('PAI2', 'Drafted replies', (c) => const DraftsScreen()),
  _e('PAI3', 'Automations that ask first', (c) => const AutomationsScreen()),
  _e('PAILOG', 'What your assistant did', (c) => LogScreen(sample: _sampleLog())),
  _e('PAILOG-none', 'What your assistant did: nothing yet', (c) => LogScreen(sample: MemoryProAssistantService())),
  _e('CDS1', 'Ask the evidence', (c) => const EvidenceScreen()),
  _e('AIPLAN', 'Your assistant’s plan', (c) => const AssistantPlanScreen()),
];

// ---------------------------------------------------------------------------------------------------------- PAI1

sealed class _Msg {
  const _Msg();
}

class _Mine extends _Msg {
  const _Mine(this.text);
  final String text;
}

class _Said extends _Msg {
  const _Said(this.text, {this.stale = false});
  final String text;
  final bool stale;
}

class _Safety extends _Msg {
  const _Safety(this.screened);
  final Screened screened;
}

enum _PlanState { asking, done, declined, failed }

class _Plan extends _Msg {
  _Plan(this.pause);
  final bool pause;
  _PlanState state = _PlanState.asking;
}

class _Reading extends _Msg {
  const _Reading();
}

/// PAI1: ask about your day and weeks; pause new bookings with your yes.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key, this.asked = const []});

  /// What was asked before the screen is drawn (the atlas's states).
  final List<String> asked;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _msgs = <_Msg>[];
  bool _busy = false;

  // the atlas's sample world
  late final MyDay _day = _sampleDay();
  late final List<PracticeWeek> _weeks = _sampleWeeks();
  late final MemoryProAssistantService _log = MemoryProAssistantService();

  @override
  void initState() {
    super.initState();
    for (final a in widget.asked) {
      _msgs.add(_Mine(a));
      if (a == AssistantWords.pause) {
        _msgs.add(_Plan(true));
      } else if (proAskFrom(a) case final ask?) {
        _msgs.add(_Said(proAnswer(ask, day: _day, weeks: _weeks)));
      }
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  ProAssistantService get _logs => LiveWorld.read(context)?.pro?.assistant ?? _log;

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      unawaited(
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: porcelainMotion(context) ? PorcelainTimes.glide : const Duration(milliseconds: 1),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  });

  /// Her day, read now; the last read when it can't be reached (said so); null when never read.
  Future<(MyDay?, bool)> _readDay() async {
    final pro = LiveWorld.read(context)?.pro;
    if (pro == null) return (_day, false);
    try {
      final d = await pro.day.day(istDay(clock.now()));
      pro.today = d;
      return (d, false);
    } on Object {
      return (pro.today, pro.today != null);
    }
  }

  Future<(List<PracticeWeek>?, bool)> _readWeeks() async {
    final pro = LiveWorld.read(context)?.pro;
    if (pro == null) return (_weeks, false);
    try {
      final w = await pro.insights.weeks();
      pro.weeks = w;
      return (w, false);
    } on Object {
      return (pro.weeks, pro.weeks != null);
    }
  }

  Future<void> _ask(String typed, {ProAsk? ask}) async {
    final words = typed.trim();
    if (words.isEmpty || _busy) return;
    _text.clear();
    setState(() => _msgs.add(_Mine(words)));
    _toEnd();
    final crisis = screenText(words);
    if (crisis != null) {
      setState(() => _msgs.add(_Safety(crisis)));
      _toEnd();
      return;
    }
    if (ask == null && asksToResume(words)) {
      setState(() => _msgs.add(_Plan(false)));
      _toEnd();
      return;
    }
    if (ask == null && asksToPause(words)) {
      setState(() => _msgs.add(_Plan(true)));
      _toEnd();
      return;
    }
    final what = ask ?? proAskFrom(words);
    if (what == null) {
      setState(() => _msgs.add(const _Said(AssistantWords.cantAnswer)));
      _toEnd();
      return;
    }
    setState(() {
      _busy = true;
      _msgs.add(const _Reading());
    });
    _toEnd();
    final byDay = const {ProAsk.next, ProAsk.waiting, ProAsk.seenToday}.contains(what);
    final (day, dayStale) = byDay ? await _readDay() : (null, false);
    final (weeks, weeksStale) = byDay ? (null, false) : await _readWeeks();
    if (!mounted) return;
    final answer = proAnswer(what, day: day, weeks: weeks);
    setState(() {
      _busy = false;
      _msgs.removeWhere((m) => m is _Reading);
      _msgs.add(_Said(answer, stale: dayStale || weeksStale));
    });
    _toEnd();
    unawaited(_logs.log(what.logged));
  }

  Future<void> _decide(_Plan plan, bool yes) async {
    if (plan.state != _PlanState.asking || _busy) return;
    if (!yes) {
      setState(() => plan.state = _PlanState.declined);
      return;
    }
    setState(() => _busy = true);
    final pro = LiveWorld.read(context)?.pro;
    final word = pro == null ? null : await pro.day.pause(plan.pause ? pauseTill() : null);
    if (!mounted) return;
    setState(() {
      _busy = false;
      plan.state = word == null ? _PlanState.done : _PlanState.failed;
    });
    if (word == null) {
      unawaited(_logs.log(plan.pause ? ProDid.paused : ProDid.resumed));
      pro?.onChanged?.call();
    }
  }

  void _undo(_Plan plan) {
    setState(() => _msgs.add(_Plan(!plan.pause)));
    _toEnd();
  }

  Widget _said(String text, {bool stale = false}) {
    final c = Porcelain.of(context).colors;
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Bubble(text),
          if (stale)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Txt.caption(AssistantWords.stale, color: c.warningDeep),
            ),
        ],
      ),
    );
  }

  Widget _plan(_Plan plan) {
    final c = Porcelain.of(context).colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: PorcelainCard(
        child: Stacked([
          Txt.row(plan.pause ? AssistantWords.pauseAsk : AssistantWords.resumeAsk),
          Txt.sub(plan.pause ? AssistantWords.pauseWhy : AssistantWords.resumeWhy, muted: true),
          switch (plan.state) {
            _PlanState.asking => Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CapsuleButton(
                  label: plan.pause ? AssistantWords.yesPause : AssistantWords.yesResume,
                  busy: _busy,
                  onPressed: () => unawaited(_decide(plan, true)),
                ),
                TextLink(label: AssistantWords.notNow, onPressed: () => unawaited(_decide(plan, false))),
              ],
            ),
            _PlanState.done => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: RisoIcon(RisoGlyph.check, size: 20, color: c.mint, printed: false),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.sub(plan.pause ? AssistantWords.paused : AssistantWords.resumed),
                      if (_msgs.last == plan)
                        TextLink(
                          label: plan.pause ? AssistantWords.resume : AssistantWords.pause,
                          onPressed: () => _undo(plan),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            _PlanState.declined => Txt.sub(AssistantWords.left, muted: true),
            _PlanState.failed => Txt.sub(AssistantWords.failed, color: c.warningDeep),
          },
        ], gap: 10),
      ),
    );
  }

  Widget _safety(Screened s) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: PorcelainCard(
      child: Stacked([
        Txt.sub(s.reply),
        for (final n in s.calls)
          CapsuleButton(
            label: AssistantWords.call(n),
            tone: CapsuleTone.sos,
            expand: true,
            onPressed: () => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: n))),
          ),
      ], gap: 10),
    ),
  );

  Widget _more() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: ListCard(
      children: [
        ListRow(
          title: AssistantWords.cds,
          subtitle: AssistantWords.cdsLine,
          leading: const ProIconCircle(RisoGlyph.records),
          onTap: () => to(context, 'CDS1'),
        ),
        ListRow(
          title: AssistantWords.drafts,
          subtitle: AssistantWords.draftsLine,
          leading: const ProIconCircle(RisoGlyph.chat),
          onTap: () => to(context, 'PAI2'),
        ),
        ListRow(
          title: AssistantWords.automations,
          subtitle: AssistantWords.automationsLine,
          leading: const ProIconCircle(RisoGlyph.clock),
          onTap: () => to(context, 'PAI3'),
        ),
        ListRow(
          title: AssistantWords.did,
          leading: const ProIconCircle(RisoGlyph.check),
          onTap: () => to(context, 'PAILOG'),
        ),
        ListRow(
          title: AssistantWords.plan,
          leading: const ProIconCircle(RisoGlyph.studio),
          onTap: () => to(context, 'AIPLAN'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final bottom = math.max(mq.viewInsets.bottom, mq.padding.bottom) + 14;
    return PorcelainPage(
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 12),
            decoration: BoxDecoration(
              color: c.card,
              border: Border(bottom: BorderSide(color: c.hairline)),
            ),
            child: Row(
              children: [
                BackCircle(onPressed: () => back(context)),
                const SizedBox(width: 12),
                const AMark(size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AssistantWords.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PorcelainText.row.copyWith(color: c.ink),
                      ),
                      Text(
                        AssistantWords.sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PorcelainText.caption.copyWith(color: c.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 16, PorcelainSpace.s5, 16),
              children: [
                _said(AssistantWords.hello),
                _more(),
                const SizedBox(height: 12),
                for (final m in _msgs)
                  switch (m) {
                    _Mine(:final text) => Bubble(text, mine: true),
                    _Said(:final text, :final stale) => _said(text, stale: stale),
                    _Safety(:final screened) => _safety(screened),
                    final _Plan plan => _plan(plan),
                    _Reading() => Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        label: AssistantWords.thinking,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: BreathingDots(color: c.muted),
                        ),
                      ),
                    ),
                  },
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s5, vertical: 6),
            child: Row(
              spacing: 8,
              children: [
                for (final a in ProAsk.values)
                  CapsuleButton(
                    label: a.label,
                    tone: CapsuleTone.white,
                    onPressed: () => unawaited(_ask(a.label, ask: a)),
                  ),
                CapsuleButton(
                  label: AssistantWords.pause,
                  tone: CapsuleTone.white,
                  onPressed: () => unawaited(_ask(AssistantWords.pause)),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 6, PorcelainSpace.s5, bottom),
            child: Row(
              children: [
                Expanded(
                  child: PzInput(controller: _text, hint: AssistantWords.write, onChanged: (_) {}),
                ),
                const SizedBox(width: 8),
                Pressable(
                  onTap: _busy ? null : () => unawaited(_ask(_text.text)),
                  semanticLabel: AssistantWords.send,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: RisoIcon(RisoGlyph.forward, size: 20, color: c.inkOn, printed: false),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- PAILOG

/// PAILOG: what the assistant did, newest first, from the server.
class LogScreen extends StatefulWidget {
  const LogScreen({super.key, this.sample});

  final ProAssistantService? sample;

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  List<ProLogEntry>? _log;
  bool _read = false;

  ProAssistantService get _service =>
      LiveWorld.read(context)?.pro?.assistant ?? widget.sample ?? MemoryProAssistantService();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final service = _service;
    try {
      final got = await service.mine();
      if (mounted) {
        setState(() {
          _log = got;
          _read = true;
        });
      }
    } on Object {
      if (mounted) setState(() => _read = true);
    }
  }

  String _when(DateTime at) {
    final ist = at.toUtc().add(const Duration(hours: 5, minutes: 30));
    final today = istDay(clock.now());
    final h = ist.hour % 12 == 0 ? 12 : ist.hour % 12;
    final time = '$h:${ist.minute.toString().padLeft(2, '0')} ${ist.hour < 12 ? 'am' : 'pm'}';
    // compare the calendar day only (istDay is a UTC date; `ist` is a shifted instant)
    bool same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    if (same(ist, today)) return 'Today, $time';
    if (same(ist, today.subtract(const Duration(days: 1)))) return 'Yesterday, $time';
    return '${ist.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][ist.month - 1]}, $time';
  }

  @override
  Widget build(BuildContext context) {
    final log = _log;
    return DetailScaffold(
      onBack: () => back(context),
      title: AssistantWords.logTitle,
      sections: [
        const Txt.sub(AssistantWords.logLine, muted: true),
        if (log == null && !_read)
          PorcelainCard(
            child: Skeleton(
              label: AssistantWords.logTitle,
              child: Stacked([
                SkeletonLine(style: PorcelainText.row, widthFactor: .7),
                SkeletonLine(style: PorcelainText.sub, widthFactor: .4),
              ], gap: 6),
            ),
          )
        else if (log == null)
          Stacked([
            const OfflinePill(label: AssistantWords.logOffline),
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: 'Try again',
                tone: CapsuleTone.white,
                onPressed: () {
                  setState(() => _read = false);
                  unawaited(_load());
                },
              ),
            ),
          ])
        else if (log.isEmpty)
          const ProNote(title: AssistantWords.logNone, body: AssistantWords.logNoneLine, glyph: RisoGlyph.clock)
        else
          ListCard(
            children: [for (final e in log) ListRow(title: e.did.words, subtitle: _when(e.at), chevron: false)],
          ),
        const Txt.label(AssistantWords.logNoWords, muted: true),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- PAI2

/// PAI2: drafts in her voice for patients' messages; never for a red flag. Drawn with sample messages; switches on
/// with patients' messages.
class DraftsScreen extends StatelessWidget {
  const DraftsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return DetailScaffold(
      onBack: () => back(context),
      title: AssistantWords.draftsTitle,
      sections: [
        const SoonCard(title: AssistantWords.draftsSoon, line: AssistantWords.draftsSoonLine),
        Align(
          alignment: Alignment.centerLeft,
          child: KindPill(label: AssistantWords.sample, palette: PorcelainKind.later.palette(p.colors)),
        ),
        PorcelainCard(
          child: Stacked([
            const Txt.label('Kiran Shah, 34', muted: true),
            const Bubble('Can I come at 6 instead of 5 tomorrow?'),
            const Txt.label(AssistantWords.draftFor, muted: true),
            const Bubble('Yes, 6 works. See you then.', mine: true),
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(label: AssistantWords.sendDraft, tone: CapsuleTone.white, onPressed: () {}),
            ),
          ], gap: 8),
        ),
        PorcelainCard(
          child: Stacked([
            const Txt.label('Ravi Patel, 61', muted: true),
            const Bubble('My chest feels tight since the morning.'),
            ProNote(
              title: AssistantWords.redFlag,
              body: AssistantWords.redFlagLine,
              glyph: RisoGlyph.heart,
              warning: true,
            ),
          ], gap: 8),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- PAI3

/// PAI3: her automations, each asking first before acting for a patient. Drawn; switches on soon.
class AutomationsScreen extends StatelessWidget {
  const AutomationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    Widget rule(String when, String then) => PorcelainCard(
      child: Stacked([
        Txt.label('When', muted: true),
        Txt(when),
        Txt.label('Then', muted: true),
        Txt(then),
        Align(
          alignment: Alignment.centerLeft,
          child: KindPill(label: AssistantWords.asksFirst, palette: p.palette),
        ),
      ], gap: 4),
    );
    return DetailScaffold(
      onBack: () => back(context),
      title: AssistantWords.autoTitle,
      sections: [
        const SoonCard(title: AssistantWords.autoSoon, line: AssistantWords.autoSoonLine),
        rule('A patient says they’re worse the next morning', 'Offer them tomorrow’s first token, and ask me'),
        rule('Your day runs more than 30 minutes late', 'Tell the patients still to come, and ask me'),
        rule('A report you asked for arrives', 'Put it at the top of your day'),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- CDS1

/// CDS1: ask the evidence. Its rules are real (cds.dart); nothing answers until the private AI, a sourced reference
/// and the doctors' panel are in. Crisis words in a question still get the safety lines (CDS-04).
class EvidenceScreen extends StatefulWidget {
  const EvidenceScreen({super.key});

  @override
  State<EvidenceScreen> createState() => _EvidenceScreenState();
}

class _EvidenceScreenState extends State<EvidenceScreen> {
  final _q = TextEditingController();
  CdsShown? _shown;
  bool _asked = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _ask() {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    // nothing answers yet: an empty answer, so only the safety lines can show
    setState(() {
      _shown = cdsShow(q, const []);
      _asked = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    return DetailScaffold(
      onBack: () => back(context),
      title: AssistantWords.cdsTitle,
      sections: [
        const SoonCard(title: AssistantWords.cdsSoon, line: AssistantWords.cdsSoonLine),
        Section(
          AssistantWords.cdsRules,
          child: PorcelainCard(
            child: Stacked([
              for (final (i, r) in AssistantWords.cdsRuleList.indexed)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 28, child: Txt.row('${i + 1}')),
                    Expanded(child: Txt(r)),
                  ],
                ),
            ], gap: 12),
          ),
        ),
        PzInput(controller: _q, hint: AssistantWords.cdsHint, lines: 3, onChanged: (_) => setState(() {})),
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: AssistantWords.send,
            tone: CapsuleTone.white,
            onPressed: _q.text.trim().isEmpty ? null : _ask,
          ),
        ),
        if (shown is CdsSafety)
          PorcelainCard(
            child: Stacked([
              Txt.sub(shown.screened.reply),
              for (final n in shown.screened.calls)
                CapsuleButton(
                  label: AssistantWords.call(n),
                  tone: CapsuleTone.sos,
                  expand: true,
                  onPressed: () => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: n))),
                ),
            ], gap: 10),
          )
        else if (_asked)
          Semantics(liveRegion: true, child: const Txt.sub(AssistantWords.cdsNotYet, muted: true)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- AIPLAN

/// AIPLAN: what the assistant does on Free and what Pro adds, and its fair use.
class AssistantPlanScreen extends StatelessWidget {
  const AssistantPlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    Widget list(String title, List<String> items, {bool pro = false}) => PorcelainCard(
      hero: pro,
      child: Stacked([
        Align(
          alignment: Alignment.centerLeft,
          child: KindPill(label: title, palette: pro ? p.palette : PorcelainKind.later.palette(p.colors)),
        ),
        for (final f in items)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: RisoIcon(RisoGlyph.check, size: 20, color: p.palette.deep, printed: false),
              ),
              const SizedBox(width: 10),
              Expanded(child: Txt(f)),
            ],
          ),
      ], gap: 10),
    );
    return DetailScaffold(
      onBack: () => back(context),
      title: AssistantWords.planTitle,
      sections: [
        list(AssistantWords.free, AssistantWords.freeList),
        list(AssistantWords.pro, AssistantWords.proList, pro: true),
        const Txt.label(AssistantWords.fairUse, muted: true),
        Align(
          alignment: Alignment.centerLeft,
          child: CapsuleButton(
            label: AssistantWords.seePlan,
            tone: CapsuleTone.white,
            onPressed: () => to(context, 'PROPLAN'),
          ),
        ),
      ],
    );
  }
}
