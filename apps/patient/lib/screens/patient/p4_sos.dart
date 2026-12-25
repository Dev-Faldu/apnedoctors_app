// SOS (plan Part 4, deep 09, look 6d; board SOS). No AI and no network stand between a person and an emergency number:
// hold for 3 seconds to call 112 (a screen reader's double tap calls at once), what to say while calling, a fall or crash
// with a 30-second countdown, what your people see, I'm safe now, the card on the lock screen, nearest emergency rooms
// with their load only where the hospital is on ApneDoctors OS, and Tele-MANAS 14416 as a direct dial.

import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/about_you/helpline.dart';
import '../../features/book/book.dart' show locationSourceProvider;
import '../../features/card/card.dart' show EmergencyCard;
import '../../features/companion/companion.dart' show CompanionCopy;
import '../../features/parent/parent.dart' show openerProvider;
import '../atlas.dart';
import '../kit.dart';

part 'p4_sos_live.dart';

const _part = 'SOS';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> sosScreens = [
  _e('SOS1', 'Hold to call', (c) => const SosHoldPage()),
  _e('SOS1-calling', 'Calling 112', (c) => const SosHoldPage(calling: true)),
  _e('SOS2', 'What to say while calling', (c) => _sos(c, const LiveSosWhatToSayPage(), const SosWhatToSayPage())),
  _e('SOS3', 'A fall or crash was detected', (c) => const SosFallPage()),
  _e('SOS4', 'What your people see', (c) => const SosContactPage()),
  _e('SOS5', 'I’m safe now', (c) => _sos(c, const LiveSosSafePage(), const SosSafePage())),
  _e('SOS6', 'Your card on the lock screen', (c) => _sos(c, const LiveSosLockCardPage(), const SosLockCardPage())),
  _e('SOS7', 'Nearest emergency rooms', (c) => const SosRoomsPage()),
  _e('SOS8', 'Tele-MANAS 14416', (c) => const SosTeleManasPage()),
];

/// The sample person's medical ID, as on her card (GS7).
abstract final class SosSample {
  static const name = 'Priya Sharma';
  static const blood = 'B+';
  static const allergies = ['Penicillin'];
  static const conditions = '“Asthma since school, inhaler in my bag”';
  static const call = 'Mumma (Asha Sharma) +91 98250 •• •14';
  static const address = 'Near Vastrapur Lake, Vastrapur, Ahmedabad 380015';
  static const coords = '23.0365° N, 72.5293° E';
}

/// The phone glyph from the SOS board.
class _PhoneMark extends StatelessWidget {
  const _PhoneMark({this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _PhonePainter(Color(0xFFFFFFFF)));
}

class _PhonePainter extends CustomPainter {
  const _PhonePainter(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final path = Path()
      ..moveTo(6.5, 3.5)
      ..lineTo(9.5, 3.5)
      ..lineTo(11, 7.5)
      ..lineTo(9, 8.8)
      ..arcToPoint(const Offset(14.2, 14), radius: const Radius.circular(10), clockwise: false)
      ..lineTo(15.5, 12)
      ..lineTo(19.5, 13.5)
      ..lineTo(19.5, 16.5)
      ..arcToPoint(const Offset(17.5, 18.5), radius: const Radius.circular(2))
      ..arcToPoint(const Offset(4.5, 5.5), radius: const Radius.circular(16), clockwise: false)
      ..arcToPoint(const Offset(6.5, 3.5), radius: const Radius.circular(2))
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_PhonePainter old) => old.colour != colour;
}

/// The Emergency pill from the board.
class _EmergencyPill extends StatelessWidget {
  const _EmergencyPill();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: c.sosSoft, borderRadius: BorderRadius.circular(15)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: c.sos, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            'Emergency',
            style: PorcelainText.caption.copyWith(color: c.ink, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _Initial extends StatelessWidget {
  const _Initial(this.text, this.kind);
  final String text;
  final PorcelainKind kind;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final pal = kind.palette(p.colors);
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: pal.fill,
        shape: BoxShape.circle,
        border: Border.all(color: p.colors.card, width: 2),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: PorcelainText.caption.copyWith(color: pal.deep, fontWeight: FontWeight.w700),
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------- SOS1, SOS5

class SosHoldPage extends ConsumerStatefulWidget {
  const SosHoldPage({super.key, this.calling = false});

  /// The atlas's held moment: already calling.
  final bool calling;

  @override
  ConsumerState<SosHoldPage> createState() => _SosHoldPageState();
}

class _SosHoldPageState extends ConsumerState<SosHoldPage> with SingleTickerProviderStateMixin {
  late final _hold = AnimationController(vsync: this, duration: const Duration(seconds: 3))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) unawaited(_call());
    });
  late var _calling = widget.calling;

  Future<void> _call() async {
    if (_calling) return;
    unawaited(HapticFeedback.heavyImpact());
    setState(() => _calling = true);
    await ref.read(diallerProvider)('112');
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    return PorcelainPage(
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, mq.padding.top + 16, PorcelainSpace.s5, mq.padding.bottom + 24),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                BackCircle(icon: RisoGlyph.close, onTap: () => back(context)),
                const _EmergencyPill(),
              ],
            ),
            if (!_calling) ...[
              const SizedBox(height: 36),
              Semantics(
                header: true,
                child: Text(
                  'Hold for 3 seconds\nto call 112',
                  textAlign: TextAlign.center,
                  style: PorcelainText.greeting.copyWith(color: c.ink),
                ),
              ),
              const SizedBox(height: 36),
              Semantics(
                button: true,
                label: 'Hold to call 112',
                hint: 'Double tap calls at once',
                onTap: () => unawaited(_call()),
                excludeSemantics: true,
                child: GestureDetector(
                  onLongPressStart: (_) => _hold.forward(),
                  onLongPressEnd: (_) {
                    if (!_hold.isCompleted) unawaited(_hold.reverse());
                  },
                  onTapDown: (_) => _hold.forward(),
                  onTapUp: (_) {
                    if (!_hold.isCompleted) unawaited(_hold.reverse());
                  },
                  onTapCancel: () {
                    if (!_hold.isCompleted) unawaited(_hold.reverse());
                  },
                  child: SizedBox.square(
                    dimension: 248,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _HoldRing(_hold, c.sosSoft, c.sos),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Container(
                            decoration: BoxDecoration(
                              color: c.sos,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: c.sos.withValues(alpha: .6),
                                  blurRadius: 50,
                                  offset: const Offset(0, 24),
                                  spreadRadius: -18,
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const _PhoneMark(),
                                const SizedBox(height: 6),
                                Text(
                                  '112',
                                  textScaler: TextScaler.noScaling,
                                  style: PorcelainText.display.copyWith(
                                    color: const Color(0xFFFFFFFF),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 60),
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(color: c.sos, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: const _PhoneMark(size: 44),
              ),
              const SizedBox(height: 26),
              Semantics(
                liveRegion: true,
                child: Text('Calling 112', style: PorcelainText.greeting.copyWith(color: c.ink)),
              ),
              const SizedBox(height: 8),
              Text(
                'Papa and Ba can see where you are.',
                textAlign: TextAlign.center,
                style: PorcelainText.body.copyWith(color: c.muted),
              ),
              const SizedBox(height: 22),
              CapsuleButton(label: 'I’m safe now', onPressed: () => to(context, 'SOS5')),
              const SizedBox(height: 10),
              CapsuleButton(label: 'What to say', tone: CapsuleTone.white, onPressed: () => to(context, 'SOS2')),
            ],
            const SizedBox(height: 34),
            PorcelainCard(
              child: Row(
                children: [
                  const SizedBox(
                    width: 56,
                    height: 32,
                    child: Stack(
                      children: [
                        _Initial('Ba', PorcelainKind.fam),
                        Positioned(left: 24, child: _Initial('Pa', PorcelainKind.visit)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Txt.sub(
                      _calling
                          ? 'Ba and Papa have a text with where you are.'
                          : 'We’ll also tell Ba and Papa, and share where you are.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => unawaited(ref.read(diallerProvider)('14416')),
              child: Semantics(
                button: true,
                child: Text.rich(
                  TextSpan(
                    text: 'Not an emergency, but need to talk? ',
                    style: PorcelainText.body.copyWith(color: c.muted),
                    children: [
                      TextSpan(
                        text: 'Call 14416',
                        style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HoldRing extends CustomPainter {
  _HoldRing(this.t, this.track, this.fill) : super(repaint: t);
  final Animation<double> t;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 6;
    final o = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(o, r, p..color = track);
    if (t.value > 0) {
      canvas.drawArc(Rect.fromCircle(center: o, radius: r), -1.5708, 6.2832 * t.value, false, p..color = fill);
    }
  }

  @override
  bool shouldRepaint(_HoldRing old) => old.track != track || old.fill != fill;
}

/// The close circle (SOS has no back arrow: it closes).
class BackCircle extends StatelessWidget {
  const BackCircle({super.key, required this.icon, required this.onTap});
  final RisoGlyph icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return Semantics(
      button: true,
      label: 'Close',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: p.colors.card, shape: BoxShape.circle, boxShadow: p.shadows.floatChrome),
          alignment: Alignment.center,
          child: RisoIcon(icon, size: 20, color: p.colors.ink, printed: false),
        ),
      ),
    );
  }
}

class SosSafePage extends StatelessWidget {
  const SosSafePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: PorcelainKind.report.palette(c).fill, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: RisoIcon(RisoGlyph.check, size: 44, color: PorcelainKind.report.palette(c).deep, printed: false),
      ),
      title: 'Your people know you’re safe.',
      line: 'Ba and Papa got “Priya is safe now”. Sharing where you are has stopped.',
      actions: [CapsuleButton(label: 'Back to Today', expand: true, onPressed: () => to(context, 'TODAY'))],
      onClose: () => back(context),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- SOS2

class SosWhatToSayPage extends StatelessWidget {
  const SosWhatToSayPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'What to say',
    hero: const Txt.sub('Read this out. It was worked out on this phone, so it works without data.', muted: true),
    sections: [
      Section(
        'Where you are',
        child: PorcelainCard(
          child: Stacked([
            const Txt.title(SosSample.address),
            Txt.sub(SosSample.coords, tabular: true, muted: true),
          ], gap: 6),
        ),
      ),
      Section(
        'Your medical ID',
        child: PorcelainCard(
          child: Stacked([
            Txt.headline('Blood group ${SosSample.blood}'),
            Txt.sub('Allergies: ${SosSample.allergies.join(', ')}'),
            const Txt.sub('In your words: ${SosSample.conditions}'),
            const Txt.sub('Call: ${SosSample.call}', muted: true),
          ], gap: 6),
        ),
      ),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------------- SOS3

class SosFallPage extends ConsumerStatefulWidget {
  const SosFallPage({super.key});

  @override
  ConsumerState<SosFallPage> createState() => _SosFallPageState();
}

class _SosFallPageState extends ConsumerState<SosFallPage> with SingleTickerProviderStateMixin {
  late final _count = AnimationController(vsync: this, duration: const Duration(seconds: 30));
  var _left = 30;
  var _okay = false;

  @override
  void initState() {
    super.initState();
    _count.addListener(() {
      final left = 30 - (_count.value * 30).floor();
      if (left != _left) setState(() => _left = left);
    });
    _count.addStatusListener((s) {
      if (s == AnimationStatus.completed && !_okay) unawaited(_callNow());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_count.isAnimating && !_count.isCompleted && !MediaQuery.disableAnimationsOf(context)) {
      unawaited(_count.forward());
    }
  }

  Future<void> _callNow() async {
    _count.stop();
    SemanticsService.sendAnnouncement(View.of(context), 'Calling 112', TextDirection.ltr);
    await ref.read(diallerProvider)('112');
    if (mounted) to(context, 'SOS2');
  }

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: SizedBox.square(
        dimension: 140,
        child: Stack(
          alignment: Alignment.center,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: const Size.square(140),
                painter: _HoldRing(ReverseAnimation(_count), c.sosSoft, c.sos),
              ),
            ),
            RepaintBoundary(
              child: Text('$_left', style: PorcelainText.display.copyWith(color: c.sos)),
            ),
          ],
        ),
      ),
      title: _okay ? 'Glad you’re okay.' : 'Are you okay?',
      line: _okay ? 'Nothing was sent. Your watch noticed a hard fall.' : 'Your watch noticed a hard fall. If you don’t answer, we call 112, text Ba and Papa where you are, and show your medical ID.',
      actions: _okay
          ? [CapsuleButton(label: 'Back to Today', expand: true, onPressed: () => to(context, 'TODAY'))]
          : [
              CapsuleButton(
                label: 'I’m okay',
                tone: CapsuleTone.white,
                large: true,
                expand: true,
                onPressed: () => setState(() {
                  _okay = true;
                  _count.stop();
                }),
              ),
              const SizedBox(height: 10),
              CapsuleButton(label: 'Call now', large: true, expand: true, onPressed: () => unawaited(_callNow())),
            ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- SOS4

class SosContactPage extends StatelessWidget {
  const SosContactPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Priya used SOS',
    hero: const Txt.sub(
      'What Ba sees: a private page from a link Priya’s phone sent. It updates every 30 seconds and stops when she’s '
      'safe, or after 4 hours.',
      muted: true,
    ),
    sections: [
      PorcelainCard(
        child: Stacked([
          const Row(
            children: [
              LiveDot(),
              SizedBox(width: 8),
              Expanded(child: Txt.sub('Live, as of 10:31 am')),
            ],
          ),
          const Txt.title(SosSample.address),
          Txt.sub(SosSample.coords, tabular: true, muted: true),
          const SoonCard(
            title: 'The live map',
            line: 'Switches on with a map service. The address and directions work now.',
          ),
        ], gap: 8),
      ),
      Section(
        'Her medical ID',
        child: Stacked([
          Txt.sub('Blood group ${SosSample.blood} · Allergies: ${SosSample.allergies.join(', ')}'),
          const Txt.sub(SosSample.conditions, muted: true),
        ], gap: 4),
      ),
    ],
    action: dock2('Call Priya', () {}, 'Call 112', () {}),
  );
}

// ------------------------------------------------------------------------------------------------------------- SOS6

class SosLockCardPage extends StatelessWidget {
  const SosLockCardPage({super.key});

  static const _text =
      'Priya Sharma. Blood group B+. Allergies: Penicillin. In my words: asthma since school, inhaler in my bag. '
      'Call Mumma (Asha Sharma).';

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your card on the lock screen',
    hero: const Txt.sub(
      'Apps can’t write into your phone’s own Medical ID, so here are the words to add yourself. Responders can open it '
      'without unlocking.',
      muted: true,
    ),
    sections: [
      PorcelainCard(child: Txt.sub(_text)),
      const Section(
        'On iPhone',
        child: Txt.sub('Health → your photo → Medical ID → Edit → paste → Show When Locked.', muted: true),
      ),
      const Section(
        'On Android',
        child: Txt.sub('Settings → Safety and emergency → Medical information → paste.', muted: true),
      ),
      const SoonCard(title: 'A lock-screen widget', line: 'Your card as a widget switches on with the phone builds.'),
    ],
    action: dock('Copy the words', () => unawaited(Clipboard.setData(const ClipboardData(text: _text)))),
  );
}

// ------------------------------------------------------------------------------------------------------------- SOS7

class SosRoomsPage extends StatelessWidget {
  const SosRoomsPage({super.key});

  static const _rooms = [
    ('Sahyog Hospital', '1.8 km', 'Busy now: about 40 minutes (from its ER board)'),
    ('Civil Hospital, Asarwa', '6.2 km', 'Load unknown'),
    ('Shalby Hospital', '3.1 km', 'Load unknown'),
  ];

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Nearest emergency rooms',
    hero: const Txt.sub(
      'Open 24 hours. Load shows only for hospitals on ApneDoctors OS. In danger right now? Call 112.',
      muted: true,
    ),
    sections: [
      for (final (name, far, load) in _rooms)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PorcelainCard(
            child: Stacked([
              Txt.title(name),
              Txt.sub('$far as the crow flies', muted: true),
              Txt.sub(load, muted: load == 'Load unknown'),
              Row(
                children: [
                  Expanded(
                    child: CapsuleButton(label: 'Directions', expand: true, onPressed: () {}),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CapsuleButton(label: 'Call', tone: CapsuleTone.white, expand: true, onPressed: () {}),
                  ),
                ],
              ),
            ], gap: 6),
          ),
        ),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------------- SOS8

class SosTeleManasPage extends ConsumerWidget {
  const SosTeleManasPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final call = ref.read(diallerProvider);
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: PorcelainRole.mind.palette(c).fill, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: RisoIcon(RisoGlyph.phone, size: 44, color: PorcelainRole.mind.palette(c).deep, printed: false),
      ),
      title: 'You don’t have to carry this alone.',
      line: 'Tele-MANAS is free, any time, in your language. A trained person answers. Nothing in between.',
      actions: [
        CapsuleButton(label: 'Call 14416', large: true, expand: true, onPressed: () => unawaited(call('14416'))),
        const SizedBox(height: 10),
        CapsuleButton(
          label: 'In danger right now? 112',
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
