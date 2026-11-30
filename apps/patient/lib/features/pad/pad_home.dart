import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/living_a.dart' show AMood;
import '../book/book.dart' show BookCopy, DayVisit, MyDay, VisitStatus, bookClockProvider, bookServiceProvider, istDay;
import '../book/book_kit.dart' show CarePill;
import '../pro/pro_art.dart';
import '../pro/pro_kit.dart';
import 'rx.dart';
import 'rx_paper.dart';

/// P12: the pad from the doctor's home. Who's in your room now (straight to their brief), your templates, what you
/// signed today, and every prescription.
class PadHome extends ConsumerStatefulWidget {
  const PadHome({
    super.key,
    required this.onBack,
    required this.onBrief,
    required this.onPad,
    required this.onTemplates,
    required this.onHistory,
  });
  final VoidCallback onBack;
  final ValueChanged<String> onBrief;
  final ValueChanged<String> onPad;
  final VoidCallback onTemplates;
  final VoidCallback onHistory;

  @override
  ConsumerState<PadHome> createState() => _PadHomeState();
}

class _PadHomeState extends ConsumerState<PadHome> {
  List<DayVisit>? _room;
  List<RxTemplate>? _templates;
  List<RxHistoryRow>? _signed;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final now = ref.read(bookClockProvider)();
      final results = await Future.wait<Object>([
        ref.read(bookServiceProvider).day(istDay(now)),
        ref.read(padServiceProvider).templates(),
        ref.read(padServiceProvider).history(),
      ]);
      if (!mounted) return;
      final day = results[0] as MyDay;
      setState(() {
        _room = [
          for (final v in day.visits)
            if (v.status == VisitStatus.inRoom || v.status == VisitStatus.called) v,
        ]..sort((a, b) => a.status == VisitStatus.inRoom ? -1 : (b.status == VisitStatus.inRoom ? 1 : 0));
        _templates = results[1] as List<RxTemplate>;
        _signed = [
          for (final r in results[2] as List<RxHistoryRow>)
            if (istDay(r.signedAt) == istDay(now)) r,
        ];
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = _room != null;
    return ProPage(
      label: RxCopy.label,
      onBack: widget.onBack,
      body: (context, time) => ProScroll(
        top: [
          const ProHeadline(RxCopy.homeTitle),
          const SizedBox(height: 18),
          if (_failed) ...[
            Text(RxCopy.notSaved, style: ProType.bad),
            ProQuiet(label: 'Try again', onTap: _load),
          ] else if (!loaded)
            const SizedBox(
              height: 120,
              child: Center(child: StethoscopeA(size: 72, mood: AMood.listening)),
            )
          else ...[
            _Section(RxCopy.inRoom),
            if (_room!.isEmpty)
              Text(RxCopy.nobodyInRoom, style: ProType.body)
            else
              for (final v in _room!) ...[
                _RoomCard(visit: v, onBrief: () => widget.onBrief(v.id), onPad: () => widget.onPad(v.id)),
                const SizedBox(height: 10),
              ],
            const SizedBox(height: 18),
            _Section(RxCopy.templates),
            if (_templates!.isEmpty)
              Text(RxCopy.noTemplates, style: ProType.body)
            else ...[
              for (final t in _templates!.take(3)) ...[_TemplateCard(template: t), const SizedBox(height: 10)],
              if (_templates!.length > 3)
                ProQuiet(label: 'All ${_templates!.length} templates', onTap: widget.onTemplates),
            ],
            const SizedBox(height: 18),
            _Section(RxCopy.signedToday),
            if (_signed!.isEmpty)
              Text(RxCopy.noneToday, style: ProType.body)
            else
              for (final r in _signed!) ...[
                HistoryCard(row: r, onTap: () => widget.onPad(r.visitId)),
                const SizedBox(height: 10),
              ],
            ProQuiet(label: RxCopy.allPrescriptions, onTap: widget.onHistory),
          ],
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      header: true,
      child: Text(
        text,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
        style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo),
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.edge});
  final Widget child;
  final Color? edge;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
    decoration: BoxDecoration(
      color: AdColors.white,
      borderRadius: const BorderRadius.all(Radius.circular(20)),
      boxShadow: edge == null ? AdShadow.card : AdShadow.deep,
      border: edge == null ? null : Border.all(color: edge!, width: 2),
    ),
    child: child,
  );
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.visit, required this.onBrief, required this.onPad});
  final DayVisit visit;
  final VoidCallback onBrief;
  final VoidCallback onPad;

  @override
  Widget build(BuildContext context) {
    final v = visit;
    final inRoom = v.status == VisitStatus.inRoom;
    return _Card(
      edge: inRoom ? AdColors.proIndigo : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${v.visitorName}${v.visitorAge == null ? '' : ', ${v.visitorAge}'}', style: ProType.tileTitle),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              CarePill('Token ${v.token}', fill: AdColors.proWash, ink: AdColors.proIndigo),
              CarePill(inRoom ? 'With you' : 'Called in', fill: AdColors.tileOn),
              if (v.shared) const CarePill('Card shared', fill: AdColors.okFill, ink: AdColors.okText),
              if (v.plan == 'draft') const CarePill('Writing', fill: AdColors.cream),
            ],
          ),
          Wrap(
            spacing: 16,
            children: [
              ProQuiet(label: 'Read the brief', onTap: onBrief),
              if (inRoom) ProQuiet(label: v.plan == 'draft' ? RxCopy.keepWriting : RxCopy.write, onTap: onPad),
            ],
          ),
        ],
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template});
  final RxTemplate template;

  @override
  Widget build(BuildContext context) => _Card(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          const AdIcon(AdGlyph.doc, size: 22, color: AdColors.proIndigo),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(template.name, style: ProType.tileTitle),
                Text(
                  [
                    RxCopy.counts(template.medicines, template.tests, 0),
                    RxCopy.used(template.used),
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: ProType.help,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// One signed prescription: who, when, what's on it, and whether they've opened it (PL-03, PD-06).
class HistoryCard extends StatelessWidget {
  const HistoryCard({super.key, required this.row, required this.onTap});
  final RxHistoryRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = row;
    final what = RxCopy.counts(r.medicines, r.tests, r.advice);
    return Semantics(
      button: true,
      label:
          '${r.name}, ${BookCopy.date(r.signedAt)} ${BookCopy.time(r.signedAt)}. $what. '
          '${r.opened ? RxCopy.opened : RxCopy.notOpened}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _Card(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${r.name}${r.age == null ? '' : ', ${r.age}'}', style: ProType.tileTitle),
                Text('${BookCopy.date(r.signedAt)}, ${BookCopy.time(r.signedAt)} · $what', style: ProType.help),
                const SizedBox(height: 6),
                CarePill(
                  r.opened ? RxCopy.opened : RxCopy.notOpened,
                  fill: r.opened ? AdColors.okFill : AdColors.lockedFill,
                  ink: r.opened ? AdColors.okText : AdColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// P24: the doctor's own templates. Saved from a prescription's check; using one copies its lines, unchecked.
class TemplatesScreen extends ConsumerStatefulWidget {
  const TemplatesScreen({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  ConsumerState<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends ConsumerState<TemplatesScreen> {
  List<RxTemplate>? _t;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final t = await ref.read(padServiceProvider).templates();
      if (mounted) setState(() => _t = t);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => ProPage(
    label: RxCopy.templates,
    onBack: widget.onBack,
    body: (context, time) => ProScroll(
      top: [
        const ProHeadline('your\ntemplates.'),
        const SizedBox(height: 10),
        Text(RxCopy.templatesLede, style: ProType.lede),
        const SizedBox(height: 18),
        if (_failed) ...[
          Text(RxCopy.notSaved, style: ProType.bad),
          ProQuiet(label: 'Try again', onTap: _load),
        ] else if (_t == null)
          const SizedBox(height: 120)
        else if (_t!.isEmpty)
          Text(RxCopy.noTemplates, style: ProType.body)
        else
          for (final t in _t!) ...[_TemplateCard(template: t), const SizedBox(height: 10)],
      ],
    ),
  );
}

/// P25: every prescription you signed, newest first, with whether the patient opened it (PD-06).
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, required this.onBack, required this.onOpen});
  final VoidCallback onBack;
  final ValueChanged<String> onOpen;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  List<RxHistoryRow>? _rows;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final r = await ref.read(padServiceProvider).history();
      if (mounted) setState(() => _rows = r);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => ProPage(
    label: 'PRESCRIPTIONS',
    onBack: widget.onBack,
    body: (context, time) => ProScroll(
      top: [
        const ProHeadline(RxCopy.historyTitle),
        const SizedBox(height: 18),
        if (_failed) ...[
          Text(RxCopy.notSaved, style: ProType.bad),
          ProQuiet(label: 'Try again', onTap: _load),
        ] else if (_rows == null)
          const SizedBox(height: 120)
        else if (_rows!.isEmpty)
          Text(RxCopy.noHistory, style: ProType.body)
        else
          for (final r in _rows!) ...[
            HistoryCard(row: r, onTap: () => widget.onOpen(r.visitId)),
            const SizedBox(height: 10),
          ],
      ],
    ),
  );
}

/// The pad's tile on the verified doctor's home (P12's door).
class PadTile extends StatelessWidget {
  const PadTile({super.key, required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: const BoxDecoration(
        color: AdColors.white,
        borderRadius: BorderRadius.all(Radius.circular(22)),
        boxShadow: AdShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              RxCopy.padTileTitle,
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
              style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo),
            ),
          ),
          const SizedBox(height: 8),
          Text(RxCopy.padTileLine, style: ProType.body.copyWith(color: AdColors.ink)),
          ProQuiet(label: 'Open', onTap: onOpen),
        ],
      ),
    ),
  );
}
