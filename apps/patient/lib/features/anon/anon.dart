// Ask a doctor anonymously (deep 10: ANON, ANSWER, DOC; deep 08: H7; deep 13: P6, P7), on the server's
// `20261227100000_anon_questions` (AQ-01 … AQ-12). The question's identifying details are taken out on the phone first
// (`anonStrip`), shown back before anything goes, and again on the server; a verified doctor answers once; from her
// space only a woman doctor, and the answer stays in her space; from Discover the asker may let others read it, never by
// name. Never for a teen: sharing, sex or pregnancy topics.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../pro/machines.dart' show MAnswer;

/// Where a question was asked: Discover, or her space (answered by a woman doctor, kept in her space only).
enum AnonVia { discover, her }

/// The topics an asker picks from, as the server keeps them; a teen never sees the adult ones (AQ-04).
List<String> anonTopics({required bool teen}) => [
  'Periods',
  'Skin',
  'Hair',
  'Sleep',
  'Mind',
  'Stomach',
  'Eyes',
  'Heart',
  'Bones and joints',
  'Fitness',
  if (!teen) ...['Sexual health', 'Pregnancy'],
  'Children',
  'Other',
];

/// What the phone took out of a question, and the question as a doctor will read it.
typedef Stripped = ({String text, List<String> out});

final _email = RegExp(r'[\w.%+-]+@[\w.-]+\.[A-Za-z]{2,}');
final _link = RegExp(r'(https?://|www\.)\S+', caseSensitive: false);
final _handle = RegExp(r'(^|\s)@\w+(\.\w+)*');
final _date = RegExp(r'\b\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}\b');
final _spaced = RegExp(r'(\+?91[\s-]?)?\b\d{4,5}[\s-]\d{4,6}([\s-]\d{4})?\b');
final _long = RegExp(r'\+?\b\d{6,}\b');
final _age = RegExp(r"\b(I[’']?m|I am|aged?)\s+(\d{1,3})\b", caseSensitive: false);
final _from = RegExp(r'\b(from|in|at|live in|living in)\s+([A-Z][a-z]+(\s[A-Z][a-z]+)?)\b');

/// AQ-02 on the phone: emails, links, handles, dates, long numbers (a phone, Aadhaar, ABHA, PIN code), the asker's own
/// names, their age and the place they say they're from are taken out; the rest stays exactly as typed.
Stripped anonStrip(String text, {Iterable<String> names = const []}) {
  final out = <String>[];
  var t = text.trim();
  String take(RegExp re, String word, String with_, {String Function(Match m)? keep}) {
    var hit = false;
    final r = t.replaceAllMapped(re, (m) {
      hit = true;
      return keep == null ? with_ : keep(m);
    });
    if (hit && !out.contains(word)) out.add(word);
    return r;
  }

  t = take(_email, 'an email', '[taken out]');
  t = take(_link, 'a link', '[taken out]');
  t = take(_handle, 'a handle', '', keep: (m) => '${m[1]}[taken out]');
  t = take(_date, 'a date', '[date]');
  t = take(_spaced, 'a number', '[number]');
  t = take(_long, 'a number', '[number]');
  t = take(_age, 'your age', '', keep: (m) => '${m[1]} [age]');
  for (final n in names) {
    final w = n.trim();
    if (w.length < 2) continue;
    t = take(RegExp('\\b${RegExp.escape(w)}\\b', caseSensitive: false), 'your name', '[name]');
  }
  t = take(_from, 'a place', '', keep: (m) => '${m[1]} [place]');
  return (text: t, out: out);
}

/// What's left once the taken-out parts are set aside: a question of its own, 10 letters at least (as the server says).
bool anonLongEnough(String stripped) =>
    stripped.replaceAll(RegExp(r'\[(name|number|date|taken out|age|place)\]'), '').trim().length >= 10;

DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v) : null;

@immutable
class AnonDoctor {
  const AnonDoctor({required this.id, required this.name, this.speciality, this.council, this.registration});

  static AnonDoctor? from(Object? v) {
    if (v is! Map) return null;
    final name = '${v['name'] ?? ''}'.trim();
    if (name.isEmpty) return null;
    return AnonDoctor(
      id: '${v['id']}',
      name: name,
      speciality: v['speciality'] as String?,
      council: v['council'] as String?,
      registration: v['registration'] as String?,
    );
  }

  final String id;
  final String name;
  final String? speciality;
  final String? council;
  final String? registration;

  String get title => name.startsWith('Dr') ? name : 'Dr $name';
  String? get registered => council == null || registration == null ? null : '$council $registration';
}

@immutable
class AnonQuestion {
  const AnonQuestion({
    required this.id,
    required this.via,
    required this.topic,
    required this.text,
    required this.askedAt,
    this.teen = false,
    this.crisis = false,
    this.share = false,
    this.answer,
    this.answeredAt,
    this.seenAt,
    this.doctor,
  });

  static AnonQuestion? from(Object? v) {
    if (v is! Map) return null;
    final via = AnonVia.values.where((x) => x.name == v['via']).firstOrNull;
    final at = _time(v['asked_at']);
    if (via == null || at == null || v['id'] == null) return null;
    return AnonQuestion(
      id: '${v['id']}',
      via: via,
      topic: '${v['topic'] ?? ''}',
      text: '${v['text'] ?? ''}',
      askedAt: at,
      teen: v['teen'] == true,
      crisis: v['crisis'] == true,
      share: v['share'] == true,
      answer: v['answer'] as String?,
      answeredAt: _time(v['answered_at']),
      seenAt: _time(v['seen_at']),
      doctor: AnonDoctor.from(v['doctor']),
    );
  }

  final String id;
  final AnonVia via;
  final String topic;
  final String text;
  final DateTime askedAt;
  final bool teen;
  final bool crisis;
  final bool share;
  final String? answer;
  final DateTime? answeredAt;
  final DateTime? seenAt;
  final AnonDoctor? doctor;

  bool get answered => answeredAt != null && answer != null;

  AnonQuestion copyWith({String? answer, DateTime? answeredAt, DateTime? seenAt, AnonDoctor? doctor}) => AnonQuestion(
    id: id,
    via: via,
    topic: topic,
    text: text,
    askedAt: askedAt,
    teen: teen,
    crisis: crisis,
    share: share,
    answer: answer ?? this.answer,
    answeredAt: answeredAt ?? this.answeredAt,
    seenAt: seenAt ?? this.seenAt,
    doctor: doctor ?? this.doctor,
  );
}

/// DOC: a verified doctor's page, their facts and the answers their askers let others read.
@immutable
class DoctorPublicPage {
  const DoctorPublicPage({required this.doctor, required this.bookable, required this.answers});

  static DoctorPublicPage? from(Object? v) {
    final d = AnonDoctor.from(v);
    if (d == null || v is! Map) return null;
    return DoctorPublicPage(
      doctor: d,
      bookable: v['bookable'] == true,
      answers: [
        for (final a in (v['answers'] as List? ?? const []))
          if (a is Map && _time(a['answered_at']) != null)
            (
              topic: '${a['topic'] ?? ''}',
              text: '${a['text'] ?? ''}',
              answer: '${a['answer'] ?? ''}',
              at: _time(a['answered_at'])!,
            ),
      ],
    );
  }

  final AnonDoctor doctor;
  final bool bookable;
  final List<({String topic, String text, String answer, DateTime at})> answers;
}

abstract final class AnonWords {
  static String refused(String? word) => switch (word) {
    'consent_needed' => 'Agree to your rules first, in Profile.',
    'parent_needed' => 'Asking a doctor waits for your parent’s okay.',
    'her_needs_check' => 'Asking from her space opens with her space.',
    'too_many' => 'Three questions are waiting already. Ask another once one is answered.',
    'too_many_today' => 'That’s five questions today. Ask again tomorrow.',
    'field_invalid' => 'Write the question in a few words of your own.',
    'women_only' => 'Only a woman doctor answers questions from her space.',
    'already_answered' => 'Another doctor answered this one first.',
    'needs_help_now' => 'This one needed help now. Its asker was shown 14416 and 112.',
    'looks_like_patient' => 'Take out the phone number, email or date first.',
    'not_found' => 'That question isn’t there any more.',
    'not_a_verified_doctor' => 'Only verified doctors answer.',
    'offline' => 'Can’t reach ApneDoctors. Check your connection and try again.',
    _ => 'That didn’t go through. Try again in a moment.',
  };
}

abstract class AnonService {
  Future<MAnswer<AnonQuestion>> ask(AnonVia via, String topic, String text, {bool share = false, bool crisis = false});
  Future<MAnswer<List<AnonQuestion>>> mine();
  Future<MAnswer<bool>> seen(String id);
  Future<MAnswer<bool>> delete(String id);
  Future<MAnswer<List<AnonQuestion>>> waiting();
  Future<MAnswer<AnonQuestion>> answer(String id, String text);
  Future<MAnswer<DoctorPublicPage>> doctor(String id);
  Future<MAnswer<List<AnonQuestion>>> discover();
}

typedef AnonRpc = Future<Object?> Function(String fn, Map<String, Object?>? params);

class SupabaseAnonService implements AnonService {
  SupabaseAnonService(SupabaseClient client) : _rpc = ((fn, params) => client.rpc(fn, params: params));
  SupabaseAnonService.withRpc(AnonRpc rpc) : _rpc = rpc;

  final AnonRpc _rpc;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final v = read(await _rpc(fn, params).timeout(const Duration(seconds: 12)));
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      return MAnswer.no(e.message);
    } catch (_) {
      return const MAnswer.no('offline');
    }
  }

  static List<AnonQuestion> _list(Object? v) => [for (final x in (v as List? ?? const [])) ?AnonQuestion.from(x)];

  @override
  Future<MAnswer<AnonQuestion>> ask(
    AnonVia via,
    String topic,
    String text, {
    bool share = false,
    bool crisis = false,
  }) => _call('anon_ask', {
    'p_via': via.name,
    'p_topic': topic,
    'p_text': text,
    'p_share': share,
    'p_crisis': crisis,
  }, AnonQuestion.from);

  @override
  Future<MAnswer<List<AnonQuestion>>> mine() => _call('my_anon_questions', null, _list);

  @override
  Future<MAnswer<bool>> seen(String id) => _call('anon_seen', {'p_id': id}, (_) => true);

  @override
  Future<MAnswer<bool>> delete(String id) => _call('anon_delete', {'p_id': id}, (_) => true);

  @override
  Future<MAnswer<List<AnonQuestion>>> waiting() => _call('doctor_anon_questions', null, _list);

  @override
  Future<MAnswer<AnonQuestion>> answer(String id, String text) =>
      _call('doctor_anon_answer', {'p_id': id, 'p_text': text}, AnonQuestion.from);

  @override
  Future<MAnswer<DoctorPublicPage>> doctor(String id) =>
      _call('doctor_public', {'p_doctor': id}, DoctorPublicPage.from);

  @override
  Future<MAnswer<List<AnonQuestion>>> discover() => _call('discover_answers', null, _list);
}

/// The server's rules in memory, for the atlas and the tests.
class MemoryAnonService implements AnonService {
  MemoryAnonService({
    List<AnonQuestion> mine = const [],
    List<AnonQuestion> waiting = const [],
    this.doctors = const {},
    this.teen = false,
    this.her = true,
    this.woman = true,
    this.answerer = const AnonDoctor(
      id: 'd-mehta',
      name: 'Anjali Mehta',
      speciality: 'General medicine',
      council: 'Gujarat Medical Council',
      registration: 'G-24518',
    ),
    this.offline = false,
  }) : _mine = [...mine],
       _waiting = [...waiting];

  final List<AnonQuestion> _mine;
  final List<AnonQuestion> _waiting;
  final Map<String, DoctorPublicPage> doctors;
  final bool teen;
  final bool her;

  /// Whether the doctor answering here is a woman (her space's questions reach only her).
  bool woman;
  final AnonDoctor answerer;
  bool offline;
  final calls = <String>[];
  var _n = 0;

  MAnswer<T>? _gate<T>(String fn) {
    calls.add(fn);
    return offline ? MAnswer<T>.no('offline') : null;
  }

  @override
  Future<MAnswer<AnonQuestion>> ask(
    AnonVia via,
    String topic,
    String text, {
    bool share = false,
    bool crisis = false,
  }) async {
    final g = _gate<AnonQuestion>('anon_ask');
    if (g != null) return g;
    if (via == AnonVia.her && !her) return const MAnswer.no('her_needs_check');
    if (!anonTopics(teen: teen).contains(topic)) return const MAnswer.no('field_invalid');
    final t = anonStrip(text).text;
    if (t.length > 600 || !anonLongEnough(t)) return const MAnswer.no('field_invalid');
    if (_mine.where((q) => !q.answered).length >= 3) return const MAnswer.no('too_many');
    final q = AnonQuestion(
      id: 'aq-${++_n}',
      via: via,
      topic: topic,
      text: t,
      askedAt: DateTime.now().toUtc(),
      teen: teen,
      crisis: crisis,
      share: share && via == AnonVia.discover && !teen,
    );
    _mine.insert(0, q);
    return MAnswer.ok(q);
  }

  @override
  Future<MAnswer<List<AnonQuestion>>> mine() async => _gate('my_anon_questions') ?? MAnswer.ok([..._mine]);

  @override
  Future<MAnswer<bool>> seen(String id) async {
    final g = _gate<bool>('anon_seen');
    if (g != null) return g;
    final i = _mine.indexWhere((q) => q.id == id && q.answered);
    if (i < 0) return const MAnswer.no('not_found');
    _mine[i] = _mine[i].copyWith(seenAt: _mine[i].seenAt ?? DateTime.now().toUtc());
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> delete(String id) async {
    final g = _gate<bool>('anon_delete');
    if (g != null) return g;
    final before = _mine.length;
    _mine.removeWhere((q) => q.id == id);
    return before == _mine.length ? const MAnswer.no('not_found') : const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<List<AnonQuestion>>> waiting() async =>
      _gate('doctor_anon_questions') ??
      MAnswer.ok(
        [
          for (final q in _waiting)
            if (!q.answered && (q.via == AnonVia.discover || woman)) q,
        ]..sort((a, b) => a.askedAt.compareTo(b.askedAt)),
      );

  @override
  Future<MAnswer<AnonQuestion>> answer(String id, String text) async {
    final g = _gate<AnonQuestion>('doctor_anon_answer');
    if (g != null) return g;
    final i = _waiting.indexWhere((q) => q.id == id);
    if (i < 0) return const MAnswer.no('not_found');
    final q = _waiting[i];
    if (q.via == AnonVia.her && !woman) return const MAnswer.no('women_only');
    if (q.answered) return const MAnswer.no('already_answered');
    if (q.crisis) return const MAnswer.no('needs_help_now');
    final t = text.trim();
    if (t.length < 20 || t.length > 2000) return const MAnswer.no('field_invalid');
    if (_email.hasMatch(t) || RegExp(r'\b\d{10,14}\b').hasMatch(t)) return const MAnswer.no('looks_like_patient');
    final done = q.copyWith(answer: t, answeredAt: DateTime.now().toUtc(), doctor: answerer);
    _waiting[i] = done;
    return MAnswer.ok(done);
  }

  @override
  Future<MAnswer<DoctorPublicPage>> doctor(String id) async {
    final g = _gate<DoctorPublicPage>('doctor_public');
    if (g != null) return g;
    final p = doctors[id];
    return p == null ? const MAnswer.no('not_found') : MAnswer.ok(p);
  }

  @override
  Future<MAnswer<List<AnonQuestion>>> discover() async {
    final g = _gate<List<AnonQuestion>>('discover_answers');
    if (g != null) return g;
    final shared = [
      for (final p in doctors.values)
        for (final a in p.answers)
          if (!teen || anonTopics(teen: true).contains(a.topic))
            AnonQuestion(
              id: 'pub-${a.text.hashCode}',
              via: AnonVia.discover,
              topic: a.topic,
              text: a.text,
              askedAt: a.at,
              share: true,
              answer: a.answer,
              answeredAt: a.at,
              doctor: p.doctor,
            ),
    ]..sort((a, b) => b.answeredAt!.compareTo(a.answeredAt!));
    return MAnswer.ok(shared.take(5).toList());
  }
}

final anonServiceProvider = Provider<AnonService>((ref) => SupabaseAnonService(ref.watch(supabaseProvider)));

/// The atlas's sample: Priya asked two, one answered by Dr Meera Shah; Dr Meera Shah's page with two shared answers.
MemoryAnonService sampleAnon({bool none = false, bool teen = false}) {
  DateTime ago(int h) => DateTime.now().toUtc().subtract(Duration(hours: h));
  const meera = AnonDoctor(
    id: 'd-meera',
    name: 'Meera Shah',
    speciality: 'Dermatology',
    council: 'Gujarat Medical Council',
    registration: 'G-31204',
  );
  return MemoryAnonService(
    teen: teen,
    mine: none
        ? const []
        : [
            AnonQuestion(
              id: 'm2',
              via: AnonVia.discover,
              topic: 'Sleep',
              text: 'Is it bad to sleep after 2 am?',
              askedAt: ago(3),
            ),
            AnonQuestion(
              id: 'm1',
              via: AnonVia.discover,
              topic: 'Skin',
              text: 'I’m [age]. Is it normal to get acne before exams?',
              askedAt: ago(30),
              answer:
                  'Stress and sleep changes around exams can make skin break out for many people. If it hurts, '
                  'scars or lasts, a dermatologist can look at it properly in a visit.',
              answeredAt: ago(20),
              doctor: meera,
            ),
          ],
    waiting: none
        ? const []
        : [
            AnonQuestion(
              id: 'w1',
              via: AnonVia.discover,
              topic: 'Skin',
              text: 'Why does acne come back on the jawline?',
              askedAt: ago(30),
              share: true,
            ),
            AnonQuestion(
              id: 'w2',
              via: AnonVia.her,
              topic: 'Periods',
              text: 'My periods are about 40 days apart. Is that worth a check?',
              askedAt: ago(20),
            ),
            AnonQuestion(
              id: 'w3',
              via: AnonVia.discover,
              topic: 'Sleep',
              text: 'Is it bad to sleep after 2 am every night?',
              askedAt: ago(9),
              teen: true,
            ),
          ],
    doctors: {
      'd-meera': DoctorPublicPage(
        doctor: meera,
        bookable: true,
        answers: [
          (
            topic: 'Skin',
            text: 'Is sunscreen needed indoors?',
            answer: 'Near a sunny window, yes: daylight through glass still reaches your skin.',
            at: ago(40),
          ),
          (
            topic: 'Skin',
            text: 'Why does acne come back on the jawline?',
            answer:
                'Hormones, sweat and touching your face all play a part. A dermatologist can help you find what works.',
            at: ago(70),
          ),
        ],
      ),
    },
  );
}
