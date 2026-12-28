part of 'os4_abroad.dart';

// The international desk once the person said yes to the plan (`20261228120000_abroad_trip`, AB-16 … AB-25): their
// travel as they wrote it, their daily check-ins, and the four things only the hospital writes: the invitation letter
// (an owner, admin or doctor, for the names on their passports), fit to fly and records for home (the treating doctor
// alone, signed), and the follow-ups it dates. ApneDoctors writes none of these words.

abstract final class DeskTripCopy {
  static const save = 'Save';
  static const notWritten = 'Not written yet.';
  static const notSigned = 'Not signed yet.';
  static const afterLanding = 'Once they’ve landed.';
  static const noFollowups = 'None dated yet. They see each one on their home page.';
  static const trip = 'Their trip';
  static const checkins = 'Their check-ins';
  static const noCheckins = 'Once they land, they check in once a day. Not okay reaches their case manager at once.';
  static const notOkay = 'Not okay';
  static const okay = 'Okay';
  static const invite = 'Write the invitation letter';
  static const inviteAgain = 'Write a new letter';
  static const inviteLine =
      'In your hospital’s own words, for the visa. It goes to them for the names on their passports, signed by you.';
  static const noPassport = 'They haven’t added their passport name yet. The letter waits for it.';
  static const fit = 'Write fit to fly';
  static const fitLine = 'Once you’ve seen how they’re healing: the earliest day home and your note, signed by you.';
  static const records = 'Sign records for home';
  static const recordsLine =
      'One pack for their own doctor at home. One item a line; separate the parts of a line with |.';
  static const followup = 'Date a follow-up';
  static const followupLine = 'What happens, and when. They see it on their home page and mark it done.';
  static const doctorOnly = 'Only the treating doctor writes fit to fly and records for home.';
  static const signedAs = 'Signed by';
  static const remove = 'Take it off';
  static const removeAsk = 'Take this follow-up off? It goes from their page.';
}

/// Lines typed as "a | b | c", each part trimmed, empty lines skipped.
List<List<String>> deskLines(String s) => [
  for (final l in s.split('\n'))
    if (l.trim().isNotEmpty) [for (final p in l.split('|')) p.trim()],
];

AbRecordsDraft? deskRecordsDraft({
  required String procedureOn,
  required String opNote,
  String implants = '',
  String imaging = '',
  String medicines = '',
  String warnIf = '',
}) {
  final day = readBagDate(procedureOn);
  if (day == null || opNote.trim().isEmpty) return null;
  String? at(List<String> l, int i) => i < l.length && l[i].isNotEmpty ? l[i] : null;
  return AbRecordsDraft(
    procedureOn: day,
    opNote: opNote.trim(),
    implants: [
      for (final l in deskLines(implants)) AbImplant(name: l.first, maker: at(l, 1), model: at(l, 2), lot: at(l, 3)),
    ],
    imaging: [for (final l in deskLines(imaging)) AbImage(what: l.first, link: at(l, 1) ?? '')],
    medicines: [for (final l in deskLines(medicines)) AbHomeMed(generic: l.first, how: at(l, 1) ?? '', days: at(l, 2))],
    warnIf: [
      for (final l in warnIf.split('\n'))
        if (l.trim().isNotEmpty) l.trim(),
    ],
  );
}

/// The trip as the desk sees it, on the request page once the plan is agreed.
class _DeskTrip extends StatefulWidget {
  const _DeskTrip({required this.reads, required this.request, required this.onChanged});
  final _DeskReads reads;
  final DeskRequest request;
  final Future<void> Function() onChanged;

  @override
  State<_DeskTrip> createState() => _DeskTripState();
}

class _DeskTripState extends State<_DeskTrip> {
  String? _bad;
  bool _busy = false;

  DeskRequest get r => widget.request;
  LiveAbroad get o => widget.reads.o;
  String get org => widget.reads.org;

  Future<void> _run(Future<MAnswer<Object?>> Function() f) async {
    if (_busy) return;
    setState(() => _busy = true);
    final a = await f();
    if (!mounted) return;
    if (a.ok) await widget.onChanged();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = a.ok ? null : TripWords.refusal(a.word);
    });
  }

  Future<void> _invite() async {
    final got = await osForm(context, DeskTripCopy.invite, DeskTripCopy.inviteLine, [
      OsField('The letter', initial: r.journey.invitation?.words, long: true),
      const OsField('Signed by (your name, as on the letter)'),
    ], DeskTripCopy.save);
    if (got == null || !mounted) return;
    await _run(() => o.service.deskInvite(org, r.id, words: got[0], signedName: got[1]));
  }

  Future<void> _fit() async {
    final f = r.journey.fit;
    final got = await osForm(context, DeskTripCopy.fit, DeskTripCopy.fitLine, [
      OsField(
        'Earliest day home, like 22 Jan 2027',
        initial: f == null ? null : '${f.earliest.day} ${abMonth(f.earliest)}',
      ),
      OsField('Your note', initial: f?.words, long: true),
      const OsField('Signed by (your name)'),
    ], DeskTripCopy.save);
    if (got == null || !mounted) return;
    final day = readBagDate(got[0]);
    if (day == null) return setState(() => _bad = AbroadWords.refusal('field_invalid'));
    await _run(() => o.service.deskFit(org, r.id, earliest: day, words: got[1], signedName: got[2]));
  }

  Future<void> _records() async {
    final got = await osForm(context, DeskTripCopy.records, DeskTripCopy.recordsLine, const [
      OsField('Day of the procedure, like 11 Jan 2027'),
      OsField('The operation note', long: true),
      OsField('Implants: name | maker | model | lot', long: true),
      OsField('Images: what | the viewer’s https link', long: true),
      OsField('Medicines: generic name | how | for how long', long: true),
      OsField('Come back straight away if (one a line)', long: true),
      OsField('Signed by (your name)'),
    ], DeskTripCopy.save);
    if (got == null || !mounted) return;
    final d = deskRecordsDraft(
      procedureOn: got[0],
      opNote: got[1],
      implants: got[2],
      imaging: got[3],
      medicines: got[4],
      warnIf: got[5],
    );
    if (d == null) return setState(() => _bad = AbroadWords.refusal('field_invalid'));
    await _run(() => o.service.deskRecords(org, r.id, d, signedName: got[6]));
  }

  Future<void> _followup() async {
    final got = await showPorcelainSheet<(AbFollowupKind, String, String)>(
      context,
      title: DeskTripCopy.followup,
      builder: (c) => const _FollowupSheet(),
    );
    if (got == null || !mounted) return;
    final day = readBagDate(got.$2);
    if (day == null) return setState(() => _bad = AbroadWords.refusal('field_invalid'));
    await _run(() => o.service.deskFollowupAdd(org, r.id, due: day, kind: got.$1, words: got.$3));
  }

  Future<void> _remove(AbFollowup f) async {
    if (!await osAsk(context, DeskTripCopy.remove, DeskTripCopy.removeAsk, DeskTripCopy.remove) || !mounted) return;
    await _run(() => o.service.deskFollowupRemove(org, f.id));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final j = r.journey;
    final t = j.travel;
    final recent = [...j.checkins]..sort((a, b) => b.day.compareTo(a.day));
    return Stacked([
      Section(
        DeskTripCopy.trip,
        child: ListCard(
          children: [
            ListRow(
              leading: const OsCircle(RisoGlyph.records),
              title: t?.passportName ?? 'No passport name yet',
              subtitle: [
                if (t?.attendants.isNotEmpty ?? false) 'With ${t!.attendants.join(', ')}',
                'Visa ${(t?.visa ?? AbVisa.notYet).label.toLowerCase()}',
              ].join(' · '),
              chevron: false,
            ),
            ListRow(
              leading: const OsCircle(RisoGlyph.ticket),
              title: j.landed ? 'Landed ${abDay(abIndiaDay(t!.landedAt!))}' : 'Not landed yet',
              subtitle: [
                if (t?.flyInAt case final a?) 'Arrives ${indiaWhen(a)}',
                if (t?.flyHomeAt case final a?) 'Flies home ${indiaWhen(a)}',
                if (j.home) 'Home again',
              ].join(' · ').ifEmptyThen('No flights added yet'),
              chevron: false,
            ),
          ],
        ),
      ),
      Section(
        DeskTripCopy.checkins,
        child: recent.isEmpty
            ? const Txt.sub(DeskTripCopy.noCheckins, muted: true)
            : ListCard(
                children: [
                  for (final k in recent.take(7))
                    ListRow(
                      leading: OsCircle(k.okay ? RisoGlyph.check : RisoGlyph.chat),
                      title: '${abDay(k.day)} · ${k.okay ? DeskTripCopy.okay : DeskTripCopy.notOkay}',
                      subtitle: k.words == null ? null : '“${k.words}”',
                      chevron: false,
                    ),
                ],
              ),
      ),
      Section(
        TripWords.invitation,
        child: Stacked([
          if (j.invitation case final i?)
            Txt.sub('${TripWords.forNames(i.forNames)} · ${DeskTripCopy.signedAs} ${i.signedName}', muted: true),
          if (t?.passportName == null) const Txt.sub(DeskTripCopy.noPassport, muted: true),
          if (r.mayWrite && t?.passportName != null)
            CapsuleButton(
              label: j.invitation == null ? DeskTripCopy.invite : DeskTripCopy.inviteAgain,
              tone: CapsuleTone.white,
              onPressed: _busy ? null : () => unawaited(_invite()),
            ),
        ], gap: 8),
      ),
      Section(
        TripWords.fit,
        child: Stacked([
          Txt.sub(switch (j.fit) {
            final f? => '${TripWords.earliest(abDay(f.earliest))} · “${f.words}” · ${f.signedName}',
            null => j.landed ? DeskTripCopy.notWritten : DeskTripCopy.afterLanding,
          }, muted: true),
          if (r.isDoctor && j.landed)
            CapsuleButton(
              label: DeskTripCopy.fit,
              tone: CapsuleTone.white,
              onPressed: _busy ? null : () => unawaited(_fit()),
            ),
        ], gap: 8),
      ),
      Section(
        TripWords.records,
        child: Stacked([
          Txt.sub(switch (j.records) {
            final rec? =>
              '${DeskTripCopy.signedAs} ${rec.signedName} · ${rec.implants.length} implants · '
                  '${rec.medicines.length} medicines',
            null => j.landed ? DeskTripCopy.notSigned : DeskTripCopy.afterLanding,
          }, muted: true),
          if (r.isDoctor && j.landed && j.records == null)
            CapsuleButton(
              label: DeskTripCopy.records,
              tone: CapsuleTone.white,
              onPressed: _busy ? null : () => unawaited(_records()),
            ),
          if (!r.isDoctor) Txt.caption(DeskTripCopy.doctorOnly, color: c.muted),
        ], gap: 8),
      ),
      Section(
        TripWords.followups,
        child: Stacked([
          if (j.followups.isEmpty) const Txt.sub(DeskTripCopy.noFollowups, muted: true),
          if (j.followups.isNotEmpty)
            ListCard(
              children: [
                for (final f in j.followups)
                  ListRow(
                    leading: OsCircle(f.done ? RisoGlyph.check : RisoGlyph.today),
                    title: f.words,
                    subtitle: '${f.kind.label} · ${abDay(f.dueOn)}${f.done ? ' · done' : ''}',
                    onTap: r.mayWrite && !f.done ? () => unawaited(_remove(f)) : null,
                    chevron: false,
                  ),
              ],
            ),
          if (r.mayWrite)
            CapsuleButton(
              label: DeskTripCopy.followup,
              tone: CapsuleTone.white,
              onPressed: _busy ? null : () => unawaited(_followup()),
            ),
        ], gap: 8),
      ),
      if (_bad case final w?) Txt.sub(w),
    ], gap: 4);
  }
}

extension on String {
  String ifEmptyThen(String other) => isEmpty ? other : this;
}

class _FollowupSheet extends StatefulWidget {
  const _FollowupSheet();

  @override
  State<_FollowupSheet> createState() => _FollowupSheetState();
}

class _FollowupSheetState extends State<_FollowupSheet> {
  var _kind = AbFollowupKind.video;
  final _day = TextEditingController();
  final _words = TextEditingController();

  @override
  void dispose() {
    _day.dispose();
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.sub(DeskTripCopy.followupLine, muted: true),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final k in AbFollowupKind.values)
          ChoiceCapsule(label: k.label, selected: _kind == k, expand: false, onTap: () => setState(() => _kind = k)),
      ],
    ),
    const Txt.row('When, like 1 Feb 2027'),
    PzInput(controller: _day, hint: '1 Feb 2027'),
    const Txt.row('What happens'),
    PzInput(controller: _words, hint: 'An X-ray at home, sent to us', lines: 3),
    CapsuleButton(
      label: DeskTripCopy.save,
      onPressed: () => Navigator.of(context).pop((_kind, _day.text.trim(), _words.text.trim())),
    ),
  ], gap: 10);
}
