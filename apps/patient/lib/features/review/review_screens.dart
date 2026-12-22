import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/living_a.dart' show AMood;
import '../../shared/widgets/primary_button.dart';
import '../launch/launch_state.dart' show ProStatus;
import '../parent/parent.dart' show openerProvider;
import '../pro/pro.dart';
import '../pro/pro_art.dart';
import '../pro/pro_kit.dart';
import 'review.dart';

/// The clock the review screens read "sent 2 days ago" from. Tests set their own.
final reviewClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// PR6 · partners waiting: the applications to check, oldest first (reviewers only; the server checks).
class ReviewQueueScreen extends ConsumerStatefulWidget {
  const ReviewQueueScreen({super.key, required this.onBack, required this.onOpen});
  final VoidCallback onBack;

  /// Opens one; answers what was decided there (the line to show), or null when they came back without deciding.
  final Future<String?> Function(QueueItem item) onOpen;

  @override
  ConsumerState<ReviewQueueScreen> createState() => _ReviewQueueScreenState();
}

class _ReviewQueueScreenState extends ConsumerState<ReviewQueueScreen> {
  List<QueueItem>? _items;
  bool _failed = false;
  bool _loading = true;
  String? _note;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final items = await ref.read(reviewServiceProvider).queue();
      if (mounted) setState(() => _items = items);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(QueueItem item) async {
    if (item.own) return;
    final said = await widget.onOpen(item);
    if (!mounted) return;
    setState(() => _note = said);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final now = ref.read(reviewClockProvider)();
    final empty = items != null && items.isEmpty;
    return ProPage(
      label: ReviewCopy.label,
      onBack: widget.onBack,
      body: (context, time) => ProScroll(
        top: [
          ProHeadline(empty ? ReviewCopy.empty : ReviewCopy.queue),
          const SizedBox(height: 12),
          Text(empty ? ReviewCopy.emptyLede : ReviewCopy.queueLede, style: ProType.lede),
          if (_note != null) ...[
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: AdIcon(AdGlyph.check, size: 20, color: AdColors.okText, weight: 2.4),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_note!, style: ProType.good)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (_failed) ...[
            Semantics(liveRegion: true, child: Text(ReviewCopy.couldNotLoad, style: ProType.bad)),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: ProQuiet(label: ReviewCopy.tryAgain, onTap: _loading ? null : _load),
            ),
          ] else if (items == null)
            const SizedBox(
              height: 120,
              child: Center(child: StethoscopeA(size: 72, mood: AMood.listening)),
            )
          else ...[
            for (final item in items) ...[
              _QueueCard(item: item, now: now, onTap: () => _open(item)),
              const SizedBox(height: 12),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: ProQuiet(label: ReviewCopy.checkAgain, onTap: _loading ? null : _load),
            ),
          ],
        ],
      ),
    );
  }
}

/// One application in the queue: its kind's icon, its name, when it was sent, and who has it.
class _QueueCard extends StatelessWidget {
  const _QueueCard({required this.item, required this.now, required this.onTap});
  final QueueItem item;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final state = item.own
        ? ReviewCopy.yours
        : switch (item.checking) {
            Checking.you => ReviewCopy.youreChecking,
            Checking.someone => ReviewCopy.someoneChecking,
            Checking.nobody => ReviewCopy.isNew,
          };
    final fresh = !item.own && item.checking == Checking.nobody;
    final sub = '${item.kind.label} · ${ReviewCopy.sent(item.submittedAt, now)}';
    return Semantics(
      button: !item.own,
      label: '${item.title}. $sub. $state',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: item.own ? null : onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: const BoxDecoration(
            color: AdColors.white,
            borderRadius: BorderRadius.all(Radius.circular(22)),
            boxShadow: AdShadow.card,
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AdColors.proWash, shape: BoxShape.circle),
                child: KindMark(kind: item.kind, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: ProType.tileTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(sub, style: ProType.tileSub),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: fresh ? AdColors.proIndigo : AdColors.proWash,
                        borderRadius: const BorderRadius.all(Radius.circular(99)),
                      ),
                      child: Text(
                        state,
                        style: ProType.label.copyWith(color: fresh ? AdColors.white : AdColors.proIndigo),
                      ),
                    ),
                  ],
                ),
              ),
              if (!item.own) ...[const SizedBox(width: 8), const _Chevron()],
            ],
          ),
        ),
      ),
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) =>
      const SizedBox.square(dimension: 18, child: CustomPaint(painter: _ChevronPainter()));
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .36, size.height * .18)
        ..lineTo(size.width * .72, size.height * .5)
        ..lineTo(size.width * .36, size.height * .82),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AdColors.muted,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter old) => false;
}

enum _Sheet { none, approve, changes, reject }

/// PR7 · one application: their card as it will look, what they told us, their documents, and the three decisions.
class ReviewApplicationScreen extends ConsumerStatefulWidget {
  const ReviewApplicationScreen({
    super.key,
    required this.id,
    required this.onBack,
    required this.onDecided,
    required this.onViewPhoto,
  });
  final String id;
  final VoidCallback onBack;

  /// Decided: back to the queue with [line] (or with the refusal, when someone else decided first).
  final ValueChanged<String> onDecided;

  /// A photo document, shown inside the app.
  final void Function(String title, Uri link) onViewPhoto;

  @override
  ConsumerState<ReviewApplicationScreen> createState() => _ReviewApplicationScreenState();
}

class _ReviewApplicationScreenState extends ConsumerState<ReviewApplicationScreen> {
  OpenedApplication? _app;
  String? _failed;
  bool _busy = false;
  String? _note;
  _Sheet _sheet = _Sheet.none;
  final _picked = <String>{};
  final _reason = TextEditingController();
  final _reasonFocus = FocusNode();
  String? _sheetNote;
  final _docBusy = <ProDoc>{};
  final _docFailed = <ProDoc>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    _reasonFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = null);
    final (app, r) = await ref.read(reviewServiceProvider).open(widget.id);
    if (!mounted) return;
    switch (r) {
      case ReviewRefused(:final word):
        // someone else decided first, or it's their own: back to the queue, saying so (PR-33, PR-27)
        widget.onDecided(ReviewCopy.refused(word));
      case ReviewFailed():
        setState(() => _failed = ReviewCopy.failed);
      case ReviewDone():
        setState(() => _app = app);
    }
  }

  void _openSheet(_Sheet s) {
    HapticFeedback.selectionClick();
    setState(() {
      _sheet = s;
      _sheetNote = null;
      _picked.clear();
      _reason.clear();
    });
  }

  void _closeSheet() {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _sheet = _Sheet.none);
  }

  Future<void> _decide(Decision d) async {
    final app = _app;
    if (app == null || _busy) return;
    final why = _reason.text.trim();
    if (d == Decision.changes && _picked.isEmpty) return setState(() => _sheetNote = ReviewCopy.pickOne);
    if (d != Decision.approve && why.isEmpty) return setState(() => _sheetNote = ReviewCopy.sayWhy);
    setState(() {
      _busy = true;
      _sheetNote = null;
    });
    final r = await ref
        .read(reviewServiceProvider)
        .decide(
          app.id,
          d,
          reason: d == Decision.approve ? null : why,
          fix: d == Decision.changes
              ? [
                  for (final f in _fixable(app))
                    if (_picked.contains(f.key)) f.key,
                ]
              : const [],
        );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case ReviewDone():
        HapticFeedback.mediumImpact();
        widget.onDecided(ReviewCopy.done(d, app.title));
      case ReviewRefused(:final word) when word == 'application_not_open':
        widget.onDecided(ReviewCopy.refused(word));
      case ReviewRefused(:final word):
        setState(() => _sheetNote = ReviewCopy.refused(word));
      case ReviewFailed():
        setState(() => _sheetNote = ReviewCopy.failed);
    }
  }

  Future<void> _openDoc(OpenedApplication app, ReviewDoc d) async {
    if (_docBusy.contains(d.doc)) return;
    setState(() {
      _docBusy.add(d.doc);
      _docFailed.remove(d.doc);
    });
    final link = await ref.read(reviewServiceProvider).link(d.path);
    var opened = false;
    if (link != null) {
      if (d.isImage) {
        widget.onViewPhoto('${d.doc.label} · ${app.title}', link);
        opened = true;
      } else {
        opened = await ref.read(openerProvider)(link);
      }
    }
    if (!mounted) return;
    setState(() {
      _docBusy.remove(d.doc);
      if (!opened) _docFailed.add(d.doc);
    });
  }

  /// What can be asked about: every field of their kind, then the three documents.
  List<({String key, String label})> _fixable(OpenedApplication app) => [
    for (final f in proFields[app.kind]!) (key: f.key, label: f.label.replaceAll(' (optional)', '')),
    for (final d in ProDoc.forKind(app.kind)) (key: d.server, label: d.label),
  ];

  String _labelFor(OpenedApplication app, String key) =>
      _fixable(app).where((f) => f.key == key).firstOrNull?.label ?? key;

  @override
  Widget build(BuildContext context) {
    final app = _app;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ProPage(
      label: ReviewCopy.label,
      onBack: widget.onBack,
      backLabel: 'Back to the queue',
      body: (context, time) {
        if (app == null) {
          return ProScroll(
            top: [
              const ProHeadline(ReviewCopy.application),
              const SizedBox(height: 18),
              if (_failed != null) ...[
                Semantics(liveRegion: true, child: Text(_failed!, style: ProType.bad)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ProQuiet(label: ReviewCopy.tryAgain, onTap: _load),
                ),
              ] else
                Semantics(
                  liveRegion: true,
                  label: ReviewCopy.opening,
                  child: const SizedBox(
                    height: 140,
                    child: Center(child: StethoscopeA(size: 80, mood: AMood.listening)),
                  ),
                ),
            ],
          );
        }
        final w = math.min(MediaQuery.sizeOf(context).width - 2 * AdSpace.side, PracticeCard.design.width);
        return ProScroll(
          top: [
            const ProHeadline(ReviewCopy.application),
            const SizedBox(height: 18),
            Center(
              child: PracticeCard(
                kind: app.kind,
                details: app.details,
                documents: {for (final d in app.documents) d.doc},
                status: ProStatus.checking,
                time: time,
                width: w,
                reduced: reduced,
              ),
            ),
            if (app.registrationTaken) ...[const SizedBox(height: 16), _Warning(text: ReviewCopy.taken)],
            if (app.history.isNotEmpty) ...[
              const SizedBox(height: 22),
              _Label(ReviewCopy.before),
              const SizedBox(height: 10),
              _Card(
                children: [
                  for (final h in app.history)
                    _Row(
                      title: switch (h.decision) {
                        'needs_changes' => 'Asked for changes',
                        'rejected' => 'Not approved',
                        _ => 'Approved',
                      },
                      value: [
                        if (h.fixFields.isNotEmpty) h.fixFields.map((k) => _labelFor(app, k)).join(', '),
                        ?h.reason,
                      ].join('. '),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 22),
            _Label(ReviewCopy.details),
            const SizedBox(height: 10),
            _Card(
              children: [
                for (final f in proFields[app.kind]!)
                  _Row(
                    title: f.label.replaceAll(' (optional)', ''),
                    value: (app.details[f.key] ?? '').trim().isEmpty ? ReviewCopy.notGiven : app.details[f.key]!.trim(),
                    quiet: (app.details[f.key] ?? '').trim().isEmpty,
                  ),
              ],
            ),
            const SizedBox(height: 22),
            _Label(ReviewCopy.documents),
            const SizedBox(height: 10),
            _Card(children: [for (final d in ProDoc.forKind(app.kind)) _docRow(app, d)]),
            const SizedBox(height: 12),
          ],
        );
      },
      dock: app == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_note != null) ...[
                  Semantics(liveRegion: true, child: Text(_note!, style: ProType.bad)),
                  const SizedBox(height: 8),
                ],
                PrimaryButton(
                  label: ReviewCopy.approve,
                  tone: ButtonTone.pro,
                  onPressed: app.registrationTaken && app.kind == ProKind.doctor
                      ? null
                      : () => _openSheet(_Sheet.approve),
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    ProQuiet(label: ReviewCopy.askChanges, onTap: () => _openSheet(_Sheet.changes)),
                    ProQuiet(
                      label: ReviewCopy.notApproved,
                      color: AdColors.errorText,
                      onTap: () => _openSheet(_Sheet.reject),
                    ),
                  ],
                ),
              ],
            ),
      overlay: app == null || _sheet == _Sheet.none ? null : _sheetFor(app),
    );
  }

  Widget _docRow(OpenedApplication app, ProDoc d) {
    final doc = app.documents.where((x) => x.doc == d).firstOrNull;
    final busy = _docBusy.contains(d);
    final failed = _docFailed.contains(d);
    return Semantics(
      button: doc != null,
      label: [d.label, doc?.about ?? 'Not sent', if (failed) ReviewCopy.fileFailed].join('. '),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: doc == null ? null : () => _openDoc(app, doc),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AdColors.proWash, shape: BoxShape.circle),
                  child: DocMark(doc: d, size: 22, color: AdColors.proIndigo),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.label, style: ProType.tileTitle.copyWith(fontSize: 17)),
                      Text(
                        failed ? ReviewCopy.fileFailed : (doc?.about ?? 'Not sent'),
                        style: failed ? ProType.bad : ProType.tileSub,
                      ),
                    ],
                  ),
                ),
                if (doc != null) Text(busy ? '…' : ReviewCopy.open, style: ProType.quiet),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheetFor(OpenedApplication app) {
    final mq = MediaQuery.of(context);
    final (title, why) = switch (_sheet) {
      _Sheet.approve => (ReviewCopy.approveTitle, ReviewCopy.approveWhat(app)),
      _Sheet.changes => (ReviewCopy.changesTitle, ReviewCopy.changesWhy),
      _ => (ReviewCopy.rejectTitle, ReviewCopy.rejectWhy),
    };
    final decision = switch (_sheet) {
      _Sheet.approve => Decision.approve,
      _Sheet.changes => Decision.changes,
      _ => Decision.reject,
    };
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: _closeSheet,
            child: Semantics(
              label: 'Close',
              button: true,
              child: const ColoredBox(color: AdColors.scrim),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: mq.size.height - mq.padding.top - 24),
            child: Container(
              decoration: const BoxDecoration(
                color: AdColors.paper,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: EdgeInsets.fromLTRB(
                AdSpace.side,
                14,
                AdSpace.side,
                math.max(16, mq.viewInsets.bottom > 0 ? mq.viewInsets.bottom + 12 : mq.padding.bottom),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 5,
                        decoration: const BoxDecoration(
                          color: AdColors.fieldBorder,
                          borderRadius: BorderRadius.all(Radius.circular(3)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ProHeadline(title),
                    const SizedBox(height: 10),
                    Text(why, style: ProType.lede),
                    if (_sheet == _Sheet.changes) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final f in _fixable(app))
                            _Pick(
                              label: f.label,
                              on: _picked.contains(f.key),
                              onTap: () => setState(() {
                                _sheetNote = null;
                                _picked.contains(f.key) ? _picked.remove(f.key) : _picked.add(f.key);
                              }),
                            ),
                        ],
                      ),
                    ],
                    if (_sheet != _Sheet.approve) ...[
                      const SizedBox(height: 16),
                      _ReasonBox(
                        controller: _reason,
                        focus: _reasonFocus,
                        onChanged: () => setState(() => _sheetNote = null),
                      ),
                    ],
                    if (_sheetNote != null) ...[
                      const SizedBox(height: 10),
                      Semantics(liveRegion: true, child: Text(_sheetNote!, style: ProType.bad)),
                    ],
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: _sheet == _Sheet.approve ? ReviewCopy.approve : ReviewCopy.send,
                      busyLabel: _sheet == _Sheet.approve ? ReviewCopy.deciding : ReviewCopy.sending,
                      loading: _busy,
                      tone: _sheet == _Sheet.reject ? ButtonTone.ink : ButtonTone.pro,
                      onPressed: () => _decide(decision),
                    ),
                    Center(
                      child: ProQuiet(label: ReviewCopy.notYet, onTap: _busy ? null : _closeSheet),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A section's name in caps.
class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      style: KpType.sectionLabel,
    ),
  );
}

/// A floating white card of rows.
class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
    decoration: const BoxDecoration(
      color: AdColors.white,
      borderRadius: BorderRadius.all(Radius.circular(22)),
      boxShadow: AdShadow.card,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const ColoredBox(color: AdColors.softLine, child: SizedBox(height: 1)),
          children[i],
        ],
      ],
    ),
  );
}

/// A label and what they wrote.
class _Row extends StatelessWidget {
  const _Row({required this.title, required this.value, this.quiet = false});
  final String title;
  final String value;
  final bool quiet;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$title: $value',
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ProType.label),
          const SizedBox(height: 2),
          Text(value, style: quiet ? ProType.tileSub : ProType.tileTitle.copyWith(fontSize: 17)),
        ],
      ),
    ),
  );
}

/// A calm warning on the page.
class _Warning extends StatelessWidget {
  const _Warning({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: const BoxDecoration(color: AdColors.noteFill, borderRadius: BorderRadius.all(Radius.circular(18))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdIcon(AdGlyph.shield, size: 22, color: AdColors.errorText),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: ProType.body.copyWith(color: AdColors.ink)),
          ),
        ],
      ),
    ),
  );
}

/// Something to ask about, as a chip; picked, it takes the partner indigo.
class _Pick extends StatelessWidget {
  const _Pick({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: on,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: on ? AdColors.proIndigo : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(99)),
          border: Border.all(color: on ? AdColors.proIndigo : AdColors.fieldBorder, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (on) ...[
              const AdIcon(AdGlyph.check, size: 16, color: AdColors.white, weight: 2.6),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(label, style: AdType.chip.copyWith(color: on ? AdColors.white : AdColors.ink)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Where the reviewer writes why: a few lines, up to 500 letters.
class _ReasonBox extends StatelessWidget {
  const _ReasonBox({required this.controller, required this.focus, required this.onChanged});
  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, focus]),
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(ReviewCopy.reasonLabel, style: ProType.label),
        const SizedBox(height: 8),
        Container(
          constraints: const BoxConstraints(minHeight: 104),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(18)),
            border: Border.all(color: focus.hasFocus ? AdColors.proIndigo : AdColors.fieldBorder, width: 2),
          ),
          child: Semantics(
            textField: true,
            label: ReviewCopy.reasonLabel,
            child: Stack(
              children: [
                if (controller.text.isEmpty)
                  ExcludeSemantics(
                    child: Text(ReviewCopy.reasonHint, style: ProType.body.copyWith(color: AdColors.placeholder)),
                  ),
                EditableText(
                  controller: controller,
                  focusNode: focus,
                  style: ProType.body.copyWith(color: AdColors.ink),
                  cursorColor: AdColors.proIndigo,
                  backgroundCursorColor: AdColors.placeholder,
                  minLines: 3,
                  maxLines: 6,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [LengthLimitingTextInputFormatter(ReviewCopy.reasonMax)],
                  onChanged: (_) => onChanged(),
                ),
              ],
            ),
          ),
        ),
        if (ReviewCopy.reasonMax - controller.text.length <= 60) ...[
          const SizedBox(height: 6),
          Text('${ReviewCopy.reasonMax - controller.text.length} left', style: ProType.help),
        ],
      ],
    ),
  );
}

/// A photo document, big, on ink, with Back. Nothing is saved on the phone.
class DocPhotoScreen extends StatelessWidget {
  const DocPhotoScreen({super.key, required this.title, required this.link, required this.onBack, this.image});
  final String title;
  final Uri link;
  final VoidCallback onBack;

  /// For tests: what to show instead of loading [link].
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) => ProPage(
    label: ReviewCopy.label,
    onBack: onBack,
    backLabel: 'Back to the application',
    body: (context, time) => Padding(
      padding: const EdgeInsets.fromLTRB(AdSpace.side, 8, AdSpace.side, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: ProType.tileTitle),
          const SizedBox(height: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(22)),
              child: ColoredBox(
                color: AdColors.ink,
                child: Semantics(
                  image: true,
                  label: title,
                  child: Image(
                    image: image ?? NetworkImage(link.toString()),
                    fit: BoxFit.contain,
                    errorBuilder: (context, _, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(ReviewCopy.fileFailed, style: ProType.body.copyWith(color: AdColors.paper)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// You → For the team (reviewers only): a row into the queue, inside You's section card.
class ReviewEntry extends StatelessWidget {
  const ReviewEntry({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${ReviewCopy.entry}. ${ReviewCopy.entryWhy}',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      // it sits inside You's own white section card, so it brings no card of its own
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AdColors.proWash, shape: BoxShape.circle),
              child: const AdIcon(AdGlyph.shield, size: 22, color: AdColors.proIndigo),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ReviewCopy.entry, style: ProType.tileTitle.copyWith(fontSize: 17)),
                  Text(ReviewCopy.entryWhy, style: ProType.tileSub),
                ],
              ),
            ),
            const _Chevron(),
          ],
        ),
      ),
    ),
  );
}
