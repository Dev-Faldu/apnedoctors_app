part of 'p5_abroad_live.dart';

// Care from abroad, part 2, on the live server (plan deep 18; `20261228120000_abroad_trip`, AB-16 … AB-25): AB10 visa
// and papers, AB12 landing and one check-in a day, AB13 in India (the ordinary visit day), AB14 fit to fly, AB15 records
// for home (a paper for your own doctor), AB16 home again. Every word is the hospital's, the case manager's or yours; we
// never apply for a visa, never keep a passport number, never say when you're fit to fly.

/// Reads a day typed the way it's printed (12 Mar 2031, 12/03/2031).
DateTime? readTypedDay(String s) => readBagDate(s);

/// A day as it's typed back into a field: "14 Mar 2031".
String _typed(DateTime d) => '${d.day} ${abMonth(d)}';

/// Reads a time typed as 2:30 am, 2.30pm or 14:30.
({int h, int m})? readClockTyped(String s) {
  final t = s.trim().toLowerCase().replaceAll(' ', '');
  final x = RegExp(r'^(\d{1,2})(?:[:.](\d{2}))?(am|pm)?$').firstMatch(t);
  if (x == null) return null;
  var h = int.parse(x.group(1)!);
  final m = int.parse(x.group(2) ?? '0');
  final half = x.group(3);
  if (m > 59) return null;
  if (half != null) {
    if (h < 1 || h > 12) return null;
    h = h % 12 + (half == 'pm' ? 12 : 0);
  } else if (h > 23 || x.group(2) == null) {
    return null;
  }
  return (h: h, m: m);
}

/// A day and time in India's time, as a moment.
DateTime indiaMoment(DateTime day, ({int h, int m}) t) =>
    DateTime.utc(day.year, day.month, day.day, t.h, t.m).subtract(const Duration(hours: 5, minutes: 30));

/// "Sun 10 Jan 2027, 8:00 am India time"
String indiaWhen(DateTime t) {
  final i = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${abDay(DateTime.utc(i.year, i.month, i.day))}, '
      '${istClock('${i.hour}:${i.minute.toString().padLeft(2, '0')}')} India time';
}

Future<List<String>?> _typeIn(BuildContext context, String title, String line, List<(String, String)> fields) =>
    showPorcelainSheet<List<String>>(
      context,
      title: title,
      builder: (c) => _Fields(line: line, fields: [for (final f in fields) (f.$1, f.$2, false)], yes: AbCopy.save),
    );

/// A row for the trip: what it is and what's there, tapped to change it.
Widget _tripRow(String title, String? now, String empty, VoidCallback? onTap, {Widget? trailing}) =>
    ListRow(title: title, subtitle: now ?? empty, onTap: onTap, trailing: trailing, chevron: onTap != null);

// ------------------------------------------------------------------------------------------------------------ AB10

/// AB10: visa and papers. The name as printed on the passport (never its number), how long it's valid, who comes with
/// you, the visa as you have it, your flights, and the hospital's invitation letter. The official portal decides.
class LiveVisaPapers extends StatefulWidget {
  const LiveVisaPapers({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveVisaPapers> createState() => _LiveVisaPapersState();
}

class _LiveVisaPapersState extends State<LiveVisaPapers> with _AbReads {
  String? _bad;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample), repeat: false);
  }

  Future<void> _save(AbCase k, Map<String, Object?> fields) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await o.service.setTravel(k.id, fields);
    if (!mounted) return;
    if (r.ok) await read();
    if (mounted) {
      setState(() {
        _busy = false;
        _bad = r.ok ? null : TripWords.refusal(r.word);
      });
    }
  }

  Future<void> _name(AbCase k) async {
    final got = await _typeIn(context, TripWords.passportName, 'Exactly as it’s printed, in capitals if it is.', [
      ('Name', k.journey.travel?.passportName ?? ''),
    ]);
    if (got == null || !mounted) return;
    await _save(k, {'passport_name': got.first});
  }

  Future<void> _until(AbCase k) async {
    final t = k.journey.travel?.passportUntil;
    final got = await _typeIn(context, TripWords.passportUntil, 'As printed, like 14 Mar 2031.', [
      ('Date of expiry', t == null ? '' : _typed(t)),
    ]);
    if (got == null || !mounted) return;
    final d = readTypedDay(got.first);
    if (d == null) return setState(() => _bad = AbroadWords.refusal('field_invalid'));
    await _save(k, {'passport_until': dayKey(d)});
  }

  Future<void> _attendants(AbCase k) async {
    final now = k.journey.travel?.attendants ?? const [];
    final got = await _typeIn(context, TripWords.attendants, 'Up to two people, each as printed on their passport.', [
      ('First person', now.elementAtOrNull(0) ?? ''),
      ('Second person (if any)', now.elementAtOrNull(1) ?? ''),
    ]);
    if (got == null || !mounted) return;
    await _save(k, {
      'attendants': [
        for (final g in got)
          if (g.isNotEmpty) g,
      ],
    });
  }

  Future<void> _visa(AbCase k, AbVisa v) async {
    if (v == AbVisa.notYet) return _save(k, {'visa': v.key, 'visa_on': null, 'visa_until': null});
    final t = k.journey.travel;
    final got = await _typeIn(
      context,
      v == AbVisa.applied ? 'When you applied' : 'Your visa, as granted',
      'As it says on the portal or the visa itself, like 2 Jan 2027.',
      [
        (v == AbVisa.applied ? 'Applied on' : 'Granted on', t?.visaOn == null ? '' : _typed(t!.visaOn!)),
        if (v == AbVisa.granted) ('Valid until', t?.visaUntil == null ? '' : _typed(t!.visaUntil!)),
      ],
    );
    if (got == null || !mounted) return;
    final on = readTypedDay(got.first);
    final until = got.length > 1 && got[1].isNotEmpty ? readTypedDay(got[1]) : null;
    if (on == null || (got.length > 1 && got[1].isNotEmpty && until == null)) {
      return setState(() => _bad = AbroadWords.refusal('field_invalid'));
    }
    await _save(k, {'visa': v.key, 'visa_on': dayKey(on), 'visa_until': until == null ? null : dayKey(until)});
  }

  Future<void> _flight(AbCase k, {required bool home}) async {
    final t = k.journey.travel;
    final at = home ? t?.flyHomeAt : t?.flyInAt;
    final got = await _typeIn(
      context,
      home ? TripWords.flyHome : TripWords.flyIn,
      home ? 'When it leaves India, in India’s time.' : 'When it lands in India, in India’s time.',
      [
        ('The flight, as on your ticket', (home ? t?.flyHomeWords : t?.flyInWords) ?? ''),
        ('The day, like 10 Jan 2027', at == null ? '' : _typed(abIndiaDay(at))),
        ('The time, like 2:30 am', ''),
      ],
    );
    if (got == null || !mounted) return;
    final day = readTypedDay(got[1]), clockAt = readClockTyped(got[2]);
    if (got[1].isNotEmpty && (day == null || clockAt == null)) {
      return setState(() => _bad = AbroadWords.refusal('field_invalid'));
    }
    final moment = day == null || clockAt == null ? null : indiaMoment(day, clockAt).toIso8601String();
    await _save(
      k,
      home ? {'fly_home_words': got[0], 'fly_home_at': ?moment} : {'fly_in_words': got[0], 'fly_in_at': ?moment},
    );
  }

  Future<void> _pdf(AbInvitation i) async {
    final w = await LiveWorld.read(context)?.save(SharePdf(invitationDoc(i)));
    if (mounted) setState(() => _bad = w);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final k = kase;
    final wait = notYet();
    final plan = k?.agreedPlan;
    if (wait != null || k == null || plan == null) {
      return DetailScaffold(
        title: TripWords.papers,
        sections: [wait ?? Txt.sub(TripWords.refusal('not_agreed'), muted: true)],
      );
    }
    final t = k.journey.travel;
    final inv = k.journey.invitation;
    final arrive = t?.flyInAt ?? plan.firstDay;
    return DetailScaffold(
      title: TripWords.papers,
      hero: const Txt.sub(TripWords.portal, muted: true),
      sections: [
        Section(
          'Your passport',
          child: ListCard(
            children: [
              _tripRow(TripWords.passportName, t?.passportName, 'Not added yet', () => unawaited(_name(k))),
              _tripRow(
                TripWords.passportUntil,
                t?.passportUntil == null ? null : abDay(t!.passportUntil!),
                'Not added yet',
                () => unawaited(_until(k)),
                trailing: passportShort(t, arrive) ? const StatePill('Check it', tone: Tone.warning) : null,
              ),
            ],
          ),
        ),
        if (passportShort(t, arrive)) Txt.caption(TripWords.passportShort, color: c.warningDeep),
        if (k.companion == true || (t?.attendants.isNotEmpty ?? false))
          Section(
            'Who comes with you',
            child: ListCard(
              children: [
                _tripRow(
                  TripWords.attendants,
                  (t?.attendants.isEmpty ?? true) ? null : t!.attendants.join(', '),
                  'Nobody added yet',
                  () => unawaited(_attendants(k)),
                ),
              ],
            ),
          ),
        Section(
          'Your e-Medical visa',
          child: Stacked([
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in AbVisa.values)
                  ChoiceCapsule(
                    label: v.label,
                    selected: (t?.visa ?? AbVisa.notYet) == v,
                    expand: false,
                    onTap: () => unawaited(_visa(k, v)),
                  ),
              ],
            ),
            if (t?.visaOn != null)
              Txt.caption(
                [
                  '${t!.visa == AbVisa.granted ? 'Granted' : 'Applied'} ${abDay(t.visaOn!)}',
                  if (t.visaUntil != null) 'valid until ${abDay(t.visaUntil!)}',
                ].join(' · '),
                color: c.muted,
              ),
            if ((t?.attendants.isNotEmpty ?? false) || k.companion == true)
              Txt.caption('Who comes with you applies for the e-Medical Attendant visa, with yours.', color: c.muted),
          ], gap: 8),
        ),
        Section(
          'Your flights',
          child: ListCard(
            children: [
              _tripRow(
                TripWords.flyIn,
                [?t?.flyInWords, if (t?.flyInAt case final a?) indiaWhen(a)].join(' · ').ifEmpty,
                'Not added yet',
                () => unawaited(_flight(k, home: false)),
              ),
              _tripRow(
                TripWords.flyHome,
                [?t?.flyHomeWords, if (t?.flyHomeAt case final a?) indiaWhen(a)].join(' · ').ifEmpty,
                'Add it once your doctors say you’re fit to fly',
                () => unawaited(_flight(k, home: true)),
              ),
            ],
          ),
        ),
        if (k.journey.flightBeforeFit) Txt.caption(TripWords.flightBefore, color: c.warningDeep),
        Section(
          TripWords.invitation,
          child: inv == null
              ? const Txt.sub(TripWords.noInvitation, muted: true)
              : PorcelainCard(
                  child: Stacked([
                    Txt.row(TripWords.forNames(inv.forNames)),
                    Txt.sub(inv.words),
                    Txt.caption(
                      'Signed by ${inv.signedName}, ${inv.hospital}'
                      '${inv.signedAt == null ? '' : ', ${abDay(inv.signedAt!.toLocal())}'}',
                      color: c.muted,
                    ),
                    if (t != null && !_same(inv.forNames, [?t.passportName, ...t.attendants]))
                      Txt.caption(
                        'The names have changed since it was signed. Ask your case manager for a new letter.',
                        color: c.warningDeep,
                      ),
                    CapsuleButton(
                      label: PaperWords.shareAsPdf,
                      tone: CapsuleTone.white,
                      onPressed: () => unawaited(_pdf(inv)),
                    ),
                  ], gap: 8),
                ),
        ),
        _refusal(context, _bad),
        offlineLine(),
      ],
    );
  }
}

bool _same(List<String> a, List<String> b) =>
    a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);

extension on String {
  String? get ifEmpty => isEmpty ? null : this;
}

/// The invitation letter as paper, exactly as the hospital signed it.
PaperDoc invitationDoc(AbInvitation i, {DateTime? now}) {
  final made = now ?? clock.now();
  return PaperDoc(
    kind: 'Invitation letter',
    tone: PaperTone.hospital,
    issuer: i.hospital,
    issuerLines: [?i.city],
    reference: i.signedAt == null ? null : 'Signed ${paperDay(i.signedAt!)}',
    about: [('For', i.forNames.join(', '))],
    blocks: [for (final p in i.words.split(RegExp(r'\n\s*\n'))) PaperText(p.trim())],
    sign: PaperSign(
      label: 'Signed for the hospital',
      name: i.signedName,
      lines: [i.hospital],
      at: i.signedAt == null ? null : '${paperWhen(i.signedAt!)} India time',
    ),
    small: const [
      'Written and signed by the hospital. ApneDoctors never changes a word of it.',
      'Apply for the visa on the government’s official portal; this letter goes with your application.',
    ],
    madeAt: made,
    fileName: paperFileName(['invitation', i.hospital], made),
    title: 'Invitation letter from ${i.hospital}',
  );
}

// ------------------------------------------------------------------------------------------------- the check-in

/// One check-in a day once you've landed: okay in one tap; not okay asks what's happening, and crisis words get the
/// numbers first. A check-in that isn't okay goes to your case manager at once (AB-20).
class _CheckIn extends StatefulWidget {
  const _CheckIn({required this.reads, required this.kase, required this.where});
  final _AbReads reads;
  final AbCase kase;

  /// Where they are now, for the numbers (India while they're here, home once home).
  final String where;

  @override
  State<_CheckIn> createState() => _CheckInState();
}

class _CheckInState extends State<_CheckIn> {
  bool _busy = false;
  String? _bad;
  String? _crisis;

  Future<void> _send(bool okay, String? words) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await widget.reads.o.service.checkIn(widget.kase.id, okay: okay, words: words);
    if (!mounted) return;
    if (r.ok) await widget.reads.read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = r.ok ? null : TripWords.refusal(r.word);
      if (r.ok) _crisis = null;
    });
  }

  Future<void> _notOkay() async {
    final got = await _typeIn(context, TripWords.notOkay, TripWords.notOkayLine, [('What’s happening', '')]);
    if (got == null || !mounted) return;
    final w = got.first.trim();
    if (w.isNotEmpty && screenText(w) != null) return setState(() => _crisis = w);
    await _send(false, w.isEmpty ? null : w);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final today = widget.kase.journey.today(clock.now());
    if (_crisis case final words?) {
      final s = screenText(words);
      return Stacked([
        Semantics(liveRegion: true, child: const Txt.row(AbCopy.crisisFirst)),
        LocalHelp(country: widget.where, where: widget.where == 'IN' ? 'India' : countryIn(widget.where)),
        if (s != null) Txt.sub(s.reply, muted: true),
        CapsuleButton(
          label: AbCopy.sendAnyway,
          tone: CapsuleTone.white,
          busy: _busy,
          onPressed: () => unawaited(_send(false, words)),
        ),
      ], gap: 12);
    }
    return PorcelainCard(
      child: Stacked([
        Row(
          children: [
            const IconCircle(glyph: RisoGlyph.check, kind: PorcelainKind.report),
            const SizedBox(width: 12),
            Expanded(
              child: Txt.row(
                today == null
                    ? TripWords.checkIn
                    : (today.okay ? 'You said you’re okay today' : 'You said you’re not okay today'),
              ),
            ),
          ],
        ),
        if (today != null && !today.okay) Txt.sub(TripWords.told, color: c.muted),
        if (today?.words case final w?) Txt.sub('“$w”'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CapsuleButton(
              label: TripWords.okay,
              busy: _busy,
              tone: today?.okay == true ? CapsuleTone.white : CapsuleTone.ink,
              onPressed: today?.okay == true ? null : () => unawaited(_send(true, null)),
            ),
            CapsuleButton(label: TripWords.notOkay, tone: CapsuleTone.white, onPressed: () => unawaited(_notOkay())),
          ],
        ),
        _refusal(context, _bad),
      ], gap: 10),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB12

/// AB12: landing. Who meets you and where you stay, in your case manager's words; "I've landed"; then a check-in a day.
class LiveLanding extends StatefulWidget {
  const LiveLanding({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveLanding> createState() => _LiveLandingState();
}

class _LiveLandingState extends State<LiveLanding> with _AbReads {
  String? _bad;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  Future<void> _landed(AbCase k) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await o.service.landed(k.id);
    if (!mounted) return;
    if (r.ok) await read();
    if (mounted) {
      setState(() {
        _busy = false;
        _bad = r.ok ? null : TripWords.refusal(r.word);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = kase;
    final wait = notYet();
    if (wait != null || k == null || k.agreedPlan == null) {
      return DetailScaffold(
        title: TripWords.landing,
        sections: [wait ?? Txt.sub(TripWords.refusal('not_agreed'), muted: true)],
      );
    }
    final t = k.journey.travel;
    final r = k.requestOf(k.agreedPlan!.quoteId);
    final landed = k.journey.landed;
    return DetailScaffold(
      title: landed ? 'Welcome to ${r?.city ?? 'India'}' : TripWords.landing,
      hero: Txt.sub(
        landed
            ? 'Your phone shows India’s time while you’re here. ${k.manager?.name ?? 'Your case manager'} hears from '
                  'you once a day.'
            : t?.flyInAt == null
            ? 'Add your flight in Visa and papers, so your case manager knows when to meet you.'
            : 'You land ${indiaWhen(t!.flyInAt!)}.',
        muted: true,
      ),
      sections: [
        ListCard(
          children: [
            _tripRow(TripWords.pickup, t?.pickupWords, TripWords.noPickup, null),
            _tripRow(TripWords.stay, t?.stayWords, TripWords.noPickup, null),
            if (landed)
              ListRow(title: TripWords.visitDay, subtitle: TripWords.visitDayLine, onTap: () => to(context, 'AB13')),
          ],
        ),
        if (landed) _CheckIn(reads: this, kase: k, where: 'IN'),
        const LocalHelp(country: 'IN', where: 'India'),
        _refusal(context, _bad),
        offlineLine(),
      ],
      action: landed ? null : dock(TripWords.landed, () => unawaited(_landed(k)), busy: _busy),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB13

/// AB13: in India, the visit day everyone in India has: link your stay with the desk's code, a token from the desk,
/// your medicines, your case manager.
class LiveInIndia extends StatefulWidget {
  const LiveInIndia({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveInIndia> createState() => _LiveInIndiaState();
}

class _LiveInIndiaState extends State<LiveInIndia> with _AbReads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  @override
  Widget build(BuildContext context) {
    final k = kase;
    final wait = notYet();
    final plan = k?.agreedPlan;
    if (wait != null || k == null || plan == null) {
      return DetailScaffold(
        title: TripWords.inIndia,
        sections: [wait ?? Txt.sub(TripWords.refusal('not_agreed'), muted: true)],
      );
    }
    final r = k.requestOf(plan.quoteId);
    return DetailScaffold(
      title: TripWords.inIndia,
      hero: const Txt.sub(
        'The same visit day everyone in India has: your token, your place, your medicines as the doctor writes them.',
        muted: true,
      ),
      sections: [
        if (k.journey.landed) _CheckIn(reads: this, kase: k, where: 'IN'),
        ListCard(
          children: [
            ListRow(
              title: 'Your first day',
              subtitle: '${abDay(plan.firstDay)}, ${istClock(plan.firstTime)} · ${r?.hospital ?? ''}',
              chevron: false,
            ),
            ListRow(
              title: TripWords.linkStay,
              subtitle: 'Your stay, its bill and the papers home',
              onTap: () => to(context, 'Y7-join'),
            ),
            ListRow(
              title: TripWords.tokenDesk,
              subtitle: 'Type the slip’s code to follow your place',
              onTap: () => to(context, 'G19'),
            ),
            ListRow(title: 'Your medicines', subtitle: 'As the doctor writes them', onTap: () => to(context, 'MD1')),
            ListRow(
              title: k.manager?.name ?? 'Your case manager',
              subtitle: 'The trip, the papers, the replies',
              onTap: () => to(context, 'AB5'),
            ),
            ListRow(
              title: TripWords.fit,
              subtitle: k.journey.fit == null ? 'Not written yet' : TripWords.earliest(abDay(k.journey.fit!.earliest)),
              onTap: () => to(context, 'AB14'),
            ),
          ],
        ),
        const LocalHelp(country: 'IN', where: 'India'),
        offlineLine(),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB14

/// AB14: fit to fly. The treating doctor's note as written and the earliest day home; your flight beside it; "I'm home"
/// is yours, asked first.
class LiveFitToFly extends StatefulWidget {
  const LiveFitToFly({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveFitToFly> createState() => _LiveFitToFlyState();
}

class _LiveFitToFlyState extends State<LiveFitToFly> with _AbReads {
  String? _bad;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  Future<void> _home(AbCase k) async {
    if (_busy) return;
    final early = k.journey.fit == null || abIndiaDay(clock.now()).isBefore(k.journey.fit!.earliest);
    if (!await _ask(context, TripWords.imHome, early ? TripWords.homeBeforeFit : TripWords.homeAsk, TripWords.imHome) ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    final r = await o.service.homeAgain(k.id);
    if (!mounted) return;
    if (r.ok) await read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = r.ok ? null : TripWords.refusal(r.word);
    });
    if (r.ok) to(context, 'AB16');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final k = kase;
    final wait = notYet();
    if (wait != null || k == null || k.agreedPlan == null) {
      return DetailScaffold(
        title: TripWords.fit,
        sections: [wait ?? Txt.sub(TripWords.refusal('not_agreed'), muted: true)],
      );
    }
    final f = k.journey.fit;
    final t = k.journey.travel;
    return DetailScaffold(
      title: TripWords.fit,
      hero: Txt.sub(f == null ? TripWords.noFit : TripWords.earliest(abDay(f.earliest)), muted: true),
      sections: [
        if (f != null)
          PorcelainCard(
            child: Stacked([
              Txt.row('${f.signedName}’s note'),
              Txt.sub('“${f.words}”'),
              Txt.caption(
                'As written, ${f.hospital}${f.signedAt == null ? '' : ', ${abDay(f.signedAt!.toLocal())}'}',
                color: c.muted,
              ),
            ], gap: 6),
          ),
        ListCard(
          children: [
            _tripRow(
              TripWords.flyHome,
              [?t?.flyHomeWords, if (t?.flyHomeAt case final a?) indiaWhen(a)].join(' · ').ifEmpty,
              'Not added yet',
              () => to(context, 'AB10'),
            ),
            ListRow(
              title: TripWords.records,
              subtitle: k.journey.records == null ? 'Not signed yet' : 'Signed by ${k.journey.records!.signedName}',
              onTap: () => to(context, 'AB15'),
            ),
          ],
        ),
        if (k.journey.flightBeforeFit) Txt.caption(TripWords.flightBefore, color: c.warningDeep),
        _refusal(context, _bad),
        offlineLine(),
      ],
      action: k.journey.home || !k.journey.landed
          ? null
          : dock(TripWords.imHome, () => unawaited(_home(k)), busy: _busy),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB15

/// AB15: records for home, the treating doctor's pack as signed, as paper for your own doctor.
class LiveRecordsHome extends StatefulWidget {
  const LiveRecordsHome({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveRecordsHome> createState() => _LiveRecordsHomeState();
}

class _LiveRecordsHomeState extends State<LiveRecordsHome> with _AbReads {
  String? _bad;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample), repeat: false);
  }

  Future<void> _share(AbCase k, AbRecords r, {required bool pdf}) async {
    final w = await LiveWorld.read(context)?.save(
      pdf ? SharePdf(recordsHomeDoc(r, forName: LiveWorld.maybeOf(context)?.me.full)) : ShareText(recordsHomeText(r)),
    );
    if (mounted) setState(() => _bad = w);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final k = kase;
    final wait = notYet();
    final r = k?.journey.records;
    if (wait != null || k == null || r == null) {
      return DetailScaffold(
        title: TripWords.records,
        sections: [wait ?? const Txt.sub(TripWords.noRecords, muted: true)],
      );
    }
    return DetailScaffold(
      title: TripWords.records,
      hero: Txt.sub('${TripWords.forHomeDoctor}. Signed by ${r.signedName}, ${r.hospital}.', muted: true),
      sections: [
        Section(TripWords.opNote, child: PorcelainCard(child: Txt.sub(r.opNote))),
        if (r.implants.isNotEmpty)
          Section(
            TripWords.implants,
            child: ListCard(
              children: [for (final i in r.implants) ListRow(title: i.name, subtitle: i.line.ifEmpty, chevron: false)],
            ),
          ),
        if (r.imaging.isNotEmpty)
          Section(
            TripWords.imaging,
            child: ListCard(
              children: [
                for (final i in r.imaging)
                  ListRow(
                    title: i.what,
                    subtitle: i.link,
                    onTap: () => unawaited(LiveWorld.read(context)?.save(OpenLink(Uri.parse(i.link)))),
                  ),
              ],
            ),
          ),
        if (r.medicines.isNotEmpty)
          Section(
            TripWords.medicines,
            child: ListCard(
              children: [
                for (final m in r.medicines)
                  ListRow(title: m.generic, subtitle: [m.how, ?m.days].join(' · '), chevron: false),
              ],
            ),
          ),
        if (r.warnIf.isNotEmpty)
          Section(TripWords.warnIf, child: Stacked([for (final w in r.warnIf) Txt.sub('• $w')], gap: 4)),
        Txt.caption(
          'Every word is the treating doctor’s. ApneDoctors explains none of it: your doctor at home can.',
          color: c.muted,
        ),
        _refusal(context, _bad),
      ],
      action: dock2(
        PaperWords.shareAsPdf,
        () => unawaited(_share(k, r, pdf: true)),
        AbCopy.shareText,
        () => unawaited(_share(k, r, pdf: false)),
      ),
    );
  }
}

/// The pack as paper for the person's own doctor, every word as the treating doctor signed it.
PaperDoc recordsHomeDoc(AbRecords r, {String? forName, DateTime? now}) {
  final made = now ?? clock.now();
  return PaperDoc(
    kind: 'Records for home',
    tone: PaperTone.hospital,
    issuer: r.hospital,
    issuerLines: [?r.city],
    reference: r.signedAt == null ? null : 'Signed ${paperDay(r.signedAt!)}',
    about: [
      if (forName case final n? when n.trim().isNotEmpty) ('For', n.trim()),
      ('Procedure', paperDay(r.procedureOn)),
    ],
    blocks: [
      const PaperHeading('The operation note'),
      for (final p in r.opNote.split(RegExp(r'\n\s*\n'))) PaperText(p.trim()),
      if (r.implants.isNotEmpty) ...[
        const PaperHeading('Implants, as printed on their cards'),
        PaperFields([for (final i in r.implants) (i.name, i.line.isEmpty ? '—' : i.line)]),
      ],
      if (r.medicines.isNotEmpty) ...[
        const PaperHeading('Medicines, by their generic names'),
        PaperMeds([
          for (final m in r.medicines) PaperMed(m.generic, how: [m.how, ?m.days].join(' · ')),
        ]),
      ],
      if (r.imaging.isNotEmpty) ...[
        const PaperHeading('Images, in the hospital’s own viewer'),
        PaperFields([for (final i in r.imaging) (i.what, i.link)]),
      ],
      if (r.warnIf.isNotEmpty) ...[const PaperHeading('Come back straight away if'), PaperBullets(r.warnIf)],
    ],
    sign: PaperSign(
      label: 'Signed by the treating doctor',
      name: r.signedName,
      lines: [r.hospital],
      at: r.signedAt == null ? null : '${paperWhen(r.signedAt!)} India time',
    ),
    small: const ['Every word is the treating doctor’s. ApneDoctors writes and explains none of it.'],
    madeAt: made,
    fileName: paperFileName(['records for home', r.hospital], made),
    title: 'Records for home from ${r.hospital}',
  );
}

String recordsHomeText(AbRecords r) => [
  'Records for home from ${r.hospital}, signed by ${r.signedName}.',
  'Procedure: ${abDay(r.procedureOn)}',
  'The operation note: ${r.opNote}',
  for (final i in r.implants) 'Implant: ${i.name}${i.line.isEmpty ? '' : ' (${i.line})'}',
  for (final m in r.medicines) 'Medicine: ${m.generic}, ${[m.how, ?m.days].join(', ')}',
  for (final i in r.imaging) 'Image: ${i.what}, ${i.link}',
  if (r.warnIf.isNotEmpty) 'Come back straight away if: ${r.warnIf.join('; ')}',
].join('\n');

// ------------------------------------------------------------------------------------------------------------ AB16

/// AB16: home again. Your own emergency numbers first, day N since the procedure, the follow-ups the hospital dated
/// (done by you), today's check-in, and the pack for your doctor at home.
class LiveHomeAgain extends StatefulWidget {
  const LiveHomeAgain({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveHomeAgain> createState() => _LiveHomeAgainState();
}

class _LiveHomeAgainState extends State<LiveHomeAgain> with _AbReads {
  String? _bad;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  Future<void> _done(AbFollowup f) async {
    final w = await change(() => o.service.followupDone(f.id, done: !f.done));
    if (mounted) setState(() => _bad = w);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final k = kase;
    final where = home?.home ?? 'US';
    final wait = notYet();
    final sections = <Widget>[LocalHelp(country: where, where: countryIn(where))];
    String greeting = TripWords.home;
    if (wait != null || k == null || k.agreedPlan == null) {
      sections.add(wait ?? Txt.sub(TripWords.refusal('not_agreed'), muted: true));
    } else {
      final j = k.journey;
      final procedure = j.records?.procedureOn ?? k.agreedPlan!.firstDay;
      if (!abIndiaDay(now).isBefore(procedure)) greeting = TripWords.dayN(daysSince(procedure, now));
      sections.addAll([
        if (j.landed) _CheckIn(reads: this, kase: k, where: j.home ? where : 'IN'),
        Section(
          TripWords.followups,
          child: j.followups.isEmpty
              ? const Txt.sub(TripWords.noFollowups, muted: true)
              : Stacked([
                  ListCard(
                    children: [
                      for (final f in j.followups)
                        ListRow(
                          title: f.words,
                          subtitle: '${f.kind.label} · ${abDay(f.dueOn)}',
                          below: f.done
                              ? const StatePill(TripWords.done, tone: Tone.done)
                              : const StatePill(TripWords.markDone, tone: Tone.waiting),
                          chevron: false,
                          onTap: () => unawaited(_done(f)),
                        ),
                    ],
                  ),
                  if (j.followups.any((f) => f.kind == AbFollowupKind.video))
                    Txt.caption(TripWords.video, color: c.muted),
                ], gap: 10),
        ),
        ListCard(
          children: [
            ListRow(
              title: TripWords.records,
              subtitle: j.records == null ? 'Not signed yet' : TripWords.yourDoctor,
              onTap: () => to(context, 'AB15'),
            ),
            ListRow(
              title: 'Something feels wrong?',
              subtitle:
                  'Tell ${k.manager?.name ?? 'your case manager'}; the treating team sees your check-ins. An emergency: call first.',
              onTap: () => to(context, 'AB5'),
            ),
          ],
        ),
        if (j.records?.warnIf case final w? when w.isNotEmpty)
          Section(TripWords.warnIf, child: Stacked([for (final x in w) Txt.sub('• $x')], gap: 4)),
        _refusal(context, _bad),
      ]);
    }
    sections.add(offlineLine());
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Txt.caption('${abDay(now).split(' ').take(3).join(' ')} · ${countryName(where)}', color: c.muted),
      greeting: greeting,
      bar: abroadBar(context, 0, manager: k?.manager?.name),
      sections: sections,
    );
  }
}
