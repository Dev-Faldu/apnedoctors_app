// The shorts service in memory, keeping the server's own rules (20261228180000_shorts, SH-01–SH-12): the atlas and the
// tests run on it; the real app runs on SupabaseShortsService.

import 'package:clock/clock.dart';

import '../network/network.dart' show looksLikePatient;
import '../pro/machines.dart' show MAnswer;
import 'shorts.dart';

class MemoryShortsService implements ShortsService {
  MemoryShortsService({
    List<Short> shorts = const [],
    this.me = 'me',
    this.doctor,
    this.teen = false,
    this.reviewer = false,
  }) : _shorts = [...shorts];

  final List<Short> _shorts;
  final String me;

  /// Set when the person is a verified doctor.
  final ShortDoctor? doctor;
  final bool teen;
  final bool reviewer;
  bool unreachable = false;

  final _follows = <String>{};
  final _reports = <String, ShortReport>{};
  final _owners = <String, String>{};
  List<String>? _todaysFive;
  final removedFiles = <String>[];
  final decisions = <(String, bool, String?)>[];

  List<String> get _topics => teen ? teenTopics : shortTopics;

  bool _visible(Short s) => s.status == ShortStatus.published && _topics.contains(s.topic);

  Short _view(Short s) => s.copyWith(following: _follows.contains(s.doctor.id));

  MAnswer<T> _ok<T>(T v) => unreachable ? const MAnswer.no('offline') : MAnswer.ok(v);

  @override
  Future<MAnswer<List<Short>>> today() async {
    if (unreachable) return const MAnswer.no('offline');
    _todaysFive ??= () {
      final out = [
        for (final s in _shorts)
          if (_visible(s) && _owners[s.id] != me) s,
      ];
      out.sort((a, b) {
        final f = (_follows.contains(b.doctor.id) ? 1 : 0) - (_follows.contains(a.doctor.id) ? 1 : 0);
        if (f != 0) return f;
        return (b.publishedAt ?? DateTime(2000)).compareTo(a.publishedAt ?? DateTime(2000));
      });
      return [for (final s in out.take(5)) s.id];
    }();
    return _ok([
      for (final id in _todaysFive!)
        for (final s in _shorts)
          if (s.id == id && _visible(s)) _view(s),
    ]);
  }

  @override
  Future<MAnswer<List<Short>>> doctorShorts(String doctorId) async => _ok([
    for (final s in _shorts)
      if (s.doctor.id == doctorId && _visible(s)) _view(s),
  ]);

  @override
  Future<MAnswer<Short>> one(String id) async {
    if (unreachable) return const MAnswer.no('offline');
    for (final s in _shorts) {
      if (s.id == id && _visible(s)) return MAnswer.ok(_view(s));
    }
    return const MAnswer.no('not_found');
  }

  @override
  Future<String?> follow(String doctorId, {required bool on}) async {
    if (unreachable) return 'offline';
    on ? _follows.add(doctorId) : _follows.remove(doctorId);
    return null;
  }

  @override
  Future<MAnswer<List<ShortDoctor>>> following() async {
    final seen = <String, ShortDoctor>{
      for (final s in _shorts)
        if (_follows.contains(s.doctor.id)) s.doctor.id: s.doctor,
    };
    return _ok([...seen.values]..sort((a, b) => a.name.compareTo(b.name)));
  }

  @override
  Future<String?> report(String id, String why, {String? words}) async {
    if (unreachable) return 'offline';
    final s = _shorts.where((s) => s.id == id && _visible(s)).firstOrNull;
    if (s == null || _owners[id] == me) return 'not_found';
    if (!ShortWords.reportWhy.containsKey(why)) return 'field_invalid';
    if (_reports.containsKey(id)) return 'already_reported';
    _reports[id] = ShortReport(shortId: id, title: s.title, why: why, at: clock.now());
    final i = _shorts.indexOf(s);
    _shorts[i] = s.copyWith(openReports: s.openReports + 1);
    return null;
  }

  @override
  Future<MAnswer<List<ShortReport>>> myReports() async => _ok([..._reports.values]);

  @override
  Future<MAnswer<Short>> post(ShortDraft d) async {
    if (unreachable) return const MAnswer.no('offline');
    final doc = doctor;
    if (doc == null) return const MAnswer.no('not_a_verified_doctor');
    final lines = d.captions.split('\n');
    if (!shortTopics.contains(d.topic) ||
        d.title.trim().length < 3 ||
        d.title.trim().length > 80 ||
        d.captions.length < 20 ||
        d.seconds < shortMinSeconds ||
        d.seconds > shortMaxSeconds ||
        (d.keptLine == null) != (d.keepReason == null) ||
        (d.keptLine != null && !lines.contains(d.keptLine))) {
      return const MAnswer.no('field_invalid');
    }
    if (looksLikePatient('${d.title}\n${d.captions}') != null) return const MAnswer.no('looks_like_patient');
    final out = _shorts.where((s) => s.doctor.id == doc.id && s.status == ShortStatus.published).length;
    final review = out < 5 || d.keptLine != null;
    final s = Short(
      id: 'short-${_shorts.length + 1}',
      topic: d.topic,
      title: d.title.trim(),
      captions: lines,
      videoPath: '$me/${_shorts.length + 1}.mp4',
      seconds: d.seconds,
      doctor: doc,
      status: review ? ShortStatus.review : ShortStatus.published,
      publishedAt: review ? null : clock.now(),
      firstFive: out < 5,
      keptLine: d.keptLine,
      keepReason: d.keepReason,
      createdAt: clock.now(),
    );
    _shorts.insert(0, s);
    _owners[s.id] = me;
    return MAnswer.ok(s);
  }

  @override
  Future<MAnswer<List<Short>>> mine() async {
    final doc = doctor;
    if (doc == null) return const MAnswer.no('not_a_verified_doctor');
    return _ok([
      for (final s in _shorts)
        if (s.doctor.id == doc.id) s,
    ]);
  }

  @override
  Future<String?> delete(String id) async {
    if (unreachable) return 'offline';
    final s = _shorts.where((s) => s.id == id && s.doctor.id == doctor?.id).firstOrNull;
    if (s == null) return 'not_found';
    _shorts.remove(s);
    removedFiles.add(s.videoPath);
    return null;
  }

  @override
  Future<Uri?> videoUrl(String path) async => unreachable ? null : Uri.parse('https://example.invalid/$path');

  @override
  Future<MAnswer<TrustShorts>> trust() async {
    if (!reviewer) return const MAnswer.no('not_a_reviewer');
    return _ok(
      TrustShorts(
        review: [
          for (final s in _shorts.reversed)
            if (s.status == ShortStatus.review) s,
        ],
        reported: [
          for (final s in _shorts)
            if (s.status == ShortStatus.published && s.openReports > 0) s,
        ],
      ),
    );
  }

  @override
  Future<String?> decide(String id, {required bool out, String? reason}) async {
    if (!reviewer) return 'not_a_reviewer';
    final i = _shorts.indexWhere((s) => s.id == id && s.status != ShortStatus.removed);
    if (i < 0) return 'not_found';
    if (!out && (reason == null || reason.trim().length < 3)) return 'reason_needed';
    final s = _shorts[i];
    decisions.add((id, out, reason));
    _shorts[i] = s.copyWith(
      status: out ? ShortStatus.published : ShortStatus.removed,
      reviewReason: reason,
      openReports: 0,
    );
    for (final r in [..._reports.values.where((r) => r.shortId == id)]) {
      _reports[id] = ShortReport(shortId: id, title: r.title, why: r.why, at: r.at, outcome: out ? 'kept' : 'removed');
    }
    return null;
  }
}

/// The atlas's shorts: Dr Anjali Mehta's two, out on Discover, and one waiting for the team.
List<Short> sampleShorts(DateTime now) {
  const mehta = ShortDoctor(
    id: 'doc-mehta',
    name: 'Dr Anjali Mehta',
    speciality: 'General medicine',
    council: 'Gujarat Medical Council',
    registration: 'G-24518',
  );
  const rao = ShortDoctor(
    id: 'doc-kavya',
    name: 'Dr Kavya Rao',
    speciality: 'Psychiatry',
    council: 'Karnataka Medical Council',
    registration: 'KMC 66120',
  );
  return [
    Short(
      id: 'short-sleep',
      topic: 'Sleep',
      title: 'Sleep before exams: what actually helps',
      captions: const [
        'Keep the same wake time, even the night before.',
        'A short walk in the morning light helps you sleep that night.',
        'If worry keeps you up, write it down and leave it for the morning.',
      ],
      videoPath: 'sample/sleep.mp4',
      seconds: 52,
      doctor: rao,
      publishedAt: now.subtract(const Duration(hours: 3)),
    ),
    Short(
      id: 'short-fever',
      topic: 'Other',
      title: 'When a fever needs a doctor today',
      captions: const [
        'Most fevers settle in two or three days with rest and fluids.',
        'See a doctor today if it’s very high, or comes with a stiff neck or a rash.',
        'For a child under three months, call a doctor straight away.',
      ],
      videoPath: 'sample/fever.mp4',
      seconds: 74,
      doctor: mehta,
      publishedAt: now.subtract(const Duration(days: 1)),
    ),
    Short(
      id: 'short-sun',
      topic: 'Skin',
      title: 'Sunscreen in Indian summers, simply',
      captions: const [
        'Use it every morning, even when it’s cloudy.',
        'Two fingers’ length for your face and neck.',
        'Put it on again after you sweat a lot.',
      ],
      videoPath: 'sample/sun.mp4',
      seconds: 41,
      doctor: mehta,
      status: ShortStatus.review,
      firstFive: true,
      createdAt: now.subtract(const Duration(hours: 1)),
    ),
  ];
}
