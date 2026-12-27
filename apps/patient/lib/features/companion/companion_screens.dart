import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../book/book.dart' show BookCopy, bookClockProvider, istDay;
import '../book/book_kit.dart';
import '../consent/consent_parts.dart' show KpSwitch;
import 'companion.dart';

/// Today's "Handled for you" card (CO-04): shown only when something was handled today or a note waits unseen, so
/// Today never fills with an empty promise. One tap opens the inbox.
class HandledCard extends ConsumerStatefulWidget {
  const HandledCard({super.key, required this.onOpen});
  final VoidCallback onOpen;

  @override
  ConsumerState<HandledCard> createState() => _HandledCardState();
}

class _HandledCardState extends ConsumerState<HandledCard> {
  CompanionView? _v;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await ref.read(companionServiceProvider).view();
      if (mounted) setState(() => _v = v);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    if (v == null || (v.handledToday == 0 && v.unseen == 0)) return const SizedBox.shrink();
    final now = ref.read(bookClockProvider)();
    final firstUnseen = v.moments.where((m) => !m.seen).firstOrNull;
    final latest =
        firstUnseen?.title ??
        switch (v.today(now).firstOrNull) {
          InboxMoment m => m.title,
          AiAction a => a.summary,
          _ => null,
        };
    final title = v.handledToday > 0 ? CompanionCopy.handled(v.handledToday) : CompanionCopy.handledNone;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: CareCard(
        label: '$title. ${latest ?? ''}',
        onTap: () async {
          HapticFeedback.selectionClick();
          widget.onOpen();
        },
        child: Row(
          children: [
            _Count(n: v.handledToday),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: KpType.tileTitle),
                  if (latest != null) Text(latest, style: KpType.help, maxLines: 2, overflow: TextOverflow.ellipsis),
                  // under the words, never beside them: at large text the title keeps the width (no broken words)
                  if (v.unseen > 0) ...[
                    const SizedBox(height: 6),
                    CarePill(CompanionCopy.waiting(v.unseen), fill: AdColors.vermilion, ink: AdColors.white),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 4),
            const CareChevron(),
          ],
        ),
      ),
    );
  }
}

/// The count inside a ring of fine vermilion dots: the companion's mark.
class _Count extends StatelessWidget {
  const _Count({required this.n});
  final int n;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 48,
    child: CustomPaint(
      painter: const _DotRing(),
      child: Center(
        child: Text(
          '$n',
          style: KpType.tileTitle.copyWith(color: AdColors.vermilion),
          textScaler: TextScaler.noScaling,
        ),
      ),
    ),
  );
}

class _DotRing extends CustomPainter {
  const _DotRing();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    final p = Paint()..color = AdColors.vermilion;
    for (var i = 0; i < 20; i++) {
      final a = i / 20 * 6.283185307179586;
      canvas.drawCircle(c + Offset(r * math.cos(a), r * math.sin(a)), i.isEven ? 2.2 : 1.4, p);
    }
  }

  @override
  bool shouldRepaint(_DotRing old) => false;
}

// ---------------------------------------------------------------------------------------------------------------------
// the inbox

/// Handled for you (CO-02, CO-03): what the automations noticed and what the assistant did, today first. Opening it
/// marks the notes seen. Each note opens where it belongs.
class HandledScreen extends ConsumerStatefulWidget {
  const HandledScreen({super.key, this.onBack, required this.onOpen, required this.onSettings});
  final VoidCallback? onBack;
  final ValueChanged<InboxMoment> onOpen;
  final VoidCallback onSettings;

  @override
  ConsumerState<HandledScreen> createState() => _HandledScreenState();
}

class _HandledScreenState extends ConsumerState<HandledScreen> {
  CompanionView? _v;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final c = ref.read(companionServiceProvider);
    try {
      final v = await c.view();
      if (!mounted) return;
      setState(() => _v = v);
      if (v.unseen > 0) await c.seen();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final v = _v;
    final all = v == null
        ? const <Object>[]
        : ([...v.moments, ...v.actions.where((a) => a.outcome != 'declined' || istDay(a.at) == istDay(now))]
            ..sort((a, b) => _at(b).compareTo(_at(a))));
    final today = all.where((o) => istDay(_at(o)) == istDay(now)).toList();
    final earlier = all.where((o) => istDay(_at(o)) != istDay(now)).toList();
    return CarePage(
      label: CompanionCopy.inboxLabel,
      onBack: widget.onBack,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(CompanionCopy.inboxTitle, time: time),
          const SizedBox(height: 8),
          Text(CompanionCopy.inboxWhy, style: KpType.why),
          const SizedBox(height: 18),
          if (_failed && v == null)
            CareRetry(text: CompanionCopy.couldNotLoad, onRetry: _load, retryLabel: CompanionCopy.tryAgain)
          else if (v == null)
            const CareSkeleton()
          else if (all.isEmpty)
            Text(CompanionCopy.nothingYet, style: KpType.why)
          else ...[
            if (today.isNotEmpty) ...[
              const CareLabel(CompanionCopy.todayLabel),
              const SizedBox(height: 10),
              for (final o in today) _Row(item: o, now: now, onOpen: widget.onOpen),
            ],
            if (earlier.isNotEmpty) ...[
              const SizedBox(height: 8),
              const CareLabel(CompanionCopy.earlierLabel),
              const SizedBox(height: 10),
              for (final o in earlier.take(30)) _Row(item: o, now: now, onOpen: widget.onOpen),
            ],
          ],
          const SizedBox(height: 6),
          Center(
            child: TextLinkButton(label: CompanionCopy.settingsLink, onTap: widget.onSettings),
          ),
          const SizedBox(height: 4),
          Text(CompanionCopy.pushLater, style: KpType.help, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  static DateTime _at(Object o) => o is InboxMoment ? o.at : (o as AiAction).at;
}

class _Row extends StatelessWidget {
  const _Row({required this.item, required this.now, required this.onOpen});
  final Object item;
  final DateTime now;
  final ValueChanged<InboxMoment> onOpen;

  @override
  Widget build(BuildContext context) {
    final (glyph, title, sub, at, fresh) = switch (item) {
      InboxMoment m => (_glyph(m.kind), m.title, m.body, m.at, !m.seen),
      AiAction a => (AdGlyph.sparkle, a.summary, CompanionCopy.outcome(a.outcome), a.at, false),
      _ => (AdGlyph.dots, '', null, now, false),
    };
    final m = item is InboxMoment ? item as InboxMoment : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CareCard(
        label: '$title. ${sub ?? ''}',
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        onTap: m == null ? null : () => onOpen(m),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdIcon(glyph, size: 24, color: fresh ? AdColors.vermilion : AdColors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: KpType.tileTitle.copyWith(fontSize: 17)),
                  if (sub != null) ...[const SizedBox(height: 2), Text(sub, style: KpType.help)],
                  const SizedBox(height: 4),
                  Text(BookCopy.when(at, now), style: KpType.help.copyWith(color: AdColors.muted)),
                ],
              ),
            ),
            if (m != null) const CareChevron(),
          ],
        ),
      ),
    );
  }

  static AdGlyph _glyph(AutoKind k) => switch (k) {
    AutoKind.newPlan => AdGlyph.doc,
    AutoKind.visitTomorrow => AdGlyph.calendar,
    AutoKind.checkinDue => AdGlyph.chat,
    AutoKind.stockLow => AdGlyph.pill,
    AutoKind.doseMissed => AdGlyph.clock,
    AutoKind.famJoined => AdGlyph.family,
    AutoKind.okayMissing => AdGlyph.sun,
    AutoKind.famWeekly => AdGlyph.calendar,
  };
}

// ---------------------------------------------------------------------------------------------------------------------
// You → AI and automation

/// What the assistant may read and do (AI-01, AI-02, AU-01, AI-03): two switches, its memory with Forget, every
/// automation for you and for each person you manage, and everything it did. Each switch saves at once.
class AiScreen extends ConsumerStatefulWidget {
  const AiScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  ConsumerState<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends ConsumerState<AiScreen> {
  CompanionView? _v;
  bool _failed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final v = await ref.read(companionServiceProvider).view();
      if (mounted) setState(() => _v = v);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _write(Future<String?> Function() w) async {
    HapticFeedback.selectionClick();
    final word = await w();
    if (!mounted) return;
    setState(() => _error = word == null ? null : CompanionCopy.notSaved);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    final c = ref.read(companionServiceProvider);
    final now = ref.read(bookClockProvider)();
    final groups = <String?, List<AutoSwitch>>{};
    for (final a in v?.automations ?? const <AutoSwitch>[]) {
      (groups[a.personId] ??= []).add(a);
    }
    return CarePage(
      label: CompanionCopy.aiLabel,
      onBack: widget.onBack,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(CompanionCopy.aiTitle, time: time),
          const SizedBox(height: 8),
          Text(CompanionCopy.aiWhy, style: KpType.why),
          const SizedBox(height: 18),
          if (_failed && v == null)
            CareRetry(text: CompanionCopy.couldNotLoad, onRetry: _load, retryLabel: CompanionCopy.tryAgain)
          else if (v == null)
            const CareSkeleton(cards: 3)
          else ...[
            if (_error != null) ...[Text(_error!, style: KpType.helpBad), const SizedBox(height: 10)],
            const CareLabel(CompanionCopy.readLabel),
            const SizedBox(height: 10),
            CareCard(
              child: Column(
                children: [
                  _Switch(
                    title: CompanionCopy.readCare,
                    sub: CompanionCopy.readCareLine,
                    value: v.settings.readCare,
                    onChanged: (x) => _write(() => c.saveSettings(v.settings.copyWith(readCare: x))),
                  ),
                  const SizedBox(height: 14),
                  _Switch(
                    title: CompanionCopy.useMemory,
                    sub: CompanionCopy.useMemoryLine,
                    value: v.settings.useMemory,
                    onChanged: (x) => _write(() => c.saveSettings(v.settings.copyWith(useMemory: x))),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(CompanionCopy.alwaysAsks, style: KpType.help),
            const SizedBox(height: 22),
            const CareLabel(CompanionCopy.memoryLabel),
            const SizedBox(height: 10),
            if (v.memory.isEmpty)
              Text(CompanionCopy.memoryNone, style: KpType.why)
            else
              CareCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final m in v.memory)
                      Row(
                        children: [
                          Expanded(child: Text(m.text, style: KpType.why)),
                          TextLinkButton(label: CompanionCopy.forget, onTap: () => _write(() => c.forget(m.id))),
                        ],
                      ),
                    Center(
                      child: TextLinkButton(label: CompanionCopy.forgetAll, onTap: () => _write(() => c.forget())),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 22),
            const CareLabel(CompanionCopy.autoLabel),
            const SizedBox(height: 6),
            Text(CompanionCopy.autoWhy, style: KpType.help),
            const SizedBox(height: 10),
            for (final e in groups.entries) ...[
              Text(
                e.key == null ? CompanionCopy.forMe : CompanionCopy.forPerson(e.value.first.person ?? ''),
                style: KpType.tileTitle,
              ),
              const SizedBox(height: 8),
              CareCard(
                child: Column(
                  children: [
                    for (final (i, a) in e.value.indexed) ...[
                      if (i > 0) const SizedBox(height: 14),
                      _Switch(
                        title: a.kind.label,
                        sub: a.kind.line,
                        value: a.enabled,
                        onChanged: (x) => _write(() => c.setAutomation(a.kind, x, personId: a.personId)),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            const SizedBox(height: 6),
            const CareLabel(CompanionCopy.actionsLabel),
            const SizedBox(height: 10),
            if (v.actions.isEmpty)
              Text(CompanionCopy.actionsNone, style: KpType.why)
            else
              for (final a in v.actions.take(20))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '${BookCopy.when(a.at, now)} · ${CompanionCopy.outcome(a.outcome)}\n${a.summary}',
                    style: KpType.help,
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({required this.title, required this.sub, required this.value, required this.onChanged});
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: KpType.tileTitle.copyWith(fontSize: 17)),
              const SizedBox(height: 2),
              Text(sub, style: KpType.help),
            ],
          ),
        ),
      ),
      const SizedBox(width: 12),
      KpSwitch(value: value, onChanged: onChanged, label: '$title. $sub'),
    ],
  );
}
