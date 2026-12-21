// AP, what your assistant may do. Five things it could do for you, each on its own Off / Ask first / Allowed. The
// living a acts each choice out as you make it, and says exactly what it would say: Off, it closes its eyes ("I won't
// book. I'll show you who has time."); Ask first, it looks at you and waits ("Book Dr Anjali Mehta, Tue 10:30?" with
// Yes and Not now); Allowed, it hops and does it ("Booked. Token 4." with Undo).
//
// The rules (plan, deep 01 AP): Ask first is where everything starts. Messaging a doctor for you is never Allowed:
// it sends your health to a person. Payments are only ever drafted; paying always asks. A teen can't set booking past
// Ask first, and a parent's rules still apply (AP-01). Changed in the middle of a task, the task stops before its next
// step (AP-02). The server checks this table before every step; SOS never depends on it. The same for everyone.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shared/widgets/living_a.dart';
import '../kit.dart';

// ------------------------------------------------------------------------------------------------------------ the rules

/// What the assistant could do for you.
enum ApJob { read, book, pay, message, call }

/// How far it may go.
enum ApLevel { off, ask, allowed }

extension ApJobLook on ApJob {
  String get label => switch (this) {
    ApJob.read => 'Read your records',
    ApJob.book => 'Book visits',
    ApJob.pay => 'Draft payments',
    ApJob.message => 'Message doctors for you',
    ApJob.call => 'Call your fam',
  };

  String get line => switch (this) {
    ApJob.read => 'To answer from your own papers',
    ApJob.book => 'Find a time and hold it',
    ApJob.pay => 'Paying always asks you',
    ApJob.message => 'Always asks: it sends your health to a person',
    ApJob.call => 'Ring someone in your fam',
  };

  RisoGlyph get glyph => switch (this) {
    ApJob.read => RisoGlyph.records,
    ApJob.book => RisoGlyph.ticket,
    ApJob.pay => RisoGlyph.rupee,
    ApJob.message => RisoGlyph.chat,
    ApJob.call => RisoGlyph.phone,
  };
}

extension ApLevelLook on ApLevel {
  String get label => switch (this) {
    ApLevel.off => 'Off',
    ApLevel.ask => 'Ask first',
    ApLevel.allowed => 'Allowed',
  };
}

/// The furthest a job may go: messaging a doctor never past Ask first; a teen's booking never past Ask first (AP-01).
ApLevel apCap(ApJob job, {required bool teen}) => switch (job) {
  ApJob.message => ApLevel.ask,
  ApJob.book when teen => ApLevel.ask,
  _ => ApLevel.allowed,
};

/// Where every job starts: Ask first, so nothing happens without a yes until the person says otherwise.
const apStart = ApLevel.ask;

/// What the assistant would say, for one job at one level.
enum ApSay { told, asks, did }

typedef ApLine = ({String words, ApSay say});

/// In the real app ([live]) the examples name nobody who isn't theirs: "your doctor", and who they'd call.
ApLine apLine(ApJob job, ApLevel level, {bool live = false, String? call}) => switch ((job, level)) {
  (ApJob.read, ApLevel.off) => (words: 'I won’t open your papers. Ask me anything else.', say: ApSay.told),
  (ApJob.read, ApLevel.ask) when live => (words: 'Can I read your last report to answer this?', say: ApSay.asks),
  (ApJob.read, ApLevel.ask) => (words: 'Can I read your blood count from March to answer this?', say: ApSay.asks),
  (ApJob.read, ApLevel.allowed) when live => (words: 'From your last report, as printed: …', say: ApSay.did),
  (ApJob.read, ApLevel.allowed) => (
    words: 'From your blood count, March 2026: haemoglobin 12.8 g/dL, as printed.',
    say: ApSay.did,
  ),
  (ApJob.book, ApLevel.off) => (words: 'I won’t book. I’ll show you who has time.', say: ApSay.told),
  (ApJob.book, ApLevel.ask) when live => (words: 'Book your doctor, Tue 10:30?', say: ApSay.asks),
  (ApJob.book, ApLevel.ask) => (words: 'Book Dr Anjali Mehta, Tue 10:30?', say: ApSay.asks),
  (ApJob.book, ApLevel.allowed) when live => (words: 'Booked your doctor, Tue 10:30.', say: ApSay.did),
  (ApJob.book, ApLevel.allowed) => (words: 'Booked Dr Anjali Mehta, Tue 10:30. Token 4.', say: ApSay.did),
  (ApJob.pay, ApLevel.off) => (words: 'I won’t touch payments.', say: ApSay.told),
  (ApJob.pay, ApLevel.ask) => (words: 'Draft ₹500 for Tuesday’s visit? You pay it yourself.', say: ApSay.asks),
  (ApJob.pay, ApLevel.allowed) => (
    words: 'Drafted ₹500 for Tuesday’s visit. Pay it when you’re ready.',
    say: ApSay.did,
  ),
  (ApJob.message, ApLevel.off) => (words: 'I won’t write to your doctors.', say: ApSay.told),
  (ApJob.message, _) when live => (words: 'Send your doctor “It looks the same today”?', say: ApSay.asks),
  (ApJob.message, _) => (words: 'Send Dr Mehta “The rash looks the same today”?', say: ApSay.asks),
  (ApJob.call, ApLevel.off) => (words: 'I won’t call anyone. SOS still calls.', say: ApSay.told),
  (ApJob.call, ApLevel.ask) => (words: 'Call ${live ? call ?? 'your person' : 'Mumma'} now?', say: ApSay.asks),
  (ApJob.call, ApLevel.allowed) => (words: 'Calling ${live ? call ?? 'your person' : 'Mumma'}…', say: ApSay.did),
};

/// The line for [job] at [level], naming only the person's own people in the real app.
ApLine _say(BuildContext context, ApJob job, ApLevel level) {
  final live = LiveWorld.maybeOf(context);
  return apLine(job, level, live: live != null, call: live?.setup.call?.name);
}

/// Every word on the screen.
abstract final class ApWords {
  static const title = 'What your assistant may do';
  static const line = 'Each one on its own. Change them any time in You.';
  static const yes = 'Yes';
  static const notNow = 'Not now';
  static const undo = 'Undo';
  static const neverPays = 'Whatever you pick, it never pays for you, and SOS always works.';
  static const cont = 'Continue';
  static const teenBook = 'Ask first at most until you’re 18. Your parent’s rules apply too.';
  static const messageCap = 'Never Allowed: a doctor only gets what you said yes to.';
  static const running = 'Booking Dr Anjali Mehta · step 2 of 3';
  static const stopped = 'Stopped before step 3. Nothing was booked.';
  static String locked(ApJob job, ApLevel level) => '${job.label}: ${level.label} isn’t possible';
}

// --------------------------------------------------------------------------------------------------------- the flow

enum ApAt {
  /// Everything at Ask first.
  start,

  /// A teen: booking stops at Ask first (AP-01).
  teen,

  /// A booking running when the person changes their mind (AP-02).
  stop,
}

class AssistantMayFlow extends StatefulWidget {
  const AssistantMayFlow({super.key, this.at = ApAt.start});

  final ApAt at;

  @override
  State<AssistantMayFlow> createState() => AssistantMayState();
}

class AssistantMayState extends State<AssistantMayFlow> {
  late final bool _teen =
      widget.at == ApAt.teen || (context.getInheritedWidgetOfExactType<LiveWorld>()?.me.teen ?? false);
  var _saving = false;

  /// Continue: kept for real in the real app (what it may read goes to the server's assistant settings; the rest is
  /// kept on this phone until the server's table checks each step), then on to notifications.
  Future<void> _keep() async {
    final live = LiveWorld.read(context);
    if (live == null) return to(context, 'G16');
    if (_saving) return;
    setState(() => _saving = true);
    final wrong = await live.save(SaveAssistant({for (final e in _levels.entries) e.key.name: e.value.index}));
    if (!mounted) return;
    setState(() => _saving = false);
    if (wrong == null) to(context, 'G16');
  }

  final _levels = {for (final j in ApJob.values) j: apStart};
  ApJob _focus = ApJob.book;
  String? _locked;

  /// AP-02: a booking in the middle of its steps. Null: none; true: running; false: stopped.
  late bool? _task = widget.at == ApAt.stop ? true : null;

  /// For tests: each job's level.
  Map<ApJob, ApLevel> get levels => Map.unmodifiable(_levels);

  /// For tests: the task's state.
  bool? get task => _task;

  void _set(ApJob job, ApLevel level) {
    final cap = apCap(job, teen: _teen);
    if (level.index > cap.index) {
      HapticFeedback.heavyImpact();
      setState(() {
        _focus = job;
        _locked = job == ApJob.message ? ApWords.messageCap : ApWords.teenBook;
      });
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _focus = job;
      _locked = null;
      final was = _levels[job];
      _levels[job] = level;
      // AP-02: changing booking while a booking runs stops it before its next step.
      if (job == ApJob.book && _task == true && was != level) _task = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 28),
              children: [
                Entrance(
                  index: 0,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BackCircle(onPressed: () => back(context)),
                  ),
                ),
                const SizedBox(height: 14),
                Entrance(
                  index: 1,
                  child: Semantics(
                    header: true,
                    child: Text(ApWords.title, style: PorcelainText.greeting.copyWith(color: c.ink)),
                  ),
                ),
                const SizedBox(height: 8),
                Entrance(
                  index: 2,
                  child: Text(ApWords.line, style: PorcelainText.body.copyWith(color: c.muted)),
                ),
                if (_task != null) ...[const SizedBox(height: 14), Entrance(index: 3, child: _Task(running: _task!))],
                const SizedBox(height: 18),
                Entrance(
                  index: 3,
                  child: _Preview(job: _focus, level: _levels[_focus]!, locked: _locked),
                ),
                const SizedBox(height: 18),
                Entrance(
                  index: 4,
                  child: PorcelainCard(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final j in ApJob.values) ...[
                          if (j.index > 0) Container(height: 1, color: c.hairline),
                          _Row(
                            job: j,
                            level: _levels[j]!,
                            cap: apCap(j, teen: _teen),
                            teen: _teen,
                            focused: j == _focus,
                            onPick: (l) => _set(j, l),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Entrance(
                  index: 5,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const RisoIcon(RisoGlyph.lock, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(ApWords.neverPays, style: PorcelainText.sub.copyWith(color: c.muted)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 6, PorcelainSpace.s5, mq.padding.bottom + 16),
            child: dock(ApWords.cont, _saving ? null : _keep, busy: _saving),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------- the pieces

/// The a, acting the choice out, and what it would say.
class _Preview extends StatelessWidget {
  const _Preview({required this.job, required this.level, required this.locked});

  final ApJob job;
  final ApLevel level;
  final String? locked;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final motion = porcelainMotion(context);
    final live = LiveWorld.maybeOf(context);
    final line = apLine(job, level, live: live != null, call: live?.setup.call?.name);
    final mood = switch (level) {
      ApLevel.off => AMood.asleep,
      ApLevel.ask => AMood.listening,
      ApLevel.allowed => AMood.happy,
    };
    const disc = 64.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          width: disc,
          height: disc,
          decoration: ShapeDecoration(shape: const CircleBorder(), color: c.card, shadows: p.shadows.floatOrb),
          alignment: Alignment.center,
          child: LivingA(key: ValueKey(mood), mood: mood, size: disc * .52, lookAt: .5, eyes: c.brandEyes),
        ),
        const SizedBox(width: 10),
        Expanded(
          // Every line the a could say is laid out unseen, so the space is always the tallest one's and nothing
          // under it moves as the lines change.
          child: Stack(
            alignment: Alignment.bottomLeft,
            children: [
              for (final j in ApJob.values)
                for (final l in ApLevel.values)
                  Visibility.maintain(
                    visible: false,
                    child: ExcludeSemantics(
                      child: _Bubble(heading: '${j.label} · ${l.label}', line: _say(context, j, l), locked: null),
                    ),
                  ),
              Visibility.maintain(
                visible: false,
                child: ExcludeSemantics(
                  child: _Bubble(heading: job.label, line: _say(context, job, level), locked: ApWords.teenBook),
                ),
              ),
              AnimatedSwitcher(
                duration: motion ? PorcelainTimes.quick : const Duration(microseconds: 1),
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, .12), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
                layoutBuilder: (current, previous) =>
                    Stack(alignment: Alignment.bottomLeft, children: [...previous, ?current]),
                child: _Bubble(
                  key: ValueKey('$job-$level-$locked'),
                  heading: '${job.label} · ${level.label}',
                  line: line,
                  locked: locked,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What the assistant would say, as it would say it: a told line, a question with Yes / Not now, or done with Undo.
class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.heading, required this.line, required this.locked});

  final String heading;
  final ApLine line;
  final String? locked;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final l = locked;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.hairline),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(PorcelainRadius.card),
          topRight: Radius.circular(PorcelainRadius.card),
          bottomRight: Radius.circular(PorcelainRadius.card),
          bottomLeft: Radius.circular(6),
        ),
        boxShadow: p.shadows.floatCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heading.toUpperCase(), style: PorcelainText.caption.copyWith(color: c.muted, letterSpacing: .6)),
          const SizedBox(height: 6),
          Text(l ?? line.words, style: PorcelainText.row.copyWith(color: c.ink)),
          if (l == null && line.say != ApSay.told) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: switch (line.say) {
                ApSay.asks => [const _Chip(ApWords.yes, ink: true), const _Chip(ApWords.notNow)],
                _ => [const _Chip(ApWords.undo)],
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// A button as the assistant would show it, drawn here only to show what happens (it does nothing on this screen).
class _Chip extends StatelessWidget {
  const _Chip(this.label, {this.ink = false});

  final String label;
  final bool ink;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: ShapeDecoration(
          shape: StadiumBorder(side: ink ? BorderSide.none : BorderSide(color: c.hairlineStrong)),
          color: ink ? c.ink : c.card,
        ),
        child: Text(
          label,
          style: PorcelainText.label.copyWith(color: ink ? c.inkOn : c.ink, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// One job: its mark, what it is, and its three-way capsule.
class _Row extends StatelessWidget {
  const _Row({
    required this.job,
    required this.level,
    required this.cap,
    required this.teen,
    required this.focused,
    required this.onPick,
  });

  final ApJob job;
  final ApLevel level;
  final ApLevel cap;
  final bool teen;
  final bool focused;
  final ValueChanged<ApLevel> onPick;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final note = job == ApJob.book && teen ? ApWords.teenBook : job.line;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RisoIcon(job.glyph, size: 26, printed: level != ApLevel.off),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.label,
                      style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                    ),
                    Text(note, style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Three(job: job, level: level, cap: cap, onPick: onPick),
        ],
      ),
    );
  }
}

/// Off / Ask first / Allowed, the ink thumb gliding to the chosen one; a part past the cap is faint with a lock.
class _Three extends StatelessWidget {
  const _Three({required this.job, required this.level, required this.cap, required this.onPick});

  final ApJob job;
  final ApLevel level;
  final ApLevel cap;
  final ValueChanged<ApLevel> onPick;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final motion = porcelainMotion(context);
    final glide = motion ? PorcelainTimes.quick : const Duration(microseconds: 1);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.stack1),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: glide,
              curve: Curves.easeOutBack,
              alignment: Alignment(-1 + level.index.toDouble(), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / 3,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.ink),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final l in ApLevel.values)
                Expanded(
                  child: Semantics(
                    selected: l == level,
                    enabled: l.index <= cap.index,
                    child: Pressable(
                      onTap: () => onPick(l),
                      semanticLabel: l.index <= cap.index ? '${job.label}: ${l.label}' : ApWords.locked(job, l),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: PorcelainSize.touchMin),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (l.index > cap.index) ...[
                                RisoIcon(RisoGlyph.lock, size: 14, printed: false, color: c.faint),
                                const SizedBox(width: 4),
                              ],
                              Flexible(
                                child: AnimatedDefaultTextStyle(
                                  duration: glide,
                                  textAlign: TextAlign.center,
                                  style: PorcelainText.label.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: l == level
                                        ? c.inkOn
                                        : l.index > cap.index
                                        ? c.faint
                                        : c.ink,
                                  ),
                                  child: Text(l.label),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A booking in the middle of its steps; changing booking stops it before the next one (AP-02).
class _Task extends StatelessWidget {
  const _Task({required this.running});

  final bool running;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: running ? c.card : c.lilac,
          borderRadius: BorderRadius.circular(PorcelainRadius.chip),
          border: Border.all(color: running ? c.hairline : c.lilac),
        ),
        child: Row(
          children: [
            if (running) const LiveDot() else RisoIcon(RisoGlyph.check, size: 18, color: c.lilacDeep, printed: false),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                running ? ApWords.running : ApWords.stopped,
                style: PorcelainText.sub.copyWith(color: running ? c.ink : c.lilacDeep, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
