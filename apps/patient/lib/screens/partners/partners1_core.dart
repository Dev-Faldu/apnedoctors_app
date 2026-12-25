// Partners, joining and the homes (plan "Partners"; deep 14: PT1, PT2, PT3, Q1, Q2, L1, B1; look 6f). Built one screen
// at a time. In the real app every screen here runs on `20261224130000_partners` (deployed 2026-12-24, PN-01–PN-10)
// and the application (`save_pro_application`, the papers, the selfie, P4); in the atlas a sample pharmacy (Shree
// Medical, Rakesh the owner) and lab (Pathcare Labs, where Rakesh is the pathologist) live in memory with the
// server's own rules.
//
// Nothing is made up: orders, samples, stock and money arrive with their own screens; until then each says it
// switches on soon. The home shows only what is real today: the licences, the team, the invites waiting.

import 'dart:async';

import 'package:clock/clock.dart';

import 'package:flutter/widgets.dart';

import '../../features/partners/partners.dart';
import '../../features/pro/pro.dart' show ProField, ProKind, ProSaveRefused, ProSaved, proFields, proTitleKey;
import '../atlas.dart';
import '../kit.dart';
import '../pro/pro_kit.dart' show ProNote;
import '../../features/partners/orders.dart' show OrderStatus, OrgOrderRow;
import 'partner_kit.dart';
import '../../features/partners/stock.dart' show medicinesOf;
import 'partners2_pharmacy.dart' show PharmacyWords;
import 'partners3_stock.dart' show StockWords;
import 'partners4_lab.dart' show LabSide;
import '../../features/partners/lab.dart' show LabStatus, slotLabel;
import '../../features/partners/ambulance_memory.dart' show MemoryAmbulanceService;
import '../../features/partners/bloodbank_memory.dart' show MemoryBloodBankService;
import '../../features/partners/equipment_memory.dart' show MemoryEquipmentService;
import '../../features/partners/homecare.dart' show CareStatus;
import '../../features/partners/homecare_memory.dart' show MemoryHomeCareService;
import '../../features/partners/imaging.dart' show ScanStatus;
import '../../features/partners/imaging_memory.dart' show MemoryImagingService;
import '../../features/book/book.dart' show istDay;
import 'partners6_imaging.dart' show ScanWords;
import 'partners7_homecare.dart' show CareWords;
import 'partners8_ambulance.dart' show AmbWords;
import 'partners9_bloodbank.dart' show BloodWords;
import 'partners10_equipment.dart' show EquipWords;

const _part = 'Joining and the homes';

ScreenEntry _e(String id, String name, ProKind kind, WidgetBuilder b) => partnerEntry(_part, id, name, kind, b);

final List<ScreenEntry> partnerCoreScreens = [
  _e('PT1', 'What do you run?', ProKind.pharmacy, (c) => const PartnerKindPick()),
  _e('PT1-picked', 'What do you run? A lab picked', ProKind.lab, (c) => const PartnerKindPick(picked: ProKind.lab)),
  _e('PT2', 'Let’s verify you', ProKind.pharmacy, (c) => const PartnerVerify(kind: ProKind.pharmacy)),
  _e('PT2-lab', 'Let’s verify you: a lab', ProKind.lab, (c) => const PartnerVerify(kind: ProKind.lab)),
  _e(
    'PT2-wrong',
    'Let’s verify you: a licence number the register never uses',
    ProKind.pharmacy,
    (c) => const PartnerVerify(
      kind: ProKind.pharmacy,
      sample: {
        'store_name': 'Shree Medical',
        'drug_licence_20': 'GJ-AHD-20B-1182',
        'drug_licence_21': 'GJ-AHD-21B-1182',
        'gstin': '24ABCDE1234',
        'pharmacist_registration': 'GPC 44102',
      },
    ),
  ),
  _e('PT3', 'Your team', ProKind.pharmacy, (c) => const PartnerTeamScreen()),
  _e('PT3-member', 'Your team, as the lab’s pathologist', ProKind.lab, (c) => const PartnerTeamScreen(org: 'o-path')),
  _e(
    'PT3-code',
    'Your team: the code for someone invited',
    ProKind.pharmacy,
    (c) => const PartnerCodeMoment(name: 'Mona', org: 'Shree Medical', role: TeamRole.counter, code: 'KM7Q2H3P'),
  ),
  _e('PT3-join', 'Type your team code', ProKind.pharmacy, (c) => const PartnerJoin()),
  _e('Q1', 'Welcome: the pharmacy’s day', ProKind.pharmacy, (c) => const PartnerToday(home: ProKind.pharmacy)),
  _e('Q1-none', 'Welcome: not approved yet', ProKind.pharmacy, (c) => const PartnerToday(empty: true)),
  _e('Q2', 'Licences', ProKind.pharmacy, (c) => const PartnerLicences()),
  _e(
    'Q2-lapsed',
    'Licences: one lapsed, new orders paused',
    ProKind.pharmacy,
    (c) => const PartnerLicences(lapse: true),
  ),
  _e('L1', 'Today: the lab', ProKind.lab, (c) => const PartnerToday(org: 'o-path', home: ProKind.lab)),
  _e('PTODAY', 'Today: any partner', ProKind.optician, (c) => const PartnerToday(sampleKind: ProKind.optician)),
  _e('B1', 'Switch between your businesses', ProKind.pharmacy, (c) => const PartnerBusinesses()),
];

/// This screen's partners state: the real app's, else a sample in memory for [org].
LivePartners _partners(BuildContext context, {String org = 'o-shree'}) =>
    LiveWorld.maybeOf(context)?.pro?.partners ?? LivePartners.sample(org: org);

// ---------------------------------------------------------------------------------------------------------------- PT1

/// PT1: what do you run? Eight capsules in their own pairs, the hospital last (its home is ApneDoctors OS), and a way in for
/// someone joining a team.
class PartnerKindPick extends StatefulWidget {
  const PartnerKindPick({super.key, this.picked});
  final ProKind? picked;

  @override
  State<PartnerKindPick> createState() => _PartnerKindPickState();
}

class _PartnerKindPickState extends State<PartnerKindPick> {
  late ProKind? _kind = widget.picked;
  String? _said;
  bool _busy = false;

  Future<void> _go() async {
    final k = _kind;
    if (k == null) {
      setState(() => _said = PartnerWords.pickFirst);
      return;
    }
    final pro = LiveWorld.read(context)?.pro;
    if (pro != null) {
      setState(() => _busy = true);
      pro
        ..kind = k
        ..app = null;
      await pro.keepKind?.call(k.server);
      if (!mounted) return;
      setState(() => _busy = false);
    }
    to(context, 'PT2');
  }

  Widget _row(ProKind k, {String? line}) {
    final on = _kind == k;
    final p = Porcelain.of(context);
    final c = p.colors;
    final pal = partnerRole(k).palette(c);
    return Semantics(
      selected: on,
      button: true,
      label: k.label,
      child: Pressable(
        onTap: () => setState(() {
          _kind = k;
          _said = null;
        }),
        child: AnimatedContainer(
          duration: porcelainMotion(context) ? PorcelainTimes.quick : Duration.zero,
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
          decoration: ShapeDecoration(
            color: c.card,
            shape: StadiumBorder(
              side: BorderSide(color: on ? pal.deep : c.hairline, width: on ? 2 : 1),
            ),
            shadows: on ? p.shadows.floatChrome : null,
          ),
          child: ExcludeSemantics(
            child: Row(
              children: [
                PartnerCircle(partnerGlyph(k), kind: k),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(k.label, style: PorcelainText.row.copyWith(color: c.ink)),
                      Text(line ?? k.asks, style: PorcelainText.sub.copyWith(color: c.muted)),
                    ],
                  ),
                ),
                if (on) ...[const SizedBox(width: 8), RisoIcon(RisoGlyph.check, size: 22, color: pal.deep)],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FlowStepScaffold(
      step: 1,
      total: 4,
      question: PartnerWords.whatTitle,
      line: PartnerWords.whatLine,
      onBack: () => back(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final k in partnerKinds) ...[_row(k), const SizedBox(height: 10)],
          const SizedBox(height: 6),
          _row(ProKind.hospital, line: PartnerWords.hospitalLine),
          const SizedBox(height: 14),
          Center(
            child: TextLink(label: PartnerWords.haveCode, onPressed: () => to(context, 'PT3-join')),
          ),
          Center(
            child: TextLink(label: PartnerWords.doctor, onPressed: () => to(context, 'P2')),
          ),
          if (_said case final s?) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(s, style: PorcelainText.body.copyWith(color: c.warningDeep)),
            ),
          ],
        ],
      ),
      action: CapsuleButton(label: PartnerWords.next, expand: true, busy: _busy, onPressed: _busy ? null : _go),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- PT2

/// PT2: the licences each kind needs, typed exactly as printed, checked on the phone with the server's own patterns
/// (PR-04) and kept on the application; a person checks each against its register.
class PartnerVerify extends StatefulWidget {
  const PartnerVerify({super.key, this.kind, this.sample});

  /// The kind applying; the real app reads it from [LivePro.kind].
  final ProKind? kind;

  /// What's typed already, for the atlas.
  final Map<String, String>? sample;

  @override
  State<PartnerVerify> createState() => _PartnerVerifyState();
}

class _PartnerVerifyState extends State<PartnerVerify> {
  final _fields = <String, TextEditingController>{};
  final _wrong = <String, String>{};
  ProKind _kind = ProKind.pharmacy;
  String? _said;
  bool _busy = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final pro = LiveWorld.maybeOf(context)?.pro;
    _kind = pro != null && pro.kind.partner ? pro.kind : (widget.kind ?? ProKind.pharmacy);
    final had = {...?pro?.app?.details, ...?widget.sample};
    for (final f in proFields[_kind]!) {
      _fields[f.key] = TextEditingController(text: had[f.key] ?? '');
    }
    if (widget.sample != null) _check();
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool _check() {
    _wrong.clear();
    for (final f in proFields[_kind]!) {
      final w = f.check(_fields[f.key]!.text);
      if (w != null) _wrong[f.key] = w;
    }
    return _wrong.isEmpty;
  }

  Future<void> _go() async {
    if (!_check()) {
      setState(() => _said = PartnerWords.fixFirst);
      return;
    }
    final pro = LiveWorld.read(context)?.pro;
    if (pro == null) {
      to(context, 'P3c');
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await pro.apply.save(_kind, {for (final e in _fields.entries) e.key: e.value.text.trim()});
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case ProSaved():
        try {
          pro.app = await pro.apply.mine(_kind) ?? pro.app;
        } catch (_) {
          // the next screen reads it again
        }
        if (mounted) to(context, 'P3c');
      case ProSaveRefused(:final field, :final word):
        setState(() {
          if (field != null) _wrong[field] = proFields[_kind]!.firstWhere((f) => f.key == field).rule;
          _said = field == null ? (word == 'not_signed_in' ? PartnerWords.refusal(word) : PartnerWords.notSaved) : null;
        });
    }
  }

  Widget _field(ProField f) {
    final c = Porcelain.of(context).colors;
    final w = _wrong[f.key];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(f.label, muted: true),
          const SizedBox(height: 6),
          Semantics(
            label: f.label,
            child: PzInput(
              hint: f.hint,
              controller: _fields[f.key],
              onChanged: (_) {
                if (_wrong.containsKey(f.key)) setState(() => _wrong.remove(f.key));
              },
            ),
          ),
          if (w != null) ...[
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(w, style: PorcelainText.body.copyWith(color: c.warningDeep)),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final fields = proFields[_kind]!;
    final title = fields.firstWhere((f) => f.key == proTitleKey(_kind));
    return PartnerScope(
      kind: _kind,
      child: FlowStepScaffold(
        step: 2,
        total: 4,
        question: PartnerWords.verifyTitle,
        line: PartnerWords.verifyLine,
        onBack: () => back(context),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PartnerCircle(partnerGlyph(_kind), kind: _kind),
                const SizedBox(width: 12),
                Expanded(child: Txt.row(_kind.label)),
              ],
            ),
            const SizedBox(height: 16),
            _field(title),
            for (final f in fields)
              if (f.key != title.key) _field(f),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(padding: EdgeInsets.only(top: 8), child: LiveDot()),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Txt.row(PartnerWords.personApproves),
                      Txt.sub(
                        _kind == ProKind.hospital ? PartnerWords.hospitalNote : PartnerWords.personLine,
                        muted: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_said case final s?) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(s, style: PorcelainText.body.copyWith(color: c.warningDeep)),
              ),
            ],
          ],
        ),
        action: CapsuleButton(
          label: _busy ? PartnerWords.saving : PartnerWords.next,
          expand: true,
          busy: _busy,
          onPressed: _busy ? null : _go,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- PT3

/// PT3: the team. Each person with their one role; the owner invites by phone (a code that works only from that number,
/// sent by the owner on WhatsApp or as a text), changes a role, takes someone off (asked first) and cancels an invite;
/// anyone else can leave. What each role sees, said plainly.
class PartnerTeamScreen extends StatefulWidget {
  const PartnerTeamScreen({super.key, this.org = 'o-shree'});

  /// The sample business in the atlas.
  final String org;

  @override
  State<PartnerTeamScreen> createState() => _PartnerTeamScreenState();
}

class _PartnerTeamScreenState extends State<PartnerTeamScreen> {
  LivePartners? _ps;
  bool _reading = false;
  bool _failed = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ps != null) return;
    _ps = _partners(context, org: widget.org);
    unawaited(_read());
  }

  Future<void> _read() async {
    final ps = _ps!;
    if (ps.org == null || ps.orgs == null) {
      final all = await ps.service.orgs();
      if (all.value case final list? when list.isNotEmpty) {
        ps
          ..orgs = list
          ..org ??= list.first.id;
      }
    }
    final org = ps.org;
    if (org == null || !mounted) return;
    setState(() => _reading = true);
    final r = await ps.service.team(org);
    if (!mounted) return;
    setState(() {
      _reading = false;
      if (r.value case final t?) {
        ps.teams[org] = t;
        _failed = false;
      } else {
        _failed = true;
        if (r.word != 'failed') _said = PartnerWords.refusal(r.word);
      }
    });
  }

  ProKind get _kind =>
      _ps?.home?.org.kind ?? _ps?.orgs?.where((o) => o.id == _ps?.org).firstOrNull?.kind ?? ProKind.pharmacy;

  String get _orgName =>
      _ps?.home?.org.name ?? _ps?.orgs?.where((o) => o.id == _ps?.org).firstOrNull?.name ?? 'your business';

  Future<void> _invite(Team t) async {
    final made = await showPorcelainSheet<({String name, TeamRole role, String code})>(
      context,
      title: PartnerWords.inviteTitle,
      builder: (context) => _InviteSheet(ps: _ps!, roles: t.roles.where((r) => r != TeamRole.owner).toList()),
    );
    if (made == null || !mounted) return;
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => PartnerScope(
          kind: _kind,
          child: PartnerCodeMoment(name: made.name, org: _orgName, role: made.role, code: made.code),
        ),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );
    if (mounted) await _read();
  }

  Future<bool> _ask(String title, String line, String yes) async =>
      await showPorcelainSheet<bool>(
        context,
        title: title,
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Txt.sub(line),
            const SizedBox(height: 18),
            CapsuleButton(label: yes, expand: true, onPressed: () => Navigator.of(context).pop(true)),
            const SizedBox(height: 8),
            CapsuleButton(
              label: PartnerWords.notNow,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _member(Team t, TeamMember m) async {
    final ps = _ps!;
    // a second tap after leaving finds no business open: nothing to do
    final org = ps.org;
    if (org == null) return;
    if (m.me) {
      if (t.role == TeamRole.owner) return;
      if (!await _ask(PartnerWords.leaveAsk, PartnerWords.leaveLine, PartnerWords.leaveYes)) return;
      final r = await ps.service.leave(org);
      if (!mounted) return;
      if (r.ok) {
        ps
          ..teams.remove(org)
          ..homes.remove(org)
          ..orgs = null
          ..org = null;
        to(context, 'B1');
      } else {
        setState(() => _said = PartnerWords.refusal(r.word));
      }
      return;
    }
    if (t.role != TeamRole.owner || m.user == null || m.role == TeamRole.owner) return;
    final picked = await showPorcelainSheet<Object>(
      context,
      title: m.name,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Txt.label(PartnerWords.changeRole, muted: true),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in t.roles.where((r) => r != TeamRole.owner))
                PzChip(
                  r.label,
                  on: r == m.role,
                  palette: Porcelain.of(context).palette,
                  onTap: () => Navigator.of(context).pop(r),
                ),
            ],
          ),
          const SizedBox(height: 20),
          CapsuleButton(
            label: PartnerWords.remove,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => Navigator.of(context).pop('remove'),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    MAnswer<bool> r;
    if (picked == 'remove') {
      if (!await _ask(PartnerWords.removeAsk, PartnerWords.removeLine, PartnerWords.removeYes)) return;
      r = await ps.service.remove(org, m.user!);
    } else if (picked is TeamRole && picked != m.role) {
      r = await ps.service.setRole(org, m.user!, picked);
    } else {
      return;
    }
    if (!mounted) return;
    setState(() => _said = r.ok ? null : PartnerWords.refusal(r.word));
    await _read();
  }

  Future<void> _waiting(TeamInvite i) async {
    final ps = _ps!;
    final what = await showPorcelainSheet<String>(
      context,
      title: i.name,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Txt.sub(PartnerWords.waitingLine(i), muted: true),
          const SizedBox(height: 18),
          CapsuleButton(
            label: PartnerWords.sendAgain,
            expand: true,
            onPressed: () => Navigator.of(context).pop('send'),
          ),
          const SizedBox(height: 8),
          CapsuleButton(
            label: PartnerWords.cancelInvite,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => Navigator.of(context).pop('cancel'),
          ),
        ],
      ),
    );
    if (what == null || !mounted) return;
    if (what == 'send') {
      await Navigator.of(context).push<void>(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => PartnerScope(
            kind: _kind,
            child: PartnerCodeMoment(name: i.name, org: _orgName, role: i.role, code: i.code),
          ),
          transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
        ),
      );
      return;
    }
    final r = await ps.service.cancelInvite(i.id);
    if (!mounted) return;
    setState(() => _said = r.ok ? null : PartnerWords.refusal(r.word));
    await _read();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ps = _ps;
    final t = ps?.org == null ? null : ps!.teams[ps.org];
    if (t == null) {
      return DetailScaffold(
        title: PartnerWords.teamTitle,
        onBack: () => back(context),
        hero: _reading || !_failed
            ? const Skeleton(label: PartnerWords.reading, child: SkeletonBlock(height: 180))
            : ProNote(
                title: PartnerWords.cantRead,
                body: _said ?? PartnerWords.cantReadLine,
                glyph: RisoGlyph.patients,
                footer: CapsuleButton(label: PartnerWords.tryAgain, onPressed: _read),
              ),
        sections: const [],
      );
    }
    final owner = t.role == TeamRole.owner;
    return DetailScaffold(
      title: PartnerWords.teamTitle,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_orgName, style: PorcelainText.row.copyWith(color: c.ink)),
          Text(PartnerWords.teamLine, style: PorcelainText.body.copyWith(color: c.muted)),
          if (_failed) ...[
            const SizedBox(height: 8),
            Text(PartnerWords.offline, style: PorcelainText.body.copyWith(color: c.muted)),
          ],
          if (_said case final s?) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(s, style: PorcelainText.body.copyWith(color: c.warningDeep)),
            ),
          ],
        ],
      ),
      sections: [
        Section(
          PartnerWords.people,
          child: ListCard(
            children: [
              for (final m in t.members)
                ListRow(
                  title: m.me ? '${m.name} (${PartnerWords.you.toLowerCase()})' : m.name,
                  subtitle: m.role.sees,
                  leading: PartnerCircle(m.role == TeamRole.owner ? RisoGlyph.idcard : RisoGlyph.patients),
                  below: Align(
                    alignment: Alignment.centerLeft,
                    child: KindPill(label: m.role.label, palette: p.palette),
                  ),
                  chevron: (owner && !m.me && m.role != TeamRole.owner) || (m.me && !owner),
                  onTap: (owner && !m.me && m.role != TeamRole.owner) || (m.me && !owner) ? () => _member(t, m) : null,
                ),
            ],
          ),
        ),
        if (owner && (t.invites?.isNotEmpty ?? false))
          Section(
            PartnerWords.waiting,
            child: ListCard(
              children: [
                for (final i in t.invites!)
                  ListRow(
                    title: i.name,
                    subtitle: PartnerWords.waitingLine(i),
                    leading: const PartnerCircle(RisoGlyph.phone),
                    onTap: () => _waiting(i),
                  ),
              ],
            ),
          ),
        Section(
          PartnerWords.roles,
          child: ListCard(
            children: [
              for (final r in t.roles)
                ListRow(title: r.label, subtitle: r.sees, leading: const PartnerCircle(RisoGlyph.lock)),
            ],
          ),
        ),
        if (!owner)
          Center(
            child: TextLink(label: PartnerWords.leave, onPressed: () => _member(t, t.members.firstWhere((m) => m.me))),
          ),
      ],
      action: owner ? CapsuleButton(label: PartnerWords.invite, expand: true, onPressed: () => _invite(t)) : null,
    );
  }
}

/// Invite someone: their name, their number and one role; nothing is sent from here (the owner sends the code).
class _InviteSheet extends StatefulWidget {
  const _InviteSheet({required this.ps, required this.roles});
  final LivePartners ps;
  final List<TeamRole> roles;

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  TeamRole? _role;
  String? _said;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final name = _name.text.trim();
    final role = _role;
    final digits = mobileDigits(_phone.text);
    final wrong = name.isEmpty
        ? 'name_needed'
        : digits == null
        ? 'phone_invalid'
        : role == null
        ? 'role_unknown'
        : null;
    if (wrong != null) {
      setState(() => _said = PartnerWords.refusal(wrong));
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final org = widget.ps.org;
    if (org == null) return;
    final r = await widget.ps.service.invite(org, digits!, name, role!);
    if (!mounted) return;
    if (r.value case final made?) {
      Navigator.of(context).pop((name: name, role: role, code: made.code));
      return;
    }
    setState(() {
      _busy = false;
      _said = PartnerWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Txt.label(PartnerWords.inviteName, muted: true),
        const SizedBox(height: 6),
        Semantics(
          label: PartnerWords.inviteName,
          child: PzInput(controller: _name),
        ),
        const SizedBox(height: 14),
        const Txt.label(PartnerWords.invitePhone, muted: true),
        const SizedBox(height: 6),
        Semantics(
          label: PartnerWords.invitePhone,
          child: PzInput(controller: _phone, keyboardType: TextInputType.phone, icon: RisoGlyph.phone),
        ),
        const SizedBox(height: 14),
        const Txt.label(PartnerWords.inviteRole, muted: true),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in widget.roles)
              PzChip(
                r.label,
                on: _role == r,
                palette: Porcelain.of(context).palette,
                onTap: () => setState(() {
                  _role = r;
                  _said = null;
                }),
              ),
          ],
        ),
        if (_role case final r?) ...[const SizedBox(height: 8), Txt.sub(r.sees, muted: true)],
        if (_said case final s?) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(s, style: PorcelainText.body.copyWith(color: c.warningDeep)),
          ),
        ],
        const SizedBox(height: 18),
        CapsuleButton(label: PartnerWords.send, expand: true, busy: _busy, onPressed: _busy ? null : _send),
      ],
    );
  }
}

/// The code someone was invited with, as two rows of four, sent by the owner themselves (WhatsApp or a text).
class PartnerCodeMoment extends StatelessWidget {
  const PartnerCodeMoment({super.key, required this.name, required this.org, required this.role, required this.code});
  final String name;
  final String org;
  final TeamRole role;
  final String code;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    Widget row(String four) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, ch) in four.split('').indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          SizedBox(
            width: 52,
            height: 62,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                border: Border.all(color: p.palette.deep, width: 1.5),
              ),
              child: Center(child: MediaQuery.withNoTextScaling(child: Txt.display(ch))),
            ),
          ),
        ],
      ],
    );

    Future<void> send(Uri u) async {
      final wrong = await LiveWorld.read(context)?.save(OpenLink(u));
      if (wrong != null && context.mounted) {
        await showPorcelainSheet<void>(context, title: 'That didn’t open', builder: (context) => Txt.sub(wrong));
      }
    }

    final words = PartnerWords.message(org, role.label, code);
    void done() => Navigator.of(context).maybePop();
    return FullMoment(
      hero: Semantics(
        label: 'The code: ${code.split('').join(' ')}',
        child: ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [row(code.substring(0, 4)), const SizedBox(height: 10), row(code.substring(4))],
            ),
          ),
        ),
      ),
      title: PartnerWords.codeTitle(name),
      line: PartnerWords.codeLine(name),
      actions: [
        CapsuleButton(
          label: PartnerWords.sendWhatsApp,
          expand: true,
          onPressed: () => send(Uri.https('wa.me', '/', {'text': words})),
        ),
        CapsuleButton(
          label: PartnerWords.sendText,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => send(Uri(scheme: 'sms', queryParameters: {'body': words})),
        ),
        TextLink(label: PartnerWords.done, onPressed: done),
      ],
      onClose: done,
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- PT3-join

/// Joining a team with the code the owner sent: any case, spaces and dashes; it works only from the number invited.
class PartnerJoin extends StatefulWidget {
  const PartnerJoin({super.key});

  @override
  State<PartnerJoin> createState() => _PartnerJoinState();
}

class _PartnerJoinState extends State<PartnerJoin> {
  final _code = TextEditingController();
  LivePartners? _ps;
  String? _said;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ps ??= _partners(context);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = teamCode(_code.text);
    if (code == null) {
      setState(() => _said = PartnerWords.refusal('code_wrong'));
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final ps = _ps!;
    final r = await ps.service.join(code);
    if (!mounted) return;
    if (r.value case final org?) {
      final pro = LiveWorld.read(context)?.pro;
      ps
        ..orgs = null
        ..org = org.id;
      pro?.kind = org.kind;
      await pro?.keepKind?.call(org.kind.server);
      if (mounted) to(context, partnerHome(org.kind));
      return;
    }
    setState(() {
      _busy = false;
      _said = r.word == 'already_in_team' ? PartnerWords.alreadyYours : PartnerWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FlowStepScaffold(
      question: PartnerWords.joinTitle,
      line: PartnerWords.joinLine,
      onBack: () => back(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: PartnerWords.joinTitle,
            child: PzInput(hint: PartnerWords.joinHint, controller: _code, big: true, icon: RisoGlyph.lock),
          ),
          if (_said case final s?) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(s, style: PorcelainText.body.copyWith(color: c.warningDeep)),
            ),
          ],
        ],
      ),
      action: CapsuleButton(label: PartnerWords.join, expand: true, busy: _busy, onPressed: _busy ? null : _join),
    );
  }
}

// ------------------------------------------------------------------------------------------------------ Q1, L1, PTODAY

/// The partner's Today (boards PartnerPharmacy and PartnerLab): the business, its kind and the date, a greeting, and a
/// floating stack of what needs the person now, from real things only (a lapsed licence first, then one running out,
/// then someone invited who hasn't joined). Orders and samples arrive with their own screens and say so here.
class PartnerToday extends StatefulWidget {
  const PartnerToday({super.key, this.org = 'o-shree', this.empty = false, this.sampleKind, this.home});

  /// The sample business in the atlas.
  final String org;

  /// The home this is (Q1 the pharmacy's, L1 the lab's): someone who runs both opens that kind's business here.
  final ProKind? home;

  /// The atlas's "not approved yet".
  final bool empty;

  /// The atlas's other kinds: the sample made as that kind.
  final ProKind? sampleKind;

  @override
  State<PartnerToday> createState() => _PartnerTodayState();
}

class _PartnerTodayState extends State<PartnerToday> {
  LivePartners? _ps;
  bool _readOnce = false;
  bool _failed = false;
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ps != null) return;
    final live = LiveWorld.maybeOf(context)?.pro?.partners;
    if (live != null) {
      _ps = live;
    } else if (widget.empty) {
      _ps = LivePartners(MemoryPartnersService());
    } else if (widget.sampleKind case final k?) {
      final mem = MemoryPartnersService();
      final o = switch (k) {
        ProKind.imaging => mem.approve(k, 'Clearview Imaging', city: 'Ahmedabad', id: 'o-scan'),
        ProKind.homecare => mem.approve(k, 'CareNest Home Nursing', city: 'Ahmedabad', id: 'o-care'),
        ProKind.ambulance => mem.approve(k, MemoryAmbulanceService.service, city: 'Ahmedabad', id: 'o-amb'),
        ProKind.bloodbank => mem.approve(
          k,
          MemoryBloodBankService.name,
          city: 'Ahmedabad',
          id: MemoryBloodBankService.org,
        ),
        ProKind.equipment => mem.approve(
          k,
          MemoryEquipmentService.name,
          city: 'Ahmedabad',
          id: MemoryEquipmentService.org,
        ),
        _ => mem.approve(k, 'Clearview Opticals', city: 'Ahmedabad'),
      };
      _ps = LivePartners(
        mem,
        org: o.id,
        imaging: k == ProKind.imaging ? MemoryImagingService.sample() : null,
        homecare: k == ProKind.homecare ? MemoryHomeCareService.sample() : null,
        ambulance: k == ProKind.ambulance ? MemoryAmbulanceService.sample() : null,
        bloodbank: k == ProKind.bloodbank ? MemoryBloodBankService.sample() : null,
        equipment: k == ProKind.equipment ? MemoryEquipmentService.sample() : null,
      );
    } else {
      _ps = LivePartners.sample(org: widget.org);
    }
    _readOnce = _ps!.home != null;
    unawaited(_read());
  }

  Future<void> _read() async {
    final ps = _ps!;
    final all = await ps.service.orgs();
    if (!mounted) return;
    if (all.value case final list?) {
      ps.orgs = list;
      final mine = widget.home == null ? list : list.where((o) => o.kind == widget.home).toList();
      if (ps.org == null || !mine.any((o) => o.id == ps.org)) ps.org = (mine.isEmpty ? list : mine).firstOrNull?.id;
    }
    final org = ps.org;
    var failed = !all.ok;
    if (org != null) {
      final h = await ps.service.home(org);
      if (h.value case final home?) {
        ps.homes[org] = home;
      } else {
        failed = true;
      }
      if (h.value?.role == TeamRole.owner) {
        final t = await ps.service.team(org);
        if (t.value case final team?) ps.teams[org] = team;
      }
      // a lab's orders (L2) and its critical values open (L5): what waits for this person's part
      if (h.value?.org.kind == ProKind.lab) {
        final o = await ps.labs.orgOrders(org);
        if (o.value case final got?) {
          ps.labOrders[org] = got;
          if (got.role != TeamRole.collector) {
            final c = await ps.labs.criticals(org);
            if (c.value case final list?) ps.labCriticals[org] = list;
          }
        }
      }
      // a scan centre's day (I1): someone here, a scan to report, Form F to file
      if (h.value?.org.kind == ProKind.imaging) {
        final day = istDay(clock.now());
        final d = await ps.imaging.day(org, day);
        if (d.value case final got?) ps.scanDays['$org/${day.toIso8601String()}'] = got;
      }
      // a home care agency's day (HC1): visits to place, a note to write
      if (h.value?.org.kind == ProKind.homecare) {
        final day = istDay(clock.now());
        final d = await ps.homecare.day(org, day);
        if (d.value case final got?) ps.careDays['$org/${day.toIso8601String()}'] = got;
      }
      // an ambulance service's board (A1): requests near it, jobs on the way
      if (h.value?.org.kind == ProKind.ambulance) {
        final b = await ps.ambulance.board(org);
        if (b.value case final got?) ps.ambBoards[org] = got;
      }
      // a blood centre's requests and shelf (BB1)
      if (h.value?.org.kind == ProKind.bloodbank) {
        final b = await ps.bloodbank.board(org);
        if (b.value case final got?) ps.bbBoards[org] = got;
        final st = await ps.bloodbank.stock(org);
        if (st.value case final got?) ps.bbStocks[org] = got;
      }
      // a rental shop's board (E1): rentals asked, to hand over and out, items to clean
      if (h.value?.org.kind == ProKind.equipment) {
        final b = await ps.equipment.board(org);
        if (b.value case final got?) ps.eqBoards[org] = got;
      }
      // a pharmacy's orders (Q3): what waits for this person's part
      if (h.value?.org.kind == ProKind.pharmacy) {
        final o = await ps.orders.orgOrders(org);
        if (o.value case final got?) ps.orgOrders[org] = got;
        // its shelf (Q6), for everyone but a rider: what's running low
        if (h.value?.role != TeamRole.delivery) {
          final st = await ps.orders.orgStock(org);
          if (st.value case final got?) ps.stockViews[org] = got;
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _readOnce = true;
      _failed = failed;
    });
  }

  Widget _card(String pill, RolePalette pal, String title, String line, String go, VoidCallback onGo) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      KindPill(label: pill, palette: pal),
      const SizedBox(height: 8),
      Txt.title(title),
      Txt.sub(line, muted: true),
      const SizedBox(height: 16),
      CapsuleButton(label: go, expand: true, onPressed: onGo),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ps = _ps!;
    final home = ps.home;
    final orgs = ps.orgs ?? const <Org>[];
    final kind =
        home?.org.kind ?? orgs.where((o) => o.id == ps.org).firstOrNull?.kind ?? widget.sampleKind ?? ProKind.pharmacy;
    final now = partnerNow();
    final first = (home?.me ?? LiveWorld.maybeOf(context)?.me.name ?? '').trim().split(' ').first;
    final initials = (home?.me ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final team = ps.org == null ? null : ps.teams[ps.org];
    final licences = home?.licences ?? const <Licence>[];
    final lapsed = licences.where((l) => l.state == LicenceState.lapsed && l.required).toList();
    final soon = [...licences.where((l) => l.state != LicenceState.lapsed || !l.required)]
      ..sort((a, b) => (a.daysLeft ?? 9999).compareTo(b.daysLeft ?? 9999));
    final warn = RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warning);
    final sos = RolePalette(fill: c.sosSoft, deep: c.sos, print: c.sos);

    final List<Widget> cards = switch (true) {
      _ when !_readOnce => [const Skeleton(label: PartnerWords.reading, child: SkeletonBlock(height: 190))],
      _ when home == null && _failed => [
        _card(
          PartnerWords.teamPill,
          p.palette,
          PartnerWords.cantRead,
          PartnerWords.cantReadLine,
          PartnerWords.tryAgain,
          _read,
        ),
      ],
      _ when home == null => [
        _card(
          kind.label,
          p.palette,
          PartnerWords.noOrg,
          PartnerWords.noOrgLine,
          PartnerWords.whereItStands,
          () => to(context, 'P4'),
        ),
      ],
      _ => [
        for (final l in lapsed)
          _card(
            PartnerWords.licencePill,
            sos,
            PartnerWords.paused,
            PartnerWords.pausedLine(l),
            PartnerWords.seeLicences,
            () => to(context, 'Q2'),
          ),
        for (final l in soon.take(2))
          _card(
            PartnerWords.licencePill,
            warn,
            PartnerWords.dueTitle(l),
            PartnerWords.dueLine(l),
            PartnerWords.seeLicences,
            () => to(context, 'Q2'),
          ),
        for (final i in (team?.invites ?? const <TeamInvite>[]).take(2))
          _card(
            PartnerWords.teamPill,
            p.palette,
            PartnerWords.invitedTitle(i),
            PartnerWords.invitedLine(i),
            PartnerWords.seeTeam,
            () => to(context, 'PT3'),
          ),
      ],
    };
    final orders = ps.org == null ? null : ps.orgOrders[ps.org];
    final role = orders?.role ?? home?.role;
    final checks = role == TeamRole.owner || role == TeamRole.pharmacist;
    final waiting = [
      for (final o in orders?.orders ?? const <OrgOrderRow>[])
        if ((o.status == OrderStatus.sent && checks) ||
            (o.status == OrderStatus.ready && role != TeamRole.delivery) ||
            (o.status == OrderStatus.out && role == TeamRole.delivery))
          o,
    ];
    if (home != null && kind == ProKind.pharmacy) {
      cards.insertAll(0, [
        for (final o in waiting.take(2))
          _card(
            PharmacyWords.pill,
            p.palette,
            o.status == OrderStatus.sent ? PharmacyWords.newCard(o.forName) : PharmacyWords.readyCard(o.forName),
            o.status == OrderStatus.sent ? PharmacyWords.newLine(o.lines, o.sentAt) : PharmacyWords.readyLine,
            o.status == OrderStatus.sent ? PharmacyWords.check : PharmacyWords.handOver,
            () {
              ps.order = o.id;
              to(context, o.status == OrderStatus.sent ? 'Q4' : 'Q5');
            },
          ),
        if (ps.org == null ? null : ps.stockViews[ps.org] case final shelf?)
          for (final m in medicinesOf(shelf).where((m) => m.low).take(1))
            _card(
              StockWords.runningLow,
              RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep),
              m.name,
              StockWords.lowLine(m),
              role == TeamRole.owner ? StockWords.draftReorder : StockWords.openIt,
              () {
                ps.stockOpen = m.key;
                to(context, role == TeamRole.owner ? 'PAI4' : 'Q6-med');
              },
            ),
      ]);
    }
    final lab = ps.org == null ? null : ps.labOrders[ps.org];
    final labNow = clock.now();
    if (home != null && kind == ProKind.lab && lab != null) {
      final collector = lab.role == TeamRole.collector;
      final open = [...?ps.labCriticals[ps.org]?.where((x) => x.open)];
      final sos = RolePalette(fill: c.sosSoft, deep: c.sos, print: c.sos);
      void go(String id, String order) {
        ps.labOrder = order;
        to(context, id);
      }

      cards.insertAll(0, [
        if (!collector)
          for (final x in open.take(2))
            _card(LabSide.critical, sos, x.forName, LabSide.criticalLine(x), LabSide.openCritical, () {
              ps.labCritical = x.id;
              to(context, 'L5');
            }),
        if (!collector)
          for (final o in lab.toCheck.take(2))
            _card(
              LabSide.pill,
              p.palette,
              LabSide.newCard(o.forName),
              LabSide.newLine(o, labNow),
              LabSide.check,
              () => go('L1-order', o.id),
            ),
        for (final o
            in lab.homeToday.where((o) => o.late(labNow) || (collector && o.status != LabStatus.collected)).take(2))
          _card(
            o.late(labNow) ? LabSide.late : LabSide.pill,
            o.late(labNow) ? RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep) : p.palette,
            o.late(labNow) ? LabSide.lateCard(o.forName) : o.forName,
            o.late(labNow) ? LabSide.lateLine(o) : [slotLabel(o.slot), ?o.address].join(' · '),
            LabSide.openVisit,
            () => go('L2-visit', o.id),
          ),
        if (!collector && lab.atDesk.isNotEmpty)
          _card(
            LabSide.pill,
            p.palette,
            LabSide.deskCard(lab.atDesk.length),
            LabSide.deskLine,
            LabSide.receive,
            () => go('L3', lab.atDesk.first.id),
          ),
      ]);
    }
    final scanDay = ps.org == null ? null : ps.scanDays['${ps.org}/${istDay(clock.now()).toIso8601String()}'];
    if (home != null && kind == ProKind.imaging && scanDay != null) {
      final reads = scanDay.role == TeamRole.owner || scanDay.role == TeamRole.radiologist;
      void go(String id, String scan) {
        ps.scanOpen = scan;
        to(context, id);
      }

      cards.insertAll(0, [
        for (final b in scanDay.all.where((b) => b.status == ScanStatus.arrived).take(2))
          _card(ScanWords.pill, p.palette, ScanWords.hereCard(b.forName), ScanWords.hereLine(b), ScanWords.openIt, () {
            go('I-booking', b.id);
          }),
        if (reads)
          for (final b in scanDay.all.where((b) => b.status == ScanStatus.scanned).take(2))
            _card(
              ScanWords.reports,
              p.palette,
              ScanWords.reportCard(b.forName),
              ScanWords.reportLine(b),
              b.reported ? ScanWords.signIt : ScanWords.writeIt,
              () => go('I-booking', b.id),
            ),
        if (scanDay.formFToFile > 0 && scanDay.role != TeamRole.technician)
          _card(
            ScanWords.formFRow,
            warn,
            ScanWords.fileCard(scanDay.formFToFile),
            ScanWords.fileLine,
            ScanWords.seeReports,
            () => to(context, 'I3'),
          ),
      ]);
    }
    final careDay = ps.org == null ? null : ps.careDays['${ps.org}/${istDay(clock.now()).toIso8601String()}'];
    if (home != null && kind == ProKind.homecare && careDay != null) {
      void go(String id, String visit) {
        ps.careOpen = visit;
        to(context, id);
      }

      final coordinates = careDay.role == TeamRole.owner || careDay.role == TeamRole.counter;
      cards.insertAll(0, [
        if (coordinates)
          for (final v in careDay.toPlace.take(2))
            _card(
              CareWords.pill,
              p.palette,
              CareWords.placeCard(v.forName),
              '${v.name} · ${CareWords.proposalLine(v)}',
              CareWords.look,
              () => go('HC-visit', v.id),
            ),
        if (careDay.role == TeamRole.nurse)
          for (final v in careDay.visits.where((v) => v.status == CareStatus.arrived).take(2))
            _card(
              CareWords.notes,
              p.palette,
              CareWords.noteCard(v.forName),
              CareWords.noteLine,
              CareWords.writeNote,
              () => go('HC2-one', v.id),
            ),
      ]);
    }
    final amb = ps.org == null ? null : ps.ambBoards[ps.org];
    if (home != null && kind == ProKind.ambulance && amb != null) {
      cards.insertAll(0, [
        for (final j in amb.live.take(2))
          _card(AmbWords.state(j.status), p.palette, j.forName, AmbWords.times(j, clock.now()), AmbWords.jobs, () {
            ps.ambOpen = j.id;
            to(context, 'A2-one');
          }),
        if (amb.open.isNotEmpty)
          _card(
            AmbWords.pill,
            warn,
            AmbWords.openTitle(amb.open.first),
            AmbWords.openLine(amb.open.first, clock.now()),
            AmbWords.board,
            () => to(context, 'A1'),
          ),
      ]);
    }
    final blood = ps.org == null ? null : ps.bbBoards[ps.org];
    final shelf = ps.org == null ? null : ps.bbStocks[ps.org];
    if (home != null && kind == ProKind.bloodbank && blood != null) {
      cards.insertAll(0, [
        for (final q in blood.open.take(2))
          _card(
            q.urgent ? BloodWords.urgent : BloodWords.state(q.status),
            q.urgent ? warn : p.palette,
            BloodWords.title(q),
            BloodWords.line(q, clock.now()),
            BloodWords.pill,
            () {
              ps.bbOpen = q.id;
              to(context, 'BB1-one');
            },
          ),
        if (shelf != null && shelf.expired > 0)
          _card(
            BloodWords.stockPill,
            warn,
            BloodWords.expired(shelf.expired),
            BloodWords.shelf(shelf),
            BloodWords.stock,
            () => to(context, 'BB1'),
          ),
      ]);
    }
    final eq = ps.org == null ? null : ps.eqBoards[ps.org];
    if (home != null && kind == ProKind.equipment && eq != null) {
      cards.insertAll(0, [
        for (final r in eq.open.take(2))
          _card(EquipWords.state(r.status), p.palette, r.forName, EquipWords.line(r, clock.now()), EquipWords.open, () {
            ps.eqOpen = r.id;
            to(context, 'E1-one');
          }),
        if (eq.toClean.isNotEmpty)
          _card(
            EquipWords.itemsPill,
            warn,
            EquipWords.toClean,
            EquipWords.shelf(eq),
            EquipWords.items,
            () => to(context, 'E1'),
          ),
      ]);
    }
    final quiet = cards.isEmpty;
    final work = switch (kind) {
      ProKind.pharmacy => (PharmacyWords.orders, PharmacyWords.ordersLine(waiting.length), 'Q3'),
      ProKind.optician => (PartnerWords.ordersSoon, PartnerWords.ordersLine, partnerTabIds(kind)[1]),
      ProKind.equipment => (
        EquipWords.rentals,
        eq == null || EquipWords.counts(eq).isEmpty ? EquipWords.nothingLine : EquipWords.counts(eq),
        'E1-req',
      ),
      ProKind.lab when lab != null => (
        lab.role == TeamRole.collector ? LabSide.yourVisits : LabSide.samples,
        LabSide.counts(lab).isEmpty ? LabSide.nothingLine : LabSide.counts(lab),
        'L2',
      ),
      ProKind.lab => (PartnerWords.samplesSoon, PartnerWords.samplesLine, 'L2'),
      ProKind.imaging => (
        ScanWords.day,
        scanDay == null || ScanWords.counts(scanDay).isEmpty ? ScanWords.nothingLine : ScanWords.counts(scanDay),
        'I1',
      ),
      ProKind.homecare => (
        CareWords.day,
        careDay == null || CareWords.counts(careDay).isEmpty ? CareWords.emptyLine : CareWords.counts(careDay),
        'HC1',
      ),
      ProKind.ambulance => (AmbWords.board, amb == null ? AmbWords.nothingLine : AmbWords.counts(amb), 'A1'),
      ProKind.bloodbank => (
        BloodWords.requests,
        blood == null ? BloodWords.nothingLine : BloodWords.counts(blood),
        'BB1-req',
      ),
      ProKind.hospital => (PartnerWords.osOpen, PartnerWords.osLine, 'OS1'),
      _ => (PartnerWords.workSoon, PartnerWords.workLine, partnerTabIds(kind)[1]),
    };
    final needing = licences.length;
    return PorcelainHomeScaffold(
      // the business on the left, the person's initials at the right edge (board PartnerPharmacy)
      topLeft: SizedBox(
        width: double.infinity,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Pressable(
            onTap: orgs.length > 1 ? () => to(context, 'B1') : null,
            semanticLabel: orgs.length > 1 ? PartnerWords.switchBusiness : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (home != null && !home.paused)
                    const LiveDot()
                  else
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: c.dotIdle, shape: BoxShape.circle),
                    ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (home?.org.city case final city?)
                          Text(city, style: PorcelainText.caption.copyWith(color: c.muted, height: 1.15)),
                        Text(
                          home?.org.name ?? kind.label,
                          style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600, height: 1.15),
                        ),
                      ],
                    ),
                  ),
                  if (orgs.length > 1) ...[
                    const SizedBox(width: 6),
                    RisoIcon(RisoGlyph.down, size: 18, color: c.muted),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      topRight: initials.isEmpty
          ? const SizedBox.shrink()
          : ExcludeSemantics(
              child: Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: ShapeDecoration(shape: const CircleBorder(), color: c.card, shadows: p.shadows.floatChrome),
                child: SizedBox.square(
                  dimension: 44,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: p.palette.fill, shape: BoxShape.circle),
                    child: Center(
                      child: MediaQuery.withNoTextScaling(
                        child: Text(
                          initials,
                          style: PorcelainText.sub.copyWith(color: p.palette.deep, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
      // at large text the date goes under the kind instead of squeezing beside it
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: kind.label, palette: p.palette),
          Txt.label(dayLine(now), muted: true),
        ],
      ),
      greeting: PartnerWords.greeting(now.hour, first),
      rolling: home == null
          ? null
          : Semantics(
              liveRegion: true,
              child: Text(
                home.paused ? PartnerWords.paused : PartnerWords.teamCount(home.team),
                style: PorcelainText.body.copyWith(color: home.paused ? c.sos : c.muted),
              ),
            ),
      stack: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_failed && home != null) ...[
            Text(PartnerWords.offline, style: PorcelainText.body.copyWith(color: c.muted)),
            const SizedBox(height: 8),
          ],
          if (quiet)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KindPill(label: PartnerWords.teamPill, palette: PorcelainKind.report.palette(c)),
                const SizedBox(height: 8),
                const Txt.title(PartnerWords.nothing),
                const Txt.sub(PartnerWords.nothingLine, muted: true),
              ],
            )
          else
            FloatStack(page: _page, onPage: (i) => setState(() => _page = i), cards: cards),
        ],
      ),
      sections: [
        if (home != null)
          Section(
            PartnerWords.business,
            child: ListCard(
              children: [
                ListRow(
                  title: work.$1,
                  subtitle: work.$2,
                  leading: const PartnerCircle(RisoGlyph.ticket),
                  onTap: () => to(context, work.$3),
                ),
                if (home.role.seesLicences)
                  ListRow(
                    title: PartnerWords.licences,
                    subtitle: PartnerWords.licencesLine(needing),
                    leading: const PartnerCircle(RisoGlyph.idcard),
                    onTap: () => to(context, 'Q2'),
                  ),
                ListRow(
                  title: PartnerWords.team,
                  subtitle: PartnerWords.teamLine2(home.team),
                  leading: const PartnerCircle(RisoGlyph.patients),
                  onTap: () => to(context, 'PT3'),
                ),
                if (kind == ProKind.lab || kind == ProKind.imaging)
                  ListRow(
                    title: PartnerWords.machines,
                    subtitle: PartnerWords.machinesLine,
                    leading: const PartnerCircle(RisoGlyph.tube),
                    onTap: () => to(context, 'MC1'),
                  ),
                if (orgs.length > 1)
                  ListRow(
                    title: PartnerWords.switchBusiness,
                    subtitle: '${orgs.length}',
                    leading: const PartnerCircle(RisoGlyph.discover),
                    onTap: () => to(context, 'B1'),
                  ),
              ],
            ),
          ),
        if (home == null && _readOnce)
          Center(
            child: TextLink(label: PartnerWords.haveCode, onPressed: () => to(context, 'PT3-join')),
          ),
        Center(
          child: TextLink(label: PartnerWords.asPatient, onPressed: () => to(context, 'P1-back')),
        ),
      ],
      caughtUp: PartnerWords.caughtUp,
      bar: partnerBar(context, kind, 0),
    );
  }
}

// ----------------------------------------------------------------------------------------------------------------- Q2

/// Q2: each licence with its number and the date it runs out; 90, 30 and 7 days before turn it amber; a required one
/// that lapses pauses new orders (sos-soft banner) until the owner changes it here.
class PartnerLicences extends StatefulWidget {
  const PartnerLicences({super.key, this.org = 'o-shree', this.lapse = false});
  final String org;

  /// The atlas's lapsed licence.
  final bool lapse;

  @override
  State<PartnerLicences> createState() => _PartnerLicencesState();
}

class _PartnerLicencesState extends State<PartnerLicences> {
  LivePartners? _ps;
  bool _reading = false;
  bool _failed = false;
  String? _refused;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ps != null) return;
    _ps = _partners(context, org: widget.org);
    unawaited(_start());
  }

  Future<void> _start() async {
    final ps = _ps!;
    if (widget.lapse && LiveWorld.maybeOf(context)?.pro == null) {
      await ps.service.saveLicence(
        widget.org,
        'drug_licence_21',
        'GJ-AHD-21B-1182',
        DateTime.now().subtract(const Duration(days: 3)),
      );
    }
    await _read();
  }

  Future<void> _read() async {
    final ps = _ps!;
    if (ps.org == null) {
      final all = await ps.service.orgs();
      if (all.value case final list? when list.isNotEmpty) {
        ps
          ..orgs = list
          ..org = list.first.id;
      }
    }
    final org = ps.org;
    if (org == null || !mounted) return;
    setState(() => _reading = true);
    final r = await ps.service.licences(org);
    if (!mounted) return;
    setState(() {
      _reading = false;
      if (r.value case final l?) {
        ps.licences[org] = l;
        _failed = false;
        _refused = null;
      } else {
        _failed = true;
        _refused = r.word == 'failed' ? null : PartnerWords.refusal(r.word);
      }
    });
  }

  bool get _owner =>
      _ps?.home?.role == TeamRole.owner ||
      (_ps?.orgs?.where((o) => o.id == _ps?.org).firstOrNull?.role == TeamRole.owner);

  Future<void> _edit(Licence l) async {
    final saved = await showPorcelainSheet<({bool paused, List<Licence> licences})>(
      context,
      title: l.name,
      builder: (context) => _LicenceSheet(ps: _ps!, licence: l),
    );
    if (saved == null || !mounted) return;
    final org = _ps!.org;
    if (org == null) return;
    setState(() => _ps!.licences[org] = saved);
    _ps!.homes.remove(org);
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ps = _ps!;
    final read = ps.org == null ? null : ps.licences[ps.org];
    if (read == null) {
      return DetailScaffold(
        title: PartnerWords.licencesTitle,
        onBack: () => back(context),
        hero: _refused != null
            ? ProNote(title: PartnerWords.licencesTitle, body: _refused, glyph: RisoGlyph.lock)
            : _reading || !_failed
            ? const Skeleton(label: PartnerWords.reading, child: SkeletonBlock(height: 180))
            : ProNote(
                title: PartnerWords.cantRead,
                body: PartnerWords.cantReadLine,
                glyph: RisoGlyph.idcard,
                footer: CapsuleButton(label: PartnerWords.tryAgain, onPressed: _read),
              ),
        sections: const [],
      );
    }
    final owner = _owner;
    final lapsed = read.licences.where((l) => l.required && l.state == LicenceState.lapsed).firstOrNull;
    Widget rowOf(Licence l) => ListRow(
      title: l.name,
      subtitle: [if (l.number != null) l.number!, PartnerWords.validUntil(l)].join(' · '),
      leading: const PartnerCircle(RisoGlyph.idcard),
      below: Align(
        alignment: Alignment.centerLeft,
        child: KindPill(label: PartnerWords.statePill(l), palette: licencePalette(c, l.state)),
      ),
      chevron: owner,
      onTap: owner ? () => _edit(l) : null,
    );
    final needed = read.licences.where((l) => l.required).toList();
    final also = read.licences.where((l) => !l.required).toList();
    return DetailScaffold(
      title: PartnerWords.licencesTitle,
      onBack: () => back(context),
      band: read.paused && lapsed != null
          ? Container(
              width: double.infinity,
              // the band reaches the top edge; its words stay clear of the island, notch or camera
              padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 8, 20, 12),
              color: c.sosSoft,
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '${PartnerWords.paused}. ${PartnerWords.pausedLine(lapsed)}',
                  style: PorcelainText.body.copyWith(color: c.sos),
                ),
              ),
            )
          : null,
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(PartnerWords.licencesLede, style: PorcelainText.body.copyWith(color: c.muted)),
          if (!owner) ...[
            const SizedBox(height: 6),
            Text(PartnerWords.ownerChanges, style: PorcelainText.body.copyWith(color: c.muted)),
          ],
          if (_failed) ...[
            const SizedBox(height: 6),
            Text(PartnerWords.offline, style: PorcelainText.body.copyWith(color: c.muted)),
          ],
        ],
      ),
      sections: [
        if (needed.isNotEmpty)
          Section(PartnerWords.needed, child: ListCard(children: [for (final l in needed) rowOf(l)])),
        if (also.isNotEmpty)
          Section(PartnerWords.alsoKept, child: ListCard(children: [for (final l in also) rowOf(l)])),
      ],
    );
  }
}

/// Change a licence's number and the date it's valid until (the owner only; the server checks it too).
class _LicenceSheet extends StatefulWidget {
  const _LicenceSheet({required this.ps, required this.licence});
  final LivePartners ps;
  final Licence licence;

  @override
  State<_LicenceSheet> createState() => _LicenceSheetState();
}

class _LicenceSheetState extends State<_LicenceSheet> {
  late final _number = TextEditingController(text: widget.licence.number ?? '');
  late final _until = TextEditingController(
    text: widget.licence.validUntil == null
        ? ''
        : '${widget.licence.validUntil!.day.toString().padLeft(2, '0')} '
              '${widget.licence.validUntil!.month.toString().padLeft(2, '0')} ${widget.licence.validUntil!.year}',
  );
  String? _said;
  bool _busy = false;

  @override
  void dispose() {
    _number.dispose();
    _until.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final typed = _until.text.trim();
    final until = typed.isEmpty ? null : typedDate(typed);
    if (typed.isNotEmpty && until == null) {
      setState(() => _said = PartnerWords.dateWrong);
      return;
    }
    if (!RegExp(r'^[A-Za-z0-9/ .-]{3,40}$').hasMatch(_number.text.trim())) {
      setState(() => _said = PartnerWords.refusal('number_invalid'));
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final org = widget.ps.org;
    if (org == null) return;
    final r = await widget.ps.service.saveLicence(org, widget.licence.key, _number.text, until);
    if (!mounted) return;
    if (r.value case final saved?) {
      Navigator.of(context).pop(saved);
      return;
    }
    setState(() {
      _busy = false;
      _said = PartnerWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Txt.label(PartnerWords.number, muted: true),
        const SizedBox(height: 6),
        Semantics(
          label: PartnerWords.number,
          child: PzInput(controller: _number),
        ),
        const SizedBox(height: 14),
        const Txt.label(PartnerWords.until, muted: true),
        const SizedBox(height: 6),
        Semantics(
          label: PartnerWords.until,
          child: PzInput(
            hint: PartnerWords.untilHint,
            controller: _until,
            keyboardType: TextInputType.datetime,
            icon: RisoGlyph.calendar,
          ),
        ),
        if (_said case final s?) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(s, style: PorcelainText.body.copyWith(color: c.warningDeep)),
          ),
        ],
        const SizedBox(height: 18),
        CapsuleButton(label: PartnerWords.save, expand: true, busy: _busy, onPressed: _busy ? null : _save),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------------- B1

/// B1: every business this person is part of, each in its own pair with their role; one tap opens its Today.
class PartnerBusinesses extends StatefulWidget {
  const PartnerBusinesses({super.key});

  @override
  State<PartnerBusinesses> createState() => _PartnerBusinessesState();
}

class _PartnerBusinessesState extends State<PartnerBusinesses> {
  LivePartners? _ps;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ps != null) return;
    _ps = _partners(context);
    unawaited(_read());
  }

  Future<void> _read() async {
    final r = await _ps!.service.orgs();
    if (!mounted) return;
    setState(() {
      if (r.value case final list?) _ps!.orgs = list;
      _failed = !r.ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final orgs = _ps!.orgs;
    return DetailScaffold(
      title: PartnerWords.switchBusiness,
      onBack: () => back(context),
      hero: orgs == null
          ? (_failed
                ? ProNote(
                    title: PartnerWords.cantRead,
                    body: PartnerWords.cantReadLine,
                    footer: CapsuleButton(label: PartnerWords.tryAgain, onPressed: _read),
                  )
                : const Skeleton(label: PartnerWords.reading, child: SkeletonBlock(height: 140)))
          : orgs.isEmpty
          ? const ProNote(title: PartnerWords.noOrg, body: PartnerWords.noOrgLine)
          : null,
      sections: [
        if (orgs != null && orgs.isNotEmpty)
          ListCard(
            children: [
              for (final o in orgs)
                ListRow(
                  title: o.name,
                  subtitle: [?o.city, o.role.label].join(' · '),
                  leading: PartnerCircle(partnerGlyph(o.kind), kind: o.kind),
                  below: Align(
                    alignment: Alignment.centerLeft,
                    child: KindPill(label: o.kind.label, palette: partnerRole(o.kind).palette(c)),
                  ),
                  trailing: o.id == _ps!.org ? RisoIcon(RisoGlyph.check, size: 22, color: c.ink) : null,
                  onTap: () async {
                    _ps!.org = o.id;
                    final pro = LiveWorld.read(context)?.pro;
                    pro?.kind = o.kind;
                    await pro?.keepKind?.call(o.kind.server);
                    if (context.mounted) to(context, partnerHome(o.kind));
                  },
                ),
            ],
          ),
        Center(
          child: TextLink(label: PartnerWords.haveCode, onPressed: () => to(context, 'PT3-join')),
        ),
        Center(
          child: TextLink(label: PartnerWords.asPatient, onPressed: () => to(context, 'P1-back')),
        ),
      ],
    );
  }
}
