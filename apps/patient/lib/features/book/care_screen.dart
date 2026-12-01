import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import 'book.dart';
import 'book_kit.dart';
import 'token_screens.dart' show TokenTicket;

/// CR-01: your care: everyone, or one person; the next token as a ticket; the rest coming up; your doctors (book them
/// again); past visits. Messages, getting ready and video come later.
class CareScreen extends ConsumerStatefulWidget {
  const CareScreen({
    super.key,
    required this.onBack,
    required this.onOpen,
    required this.onFind,
    required this.onDoctor,
    this.onMedicines,
    this.onRecords,
  });
  final VoidCallback onBack;

  /// Your medicines, in your day (docs/product/specs/medicines.md).
  final VoidCallback? onMedicines;

  /// Your records: visits, papers, vaccines, readings (docs/product/specs/records.md).
  final VoidCallback? onRecords;

  /// Opens one; returns when they come back (the list is read again).
  final Future<void> Function(Visit visit) onOpen;
  final VoidCallback onFind;
  final ValueChanged<VisitDoctor> onDoctor;

  @override
  ConsumerState<CareScreen> createState() => _CareScreenState();
}

class _CareScreenState extends ConsumerState<CareScreen> {
  List<Visit>? _visits;
  bool _failed = false;
  String? _who; // null: everyone; 'me'; or a person's id

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final v = await ref.read(bookServiceProvider).visits();
      if (mounted) setState(() => _visits = v);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open(Visit v) async {
    await widget.onOpen(v);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final all = _visits;
    final people = <String, String>{
      for (final v in all ?? const <Visit>[])
        if (!v.forSelf && v.personId != null) v.personId!: v.visitorName.split(' ').first,
    };
    bool mine(Visit v) => _who == null || (_who == 'me' ? v.forSelf : v.personId == _who);
    final shown = [
      for (final v in all ?? const <Visit>[])
        if (mine(v)) v,
    ];
    final coming = [
      for (final v in shown)
        if (v.upcoming(now)) v,
    ];
    final past = [
      for (final v in shown)
        if (!v.upcoming(now)) v,
    ];
    final doctors = <String, VisitDoctor>{for (final v in shown) v.doctor.id: v.doctor};
    return CarePage(
      label: BookCopy.careLabel,
      onBack: widget.onBack,
      dock: PrimaryButton(label: BookCopy.findADoctor, onPressed: widget.onFind),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(BookCopy.yourCare, time: time),
          if (people.isNotEmpty) ...[
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  for (final (id, label) in <(String?, String)>[
                    (null, BookCopy.everyone),
                    ('me', 'Me'),
                    for (final e in people.entries) (e.key, e.value),
                  ]) ...[
                    CareChip(label: label, on: _who == id, onTap: () => setState(() => _who = id)),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ],
          if (widget.onMedicines != null) ...[
            const SizedBox(height: 18),
            CareCard(
              label: '${BookCopy.yourMedicines}. ${BookCopy.yourMedicinesLine}',
              onTap: widget.onMedicines,
              child: Row(
                children: [
                  const AdIcon(AdGlyph.pill, size: 26, color: AdColors.vermilion),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(BookCopy.yourMedicines, style: KpType.tileTitle),
                        Text(BookCopy.yourMedicinesLine, style: KpType.help),
                      ],
                    ),
                  ),
                  const CareChevron(),
                ],
              ),
            ),
          ],
          if (widget.onRecords != null) ...[
            const SizedBox(height: 12),
            CareCard(
              label: '${BookCopy.yourRecords}. ${BookCopy.yourRecordsLine}',
              onTap: widget.onRecords,
              child: Row(
                children: [
                  const AdIcon(AdGlyph.doc, size: 26, color: AdColors.vermilion),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(BookCopy.yourRecords, style: KpType.tileTitle),
                        Text(BookCopy.yourRecordsLine, style: KpType.help),
                      ],
                    ),
                  ),
                  const CareChevron(),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (_failed && all == null)
            CareRetry(text: BookCopy.couldNotLoad, onRetry: _load, retryLabel: BookCopy.tryAgain)
          else if (all == null)
            const CareSkeleton()
          else if (shown.isEmpty)
            Text(BookCopy.noVisits, style: KpType.why)
          else ...[
            if (coming.isNotEmpty) ...[
              const CareLabel(BookCopy.next),
              const SizedBox(height: 10),
              CareCard(
                padding: EdgeInsets.zero,
                onTap: () => _open(coming.first),
                label: 'Token ${coming.first.token}, ${BookCopy.when(coming.first.startsAt, now)}',
                child: TokenTicket(visit: coming.first, now: now, stamp: BookCopy.status(coming.first)),
              ),
              const SizedBox(height: 12),
              for (final v in coming.skip(1)) ...[
                _VisitRow(visit: v, now: now, onTap: () => _open(v)),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 12),
            ],
            if (doctors.isNotEmpty) ...[
              const CareLabel(BookCopy.yourDoctors),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    for (final d in doctors.values) ...[
                      CareCard(
                        onTap: () => widget.onDoctor(d),
                        label: d.fullName,
                        padding: const EdgeInsets.all(14),
                        child: SizedBox(
                          width: 112,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DoctorRound(name: d.fullName, size: 44),
                              const SizedBox(height: 8),
                              Text(d.fullName, style: KpType.toggleTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                              Text(d.department?.label ?? d.speciality ?? '', style: KpType.help, maxLines: 1),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
            ],
            if (past.isNotEmpty) ...[
              const CareLabel(BookCopy.pastVisits),
              const SizedBox(height: 10),
              for (final v in past) ...[
                _VisitRow(visit: v, now: now, onTap: () => _open(v)),
                const SizedBox(height: 10),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _VisitRow extends StatelessWidget {
  const _VisitRow({required this.visit, required this.now, required this.onTap});
  final Visit visit;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = visit;
    final status = BookCopy.status(v);
    final open = v.upcoming(now);
    return CareCard(
      onTap: onTap,
      label: [BookCopy.when(v.startsAt, now), 'token ${v.token}', v.doctor.fullName, v.visitorName, status].join('. '),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Row(
        children: [
          Container(
            width: 58,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: open ? AdColors.tileOn : AdColors.lockedFill,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Column(
                children: [
                  Text(BookCopy.chipMonth(istDay(v.startsAt)), style: KpType.tileDay),
                  Text('${istDay(v.startsAt).day}', style: KpType.tileDate),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${v.doctor.fullName} · ${v.forSelf ? 'you' : v.visitorName.split(' ').first}',
                  style: KpType.rowTitle,
                ),
                Text('${BookCopy.time(v.startsAt)} · token ${v.token} · ${v.place.name}', style: KpType.help),
                const SizedBox(height: 6),
                CarePill(
                  status,
                  fill: open ? AdColors.okFill : AdColors.lockedFill,
                  ink: open ? AdColors.okText : AdColors.muted,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const CareChevron(),
        ],
      ),
    );
  }
}
