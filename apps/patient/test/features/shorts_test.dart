// Discover's shorts (20261228180000_shorts): recorded on the phone, kept in the private `shorts` bucket in the
// doctor's own folder, played from a link that lasts an hour. SHF-01: every call names a deployed function with
// exactly its arguments. SHF-02: read as the server sends it. SHF-03–SHF-05: the server's rules in the stand-in, a
// refused post takes its upload away, and the words.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:apnedoctors/features/discover/shorts.dart';
import 'package:apnedoctors/features/discover/shorts_memory.dart';
import 'package:apnedoctors/features/pro/studio.dart' show oneLineToLook;

class _Files implements ShortsFiles {
  final uploads = <(String, String)>[];
  final removed = <String>[];

  @override
  String get me => '11111111-1111-4111-8111-111111111111';

  @override
  Future<void> upload(String path, String file) async => uploads.add((path, file));

  @override
  Future<Uri> link(String path) async => Uri.parse('https://files.invalid/$path');

  @override
  Future<void> remove(String path) async => removed.add(path);
}

const _doctor = ShortDoctor(id: 'doc-1', name: 'Asha Rao', speciality: 'Dermatology');

Short _short(String id, {String topic = 'Skin', ShortStatus status = ShortStatus.published, int ago = 1}) => Short(
  id: id,
  topic: topic,
  title: 'Sunscreen, every day',
  captions: const ['Sunscreen works only if it’s on your skin.', 'Put it on after you wash your face.'],
  videoPath: 'doc/$id.mp4',
  seconds: 48,
  doctor: _doctor,
  status: status,
  publishedAt: status == ShortStatus.published ? DateTime.utc(2026, 12, 28 - ago, 6) : null,
);

ShortDraft _draft({String? kept, String? reason, String file = 'take.mp4'}) => ShortDraft(
  topic: 'Sleep',
  title: 'Sleep and your skin',
  lines: const ['Keep the same wake time, even after a late night.', 'Morning light helps you sleep that night.'],
  file: file,
  seconds: 48,
  keptLine: kept,
  keepReason: reason,
);

Map<String, Object?> _wire(String id, {Map<String, Object?> extra = const {}}) => {
  'id': id,
  'topic': 'Sleep',
  'title': 'Sleep and your skin',
  'captions': ['Keep the same wake time.', 'Morning light helps.'],
  'video_path': 'doc/$id.mp4',
  'duration_s': 52,
  'published_at': '2026-12-28T04:00:00+00:00',
  'doctor': {
    'id': 'doc-1',
    'name': 'Dr Asha Rao',
    'speciality': 'Dermatology',
    'council': 'Gujarat Medical Council',
    'registration': 'G-24518',
  },
  'following': true,
  ...extra,
};

void main() {
  test('SHF-01: every call names a deployed function with exactly its arguments', () async {
    final dir = Directory.systemTemp.createTempSync('shorts');
    final take = File('${dir.path}/take.mp4')..writeAsBytesSync(List.filled(2048, 1));
    final calls = <(String, Map<String, Object?>)>[];
    final files = _Files();
    final s = SupabaseShortsService.withRpc((fn, params) async {
      calls.add((fn, params ?? const {}));
      return switch (fn) {
        'discover_today' || 'doctor_shorts' || 'my_shorts' => [_wire('s1')],
        'my_following' => [
          {'id': 'doc-1', 'name': 'Dr Asha Rao'},
        ],
        'my_short_reports' => const <Object?>[],
        'short_one' || 'short_post' => _wire('s1', extra: {'status': 'review', 'first_five': true}),
        'short_delete' => 'doc/s1.mp4',
        'trust_shorts' => {'review': const <Object?>[], 'reported': const <Object?>[]},
        _ => null,
      };
    }, files);
    await s.today();
    await s.doctorShorts('doc-1');
    await s.one('s1');
    await s.follow('doc-1', on: true);
    await s.following();
    await s.report('s1', 'false_claim', words: 'It says sunscreen is bad');
    await s.myReports();
    final posted = await s.post(_draft(file: take.path));
    await s.mine();
    expect(await s.delete('s1'), isNull);
    await s.trust();
    await s.decide('s1', out: false, reason: 'A false claim about sunscreen');

    final sql = File('../../supabase/migrations/20261228180000_shorts.sql').readAsStringSync();
    for (final (fn, params) in calls) {
      final m = RegExp('create function public\\.$fn\\(([^)]*)\\)').firstMatch(sql);
      expect(m, isNotNull, reason: '$fn is deployed');
      final args = [
        for (final a in m!.group(1)!.split(',').map((a) => a.trim()).where((a) => a.isNotEmpty)) a.split(' ').first,
      ];
      expect(params.keys.toList(), args, reason: fn);
    }
    expect(calls.map((c) => c.$1), [
      'discover_today',
      'doctor_shorts',
      'short_one',
      'short_follow',
      'my_following',
      'short_report',
      'my_short_reports',
      'short_post',
      'my_shorts',
      'short_delete',
      'trust_shorts',
      'trust_short_decide',
    ]);

    // the file goes into her own folder first, then the post names it; delete removes the path the server gave back
    expect(posted.ok, isTrue);
    final (path, file) = files.uploads.single;
    expect(path, startsWith('${files.me}/'));
    expect(path, endsWith('.mp4'));
    expect(file, take.path);
    expect(calls.firstWhere((c) => c.$1 == 'short_post').$2['p_video_path'], path);
    expect(calls.firstWhere((c) => c.$1 == 'short_post').$2['p_captions'], _draft().captions);
    expect(files.removed, ['doc/s1.mp4']);
    dir.deleteSync(recursive: true);
  });

  test('SHF-02: read as the server sends it, Dr once, the reports without who', () {
    final s = Short.from(_wire('s1'))!;
    expect(s.doctor.title, 'Dr Asha Rao', reason: 'never "Dr Dr"');
    expect(s.doctor.verified, 'Gujarat Medical Council G-24518');
    expect(s.captions, ['Keep the same wake time.', 'Morning light helps.']);
    expect(s.seconds, 52);
    expect(s.following, isTrue);
    expect(s.status, ShortStatus.published, reason: 'a patient’s read carries no status: it is out');

    final team = TrustShorts.from({
      'review': [
        _wire('r1', extra: {'status': 'review', 'first_five': true, 'kept_line': 'A line', 'keep_reason': 'Accurate'}),
      ],
      'reported': [
        _wire(
          'p1',
          extra: {
            'status': 'published',
            'reports': [
              {'why': 'false_claim', 'words': 'Not true', 'at': '2026-12-28T05:00:00+00:00'},
            ],
          },
        ),
      ],
    });
    expect(team.review.single.firstFive, isTrue);
    expect(team.review.single.keptLine, 'A line');
    expect(team.reported.single.openReports, 1);
    expect(team.reported.single.reports.single.why, 'false_claim');
    expect(Short.from({'id': 'x'}), isNull, reason: 'no doctor, no short');
    expect(Short.list('nonsense'), isEmpty);
  });

  test('SHF-03: the stand-in keeps the server’s rules', () async {
    final out = [for (var i = 0; i < 5; i++) _short('o$i', ago: i + 1)];
    final m = MemoryShortsService(shorts: out, doctor: _doctor);
    // after five out, the next is out at once; a kept line goes to the team first (SH-04)
    expect((await m.post(_draft())).value!.status, ShortStatus.published);
    final kept = await m.post(
      _draft(kept: 'Morning light helps you sleep that night.', reason: 'Said as general advice'),
    );
    expect(kept.value!.status, ShortStatus.review);
    expect((await m.post(_draft(kept: 'A line she never said', reason: 'x'))).word, 'field_invalid');
    expect(
      (await m.post(
        const ShortDraft(
          topic: 'Skin',
          title: 'Call me',
          lines: ['Call me on 98765 43210 about your skin today.'],
          file: 't.mp4',
          seconds: 30,
        ),
      )).word,
      'looks_like_patient',
    );

    // a doctor's first five go to the team (SH-03)
    final fresh = MemoryShortsService(doctor: _doctor);
    final first = await fresh.post(_draft());
    expect(first.value!.status, ShortStatus.review);
    expect(first.value!.firstFive, isTrue);

    // nobody but a verified doctor posts; Discover's five never include her own, the same five all day
    expect((await MemoryShortsService().post(_draft())).word, 'not_a_verified_doctor');
    final p = MemoryShortsService(shorts: [for (var i = 0; i < 7; i++) _short('s$i', ago: i + 1)]);
    final five = (await p.today()).value!;
    expect(five.length, 5);
    expect((await p.today()).value!.map((s) => s.id), five.map((s) => s.id));

    // a teen only teen topics (SH-08)
    final teen = MemoryShortsService(
      shorts: [
        _short('a', topic: 'Sexual health'),
        _short('b'),
      ],
      teen: true,
    );
    expect((await teen.today()).value!.map((s) => s.id), ['b']);

    // reported once, told the outcome (SH-10, SH-11)
    final r = MemoryShortsService(shorts: [_short('a')], reviewer: true);
    expect(await r.report('a', 'false_claim'), isNull);
    expect(await r.report('a', 'harmful'), 'already_reported');
    expect((await r.trust()).value!.reported.single.id, 'a');
    expect(await r.decide('a', out: false, reason: ''), 'reason_needed');
    expect(await r.decide('a', out: false, reason: 'A false claim'), isNull);
    expect((await r.myReports()).value!.single.outcome, 'removed');
    expect((await MemoryShortsService().trust()).word, 'not_a_reviewer');
  });

  test('SHF-04: a refused post takes its upload away, and a take too big never leaves the phone', () async {
    final dir = Directory.systemTemp.createTempSync('shorts');
    final take = File('${dir.path}/take.mov')..writeAsBytesSync(List.filled(64, 1));
    final files = _Files();
    var posts = 0;
    final s = SupabaseShortsService.withRpc((fn, params) async {
      posts++;
      throw Exception('looks_like_patient');
    }, files);
    final r = await s.post(_draft(file: take.path));
    expect(r.ok, isFalse);
    expect(files.uploads.single.$1, endsWith('.mov'));
    expect(files.removed, [files.uploads.single.$1]);
    expect(posts, 1);

    final big = File('${dir.path}/big.mp4')..writeAsBytesSync(List.filled(16, 0));
    await big.writeAsBytes(List.filled(shortMaxBytes + 1, 0), flush: true);
    final files2 = _Files();
    final r2 = await SupabaseShortsService.withRpc((fn, params) async => null, files2).post(_draft(file: big.path));
    expect(r2.word, 'too_big');
    expect(files2.uploads, isEmpty);
    dir.deleteSync(recursive: true);
  });

  test('SHF-05: the words: lengths, where a short stands, no comments, refusals in plain words', () {
    expect(ShortWords.length(52), '52 sec');
    expect(ShortWords.length(60), '1 min');
    expect(ShortWords.length(90), '1 min 30 sec');
    expect(ShortWords.ofFive(0, 5), '1 of 5');
    expect(ShortWords.recording(7), '0:07 of 1:30');
    expect(ShortWords.status(_short('a', status: ShortStatus.review)), 'With the team');
    expect(ShortWords.status(_short('a').copyWith(openReports: 1)), 'Out, and reported: the team is looking');
    expect(
      ShortWords.status(_short('a').copyWith(status: ShortStatus.removed, reviewReason: 'A false claim')),
      'Taken down: A false claim',
    );
    expect(ShortWords.noComments, contains('never talk to each other'));
    for (final w in ['not_a_verified_doctor', 'looks_like_patient', 'too_big', 'offline', 'already_reported']) {
      expect(ShortWords.refusal(w), isNot(contains('_')), reason: w);
    }
    expect(ShortWords.reportWhy.keys, ['false_claim', 'harmful', 'abuse', 'other'], reason: 'the server’s own list');
    // the captions are checked by Studio's rules before anything is sent
    expect(oneLineToLook(['Take 500 mg paracetamol twice a day.', 'Sleep well.']), isNotNull);
    expect(oneLineToLook(['Keep the same wake time.', 'Morning light helps.']), isNull);
  });
}
