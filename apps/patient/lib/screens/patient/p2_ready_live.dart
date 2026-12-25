// READY, getting ready for the next visit, on the account (plan/deep/04-visit-day-and-care.md READY;
// 20261225170000_visit_questions): questions saved for a doctor you've seen or booked, for you or someone you manage,
// which that doctor reads in your brief; and the two weeks of doses and the readings to bring. Crisis words get the
// numbers first; a question is never an emergency line.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart';
import '../../shared/safety_screen.dart' show screenText;
import '../kit.dart';

/// The doctor a question is saved for first: the visit you're following, else the soonest next visit, else the first.
String? readyDoctor(QuestionsView v, {String? following}) {
  if (v.doctors.isEmpty) return null;
  if (following != null && v.doctors.any((d) => d.id == following)) return following;
  final next = v.doctors.where((d) => d.next != null).toList()..sort((a, b) => a.next!.compareTo(b.next!));
  return (next.isEmpty ? v.doctors.first : next.first).id;
}

class LiveReady extends StatefulWidget {
  const LiveReady({super.key});

  @override
  State<LiveReady> createState() => _LiveReadyState();
}

class _LiveReadyState extends State<LiveReady> {
  late final LiveWorld _live = LiveWorld.read(context)!;
  LiveBook get _book => _live.book!;
  final _text = TextEditingController();
  late String? _person = switch (_book.following) {
    final v? when !v.forSelf => v.personId,
    _ => null,
  };
  List<Person> _people = const [];
  QuestionsView? _view;
  String? _doctor;
  var _failed = false;
  var _busy = false;
  String? _refused;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
    unawaited(_readPeople());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _readPeople() async {
    try {
      final p = await _book.service.people();
      if (mounted) setState(() => _people = p);
    } catch (_) {
      // the people you manage come with the next read; you can still save for yourself
    }
  }

  Future<void> _read() async {
    try {
      final v = await _book.service.questions(person: _person);
      if (!mounted) return;
      setState(() {
        _view = v;
        _failed = false;
        if (_doctor == null || !v.doctors.any((d) => d.id == _doctor)) {
          _doctor = readyDoctor(v, following: _book.following?.doctor.id);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _failed = _view == null);
    }
  }

  Future<void> _save() async {
    final doctor = _doctor;
    final t = _text.text.trim();
    if (doctor == null || _busy) return;
    if (t.length < 3) return setState(() => _refused = BookCopy.questionRefused('field_invalid'));
    setState(() {
      _busy = true;
      _refused = null;
    });
    final word = await _book.service.saveQuestion(doctor, t, person: _person);
    if (!mounted) return;
    if (word == null) _text.clear();
    setState(() {
      _busy = false;
      _refused = word == null ? null : BookCopy.questionRefused(word);
    });
    await _read();
  }

  Future<void> _delete(SavedQuestion q) async {
    if (_busy) return;
    setState(() => _busy = true);
    final word = await _book.service.deleteQuestion(q.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _refused = word == null ? null : BookCopy.questionRefused(word);
    });
    await _read();
  }

  void _whose(String? person) {
    if (person == _person) return;
    setState(() {
      _person = person;
      _view = null;
      _doctor = null;
      _refused = null;
    });
    unawaited(_read());
  }

  void _dial(String n) => unawaited(_live.save(OpenLink(Uri(scheme: 'tel', path: n))));

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final v = _view;
    final doctor = v?.doctors.where((d) => d.id == _doctor).firstOrNull;
    final mine = [
      for (final q in v?.questions ?? const <SavedQuestion>[])
        if (q.doctorId == _doctor) q,
    ];
    final waiting = [
      for (final q in mine)
        if (q.askedAt == null) q,
    ];
    final asked = [
      for (final q in mine)
        if (q.askedAt != null) q,
    ];
    final typed = _text.text.trim();
    final crisis = typed.isEmpty ? null : screenText(typed);
    final now = clock.now();
    return DetailScaffold(
      title: BookCopy.readyTitle,
      onBack: () => back(context),
      hero: Txt.sub(
        doctor == null
            ? BookCopy.readyLine
            : (doctor.next == null
                  ? BookCopy.noNext(doctor.name)
                  : BookCopy.readyFor(doctor.name, BookCopy.dayInLine(doctor.next!, now), BookCopy.time(doctor.next!))),
        muted: true,
      ),
      sections: [
        if (_people.isNotEmpty)
          Wrapped([
            PzChip(
              BookCopy.you,
              key: ValueKey(('you', _person == null)),
              on: _person == null,
              onTap: () => _whose(null),
            ),
            for (final p in _people)
              PzChip(p.name, key: ValueKey((p.id, _person == p.id)), on: _person == p.id, onTap: () => _whose(p.id)),
          ]),
        if (v == null && _failed) ...[
          const Txt.sub(BookCopy.cantReach),
          const SizedBox(height: 8),
          CapsuleButton(label: BookCopy.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(_read())),
        ] else if (v == null)
          const Txt.caption(BookCopy.reading)
        else if (v.doctors.isEmpty) ...[
          const PorcelainCard(child: Txt.sub(BookCopy.noDoctors)),
          const SizedBox(height: 12),
          CapsuleButton(label: BookCopy.findDoctor, expand: true, onPressed: () => to(context, 'F3')),
        ] else ...[
          if (v.doctors.length > 1)
            Wrapped([
              for (final d in v.doctors)
                PzChip(
                  d.name,
                  key: ValueKey((d.id, d.id == _doctor)),
                  on: d.id == _doctor,
                  kind: PorcelainKind.visit,
                  onTap: () => setState(() {
                    _doctor = d.id;
                    _refused = null;
                  }),
                ),
            ]),
          Section(
            BookCopy.yourQuestions(doctor!.name),
            child: Stacked([
              if (waiting.isEmpty) const Txt.sub(BookCopy.noQuestions, muted: true),
              for (final q in waiting)
                PorcelainCard(
                  child: Stacked([
                    Txt('“${q.text}”'),
                    Row(
                      children: [
                        Expanded(child: Txt.caption(BookCopy.savedOn(q.at))),
                        CapsuleButton(
                          label: BookCopy.deleteQuestion,
                          tone: CapsuleTone.white,
                          onPressed: _busy ? null : () => unawaited(_delete(q)),
                        ),
                      ],
                    ),
                  ], gap: 8),
                ),
              PzInput(
                controller: _text,
                hint: BookCopy.questionHint,
                onChanged: (_) => setState(() => _refused = null),
              ),
              // a question is read at the visit: crisis words get the numbers now, before anything is saved
              if (crisis != null)
                PorcelainCard(
                  child: Stacked([
                    Txt.sub(crisis.reply),
                    for (final n in crisis.calls)
                      CapsuleButton(label: 'Call $n', tone: CapsuleTone.sos, expand: true, onPressed: () => _dial(n)),
                  ], gap: 10),
                ),
              if (_refused case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.errorDeep)),
              CapsuleButton(
                label: BookCopy.saveQuestion,
                expand: true,
                busy: _busy,
                onPressed: _busy ? null : () => unawaited(_save()),
              ),
              Txt.caption(BookCopy.questionRule(doctor.name)),
            ], gap: 10),
          ),
          Section(
            BookCopy.bringToVisit,
            child: Stacked([
              kindRow(
                BookCopy.doses,
                sub: BookCopy.dosesLine,
                glyph: RisoGlyph.capsule,
                kind: PorcelainKind.now,
                onTap: () {
                  _live.meds?.personId = _person;
                  to(context, 'MD15');
                },
              ),
              kindRow(
                BookCopy.readings,
                sub: BookCopy.readingsLine,
                glyph: RisoGlyph.heart,
                kind: PorcelainKind.report,
                onTap: () {
                  _live.records?.personId = _person;
                  to(context, 'M9');
                },
              ),
            ]),
          ),
          if (asked.isNotEmpty)
            Section(
              BookCopy.askedBefore,
              child: Stacked([
                for (final q in asked)
                  PorcelainCard(
                    child: Stacked([Txt.sub('“${q.text}”'), Txt.caption(BookCopy.askedOn(q.askedAt!))], gap: 6),
                  ),
              ]),
            ),
        ],
      ],
    );
  }
}
