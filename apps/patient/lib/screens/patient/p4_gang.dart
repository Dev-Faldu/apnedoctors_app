// The organ companion, your body's group chat (plan Part 4, deep 09, look 6d; board Your body's chat), and two of the
// mind's screens (MN2 one slow minute, MN3 what's coming; the mind part stays out of the real app until the founder
// asks). Organs are small drawn marks in pastel circles, no faces. Scripted lines only, each free of diagnosis, medicine
// and diet words (tested); the crisis screen runs on everything typed first; symptoms step back to a real doctor.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/about_you/helpline.dart';
import '../../shared/safety_screen.dart';
import '../atlas.dart';
import '../kit.dart';

const _part = 'Your body’s chat';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> gangScreens = [
  _e('GANG1', 'Your body’s group chat', (c) => const GangChatPage()),
  _e('GANG2', 'An organ’s page', (c) => const OrganPage()),
  _e('GANG3', 'Breathe with Gut', (c) => const SlowMinutePage(gut: true)),
  _e('GANG4', 'Hand-off to a real doctor', (c) => const GangChatPage(start: 'my head hurts since morning')),
  _e('GANG5', 'The crisis screen', (c) => const GangCrisisPage()),
  _e('GANG6', 'The gang’s settings', (c) => const GangSettingsPage()),
  ScreenEntry('MN2', 'One slow minute', (c) => const SlowMinutePage(), part: 'ApneDoctors Mind'),
  ScreenEntry('MN3', 'What’s coming', (c) => const MindComingPage(), part: 'ApneDoctors Mind'),
];

enum Organ {
  heart('Heart', RisoGlyph.heart, PorcelainKind.fam),
  brain('Brain', RisoGlyph.brain, PorcelainKind.later),
  gut('Gut', RisoGlyph.gut, PorcelainKind.now),
  eyes('Eyes', RisoGlyph.eyes, PorcelainKind.visit);

  const Organ(this.label, this.glyph, this.kind);
  final String label;
  final RisoGlyph glyph;
  final PorcelainKind kind;
}

/// An organ's mark in its pastel circle (no face).
class OrganMark extends StatelessWidget {
  const OrganMark(this.organ, {super.key, this.size = 36});
  final Organ organ;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pal = organ.kind.palette(Porcelain.of(context).colors);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: RisoIcon(organ.glyph, size: size * .53, color: pal.deep, print: pal.print, alive: true),
    );
  }
}

/// The gang's scripted lines (the board's, and replies), every one checked by [gangLineIsClean] in tests.
abstract final class GangLines {
  static const opening = [
    (Organ.heart, '7,800 steps yesterday. I felt every one. Proud of us.'),
    (Organ.brain, 'Also you slept at 2:14 am. We need to talk.'),
    (Organ.eyes, 'Six hours of screen. Blink for me once?'),
    (null, 'ok ok, phone away by 11 tonight'),
    (Organ.gut, 'Screenshotting this.'),
  ];
  static const more = (Organ.heart, 'You took the stairs twice. Tiny, but I noticed.');
  static const stressed = (Organ.brain, 'Same. Want one slow minute with Gut? No talking, just breathing.');
  static const doctor = 'This one’s for a real doctor';
  static const doctorLine = 'We’re just organs with opinions. A doctor can actually help with this.';
  static const fun = 'Just for fun, not medical advice. A real doctor is one tap away.';
  static const all = [...opening, more, stressed];
}

/// Words that would make an organ sound like a doctor or a diet coach; no line may hold one (GANG-01).
const _offLimits = [
  'diagnos',
  'disease',
  'infection',
  'tablet',
  'mg',
  'dose',
  'medicine',
  'calorie',
  'kcal',
  'weight',
  'diet',
  'kg',
  'streak',
  'syndrome',
  'disorder',
  'deficien',
  'cure',
];

bool gangLineIsClean(String s) => !_offLimits.any((w) => s.toLowerCase().contains(w));

/// Words that move a chat towards symptoms: the organs step back (GANG4).
final _symptoms = RegExp(
  r'\b(hurts?|pain|fever|cough|rash|bleed\w*|dizz\w*|vomit\w*|headache|breathless|swollen|lump|period\s+pain|itch\w*)\b',
  caseSensitive: false,
);

bool gangHandsOff(String s) => _symptoms.hasMatch(s);

// ------------------------------------------------------------------------------------------------------- GANG1, GANG4

class GangChatPage extends StatefulWidget {
  const GangChatPage({super.key, this.start});

  /// The atlas's held moment: something already typed.
  final String? start;

  @override
  State<GangChatPage> createState() => _GangChatPageState();
}

class _Msg {
  const _Msg(this.organ, this.text, {this.handOff = false});
  final Organ? organ;
  final String text;
  final bool handOff;
}

class _GangChatPageState extends State<GangChatPage> {
  final _input = TextEditingController();
  final _msgs = <_Msg>[for (final (o, t) in GangLines.opening) _Msg(o, t)];

  @override
  void initState() {
    super.initState();
    if (widget.start case final s?) _say(s);
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _say(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    // the crisis screen first, always: no organ voice on it (GANG5)
    if (screenText(text) case final hit? when hit.kind != ScreenKind.low) {
      _input.clear();
      to(context, 'GANG5');
      return;
    }
    _msgs.add(_Msg(null, text));
    if (gangHandsOff(text) || text == 'Talk to a doctor') {
      _msgs.add(const _Msg(null, GangLines.doctor, handOff: true));
    } else if (text == 'I’m stressed') {
      _msgs.add(_Msg(GangLines.stressed.$1, GangLines.stressed.$2));
    } else {
      _msgs.add(_Msg(GangLines.more.$1, GangLines.more.$2));
    }
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, mq.padding.top + 16, PorcelainSpace.s5, 16),
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => to(context, 'GANG6'),
                      child: const SizedBox(
                        width: 84,
                        height: 36,
                        child: Stack(
                          children: [
                            OrganMark(Organ.heart, size: 30),
                            Positioned(left: 18, child: OrganMark(Organ.brain, size: 30)),
                            Positioned(left: 36, child: OrganMark(Organ.gut, size: 30)),
                            Positioned(left: 54, child: OrganMark(Organ.eyes, size: 30)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(header: true, child: const Txt.title('Your body’s chat')),
                          const Txt.caption('Heart, Brain, Gut, Eyes and you'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(16)),
                  child: Txt.caption(GangLines.fun),
                ),
                const SizedBox(height: 14),
                for (final m in _msgs) ...[
                  if (m.handOff)
                    PorcelainCard(
                      child: Stacked([
                        const Txt.row(GangLines.doctor),
                        const Txt.sub(GangLines.doctorLine, muted: true),
                        CapsuleButton(label: 'Find care', expand: true, onPressed: () => to(context, 'F3')),
                      ], gap: 8),
                    )
                  else if (m.organ == null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: mq.size.width * .72),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(20)),
                        child: Text(m.text, style: PorcelainText.body.copyWith(color: c.inkOn)),
                      ),
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        GestureDetector(onTap: () => to(context, 'GANG2'), child: OrganMark(m.organ!, size: 32)),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: c.card,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: c.hairline),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Txt.caption(m.organ!.label),
                                Text(m.text, style: PorcelainText.body.copyWith(color: c.ink)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 0, PorcelainSpace.s5, mq.padding.bottom + 12),
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final q in const ['Tell me more', 'I’m stressed', 'Talk to a doctor'])
                      PzChip(q, kind: PorcelainKind.now, onTap: () => setState(() => _say(q))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: PzInput(controller: _input, hint: 'Say something to the gang'),
                    ),
                    const SizedBox(width: 8),
                    CapsuleButton(label: 'Send', onPressed: () => setState(() => _say(_input.text))),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ GANG2

class OrganPage extends StatefulWidget {
  const OrganPage({super.key, this.organ = Organ.heart});
  final Organ organ;

  @override
  State<OrganPage> createState() => _OrganPageState();
}

class _OrganPageState extends State<OrganPage> {
  var _steps = true;
  var _sleep = false;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: widget.organ.label,
    hero: Row(
      children: [
        OrganMark(widget.organ, size: 80),
        const SizedBox(width: 16),
        const Expanded(child: Txt.sub('What it said this week, and what it may read.', muted: true)),
      ],
    ),
    sections: [
      Section(
        'This week',
        child: Stacked([
          for (final t in [
            '7,800 steps yesterday. I felt every one. Proud of us.',
            'You took the stairs twice. Tiny, but I noticed.',
          ])
            PorcelainCard(child: Txt.sub(t)),
        ]),
      ),
      Section(
        'What it may read',
        child: Stacked([
          ToggleRow(
            'Steps',
            subtitle: 'From your phone or watch',
            on: _steps,
            onChanged: (v) => setState(() => _steps = v),
          ),
          ToggleRow('Sleep times', on: _sleep, onChanged: (v) => setState(() => _sleep = v)),
        ], gap: 0),
      ),
    ],
    action: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CapsuleButton(
          label: 'Talk to a real doctor',
          tone: CapsuleTone.white,
          large: true,
          onPressed: () => to(context, 'F3'),
        ),
      ],
    ),
  );
}

// ------------------------------------------------------------------------------------------------------------ GANG5

class GangCrisisPage extends ConsumerWidget {
  const GangCrisisPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final call = ref.read(diallerProvider);
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: c.sosSoft, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: RisoIcon(RisoGlyph.heart, size: 44, color: c.ink, printed: false),
      ),
      title: 'You matter. Talk to someone now.',
      line: 'Tele-MANAS is free, any time, in your language. In danger right now? Call 112.',
      actions: [
        CapsuleButton(label: 'Call 14416', large: true, expand: true, onPressed: () => unawaited(call('14416'))),
        const SizedBox(height: 10),
        CapsuleButton(
          label: 'Call 112',
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () => unawaited(call('112')),
        ),
      ],
      onClose: () => back(context),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ GANG6

class GangSettingsPage extends StatefulWidget {
  const GangSettingsPage({super.key});

  @override
  State<GangSettingsPage> createState() => _GangSettingsPageState();
}

class _GangSettingsPageState extends State<GangSettingsPage> {
  var _on = true;
  final _who = {for (final o in Organ.values) o: true};
  var _twice = false;
  var _steps = true;
  var _sleep = false;
  var _doses = false;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'The gang’s settings',
    hero: const Txt.sub('On unless you turn it off. At most twice a day, never in your quiet hours.', muted: true),
    sections: [
      ToggleRow('Your body’s chat', on: _on, onChanged: (v) => setState(() => _on = v)),
      Section(
        'Who talks',
        child: Stacked([
          for (final o in Organ.values)
            ListRow(
              leading: OrganMark(o),
              title: o.label,
              trailing: PzToggle(on: _who[o]!, label: o.label, onChanged: (v) => setState(() => _who[o] = v)),
              onTap: () => setState(() => _who[o] = !_who[o]!),
              chevron: false,
            ),
        ], gap: 0),
      ),
      Section(
        'How often',
        child: Row(
          children: [
            Expanded(
              child: CapsuleButton(
                label: 'Once a day',
                tone: _twice ? CapsuleTone.white : CapsuleTone.ink,
                expand: true,
                onPressed: () => setState(() => _twice = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CapsuleButton(
                label: 'Twice a day',
                tone: _twice ? CapsuleTone.ink : CapsuleTone.white,
                expand: true,
                onPressed: () => setState(() => _twice = true),
              ),
            ),
          ],
        ),
      ),
      Section(
        'What they may read',
        child: Stacked([
          ToggleRow('Steps', on: _steps, onChanged: (v) => setState(() => _steps = v)),
          ToggleRow('Sleep times', on: _sleep, onChanged: (v) => setState(() => _sleep = v)),
          ToggleRow('Doses you marked', on: _doses, onChanged: (v) => setState(() => _doses = v)),
        ], gap: 0),
      ),
      const Txt.sub('Quiet hours come from your day: 11:30 pm to 7:00 am.', muted: true),
    ],
  );
}

// --------------------------------------------------------------------------------------------------------- MN2, GANG3

class SlowMinutePage extends StatefulWidget {
  const SlowMinutePage({super.key, this.gut = false});

  /// Gut leads the breath (GANG3).
  final bool gut;

  @override
  State<SlowMinutePage> createState() => _SlowMinutePageState();
}

class _SlowMinutePageState extends State<SlowMinutePage> with TickerProviderStateMixin {
  // 4 s in, 6 s out: one breath every 10 s, six in a minute
  late final _breath = AnimationController(vsync: this, duration: const Duration(seconds: 10));
  late final _minute = AnimationController(vsync: this, duration: const Duration(minutes: 1));
  late final _size = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: .62, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 4),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: .62).chain(CurveTween(curve: Curves.easeInOut)), weight: 6),
  ]).animate(_breath);
  late final _inWord = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(1), weight: 4),
    TweenSequenceItem(tween: ConstantTween(0), weight: 6),
  ]).animate(_breath);
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || MediaQuery.disableAnimationsOf(context)) return;
    _started = true;
    unawaited(_breath.repeat());
    unawaited(_minute.forward());
  }

  @override
  void dispose() {
    _breath.dispose();
    _minute.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mind = PorcelainRole.mind.palette(c);
    const light = Color(0xFFF2F2F4);
    return FullMoment(
      ground: c.mindNight,
      hero: SizedBox.square(
        dimension: 220,
        child: Stack(
          alignment: Alignment.center,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: const Size.square(220),
                painter: _MinuteRing(_minute, mind.fill.withValues(alpha: .25), mind.fill),
              ),
            ),
            RepaintBoundary(
              child: ScaleTransition(
                scale: _size,
                child: Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(color: mind.fill, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: widget.gut ? const OrganMark(Organ.gut, size: 64) : null,
                ),
              ),
            ),
          ],
        ),
      ),
      title: widget.gut ? 'Breathe with Gut' : 'One slow minute',
      line: 'In for four, out for six. It works without internet.',
      actions: [
        SizedBox(
          height: 30,
          child: Stack(
            alignment: Alignment.center,
            children: [
              FadeTransition(
                opacity: _inWord,
                child: Text('Breathe in', style: PorcelainText.title.copyWith(color: light)),
              ),
              FadeTransition(
                opacity: ReverseAnimation(_inWord),
                child: Text('Breathe out', style: PorcelainText.title.copyWith(color: light)),
              ),
            ],
          ),
        ),
      ],
      onClose: () => back(context),
    );
  }
}

class _MinuteRing extends CustomPainter {
  _MinuteRing(this.t, this.track, this.fill) : super(repaint: t);
  final Animation<double> t;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(o, r, p..color = track);
    canvas.drawArc(Rect.fromCircle(center: o, radius: r), -math.pi / 2, 2 * math.pi * t.value, false, p..color = fill);
  }

  @override
  bool shouldRepaint(_MinuteRing old) => old.track != track || old.fill != fill;
}

// ------------------------------------------------------------------------------------------------------------- MN3

class MindComingPage extends StatelessWidget {
  const MindComingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mind = PorcelainRole.mind.palette(Porcelain.of(context).colors);
    return Porcelain(
      data: Porcelain.of(context).withRole(PorcelainRole.mind),
      child: DetailScaffold(
        title: 'What’s coming',
        hero: const Txt.sub(
          'A calm place for your mind, with verified psychologists. We’re taking the time to get it right.',
          muted: true,
        ),
        sections: [
          for (final (t, s) in const [
            ('Talk to a verified psychologist', 'By video, in your language'),
            ('One slow minute', 'Works without internet'),
            ('Your journal', 'Kept only on this phone'),
          ])
            ListRow(
              leading: const IconCircle(glyph: RisoGlyph.moon, kind: PorcelainKind.later),
              title: t,
              subtitle: s,
              chevron: false,
            ),
          const SizedBox(height: 16),
          Text('Crisis help is never behind a paywall.', style: PorcelainText.title.copyWith(color: mind.deep)),
          const Txt.sub('Tele-MANAS 14416 and 112 are on every plan, always.', muted: true),
        ],
      ),
    );
  }
}
