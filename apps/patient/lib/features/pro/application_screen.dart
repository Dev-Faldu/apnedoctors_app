import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration;

import '../../core/theme/tokens.dart';
import '../../shared/widgets/hold_scroll.dart';
import '../../shared/widgets/living_a.dart';
import '../../shared/widgets/primary_button.dart';
import '../book/day_screen.dart' show TodaysPatientsTile;
import '../pad/pad_home.dart' show PadTile;
import '../launch/launch_state.dart' show ProStatus;
import 'doctor.dart';
import 'practice_screen.dart' show YourPracticeTile;
import 'pro.dart';
import 'pro_art.dart';
import 'pro_kit.dart';

/// Where the application is on this screen.
enum AppStep { loading, failed, details, documents, status }

/// A document's state on PR4.
enum DocLoad { idle, sending, failed, attached }

/// PR3 your details, PR4 documents and PR5 where it stands: one screen around the practice card, which stays at the
/// top (shrinking as the page scrolls) and fills as you go. Everything comes from the server and goes back to it:
/// nothing about the application is kept on the phone except which kind was chosen.
class ApplicationScreen extends ConsumerStatefulWidget {
  const ApplicationScreen({
    super.key,
    required this.kind,
    required this.onChangeKind,
    required this.onPatient,
    this.onPractice,
    this.onToday,
    this.onPad,
  });
  final ProKind kind;

  /// A verified doctor's day (PR10); returns when that page closes.
  final Future<void> Function()? onToday;

  /// P12: the pad.
  final VoidCallback? onPad;

  /// A verified doctor's practice and hours (PR9); returns when that page closes.
  final Future<void> Function()? onPractice;

  /// Back from a fresh application's details: choose another kind (the draft stays on the server).
  final VoidCallback onChangeKind;

  /// Use ApneDoctors as a patient (PR-17).
  final VoidCallback onPatient;

  @override
  ConsumerState<ApplicationScreen> createState() => _ApplicationScreenState();
}

class _ApplicationScreenState extends ConsumerState<ApplicationScreen> with WidgetsBindingObserver {
  AppStep _step = AppStep.loading;
  ProApplication? _app;

  late final List<ProField> _fields = proFields[widget.kind]!;
  late final Map<String, TextEditingController> _ctrl = {
    for (final f in _fields) f.key: TextEditingController()..addListener(_typed),
  };
  late final Map<String, FocusNode> _focus = {
    for (final f in _fields) f.key: FocusNode()..addListener(() => _blurred(f.key)),
  };
  final Map<String, GlobalKey> _fieldKeys = {};
  final Map<String, String?> _errors = {};
  final Set<String> _touched = {};
  bool _checked = false;
  bool _saving = false;
  bool _sending = false;
  String? _note;

  final Map<ProDoc, DocLoad> _docs = {};
  final Map<ProDoc, String?> _docErrors = {};
  final Map<ProDoc, PickedDoc> _picked = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Timer(Duration.zero, _load);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final c in _ctrl.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// Back in the app while it's being checked: ask again (no push yet, so this is how news arrives).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _step == AppStep.status) _load(quiet: true);
  }

  void _typed() {
    if (mounted) setState(() {});
  }

  void _blurred(String key) {
    if (_focus[key]!.hasFocus || !mounted) return;
    if (_ctrl[key]!.text.trim().isNotEmpty) setState(() => _touched.add(key));
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _step = AppStep.loading);
    ProApplication? app;
    try {
      app = await ref.read(proServiceProvider).mine(widget.kind);
    } catch (_) {
      if (mounted && !quiet) setState(() => _step = AppStep.failed);
      return;
    }
    if (!mounted) return;
    setState(() {
      _app = app;
      _note = null;
      for (final f in _fields) {
        final v = app?.details[f.key] ?? '';
        if (_ctrl[f.key]!.text != v) _ctrl[f.key]!.text = v;
      }
      for (final d in ProDoc.forKind(widget.kind)) {
        _docs[d] = (app?.documents.contains(d) ?? false) ? DocLoad.attached : DocLoad.idle;
        _docErrors[d] = null;
      }
      _step = switch (app?.status) {
        null || ProStatus.draft => app != null && app.detailsDone ? AppStep.documents : AppStep.details,
        _ => AppStep.status,
      };
    });
  }

  // ---- details -------------------------------------------------------------------------------------------------

  bool _editable(String key) => _app == null || _app!.canEdit(key);

  Map<String, String> get _typedDetails => {
    for (final f in _fields)
      if (_ctrl[f.key]!.text.trim().isNotEmpty) f.key: _ctrl[f.key]!.text.trim(),
  };

  String? _check(ProField f) {
    final r = f.check(_ctrl[f.key]!.text);
    if (r != null) return r;
    if (f.key == 'registration_year') {
      final y = int.tryParse(_ctrl[f.key]!.text.trim());
      if (y != null && y > DateTime.now().year) return 'That year hasn’t come yet.';
    }
    return null;
  }

  String? _shownError(ProField f) {
    final server = _errors[f.key];
    if (server != null) return server;
    if (!_checked && !_touched.contains(f.key)) return null;
    if (!_editable(f.key)) return null;
    return _check(f);
  }

  Future<void> _continue() async {
    if (_saving) return;
    final first = _fields.where((f) => _editable(f.key) && _check(f) != null).firstOrNull;
    setState(() {
      _checked = true;
      _errors.clear();
      _note = null;
    });
    if (first != null) {
      HapticFeedback.lightImpact();
      _focus[first.key]!.requestFocus();
      return;
    }
    setState(() => _saving = true);
    final payload = <String, String?>{
      for (final f in _fields)
        if (_editable(f.key)) f.key: _ctrl[f.key]!.text.trim().isEmpty ? null : _ctrl[f.key]!.text.trim(),
    };
    final r = await ref.read(proServiceProvider).save(widget.kind, payload);
    if (!mounted) return;
    setState(() => _saving = false);
    switch (r) {
      case ProSaved(:final id):
        HapticFeedback.selectionClick();
        FocusScope.of(context).unfocus();
        setState(() {
          final app = _app;
          _app = app == null
              ? ProApplication(id: id, kind: widget.kind, details: _typedDetails)
              : app.copyWith(details: _typedDetails);
          _step = AppStep.documents;
        });
      case ProSaveRefused(:final word, :final field):
        final f = _fields.where((x) => x.key == field).firstOrNull;
        if (word == 'application_locked') {
          await _load();
          return;
        }
        setState(() {
          if (f != null && (word == 'field_invalid' || word == 'field_locked')) {
            _errors[f.key] = word == 'field_locked' ? ProCopy.locked : f.rule;
          } else {
            _note = ProCopy.failed;
          }
        });
        if (f != null) _focus[f.key]!.requestFocus();
    }
  }

  // ---- documents -------------------------------------------------------------------------------------------------

  bool _docEditable(ProDoc d) => _app == null || _app!.status == ProStatus.draft || _app!.fixFields.contains(d.server);

  /// Needs changes asked for a new one, and none has come since.
  bool _docAskedAgain(ProDoc d) =>
      _app?.status == ProStatus.needsChanges && _app!.fixFields.contains(d.server) && !_app!.fresh.contains(d);

  Future<void> _pick(ProDoc d, {required bool camera}) async {
    if (_docs[d] == DocLoad.sending) return;
    final picker = ref.read(docPickerProvider);
    final f = camera ? await picker.takePhoto(front: d == ProDoc.selfie) : await picker.chooseFile();
    if (f == null || !mounted) return; // they changed their mind
    final problem = f.problem;
    if (problem != null) {
      HapticFeedback.lightImpact();
      setState(() {
        _picked.remove(d);
        _docErrors[d] = problem; // PR-08: refused here, nothing sent
        if (_docs[d] != DocLoad.attached) _docs[d] = DocLoad.idle;
      });
      return;
    }
    await _send(d, f);
  }

  Future<void> _send(ProDoc d, PickedDoc f) async {
    final app = _app;
    if (app == null) return;
    setState(() {
      _picked[d] = f;
      _docs[d] = DocLoad.sending;
      _docErrors[d] = null;
      _note = null;
    });
    final err = await ref.read(proServiceProvider).upload(app.id, d, f);
    if (!mounted) return;
    setState(() {
      if (err == null) {
        HapticFeedback.mediumImpact();
        _docs[d] = DocLoad.attached;
        _picked.remove(d);
        _app = _app!.copyWith(documents: {..._app!.documents, d}, fresh: {..._app!.fresh, d});
      } else {
        HapticFeedback.lightImpact();
        _docs[d] = DocLoad.failed;
        _docErrors[d] = err;
      }
    });
  }

  Future<void> _submit() async {
    final app = _app;
    if (_sending || app == null) return; // PR-12: one at a time
    final missingField = _fields.where((f) => f.required && (app.details[f.key] ?? '').trim().isEmpty).firstOrNull;
    final missingDoc = ProDoc.forKind(app.kind)
        .where((d) => !app.documents.contains(d) || _docAskedAgain(d))
        .firstOrNull;
    if (missingField != null || missingDoc != null) {
      HapticFeedback.lightImpact();
      setState(() {
        _note = missingField != null ? ProCopy.missingField(missingField.label) : ProCopy.missingDoc(missingDoc!.label);
        if (missingField != null) {
          _step = AppStep.details;
          _checked = true;
        }
      });
      return;
    }
    setState(() {
      _sending = true;
      _note = null;
    });
    final r = await ref.read(proServiceProvider).submit(app.id);
    if (!mounted) return;
    setState(() => _sending = false);
    switch (r) {
      case ProSubmitted():
        HapticFeedback.heavyImpact();
        setState(() {
          _app = app.copyWith(status: ProStatus.submitted);
          _step = AppStep.status;
        });
      case ProSubmitRefused(:final word, :final what):
        if (word == 'application_locked') {
          await _load();
          return;
        }
        final f = _fields.where((x) => x.key == what).firstOrNull;
        final d = ProDoc.from(what);
        setState(() {
          if (word == 'field_missing' && f != null) {
            _note = ProCopy.missingField(f.label);
            _step = AppStep.details;
            _checked = true;
          } else if (word == 'document_missing' && d != null) {
            _note = ProCopy.missingDoc(d.label);
            _docs[d] = DocLoad.idle;
          } else {
            _note = ProCopy.failed;
          }
        });
    }
  }

  void _fix() {
    final app = _app;
    if (app == null) return;
    final detailFix = app.fixFields.any((k) => _fields.any((f) => f.key == k));
    setState(() {
      _checked = false;
      _errors.clear();
      _step = detailFix ? AppStep.details : AppStep.documents;
    });
  }

  // ---- the page ----------------------------------------------------------------------------------------------------

  VoidCallback? get _back => switch (_step) {
    AppStep.details when _app?.status == ProStatus.needsChanges => () => setState(() => _step = AppStep.status),
    AppStep.details => widget.onChangeKind,
    AppStep.documents => () => setState(() => _step = AppStep.details),
    AppStep.failed || AppStep.loading => widget.onChangeKind,
    AppStep.status => null,
  };

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ProPage(
      onBack: _back,
      body: (context, time) => AnimatedSwitcher(
        // a fade through: the old step leaves in the first half, the new one arrives in the second, never on top
        duration: Duration(milliseconds: reduced ? 0 : 440),
        switchInCurve: const Interval(.5, 1, curve: Curves.easeOutCubic),
        switchOutCurve: const Interval(.5, 1, curve: Curves.easeInCubic),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(.06, 0), end: Offset.zero).animate(a),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(_step), child: _body(context, time)),
      ),
      dock: _dock(),
    );
  }

  Widget _body(BuildContext context, ValueListenable<double> time) => switch (_step) {
    AppStep.loading => _Waiting(kind: widget.kind),
    AppStep.failed => ProScroll(
      top: [
        const SizedBox(height: 8),
        const Center(child: StethoscopeA(size: 96, mood: AMood.worried)),
        const SizedBox(height: 18),
        const ProHeadline('couldn’t open\nit just now.'),
        const SizedBox(height: 12),
        Text(ProCopy.couldNotLoad, style: ProType.lede),
      ],
    ),
    AppStep.details => _withCard(time, _detailsBody()),
    AppStep.documents => _withCard(time, _documentsBody()),
    AppStep.status => _statusBody(time),
  };

  Widget? _dock() {
    final note = _note;
    Widget withNote(Widget child) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              liveRegion: true,
              child: Text(note, style: ProType.bad, textAlign: TextAlign.center),
            ),
          ),
        child,
      ],
    );
    return switch (_step) {
      AppStep.loading => null,
      AppStep.failed => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(label: ProCopy.tryAgain, tone: ButtonTone.pro, onPressed: _load),
          ProQuiet(label: ProCopy.asPatient, onTap: widget.onPatient),
        ],
      ),
      AppStep.details => withNote(
        PrimaryButton(
          label: ProCopy.next,
          tone: ButtonTone.pro,
          busyLabel: ProCopy.saving,
          loading: _saving,
          onPressed: _continue,
        ),
      ),
      AppStep.documents => withNote(
        PrimaryButton(
          label: ProCopy.send,
          tone: ButtonTone.pro,
          busyLabel: ProCopy.sending,
          loading: _sending,
          onPressed: _docs.values.contains(DocLoad.sending) ? null : _submit,
        ),
      ),
      AppStep.status => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_app?.status == ProStatus.needsChanges)
            PrimaryButton(label: ProCopy.fix, tone: ButtonTone.pro, onPressed: _fix),
          ProQuiet(label: ProCopy.asPatient, onTap: widget.onPatient),
        ],
      ),
    };
  }

  /// The practice card pinned at the top (it shrinks as the page scrolls), the step under it.
  Widget _withCard(ValueListenable<double> time, List<Widget> children) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final w = math.min(MediaQuery.sizeOf(context).width - 2 * AdSpace.side, PracticeCard.design.width);
    final card = PracticeCard(
      kind: widget.kind,
      details: _typedDetails,
      documents: _app?.documents ?? const {},
      time: time,
      width: w,
      reduced: reduced,
    );
    return CustomScrollView(
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _CardHeader(card: card, height: PracticeCard.heightFor(w)),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(AdSpace.side, 12, AdSpace.side, 24),
          sliver: SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ],
    );
  }

  List<Widget> _detailsBody() {
    final fixing = _app?.status == ProStatus.needsChanges;
    return [
      Text(fixing ? 'FIXING · YOUR DETAILS' : 'STEP 1 OF 2 · YOUR DETAILS', style: ProType.step),
      const SizedBox(height: 10),
      ProHeadline(ProCopy.details(widget.kind)),
      const SizedBox(height: 12),
      Text(fixing ? _fixLine() : ProCopy.detailsLede, style: ProType.lede),
      const SizedBox(height: 20),
      for (final (i, f) in _fields.indexed) ...[
        ProFieldBox(
          key: _fieldKeys.putIfAbsent(f.key, GlobalKey.new),
          field: f,
          controller: _ctrl[f.key]!,
          focusNode: _focus[f.key]!,
          error: _shownError(f),
          locked: !_editable(f.key),
          last: i == _fields.length - 1,
          onSubmitted: () {
            final next = _fields.skip(i + 1).where((x) => _editable(x.key)).firstOrNull;
            next == null ? _continue() : _focus[next.key]!.requestFocus();
          },
        ),
        const SizedBox(height: 14),
      ],
    ];
  }

  String _fixLine() {
    final r = _app?.reason?.trim();
    return r == null || r.isEmpty ? 'Only what was asked about can change.' : 'What to fix: $r';
  }

  List<Widget> _documentsBody() {
    final fixing = _app?.status == ProStatus.needsChanges;
    return [
      Text(fixing ? 'FIXING · DOCUMENTS' : 'STEP 2 OF 2 · DOCUMENTS', style: ProType.step),
      const SizedBox(height: 10),
      const ProHeadline(ProCopy.documents),
      const SizedBox(height: 12),
      Text(fixing ? _fixLine() : ProCopy.documentsLede, style: ProType.lede),
      const SizedBox(height: 20),
      for (final d in ProDoc.forKind(widget.kind)) ...[
        DocRow(
          doc: d,
          accent: AdColors.proIndigo,
          load: _docAskedAgain(d) ? DocLoad.idle : (_docs[d] ?? DocLoad.idle),
          error: _docErrors[d],
          askedAgain: _docAskedAgain(d),
          canChange: _docEditable(d),
          canRetry: _picked.containsKey(d),
          onFile: () => _pick(d, camera: false),
          onCamera: () => _pick(d, camera: true),
          onRetry: () {
            final f = _picked[d];
            if (f != null) _send(d, f);
          },
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  Widget _statusBody(ValueListenable<double> time) {
    final app = _app!;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final w = math.min(MediaQuery.sizeOf(context).width - 2 * AdSpace.side, PracticeCard.design.width);
    final reason = app.reason?.trim();
    final headline = switch (app.status) {
      ProStatus.approved => 'you’re\nverified.',
      ProStatus.needsChanges => 'a few things\nto fix.',
      ProStatus.rejected => 'not\napproved.',
      _ => ProCopy.status,
    };
    return ProScroll(
      top: [
        Center(
          child: PracticeCard(
            kind: widget.kind,
            details: app.details,
            documents: app.documents,
            status: app.status,
            time: time,
            width: w,
            reduced: reduced,
          ),
        ),
        const SizedBox(height: 26),
        ProHeadline(headline),
        const SizedBox(height: 18),
        if (app.status != ProStatus.rejected && app.status != ProStatus.needsChanges) ...[
          StatusLine(status: app.status, accent: AdColors.proIndigo, time: time),
          const SizedBox(height: 18),
        ],
        Semantics(
          liveRegion: true,
          child: Text(
            switch (app.status) {
              ProStatus.approved => widget.kind == ProKind.doctor ? DoctorCopy.next : ProCopy.verifiedNext,
              ProStatus.needsChanges => reason == null || reason.isEmpty ? 'A person asked for a few changes.' : reason,
              ProStatus.rejected =>
                reason == null || reason.isEmpty ? 'A person looked at it and couldn’t approve it.' : reason,
              _ => ProCopy.statusLede,
            },
            style: app.status == ProStatus.needsChanges || app.status == ProStatus.rejected
                ? ProType.lede.copyWith(color: AdColors.ink, fontWeight: FontWeight.w600)
                : ProType.lede,
          ),
        ),
        if (app.status == ProStatus.needsChanges) ...[
          const SizedBox(height: 14),
          for (final k in app.fixFields) _FixItem(label: _labelFor(k), accent: AdColors.proIndigo),
        ],
        if (app.status == ProStatus.rejected) ...[
          const SizedBox(height: 14),
          Text(ProCopy.rejectedAsk, style: ProType.body),
        ],
        // PR8: a verified doctor's home goes on from here: the switch that puts them online
        if (app.status == ProStatus.approved && widget.kind == ProKind.doctor) ...[
          const SizedBox(height: 18),
          const HereForPatients(),
          if (widget.onToday != null) ...[const SizedBox(height: 12), TodaysPatientsTile(onOpen: widget.onToday!)],
          if (widget.onPractice != null) ...[const SizedBox(height: 12), YourPracticeTile(onOpen: widget.onPractice!)],
          if (widget.onPad != null) ...[const SizedBox(height: 12), PadTile(onOpen: widget.onPad!)],
        ],
        if (app.status == ProStatus.submitted || app.status == ProStatus.checking) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: ProQuiet(label: 'Check again', onTap: () => _load(quiet: true)),
          ),
        ],
      ],
    );
  }

  String _labelFor(String key) =>
      _fields.where((f) => f.key == key).firstOrNull?.label ?? ProDoc.from(key)?.label ?? key;
}

/// The card pinned at the top: full size, shrinking to about half as the page scrolls under it.
class _CardHeader extends SliverPersistentHeaderDelegate {
  _CardHeader({required this.card, required this.height});
  final Widget card;
  final double height;

  @override
  double get maxExtent => height + 20;

  @override
  double get minExtent => height * .62 + 14;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final k = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final glass = (k * 3).clamp(0.0, 1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        // what scrolls under the card goes behind frosted ink glass
        if (glass > 0)
          ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18 * glass, sigmaY: 18 * glass),
              child: ColoredBox(color: AdColors.paper.withValues(alpha: .72 * glass)),
            ),
          ),
        // the card keeps its full size and is scaled as a whole, never squeezed by the header
        OverflowBox(
          alignment: Alignment.topCenter,
          maxHeight: double.infinity,
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Transform.scale(scale: 1 - .38 * k, alignment: Alignment.topCenter, child: card),
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(_CardHeader old) => true;
}

/// Opening the application: the a, waiting calmly.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.kind});
  final ProKind kind;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'Opening your application',
    child: const Center(child: StethoscopeA(size: 96)),
  );
}

/// A thing a person asked to be fixed.
class _FixItem extends StatelessWidget {
  const _FixItem({required this.label, required this.accent});
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(label, style: ProType.body.copyWith(color: AdColors.ink)),
        ),
      ],
    ),
  );
}

/// One field on PR3: a white box with its label, the words as typed, and under it what to fix (before saving, by the
/// server's own rule) or a hint. Locked when a person is checking it, or while fixing other things.
class ProFieldBox extends StatelessWidget {
  const ProFieldBox({
    super.key,
    required this.field,
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
    this.error,
    this.locked = false,
    this.last = false,
  });
  final ProField field;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmitted;
  final String? error;
  final bool locked;
  final bool last;

  int get _max => field.max ?? _fromPattern;

  int get _fromPattern => switch (field.key) {
    'registration_year' => 4,
    'hpr_id' => 14,
    'gstin' => 15,
    'hfr_id' => 20,
    'registration_number' when field.pattern.contains('24') => 24,
    _ when field.pattern.contains('120') => 120,
    _ when field.pattern.contains('80') => 80,
    _ => 40,
  };

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final bad = error != null;
    final focus = focusNode.hasFocus;
    final under = bad
        ? Text(error!, style: ProType.bad)
        : locked
        ? Text('This can’t change now.', style: ProType.help)
        : field.hint != null
        ? Text(field.hint!, style: ProType.help)
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedContainer(
          duration: Duration(milliseconds: reduced ? 0 : 160),
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.fromLTRB(18, 9, 16, 8),
          decoration: BoxDecoration(
            color: locked ? AdColors.lockedFill : AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(18)),
            border: Border.all(
              color: bad
                  ? AdColors.errorText
                  : locked
                  ? AdColors.lockedBorder
                  : focus
                  ? AdColors.proIndigo
                  : AdColors.fieldBorder,
              width: bad || focus ? 2.5 : 1,
            ),
            boxShadow: locked ? null : AdShadow.card,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(child: Text(field.label, style: locked ? ProType.label : KpType.label)),
              const SizedBox(height: 2),
              HoldScroll(
                hold: true,
                child: Semantics(
                  label: field.label,
                  hint: bad ? error : field.hint,
                  child: Material(
                    type: MaterialType.transparency,
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      readOnly: locked,
                      keyboardType: field.digits
                          ? TextInputType.number
                          : field.lines > 1
                          ? TextInputType.multiline
                          : TextInputType.text,
                      textCapitalization: field.key == 'gstin'
                          ? TextCapitalization.characters
                          : field.key.contains('name') ||
                                field.key == 'speciality' ||
                                field.key == 'contact_person' ||
                                field.key == 'city'
                          ? TextCapitalization.words
                          : field.lines > 1
                          ? TextCapitalization.sentences
                          : TextCapitalization.none,
                      textInputAction: field.lines > 1
                          ? TextInputAction.newline
                          : last
                          ? TextInputAction.done
                          : TextInputAction.next,
                      minLines: 1,
                      maxLines: field.lines,
                      autocorrect: false,
                      enableSuggestions: false,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(_max),
                        if (field.digits) FilteringTextInputFormatter.digitsOnly,
                        if (field.key == 'gstin') const _Upper(),
                      ],
                      style: KpType.nameInput.copyWith(color: locked ? AdColors.muted : AdColors.ink),
                      cursorColor: AdColors.vermilion,
                      cursorWidth: 2,
                      decoration: const InputDecoration.collapsed(hintText: ''),
                      onSubmitted: (_) => onSubmitted(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (under != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: bad ? Semantics(liveRegion: true, child: under) : ExcludeSemantics(child: under),
          ),
      ],
    );
  }
}

class _Upper extends TextInputFormatter {
  const _Upper();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}

/// One document on PR4: its mark, what it is, and how to add it; sending, it says so; attached, a tick; failed, why
/// and Try again. The others are untouched (PR-09).
class DocRow extends StatelessWidget {
  const DocRow({
    super.key,
    required this.doc,
    required this.accent,
    required this.load,
    required this.onFile,
    required this.onCamera,
    required this.onRetry,
    this.error,
    this.askedAgain = false,
    this.canChange = true,
    this.canRetry = false,
  });
  final ProDoc doc;
  final Color accent;
  final DocLoad load;
  final String? error;
  final bool askedAgain;
  final bool canChange;
  final bool canRetry;
  final VoidCallback onFile;
  final VoidCallback onCamera;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final attached = load == DocLoad.attached;
    final err = error;
    final state = switch (load) {
      DocLoad.attached => ProCopy.attached,
      DocLoad.sending => ProCopy.uploading,
      DocLoad.failed => err ?? ProCopy.uploadFailed,
      DocLoad.idle => askedAgain ? 'A new one was asked for.' : (err ?? doc.why),
    };
    return Semantics(
      container: true,
      label: '${doc.label}. $state',
      child: AnimatedContainer(
        duration: Duration(milliseconds: reduced ? 0 : 240),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        decoration: BoxDecoration(
          color: attached ? AdColors.proWash : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          border: Border.all(
            color: err != null
                ? AdColors.errorText
                : attached
                ? AdColors.proIndigo
                : AdColors.white,
            width: attached || err != null ? 1.8 : 1.2,
          ),
          boxShadow: AdShadow.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: attached ? AdColors.proIndigo : AdColors.proWash,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: DocMark(doc: doc, size: 24, color: attached ? AdColors.white : AdColors.proIndigo),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(doc.label, style: ProType.tileTitle.copyWith(fontSize: 18)),
                        const SizedBox(height: 2),
                        Text(
                          state,
                          style: err != null || askedAgain
                              ? ProType.bad
                              : attached
                              ? ProType.good
                              : ProType.tileSub,
                        ),
                      ],
                    ),
                  ),
                  if (attached) ...[const SizedBox(width: 8), _Ticked(color: accent)],
                ],
              ),
            ),
            if (load == DocLoad.sending)
              Padding(
                padding: const EdgeInsets.fromLTRB(60, 10, 0, 8),
                child: _Sending(color: accent),
              )
            else if (canChange)
              Padding(
                padding: const EdgeInsets.only(left: 52, top: 2),
                child: Wrap(
                  spacing: 6,
                  children: [
                    if (load == DocLoad.failed && canRetry)
                      _DocAction(label: ProCopy.tryAgain, onTap: onRetry, strong: true)
                    else ...[
                      _DocAction(
                        label: attached ? ProCopy.replace : ProCopy.chooseFile,
                        onTap: onFile,
                        strong: doc != ProDoc.selfie,
                      ),
                      if (!attached)
                        _DocAction(label: ProCopy.takePhoto, onTap: onCamera, strong: doc == ProDoc.selfie),
                    ],
                  ],
                ),
              )
            else
              const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _DocAction extends StatelessWidget {
  const _DocAction({required this.label, required this.onTap, this.strong = false});
  final String label;
  final VoidCallback onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Align(
            widthFactor: 1,
            child: Text(
              label,
              style: ProType.quiet.copyWith(
                fontSize: 16,
                color: strong ? AdColors.proIndigo : AdColors.ink,
                decoration: TextDecoration.underline,
                decorationColor: AdColors.fieldBorder,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Ticked extends StatelessWidget {
  const _Ticked({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    alignment: Alignment.center,
    child: CustomPaint(size: const Size(14, 14), painter: _TickPainter()),
  );
}

class _TickPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(2, 7.5)
      ..lineTo(5.6, 11)
      ..lineTo(12, 3.5),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AdColors.white,
  );

  @override
  bool shouldRepaint(_TickPainter old) => false;
}

/// Sending a document: a band of the kind's colour travelling along a thin line (still with reduced motion).
class _Sending extends StatefulWidget {
  const _Sending({required this.color});
  final Color color;

  @override
  State<_Sending> createState() => _SendingState();
}

class _SendingState extends State<_Sending> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 6,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(painter: _SendPainter(_c.value, widget.color)),
    ),
  );
}

class _SendPainter extends CustomPainter {
  _SendPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3));
    canvas
      ..drawRRect(r, Paint()..color = AdColors.line)
      ..save()
      ..clipRRect(r);
    final w = size.width * .35;
    final x = -w + (size.width + w) * Curves.easeInOutCubic.transform(t);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, 0, w, size.height), const Radius.circular(3)),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_SendPainter old) => old.t != t || old.color != color;
}

/// PR5's timeline: Sent → Checking → Approved, as three painted beads on a thread. Done beads fill with the kind's
/// colour and a tick; the one happening now breathes; what's next is a quiet ring.
class StatusLine extends StatelessWidget {
  const StatusLine({super.key, required this.status, required this.accent, required this.time});
  final ProStatus status;
  final Color accent;
  final ValueListenable<double> time;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final at = switch (status) {
      ProStatus.submitted => 1, // sent; checking is next
      ProStatus.checking => 2, // being checked now
      ProStatus.approved => 4, // all done
      _ => 0,
    };
    const names = [ProCopy.sent, ProCopy.checking, ProCopy.approved];
    final spoken = switch (status) {
      ProStatus.submitted => 'Sent. Checking comes next.',
      ProStatus.checking => 'Sent. Being checked now.',
      ProStatus.approved => 'Sent, checked and approved.',
      _ => '',
    };
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: time,
        builder: (context, _) {
          final pulse = reduced ? 0.0 : (math.sin(time.value * 2.6) + 1) / 2;
          return Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                Expanded(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 34,
                        child: Row(
                          children: [
                            Expanded(
                              child: i == 0
                                  ? const SizedBox.shrink()
                                  : Container(height: 3, color: i < at ? accent : AdColors.line),
                            ),
                            _Bead(
                              done: i < at && !(at == 2 && i == 1),
                              now: (at == 2 && i == 1),
                              accent: accent,
                              pulse: pulse,
                            ),
                            Expanded(
                              child: i == 2
                                  ? const SizedBox.shrink()
                                  : Container(height: 3, color: i + 1 < at ? accent : AdColors.line),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      // a word never breaks: with very large text on a narrow phone it shrinks a little instead
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.6,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            names[i],
                            maxLines: 1,
                            softWrap: false,
                            textAlign: TextAlign.center,
                            style: ProType.label.copyWith(fontSize: 15, color: i < at ? AdColors.ink : AdColors.muted),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Bead extends StatelessWidget {
  const _Bead({required this.done, required this.now, required this.accent, required this.pulse});
  final bool done;
  final bool now;
  final Color accent;
  final double pulse;

  @override
  Widget build(BuildContext context) => Container(
    width: 30,
    height: 30,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: done ? accent : AdColors.white,
      border: Border.all(color: done || now ? accent : AdColors.fieldBorder, width: 2.4),
      boxShadow: [
        if (now)
          BoxShadow(
            color: accent.withValues(alpha: .25 + .3 * pulse),
            blurRadius: 10 + 8 * pulse,
          ),
      ],
    ),
    alignment: Alignment.center,
    child: done
        ? CustomPaint(size: const Size(14, 14), painter: _TickPainter())
        : now
        ? Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          )
        : null,
  );
}
