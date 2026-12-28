// A doctor's shorts in the real app (plan/deep/13 P8a–P8c), on the live `shorts` functions and Storage
// (20261228180000_shorts): write what you'll say, record it on this phone with the script beside the lens (720p H.264
// at a capped bitrate: the file is small as it records), your script becomes your captions and is checked by Studio's
// rules (exactly one line to look at: change it, or keep it with a reason the team reads), then it's sent: your first
// five and any kept line go to the ApneDoctors team first. P8-mine lists them with where each stands. And TS-shorts, the
// team's review.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/discover/shorts.dart';
import '../../features/discover/video.dart';
import '../../features/pro/studio.dart' show oneLineToLook;
import '../kit.dart';
import '../patient/p4_shorts_live.dart' show ShortCard;
import 'pro_kit.dart';

enum _Step { write, record, captions, sent }

/// P8a → P8b → P8c → sent, one page that changes step by step.
class LiveShortStudio extends StatefulWidget {
  const LiveShortStudio({super.key, this.sample});

  final LiveShorts? sample;

  @override
  State<LiveShortStudio> createState() => _LiveShortStudioState();
}

class _LiveShortStudioState extends State<LiveShortStudio> {
  var _step = _Step.write;
  String? _topic;
  final _title = TextEditingController();
  final _script = TextEditingController();
  List<String> _lines = const [];
  int _line = 0;

  ShortCamera? _camera;
  String? _cameraWord;
  var _recording = false;
  var _seconds = 0;
  Timer? _timer;
  ({String file, int seconds})? _take;

  String? _keptLine;
  final _reason = TextEditingController();
  var _keeping = false;
  var _busy = false;
  String? _said;
  Short? _sent;

  // the sample is kept once: the entry builds a new one each time the route rebuilds
  late final LiveShorts? _sample = widget.sample;

  LiveShorts? get _live => _sample ?? LiveWorld.maybeOf(context)?.shorts;

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_camera?.close());
    _title.dispose();
    _script.dispose();
    _reason.dispose();
    super.dispose();
  }

  bool get _canRecord =>
      _topic != null && _title.text.trim().length >= 3 && _script.text.trim().replaceAll('\n', ' ').length >= 20;

  Future<void> _toCamera() async {
    _lines = [
      for (final l in _script.text.split('\n'))
        if (l.trim().isNotEmpty) l.trim(),
    ];
    final cam = (_live?.camera ?? DrawnShortCamera.new)();
    setState(() {
      _step = _Step.record;
      _line = 0;
      _camera = cam;
    });
    final w = await cam.open();
    if (mounted) setState(() => _cameraWord = w);
  }

  Future<void> _record() async {
    final cam = _camera;
    if (cam == null) return;
    if (!_recording) {
      final w = await cam.start();
      if (!mounted) return;
      setState(() {
        _cameraWord = w;
        _recording = w == null;
        _seconds = 0;
        _take = null;
        _said = null;
      });
      if (w == null) {
        _timer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted) return;
          setState(() => _seconds++);
          if (_seconds >= shortMaxSeconds) unawaited(_record());
        });
      }
      return;
    }
    _timer?.cancel();
    final take = await cam.stop();
    if (!mounted) return;
    setState(() {
      _recording = false;
      if (take != null && take.seconds < shortMinSeconds) {
        _said = ShortWords.tooShortTake;
      } else {
        _take = take;
      }
    });
  }

  Future<void> _correct(int i) async {
    await showPorcelainSheet<void>(
      context,
      title: 'Correct this line',
      builder: (_) => ProEditField(
        text: _lines[i],
        lines: 2,
        onSave: (t) {
          if (t.trim().isNotEmpty) setState(() => _lines = [..._lines]..[i] = t.trim());
        },
      ),
    );
  }

  Future<void> _post() async {
    final take = _take;
    final live = _live;
    if (take == null || live == null || _busy) return;
    setState(() {
      _busy = true;
      _said = ShortWords.sending;
    });
    final r = await live.service.post(
      ShortDraft(
        topic: _topic!,
        title: _title.text,
        lines: _lines,
        file: take.file,
        seconds: take.seconds,
        keptLine: _keptLine,
        keepReason: _keptLine == null ? null : _reason.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _sent = r.value;
        _step = _Step.sent;
        live.mine = null;
        _said = null;
      } else {
        _said = ShortWords.refusal(r.word);
      }
    });
  }

  @override
  Widget build(BuildContext context) => switch (_step) {
    _Step.write => _write(context),
    // the Camera pattern is the same by day and night: white band and buttons on the camera's own ground
    _Step.record => PorcelainScope(
      mode: PorcelainMode.day,
      child: Builder(builder: _recordPage),
    ),
    _Step.captions => _captions(context),
    _Step.sent => _sentPage(context),
  };

  Widget _write(BuildContext context) => DetailScaffold(
    onBack: () => back(context),
    title: ShortWords.writeTitle,
    hero: const Txt.sub(ShortWords.writeLine, muted: true),
    sections: [
      Section(
        ShortWords.topic,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in shortTopics)
              PzChip(t, on: _topic == t, kind: PorcelainKind.visit, onTap: () => setState(() => _topic = t)),
          ],
        ),
      ),
      PzInput(controller: _title, hint: ShortWords.titleHint, onChanged: (_) => setState(() {})),
      PzInput(controller: _script, hint: ShortWords.scriptHint, lines: 6, onChanged: (_) => setState(() {})),
    ],
    action: dock(ShortWords.toCamera, _canRecord ? () => unawaited(_toCamera()) : null),
  );

  Widget _recordPage(BuildContext context) {
    final mq = MediaQuery.of(context);
    final c = Porcelain.of(context).colors;
    final cam = _camera;
    final big = MediaQuery.textScalerOf(context).scale(16) > 22;
    final from = big ? _line : (_line - 1).clamp(0, _lines.length);
    final end = (_line + (big ? 1 : 2)).clamp(0, _lines.length);
    final band = Semantics(
      label: 'The script',
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.card.withValues(alpha: .86),
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = from; i < end; i++)
              Pressable(
                onTap: () => setState(() => _line = i),
                semanticLabel: _lines[i],
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    _lines[i],
                    style: (i == _line ? PorcelainText.row : PorcelainText.body).copyWith(
                      color: i == _line ? c.ink : c.muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_cameraWord != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PorcelainCard(child: Txt.sub(ShortWords.cameraOff, color: c.errorDeep)),
          ),
        if (_said != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PorcelainCard(child: Txt.sub(_said!)),
          ),
        PorcelainCard(child: Txt.row(ShortWords.recording(_recording ? _seconds : (_take?.seconds ?? 0)))),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            if (_take == null)
              // on the camera's dark ground the main button is white, as in the Camera pattern
              CapsuleButton(
                label: _recording ? ShortWords.stop : ShortWords.record,
                tone: CapsuleTone.white,
                large: true,
                onPressed: cam == null || _cameraWord != null ? null : () => unawaited(_record()),
              )
            else ...[
              CapsuleButton(
                label: ShortWords.retake,
                tone: CapsuleTone.white,
                onPressed: () => setState(() {
                  _take = null;
                  _line = 0;
                }),
              ),
              CapsuleButton(
                label: ShortWords.useThis,
                tone: CapsuleTone.white,
                large: true,
                onPressed: () => setState(() => _step = _Step.captions),
              ),
            ],
            if (!_recording && _take == null && _line < _lines.length - 1)
              CapsuleButton(label: 'Next line', tone: CapsuleTone.white, onPressed: () => setState(() => _line++)),
          ],
        ),
      ],
    );
    return ColoredBox(
      color: cameraScene,
      child: Stack(
        children: [
          Positioned.fill(child: cam?.preview() ?? const SizedBox.shrink()),
          Positioned.fill(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s5, vertical: 16),
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: BackCircle(
                          onPressed: () {
                            if (_recording) return;
                            setState(() => _step = _Step.write);
                          },
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 12)),
                    // the script sits near the lens, so her eyes stay on the camera while she reads
                    SliverToBoxAdapter(child: band),
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(padding: const EdgeInsets.only(top: 16), child: controls),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (mq.disableAnimations) const SizedBox.shrink(),
        ],
      ),
    );
  }

  Widget _captions(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final lookAt = [
      for (final l in _lines)
        if (l != _keptLine) l,
    ];
    final found = oneLineToLook(lookAt);
    final index = found == null ? null : _lines.indexOf(lookAt[found.index]);
    return DetailScaffold(
      onBack: () => setState(() => _step = _Step.record),
      title: 'Checked before it goes out',
      hero: const Txt.sub(ShortWords.captionsLine, muted: true),
      sections: [
        ListCard(
          children: [
            for (final (i, l) in _lines.indexed)
              ListRow(
                title: l,
                chevron: false,
                onTap: () => unawaited(_correct(i)),
                below: i == index ? KindPill(label: 'Look at this', palette: PorcelainKind.now.palette(c)) : null,
              ),
          ],
        ),
        if (found != null && index != null) ...[
          ProNote(
            title: 'One line to look at',
            body: '“${_lines[index]}” ${found.flag.rule.label}. ${found.flag.rule.line}',
            warning: true,
          ),
          if (_keeping) ...[
            PzInput(
              controller: _reason,
              hint: 'Why you keep it (the team reads it)',
              lines: 2,
              onChanged: (_) => setState(() {}),
            ),
            CapsuleButton(
              label: 'Keep it',
              expand: true,
              onPressed: _reason.text.trim().length < 3
                  ? null
                  : () => setState(() {
                      _keptLine = _lines[index];
                      _keeping = false;
                    }),
            ),
          ] else
            Wrapped([
              CapsuleButton(label: 'Change it', onPressed: () => unawaited(_correct(index))),
              CapsuleButton(
                label: 'Keep it with a reason',
                tone: CapsuleTone.white,
                onPressed: () => setState(() => _keeping = true),
              ),
            ]),
        ] else
          ProNote(
            title: _keptLine == null ? 'Nothing to look at' : 'Kept, with your reason',
            body: _keptLine == null
                ? 'No patient’s details, promotion, dose or promise of a cure.'
                : 'The ApneDoctors team reads it before anyone sees this short.',
            glyph: RisoGlyph.check,
          ),
        if (_said != null) Semantics(liveRegion: true, child: Txt.sub(_said!, color: _busy ? c.ink : c.errorDeep)),
      ],
      action: dock(_busy ? ShortWords.sending : 'Send it', found == null && !_busy ? () => unawaited(_post()) : null),
    );
  }

  Widget _sentPage(BuildContext context) {
    final s = _sent!;
    return DetailScaffold(
      onBack: () => back(context),
      title: s.status == ShortStatus.review ? 'Sent to the team' : 'It’s out',
      hero: Txt.sub(s.status == ShortStatus.review ? ShortWords.toTeam : ShortWords.out, muted: true),
      sections: [
        ShortCard(short: s),
        Wrapped([
          CapsuleButton(label: ShortWords.mineTitle, tone: CapsuleTone.white, onPressed: () => to(context, 'P8-mine')),
        ]),
      ],
    );
  }
}

/// P8-mine: her shorts, where each stands; delete, asked first.
class LiveMyShorts extends StatefulWidget {
  const LiveMyShorts({super.key, this.sample});

  final LiveShorts? sample;

  @override
  State<LiveMyShorts> createState() => _LiveMyShortsState();
}

class _LiveMyShortsState extends State<LiveMyShorts> {
  String? _word;

  // the sample is kept once: the entry builds a new one each time the route rebuilds
  late final LiveShorts? _sample = widget.sample;

  LiveShorts? get _live => _sample ?? LiveWorld.maybeOf(context)?.shorts;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final live = _live;
    if (live == null) return;
    final r = await live.service.mine();
    if (!mounted) return;
    setState(() {
      if (r.ok) live.mine = r.value;
      _word = r.ok ? null : r.word;
    });
  }

  Future<void> _delete(Short s) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: ShortWords.delete,
      builder: (c) => Stacked([
        const Txt.sub(ShortWords.deleteAsk),
        CapsuleButton(label: ShortWords.delete, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: 'Keep it',
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    final w = await _live!.service.delete(s.id);
    if (!mounted) return;
    if (w == null) await _read();
    if (mounted) setState(() => _word = w);
  }

  @override
  Widget build(BuildContext context) {
    final mine = _live?.mine;
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      onBack: () => back(context),
      title: ShortWords.mineTitle,
      sections: [
        if (mine == null && _word == null)
          const Txt.caption(ShortWords.reading)
        else if (mine == null)
          Txt.sub(ShortWords.refusal(_word), color: c.errorDeep)
        else if (mine.isEmpty)
          const Txt.sub(ShortWords.mineNone)
        else
          ListCard(
            children: [
              for (final s in mine)
                ListRow(
                  title: s.title,
                  subtitle: '${ShortWords.status(s)} · ${ShortWords.length(s.seconds)}',
                  leading: IconCircle(
                    glyph: s.status == ShortStatus.removed ? RisoGlyph.records : RisoGlyph.camera,
                    kind: s.status == ShortStatus.published ? PorcelainKind.report : PorcelainKind.later,
                  ),
                  chevron: false,
                  below: CapsuleButton(
                    label: ShortWords.delete,
                    tone: CapsuleTone.white,
                    onPressed: () => unawaited(_delete(s)),
                  ),
                ),
            ],
          ),
        if (_word != null && mine != null) Txt.sub(ShortWords.refusal(_word), color: c.errorDeep),
      ],
      action: dock(ShortWords.newShort, () => to(context, 'P8a')),
    );
  }
}
