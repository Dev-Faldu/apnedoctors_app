import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../book/book.dart' show BookCopy;
import '../book/book_kit.dart';
import '../consent/consent_parts.dart' show KpSwitch;
import '../get_started/get_started_a.dart' show GsMood;
import '../her/her.dart' show herClockProvider;
import '../her/her_deep.dart' show HerDeepCopy;
import '../meds/meds.dart' show DoseStatus, MomentState, momentsOn;
import '../parent/parent.dart' show openerProvider;
import 'fam.dart';

// ---------------------------------------------------------------------------------------------------------------------
// FM-01 your fam

class FamScreen extends ConsumerStatefulWidget {
  const FamScreen({super.key, this.onBack, this.onAdd, this.onJoin, this.onMember, this.onWhoLooked});
  final VoidCallback? onBack;
  final Future<void> Function()? onAdd;
  final Future<void> Function()? onJoin;
  final ValueChanged<FamLink>? onMember;
  final VoidCallback? onWhoLooked;

  @override
  ConsumerState<FamScreen> createState() => _FamScreenState();
}

class _FamScreenState extends ConsumerState<FamScreen> {
  FamView? _view;
  bool _failed = false;
  bool _busy = false;
  String? _bad;
  FamWatcher? _sharing; // the sheet: what this person sees
  Set<FamShare> _shares = {};
  bool _stopping = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final v = await ref.read(famServiceProvider).view();
    if (mounted) {
      setState(() {
        _view = v;
        _failed = v == null;
      });
    }
  }

  Future<void> _then(Future<void> going) async {
    await going;
    if (mounted) await _load();
  }

  Future<void> _okay() async {
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);
    final at = await ref.read(famServiceProvider).okayToday();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = at == null ? FamCopy.notSaved : null;
    });
    await _load();
  }

  Future<void> _saveShares() async {
    final w = _sharing!;
    setState(() => _busy = true);
    final word = await ref.read(famServiceProvider).setShares(w.id, _shares);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : FamCopy.notSaved;
      _sharing = null;
    });
    await _load();
  }

  Future<void> _stop() async {
    final w = _sharing!;
    setState(() => _busy = true);
    final word = await ref.read(famServiceProvider).leave(w.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : FamCopy.notSaved;
      _sharing = null;
      _stopping = false;
    });
    await _load();
  }

  void _send(Uri u) => ref.read(openerProvider)(u);

  @override
  Widget build(BuildContext context) {
    final v = _view;
    final w = _sharing;
    return CarePage(
      label: FamCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      dock: v == null || v.teen
          ? null
          : PrimaryButton(label: FamCopy.add, onPressed: widget.onAdd == null ? null : () => _then(widget.onAdd!())),
      overlay: w == null
          ? null
          : CareSheet(
              title: _stopping ? FamCopy.stopTitle(w.name) : FamCopy.shareTitle(w.name),
              onClose: () => setState(() {
                _sharing = null;
                _stopping = false;
              }),
              children: _stopping
                  ? [
                      const SizedBox(height: 8),
                      Text(FamCopy.stopWhy, style: KpType.why),
                      const SizedBox(height: 18),
                      PrimaryButton(label: FamCopy.stopYes, loading: _busy, onPressed: _busy ? null : _stop),
                      Center(
                        child: CareQuiet(label: FamCopy.notNow, onTap: () => setState(() => _stopping = false)),
                      ),
                    ]
                  : [
                      const SizedBox(height: 8),
                      Text(FamCopy.shareWhy, style: KpType.why),
                      const SizedBox(height: 14),
                      _ShareSwitches(shares: _shares, onChanged: (s) => setState(() => _shares = s)),
                      const SizedBox(height: 14),
                      PrimaryButton(label: FamCopy.saveShares, loading: _busy, onPressed: _busy ? null : _saveShares),
                      Center(
                        child: CareQuiet(
                          label: FamCopy.stop(w.name),
                          color: AdColors.muted,
                          onTap: () => setState(() => _stopping = true),
                        ),
                      ),
                    ],
            ),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(FamCopy.title, time: time, mood: _busy ? GsMood.thinking : GsMood.happy),
          const SizedBox(height: 10),
          Text(FamCopy.why, style: KpType.why),
          const SizedBox(height: 18),
          if (v == null)
            _failed
                ? CareRetry(text: FamCopy.couldNotLoad, onRetry: _load, retryLabel: FamCopy.tryAgain)
                : const CareSkeleton(cards: 2)
          else if (v.teen)
            Text(FamCopy.notForAge, style: KpType.why)
          else
            ..._body(v),
          if (_bad != null) ...[const SizedBox(height: 12), Text(_bad!, style: KpType.helpBad)],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<Widget> _body(FamView v) => [
    if (v.sharesOkay) ...[
      CareCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CareRow(glyph: AdGlyph.sun, title: FamCopy.okayTitle, line: FamCopy.okayLine),
            const SizedBox(height: 12),
            if (v.okayToday == null)
              PrimaryButton(label: FamCopy.okayButton, loading: _busy, onPressed: _busy ? null : _okay)
            else
              CareGood(FamCopy.okayDone(BookCopy.time(v.okayToday!))),
          ],
        ),
      ),
      const SizedBox(height: 22),
    ],
    const CareLabel(FamCopy.lookOutFor),
    const SizedBox(height: 10),
    if (v.lookOutFor.isEmpty) Text(FamCopy.nobody, style: KpType.why),
    for (final l in v.lookOutFor) ...[
      l.active
          ? CareCard(
              label: '${l.name}. ${l.relation.label}. ${_okayLine(l) ?? FamCopy.sees(l.shares)}',
              onTap: widget.onMember == null ? null : () => widget.onMember!(l),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: CareRow(
                glyph: AdGlyph.family,
                title: l.name,
                line: [l.relation.label, ?_okayLine(l), FamCopy.sees(l.shares)].join(' · '),
                chevron: true,
              ),
            )
          : CareCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CareRow(
                    glyph: AdGlyph.clock,
                    title: l.name,
                    line: l.expired ? FamCopy.expired : FamCopy.invited(l.code!),
                    wash: AdColors.lockedFill,
                  ),
                  if (!l.expired && l.code != null)
                    Wrap(
                      spacing: 18,
                      children: [
                        CareQuiet(
                          label: FamCopy.sendWhatsApp,
                          onTap: () => _send(Uri.https('wa.me', '/', {'text': famInviteMessage(l.code!)})),
                        ),
                        CareQuiet(
                          label: FamCopy.sendText,
                          onTap: () => _send(Uri(scheme: 'sms', queryParameters: {'body': famInviteMessage(l.code!)})),
                        ),
                      ],
                    ),
                ],
              ),
            ),
      const SizedBox(height: 10),
    ],
    const SizedBox(height: 12),
    const CareLabel(FamCopy.lookOutForMe),
    const SizedBox(height: 10),
    if (v.lookOutForMe.isEmpty) Text(FamCopy.nobodyForMe, style: KpType.why),
    for (final w in v.lookOutForMe) ...[
      CareCard(
        label: '${w.name}. ${FamCopy.sees(w.shares)}',
        onTap: () => setState(() {
          _sharing = w;
          _shares = {...w.shares};
        }),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: CareRow(glyph: AdGlyph.heart, title: w.name, line: FamCopy.sees(w.shares), chevron: true),
      ),
      const SizedBox(height: 10),
    ],
    CareQuiet(label: FamCopy.haveCode, onTap: widget.onJoin == null ? null : () => _then(widget.onJoin!())),
    const SizedBox(height: 14),
    CareCard(
      label: '${FamCopy.whoLooked}. ${FamCopy.whoLookedLine}',
      onTap: widget.onWhoLooked,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: const CareRow(glyph: AdGlyph.eye, title: FamCopy.whoLooked, line: FamCopy.whoLookedLine, chevron: true),
    ),
    const SizedBox(height: 14),
    Text(FamCopy.children, style: KpType.help),
  ];

  String? _okayLine(FamLink l) => !l.shares.contains(FamShare.okay)
      ? null
      : (l.okayAt == null ? FamCopy.okayNotYet : FamCopy.okaySaid(BookCopy.time(l.okayAt!)));
}

/// What someone may see, as switches; everything off until they turn it on.
class _ShareSwitches extends StatelessWidget {
  const _ShareSwitches({required this.shares, required this.onChanged});
  final Set<FamShare> shares;
  final ValueChanged<Set<FamShare>> onChanged;

  @override
  Widget build(BuildContext context) {
    // with very large text the switch sits under the words, so they keep the card's whole width
    final big = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
    Set<FamShare> flip(FamShare s) => shares.contains(s) ? ({...shares}..remove(s)) : {...shares, s};
    return CareCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // the older screens (kept for their goldens) never had a hospital stay
          for (final (i, s) in FamShare.values.where((x) => x != FamShare.hospital).indexed) ...[
            if (i > 0) const SizedBox(height: 14),
            MergeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(flip(s)),
                child: big
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.label, style: KpType.rowTitle),
                              Text(s.line, style: KpType.help),
                            ],
                          ),
                          const SizedBox(height: 8),
                          KpSwitch(value: shares.contains(s), label: s.label, onChanged: (_) => onChanged(flip(s))),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.label, style: KpType.rowTitle),
                                Text(s.line, style: KpType.help),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          KpSwitch(value: shares.contains(s), label: s.label, onChanged: (_) => onChanged(flip(s))),
                        ],
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FM-02 add to your fam

class AddFamScreen extends ConsumerStatefulWidget {
  const AddFamScreen({super.key, this.onBack, this.onDone});
  final VoidCallback? onBack;
  final VoidCallback? onDone;

  @override
  ConsumerState<AddFamScreen> createState() => _AddFamScreenState();
}

class _AddFamScreenState extends ConsumerState<AddFamScreen> {
  FamRelation _relation = FamRelation.father;
  final _name = TextEditingController();
  final _nameF = FocusNode();
  bool _busy = false;
  bool _tried = false;
  String? _bad;
  String? _code;

  @override
  void dispose() {
    _name.dispose();
    _nameF.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    setState(() => _tried = true);
    if (_name.text.trim().length < 2) return;
    setState(() {
      _busy = true;
      _bad = null;
    });
    final r = await ref.read(famServiceProvider).invite(_name.text.trim(), _relation);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _code = r.code;
      _bad = r.code == null ? famRefusal(r.word) : null;
    });
  }

  void _send(Uri u) => ref.read(openerProvider)(u);

  @override
  Widget build(BuildContext context) {
    final code = _code;
    return CarePage(
      label: FamCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      dock: code == null
          ? PrimaryButton(label: FamCopy.makeCode, loading: _busy, onPressed: _busy ? null : _make)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrimaryButton(
                  label: FamCopy.sendWhatsApp,
                  onPressed: () => _send(Uri.https('wa.me', '/', {'text': famInviteMessage(code)})),
                ),
                Center(
                  child: CareQuiet(
                    label: FamCopy.sendText,
                    onTap: () => _send(Uri(scheme: 'sms', queryParameters: {'body': famInviteMessage(code)})),
                  ),
                ),
              ],
            ),
      body: (context, time) => CareScroll(
        top: code == null
            ? [
                CareHeadline(FamCopy.addTitle, time: time, mood: _busy ? GsMood.thinking : GsMood.happy),
                const SizedBox(height: 10),
                Text(FamCopy.addWhy, style: KpType.why),
                const SizedBox(height: 20),
                const CareLabel(FamCopy.who),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in FamRelation.values)
                      CareChip(label: r.label, on: _relation == r, onTap: () => setState(() => _relation = r)),
                  ],
                ),
                const SizedBox(height: 18),
                CareField(
                  label: FamCopy.nameField,
                  hint: FamCopy.nameHint,
                  controller: _name,
                  focusNode: _nameF,
                  max: 60,
                  words: true,
                  error: _tried && _name.text.trim().length < 2 ? FamCopy.needName : null,
                  onChanged: (_) => setState(() {}),
                  last: true,
                ),
                const SizedBox(height: 12),
                Text(FamCopy.children, style: KpType.help),
                if (_bad != null) ...[const SizedBox(height: 12), Text(_bad!, style: KpType.helpBad)],
              ]
            : [
                CareHeadline(FamCopy.codeTitle, time: time, mood: GsMood.celebrating),
                const SizedBox(height: 10),
                Text(FamCopy.codeWhy(_name.text.trim()), style: KpType.why),
                const SizedBox(height: 22),
                Semantics(
                  label: 'Code ${code.split('').join(' ')}',
                  excludeSemantics: true,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      // eight tiles on one line, a gap after the fourth, as wide as the page allows (36 at most)
                      final w = ((box.maxWidth - 14 - 6 * 4) / 8).clamp(24.0, 36.0);
                      final chars = code.split('');
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final (i, ch) in chars.indexed) ...[
                            if (i > 0) SizedBox(width: i == 4 ? 14 : 4),
                            Container(
                              width: w,
                              height: w * 4 / 3,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: AdColors.white,
                                borderRadius: BorderRadius.all(Radius.circular(12)),
                                boxShadow: AdShadow.card,
                              ),
                              child: FittedBox(child: Text(ch, style: KpType.tileTitle)),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: CareQuiet(label: FamCopy.done, color: AdColors.muted, onTap: widget.onDone),
                ),
              ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FM-03 join with a code

class JoinFamScreen extends ConsumerStatefulWidget {
  const JoinFamScreen({super.key, this.onBack, this.onJoined});
  final VoidCallback? onBack;
  final VoidCallback? onJoined;

  @override
  ConsumerState<JoinFamScreen> createState() => _JoinFamScreenState();
}

class _JoinFamScreenState extends ConsumerState<JoinFamScreen> {
  final _code = TextEditingController();
  final _codeF = FocusNode();
  String? _from;
  Set<FamShare> _shares = {};
  bool _busy = false;
  String? _bad;
  String? _good;

  @override
  void dispose() {
    _code.dispose();
    _codeF.dispose();
    super.dispose();
  }

  String get _clean => _code.text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _bad = null;
    });
    final r = await ref.read(famServiceProvider).preview(_clean);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _from = r.from;
      _bad = r.from == null ? famRefusal(r.word, sentBy: r.sentBy) : null;
    });
  }

  Future<void> _join() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _bad = null;
    });
    final word = await ref.read(famServiceProvider).join(_clean, _shares);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : famRefusal(word);
      _good = word == null ? FamCopy.joined(_from!) : null;
    });
    if (word == null) widget.onJoined?.call();
  }

  @override
  Widget build(BuildContext context) {
    final from = _from;
    return CarePage(
      label: FamCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      dock: from == null
          ? PrimaryButton(label: FamCopy.check, loading: _busy, onPressed: _busy || _clean.length != 8 ? null : _check)
          : _good != null
          ? null
          : PrimaryButton(label: FamCopy.join(from), loading: _busy, onPressed: _busy ? null : _join),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(
            from == null ? FamCopy.joinTitle : FamCopy.wantsTitle(from),
            time: time,
            mood: _busy ? GsMood.thinking : GsMood.listening,
          ),
          const SizedBox(height: 10),
          if (from == null) ...[
            Text(FamCopy.joinWhy, style: KpType.why),
            const SizedBox(height: 18),
            CareField(
              label: FamCopy.codeField,
              hint: FamCopy.codeHint,
              controller: _code,
              focusNode: _codeF,
              max: 9,
              onChanged: (_) => setState(() {}),
              last: true,
            ),
          ] else ...[
            Text(FamCopy.wantsWhy, style: KpType.why),
            const SizedBox(height: 18),
            _ShareSwitches(shares: _shares, onChanged: (s) => setState(() => _shares = s)),
          ],
          if (_bad != null) ...[const SizedBox(height: 12), Text(_bad!, style: KpType.helpBad)],
          if (_good != null) ...[const SizedBox(height: 12), CareGood(_good!)],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FM-06 someone in your fam

class FamMemberScreen extends ConsumerStatefulWidget {
  const FamMemberScreen({super.key, required this.link, this.onBack, this.onStopped});
  final FamLink link;
  final VoidCallback? onBack;
  final VoidCallback? onStopped;

  @override
  ConsumerState<FamMemberScreen> createState() => _FamMemberScreenState();
}

class _FamMemberScreenState extends ConsumerState<FamMemberScreen> {
  FamMember? _m;
  bool _failed = false;
  bool _sheet = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final m = await ref.read(famServiceProvider).member(widget.link.id);
    if (mounted) {
      setState(() {
        _m = m;
        _failed = m == null;
      });
    }
  }

  Future<void> _stop() async {
    setState(() {
      _sheet = false;
      _busy = true;
    });
    final word = await ref.read(famServiceProvider).leave(widget.link.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (word == null) widget.onStopped?.call();
  }

  @override
  Widget build(BuildContext context) {
    final m = _m;
    final name = widget.link.name;
    return CarePage(
      label: FamCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      overlay: _sheet
          ? CareSheet(
              title: FamCopy.stopLookingTitle(name),
              onClose: () => setState(() => _sheet = false),
              children: [
                const SizedBox(height: 8),
                Text(FamCopy.stopLookingWhy, style: KpType.why),
                const SizedBox(height: 18),
                PrimaryButton(label: FamCopy.stopYes, onPressed: _stop),
                Center(
                  child: CareQuiet(label: FamCopy.notNow, onTap: () => setState(() => _sheet = false)),
                ),
              ],
            )
          : null,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(name.toLowerCase(), time: time, mood: _busy ? GsMood.thinking : GsMood.happy),
          const SizedBox(height: 10),
          Text(FamCopy.memberWhy(widget.link.relation), style: KpType.why),
          const SizedBox(height: 18),
          if (m == null)
            _failed
                ? CareRetry(text: FamCopy.couldNotLoad, onRetry: _load, retryLabel: FamCopy.tryAgain)
                : const CareSkeleton(cards: 2)
          else ...[
            if (m.shares.isEmpty) Text(FamCopy.sharesNothing, style: KpType.why),
            if (m.shares.contains(FamShare.okay)) ...[
              CareCard(
                child: CareRow(
                  glyph: AdGlyph.sun,
                  title: FamCopy.okayTitle,
                  line: m.okayAt == null ? FamCopy.okayNotYet : FamCopy.okaySaid(BookCopy.time(m.okayAt!)),
                ),
              ),
              const SizedBox(height: 18),
            ],
            if (m.visits != null) ...[
              const CareLabel(FamCopy.appointments),
              const SizedBox(height: 10),
              if (m.visits!.isEmpty) Text(FamCopy.noAppointments, style: KpType.why),
              for (final v in m.visits!) ...[
                CareCard(
                  child: CareRow(
                    glyph: AdGlyph.calendar,
                    title: 'Dr ${v.doctor}',
                    line: [
                      BookCopy.when(v.startsAt, ref.read(herClockProvider)()),
                      'token ${v.token}',
                      ?v.place,
                    ].join(' · '),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
            ],
            if (m.meds != null) ...[
              const CareLabel(FamCopy.medicinesToday),
              const SizedBox(height: 10),
              ..._meds(m),
              const SizedBox(height: 8),
            ],
            if (m.records != null) ...[
              const CareLabel(FamCopy.papers),
              const SizedBox(height: 10),
              if (m.records!.isEmpty) Text(FamCopy.noPapers, style: KpType.why),
              for (final p in m.records!) ...[
                CareCard(
                  child: CareRow(
                    glyph: AdGlyph.doc,
                    title: p.title,
                    line: [p.kind.label, ?p.place, HerDeepCopy.longDate(p.on)].join(' · '),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
            const SizedBox(height: 6),
            Text(FamCopy.logged, style: KpType.help),
            CareQuiet(
              label: FamCopy.stopLooking(name),
              color: AdColors.muted,
              onTap: _busy ? null : () => setState(() => _sheet = true),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _meds(FamMember m) {
    final moments = momentsOn(m.meds!, m.today, ref.read(herClockProvider)());
    if (moments.isEmpty) return [Text(FamCopy.noMedicines, style: KpType.why)];
    return [
      for (final mo in moments) ...[
        CareCard(
          child: CareRow(
            glyph: mo.state == MomentState.done ? AdGlyph.check : AdGlyph.clock,
            title:
                '${BookCopy.time(DateTime.utc(2000, 1, 1).add(Duration(minutes: mo.minute - 330)))} · '
                '${mo.meds.where((x) => x.$2?.status == DoseStatus.taken).length} of ${mo.meds.length} taken',
            line: mo.meds.map((x) => x.$1.item.name).join(', '),
          ),
        ),
        const SizedBox(height: 10),
      ],
    ];
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FM-07 who looked

class WhoLookedScreen extends ConsumerStatefulWidget {
  const WhoLookedScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  ConsumerState<WhoLookedScreen> createState() => _WhoLookedScreenState();
}

class _WhoLookedScreenState extends ConsumerState<WhoLookedScreen> {
  List<Looked>? _looked;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final l = await ref.read(famServiceProvider).whoLooked();
    if (mounted) {
      setState(() {
        _looked = l;
        _failed = l == null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _looked;
    final now = ref.read(herClockProvider)();
    return CarePage(
      label: FamCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(FamCopy.lookedTitle, time: time, mood: GsMood.listening),
          const SizedBox(height: 10),
          Text(FamCopy.lookedWhy, style: KpType.why),
          const SizedBox(height: 18),
          if (l == null)
            _failed
                ? CareRetry(text: FamCopy.couldNotLoad, onRetry: _load, retryLabel: FamCopy.tryAgain)
                : const CareSkeleton(cards: 2)
          else if (l.isEmpty)
            Text(FamCopy.nobodyLooked, style: KpType.why)
          else
            for (final x in l) ...[
              CareCard(
                child: CareRow(
                  glyph: AdGlyph.eye,
                  title: FamCopy.lookedLine(x.who, x.what),
                  line: BookCopy.when(x.at, now),
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FM-05 I'm okay, on Today

/// Today's "I'm okay" card: only for someone who shares it with their fam, until they've said it today.
class FamOkayCard extends ConsumerStatefulWidget {
  const FamOkayCard({super.key});

  @override
  ConsumerState<FamOkayCard> createState() => _FamOkayCardState();
}

class _FamOkayCardState extends ConsumerState<FamOkayCard> {
  FamView? _view;
  DateTime? _said;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // a side card: if the fam service can't even be reached, Today goes on without it
    try {
      ref.read(famServiceProvider).view().then((v) {
        if (mounted) setState(() => _view = v);
      }, onError: (_) {});
    } catch (_) {}
  }

  Future<void> _okay() async {
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);
    final at = await ref.read(famServiceProvider).okayToday();
    if (mounted) {
      setState(() {
        _busy = false;
        _said = at;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    if (v == null || !v.sharesOkay || (v.okayToday != null && _said == null)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CareCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CareRow(glyph: AdGlyph.sun, title: FamCopy.okayTitle, line: FamCopy.okayLine),
            const SizedBox(height: 12),
            if (_said != null)
              CareGood(FamCopy.okayDone(BookCopy.time(_said!)))
            else
              PrimaryButton(label: FamCopy.okayButton, loading: _busy, onPressed: _busy ? null : _okay),
          ],
        ),
      ),
    );
  }
}
