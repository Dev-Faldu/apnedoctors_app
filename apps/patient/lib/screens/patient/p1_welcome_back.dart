// Welcome back (G5; plan/deep/01-getting-in.md, Porcelain 6a, board O4). The phone already knows you, so your face or
// fingerprint is the key. The a waits in its white disc inside a ring of sixty fine ticks, like a lock's dial, with a
// faint light travelling round it; it glances about and its shadow breathes. Continue, and the ticks light one after
// another as the phone reads you; it's you, they turn mint from the top, a ring spreads, a check lands, the a smiles
// and your day opens. What changed while you were away is counted there, on Today, never here. Nothing about your
// health is on this page: someone else holding the phone sees a first name, a masked number and a lock.
//
// G5-01: the phone's fingerprints or Face ID changed, so a code this once. G5-02: none set up, so a code. Signed out
// by the system: a calm white banner and a code. G5-03: an account on hold is said only after the unlock, so nobody
// learns it from a locked phone.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/about_you/helpline.dart';
import '../../shared/legal.dart';
import '../../shared/widgets/living_a.dart';
import '../kit.dart';
import '../sample.dart';

/// Which moment of Welcome back the page shows.
enum WbAt {
  /// Waiting for your face or fingerprint.
  rest,

  /// The unlock, playing on its own (the atlas's G5-unlock).
  unlock,

  /// The system signed you out to keep things safe: a code brings you back.
  ended,

  /// G5-01: the phone's fingerprints (or Face ID) changed since you last unlocked, so a code this once.
  changed,

  /// G5-02: nothing set up on the phone to unlock with, so a code.
  none,

  /// G5-03: it's you, and the account is on hold: said only after the unlock.
  hold,
}

abstract final class WbWords {
  static String title(String name) => name.isEmpty ? 'Welcome back' : 'Welcome back, $name';
  static const hidden = 'Nothing about your health shows until you sign in.';
  static String key({required bool face}) => face ? 'Continue with Face ID' : 'Continue with fingerprint';
  static const number = 'Use my phone number';
  static String notYou(String name) => 'Not $name?';
  static const itsYou = 'It’s you. Opening your day';
  static const ended = 'You were signed out to keep things safe';
  static const sendCode = 'Send me a code';
  static const another = 'Use another account';
  static String changed({required bool face}) => face
      ? 'Face ID changed on this phone, so we’ll send a code this once.'
      : 'Your phone’s fingerprints changed, so we’ll send a code this once.';
  static String none({required bool face}) => face
      ? 'Face ID isn’t set up on this phone, so we’ll send a code.'
      : 'There’s no fingerprint on this phone, so we’ll send a code.';
  static const hold = 'Your account is on hold';
  static const holdLine = 'While it’s on hold, ApneDoctors can’t be used with this account.';
  static const holdAsk =
      'To ask about it, write to our grievance officer, ${Legal.grievanceOfficer}, at ${Legal.grievanceEmail}.';
  static const emergency = 'In an emergency, call 112';
  static const signOut = 'Sign out';
  static const removeLine = 'Nothing of this account stays on the phone. The account itself stays safe.';
  static const remove = 'Remove from this phone';
}

/// Whose account, in the real app (X12, signed out by the system): the first name, the number masked, and what the
/// page's buttons do there. Left out, the sample person (the atlas).
class WbWho {
  const WbWho({
    required this.first,
    required this.masked,
    required this.ending,
    required this.onCode,
    required this.onAnother,
    required this.onRemove,
  });

  final String first;

  /// The number as the page shows it (`+91 98•••••210`); empty when this phone remembers none.
  final String masked;

  /// The last three digits, for a screen reader.
  final String ending;

  /// Send me a code: Sign in with the remembered number.
  final VoidCallback onCode;

  /// Use another account.
  final VoidCallback onAnother;

  /// Not you? Remove from this phone.
  final VoidCallback onRemove;
}

class WelcomeBack extends ConsumerStatefulWidget {
  const WelcomeBack({super.key, this.at = WbAt.rest, this.face, this.who});

  final WbAt at;

  /// The real person and the real app's ways on; left out, the sample person.
  final WbWho? who;

  /// Face ID (iPhone) or a fingerprint (Android); left out, the phone it runs on decides.
  final bool? face;

  @override
  ConsumerState<WelcomeBack> createState() => _WelcomeBackState();
}

enum _Phase { rest, reading, open, held, code }

class _WelcomeBackState extends ConsumerState<WelcomeBack> with TickerProviderStateMixin {
  /// The light travelling round the ring, and the disc's shadow breathing (one round in 4.2 s).
  late final _idle = AnimationController(vsync: this, duration: PorcelainTimes.rotate);

  /// The ticks lighting one after another while the phone reads you.
  late final _read = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));

  /// It's you: the ticks turn, the ring spreads, the check lands.
  late final _yes = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  late var _phase = switch (widget.at) {
    WbAt.rest || WbAt.unlock || WbAt.hold => _Phase.rest,
    WbAt.ended || WbAt.changed || WbAt.none => _Phase.code,
  };

  Timer? _beat;
  var _started = false;

  bool get _face => widget.face ?? defaultTargetPlatform == TargetPlatform.iOS;

  String get _name => widget.who?.first ?? Sample.me;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = porcelainMotion(context);
    if (motion && _phase == _Phase.rest) {
      if (!_idle.isAnimating) _idle.repeat();
    } else {
      _idle.stop();
    }
    if (!_started && (widget.at == WbAt.unlock || widget.at == WbAt.hold)) {
      _started = true;
      _beat = Timer(Duration(milliseconds: motion ? 700 : 0), _unlock);
    }
  }

  @override
  void dispose() {
    _beat?.cancel();
    _idle.dispose();
    _read.dispose();
    _yes.dispose();
    super.dispose();
  }

  /// The phone reads you (local_auth until the backend layer; here the sample says yes), then the account decides:
  /// your day, or the hold (G5-03).
  Future<void> _unlock() async {
    if (_phase != _Phase.rest || !mounted) return;
    final motion = porcelainMotion(context);
    _idle.stop();
    setState(() => _phase = _Phase.reading);
    if (motion) {
      await _read.forward();
    } else {
      _read.value = 1;
    }
    if (!mounted) return;
    final held = widget.at == WbAt.hold;
    setState(() => _phase = held ? _Phase.held : _Phase.open);
    if (motion) {
      unawaited(_yes.forward());
    } else {
      _yes.value = 1;
    }
    if (held) return;
    _beat = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) to(context, 'TODAY-back');
    });
  }

  Future<void> _notYou() => showPorcelainSheet<void>(
    context,
    title: WbWords.notYou(_name),
    builder: (sheet) {
      final c = Porcelain.of(sheet).colors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(WbWords.removeLine, style: PorcelainText.body.copyWith(color: c.muted)),
          const SizedBox(height: 20),
          CapsuleButton(
            label: WbWords.remove,
            large: true,
            expand: true,
            onPressed: () {
              Navigator.of(sheet).pop();
              final remove = widget.who?.onRemove;
              remove != null ? remove() : to(context, 'OP2');
            },
          ),
          const SizedBox(height: 10),
          CapsuleButton(
            label: WbWords.another,
            tone: CapsuleTone.white,
            large: true,
            expand: true,
            onPressed: () {
              Navigator.of(sheet).pop();
              final another = widget.who?.onAnother;
              another != null ? another() : to(context, 'G6');
            },
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final call = ref.read(diallerProvider);
    final held = _phase == _Phase.held;
    final busy = _phase == _Phase.reading || _phase == _Phase.open;
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    // The key gives way on a short phone, with the banner, and at large text.
    final size = (mq.size.height * (widget.at == WbAt.ended ? .25 : .3)).clamp(big ? 136.0 : 150.0, 236.0);

    final String? note = switch (widget.at) {
      WbAt.changed => WbWords.changed(face: _face),
      WbAt.none => WbWords.none(face: _face),
      _ => null,
    };

    final Widget line = switch (_phase) {
      _Phase.open => Row(
        key: const ValueKey('open'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              WbWords.itsYou,
              textAlign: TextAlign.center,
              style: PorcelainText.body.copyWith(color: c.ink),
            ),
          ),
          const SizedBox(width: 8),
          BreathingDots(color: c.mintDeep),
        ],
      ),
      _Phase.held => Text(
        WbWords.holdLine,
        key: const ValueKey('held'),
        textAlign: TextAlign.center,
        style: PorcelainText.body.copyWith(color: c.muted),
      ),
      _ => Text(
        note ?? WbWords.hidden,
        key: ValueKey(note),
        textAlign: TextAlign.center,
        style: PorcelainText.body.copyWith(color: note == null ? c.muted : c.ink),
      ),
    };

    final Widget actions = switch (_phase) {
      _Phase.held => Column(
        key: const ValueKey('held'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CapsuleButton(label: WbWords.signOut, large: true, expand: true, onPressed: () => to(context, 'OP2')),
          const SizedBox(height: 6),
          Center(
            child: TextLink(label: WbWords.emergency, onPressed: () => call('112')),
          ),
        ],
      ),
      _Phase.code => Column(
        key: const ValueKey('code'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          dock2(
            WbWords.sendCode,
            widget.who?.onCode ?? () => to(context, 'G4'),
            WbWords.another,
            widget.who?.onAnother ?? () => to(context, 'G6'),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextLink(label: WbWords.notYou(_name), onPressed: _notYou),
          ),
        ],
      ),
      _ => IgnorePointer(
        key: const ValueKey('key'),
        ignoring: busy,
        child: AnimatedOpacity(
          opacity: busy ? .45 : 1,
          duration: PorcelainTimes.quick,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CapsuleButton(
                label: WbWords.key(face: _face),
                icon: RisoGlyph.lock,
                large: true,
                expand: true,
                onPressed: _unlock,
              ),
              const SizedBox(height: 10),
              CapsuleButton(
                label: WbWords.number,
                tone: CapsuleTone.white,
                large: true,
                expand: true,
                onPressed: () => to(context, 'G4'),
              ),
              const SizedBox(height: 6),
              Center(
                child: TextLink(label: WbWords.notYou(_name), onPressed: _notYou),
              ),
            ],
          ),
        ),
      ),
    };

    final banner = widget.at == WbAt.ended;
    final content = Column(
      children: [
        Entrance(
          index: 0,
          child: _Key(size: size, idle: _idle, read: _read, yes: _yes, phase: _phase, motion: porcelainMotion(context)),
        ),
        const SizedBox(height: 22),
        Entrance(
          index: 1,
          child: Semantics(
            header: true,
            child: _Swap(
              child: Text(
                held ? WbWords.hold : WbWords.title(_name),
                key: ValueKey(held),
                textAlign: TextAlign.center,
                style: PorcelainText.greeting.copyWith(color: c.ink),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (widget.who?.masked.isEmpty != true)
          Entrance(
            index: 2,
            child: _Account(
              held: held,
              name: _name,
              phone: widget.who?.masked ?? Sample.phone,
              ending: widget.who?.ending ?? '210',
            ),
          ),
        const SizedBox(height: 14),
        Entrance(
          index: 3,
          child: Semantics(liveRegion: true, child: _Swap(child: line)),
        ),
        if (held) ...[
          const SizedBox(height: 18),
          PorcelainCard(
            child: Text(WbWords.holdAsk, style: PorcelainText.sub.copyWith(color: c.ink)),
          ),
        ],
      ],
    );
    final dockPad = EdgeInsets.fromLTRB(PorcelainSpace.s5, 8, PorcelainSpace.s5, math.max(mq.padding.bottom, 12));
    final top = math.max(mq.padding.top, 16.0) + 16;
    final dock = Entrance(index: 4, child: _Swap(child: actions));

    // Large text: everything in one page that scrolls, the actions at its foot, so the buttons never crowd it out.
    if (big) {
      return PorcelainPage(
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, top, PorcelainSpace.s5, dockPad.bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (banner) ...[const _Banner(text: WbWords.ended), const SizedBox(height: 20)],
              content,
              const SizedBox(height: 28),
              dock,
            ],
          ),
        ),
      );
    }

    // The key and the greeting sit in the middle of what's left above the actions; the banner stays at the top.
    return PorcelainPage(
      body: Column(
        children: [
          if (banner)
            Padding(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, top, PorcelainSpace.s5, 0),
              child: const Entrance(index: 0, child: _Banner(text: WbWords.ended)),
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final pad = EdgeInsets.fromLTRB(PorcelainSpace.s5, banner ? 16 : top, PorcelainSpace.s5, 12);
                return SingleChildScrollView(
                  padding: pad,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: math.max(0.0, box.maxHeight - pad.vertical)),
                    child: Center(child: content),
                  ),
                );
              },
            ),
          ),
          Padding(padding: dockPad, child: dock),
        ],
      ),
    );
  }
}

/// One thing changing into the next: the old fades out quickly, then the new fades in where it stood, top-aligned,
/// so two lines never sit on top of each other.
class _Swap extends StatelessWidget {
  const _Swap({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: PorcelainTimes.glide,
    reverseDuration: PorcelainTimes.quick,
    switchInCurve: const Interval(.45, 1, curve: Curves.easeOut),
    switchOutCurve: Curves.easeIn,
    layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
    child: child,
  );
}

/// The calm white banner when the system ended the session: a lock and one sentence, no alarm.
class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: ShapeDecoration(
        color: c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
          side: BorderSide(color: c.hairline),
        ),
        shadows: p.shadows.floatCard,
      ),
      child: Row(
        children: [
          const RisoIcon(RisoGlyph.lock, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Whose account: the initial and the number, masked. Nothing else about the person.
class _Account extends StatelessWidget {
  const _Account({required this.held, required this.name, required this.phone, required this.ending});

  final bool held;
  final String name;
  final String phone;
  final String ending;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Semantics(
      label: '$name, number ending $ending',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(5, 5, 16, 5),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Initial(name.isEmpty ? '•' : name, size: 30, kind: held ? PorcelainKind.later : PorcelainKind.fam),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                phone,
                style: PorcelainText.label.copyWith(color: c.muted, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The key: the a in its white disc inside a ring of sixty ticks.
class _Key extends StatelessWidget {
  const _Key({
    required this.size,
    required this.idle,
    required this.read,
    required this.yes,
    required this.phase,
    required this.motion,
  });

  final double size;
  final Animation<double> idle;
  final Animation<double> read;
  final Animation<double> yes;
  final _Phase phase;
  final bool motion;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final held = phase == _Phase.held;
    final disc = size * .48;
    final mood = switch (phase) {
      _Phase.reading => AMood.listening,
      _Phase.open => AMood.happy,
      _ => AMood.breathing,
    };
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([idle, read, yes]),
            builder: (context, _) {
              // The shadow breathes with the light's round: in and out, a soft sine.
              final b = (1 - math.cos(idle.value * 2 * math.pi)) / 2;
              final y = Curves.easeOutCubic.transform(yes.value);
              final pop = Curves.elasticOut.transform(((yes.value - .35) / .65).clamp(0.0, 1.0));
              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  CustomPaint(
                    size: Size.square(size),
                    painter: _TickRing(
                      base: c.hairlineStrong,
                      ink: c.ink,
                      lit: held ? c.lilacDeep : c.mintDeep,
                      print: held ? c.lilacPrint : c.mintPrint,
                      fill: phase == _Phase.rest ? 0 : (phase == _Phase.code ? 0 : read.value),
                      turn: y,
                      glint: phase == _Phase.rest && motion ? idle.value : null,
                      pulse: held ? 0 : yes.value,
                    ),
                  ),
                  Container(
                    width: disc,
                    height: disc,
                    decoration: ShapeDecoration(
                      shape: const CircleBorder(),
                      color: c.card,
                      shadows: [for (final s in p.shadows.floatOrb) s.scale(1 + .22 * b)],
                    ),
                    alignment: Alignment.center,
                    child: LivingA(mood: mood, size: disc * .5, lookAt: .5, eyes: c.brandEyes),
                  ),
                  if (phase == _Phase.open)
                    Positioned(
                      left: size / 2 + disc * .28,
                      top: size / 2 + disc * .22,
                      child: Transform.scale(
                        scale: pop,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: ShapeDecoration(
                            shape: CircleBorder(side: BorderSide(color: c.card, width: 3)),
                            color: c.mint,
                          ),
                          alignment: Alignment.center,
                          child: RisoIcon(RisoGlyph.check, size: 18, color: c.mintDeep),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Sixty ticks round the disc. At rest they're faint, with one soft light travelling clockwise and a tail behind it.
/// While the phone reads you they light in ink from the top, one after another (`fill`); it's you, and they turn
/// from the top in the same order (`turn`) to mint, each with its pastel print a hair offset (riso), while a ring
/// spreads out and fades (`pulse`). On hold they turn lilac and nothing spreads.
class _TickRing extends CustomPainter {
  _TickRing({
    required this.base,
    required this.ink,
    required this.lit,
    required this.print,
    required this.fill,
    required this.turn,
    required this.glint,
    required this.pulse,
  });

  final Color base;
  final Color ink;
  final Color lit;
  final Color print;
  final double fill;
  final double turn;
  final double? glint;
  final double pulse;

  static const _n = 60;
  static const _tail = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.width / 2 - 16;
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2;
    for (var i = 0; i < _n; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / _n;
      final dir = Offset(math.cos(a), math.sin(a));
      final on = (i + 1) / _n <= fill + 1e-6;
      var len = 8.0;
      var colour = base;
      if (on) {
        len = 13;
        // The turn sweeps clockwise from the top, a few ticks soft at its edge.
        final t = ((turn * (_n + _tail) - i) / _tail).clamp(0.0, 1.0);
        if (t > 0) {
          canvas.drawLine(
            centre + dir * (r - len / 2) + const Offset(1.6, 1.6),
            centre + dir * (r + len / 2) + const Offset(1.6, 1.6),
            pen..color = print.withValues(alpha: t),
          );
        }
        colour = Color.lerp(ink, lit, t)!;
      } else if (glint case final g?) {
        final k = (g * _n - i) % _n;
        if (k >= 0 && k < _tail) {
          final f = 1 - k / _tail;
          colour = Color.lerp(base, ink.withValues(alpha: .55), f * f)!;
          len = 8 + 3 * f * f;
        }
      }
      canvas.drawLine(centre + dir * (r - len / 2), centre + dir * (r + len / 2), pen..color = colour);
    }
    if (pulse > 0 && pulse < 1) {
      final e = Curves.easeOutCubic.transform(pulse);
      canvas.drawCircle(
        centre,
        r + 4 + 12 * e,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * (1 - e)
          ..color = lit.withValues(alpha: .7 * (1 - e)),
      );
    }
  }

  @override
  bool shouldRepaint(_TickRing old) =>
      old.fill != fill ||
      old.turn != turn ||
      old.glint != glint ||
      old.pulse != pulse ||
      old.lit != lit ||
      old.base != base ||
      old.ink != ink;
}
