import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../book/book.dart' show BookCopy, Visit, VisitStatus, bookClockProvider, bookServiceProvider, istDay;
import '../meds/meds.dart';
import 'rx.dart';
import 'rx_paper.dart';

/// What matters now in your care, one thing at a time (consult.md, Today): your token today (live), else a check-in
/// waiting, else a dose due now or still open (medicines.md), else a plan with medicines still running.
sealed class CareNow {
  const CareNow();
}

class NowToken extends CareNow {
  const NowToken(this.visit);
  final Visit visit;
}

class NowCheckin extends CareNow {
  const NowCheckin(this.checkin);
  final Checkin checkin;
}

class NowDose extends CareNow {
  const NowDose(this.moment);
  final Moment moment;
}

class NowPlan extends CareNow {
  const NowPlan(this.plan, this.visit);
  final RunningPlan plan;

  /// The visit it came from, when it's among yours (null: Care opens instead).
  final Visit? visit;
}

/// The rule, pure: a token today that's still open comes first, then a check-in, then a dose due now (or still open
/// today), then a running plan.
CareNow? careNow(List<Visit> visits, List<Checkin> checkins, List<RunningPlan> plans, DateTime now, {MedsView? meds}) {
  final today = [
    for (final v in visits)
      if (v.isToday(now) && v.status.open) v,
  ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  if (today.isNotEmpty) return NowToken(today.first);
  if (checkins.isNotEmpty) return NowCheckin(checkins.first);
  if (meds != null) {
    final f = focusOf(momentsOn(meds, istDay(now), now));
    if (f != null && const [MomentState.due, MomentState.missed, MomentState.later].contains(f.state)) {
      return NowDose(f);
    }
  }
  if (plans.isNotEmpty) {
    final p = plans.first;
    final v = visits.where((x) => x.id == p.visitId);
    return NowPlan(p, v.isEmpty ? null : v.first);
  }
  return null;
}

/// Today's care card. Reads your visits, check-ins and plans once (and again when you come back to it); shows nothing
/// when there's nothing, or when it can't reach ApneDoctors.
class CareNowCard extends ConsumerStatefulWidget {
  const CareNowCard({
    super.key,
    required this.onVisit,
    required this.onCheckin,
    required this.onPlan,
    required this.onCare,
    this.onMedicines,
  });
  final Future<void> Function(Visit visit) onVisit;

  /// Your medicines (a dose due now).
  final Future<void> Function()? onMedicines;
  final Future<void> Function(Checkin checkin) onCheckin;
  final Future<void> Function(Visit visit) onPlan;
  final Future<void> Function() onCare;

  @override
  ConsumerState<CareNowCard> createState() => _CareNowCardState();
}

class _CareNowCardState extends ConsumerState<CareNowCard> {
  CareNow? _now;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<Object>([
        ref.read(bookServiceProvider).visits(),
        ref.read(planServiceProvider).checkins(),
        ref.read(planServiceProvider).plans(),
      ]);
      MedsView? meds;
      if (widget.onMedicines != null) {
        try {
          meds = await ref.read(medsServiceProvider).view();
        } catch (_) {
          // a dose card is a help; the rest of the card still shows
        }
      }
      if (!mounted) return;
      setState(
        () => _now = careNow(
          results[0] as List<Visit>,
          results[1] as List<Checkin>,
          results[2] as List<RunningPlan>,
          ref.read(bookClockProvider)(),
          meds: meds,
        ),
      );
    } catch (_) {
      // nothing to show; Care itself says when it can't load
    }
  }

  Future<void> _open(Future<void> Function() f) async {
    await f();
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final n = _now;
    if (n == null) return const SizedBox.shrink();
    final (label, title, sub, glyph, onTap) = switch (n) {
      NowToken(:final visit) => (
        RxCopy.todayToken,
        'Token ${visit.token} · ${visit.doctor.fullName}',
        _tokenLine(visit),
        AdGlyph.clock,
        () => _open(() => widget.onVisit(visit)),
      ),
      NowCheckin(:final checkin) => (
        RxCopy.todayCheckin,
        RxCopy.checkinCard(checkin.doctor),
        '${RxCopy.better}, ${RxCopy.same.toLowerCase()} or ${RxCopy.worse.toLowerCase()}: one tap.',
        AdGlyph.chat,
        () => _open(() => widget.onCheckin(checkin)),
      ),
      NowDose(:final moment) => (
        RxCopy.todayDose,
        moment.state == MomentState.missed
            ? '${MedCopy.meal(moment.slot)}’s is still open'
            : '${MedCopy.meal(moment.slot)} · ${MedCopy.time(moment.minute)}',
        '${MedCopy.what(moment.meds)}: ${[for (final m in moment.meds) m.$1.item.name.split(' ').first].join(', ')}.',
        AdGlyph.pill,
        () => _open(widget.onMedicines!),
      ),
      NowPlan(:final plan, :final visit) => (
        RxCopy.todayPlan,
        RxCopy.planCard(plan),
        _planLine(plan),
        AdGlyph.pill,
        () => _open(() => visit == null ? widget.onCare() : widget.onPlan(visit)),
      ),
    };
    // its own space below it, so Today has no gap when there's nothing to show
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: _card(label, title, sub, glyph, onTap));
  }

  Widget _card(String label, String title, String sub, AdGlyph glyph, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: '$label. $title. $sub',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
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
                decoration: const BoxDecoration(color: AdColors.cream, shape: BoxShape.circle),
                child: AdIcon(glyph, size: 24, color: AdColors.vermilion),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                      style: KpType.sectionLabel.copyWith(color: AdColors.vermilion),
                    ),
                    const SizedBox(height: 4),
                    Text(title, style: KpType.tileTitle),
                    Text(sub, style: KpType.help),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _tokenLine(Visit v) {
    final live = v.live;
    return switch (v.status) {
      VisitStatus.called => 'It’s your turn. Go in.',
      VisitStatus.inRoom => 'You’re with the doctor. Your plan arrives here.',
      _ when live != null => '${BookCopy.ahead(live.ahead)} · ${BookCopy.aboutMin(live.waitMinutes)}',
      _ => 'Be there by ${BookCopy.time(v.startsAt.subtract(const Duration(minutes: 15)))}',
    };
  }

  static String _planLine(RunningPlan p) {
    final times = [
      if (p.items.any((i) => !i.needed && i.morning)) 'morning',
      if (p.items.any((i) => !i.needed && i.afternoon)) 'afternoon',
      if (p.items.any((i) => !i.needed && i.night)) 'night',
    ];
    if (times.isEmpty) return 'Only when needed, as the doctor wrote.';
    return 'Today: ${times.join(', ')}, as the doctor wrote.';
  }
}
