part of 'pro1_getting_in.dart';

// Pro's getting in, on the live server (founder, 2026-12-23: "i have doubt that everythign is not coneect dtafbase
// backend with the frontend"). The same drawn pieces, saving to `save_pro_application`, the private `pro-docs` bucket
// and `submit_pro_application`. Nothing here reads a register or a paper by itself yet: a person at ApneDoctors checks
// the register, the papers and the selfie, and every screen says so (deep 11, deep 17, deep 20).

/// The words of the live getting in.
abstract final class LiveProWords {
  static const regLine = 'A person at ApneDoctors checks it in the council’s register before Pro opens.';
  static const year = 'Year you registered';
  static const name = 'Your name, as registered';
  static const go = 'Continue';
  static const saving = 'Saving…';
  static const readFail = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const locked = 'Your application is with the people who check it, so it can’t change now.';
  static const whereItStands = 'See where it stands';
  static const title = 'Where it stands';
  static const heading = 'The steps';

  static String refused(String word, String? field) => switch (word) {
    'field_invalid' || 'field_missing' => ProCopy.missingField(_label(field)),
    'application_locked' || 'field_locked' => locked,
    'registration_taken' => RegWords.takenTitle,
    _ => ProCopy.failed,
  };

  static String _label(String? key) {
    for (final f in proFields[ProKind.doctor]!) {
      if (f.key == key) return f.label.toLowerCase();
    }
    return 'a detail';
  }

  // S1, live: no register to read yet, so they choose; a person checks it against the degree
  static const specQuestion = 'Your specialty';
  static const specLine =
      'Your highest qualification, as the register prints it. A person checks it against your degree.';
  static const specOther = 'Not in this list';
  static const specOtherHint = 'As printed, for example MD (Aviation Medicine)';
  static const specOtherLine = 'A person sets up its tools before Pro opens.';
  static String specAs(String as) => 'Pro opens as $as.';

  // the papers, live: the two the server keeps (the selfie comes next)
  static const papersQuestion = 'Two papers';
  static const papersLine = 'Your registration certificate and a photo ID. A person reads both before Pro opens.';
  static const certificate = 'Registration certificate';
  static const certificateWhat = 'From your council, as issued';
  static const id = 'A photo ID';
  static const idWhat = 'Aadhaar, PAN, passport, voter ID or driving licence';
  static const sending = 'Sending…';
  static const papersLeft = 'Continue once both are attached.';
  static const onlyPeople = 'Only the people who check partners see them. They go with your account if you delete it.';

  // the selfie, live
  static const selfieLine = 'A person matches it to your ID. It’s kept only with your application.';
  static const takeSelfie = 'Take the selfie';
  static const again = 'Take it again';
  static const selfieDone = 'Your selfie is attached.';
  static const send = 'Send for checking';
  static const sendLine = 'Nothing is shown to patients until a person approves you.';

  // where it stands, live
  static const draftTitle = 'Not sent yet';
  static const draftLine = 'Finish your registration, your papers and the selfie, then send it.';
  static const finish = 'Finish my application';
  static const waitTitle = 'With a person now';
  static const waitLine = 'A person at ApneDoctors checks your registration, papers and selfie, then decides.';
  static const sent = 'Sent';
  static const checking = 'A person is checking';
  static const decided = 'Decided';
  static const fixTitle = 'One thing to fix';
  static const fixWhat = 'What to change';
  static const fixGo = 'Fix it';
  static const yesTitle = 'Approved';
  static const yesLine = 'Your registration is verified. Set your practice and hours, then patients can book you.';
  static const yesGo = 'Open my day';
  static const yesPractice = 'My practice and hours';
  static const noTitle = 'Not approved';
  static const checkAgain = 'Check again';
  static String yesName(String name) => 'Approved, $name';

  // a partner's application (PT2 → P3c → P3d → P4)
  static const partnerDraftLine = 'Finish your licences, your papers and the selfie, then send it.';
  static const partnerWaitLine = 'A person at ApneDoctors checks your licences, papers and selfie, then decides.';
  static const partnerYesLine = 'Your business is verified. Add your team and the dates your licences run out.';
  static const partnerYesGo = 'Open my business';
  static const partnerYesTeam = 'My team';
}

/// The doctor's application on the live server, kept on [LivePro] and read again quietly.
Future<ProApplication?> _readApp(LivePro pro) async {
  try {
    pro.app = await pro.apply.mine(pro.kind) ?? pro.app;
  } catch (_) {
    // the last read stays
  }
  return pro.app;
}

/// The council as the server keeps it, read back into the register picked: the national one, or a state's.
({bool national, String? state}) _councilFrom(String? council) {
  if (council == null || council.trim().isEmpty) return (national: false, state: null);
  if (council == RegWords.nmc) return (national: true, state: null);
  for (final st in councilStates) {
    if (council == RegWords.stateCouncil(st)) return (national: false, state: st);
  }
  return (national: false, state: null);
}

// ------------------------------------------------------------------------------------------------------ P3 live

/// P3 in the real app: which register, the number, the year and the name, saved as typed. A person checks the register.
class LiveProRegistration extends StatefulWidget {
  const LiveProRegistration({super.key});

  @override
  State<LiveProRegistration> createState() => _LiveProRegistrationState();
}

class _LiveProRegistrationState extends State<LiveProRegistration> {
  final _number = TextEditingController();
  final _year = TextEditingController();
  final _name = TextEditingController();
  bool _national = false;
  String? _state;
  bool _busy = false;
  String? _said;
  LivePro? _pro;

  @override
  void initState() {
    super.initState();
    for (final c in [_number, _year, _name]) {
      c.addListener(() => setState(() => _said = null));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final world = LiveWorld.maybeOf(context);
    if (_pro != null || world?.pro == null) return;
    _pro = world!.pro;
    _fill(_pro!.app, world.me.name);
    unawaited(_readApp(_pro!).then((a) => mounted ? _fill(a, world.me.name) : null));
  }

  void _fill(ProApplication? a, String fallbackName) {
    final d = a?.details ?? const <String, String>{};
    final council = _councilFrom(d['council']);
    setState(() {
      if (_number.text.isEmpty) _number.text = d['registration_number'] ?? '';
      if (_year.text.isEmpty) _year.text = d['registration_year'] ?? '';
      if (_name.text.isEmpty) _name.text = d['full_name'] ?? fallbackName;
      if (_state == null && !_national) {
        _national = council.national;
        _state = council.state;
      }
      _said = null;
    });
  }

  @override
  void dispose() {
    _number.dispose();
    _year.dispose();
    _name.dispose();
    super.dispose();
  }

  String? get _council => _national ? RegWords.nmc : (_state == null ? null : RegWords.stateCouncil(_state!));

  Map<String, String> get _details => {
    'full_name': _name.text.trim(),
    'council': ?_council,
    'registration_number': _number.text.trim(),
    'registration_year': _year.text.trim(),
  };

  bool get _ready {
    final fields = {for (final f in proFields[ProKind.doctor]!) f.key: f};
    return _details.entries.length == 4 && _details.entries.every((e) => fields[e.key]!.check(e.value) == null);
  }

  Future<void> _pickState() async {
    final chosen = await showPorcelainSheet<String>(
      context,
      title: RegWords.pickState,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final st in councilStates)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ChoiceCapsule(label: st, selected: _state == st, onTap: () => Navigator.of(context).pop(st)),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() => _state = chosen);
  }

  Future<void> _save() async {
    final pro = _pro;
    if (pro == null || _busy) return;
    setState(() => _busy = true);
    final r = await pro.apply.save(ProKind.doctor, _details);
    if (!mounted) return;
    switch (r) {
      case ProSaved():
        await pro.keepKind?.call(ProKind.doctor.server);
        await _readApp(pro);
        if (!mounted) return;
        setState(() => _busy = false);
        to(context, 'S1');
      case ProSaveRefused(:final word, :final field):
        setState(() {
          _busy = false;
          _said = LiveProWords.refused(word, field);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final motion = porcelainMotion(context);
    final app = _pro?.app;
    final locked = app != null && !app.open;
    final wrongChars = _number.text.trim().isNotEmpty && !RegExp(r'^[A-Za-z0-9/ .-]*$').hasMatch(_number.text);
    final yearOk = proFields[ProKind.doctor]!.firstWhere((f) => f.key == 'registration_year').check(_year.text);
    return FlowStepScaffold(
      question: RegWords.question,
      line: LiveProWords.regLine,
      onBack: () => back(context),
      step: 1,
      total: 5,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Certificate(
            where: _council,
            number: _number.text.trim(),
            looking: _busy,
            refused: false,
            name: _name.text,
            lookingWords: LiveProWords.saving,
          ),
          const SizedBox(height: 22),
          if (locked)
            ProNote(
              title: LiveProWords.locked,
              body: ProCopy.statusLede,
              glyph: RisoGlyph.lock,
              footer: CapsuleButton(label: LiveProWords.whereItStands, onPressed: () => to(context, 'P4')),
            )
          else ...[
            Text(RegWords.which, style: PorcelainText.row.copyWith(color: c.ink)),
            const SizedBox(height: 10),
            ChoiceCapsule(
              label: RegWords.state,
              selected: !_national,
              onTap: _busy ? null : () => setState(() => _national = false),
            ),
            const SizedBox(height: 8),
            ChoiceCapsule(
              label: RegWords.national,
              selected: _national,
              onTap: _busy ? null : () => setState(() => _national = true),
            ),
            AnimatedSize(
              duration: motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
              curve: PorcelainCurves.easeOutSoft,
              alignment: Alignment.topCenter,
              child: _national
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: FieldCapsule(
                        label: RegWords.pickState,
                        icon: RisoGlyph.pin,
                        value: _state,
                        onTap: _busy ? null : _pickState,
                      ),
                    ),
            ),
            const SizedBox(height: 18),
            PzInput(hint: RegWords.number, controller: _number, keyboardType: TextInputType.visiblePassword),
            if (wrongChars) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(RegWords.wrong, style: PorcelainText.body.copyWith(color: c.warningDeep)),
              ),
            ],
            const SizedBox(height: 12),
            PzInput(hint: LiveProWords.year, controller: _year, keyboardType: TextInputType.number),
            if (_year.text.trim().isNotEmpty && yearOk != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(yearOk, style: PorcelainText.body.copyWith(color: c.warningDeep)),
              ),
            ],
            const SizedBox(height: 12),
            PzInput(hint: LiveProWords.name, controller: _name),
            if (_said case final said?) ...[
              const SizedBox(height: 14),
              Semantics(
                liveRegion: true,
                child: Text(said, style: PorcelainText.body.copyWith(color: c.warningDeep)),
              ),
            ],
          ],
        ],
      ),
      action: locked
          ? null
          : CapsuleButton(
              label: LiveProWords.go,
              expand: true,
              large: true,
              busy: _busy,
              onPressed: _ready && !_busy ? _save : null,
            ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------ S1 live

/// S1 in the real app: their highest qualification, chosen as the register prints it (the fixed table), or typed when
/// it isn't there yet; saved as their specialty. A person checks it against the degree (no register to read yet).
class LiveProSpecialty extends StatefulWidget {
  const LiveProSpecialty({super.key});

  @override
  State<LiveProSpecialty> createState() => _LiveProSpecialtyState();
}

class _LiveProSpecialtyState extends State<LiveProSpecialty> {
  String? _chosen;
  bool _other = false;
  final _typed = TextEditingController();
  bool _busy = false;
  String? _said;
  LivePro? _pro;

  @override
  void initState() {
    super.initState();
    _typed.addListener(() => setState(() => _said = null));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pro = LiveWorld.maybeOf(context)?.pro;
    if (_pro != null || pro == null) return;
    _pro = pro;
    final had = pro.app?.details['speciality'];
    if (had != null) _keep(had);
  }

  void _keep(String had) {
    for (final e in specialtyTable.entries) {
      if (e.value.name == had) {
        _chosen = e.key;
        return;
      }
    }
    _other = true;
    _typed.text = had;
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  String? get _speciality => _other ? _typed.text.trim() : specialtyTable[_chosen]?.name;

  Future<void> _save() async {
    final pro = _pro, s = _speciality;
    if (pro == null || s == null || s.length < 2 || _busy) return;
    setState(() => _busy = true);
    final r = await pro.apply.save(ProKind.doctor, {'speciality': s});
    if (!mounted) return;
    switch (r) {
      case ProSaved():
        await _readApp(pro);
        if (!mounted) return;
        setState(() => _busy = false);
        to(context, 'P3c');
      case ProSaveRefused(:final word, :final field):
        setState(() {
          _busy = false;
          _said = LiveProWords.refused(word, field);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pro = Porcelain.of(context).palette;
    final chosen = specialtyTable[_chosen];
    final s = _speciality;
    return FlowStepScaffold(
      question: LiveProWords.specQuestion,
      line: LiveProWords.specLine,
      onBack: () => back(context),
      step: 2,
      total: 5,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in specialtyTable.keys)
                ChoiceCapsule(
                  label: q,
                  expand: false,
                  selected: !_other && _chosen == q,
                  onTap: _busy
                      ? null
                      : () => setState(() {
                          _chosen = q;
                          _other = false;
                          _said = null;
                        }),
                ),
              ChoiceCapsule(
                label: LiveProWords.specOther,
                expand: false,
                selected: _other,
                onTap: _busy ? null : () => setState(() => _other = true),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (_other) ...[
            PzInput(hint: LiveProWords.specOtherHint, controller: _typed, autofocus: true),
            const SizedBox(height: 10),
            Text(LiveProWords.specOtherLine, style: PorcelainText.body.copyWith(color: c.muted)),
          ] else if (chosen != null)
            Semantics(
              liveRegion: true,
              child: Text(LiveProWords.specAs(chosen.as), style: PorcelainText.body.copyWith(color: pro.deep)),
            ),
          if (_said case final said?) ...[
            const SizedBox(height: 14),
            Text(said, style: PorcelainText.body.copyWith(color: c.warningDeep)),
          ],
        ],
      ),
      action: CapsuleButton(
        label: LiveProWords.go,
        expand: true,
        large: true,
        busy: _busy,
        onPressed: s != null && s.length >= 2 && !_busy ? _save : null,
      ),
    );
  }
}

// ----------------------------------------------------------------------------------------------------- P3c live

/// P3c in the real app: the registration certificate and a photo ID, each a photo or a file, sent to the private
/// `pro-docs` bucket and attached. Nothing reads them by itself yet; a person does.
class LiveProPapers extends StatefulWidget {
  const LiveProPapers({super.key});

  @override
  State<LiveProPapers> createState() => _LiveProPapersState();
}

class _LiveProPapersState extends State<LiveProPapers> {
  LivePro? _pro;
  ProDoc? _sending;
  final _said = <ProDoc, String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pro = LiveWorld.maybeOf(context)?.pro;
    if (_pro != null || pro == null) return;
    _pro = pro;
    unawaited(_readApp(pro).then((_) => mounted ? setState(() {}) : null));
  }

  Future<void> _attach(ProDoc doc, {required bool photo}) async {
    final pro = _pro, app = _pro?.app;
    if (pro == null || app == null || _sending != null) return;
    final file = photo ? await pro.picker.takePhoto() : await pro.picker.chooseFile();
    if (file == null || !mounted) return;
    if (file.problem case final problem?) {
      setState(() => _said[doc] = problem);
      return;
    }
    setState(() {
      _sending = doc;
      _said.remove(doc);
    });
    final failed = await pro.apply.upload(app.id, doc, file);
    if (failed == null) await _readApp(pro);
    if (!mounted) return;
    setState(() {
      _sending = null;
      if (failed != null) _said[doc] = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final app = _pro?.app;
    const docs = [ProDoc.certificate, ProDoc.governmentId];
    final have = app?.documents ?? const <ProDoc>{};
    final ready = docs.every(have.contains);
    return FlowStepScaffold(
      question: LiveProWords.papersQuestion,
      line: LiveProWords.papersLine,
      onBack: () => back(context),
      step: 3,
      total: 5,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (app == null)
            const Skeleton(child: SkeletonBlock(height: 150))
          else
            for (final d in docs) ...[
              _LivePaper(
                title: d == ProDoc.certificate ? LiveProWords.certificate : LiveProWords.id,
                what: d == ProDoc.certificate ? LiveProWords.certificateWhat : LiveProWords.idWhat,
                attached: have.contains(d),
                sending: _sending == d,
                said: _said[d],
                onPhoto: _sending == null ? () => _attach(d, photo: true) : null,
                onFile: _sending == null ? () => _attach(d, photo: false) : null,
              ),
              const SizedBox(height: 14),
            ],
          Text(LiveProWords.onlyPeople, style: PorcelainText.body.copyWith(color: c.muted)),
        ],
      ),
      action: CapsuleButton(
        label: LiveProWords.go,
        expand: true,
        large: true,
        onPressed: ready ? () => to(context, 'P3d') : null,
        semanticLabel: ready ? null : '${LiveProWords.go}. ${LiveProWords.papersLeft}',
      ),
    );
  }
}

/// One paper: what it is, attached or not, and the two ways to add it.
class _LivePaper extends StatelessWidget {
  const _LivePaper({
    required this.title,
    required this.what,
    required this.attached,
    required this.sending,
    required this.onPhoto,
    required this.onFile,
    this.said,
  });

  final String title;
  final String what;
  final bool attached;
  final bool sending;
  final String? said;
  final VoidCallback? onPhoto;
  final VoidCallback? onFile;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProIconCircle(RisoGlyph.records, kind: attached ? PorcelainKind.report : null),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: PorcelainText.row.copyWith(color: c.ink)),
                    const SizedBox(height: 2),
                    Text(what, style: PorcelainText.body.copyWith(color: c.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (sending)
            Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  const LiveDot(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(LiveProWords.sending, style: PorcelainText.body.copyWith(color: c.muted)),
                  ),
                ],
              ),
            )
          else ...[
            if (attached) ...[
              Semantics(
                liveRegion: true,
                child: const Align(
                  alignment: Alignment.centerLeft,
                  child: TakenPill(label: ProCopy.attached),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                CapsuleButton(
                  label: attached ? ProCopy.replace : PaperWords.take,
                  tone: attached ? CapsuleTone.white : CapsuleTone.ink,
                  onPressed: onPhoto,
                ),
                CapsuleButton(label: PaperWords.file, tone: CapsuleTone.white, onPressed: onFile),
              ],
            ),
          ],
          if (said case final s?) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(s, style: PorcelainText.body.copyWith(color: c.warningDeep)),
            ),
          ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------------------------------------- P3d live

/// P3d in the real app: a selfie with the front camera, attached; then the whole application goes for checking.
class LiveProSelfie extends StatefulWidget {
  const LiveProSelfie({super.key});

  @override
  State<LiveProSelfie> createState() => _LiveProSelfieState();
}

class _LiveProSelfieState extends State<LiveProSelfie> {
  LivePro? _pro;
  bool _taking = false;
  bool _sending = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pro = LiveWorld.maybeOf(context)?.pro;
    if (_pro != null || pro == null) return;
    _pro = pro;
    unawaited(_readApp(pro).then((_) => mounted ? setState(() {}) : null));
  }

  Future<void> _take() async {
    final pro = _pro, app = _pro?.app;
    if (pro == null || app == null || _taking || _sending) return;
    final photo = await pro.picker.takePhoto(front: true);
    if (photo == null || !mounted) return;
    setState(() {
      _taking = true;
      _said = null;
    });
    final failed = await pro.apply.upload(app.id, ProDoc.selfie, photo);
    if (failed == null) await _readApp(pro);
    if (!mounted) return;
    setState(() {
      _taking = false;
      _said = failed;
    });
  }

  Future<void> _send() async {
    final pro = _pro, app = _pro?.app;
    if (pro == null || app == null || _sending) return;
    setState(() {
      _sending = true;
      _said = null;
    });
    final r = await pro.apply.submit(app.id);
    if (!mounted) return;
    switch (r) {
      case ProSubmitted():
        await _readApp(pro);
        pro.onChanged?.call();
        if (!mounted) return;
        setState(() => _sending = false);
        to(context, 'P4');
      case ProSubmitRefused(:final word, :final what):
        setState(() {
          _sending = false;
          _said = switch (word) {
            'field_missing' => LiveProWords.refused(word, what),
            'document_missing' => ProCopy.missingDoc(ProDoc.from(what)?.label ?? 'a paper'),
            'application_locked' || 'application_not_open' => LiveProWords.locked,
            _ => ProCopy.failed,
          };
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final app = _pro?.app;
    final done = app?.documents.contains(ProDoc.selfie) ?? false;
    return FlowStepScaffold(
      question: SelfieWords.question,
      line: LiveProWords.selfieLine,
      onBack: () => back(context),
      step: 4,
      total: 5,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: _OvalA()),
          const SizedBox(height: 18),
          if (done)
            Semantics(
              liveRegion: true,
              child: Text(
                LiveProWords.selfieDone,
                textAlign: TextAlign.center,
                style: PorcelainText.row.copyWith(color: c.mintDeep),
              ),
            ),
          const SizedBox(height: 14),
          Center(
            child: CapsuleButton(
              label: done ? LiveProWords.again : LiveProWords.takeSelfie,
              tone: done ? CapsuleTone.white : CapsuleTone.ink,
              busy: _taking,
              onPressed: app == null || _taking || _sending ? null : _take,
            ),
          ),
          const SizedBox(height: 18),
          Text(LiveProWords.sendLine, style: PorcelainText.body.copyWith(color: c.muted)),
          if (_said case final said?) ...[
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: Text(said, style: PorcelainText.body.copyWith(color: c.warningDeep)),
            ),
          ],
        ],
      ),
      action: CapsuleButton(
        label: LiveProWords.send,
        expand: true,
        large: true,
        busy: _sending,
        onPressed: done && !_sending ? _send : null,
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------ P4 live

/// P4 and P4b in the real app: where the application stands, from the server, read each time it opens and on Check
/// again: not sent yet, with a person, one thing to fix (the reviewer's words and what opens), approved, or not.
class LiveProReview extends StatefulWidget {
  const LiveProReview({super.key});

  @override
  State<LiveProReview> createState() => _LiveProReviewState();
}

class _LiveProReviewState extends State<LiveProReview> {
  LivePro? _pro;
  bool _reading = false;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pro = LiveWorld.maybeOf(context)?.pro;
    if (_pro != null || pro == null) return;
    _pro = pro;
    unawaited(_read());
  }

  Future<void> _read() async {
    final pro = _pro;
    if (pro == null || _reading) return;
    setState(() => _reading = true);
    var failed = false;
    try {
      pro.app = await pro.apply.mine(pro.kind);
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _reading = false;
      _failed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final app = _pro?.app;
    final me = LiveWorld.maybeOf(context)?.me;
    final kind = _pro?.kind ?? ProKind.doctor;
    final partner = kind.partner;
    final start = partner ? 'PT2' : 'P3';
    if (app == null) {
      return DetailScaffold(
        title: LiveProWords.title,
        onBack: () => back(context),
        hero: _reading
            ? const Skeleton(child: SkeletonBlock(height: 120))
            : ProNote(
                title: _failed ? LiveProWords.readFail : LiveProWords.draftTitle,
                body: _failed
                    ? ProCopy.couldNotLoad
                    : (partner ? LiveProWords.partnerDraftLine : LiveProWords.draftLine),
                glyph: RisoGlyph.records,
                footer: CapsuleButton(
                  label: _failed ? LiveProWords.tryAgain : LiveProWords.finish,
                  onPressed: _failed ? _read : () => to(context, start),
                ),
              ),
        sections: const [],
      );
    }
    final name = app.details[proTitleKey(kind)] ?? me?.name ?? '';
    final (title, line) = switch (app.status) {
      ProStatus.draft => (LiveProWords.draftTitle, partner ? LiveProWords.partnerDraftLine : LiveProWords.draftLine),
      ProStatus.submitted ||
      ProStatus.checking => (LiveProWords.waitTitle, partner ? LiveProWords.partnerWaitLine : LiveProWords.waitLine),
      ProStatus.needsChanges => (LiveProWords.fixTitle, app.reason ?? ProCopy.needsChanges),
      ProStatus.approved => (
        name.isEmpty ? LiveProWords.yesTitle : LiveProWords.yesName(name),
        partner ? LiveProWords.partnerYesLine : LiveProWords.yesLine,
      ),
      ProStatus.rejected => (LiveProWords.noTitle, app.reason ?? ProCopy.rejected),
    };
    final step = switch (app.status) {
      ProStatus.draft => 0,
      ProStatus.submitted => 1,
      ProStatus.checking || ProStatus.needsChanges => 2,
      ProStatus.approved || ProStatus.rejected => 3,
    };
    return DetailScaffold(
      title: title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(line, style: PorcelainText.body.copyWith(color: c.ink)),
          ),
          if (_failed) ...[
            const SizedBox(height: 10),
            Text(LiveProWords.readFail, style: PorcelainText.body.copyWith(color: c.warningDeep)),
          ],
        ],
      ),
      sections: [
        Section(
          LiveProWords.heading,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, label) in [LiveProWords.sent, LiveProWords.checking, LiveProWords.decided].indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Row(
                    children: [
                      CheckBead(step > i ? Check.done : Check.waiting),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(label, style: PorcelainText.row.copyWith(color: step > i ? c.ink : c.muted)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (app.status == ProStatus.needsChanges && app.fixFields.isNotEmpty)
          Section(
            LiveProWords.fixWhat,
            child: ListCard(
              children: [
                for (final f in app.fixFields)
                  ListRow(
                    title: _fixLabel(f, kind),
                    leading: const ProIconCircle(RisoGlyph.records),
                    onTap: () => to(context, _fixStep(f, partner: partner)),
                  ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              switch (app.status) {
                ProStatus.draft => CapsuleButton(
                  label: LiveProWords.finish,
                  expand: true,
                  onPressed: () => to(context, start),
                ),
                ProStatus.needsChanges => CapsuleButton(
                  label: LiveProWords.fixGo,
                  expand: true,
                  onPressed: () =>
                      to(context, app.fixFields.isEmpty ? start : _fixStep(app.fixFields.first, partner: partner)),
                ),
                ProStatus.approved => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CapsuleButton(
                      label: partner ? LiveProWords.partnerYesGo : LiveProWords.yesGo,
                      expand: true,
                      onPressed: () {
                        if (partner) _pro?.partners.clear();
                        to(context, partner ? partnerHome(kind) : 'P5');
                      },
                    ),
                    const SizedBox(height: 10),
                    CapsuleButton(
                      label: partner ? LiveProWords.partnerYesTeam : LiveProWords.yesPractice,
                      tone: CapsuleTone.white,
                      expand: true,
                      onPressed: () => to(context, partner ? 'PT3' : 'S2'),
                    ),
                  ],
                ),
                _ => CapsuleButton(
                  label: LiveProWords.checkAgain,
                  tone: CapsuleTone.white,
                  expand: true,
                  busy: _reading,
                  onPressed: _reading ? null : _read,
                ),
              },
              if (app.status == ProStatus.rejected) ...[
                const SizedBox(height: 14),
                Text(ProCopy.rejectedAsk, style: PorcelainText.body.copyWith(color: c.muted)),
              ],
              const SizedBox(height: 12),
              Center(
                child: TextLink(label: ReviewWords.asPatient, onPressed: () => to(context, 'P1-back')),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// A field or a paper the reviewer opened, in words.
  static String _fixLabel(String key, ProKind kind) {
    if (ProDoc.from(key) case final d?) return d.label;
    for (final f in proFields[kind]!) {
      if (f.key == key) return f.label;
    }
    return key;
  }

  /// Where that field or paper is changed.
  static String _fixStep(String key, {bool partner = false}) => switch (key) {
    'certificate' || 'government_id' => 'P3c',
    'selfie' => 'P3d',
    'speciality' when !partner => 'S1',
    _ => partner ? 'PT2' : 'P3',
  };
}
