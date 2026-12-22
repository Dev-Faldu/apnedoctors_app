// Pro, getting in (plan/deep/11 P1–P4b, S1–S3; the look in Porcelain 6e), on the live desk. A clinician says what they
// practise, types their registration as printed, sends their certificate, degree and ID and a selfie, and a person checks
// it against the register (no public API until ApneDoctors is registered with ABDM: said so). The specialty is read from
// the degrees by a fixed table, never chosen; the selfie is deleted once a person decides (PRO-04). Then how they
// practise and their tools, and their Pro opens. Nothing here is faked: what waits for a provider says so.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/launch/launch_state.dart' show ProStatus;
import '../../features/pro/doctor.dart';
import '../../features/pro/pro.dart';
import '../../features/pro/pro_desk.dart' show ReviewTime;
import '../../features/pro/pro_words.dart';
import '../../shared/legal.dart';
import '../atlas.dart' show ScreenEntry;
import '../kit.dart';
import 'pro_kit.dart';
import 'pro_sample.dart';

const _part = ProWords.part;

final List<ScreenEntry> proInScreens = [
  proEntry('P1', 'The switch into Pro', (c) => const ProSwitch(), part: _part),
  proEntry('P0', 'Pro: where it stands', (c) => const ProDoor(), part: _part, stage: ProStage.fresh),
  proEntry('P2', 'Who are you?', (c) => const ProWho(), part: _part, stage: ProStage.fresh),
  proEntry('P3', 'Your registration', (c) => const ProRegistration(), part: _part, stage: ProStage.draft),
  proEntry('P3b', 'What a person will check', (c) => const ProCheckThis(), part: _part, stage: ProStage.review),
  proEntry('P3c', 'Your papers', (c) => const ProPapers(), part: _part, stage: ProStage.draft),
  proEntry('P3d', 'A quick selfie', (c) => const ProSelfie(), part: _part, stage: ProStage.draft),
  proEntry('P4', 'Under review', (c) => const ProUnderReview(), part: _part, stage: ProStage.review),
  proEntry('P4-no', 'Not approved', (c) => const ProUnderReview(), part: _part, stage: ProStage.no),
  proEntry('P4b', 'One thing to fix', (c) => const ProFix(), part: _part, stage: ProStage.fix),
  proEntry('S1', 'We read it from your registration', (c) => const ProReadIt(), part: _part, stage: ProStage.approved),
  proEntry('S2', 'How do you practise?', (c) => const ProPractise(), part: _part, stage: ProStage.approved),
  proEntry('S3', 'Your Pro, built for you', (c) => const ProTools(), part: _part, stage: ProStage.approved),
];

/// The Pro screens of the real app (the plan IDs a LiveWorld opens for real).
const liveProIn = {'P0', 'P1', 'P2', 'P3', 'P3b', 'P3c', 'P3d', 'P4', 'P4-no', 'P4b', 'S1', 'S2', 'S3'};

Profession _professionOf(LivePro p) =>
    Profession.from(p.app?.details['profession'] ?? p.doctor?.profession) ?? Profession.doctor;

/// Reads the application and the verified entry once (or again with [force]); false when neither could be read.
Future<bool> _readIn(LivePro p, {bool force = false}) async {
  if (p.read && !force) return true;
  try {
    final app = await p.desk.application();
    final me = await p.desk.me();
    p
      ..app = app
      ..doctor = me
      ..read = true;
    return true;
  } catch (_) {
    return false;
  }
}

/// Where a clinician stands, as a plan ID.
String proStageId(LivePro p) {
  final d = p.doctor;
  if (d != null) return d.setup == null ? 'S1' : 'P5';
  final app = p.app;
  if (app == null) return 'P2';
  return switch (app.status) {
    ProStatus.draft => (app.details['profession'] ?? '').isEmpty ? 'P2' : 'P3',
    ProStatus.submitted || ProStatus.checking => 'P4',
    ProStatus.needsChanges => 'P4b',
    ProStatus.rejected => 'P4-no',
    ProStatus.approved => 'S1',
  };
}

// ---------------------------------------------------------------------------------------------------------------- P0

/// Where a clinician stands, read from the desk: their application, or their Pro. A skeleton while it reads; can't
/// reach it: Try again, and the patient side is always one tap away.
class ProDoor extends StatefulWidget {
  const ProDoor({super.key});

  @override
  State<ProDoor> createState() => _ProDoorState();
}

class _ProDoorState extends State<ProDoor> {
  late final LivePro _p = proOf(context);
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    setState(() => _failed = false);
    final ok = await _readIn(_p, force: true);
    if (!mounted) return;
    if (!ok) {
      setState(() => _failed = true);
      return;
    }
    proGo(context, proStageId(_p));
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'ApneDoctors Pro',
    sections: [
      if (_failed) ProCantReach(onRetry: _read) else const ProSkeleton(label: 'Opening your Pro…'),
      TextLink(label: ProWords.asPatient, onPressed: () => proToPatient(context)),
    ],
  );
}

// ---------------------------------------------------------------------------------------------------------------- P1

/// P1: switching into Pro. The a in its white orb; a thin indigo ring draws once around it; then Pro opens. Patient and
/// Pro data never mix. With reduced motion, the ring is simply there.
class ProSwitch extends StatefulWidget {
  const ProSwitch({super.key});

  @override
  State<ProSwitch> createState() => _ProSwitchState();
}

class _ProSwitchState extends State<ProSwitch> with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  Timer? _on;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ring.isAnimating || _ring.value > 0) return;
    if (porcelainMotion(context)) {
      unawaited(_ring.forward());
    } else {
      _ring.value = 1;
    }
    _on ??= Timer(const Duration(milliseconds: 1500), () async {
      if (!mounted) return;
      final p = proOf(context);
      await _readIn(p);
      if (mounted) proGo(context, p.read ? proStageId(p) : 'P0');
    });
  }

  @override
  void dispose() {
    _on?.cancel();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: SizedBox(
        width: 168,
        height: 168,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const ACircle(size: 132),
            RepaintBoundary(
              child: CustomPaint(size: const Size(168, 168), painter: _RingDraw(_ring, c.proDeep)),
            ),
          ],
        ),
      ),
      title: 'Switching to Pro',
      line: 'Your own health stays on the patient side. Your patients stay here. The two never mix.',
      actions: [TextLink(label: ProWords.asPatient, onPressed: () => proToPatient(context))],
    );
  }
}

class _RingDraw extends CustomPainter {
  _RingDraw(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final v = Curves.easeOutCubic.transform(t.value.clamp(0, 1));
    if (v == 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 3),
      -math.pi / 2,
      2 * math.pi * v,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingDraw old) => old.color != color;
}

// ---------------------------------------------------------------------------------------------------------------- P2

/// P2: what they practise. Clinicians are Pro (each with their council and their own tools); a pharmacy, a lab or a
/// hospital's staff join as partners instead.
class ProWho extends StatefulWidget {
  const ProWho({super.key});

  @override
  State<ProWho> createState() => _ProWhoState();
}

class _ProWhoState extends State<ProWho> {
  late final LivePro _p = proOf(context);
  Profession? _chosen;
  var _ayush = false;
  var _busy = false;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    _chosen = Profession.from(_p.app?.details['profession']);
    _ayush = _chosen?.ayush ?? false;
    if (!_p.read) {
      unawaited(
        _readIn(_p).then((_) {
          if (!mounted || _chosen != null) return;
          setState(() {
            _chosen = Profession.from(_p.app?.details['profession']);
            _ayush = _chosen?.ayush ?? false;
          });
        }),
      );
    }
  }

  Future<void> _next() async {
    final p = _chosen;
    if (_busy) return;
    if (p == null) {
      HapticFeedback.lightImpact();
      setState(() => _wrong = 'Choose what you practise.');
      return;
    }
    if (_p.app != null && !_p.app!.open) {
      unawaited(proOpen(context, proStageId(_p)));
      return;
    }
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final r = await _p.desk.saveApplication({'profession': p.server});
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case ProSaved():
        await _readIn(_p, force: true);
        if (mounted) unawaited(proOpen(context, 'P3'));
      case ProSaveRefused(:final word):
        setState(() => _wrong = ProWords.refused(word == 'failed' ? null : word));
    }
  }

  Widget _choice(Profession p, {String? label}) {
    final c = Porcelain.of(context).colors;
    final on = _chosen == p;
    return Semantics(
      button: true,
      selected: on,
      child: PorcelainCard(
        color: on ? c.pro : null,
        onTap: () => setState(() {
          _chosen = p;
          _wrong = null;
        }),
        child: Row(
          children: [
            Expanded(
              child: Stacked([
                Txt.row(label ?? p.label, color: on ? c.proInk : null),
                Txt.label(p.degrees, color: on ? c.proDeep : null, muted: !on),
              ], gap: 2),
            ),
            const SizedBox(width: 10),
            AnimatedOpacity(
              opacity: on ? 1 : 0,
              duration: PorcelainTimes.quick,
              child: RisoIcon(RisoGlyph.check, size: 22, color: c.proInk),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    const ayushAll = [Profession.ayurveda, Profession.homoeopathy, Profession.unani, Profession.siddha];
    return FlowStepScaffold(
      question: 'What do you practise?',
      line: 'A person checks your registration before any patient can find you.',
      step: 1,
      total: 4,
      onBack: () => back(context),
      body: Stacked([
        _choice(Profession.doctor),
        _choice(Profession.dentist),
        Semantics(
          button: true,
          selected: _ayush,
          child: PorcelainCard(
            color: _ayush ? c.pro : null,
            onTap: () => setState(() {
              _ayush = !_ayush;
              if (!_ayush && (_chosen?.ayush ?? false)) _chosen = null;
            }),
            child: Stacked([
              Txt.row('AYUSH doctor', color: _ayush ? c.proInk : null),
              Txt.label('Ayurveda, Homoeopathy, Unani or Siddha', color: _ayush ? c.proDeep : null, muted: !_ayush),
              if (_ayush)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in ayushAll)
                      PzChip(
                        p.label,
                        key: ValueKey((p, _chosen == p)),
                        on: _chosen == p,
                        palette: RolePalette(fill: c.card, deep: c.proDeep, print: c.proDeep),
                        onTap: () => setState(() {
                          _chosen = p;
                          _wrong = null;
                        }),
                      ),
                  ],
                ),
            ], gap: 8),
          ),
        ),
        _choice(Profession.physiotherapist),
        _choice(Profession.psychologist),
        _choice(Profession.optometrist),
        if (_wrong case final w?) proWrong(context, w),
        Center(
          child: TextLink(
            label: ProWords.partners,
            onPressed: () {
              final go = LiveWorld.read(context)?.go;
              if (go == null || !go(context, 'PARTNERS')) to(context, 'PARTNERS');
            },
          ),
        ),
      ], gap: 12),
      action: dock('Continue', _busy ? null : _next, busy: _busy),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- P3

/// P3: their registration, exactly as printed. The council by profession (a state's own when chosen), the number, the
/// year, the name as registered, the degrees; the specialty read from the degrees as they type (S1's table) and kept as
/// the speciality a person checks. Fixing: only what was named opens.
class ProRegistration extends StatefulWidget {
  const ProRegistration({super.key});

  @override
  State<ProRegistration> createState() => _ProRegistrationState();
}

class _ProRegistrationState extends State<ProRegistration> {
  late final LivePro _p = proOf(context);
  late final Profession _prof = _professionOf(_p);
  final _ctrl = {
    for (final k in const ['registration_number', 'registration_year', 'full_name', 'qualifications', 'hpr_id'])
      k: TextEditingController(),
  };
  String? _council;
  String? _state;
  final _wrong = <String, String>{};
  String? _line;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    final d = _p.app?.details ?? const {};
    for (final e in _ctrl.entries) {
      e.value.text = d[e.key] ?? '';
    }
    final council = d['council'] ?? '';
    if (council.isNotEmpty) {
      if (_prof.councils.contains(council)) {
        _council = council;
      } else {
        _council = _prof.councils.length > 1 ? _prof.councils[1] : _prof.councils.first;
        _state = indianStates.where((s) => council.startsWith(s)).firstOrNull;
      }
    } else if (_prof.councils.length == 1) {
      _council = _prof.councils.first;
    }
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool _can(String key) => _p.app?.canEdit(key) ?? true;

  String get _councilText => _council == null ? '' : councilName(_prof, _council!, state: _state);

  List<Specialty> get _found => specialtiesFrom(_ctrl['qualifications']!.text, _prof);

  Future<void> _pickState() async {
    final s = await showPorcelainSheet<String>(
      context,
      title: 'Which state’s council?',
      builder: (context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final st in indianStates) PzChip(st, on: st == _state, onTap: () => Navigator.of(context).pop(st)),
        ],
      ),
    );
    if (s != null && mounted) {
      setState(() {
        _state = s;
        _wrong.remove('council');
      });
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final fields = {for (final f in proFields[ProKind.doctor]!) f.key: f};
    final values = <String, String?>{
      'council': _councilText,
      for (final e in _ctrl.entries) e.key: e.value.text.trim(),
      'speciality': specialityField(_found),
    };
    final wrong = <String, String>{};
    for (final e in values.entries) {
      if (!_can(e.key)) continue;
      final f = fields[e.key];
      if (f == null) continue;
      final need = e.key == 'qualifications'
          ? ((e.value ?? '').isEmpty ? 'Needed.' : f.check(e.value))
          : f.check(e.value);
      if (need != null) {
        wrong[e.key] = e.key == 'council' && _council != null && _councilText.isEmpty ? 'Choose the state.' : need;
      }
    }
    if (wrong.isNotEmpty) {
      HapticFeedback.lightImpact();
      setState(() {
        _wrong
          ..clear()
          ..addAll(wrong);
        _line = 'Check what’s marked below.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _wrong.clear();
      _line = null;
    });
    final r = await _p.desk.saveApplication({
      for (final e in values.entries)
        if (_can(e.key)) e.key: e.value,
    });
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case ProSaved():
        final fixing = _p.app?.status == ProStatus.needsChanges;
        await _readIn(_p, force: true);
        if (!mounted) return;
        // fixing what a person named: back to the list of fixes; else on to what a person will check
        fixing ? proDone(context) : unawaited(proOpen(context, 'P3b'));
      case ProSaveRefused(:final word, :final field):
        setState(() {
          if (field != null) _wrong[field] = fields[field]?.rule ?? ProWords.refused(word);
          _line = ProWords.refused(word == 'failed' ? null : word);
        });
    }
  }

  Widget _field(String key, String label, {String? hint, bool digits = false}) {
    if (!_can(key)) return ReadField(label, _ctrl[key]!.text.isEmpty ? '—' : _ctrl[key]!.text);
    return Stacked([
      Txt.label(label, muted: true),
      PzInput(
        hint: hint,
        controller: _ctrl[key],
        keyboardType: digits ? TextInputType.number : TextInputType.text,
        onChanged: (_) => setState(() => _wrong.remove(key)),
      ),
      if (_wrong[key] case final w?) proWrong(context, w),
    ], gap: 6);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final found = _found;
    final degrees = _ctrl['qualifications']!.text.trim();
    return FlowStepScaffold(
      question: 'Your registration',
      line:
          'Exactly as it’s printed. ${_prof.label}s register with ${_prof.councils.first}${_prof.councils.length > 1 ? ' or a state council' : ''}.',
      step: 2,
      total: 4,
      onBack: () => back(context),
      body: Stacked([
        if (_line case final l?) proWrong(context, l),
        const Txt.label('Your council', muted: true),
        if (!_can('council'))
          ReadField('Council', _councilText)
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in _prof.councils)
                PzChip(
                  k,
                  key: ValueKey((k, _council == k)),
                  on: _council == k,
                  palette: RolePalette(fill: c.pro, deep: c.proDeep, print: c.proDeep),
                  onTap: () {
                    setState(() {
                      _council = k;
                      _wrong.remove('council');
                    });
                    if (k.startsWith('A state')) unawaited(_pickState());
                  },
                ),
            ],
          ),
          if (_council?.startsWith('A state') ?? false)
            ListRow(
              title: _state ?? 'Choose the state',
              subtitle: _state == null ? null : _councilText,
              onTap: _pickState,
            ),
          if (_wrong['council'] case final w?) proWrong(context, w),
        ],
        _field('registration_number', 'Registration number', hint: 'G-12345'),
        _field('registration_year', 'Year of registration', hint: '2014', digits: true),
        _field('full_name', 'Your name, as registered', hint: 'Dr is added for you'),
        _field('qualifications', 'Your degrees, as registered', hint: _prof.degrees),
        if (degrees.isNotEmpty)
          PorcelainCard(
            color: c.pro,
            child: Row(
              children: [
                const ProIcon(RisoGlyph.records, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Stacked([
                    Txt.label('From your degrees', color: c.proDeep),
                    Txt.row(found.map((s) => s.label).join(', '), color: c.proInk),
                    Txt.caption('A person checks this against the register.', color: c.proDeep),
                  ], gap: 2),
                ),
              ],
            ),
          ),
        _field('hpr_id', 'HPR ID (optional)', hint: '14 digits', digits: true),
        const Txt.caption(ProWords.hprSoon),
      ], gap: 14),
      action: dock('Continue', _busy ? null : _save, busy: _busy),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P3b

/// P3b: what a person will check, as they typed it. Until the register can be read (HPR through ABDM), a person checks it
/// by hand; this says so rather than pretending it was found.
class ProCheckThis extends StatefulWidget {
  const ProCheckThis({super.key});

  @override
  State<ProCheckThis> createState() => _ProCheckThisState();
}

class _ProCheckThisState extends State<ProCheckThis> {
  @override
  void initState() {
    super.initState();
    // opened on its own (coming back to it, or the atlas): what was saved, read first
    final p = proOf(context);
    if (!p.read) unawaited(_readIn(p).then((_) => mounted ? setState(() {}) : null));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final p = proOf(context);
    final d = p.app?.details ?? const {};
    final prof = _professionOf(p);
    final found = specialtiesFrom(d['qualifications'], prof);
    String v(String k) => (d[k] ?? '').isEmpty ? '—' : d[k]!;
    return DetailScaffold(
      title: 'Is this you?',
      onBack: () => back(context),
      hero: Stacked([
        Row(
          children: [
            Initial(d['full_name'] ?? 'Dr', size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Stacked([Txt.title('Dr ${v('full_name')}'), Txt.label(prof.label, color: c.proDeep)], gap: 2),
            ),
          ],
        ),
        ReadField('Council', v('council')),
        ReadField('Registration', '${v('registration_number')} · ${v('registration_year')}'),
        ReadField('Degrees', v('qualifications')),
        ReadField('Set up as', found.map((s) => s.label).join(', ')),
      ], gap: 12),
      sections: [
        InfoCard(
          leading: const ProIcon(RisoGlyph.search),
          title: 'A person checks the register',
          lines: const [ProWords.personChecks, ProWords.hprSoon],
        ),
        const Txt.caption('A different name in the register is fine: a person matches it with your papers.'),
      ],
      action: dock2('This is right', () => proOpen(context, 'P3c'), 'Change something', () => back(context)),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P3c

enum _Load { idle, sending, attached }

/// P3c: their certificate, their degree and an ID; each a photo or a file (PDF, JPG or PNG, 10 MB). Attached, a mint
/// check; a person reads them (reading them on the phone waits for a provider). Aadhaar: a masked one only.
class ProPapers extends StatefulWidget {
  const ProPapers({super.key});

  @override
  State<ProPapers> createState() => _ProPapersState();
}

class _ProPapersState extends State<ProPapers> {
  late final LivePro _p = proOf(context);
  final _load = <ProDoc, _Load>{};
  final _wrong = <ProDoc, String>{};
  String? _line;

  static const _docs = [ProDoc.certificate, ProDoc.degree, ProDoc.governmentId];

  @override
  void initState() {
    super.initState();
    for (final d in _docs) {
      _load[d] = _attached(d) ? _Load.attached : _Load.idle;
    }
  }

  bool _attached(ProDoc d) {
    final app = _p.app;
    if (app == null || !app.documents.contains(d)) return false;
    return app.status != ProStatus.needsChanges || !app.fixFields.contains(d.server) || app.fresh.contains(d);
  }

  bool _open(ProDoc d) {
    final app = _p.app;
    return app == null ||
        app.status == ProStatus.draft ||
        (app.status == ProStatus.needsChanges && app.fixFields.contains(d.server));
  }

  Future<void> _take(ProDoc d, {required bool camera}) async {
    if (_load[d] == _Load.sending) return;
    final app = _p.app;
    if (app == null) {
      setState(() => _line = ProWords.refused(null));
      return;
    }
    final f = camera ? await _p.picker.takePhoto() : await _p.picker.chooseFile();
    if (f == null || !mounted) return;
    if (f.problem case final problem?) {
      setState(() => _wrong[d] = problem);
      return;
    }
    setState(() {
      _load[d] = _Load.sending;
      _wrong.remove(d);
      _line = null;
    });
    final wrong = await _p.desk.upload(app.id, d, f);
    if (!mounted) return;
    if (wrong != null) {
      setState(() {
        _load[d] = _attached(d) ? _Load.attached : _Load.idle;
        _wrong[d] = wrong;
      });
      return;
    }
    HapticFeedback.lightImpact();
    await _readIn(_p, force: true);
    if (mounted) setState(() => _load[d] = _Load.attached);
  }

  void _next() {
    final missing = _docs.where((d) => _load[d] != _Load.attached).firstOrNull;
    if (missing != null) {
      HapticFeedback.lightImpact();
      setState(() => _line = 'Still needed: ${missing.label.toLowerCase()}.');
      return;
    }
    // fixing what a person named: back to the list of fixes
    if (_p.app?.status == ProStatus.needsChanges) {
      proDone(context);
      return;
    }
    unawaited(proOpen(context, 'P3d'));
  }

  Widget _card(ProDoc d) {
    final c = Porcelain.of(context).colors;
    final load = _load[d]!;
    final open = _open(d);
    return PorcelainCard(
      child: Stacked([
        Row(
          children: [
            ProIcon(d == ProDoc.governmentId ? RisoGlyph.lock : RisoGlyph.records, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Stacked([
                Txt.row(d.label),
                // a clinician's certificate is the council's (the shared line also names a pharmacy's licence)
                Txt.label(
                  d == ProDoc.certificate ? 'From your council, with your registration number.' : d.why,
                  muted: true,
                ),
              ], gap: 2),
            ),
            if (load == _Load.attached)
              Semantics(
                label: 'Attached',
                child: RisoIcon(RisoGlyph.check, size: 24, color: c.mintDeep),
              ),
          ],
        ),
        if (d == ProDoc.governmentId) const Txt.caption(ProWords.maskedAadhaar),
        if (load == _Load.attached) Txt.label('Attached. A person reads it.', color: c.mintDeep),
        if (_wrong[d] case final w?) proWrong(context, w),
        if (open)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CapsuleButton(
                label: load == _Load.attached ? 'Take it again' : 'Take a photo',
                icon: RisoGlyph.mobile,
                busy: load == _Load.sending,
                onPressed: load == _Load.sending ? null : () => _take(d, camera: true),
              ),
              CapsuleButton(
                label: 'Choose a file',
                tone: CapsuleTone.white,
                onPressed: load == _Load.sending ? null : () => _take(d, camera: false),
              ),
            ],
          )
        else
          const Txt.caption('Kept as you sent it.'),
      ], gap: 10),
    );
  }

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    question: 'Your papers',
    line: 'PDF, JPG or PNG, up to 10 MB each. Only the people who check clinicians see them.',
    step: 3,
    total: 4,
    onBack: () => back(context),
    body: Stacked([if (_line case final l?) proWrong(context, l), for (final d in _docs) _card(d)], gap: 12),
    action: dock('Continue', _next),
  );
}

// --------------------------------------------------------------------------------------------------------------- P3d

/// P3d: a selfie with the front camera, inside an oval guide; deleted once a person decides (only the result is kept).
/// Liveness and a face match wait for a provider (said so); refusing a face check offers a person on video (soon).
class ProSelfie extends StatefulWidget {
  const ProSelfie({super.key});

  @override
  State<ProSelfie> createState() => _ProSelfieState();
}

class _ProSelfieState extends State<ProSelfie> {
  late final LivePro _p = proOf(context);
  var _busy = false;
  var _sending = false;
  String? _wrong;

  bool get _has {
    final app = _p.app;
    if (app == null || !app.documents.contains(ProDoc.selfie)) return false;
    return app.status != ProStatus.needsChanges ||
        !app.fixFields.contains('selfie') ||
        app.fresh.contains(ProDoc.selfie);
  }

  Future<void> _take() async {
    final app = _p.app;
    if (_busy || app == null) return;
    final f = await _p.picker.takePhoto(front: true);
    if (f == null || !mounted) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final wrong = await _p.desk.upload(app.id, ProDoc.selfie, f);
    if (wrong == null) await _readIn(_p, force: true);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _wrong = wrong;
    });
    if (wrong == null) HapticFeedback.lightImpact();
  }

  Future<void> _send() async {
    final app = _p.app;
    if (_sending || app == null) return;
    setState(() {
      _sending = true;
      _wrong = null;
    });
    final r = await _p.desk.submit(app.id);
    if (!mounted) return;
    switch (r) {
      case ProSubmitted():
        HapticFeedback.mediumImpact();
        await _readIn(_p, force: true);
        if (mounted) proGo(context, 'P4');
      case ProSubmitRefused(:final word, :final what):
        final label =
            proFields[ProKind.doctor]!.where((f) => f.key == what).firstOrNull?.label ?? ProDoc.from(what)?.label;
        setState(() {
          _sending = false;
          _wrong = label != null
              ? 'Still needed: ${label.toLowerCase()}.'
              : ProWords.refused(word == 'failed' ? null : word);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final has = _has;
    return FlowStepScaffold(
      question: 'A quick selfie',
      line: 'So a person can match you to your ID. Good light, nothing covering your face.',
      step: 4,
      total: 4,
      onBack: () => back(context),
      body: Stacked([
        Center(
          child: Container(
            width: 220,
            height: 260,
            decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(PorcelainRadius.hero)),
            child: CustomPaint(
              painter: _Oval(has ? c.mint : c.surface.withValues(alpha: .85)),
              child: Center(
                child: has
                    ? Semantics(
                        label: 'Selfie attached',
                        child: RisoIcon(RisoGlyph.check, size: 40, color: c.mint),
                      )
                    : Txt.label('Your face here', color: c.surface),
              ),
            ),
          ),
        ),
        PorcelainCard(
          child: Row(
            children: [
              const ProIcon(RisoGlyph.lock, size: 40),
              const SizedBox(width: 12),
              const Expanded(child: Txt.sub(ProWords.selfieGone)),
            ],
          ),
        ),
        if (_wrong case final w?) proWrong(context, w),
        Center(
          child: TextLink(
            label: 'I’d rather do a video check with a person',
            onPressed: () => showPorcelainSheet<void>(
              context,
              title: 'A video check with a person',
              builder: (context) => const SoonCard(
                title: 'Switches on soon',
                line:
                    'A person at ApneDoctors will see you on a short video call instead of a selfie. Until then, '
                    'the selfie is the only way.',
              ),
            ),
          ),
        ),
      ], gap: 14),
      action: has
          ? dock('Send for checking', _sending ? null : _send, busy: _sending)
          : dock('Take the selfie', _busy ? null : _take, icon: RisoGlyph.mobile, busy: _busy),
    );
  }
}

class _Oval extends CustomPainter {
  const _Oval(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCenter(center: size.center(Offset.zero), width: size.width * .62, height: size.height * .7);
    canvas.drawOval(
      r,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_Oval old) => old.color != color;
}

// ---------------------------------------------------------------------------------------------------------------- P4

/// P4: with a person. Beads fill as it moves (sent, checking, decided) with a live dot on "A person decides next"; the
/// expected time only from real decisions (PRO-05). Checks again when the app comes back. Approved: on to S1. Not
/// approved: the reason, the grievance officer, and the patient side.
class ProUnderReview extends StatefulWidget {
  const ProUnderReview({super.key});

  @override
  State<ProUnderReview> createState() => _ProUnderReviewState();
}

class _ProUnderReviewState extends State<ProUnderReview> with WidgetsBindingObserver {
  late final LivePro _p = proOf(context);
  var _busy = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check(quiet: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check(quiet: true));
  }

  Future<void> _check({bool quiet = false}) async {
    if (_busy) return;
    setState(() {
      _busy = !quiet;
      _failed = false;
    });
    final ok = await _readIn(_p, force: true);
    if (!mounted) return;
    ReviewTime? t;
    try {
      t = await _p.desk.reviewTime();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !ok;
      _p.reviewTime = t ?? _p.reviewTime;
    });
    if (ok && (_p.doctor != null || _p.app?.status == ProStatus.approved)) proGo(context, 'S1');
    if (ok && _p.app?.status == ProStatus.needsChanges) proGo(context, 'P4b');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final app = _p.app;
    if (app?.status == ProStatus.rejected) {
      return DetailScaffold(
        title: ProWords.notApproved,
        onBack: () => proToPatient(context),
        hero: Stacked([
          Txt.label('From the person who checked it', muted: true),
          Txt.sub(app?.reason ?? 'They didn’t write a reason.'),
        ], gap: 8),
        sections: [
          Txt.sub(
            'To ask about it, write to our grievance officer, ${Legal.grievanceOfficer}, at ${Legal.grievanceEmail}. '
            'Your papers and selfie are deleted.',
          ),
        ],
        action: dock(ProWords.asPatient, () => proToPatient(context)),
      );
    }
    final step = switch (app?.status) {
      ProStatus.checking => 1,
      ProStatus.approved => 3,
      _ => 0,
    };
    return FullMoment(
      hero: ACircle(size: 132, ring: c.pro),
      title: 'With a person now',
      line: 'They check your registration against the register, your papers and your selfie. A person always decides.',
      actions: [
        PorcelainCard(
          child: Stacked([
            Steps(const ['Sent', 'Being checked', 'Decided'], current: step == 3 ? 2 : step),
            Row(
              children: [
                const LiveDot(),
                const SizedBox(width: 8),
                const Expanded(child: Txt.label('A person decides next', bold: true)),
              ],
            ),
            if (_p.reviewTime?.line case final l?) Txt.caption(l),
            if (_failed) const OfflinePill(label: ProWords.cantReach),
          ], gap: 12),
        ),
        CapsuleButton(label: 'Check again', onPressed: _busy ? null : _check, busy: _busy, expand: true),
        TextLink(label: ProWords.asPatient, onPressed: () => proToPatient(context)),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- P4b

/// P4b: exactly what the person asked for, in their words, and only those things open. Then send again.
class ProFix extends StatefulWidget {
  const ProFix({super.key});

  @override
  State<ProFix> createState() => _ProFixState();
}

class _ProFixState extends State<ProFix> {
  late final LivePro _p = proOf(context);
  var _sending = false;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    if (!_p.read) unawaited(_readIn(_p).then((_) => mounted ? setState(() {}) : null));
  }

  bool _done(String key) {
    final app = _p.app!;
    final doc = ProDoc.from(key);
    if (doc != null) return app.fresh.contains(doc);
    return false;
  }

  Future<void> _send() async {
    final app = _p.app;
    if (_sending || app == null) return;
    final open = app.fixFields.where((k) => ProDoc.from(k) != null && !_done(k)).firstOrNull;
    if (open != null) {
      setState(
        () => _wrong = 'Still needed: a new ${ProDoc.from(open)!.label.toLowerCase().replaceFirst('your ', '')}.',
      );
      return;
    }
    setState(() {
      _sending = true;
      _wrong = null;
    });
    final r = await _p.desk.submit(app.id);
    if (!mounted) return;
    switch (r) {
      case ProSubmitted():
        await _readIn(_p, force: true);
        if (mounted) proGo(context, 'P4');
      case ProSubmitRefused(:final word):
        setState(() {
          _sending = false;
          _wrong = ProWords.refused(word == 'failed' ? null : word);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final app = _p.app;
    if (app == null) {
      return DetailScaffold(title: 'One thing to fix', onBack: () => back(context), sections: const [ProSkeleton()]);
    }
    final labels = {for (final f in proFields[ProKind.doctor]!) f.key: f.label.replaceAll(' (optional)', '')};
    final n = app.fixFields.length;
    return DetailScaffold(
      title: n == 1 ? 'One thing to fix' : '$n things to fix',
      onBack: () => proToPatient(context),
      sections: [
        PorcelainCard(
          color: c.warning,
          child: Stacked([
            Txt.label('From the person checking it', color: c.warningDeep),
            Txt.sub(app.reason ?? 'They named what to change below.', color: c.warningDeep),
          ], gap: 8),
        ),
        Section(
          'What to change',
          child: Stacked([
            for (final k in app.fixFields)
              ListRow(
                title: ProDoc.from(k)?.label ?? labels[k] ?? k,
                subtitle: _done(k) ? 'New one sent' : (ProDoc.from(k) != null ? 'Send a new one' : 'Change it'),
                trailing: _done(k) ? RisoIcon(RisoGlyph.check, size: 22, color: c.mintDeep) : null,
                onTap: () async {
                  await proOpen(context, k == 'selfie' ? 'P3d' : (ProDoc.from(k) != null ? 'P3c' : 'P3'));
                  await _readIn(_p, force: true);
                  if (mounted) setState(() {});
                },
              ),
          ], gap: 8),
        ),
        const Txt.caption('Everything else stays as you sent it.'),
        if (_wrong case final w?) proWrong(context, w),
      ],
      action: dock('Send it again', _sending ? null : _send, busy: _sending),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S1

/// S1: verified. Their degrees, year and council as approved, and the specialty read from the degrees ("We've set you
/// up as a physician"). It comes from the register; a person corrects it.
class ProReadIt extends StatefulWidget {
  const ProReadIt({super.key});

  @override
  State<ProReadIt> createState() => _ProReadItState();
}

class _ProReadItState extends State<ProReadIt> {
  late final LivePro _p = proOf(context);

  @override
  void initState() {
    super.initState();
    if (_p.doctor == null) unawaited(_readIn(_p, force: true).then((_) => mounted ? setState(() {}) : null));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final d = _p.doctor;
    if (d == null) {
      return DetailScaffold(
        title: 'You’re verified',
        onBack: () => back(context),
        sections: const [ProSkeleton(label: 'Reading your registration…')],
      );
    }
    final prof = Profession.from(d.profession) ?? Profession.doctor;
    final found = specialtiesFrom(d.qualifications, prof);
    final head = [d.qualifications, d.registrationYear, d.council].whereType<String>().join(', ');
    final who = found.length == 1 ? found.first.person : found.map((s) => s.label.toLowerCase()).join(' and ');
    return DetailScaffold(
      title: 'You’re verified',
      onBack: () => back(context),
      hero: Stacked([
        Row(
          children: [
            RisoIcon(RisoGlyph.check, size: 28, color: c.mintDeep),
            const SizedBox(width: 10),
            Expanded(
              child: Txt.label('Dr ${d.fullName} · ${d.registrationNumber ?? ''}', color: c.mintDeep, bold: true),
            ),
          ],
        ),
        Txt.title(head.isEmpty ? prof.label : head),
        Txt.sub(found.length == 1 ? 'We’ve set you up as $who.' : 'We’ve set you up for $who.'),
      ], gap: 10),
      sections: [
        Center(
          child: TextLink(
            label: 'That’s not right',
            onPressed: () => showPorcelainSheet<void>(
              context,
              title: 'Your specialty',
              builder: (context) => Stacked([
                Txt.sub(
                  'It comes from the degrees on your registration (${d.qualifications ?? 'as you typed them'}). '
                  'If a degree is missing, a person adds it once they’ve checked it in the register.',
                ),
                SoonCard(title: 'Ask a person', line: 'Writing to the person who checked you switches on soon.'),
              ], gap: 12),
            ),
          ),
        ),
      ],
      action: dock('Continue', () => proOpen(context, 'S2')),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- S2

/// S2: how they practise. Six switches; at least one.
class ProPractise extends StatefulWidget {
  const ProPractise({super.key});

  @override
  State<ProPractise> createState() => _ProPractiseState();
}

class _ProPractiseState extends State<ProPractise> {
  late final LivePro _p = proOf(context);
  late final Set<Practise> _on = {
    for (final s in _p.doctor?.setup?.practises ?? const ['opd']) ?Practise.from(s),
  };
  String? _wrong;

  void _next() {
    if (_on.isEmpty) {
      HapticFeedback.lightImpact();
      setState(() => _wrong = ProWords.refused('practise_needed'));
      return;
    }
    _practised = [
      for (final p in Practise.values)
        if (_on.contains(p)) p.server,
    ];
    unawaited(proOpen(context, 'S3'));
  }

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    question: 'How do you practise?',
    line: 'Your Pro shows the tools for the way you work. Change it any time.',
    onBack: () => back(context),
    body: Stacked([
      for (final p in Practise.values)
        ToggleRow(
          p.label,
          key: ValueKey((p, _on.contains(p))),
          subtitle: p.line,
          on: _on.contains(p),
          onChanged: (v) => setState(() {
            v ? _on.add(p) : _on.remove(p);
            _wrong = null;
          }),
        ),
      if (_wrong case final w?) proWrong(context, w),
    ], gap: 10),
    action: dock('Continue', _next),
  );
}

/// What S2 chose, carried to S3 (where it's saved with the tools).
List<String>? _practised;

// ---------------------------------------------------------------------------------------------------------------- S3

/// S3: their Pro, built for them. Everyone's tools, then their specialty's set; each built one can be turned off, each
/// one still waiting says what for. The morning brief's time. Open my Pro saves it all.
class ProTools extends StatefulWidget {
  const ProTools({super.key});

  @override
  State<ProTools> createState() => _ProToolsState();
}

class _ProToolsState extends State<ProTools> {
  late final LivePro _p = proOf(context);
  late final Set<String> _off = {...?_p.doctor?.setup?.toolsOff};
  late String _brief = _p.doctor?.setup?.briefAt ?? '08:30';
  var _busy = false;
  String? _wrong;

  static const _times = ['07:00', '07:30', '08:00', '08:30', '09:00', '09:30', '10:00'];

  String _time12(String t) {
    final h = int.parse(t.substring(0, 2)), m = t.substring(3);
    return '${h > 12 ? h - 12 : h}:$m ${h < 12 ? 'am' : 'pm'}';
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final practises = _practised ?? _p.doctor?.setup?.practises ?? const ['opd'];
    final wrong = await _p.desk.saveSetup(practises: practises, toolsOff: _off, briefAt: _brief);
    if (!mounted) return;
    if (wrong != null) {
      setState(() {
        _busy = false;
        _wrong = ProWords.refused(wrong == 'failed' ? null : wrong);
      });
      return;
    }
    HapticFeedback.mediumImpact();
    await _readIn(_p, force: true);
    if (mounted) proGo(context, 'P5');
  }

  Widget _tool(ProTool t) {
    final c = Porcelain.of(context).colors;
    if (!t.built) {
      return ListRow(
        title: t.name,
        subtitle: '${t.line} Switches on soon: needs ${t.needs ?? 'a partner'}.',
        chevron: false,
        trailing: Txt.label('Soon', color: c.lilacDeep, bold: true),
      );
    }
    return ToggleRow(
      t.name,
      key: ValueKey((t.key, _off.contains(t.key))),
      subtitle: t.line,
      on: !_off.contains(t.key),
      onChanged: (v) => setState(() => v ? _off.remove(t.key) : _off.add(t.key)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final d = _p.doctor;
    final prof = Profession.from(d?.profession) ?? Profession.doctor;
    final found = specialtiesFrom(d?.qualifications, prof);
    return DetailScaffold(
      title: 'Your Pro, built for you',
      onBack: () => back(context),
      sections: [
        Section('For everyone', child: Stacked([for (final t in coreTools(prof)) _tool(t)], gap: 8)),
        for (final s in found) Section(s.label, child: Stacked([for (final t in specialtyTools(s)) _tool(t)], gap: 8)),
        Section(
          'Your morning brief',
          child: Stacked([
            const Txt.sub(
              'Today’s patients and what changed since you last saw them, at the top of Today from this time.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _times)
                  PzChip(
                    _time12(t),
                    key: ValueKey((t, _brief == t)),
                    on: _brief == t,
                    palette: RolePalette(fill: c.pro, deep: c.proDeep, print: c.proDeep),
                    onTap: () => setState(() => _brief = t),
                  ),
              ],
            ),
          ], gap: 10),
        ),
        if (_wrong case final w?) proWrong(context, w),
      ],
      action: dock('Open my Pro', _busy ? null : _save, busy: _busy),
    );
  }
}

/// For the doctor's own record of who they are, in words (S1 and the profile).
String proWho(MyDoctor d) {
  final prof = Profession.from(d.profession) ?? Profession.doctor;
  return specialtiesFrom(d.qualifications, prof).map((s) => s.label).join(', ');
}
