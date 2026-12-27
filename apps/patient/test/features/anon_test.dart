// Ask a doctor anonymously (AQF-01 … AQF-05): every call names a deployed function with exactly its arguments; what the
// server sends read as it sends it; the phone's strip (AQ-02) takes out what points to the asker and keeps the rest as
// typed; the topics a teen sees; the stand-in keeps the server's rules (AQ-01 … AQ-12).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/anon/anon.dart';

Map<String, Set<String>> _serverFunctions() {
  final out = <String, Set<String>>{};
  final files = Directory('../../supabase/migrations').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final re = RegExp(r'create (?:or replace )?function public\.(\w+)\s*\(([^)]*)\)', caseSensitive: false);
  for (final f in files) {
    for (final m in re.allMatches(f.readAsStringSync())) {
      out[m[1]!] = {
        for (final p in m[2]!.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty)) p.split(RegExp(r'\s+')).first,
      };
    }
  }
  return out;
}

Map<String, Object?> _q({String? answer}) => {
  'id': 'q1',
  'via': 'discover',
  'topic': 'Skin',
  'text': 'I’m [age]. Is acne normal before exams?',
  'teen': false,
  'crisis': false,
  'share': true,
  'asked_at': '2026-12-27T05:00:00Z',
  'answer': answer,
  'answered_at': answer == null ? null : '2026-12-27T06:00:00Z',
  'seen_at': null,
  'doctor': answer == null
      ? null
      : {
          'id': 'd1',
          'name': 'Meera Shah',
          'speciality': 'Dermatology',
          'council': 'Gujarat Medical Council',
          'registration': 'G-31204',
        },
};

void main() {
  test('AQF-01 every call names a deployed function with exactly its arguments', () async {
    final server = _serverFunctions();
    final calls = <(String, Set<String>)>[];
    final svc = SupabaseAnonService.withRpc((fn, params) async {
      calls.add((fn, {...?params?.keys}));
      return switch (fn) {
        'my_anon_questions' || 'doctor_anon_questions' || 'discover_answers' => <Object?>[],
        'doctor_public' => {'id': 'd1', 'name': 'Meera Shah', 'answers': <Object?>[]},
        'anon_seen' || 'anon_delete' => null,
        _ => _q(),
      };
    });
    await svc.ask(AnonVia.discover, 'Skin', 'Is acne normal before exams?', share: true);
    await svc.mine();
    await svc.seen('q1');
    await svc.delete('q1');
    await svc.waiting();
    await svc.answer('q1', 'Stress and sleep changes can make skin break out.');
    await svc.doctor('d1');
    await svc.discover();
    expect(calls.length, 8);
    for (final (fn, args) in calls) {
      expect(server.containsKey(fn), isTrue, reason: '$fn is a deployed function');
      expect(args, server[fn], reason: '$fn is called with exactly its arguments');
    }
  });

  test('AQF-02 what the server sends, read as it sends it', () {
    final waiting = AnonQuestion.from(_q())!;
    expect(
      (waiting.via, waiting.topic, waiting.share, waiting.answered, waiting.doctor),
      (AnonVia.discover, 'Skin', true, false, null),
    );
    final done = AnonQuestion.from(_q(answer: 'Stress can make skin break out.'))!;
    expect(done.answered, isTrue);
    expect((done.doctor!.title, done.doctor!.registered), ('Dr Meera Shah', 'Gujarat Medical Council G-31204'));
    expect(AnonQuestion.from({'id': 'x', 'via': 'elsewhere', 'asked_at': '2026-12-27T05:00:00Z'}), isNull);
    final page = DoctorPublicPage.from({
      'id': 'd1',
      'name': 'Dr Meera Shah',
      'bookable': true,
      'answers': [
        {
          'topic': 'Skin',
          'text': 'Is sunscreen needed indoors?',
          'answer': 'Near a window, yes.',
          'answered_at': '2026-12-26T05:00:00Z',
        },
      ],
    })!;
    expect((page.doctor.title, page.bookable, page.answers.single.topic), ('Dr Meera Shah', true, 'Skin'));
  });

  test('AQF-03 the phone takes out what points to the asker and keeps the rest exactly as typed (AQ-02)', () {
    final s = anonStrip(
      'I’m 22, Priya Sharma from Ahmedabad. Call 98765 43210 or priya@mail.com, born 12/03/2004, @priya_s. '
      'Is acne normal before exams?',
      names: const ['Priya', 'Sharma'],
    );
    expect(
      s.text,
      'I’m [age], [name] [name] from [place]. Call [number] or [taken out], born [date], [taken out]. '
      'Is acne normal before exams?',
    );
    expect(s.out, ['an email', 'a handle', 'a date', 'a number', 'your age', 'your name', 'a place']);
    // a question with nothing to take out stays exactly as typed
    expect(anonStrip('Does stress make a period late?').out, isEmpty);
    // and a question that's only taken-out parts isn't a question
    expect(anonLongEnough(anonStrip('9876543210 priya@mail.com').text), isFalse);
    expect(anonLongEnough('Is acne normal?'), isTrue);
  });

  test('AQF-04 a teen never sees the adult topics (AQ-04)', () {
    expect(anonTopics(teen: false), containsAll(['Sexual health', 'Pregnancy']));
    expect(anonTopics(teen: true), isNot(contains('Sexual health')));
    expect(anonTopics(teen: true), isNot(contains('Pregnancy')));
  });

  test('AQF-05 the stand-in keeps the server’s rules', () async {
    final s = MemoryAnonService();
    final q = (await s.ask(AnonVia.discover, 'Skin', 'Call 9876543210. Is acne normal?', share: true)).value!;
    expect((q.text, q.share), ('Call [number]. Is acne normal?', true));
    expect((await s.ask(AnonVia.her, 'Periods', 'Is a 40 day cycle normal?', share: true)).value!.share, isFalse);
    await s.ask(AnonVia.discover, 'Sleep', 'Is sleeping at 2 am bad for me?');
    expect((await s.ask(AnonVia.discover, 'Sleep', 'One more question here?')).word, 'too_many');
    expect((await s.ask(AnonVia.discover, 'Astrology', 'Is my sign bad?')).word, 'field_invalid');
    final teen = MemoryAnonService(teen: true);
    expect((await teen.ask(AnonVia.discover, 'Skin', 'Is acne normal for me?', share: true)).value!.share, isFalse);
    expect((await teen.ask(AnonVia.discover, 'Sexual health', 'A question here?')).word, 'field_invalid');

    final d = sampleAnon();
    expect((await d.waiting()).value!.map((q) => q.id), ['w1', 'w2', 'w3']);
    expect((await d.answer('w1', 'Too short')).word, 'field_invalid');
    expect((await d.answer('w1', 'Message me on 9876543210 for more.')).word, 'looks_like_patient');
    expect((await d.answer('w1', 'Hormones and sweat play a part in acne.')).ok, isTrue);
    expect((await d.answer('w1', 'Hormones and sweat play a part in acne.')).word, 'already_answered');
    d.woman = false;
    expect((await d.waiting()).value!.map((q) => q.id), ['w3']);
    expect((await d.answer('w2', 'A cycle can vary for many reasons.')).word, 'women_only');
  });
}
