// An OPD token from a hospital's desk, on the patient's own phone (G19 "I have a token already"; deep 01 G19, deep 15
// OS3 and OS4). In the real app it runs on `20261225140000_hospital_opd` (deployed 2026-12-25, HOP-01–HOP-12): the desk
// at a hospital on ApneDoctors OS writes a six-letter code on the slip; the patient types it, sees which hospital,
// doctor and number (never the name) and follows their place: now seeing, how many ahead, about how long, the day's
// tokens as beads. When another doctor of the same department could see them sooner, the hospital asks here, and they
// move only with their yes and that doctor's; saying no keeps their place. In the atlas Pooja Patel's token 20 at
// Sahyog Hospital lives in memory; the drawn G19 and G19-yours keep the sample world.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/opd/opd.dart';
import '../atlas.dart';
import '../kit.dart';
import 'p1_have_token.dart';

const _part = 'A token from the desk';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// The live G19 in the atlas: the slip's code, your place, a move asked, said yes, and a code followed elsewhere.
final List<ScreenEntry> opdScreens = [
  _e('G19-code', 'Your token: type the slip’s code', (c) => LiveOpdJoin(sample: LiveOpd.sample(none: true))),
  _e('G19-place', 'Your token: your place live', (c) => LiveOpdToken(sample: LiveOpd.sample(asked: false))),
  _e('G19-move', 'Your token: a doctor can see you sooner', (c) => LiveOpdToken(sample: LiveOpd.sample())),
  _e(
    'G19-taken',
    'Your token: followed on another phone',
    (c) => LiveOpdJoin(sample: LiveOpd(() => MemoryOpdService(usedElsewhere: true)), code: 'K7M2QP'),
  ),
];

/// G19 and G19-yours: the live pages in the real app, the drawn slip in the atlas.
Widget g19(BuildContext c) => LiveWorld.maybeOf(c)?.opd != null ? const LiveOpdJoin() : const HaveToken();
Widget g19Yours(BuildContext c) =>
    LiveWorld.maybeOf(c)?.opd != null ? const LiveOpdToken() : const HaveToken(at: TkAt.yours);

abstract final class OpdCopy {
  static const title = 'I have a token already';
  static const lead = 'Type the code the desk wrote on your slip. Any case, with or without a space.';
  static const hint = '6 letters and numbers';
  static const find = 'Find my token';
  static String yourToken(OpdPreview p) => 'Token ${p.token} with ${p.doctor}';
  static String where(OpdPreview p) => [p.hospital, ?p.city, ?p.room].join(' · ');
  static const follows =
      'Follow your place on this phone. The hospital sees that you follow it, so it can ask you here before moving you '
      'to another doctor. Nothing else is shared.';
  static const follow = 'Follow my place';
  static const notYours = 'Not my token';

  // G19-yours
  static const placeTitle = 'Your token';
  static String nowSeeing(int n) => 'Now seeing token $n';
  static String ahead(int n, int minutes) => switch (n) {
    0 => 'You’re next.',
    1 => '1 ahead of you, about ${_min(minutes)}.',
    _ => '$n ahead of you, about ${_min(minutes)}.',
  };
  static String turn(String? room) => 'It’s your turn. Go in${room == null ? '' : ' to $room'}.';
  static const inRoom = 'You’re with the doctor.';
  static const seen = 'Seen. Take care.';
  static const missed = 'The desk marked that you didn’t come. If you’re at the hospital, tell the desk.';
  static const cancelled = 'This token was cancelled. If that’s wrong, ask the desk.';
  static String movedHere(int from) => 'Moved here from token $from, with your yes.';
  static String asOf(DateTime t) => 'As of ${_time(t)}.';
  static String sooner(OpdMove m) =>
      '${m.to} can see you in about ${_min(m.minutesThen)} instead of ${_min(m.minutesNow)}.';
  static String soonerLine(OpdMove m) =>
      'Same department${m.room == null ? '' : ', ${m.room}'}. You’d join the end of their queue. Saying no keeps your '
      'place, and you won’t be asked again.';
  static const moveMe = 'Move me';
  static const keep = 'Keep my place';
  static String waitingFor(OpdMove m) => 'You said yes. Waiting for ${m.to} to accept; until then you keep your place.';
  static const stop = 'Stop following on this phone';
  static const stopLine = 'Your place stays, and the code on your slip still works.';
  static const noneTitle = 'No token followed yet';
  static const noneLine = 'Got a slip from a hospital’s desk? Type its code to follow your place here.';
  static const tryAgain = 'Try again';
  static const neverRead = 'Can’t reach ApneDoctors. Check the connection and try again.';

  static String refusal(String? w) => switch (w) {
    'code_wrong' => 'That isn’t a code from today’s slip. Check it, or ask the desk.',
    'code_used' => 'This token is followed on another phone. Ask the desk if that’s wrong.',
    'consent_needed' => 'Agree to your rules first, then follow your token.',
    'already_answered' => 'That’s already answered.',
    'not_found' => 'That token isn’t here any more. Pull to read again.',
    'off' => 'Following a token from the desk switches on soon.',
    _ => neverRead,
  };

  static String _min(int m) => m < 60 ? '$m min' : '${m ~/ 60} h ${m % 60} min';
  static String _time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
  }
}

LiveOpd _opdOf(BuildContext context, LiveOpd? sample) =>
    LiveWorld.maybeOf(context)?.opd ?? sample ?? LiveOpd.sample(none: true);

/// The page's one action with its refusal just above it, where the tap was.
Widget? _docked(BuildContext context, String? said, Widget? action) => said == null
    ? action
    : Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(context).colors.warningDeep)),
          if (action != null) ...[const SizedBox(height: 10), action],
        ],
      );

// ----------------------------------------------------------------------------------------------------------------- G19

/// G19: the slip's code, typed any way; which hospital, doctor and number; Follow my place.
class LiveOpdJoin extends StatefulWidget {
  const LiveOpdJoin({super.key, this.sample, this.code});
  final LiveOpd? sample;

  /// A code already typed (the atlas's states); it's checked at once.
  final String? code;

  @override
  State<LiveOpdJoin> createState() => _LiveOpdJoinState();
}

class _LiveOpdJoinState extends State<LiveOpdJoin> {
  late final _code = TextEditingController(text: widget.code);
  LiveOpd? _o;
  OpdPreview? _found;
  String? _said;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_o != null) return;
    _o = _opdOf(context, widget.sample);
    if (widget.code != null) unawaited(_check());
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await _o!.service.preview(_code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.value case final p?) {
        _found = p;
      } else {
        _said = OpdCopy.refusal(r.word);
      }
    });
  }

  Future<void> _follow() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await _o!.service.join(_code.text);
    if (!mounted) return;
    if (r.value case final id?) {
      _o!.open = id;
      final all = await _o!.service.mine();
      if (!mounted) return;
      if (all.value case final got?) _o!.kept = got;
      setState(() => _busy = false);
      to(context, 'G19-yours');
      return;
    }
    setState(() {
      _busy = false;
      _said = OpdCopy.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _found;
    if (p == null) {
      return DetailScaffold(
        title: OpdCopy.title,
        onBack: () => back(context),
        action: _docked(context, _said, dock(OpdCopy.find, () => unawaited(_check()), busy: _busy)),
        hero: const Txt.sub(OpdCopy.lead, muted: true),
        sections: [PzInput(controller: _code, hint: OpdCopy.hint, big: true)],
      );
    }
    return DetailScaffold(
      title: OpdCopy.title,
      onBack: () => setState(() => _found = null),
      action: _docked(
        context,
        _said,
        dock2(OpdCopy.follow, _busy ? null : () => unawaited(_follow()), OpdCopy.notYours, () {
          setState(() {
            _found = null;
            _code.clear();
          });
        }),
      ),
      hero: Stacked([Txt.title(OpdCopy.yourToken(p)), Txt.sub(OpdCopy.where(p), muted: true)], gap: 4),
      sections: const [Txt.sub(OpdCopy.follows, muted: true)],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- G19-yours

/// G19-yours: your place live (read every 15 s), and a move the hospital asks about, with your yes or no.
class LiveOpdToken extends StatefulWidget {
  const LiveOpdToken({super.key, this.sample});
  final LiveOpd? sample;

  @override
  State<LiveOpdToken> createState() => _LiveOpdTokenState();
}

class _LiveOpdTokenState extends State<LiveOpdToken> {
  LiveOpd? _o;
  LiveOpd get o => _o!;
  Timer? _tick;
  bool _reading = false;
  bool _busy = false;
  String? _failed;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_o != null) return;
    _o = _opdOf(context, widget.sample);
    unawaited(_read());
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    if (_reading) return;
    _reading = true;
    final r = await o.service.mine();
    if (!mounted) return;
    setState(() {
      _reading = false;
      if (r.value case final got?) {
        o.kept = got;
        _failed = null;
      } else {
        _failed = r.word;
      }
    });
  }

  Future<void> _answer(OpdMove m, bool yes) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await o.service.answer(m.id, yes: yes);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = OpdCopy.refusal(r.word);
    });
    await _read();
  }

  Future<void> _stop(OpdToken t) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await o.service.leave(t.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      o.open = null;
      await _read();
    } else {
      setState(() => _said = OpdCopy.refusal(r.word));
    }
  }

  String _state(OpdToken t) => switch (t.status) {
    'called' => OpdCopy.turn(t.room),
    'in_room' => OpdCopy.inRoom,
    'seen' => OpdCopy.seen,
    'missed' => OpdCopy.missed,
    'cancelled' => OpdCopy.cancelled,
    _ => OpdCopy.ahead(t.ahead ?? 0, t.waitMinutes ?? 0),
  };

  @override
  Widget build(BuildContext context) {
    final t = o.openToken;
    if (t == null) {
      return DetailScaffold(
        title: OpdCopy.placeTitle,
        onBack: () => back(context),
        sections: [
          if (o.kept == null && _failed == null)
            const Skeleton(child: SkeletonBlock(height: 160))
          else if (o.kept == null)
            Stacked([
              Txt.sub(OpdCopy.refusal(_failed), muted: true),
              if (_failed != 'off')
                CapsuleButton(label: OpdCopy.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(_read())),
            ])
          else
            Stacked([
              const Txt.row(OpdCopy.noneTitle),
              const Txt.sub(OpdCopy.noneLine, muted: true),
              CapsuleButton(label: OpdCopy.title, onPressed: () => to(context, 'G19')),
            ]),
        ],
      );
    }
    final c = Porcelain.of(context).colors;
    final m = t.move;
    return DetailScaffold(
      title: OpdCopy.placeTitle,
      onBack: () => back(context),
      action: m != null && m.asked
          ? _docked(
              context,
              _said,
              dock2(
                OpdCopy.moveMe,
                _busy ? null : () => unawaited(_answer(m, true)),
                OpdCopy.keep,
                _busy ? null : () => unawaited(_answer(m, false)),
              ),
            )
          : null,
      hero: Stacked([
        Txt.display('${t.token}', tabular: true),
        Txt.row([t.doctor, ?t.room].join(' · ')),
        Txt.sub([t.hospital, ?t.city].join(', '), muted: true),
      ], gap: 4),
      sections: [
        PorcelainCard(
          child: Stacked([
            Row(
              children: [
                if (t.open) ...[const LiveDot(), const SizedBox(width: 8)],
                Expanded(child: Txt.row(_state(t))),
              ],
            ),
            if (t.nowSeeing != null && t.open) Txt.sub(OpdCopy.nowSeeing(t.nowSeeing!), muted: true),
            if (t.movedFrom != null) Txt.sub(OpdCopy.movedHere(t.movedFrom!), muted: true),
            if (t.beads.isNotEmpty) _OpdBeads(t.beads),
            Txt.caption(OpdCopy.asOf(t.asOf)),
          ], gap: 8),
        ),
        if (m != null && m.asked)
          PorcelainCard(
            child: Stacked([Txt.row(OpdCopy.sooner(m)), Txt.sub(OpdCopy.soonerLine(m), muted: true)], gap: 6),
          ),
        if (m != null && !m.asked) PorcelainCard(child: Txt.sub(OpdCopy.waitingFor(m), color: c.muted)),
        if (m == null && _said != null) Semantics(liveRegion: true, child: Txt.sub(_said!, color: c.warningDeep)),
        if (t.open) ...[
          CapsuleButton(
            label: OpdCopy.stop,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: _busy ? null : () => unawaited(_stop(t)),
          ),
          const Txt.caption(OpdCopy.stopLine),
        ],
      ],
    );
  }
}

/// The doctor's day as beads, from the hospital's own line: seen ink, now live, yours sky and ringed, gone faint.
class _OpdBeads extends StatelessWidget {
  const _OpdBeads(this.beads);
  final List<OpdBead> beads;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return ExcludeSemantics(
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final b in beads)
            Container(
              width: b.state == 'you' ? 18 : 12,
              height: b.state == 'you' ? 18 : 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (b.state) {
                  'seen' => c.ink,
                  'now' => c.live,
                  'you' => c.sky,
                  'gone' => c.surface,
                  _ => c.hairline,
                },
                border: switch (b.state) {
                  'you' => Border.all(color: c.skyDeep, width: 2),
                  'gone' => Border.all(color: c.hairline),
                  _ => null,
                },
              ),
            ),
        ],
      ),
    );
  }
}
