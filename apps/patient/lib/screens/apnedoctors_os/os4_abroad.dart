// ApneDoctors OS, the international desk (plan deep 18's hospital side; `20261227160000_abroad_care`): the cases people
// who live abroad send this hospital, each with only the files they ticked for it; a quote written line by line with
// every date, time and night, what's not included, the complication rule and how long it holds, both of ApneDoctors'
// fees stamped on it when it goes (the same for every hospital); a newer version never changes a chosen one; the plan a
// doctor signs once they chose the quote; the care pass typed at the desk. Its admin, doctors, billing and insurance desk
// open it; every open of a case or a file is kept in that person's Who looked.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/abroad/abroad.dart';
import '../../features/apnedoctors_os/apnedoctors_os.dart' show OsModule;
import '../../features/partners/bloodbank.dart' show readBagDate;
import '../../features/partners/orders.dart' show rupees;
import '../atlas.dart';
import '../kit.dart';
import '../patient/p5_abroad.dart' show abroadLineIsClean;
import '../patient/p5_abroad_live.dart' show QuotePaper, AbSum, indiaWhen;
import 'os_kit.dart';

part 'os4_abroad_trip.dart';

const _part = 'From abroad';

ScreenEntry _e(String id, String name, WidgetBuilder b) => osEntry(_part, id, name, b);

final List<ScreenEntry> osAbroadScreens = [
  _e('OS27', 'From abroad', (c) => DeskAbroadPage(sample: LiveAbroad.sample())),
  _e('OS27-one', 'A case from abroad', (c) => DeskCasePage(sample: LiveAbroad.sample(deskFirst: true))),
  _e(
    'OS27-quote',
    'Write a quote',
    (c) => DeskQuotePage(sample: LiveAbroad.sample(stage: AbStage.asked, deskFirst: true)),
  ),
  _e(
    'OS27-plan',
    'Sign the plan',
    (c) => DeskPlanPage(sample: LiveAbroad.sample(stage: AbStage.chosen, deskFirst: true)),
  ),
  _e('OS27-pass', 'A care pass at the desk', (c) => DeskPassPage(sample: LiveAbroad.sample(stage: AbStage.going))),
  _e(
    'OS27-trip',
    'Their trip, at the desk',
    (c) => DeskCasePage(sample: LiveAbroad.sample(stage: AbStage.inIndia, deskFirst: true)),
  ),
];

LiveAbroad _abOf(BuildContext context, LiveAbroad? sample) =>
    LiveWorld.maybeOf(context)?.abroad ?? sample ?? LiveAbroad.sample();

/// The hospital open in the real app, else the sample hospital.
String _org(BuildContext context) => LiveWorld.read(context)?.pro?.partners.org ?? 'o-sabarmati';

abstract final class DeskCopy {
  static const title = 'From abroad';
  static String get hero => OsModule.international.line;
  static const settings = 'What you take';
  static const takes = 'Take cases from abroad';
  static const accredited = 'Accredited by, as you state it';
  static const accreditedLine = 'Shown to people as your own statement. ApneDoctors doesn’t certify it.';
  static const replyIn = 'You reply within';
  static const everyTreatment = 'Every treatment';
  static const feesNotSet = 'ApneDoctors’ fees aren’t set yet, so quotes can’t go. The team sets them.';
  static const feesWhat =
      'When a quote goes, ApneDoctors’ two fees are stamped on it: the case manager fee the person '
      'pays us, and the share of your package you pay us. The same for every hospital, written on every quote.';
  static const waiting = 'Waiting for your quote';
  static const quoted = 'Quoted';
  static const chosen = 'They chose your quote';
  static const none = 'No case from abroad yet. People find you by the cities they choose, then by name.';
  static const lookUp = 'Look up a care pass';
  static String late(DeskRow r) => 'Past your reply time';
  static String due(DateTime d) => 'Reply by ${abDay(d.toLocal())}';

  static const theirWords = 'What they’re coming for, in their words';
  static const files = 'The files they sent you';
  static const noFiles = 'They sent no files. Ask through your quote’s words what you need to see.';
  static const filesLine = 'Every open is kept in their Who looked.';
  static const quotes = 'Your quotes';
  static const draft = 'Draft, not sent';
  static const writeQuote = 'Write a quote';
  static const editDraft = 'Finish the draft';
  static const newVersion = 'Write a new version';
  static const decline = 'We can’t take this';
  static const declineLine = 'Say why, in a line. They read your words.';
  static const declineHint = 'We don’t do this procedure for people from abroad yet';
  static const signPlan = 'Sign the plan';
  static const planWaiting = 'Your plan waits for their yes';
  static const planYes = 'They said yes to your plan';
  static const planNo = 'They said no to your plan. You can sign another.';
  static String age(int? a) => a == null ? '' : ', $a';

  static const quoteTitle = 'Write a quote';
  static const quoteLine = 'Every part complete: the doctor, the dates and times, the nights, each line and its price.';
  static const doctor = 'The doctor who examined their files';
  static const reg = 'Their registration, as printed';
  static const packageWords = 'The package, in your words (optional)';
  static const firstDay = 'Their first day (25/01/2027)';
  static const firstTime = 'At (10:30, India time)';
  static const nightsHospital = 'Nights in hospital';
  static const nightsCity = 'Nights in the city, the stay included';
  static const implant = 'Implant or device, as named (optional)';
  static const notIncluded = 'Not included, in your words';
  static const complication = 'If there’s a complication, your written rule';
  static const validUntil = 'It holds until (28/02/2027)';
  static const lines = 'The lines';
  static const linesLine = 'Each thing and its price in rupees. A line not included is written as what it would cost.';
  static const lineWhat = 'What it is';
  static const linePrice = '₹';
  static const included = 'Included in the package';
  static const addLine = 'Add a line';
  static const removeLine = 'Take this line off';
  static const saveDraft = 'Save the draft';
  static const send = 'Send it to them';
  static const sendAsk = 'Send this quote?';
  static const sendLine =
      'ApneDoctors’ fees are stamped on it as it goes, and it can’t change after. Saving again starts '
      'the next version; a quote they chose stays chosen until they choose the new one.';
  static const saved = 'Saved. It goes only when you send it.';
  static String dirty(String w) => 'A quote can’t promise an outcome or a saving. Take out “$w”.';
  static const needDays = 'Type the days as 25/01/2027 and the time as 10:30.';
  static const needNights = 'Type the nights as numbers: the city’s include the hospital’s.';
  static const needLine = 'Each line needs what it is and its price.';

  static const planTitle = 'Sign the plan';
  static const planLine =
      'Written after you’ve read their files: what you’ll do, and what could change once you examine '
      'them. They say yes or no on their phone.';
  static const planWords = 'The plan, in your words';
  static const mayChange = 'What could change after you examine them';
  static const signedName = 'Signed by (your name)';
  static const sign = 'Sign it';
  static const signAsk = 'Sign this plan?';
  static const signLine = 'They read it as you signed it, with what differs from the quote, and say yes or no.';

  static const passTitle = 'A care pass';
  static const passLine = 'Type the code they show you. It opens only plans agreed at your hospital.';
  static const passHint = 'The six letters';
  static const look = 'Look it up';
}

/// Reads the desk (`desk_abroad`) once a page opens and every 30 s, keeping the last good read.
mixin _DeskReads<T extends StatefulWidget> on State<T> {
  LiveAbroad? _o;
  LiveAbroad get o => _o!;
  late String org;
  bool get started => _o != null;
  String? failed;
  bool busy = false;
  String? bad;
  Timer? _tick;

  void startDesk(LiveAbroad s) {
    _o = s;
    org = _org(context);
    unawaited(read());
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(read()));
  }

  Future<void> read() async {
    final r = await o.service.desk(org);
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) o.desk = got;
      failed = r.ok ? null : r.word;
    });
  }

  Future<bool> act(Future<MAnswer<Object?>> Function() f) async {
    if (busy) return false;
    setState(() {
      busy = true;
      bad = null;
    });
    final r = await f();
    if (!mounted) return false;
    setState(() {
      busy = false;
      bad = r.ok ? null : AbroadWords.refusal(r.word);
    });
    if (r.ok) await read();
    return r.ok;
  }

  Widget? notYet() {
    if (o.desk != null) return null;
    if (failed == null) return const Skeleton(child: SkeletonBlock(height: 170));
    if (failed != 'failed') return Txt.sub(AbroadWords.refusal(failed), muted: true);
    return Stacked([
      const Txt.sub(OsWords.notRead, muted: true),
      CapsuleButton(label: OsWords.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(read())),
    ]);
  }

  Widget refusal() {
    final w = bad;
    if (w == null) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(bottom: 10), child: Txt.sub(w));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

// ------------------------------------------------------------------------------------------------------------ OS27

/// OS27: what the hospital takes from abroad, and the cases sent to it, waiting for a quote first.
class DeskAbroadPage extends StatefulWidget {
  const DeskAbroadPage({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<DeskAbroadPage> createState() => _DeskAbroadPageState();
}

class _DeskAbroadPageState extends State<DeskAbroadPage> with _DeskReads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startDesk(_abOf(context, widget.sample));
  }

  Future<void> _set(DeskAbroad d, {bool? takes, List<String>? acc, int? hours, List<AbTreatment>? treatments}) => act(
    () => o.service.deskSet(
      org,
      takes: takes ?? d.takesCases,
      accreditations: acc ?? d.accreditations,
      treatments: treatments ?? d.treatments,
      replyHours: hours ?? d.replyHours,
    ),
  );

  Future<void> _treatments(DeskAbroad d) async {
    final picked = await showPorcelainSheet<List<AbTreatment>>(
      context,
      title: 'What you quote for',
      builder: (c) => _TreatmentPick(initial: d.treatments),
    );
    if (picked != null && mounted) await _set(d, treatments: picked);
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final d = o.desk;
    final wait = notYet();
    if (wait != null || d == null) {
      return DetailScaffold(title: DeskCopy.title, hero: Txt.sub(DeskCopy.hero, muted: true), sections: [?wait]);
    }
    final waiting = [
      for (final r in d.requests)
        if (r.status == AbAsk.asked) r,
    ];
    final quoted = [
      for (final r in d.requests)
        if (r.status == AbAsk.quoted) r,
    ];
    final chosen = [
      for (final r in d.requests)
        if (r.status == AbAsk.chosen) r,
    ];
    Widget rows(String label, List<DeskRow> rs) => Section(
      label,
      child: ListCard(
        children: [
          for (final r in rs)
            ListRow(
              leading: OsCircle(r.late ? RisoGlyph.bell : RisoGlyph.records),
              title: '${r.firstName ?? 'Someone'} · ${countryName(r.country)}',
              subtitle: [
                r.treatment.label,
                if (r.status == AbAsk.asked && r.dueAt != null) r.late ? DeskCopy.late(r) : DeskCopy.due(r.dueAt!),
                if (r.planAnswer == 'yes') DeskCopy.planYes,
              ].join(' · '),
              onTap: () {
                o.deskOpen = r.id;
                to(context, 'OS27-one');
              },
            ),
        ],
      ),
    );
    return DetailScaffold(
      title: DeskCopy.title,
      hero: Txt.sub(DeskCopy.hero, muted: true),
      sections: [
        if (!d.feesSet) const Txt.sub(DeskCopy.feesNotSet, muted: true),
        if (d.requests.isEmpty) const Txt.sub(DeskCopy.none, muted: true),
        if (waiting.isNotEmpty) rows(DeskCopy.waiting, waiting),
        if (chosen.isNotEmpty) rows(DeskCopy.chosen, chosen),
        if (quoted.isNotEmpty) rows(DeskCopy.quoted, quoted),
        ListRow(
          leading: const OsCircle(RisoGlyph.idcard),
          title: DeskCopy.lookUp,
          onTap: () => to(context, 'OS27-pass'),
        ),
        Section(
          DeskCopy.settings,
          child: Stacked([
            ToggleRow(
              DeskCopy.takes,
              on: d.takesCases,
              onChanged: d.admin ? (v) => unawaited(_set(d, takes: v)) : null,
            ),
            Txt.caption(DeskCopy.accredited),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in const ['NABH', 'JCI'])
                  ChoiceCapsule(
                    label: a,
                    selected: d.accreditations.contains(a),
                    expand: false,
                    onTap: d.admin
                        ? () => unawaited(
                            _set(
                              d,
                              acc: d.accreditations.contains(a)
                                  ? [
                                      for (final x in d.accreditations)
                                        if (x != a) x,
                                    ]
                                  : [...d.accreditations, a],
                            ),
                          )
                        : null,
                  ),
              ],
            ),
            const Txt.caption(DeskCopy.accreditedLine),
            Txt.caption(DeskCopy.replyIn),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final h in const [24, 48, 72, 96])
                  ChoiceCapsule(
                    label: '$h hours',
                    selected: d.replyHours == h,
                    expand: false,
                    onTap: d.admin ? () => unawaited(_set(d, hours: h)) : null,
                  ),
              ],
            ),
            ListRow(
              title: 'What you quote for',
              subtitle: d.treatments.isEmpty ? DeskCopy.everyTreatment : d.treatments.map((t) => t.label).join(', '),
              onTap: d.admin ? () => unawaited(_treatments(d)) : null,
              chevron: d.admin,
            ),
            const Txt.caption(DeskCopy.feesWhat),
            if (!d.admin) Txt.caption(AbroadWords.refusal('admin_only')),
          ], gap: 8),
        ),
        refusal(),
        if (failed != null) const Txt.caption(OsWords.offline),
        Txt.caption('As of ${abDay(now)}'),
      ],
    );
  }
}

class _TreatmentPick extends StatefulWidget {
  const _TreatmentPick({required this.initial});
  final List<AbTreatment> initial;

  @override
  State<_TreatmentPick> createState() => _TreatmentPickState();
}

class _TreatmentPickState extends State<_TreatmentPick> {
  late final _on = {...widget.initial};

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.sub('None picked is every treatment.', muted: true),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in AbTreatment.values)
          ChoiceCapsule(
            label: t.label,
            selected: _on.contains(t),
            expand: false,
            onTap: () => setState(() => _on.contains(t) ? _on.remove(t) : _on.add(t)),
          ),
      ],
    ),
    CapsuleButton(label: 'Save', expand: true, onPressed: () => Navigator.of(context).pop([..._on])),
  ], gap: 10);
}

// -------------------------------------------------------------------------------------------------------- OS27-one

/// One case: what they're coming for in their words, only the files sent here, your quotes and the plan.
class DeskCasePage extends StatefulWidget {
  const DeskCasePage({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<DeskCasePage> createState() => _DeskCasePageState();
}

class _DeskCasePageState extends State<DeskCasePage> with _DeskReads {
  String? _readFailed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startDesk(_abOf(context, widget.sample));
    unawaited(_one());
  }

  Future<void> _one() async {
    final id =
        o.deskOpen ?? o.desk?.requests.firstOrNull?.id ?? (await o.service.desk(org)).value?.requests.firstOrNull?.id;
    if (id == null || !mounted) return;
    o.deskOpen = id;
    final r = await o.service.deskRequest(org, id);
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) o.deskKept = got;
      _readFailed = r.ok ? null : r.word;
    });
  }

  Future<void> _open(AbFile f) async {
    final r = await o.service.fileLink(f.id);
    if (!mounted) return;
    if (r.value case final link?) {
      await LiveWorld.read(context)?.save(OpenLink(Uri.parse(link)));
    } else {
      setState(() => bad = AbroadWords.refusal(r.word));
    }
  }

  Future<void> _decline(DeskRequest r) async {
    final w = await osWords(context, DeskCopy.decline, DeskCopy.declineLine, DeskCopy.declineHint, DeskCopy.decline);
    if (w == null || !mounted) return;
    if (await act(() => o.service.decline(org, r.id, w))) {
      if (mounted) back(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final r = o.deskKept?.id == o.deskOpen ? o.deskKept : null;
    if (r == null) {
      return DetailScaffold(
        title: 'A case from abroad',
        sections: [
          if (_readFailed == null)
            const Skeleton(child: SkeletonBlock(height: 170))
          else
            Txt.sub(_readFailed == 'failed' ? OsWords.notRead : AbroadWords.refusal(_readFailed), muted: true),
        ],
      );
    }
    final draft = r.draft;
    final mayWrite = r.status.open;
    return DetailScaffold(
      title: '${r.fullName ?? r.firstName ?? 'Someone'}${DeskCopy.age(r.age)}',
      hero: Txt.sub('${countryName(r.country)} · ${r.treatment.label}', muted: true),
      sections: [
        Section(
          DeskCopy.theirWords,
          child: PorcelainCard(
            child: Stacked([
              Txt.sub('“${r.words}”'),
              if (r.cities.isNotEmpty)
                Txt.caption('Cities: ${r.cities.map((m) => m.label).join(', ')}', color: c.muted),
              if (r.fromDate != null)
                Txt.caption(
                  r.toDate == null ? 'From ${abDay(r.fromDate!)}' : '${abDay(r.fromDate!)} to ${abDay(r.toDate!)}',
                  color: c.muted,
                ),
              if (r.companion == true) Txt.caption('Someone comes with them', color: c.muted),
            ], gap: 6),
          ),
        ),
        Section(
          DeskCopy.files,
          child: Stacked([
            if (r.files.isEmpty) const Txt.sub(DeskCopy.noFiles, muted: true),
            if (r.files.isNotEmpty)
              ListCard(
                children: [
                  for (final f in r.files)
                    ListRow(
                      leading: const OsCircle(RisoGlyph.records),
                      title: f.name,
                      subtitle: f.kind.label,
                      onTap: () => unawaited(_open(f)),
                    ),
                ],
              ),
            if (r.files.isNotEmpty) const Txt.caption(DeskCopy.filesLine),
          ], gap: 8),
        ),
        Section(
          DeskCopy.quotes,
          child: Stacked([
            for (final q in r.quotes.reversed)
              ListRow(
                leading: OsCircle(q.status == AbQuoteStatus.chosen ? RisoGlyph.check : RisoGlyph.rupee),
                title: 'Version ${q.version} · ${rupees(q.packagePaise)}',
                subtitle: switch (q.status) {
                  AbQuoteStatus.draft => DeskCopy.draft,
                  AbQuoteStatus.sent => 'Sent ${q.sentAt == null ? '' : abDay(q.sentAt!.toLocal())}',
                  AbQuoteStatus.chosen => 'They chose this one',
                  AbQuoteStatus.superseded => 'Replaced by a newer version',
                },
                chevron: false,
              ),
            if (r.lastSent case final q?) QuotePaper(quote: q, hospital: 'Your quote, as they read it'),
          ], gap: 8),
        ),
        if (r.plan case final p?)
          ListRow(
            leading: const OsCircle(RisoGlyph.records),
            title: p.answer == null ? DeskCopy.planWaiting : (p.answer == 'yes' ? DeskCopy.planYes : DeskCopy.planNo),
            subtitle: '${p.signedName} · ${abDay(p.firstDay)}${p.code == null ? '' : ' · pass ${p.code}'}',
            chevron: false,
          ),
        if (r.agreed) _DeskTrip(reads: this, request: r, onChanged: _one),
        refusal(),
        if (mayWrite && !r.agreed)
          CapsuleButton(
            label: DeskCopy.decline,
            tone: CapsuleTone.white,
            onPressed: busy ? null : () => unawaited(_decline(r)),
          ),
      ],
      action: !mayWrite || r.agreed
          ? null
          : r.chosen != null && (r.plan == null || r.plan!.answer == 'no') && o.desk?.maySign != false
          ? dock2(
              DeskCopy.signPlan,
              () => to(context, 'OS27-plan'),
              DeskCopy.newVersion,
              () => to(context, 'OS27-quote'),
            )
          : dock(
              draft != null ? DeskCopy.editDraft : (r.lastSent == null ? DeskCopy.writeQuote : DeskCopy.newVersion),
              () => to(context, 'OS27-quote'),
            ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------ OS27-quote

class _LineEdit {
  _LineEdit({String what = '', String price = '', this.included = true})
    : what = TextEditingController(text: what),
      price = TextEditingController(text: price);
  final TextEditingController what;
  final TextEditingController price;
  bool included;
  void dispose() {
    what.dispose();
    price.dispose();
  }
}

String _dd(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _p(int paise) => paise % 100 == 0 ? '${paise ~/ 100}' : (paise / 100).toStringAsFixed(2);

/// OS27-quote: the quote, every part complete; saved as a draft, sent with ApneDoctors' fees stamped on it.
class DeskQuotePage extends StatefulWidget {
  const DeskQuotePage({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<DeskQuotePage> createState() => _DeskQuotePageState();
}

class _DeskQuotePageState extends State<DeskQuotePage> with _DeskReads {
  final _f = {
    for (final k in const ['doctor', 'reg', 'package', 'day', 'time', 'nh', 'nc', 'implant', 'not', 'comp', 'until'])
      k: TextEditingController(),
  };
  final _lines = <_LineEdit>[];
  bool _filled = false;
  String? _note;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startDesk(_abOf(context, widget.sample));
    unawaited(_load());
  }

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final id = o.deskOpen ?? (await o.service.desk(org)).value?.requests.firstOrNull?.id;
    if (id == null || !mounted) return;
    o.deskOpen = id;
    final r = (await o.service.deskRequest(org, id)).value;
    if (!mounted) return;
    if (r != null) o.deskKept = r;
    final from = r?.draft ?? r?.lastSent;
    setState(() {
      _filled = true;
      if (from != null) {
        _f['doctor']!.text = from.doctorName;
        _f['reg']!.text = from.doctorReg;
        _f['package']!.text = from.packageWords ?? '';
        _f['day']!.text = _dd(from.firstDay);
        _f['time']!.text = from.firstTime;
        _f['nh']!.text = '${from.nightsHospital}';
        _f['nc']!.text = '${from.nightsCity}';
        _f['implant']!.text = from.implant ?? '';
        _f['not']!.text = from.notIncluded;
        _f['comp']!.text = from.complicationRule;
        _f['until']!.text = _dd(from.validUntil);
        _lines.addAll([for (final l in from.lines) _LineEdit(what: l.what, price: _p(l.paise), included: l.included)]);
      }
      if (_lines.isEmpty) _lines.add(_LineEdit());
    });
  }

  /// What was typed, as a quote and its lines; the words of what's wrong when it isn't one yet.
  ({AbQuoteDraft? quote, List<AbQuoteLine> lines, String? wrong}) _read() {
    String t(String k) => _f[k]!.text.trim();
    final day = osDate(t('day'));
    final until = osDate(t('until'));
    final time = t('time').replaceAll('.', ':');
    final hhmm = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(time);
    if (day == null || until == null || hhmm == null) return (quote: null, lines: const [], wrong: DeskCopy.needDays);
    final nh = osInt(t('nh'));
    final nc = osInt(t('nc'));
    if (nh == null || nc == null || nc < 1 || nc < nh) {
      return (quote: null, lines: const [], wrong: DeskCopy.needNights);
    }
    final lines = <AbQuoteLine>[];
    for (final l in _lines) {
      final what = l.what.text.trim();
      final price = osPaise(l.price.text);
      if (what.isEmpty && l.price.text.trim().isEmpty) continue;
      if (what.length < 2 || price == null) return (quote: null, lines: const [], wrong: DeskCopy.needLine);
      lines.add(AbQuoteLine(what: what, paise: price, included: l.included));
    }
    for (final w in [t('package'), t('not'), t('comp'), for (final l in lines) l.what]) {
      if (!abroadLineIsClean(w)) {
        final m = RegExp(
          r'save\s+\d+\s*%|best\s+(surgeon|doctor|hospital)|guarantee\w*|cheapest|100\s*%\s*success|promise\w*',
          caseSensitive: false,
        ).firstMatch(w);
        return (quote: null, lines: const [], wrong: DeskCopy.dirty(m?.group(0) ?? w));
      }
    }
    final pad = '${hhmm.group(1)!.padLeft(2, '0')}:${hhmm.group(2)}';
    return (
      quote: AbQuoteDraft(
        doctorName: t('doctor'),
        doctorReg: t('reg'),
        packageWords: t('package').isEmpty ? null : t('package'),
        firstDay: DateTime.utc(day.year, day.month, day.day),
        firstTime: pad,
        nightsHospital: nh,
        nightsCity: nc,
        implant: t('implant').isEmpty ? null : t('implant'),
        notIncluded: t('not'),
        complicationRule: t('comp'),
        validUntil: DateTime.utc(until.year, until.month, until.day),
      ),
      lines: lines,
      wrong: null,
    );
  }

  Future<String?> _save() async {
    final got = _read();
    if (got.wrong != null) {
      setState(() => bad = got.wrong);
      return null;
    }
    final id = o.deskOpen;
    if (id == null) return null;
    String? saved;
    final ok = await act(() async {
      final r = await o.service.quoteSave(org, id, got.quote!, got.lines);
      saved = r.value;
      return r;
    });
    if (!ok || !mounted) return null;
    setState(() => _note = DeskCopy.saved);
    return saved;
  }

  Future<void> _send() async {
    if (!await osAsk(context, DeskCopy.sendAsk, DeskCopy.sendLine, DeskCopy.send) || !mounted) return;
    final q = await _save();
    if (q == null || !mounted) return;
    if (await act(() => o.service.quoteSend(org, q))) {
      final r = await o.service.deskRequest(org, o.deskOpen!);
      if (r.value case final got?) o.deskKept = got;
      if (mounted) back(context);
    }
  }

  Widget _field(String k, String label, {bool long = false, bool number = false}) => Stacked([
    Txt.row(label),
    PzInput(
      controller: _f[k],
      lines: long ? 3 : 1,
      keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
    ),
  ], gap: 6);

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    if (!_filled) {
      return const DetailScaffold(
        title: DeskCopy.quoteTitle,
        sections: [Skeleton(child: SkeletonBlock(height: 240))],
      );
    }
    final total = [
      for (final l in _lines)
        if (l.included) osPaise(l.price.text) ?? 0,
    ].fold(0, (a, b) => a + b);
    return DetailScaffold(
      title: DeskCopy.quoteTitle,
      hero: const Txt.sub(DeskCopy.quoteLine, muted: true),
      sections: [
        _field('doctor', DeskCopy.doctor),
        const SizedBox(height: 12),
        _field('reg', DeskCopy.reg),
        const SizedBox(height: 12),
        _field('package', DeskCopy.packageWords, long: true),
        const SizedBox(height: 12),
        _field('day', DeskCopy.firstDay),
        const SizedBox(height: 12),
        _field('time', DeskCopy.firstTime),
        const SizedBox(height: 12),
        _field('nh', DeskCopy.nightsHospital, number: true),
        const SizedBox(height: 12),
        _field('nc', DeskCopy.nightsCity, number: true),
        const SizedBox(height: 12),
        _field('implant', DeskCopy.implant),
        Section(
          DeskCopy.lines,
          child: Stacked([
            Txt.caption(DeskCopy.linesLine, color: c.muted),
            for (final l in _lines)
              PorcelainCard(
                child: Stacked([
                  PzInput(controller: l.what, hint: DeskCopy.lineWhat, onChanged: (_) => setState(() {})),
                  PzInput(
                    controller: l.price,
                    hint: DeskCopy.linePrice,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                  ToggleRow(DeskCopy.included, on: l.included, onChanged: (v) => setState(() => l.included = v)),
                  if (_lines.length > 1)
                    TextLink(
                      label: DeskCopy.removeLine,
                      onPressed: () => setState(() {
                        _lines.remove(l);
                        l.dispose();
                      }),
                    ),
                ], gap: 8),
              ),
            if (_lines.length < 40)
              CapsuleButton(
                label: DeskCopy.addLine,
                tone: CapsuleTone.white,
                onPressed: () => setState(() => _lines.add(_LineEdit())),
              ),
            AbSum('The package', total, strong: true),
          ], gap: 10),
        ),
        _field('not', DeskCopy.notIncluded, long: true),
        const SizedBox(height: 12),
        _field('comp', DeskCopy.complication, long: true),
        const SizedBox(height: 12),
        _field('until', DeskCopy.validUntil),
        const SizedBox(height: 12),
        Txt.caption(DeskCopy.feesWhat, color: c.muted),
        if (o.desk?.feesSet == false) Txt.caption(DeskCopy.feesNotSet, color: c.muted),
        if (_note case final n?) Txt.caption(n, color: c.muted),
      ],
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          refusal(),
          dock2(
            DeskCopy.send,
            busy ? null : () => unawaited(_send()),
            DeskCopy.saveDraft,
            busy ? null : () => unawaited(_save()),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------- OS27-plan

/// OS27-plan: the plan a doctor signs once they chose the quote; they say yes or no on their phone.
class DeskPlanPage extends StatefulWidget {
  const DeskPlanPage({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<DeskPlanPage> createState() => _DeskPlanPageState();
}

class _DeskPlanPageState extends State<DeskPlanPage> with _DeskReads {
  final _words = TextEditingController();
  final _may = TextEditingController();
  final _day = TextEditingController();
  final _time = TextEditingController();
  final _nh = TextEditingController();
  final _nc = TextEditingController();
  final _name = TextEditingController();
  AbQuote? _quote;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startDesk(_abOf(context, widget.sample));
    unawaited(_load());
  }

  @override
  void dispose() {
    for (final c in [_words, _may, _day, _time, _nh, _nc, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final id = o.deskOpen ?? (await o.service.desk(org)).value?.requests.firstOrNull?.id;
    if (id == null || !mounted) return;
    o.deskOpen = id;
    final r = (await o.service.deskRequest(org, id)).value;
    if (!mounted || r == null) return;
    o.deskKept = r;
    final q = r.chosen;
    setState(() {
      _quote = q;
      if (q != null) {
        _day.text = _dd(q.firstDay);
        _time.text = q.firstTime;
        _nh.text = '${q.nightsHospital}';
        _nc.text = '${q.nightsCity}';
        _name.text = q.doctorName;
      }
    });
  }

  Future<void> _sign() async {
    final q = _quote;
    if (q == null) return setState(() => bad = AbroadWords.refusal('not_chosen'));
    final day = osDate(_day.text);
    final hhmm = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(_time.text.trim().replaceAll('.', ':'));
    final nh = osInt(_nh.text);
    final nc = osInt(_nc.text);
    if (day == null || hhmm == null) return setState(() => bad = DeskCopy.needDays);
    if (nh == null || nc == null || nc < 1 || nc < nh) return setState(() => bad = DeskCopy.needNights);
    for (final w in [_words.text, _may.text]) {
      if (!abroadLineIsClean(w)) return setState(() => bad = DeskCopy.dirty('promise'));
    }
    if (!await osAsk(context, DeskCopy.signAsk, DeskCopy.signLine, DeskCopy.sign) || !mounted) return;
    final plan = AbPlanDraft(
      words: _words.text.trim(),
      mayChange: _may.text.trim(),
      firstDay: DateTime.utc(day.year, day.month, day.day),
      firstTime: '${hhmm.group(1)!.padLeft(2, '0')}:${hhmm.group(2)}',
      nightsHospital: nh,
      nightsCity: nc,
      signedName: _name.text.trim(),
    );
    if (await act(() => o.service.planSign(org, q.id, plan))) {
      if (mounted) back(context);
    }
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: DeskCopy.planTitle,
    hero: const Txt.sub(DeskCopy.planLine, muted: true),
    sections: [
      if (_quote == null) const Txt.sub(DeskCopy.waiting, muted: true),
      for (final (c, label, long, number) in [
        (_words, DeskCopy.planWords, true, false),
        (_may, DeskCopy.mayChange, true, false),
        (_day, DeskCopy.firstDay, false, false),
        (_time, DeskCopy.firstTime, false, false),
        (_nh, DeskCopy.nightsHospital, false, true),
        (_nc, DeskCopy.nightsCity, false, true),
        (_name, DeskCopy.signedName, false, false),
      ]) ...[
        Txt.row(label),
        const SizedBox(height: 6),
        PzInput(
          controller: c,
          lines: long ? 4 : 1,
          keyboardType: number ? const TextInputType.numberWithOptions() : null,
        ),
        const SizedBox(height: 12),
      ],
    ],
    action: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        refusal(),
        dock(DeskCopy.sign, busy ? null : () => unawaited(_sign()), busy: busy),
      ],
    ),
  );
}

// ------------------------------------------------------------------------------------------------------- OS27-pass

/// OS27-pass: the care pass, typed at the desk: their whole name, the plan agreed and the quote it came from.
class DeskPassPage extends StatefulWidget {
  const DeskPassPage({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<DeskPassPage> createState() => _DeskPassPageState();
}

class _DeskPassPageState extends State<DeskPassPage> with _DeskReads {
  final _code = TextEditingController();
  DeskPass? _pass;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startDesk(_abOf(context, widget.sample));
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    DeskPass? got;
    final ok = await act(() async {
      final r = await o.service.pass(org, _code.text);
      got = r.value;
      return r;
    });
    if (mounted) setState(() => _pass = ok ? got : null);
  }

  @override
  Widget build(BuildContext context) {
    final p = _pass;
    return DetailScaffold(
      title: DeskCopy.passTitle,
      hero: const Txt.sub(DeskCopy.passLine, muted: true),
      sections: [
        PzInput(controller: _code, hint: DeskCopy.passHint, big: true),
        const SizedBox(height: 12),
        if (p != null) ...[
          PorcelainCard(
            child: Stacked([
              Txt.title(p.fullName),
              Txt.sub('${countryName(p.country)} · ${p.treatment.label}', muted: true),
              if (p.plan case final pl?) ...[
                Txt.sub('${pl.signedName} · ${abDay(pl.firstDay)}, ${istClock(pl.firstTime)}'),
                Txt.caption(
                  '${AbroadWords.nights(pl.nightsHospital)} in hospital · ${AbroadWords.nights(pl.nightsCity)} in the city',
                ),
                Txt.sub(pl.words),
              ],
            ], gap: 6),
          ),
          if (p.quote case final q?) ...[
            const SizedBox(height: 12),
            QuotePaper(quote: q, hospital: 'The quote they chose'),
          ],
        ],
      ],
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          refusal(),
          dock(DeskCopy.look, busy ? null : () => unawaited(_look()), busy: busy),
        ],
      ),
    );
  }
}
