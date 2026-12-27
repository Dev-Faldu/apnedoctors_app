import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../book/book.dart' show BookCopy, bookClockProvider;
import '../book/book_kit.dart';
import 'reminders.dart';

/// You → Reminders (RE-06): what this phone will remind you of next, whether the phone lets it, a test reminder, and
/// the honest line that taps from our server come with push. Opening it also brings the reminders up to date.
class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  ({List<Reminder> set, int quieted})? _plan;
  bool? _allowed;
  bool _loading = true;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = ref.read(reminderSchedulerProvider);
    final allowed = await s.allowed();
    final sync = ref.read(reminderSyncProvider);
    final p = await sync.plan();
    if (p != null) await s.replaceAll(p.set);
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _plan = p ?? sync.last;
      _loading = false;
    });
  }

  Future<void> _turnOn() async {
    HapticFeedback.selectionClick();
    final ok = await ref.read(reminderSchedulerProvider).ask();
    if (!mounted) return;
    setState(() => _allowed = ok);
    if (ok) await _load();
  }

  Future<void> _test() async {
    HapticFeedback.selectionClick();
    await ref
        .read(reminderSchedulerProvider)
        .showNow(
          Reminder(
            id: 1,
            kind: ReminderKind.medicine,
            at: ref.read(bookClockProvider)(),
            title: ReminderCopy.testTitle,
            body: ReminderCopy.testBody,
            route: '/you/reminders',
          ),
        );
    if (mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final p = _plan;
    return CarePage(
      label: ReminderCopy.label,
      onBack: widget.onBack,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(ReminderCopy.title, time: time),
          const SizedBox(height: 8),
          Text(ReminderCopy.why, style: KpType.why),
          const SizedBox(height: 18),
          if (_loading)
            const CareSkeleton(cards: 2, height: 72)
          else ...[
            if (_allowed == false) ...[
              CareCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(ReminderCopy.phoneOff, style: KpType.why),
                    const SizedBox(height: 12),
                    PrimaryButton(label: ReminderCopy.turnOn, onPressed: _turnOn),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],
            const CareLabel(ReminderCopy.nextLabel),
            const SizedBox(height: 10),
            if (p == null || p.set.isEmpty)
              Text(ReminderCopy.none, style: KpType.why)
            else
              CareCard(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                child: Column(
                  children: [
                    for (final (i, r) in p.set.take(8).indexed)
                      CareFact(
                        glyph: switch (r.kind) {
                          ReminderKind.visit => AdGlyph.calendar,
                          ReminderKind.later => AdGlyph.clock,
                          ReminderKind.medicine => AdGlyph.pill,
                          ReminderKind.cup => AdGlyph.lock,
                          ReminderKind.vaccine => AdGlyph.shield,
                          ReminderKind.gap => AdGlyph.clock,
                          ReminderKind.change => AdGlyph.pill,
                        },
                        title: r.title,
                        sub: '${BookCopy.when(r.at, now)} · ${r.body}',
                        last: i == p.set.take(8).length - 1,
                      ),
                  ],
                ),
              ),
            if (p != null && p.quieted > 0) ...[
              const SizedBox(height: 10),
              Text(ReminderCopy.quieted(p.quieted), style: KpType.help),
            ],
            const SizedBox(height: 18),
            if (_allowed == true)
              Center(
                child: _sent
                    ? Text(ReminderCopy.testSent, style: KpType.helpGood, textAlign: TextAlign.center)
                    : TextLinkButton(label: ReminderCopy.test, onTap: _test),
              ),
            const SizedBox(height: 10),
            Text(ReminderCopy.choicesLine, style: KpType.help),
            const SizedBox(height: 6),
            Text(ReminderCopy.pushLater, style: KpType.help),
          ],
        ],
      ),
    );
  }
}
