import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/kp_icons.dart';
import '../../shared/widgets/primary_button.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../account/account.dart' show rememberedProvider;
import '../card/card.dart';
import '../card/card_art.dart';
import '../consent/consent_parts.dart' show KpSwitch;
import '../launch/launch_store.dart';
import '../notify/notify.dart';
import '../space/space.dart';
import '../review/review.dart' show ReviewCopy, reviewServiceProvider;
import '../review/review_screens.dart' show ReviewEntry;
import '../space/space_art.dart';
import '../get_started/get_started_a.dart';
import '../today/today.dart' show todayClockProvider;
import 'you.dart';

/// You (docs/product/specs/you.md): Today's light across the top with "you." and your profile card; then your card,
/// your rules, notifications, the assistant, your data and your account, each a calm card on paper. Switches save at
/// once and go back with a note if they can't (YOU-04, YOU-06). Nothing here claims more than the app does.
class YouScreen extends ConsumerStatefulWidget {
  const YouScreen({
    super.key,
    required this.kind,
    this.firstName = '',
    this.teen = false,
    this.onBack,
    this.onShowCard,
    this.onEditCard,
    this.onOpenHer,
    this.onReadNotice,
    this.onSignOut,
    this.onDeleted,
    this.onReview,
    this.onAi,
    this.onReminders,
  });

  final SpaceKind kind;
  final String firstName;
  final bool teen;
  final VoidCallback? onBack;

  /// Each returns when its page closes, so You can show what changed (a new card, YOU-03).
  final Future<void> Function()? onShowCard;
  final Future<void> Function()? onEditCard;
  final Future<void> Function()? onOpenHer;
  final Future<void> Function()? onReadNotice;

  /// You → AI and automation (companion.md, AI).
  final VoidCallback? onAi;

  /// You → Reminders on this phone (RE-06).
  final VoidCallback? onReminders;
  final ValueChanged<bool>? onSignOut;

  /// After a deletion was asked and seen: sign out and forget this account on the phone.
  final VoidCallback? onDeleted;

  /// For the team (reviewers only, PR6): the partners waiting to be checked.
  final VoidCallback? onReview;

  @override
  ConsumerState<YouScreen> createState() => _YouScreenState();
}

class _YouScreenState extends ConsumerState<YouScreen> with TickerProviderStateMixin {
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6);

  YouData? _data;
  bool _loading = true;
  final _saving = <String>{};
  String? _rulesNote;
  String? _notifyNote;
  String? _dataNote;
  bool _exporting = false;

  // deleting the account (YOU-23–YOU-27): which question is open, and how it went
  late final _sheet = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 280),
  );
  String? _confirm;
  bool _deleting = false;
  DateTime? _deletedOn;
  String? _deleteNote;

  /// Whether this person checks partners (the server decides; PR-23).
  bool _reviewer = false;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.onReview != null) {
      ref.read(reviewServiceProvider).amReviewer().then((yes) {
        if (mounted && yes) setState(() => _reviewer = true);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && _ticker.isActive) _ticker.stop();
    if (!reduced && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _sheet.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _ask(String kind) {
    HapticFeedback.selectionClick();
    setState(() {
      _confirm = kind;
      _deleteNote = null;
    });
    MediaQuery.disableAnimationsOf(context) ? _sheet.value = 1 : _sheet.forward(from: 0);
  }

  Future<void> _closeSheet() async {
    if (_deleting || _deletedOn != null) return; // a request in flight, or done: only Okay closes it
    MediaQuery.disableAnimationsOf(context) ? _sheet.value = 0 : await _sheet.reverse();
    if (mounted) setState(() => _confirm = null);
  }

  Future<void> _delete() async {
    if (_deleting) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _deleting = true;
      _deleteNote = null;
    });
    final r = await ref.read(youServiceProvider).requestDeletion();
    if (!mounted) return;
    setState(() {
      _deleting = false;
      switch (r) {
        case DeletionSet(:final on):
          _deletedOn = on;
        case DeletionRefused(:final word):
          _deleteNote = switch (word) {
            'not_ready' => YouCopy.deleteNotReady,
            'on_hold' => YouCopy.deleteOnHold,
            _ => YouCopy.notSaved,
          };
      }
    });
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = await ref.read(youServiceProvider).load();
    if (!mounted) return;
    setState(() {
      _data = d;
      _loading = false;
    });
  }

  Future<void> _setUse(String purpose, bool on) async {
    final d = _data;
    if (d == null || _saving.contains(purpose)) return; // one save at a time (YOU-12)
    if (on && d.teenWaiting) {
      setState(() => _rulesNote = YouCopy.parentFirst); // YOU-05
      return;
    }
    setState(() {
      _saving.add(purpose);
      _rulesNote = null;
      _data = purpose == 'improve' ? d.copyWith(improve: on) : d.copyWith(research: on);
    });
    final r = await ref.read(youServiceProvider).setUse(purpose, on);
    if (!mounted) return;
    setState(() {
      _saving.remove(purpose);
      if (r != YouSave.saved) {
        _data = d; // back as it was (YOU-04)
        _rulesNote = r == YouSave.parentFirst ? YouCopy.parentFirst : YouCopy.notSaved;
      }
    });
  }

  Future<void> _setNotify(NotifyChoices next) async {
    final d = _data;
    if (d == null || _saving.contains('notify')) return;
    setState(() {
      _saving.add('notify');
      _notifyNote = null;
      _data = d.copyWith(notify: next);
    });
    final r = await ref.read(youServiceProvider).saveNotify(next, osAllowed: d.osAllowed);
    if (!mounted) return;
    setState(() {
      _saving.remove('notify');
      if (r != YouSave.saved) {
        _data = d;
        _notifyNote = YouCopy.notSaved;
      }
    });
  }

  Future<void> _download() async {
    if (_exporting) return;
    HapticFeedback.selectionClick();
    setState(() {
      _exporting = true;
      _dataNote = null;
    });
    final doc = await ref.read(youServiceProvider).export();
    var offered = false;
    if (doc != null) {
      final now = ref.read(todayClockProvider)();
      offered = await ref.read(fileSharerProvider)(exportFileName(now), exportBytes(doc));
    }
    if (!mounted) return;
    setState(() {
      _exporting = false;
      if (!offered) _dataNote = YouCopy.downloadFailed;
    });
  }

  Future<void> _after(Future<void> Function()? open) async {
    if (open == null) return;
    await open();
    if (mounted) setState(() {}); // the card may have changed
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    final store = ref.read(launchStoreProvider);
    final room = mq.size.width - 2 * AdSpace.side;
    final card = EmergencyCard.decode(store.emergencyCard);
    final masked = ref.watch(rememberedProvider)?.masked;
    final title = HeadlineFit.fitted(KpType.h1(), YouCopy.title, room - 92);

    final header = Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(AdSpace.side, mq.padding.top + 8, AdSpace.side, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // a detail page: Back and the section's name, then the headline with the a in its seat
              Row(
                children: [
                  Transform.translate(
                    offset: const Offset(-12, 0),
                    child: KpBackButton(onTap: widget.onBack, label: YouCopy.back),
                  ),
                  ExcludeSemantics(child: Text('YOU', style: KpType.sectionLabel)),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: HeadlineFit.grow(title, YouCopy.title, room - 92),
                        child: Text(YouCopy.title, style: title),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IgnorePointer(
                    child: SizedBox(
                      width: 84,
                      height: 84 * GetStartedA.size.height / GetStartedA.size.width,
                      child: FittedBox(
                        child: GetStartedA(time: _clock, mood: GsMood.happy, reduced: reduced),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _ProfileCard(
                firstName: widget.firstName,
                lastName: _data?.lastName,
                masked: masked,
                since: _data?.since,
                kind: widget.kind,
                time: _clock,
                reduced: reduced,
                onOpenHer: widget.kind == SpaceKind.her ? () => _after(widget.onOpenHer) : null,
              ),
            ],
          ),
        ),
      ],
    );

    final d = _data;
    final notLoaded = !_loading && d == null;

    final page = ColoredBox(
      color: AdColors.paper,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Padding(
              padding: EdgeInsets.fromLTRB(AdSpace.side, 18, AdSpace.side, math.max(24, mq.padding.bottom + 16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ---- your card
                  _Section(
                    label: YouCopy.card,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(card == null ? YouCopy.noCardWhy : YouCopy.cardWhy, style: KpType.help),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    if (card != null)
                                      _Pill(label: YouCopy.showCard, ink: true, onTap: () => _after(widget.onShowCard)),
                                    _Pill(
                                      label: card == null ? YouCopy.makeCard : YouCopy.changeCard,
                                      ink: card == null,
                                      onTap: () => _after(widget.onEditCard),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (card != null) ...[
                            const SizedBox(width: 10),
                            IgnorePointer(
                              child: ExcludeSemantics(
                                child: Transform.rotate(
                                  angle: -.12,
                                  child: CardStage(
                                    card: card,
                                    name: widget.firstName,
                                    kind: widget.kind,
                                    time: _clock,
                                    width: math.min(118, room * .34),
                                    flipped: false,
                                    enter: kAlwaysCompleteAnimation,
                                    reduced: true,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                  // ---- your rules
                  _Section(
                    label: YouCopy.rules,
                    children: [
                      if (_loading)
                        const _Loading()
                      else if (notLoaded)
                        _Retry(onTap: _load)
                      else ...[
                        Text(
                          d!.careSince == null ? YouCopy.careUnknown : YouCopy.careOn(d.careSince!),
                          style: KpType.rowTitle,
                        ),
                        _SwitchRow(
                          title: YouCopy.improve,
                          sub: YouCopy.improveSub,
                          value: d.improve,
                          onChanged: _saving.contains('improve') ? null : (v) => _setUse('improve', v),
                        ),
                        _SwitchRow(
                          title: YouCopy.research,
                          sub: YouCopy.researchSub,
                          value: d.research,
                          onChanged: _saving.contains('research') ? null : (v) => _setUse('research', v),
                        ),
                        if (_rulesNote != null) _Note(_rulesNote!),
                        TextLinkButton(label: YouCopy.takeBackCare, onTap: () => _ask('care')),
                      ],
                      TextLinkButton(label: YouCopy.readNotice, onTap: () => _after(widget.onReadNotice)),
                    ],
                  ),
                  // ---- notifications
                  _Section(
                    label: YouCopy.notifications,
                    children: [
                      if (_loading)
                        const _Loading()
                      else if (notLoaded)
                        _Retry(onTap: _load)
                      else ...[
                        for (final k in NotifyKind.values)
                          _SwitchRow(
                            title: k.label,
                            value: (d!.notify ?? const NotifyChoices()).allows(k),
                            onChanged: _saving.contains('notify')
                                ? null
                                : (_) => _setNotify((d.notify ?? const NotifyChoices()).toggled(k)),
                          ),
                        _SwitchRow(
                          title: YouCopy.quiet,
                          sub: YouCopy.quietWhy,
                          value: (d!.notify ?? const NotifyChoices()).quietNights,
                          onChanged: _saving.contains('notify')
                              ? null
                              : (v) => _setNotify((d.notify ?? const NotifyChoices()).withQuiet(v)),
                        ),
                        if (_notifyNote != null) _Note(_notifyNote!),
                        const SizedBox(height: 6),
                        Text(YouCopy.phoneDecides, style: KpType.help),
                        if (widget.onReminders != null)
                          TextLinkButton(label: YouCopy.remindersLink, onTap: widget.onReminders!),
                      ],
                    ],
                  ),
                  // ---- the assistant
                  _Section(
                    label: YouCopy.assistant,
                    children: [
                      _SwitchRow(
                        title: YouCopy.useIt,
                        sub: YouCopy.useItWhy,
                        value: !store.assistantOff,
                        onChanged: (v) async {
                          await store.setAssistantOff(!v);
                          if (mounted) setState(() {});
                        },
                      ),
                      const SizedBox(height: 6),
                      for (final line in const [
                        YouCopy.reads,
                        YouCopy.keeps,
                        YouCopy.forgets,
                        YouCopy.runsOn,
                        YouCopy.sos,
                      ])
                        _Fact(line),
                      if (widget.onAi != null) TextLinkButton(label: YouCopy.aiLink, onTap: widget.onAi!),
                    ],
                  ),
                  // ---- your data
                  _Section(
                    label: YouCopy.data,
                    children: [
                      Text(YouCopy.whoLooked, style: KpType.rowTitle),
                      const SizedBox(height: 2),
                      Text(YouCopy.onlyYou, style: KpType.help),
                      const SizedBox(height: 14),
                      Text(YouCopy.downloadWhy, style: KpType.help),
                      const SizedBox(height: 10),
                      PrimaryButton(
                        label: YouCopy.download,
                        busyLabel: YouCopy.preparing,
                        loading: _exporting,
                        tone: ButtonTone.ink,
                        onPressed: _download,
                      ),
                      if (_dataNote != null) _Note(_dataNote!),
                    ],
                  ),
                  // ---- for the team: only the people at ApneDoctors who check partners
                  if (_reviewer && widget.onReview != null)
                    _Section(
                      label: ReviewCopy.forTheTeam,
                      children: [ReviewEntry(onTap: widget.onReview!)],
                    ),
                  // ---- account
                  if (widget.onSignOut != null)
                    _Section(
                      label: YouCopy.account,
                      children: [
                        Text(YouCopy.signOutWhy, style: KpType.help),
                        const SizedBox(height: 10),
                        PrimaryButton(
                          label: YouCopy.signOut,
                          tone: ButtonTone.ink,
                          onPressed: () {
                            HapticFeedback.mediumImpact();
                            widget.onSignOut!(false);
                          },
                        ),
                        TextLinkButton(label: YouCopy.signOutForget, onTap: () => widget.onSignOut!(true)),
                        TextLinkButton(label: YouCopy.deleteAccount, onTap: () => _ask('delete')),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Text(YouCopy.help, style: KpType.help),
                  const SizedBox(height: 8),
                  Text(YouCopy.emergency, style: KpType.rowTitle),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Stack(
      children: [
        Positioned.fill(child: page),
        if (_confirm != null) ...[
          Positioned.fill(
            child: FadeTransition(
              opacity: _sheet,
              child: GestureDetector(
                onTap: _closeSheet,
                child: const ColoredBox(color: AdColors.scrim),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: _sheet, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
              child: _DeleteSheet(
                care: _confirm == 'care',
                deleting: _deleting,
                deletedOn: _deletedOn,
                note: _deleteNote,
                bottomPad: math.max(20, mq.padding.bottom),
                onConfirm: _delete,
                onKeep: _closeSheet,
                onDownload: _download,
                onOkay: () => widget.onDeleted?.call(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Your profile card: the initial in a die-cut sticker, the name, the masked number, your space, since when.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.firstName,
    required this.lastName,
    required this.masked,
    required this.since,
    required this.kind,
    required this.time,
    required this.reduced,
    this.onOpenHer,
  });
  final String firstName;
  final String? lastName;
  final String? masked;
  final DateTime? since;
  final SpaceKind kind;
  final ValueListenable<double> time;
  final bool reduced;
  final VoidCallback? onOpenHer;

  @override
  Widget build(BuildContext context) {
    final first = firstName.trim();
    final name = [first, ?lastName].where((s) => s.isNotEmpty).join(' ');
    final spaceLabel = switch (kind) {
      SpaceKind.her => 'her space',
      SpaceKind.his => 'his space',
      SpaceKind.your => 'your space',
    };
    final chip = Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
      decoration: BoxDecoration(
        color: AdColors.paper,
        borderRadius: const BorderRadius.all(Radius.circular(22)),
        border: Border.all(color: AdColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // a private space: the set's lock on a wash of the space's colour
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: kind.dots.withValues(alpha: .14), shape: BoxShape.circle),
            child: AdIcon(AdGlyph.lock, size: 17, color: kind.onWhite),
          ),
          const SizedBox(width: 8),
          Text(spaceLabel, style: KpType.cardTitle.copyWith(fontSize: 16)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: const BoxDecoration(
        color: AdColors.white,
        borderRadius: BorderRadius.all(Radius.circular(28)),
        boxShadow: AdShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AdColors.vermilion,
                  shape: BoxShape.circle,
                  border: Border.all(color: AdColors.white, width: 4),
                  boxShadow: AdShadow.lift,
                ),
                child: SizedBox.square(
                  dimension: 64,
                  child: Center(
                    child: MediaQuery.withNoTextScaling(
                      child: Text(
                        (first.isEmpty ? 'a' : first[0]).toUpperCase(),
                        style: KpType.tileTitle.copyWith(color: AdColors.white, fontSize: 28),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (name.isNotEmpty) Text(name, style: KpType.tileTitle.copyWith(fontSize: 26)),
                    if (masked != null) Text(masked!, style: KpType.rowTitle.copyWith(color: AdColors.body)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (onOpenHer != null)
                Semantics(
                  button: true,
                  label: 'Open her space',
                  excludeSemantics: true,
                  child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onOpenHer, child: chip),
                )
              else
                chip,
              if (since != null) Text(YouCopy.since(since!), style: KpType.help),
            ],
          ),
        ],
      ),
    );
  }
}

/// A part of You: a small label, then its card.
class _Section extends StatelessWidget {
  const _Section({required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(label.toUpperCase(), style: KpType.sectionLabel)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
          decoration: const BoxDecoration(
            color: AdColors.white,
            borderRadius: BorderRadius.all(Radius.circular(22)),
            boxShadow: AdShadow.card,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ],
    ),
  );
}

/// A setting with a switch: its name, what it means, the switch on the right.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.value, required this.onChanged, this.sub});
  final String title;
  final String? sub;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      children: [
        Expanded(
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: KpType.rowTitle),
                if (sub != null) Text(sub!, style: KpType.help),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        KpSwitch(value: value, onChanged: onChanged, label: sub == null ? title : '$title. $sub'),
      ],
    ),
  );
}

/// One true thing about the assistant, with a small painted dot.
class _Fact extends StatelessWidget {
  const _Fact(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 7, right: 10),
          child: SizedBox.square(
            dimension: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(color: AdColors.vermilion, shape: BoxShape.circle),
            ),
          ),
        ),
        Expanded(
          child: Text(text, style: KpType.help.copyWith(color: AdColors.body)),
        ),
      ],
    ),
  );
}

/// A round pill button: ink, or an outline.
class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.onTap, this.ink = false});
  final String label;
  final VoidCallback onTap;
  final bool ink;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: ink ? AdColors.ink : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(24)),
          border: Border.all(color: AdColors.ink, width: 1.5),
        ),
        child: Text(label, style: KpType.cardTitle.copyWith(fontSize: 16, color: ink ? AdColors.white : AdColors.ink)),
      ),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Semantics(
      liveRegion: true,
      child: Text(text, style: KpType.help.copyWith(color: AdColors.errorText)),
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Text('Getting your details', style: KpType.help),
  );
}

/// YOU-07: it couldn't load; nothing made up in its place.
class _Retry extends StatelessWidget {
  const _Retry({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(YouCopy.couldNotLoad, style: KpType.help),
      TextLinkButton(label: YouCopy.tryAgain, onTap: onTap),
    ],
  );
}

/// Delete my account / Take back your yes to care: what happens, in plain words, before anything happens (YOU-23,
/// YOU-25). Once asked: the date, and Okay (YOU-24).
class _DeleteSheet extends StatelessWidget {
  const _DeleteSheet({
    required this.care,
    required this.deleting,
    required this.deletedOn,
    required this.note,
    required this.bottomPad,
    required this.onConfirm,
    required this.onKeep,
    required this.onDownload,
    required this.onOkay,
  });
  final bool care;
  final bool deleting;
  final DateTime? deletedOn;
  final String? note;
  final double bottomPad;
  final VoidCallback onConfirm;
  final VoidCallback onKeep;
  final VoidCallback onDownload;
  final VoidCallback onOkay;

  @override
  Widget build(BuildContext context) {
    final done = deletedOn;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
      decoration: const BoxDecoration(
        color: AdColors.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AdSpace.side, 22, AdSpace.side, bottomPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: done != null
              ? [
                  Semantics(header: true, child: Text(YouCopy.deletedTitle, style: KpType.sheetTitle)),
                  const SizedBox(height: 10),
                  Semantics(liveRegion: true, child: Text(YouCopy.deletedOn(done), style: KpType.why)),
                  const SizedBox(height: 8),
                  Text(YouCopy.changeMind, style: KpType.help),
                  const SizedBox(height: 18),
                  PrimaryButton(label: YouCopy.okay, tone: ButtonTone.ink, onPressed: onOkay),
                ]
              : [
                  Semantics(
                    header: true,
                    child: Text(care ? YouCopy.careTitle : YouCopy.deleteTitle, style: KpType.sheetTitle),
                  ),
                  const SizedBox(height: 10),
                  if (care) ...[Text(YouCopy.careWhy, style: KpType.why), const SizedBox(height: 8)],
                  for (final line in const [YouCopy.lockedNow, YouCopy.erasedIn30, YouCopy.changeMind]) _Fact(line),
                  const SizedBox(height: 6),
                  TextLinkButton(label: YouCopy.copyFirst, onTap: onDownload),
                  if (note != null) _Note(note!),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: care ? YouCopy.confirmCare : YouCopy.confirmDelete,
                    busyLabel: YouCopy.deleting,
                    loading: deleting,
                    onPressed: onConfirm,
                  ),
                  TextLinkButton(label: YouCopy.keepIt, onTap: onKeep),
                ],
        ),
      ),
    );
  }
}
