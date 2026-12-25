// READY, X5 and X7 on the account (VQF-01 … VQF-06): `my_questions` read as the server sends it, every call naming a
// deployed function with exactly its arguments, the doctor running late from the live queue, which doctor READY opens
// on, the brief's questions, and the stand-in keeping the server's rules (VQ-01 … VQ-07 on the server).
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/atlas.dart';

import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/screens/patient/p2_ready_live.dart';

import '../support/book_driver.dart';
import '../support/harness.dart';

/// Every public function the migrations create, with its parameters' names.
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

QueueLive _queue(DateTime turnAt) => QueueLive(
  ahead: 2,
  waitMinutes: 30,
  turnAt: turnAt,
  beThereBy: turnAt.subtract(const Duration(minutes: 15)),
  asOf: bookNow,
);

void main() {
  test('VQF-01 my_questions as the server sends it; a row it can\'t read is left out', () {
    final v = questionsFrom({
      'doctors': [
        {'id': 'd1', 'name': 'Asha Rao', 'next': '2026-12-03T04:30:00Z'},
        {'id': 'd2', 'name': 'Kiran Desai', 'next': null},
        {'name': 'no id'},
      ],
      'questions': [
        {
          'id': 'q2',
          'doctor_id': 'd1',
          'doctor': 'Asha Rao',
          'text': 'Can I travel next week?',
          'at': '2026-12-01T05:00:00Z',
          'asked_at': null,
        },
        {
          'id': 'q1',
          'doctor_id': 'd1',
          'doctor': 'Asha Rao',
          'text': 'Is the rash spreading?',
          'at': '2026-11-20T05:00:00Z',
          'asked_at': '2026-11-21T06:00:00Z',
        },
        {'id': 'q0', 'doctor_id': 'd1', 'text': '   ', 'at': '2026-11-20T05:00:00Z'},
      ],
    });
    expect(
      [for (final d in v.doctors) (d.id, d.name, d.next != null)],
      [('d1', 'Asha Rao', true), ('d2', 'Kiran Desai', false)],
    );
    expect([for (final q in v.questions) (q.id, q.askedAt != null)], [('q2', false), ('q1', true)]);
    expect(questionsFrom(null).doctors, isEmpty);
    expect(
      briefQuestionsFrom([
        {'text': 'Is the rash spreading?', 'at': '2026-11-20T05:00:00Z'},
        {'text': ''},
        'junk',
      ]),
      ['Is the rash spreading?'],
    );
  });

  test('VQF-02 every call names a deployed function with exactly its arguments', () async {
    final fns = _serverFunctions();
    final sent = <(String, Map<String, Object?>)>[];
    final svc = SupabaseBookService.withRpc((fn, params) async {
      sent.add((fn, params));
      return fn == 'my_questions' ? {'doctors': [], 'questions': []} : null;
    });
    await svc.questions(person: 'ba');
    await svc.saveQuestion('d1', 'Can I travel?', person: 'ba');
    await svc.deleteQuestion('q1');
    expect([for (final s in sent) s.$1], ['my_questions', 'save_question', 'delete_question']);
    for (final (fn, params) in sent) {
      expect(fns[fn], {...params.keys}, reason: fn);
    }
    expect(sent[1].$2, {'p_doctor': 'd1', 'p_text': 'Can I travel?', 'p_person': 'ba'});
    // the doctor's brief reads the questions by the visit's id, as the function takes it
    expect(fns['brief_questions'], {'visit_id'});
  });

  test('VQF-03 X5: the doctor running late from the live queue, 20 minutes or more, in five-minute steps', () {
    final d = ashaRao();
    final starts = bookNow.add(const Duration(hours: 1));
    final v = visitOf(d, starts);
    expect(doctorLateBy(v, _queue(starts)), isNull, reason: 'on time');
    expect(doctorLateBy(v, _queue(starts.add(const Duration(minutes: 19)))), isNull);
    expect(doctorLateBy(v, _queue(starts.add(const Duration(minutes: 38)))), 40);
    expect(doctorLateBy(v, _queue(starts.add(const Duration(minutes: 22)))), 20);
    final inRoom = visitOf(d, starts, status: VisitStatus.inRoom);
    expect(doctorLateBy(inRoom, _queue(starts.add(const Duration(minutes: 40)))), isNull, reason: 'already in');
    expect(BookCopy.doctorLate('Asha Rao', 40), 'Asha Rao is running about 40 min late.');
  });

  test('VQF-04 READY opens on the visit you follow, else the soonest next visit, else the first doctor', () {
    final v = QuestionsView(
      doctors: [
        const AskDoctor(id: 'd2', name: 'Kiran Desai'),
        AskDoctor(id: 'd1', name: 'Asha Rao', next: bookNow.add(const Duration(days: 2))),
        AskDoctor(id: 'd3', name: 'Kavya Iyer', next: bookNow.add(const Duration(days: 1))),
      ],
    );
    expect(readyDoctor(v, following: 'd1'), 'd1');
    expect(readyDoctor(v), 'd3');
    expect(
      readyDoctor(
        const QuestionsView(
          doctors: [AskDoctor(id: 'd2', name: 'Kiran Desai')],
        ),
      ),
      'd2',
    );
    expect(readyDoctor(const QuestionsView()), isNull);
    expect(readyDoctor(v, following: 'gone'), 'd3', reason: 'a doctor not in the list');
  });

  test('VQF-05 the stand-in keeps the server\'s rules: your own doctor, as typed, once, ten at most', () async {
    final d = ashaRao();
    final svc = FakeBookService(doctors: [d], visits: [visitOf(d, bookNow.add(const Duration(days: 1)))]);
    expect(await svc.saveQuestion('nobody', 'Can I travel?'), 'not_your_doctor');
    expect(await svc.saveQuestion(d.id, 'ok'), 'field_invalid');
    expect(await svc.saveQuestion(d.id, '  Can I travel next week?  '), isNull);
    expect(await svc.saveQuestion(d.id, 'can i travel next week?'), isNull);
    expect(svc.savedQuestions.single.text, 'Can I travel next week?');
    for (var n = 0; n < 9; n++) {
      expect(await svc.saveQuestion(d.id, 'Question number $n'), isNull);
    }
    expect(await svc.saveQuestion(d.id, 'One more'), 'too_many');
    final mine = await svc.questions();
    expect((mine.doctors.single.name, mine.questions.length), (d.name, 10));
    expect(await svc.questions(person: 'ba'), isA<QuestionsView>());
    expect((await svc.questions(person: 'ba')).questions, isEmpty, reason: 'someone you manage keeps their own');
    expect(await svc.deleteQuestion(svc.savedQuestions.first.id), isNull);
    expect(await svc.deleteQuestion('gone'), 'not_found');
  });

  test('VQF-06 the words: refusals say what to do next; X7 names whose desk it is', () {
    expect(BookCopy.questionRefused('too_many'), 'Ten questions are waiting for this doctor. Delete one first.');
    expect(BookCopy.questionRefused('not_your_doctor'), BookCopy.noDoctors);
    expect(BookCopy.questionRefused('anything'), contains('Check your connection'));
    expect(
      BookCopy.otherDesk('Desai Skin Care', 'Rao Clinic'),
      'This is Desai Skin Care’s desk. Your token is at Rao Clinic.',
    );
  });

  testWidgets('VQF-07 the doctor reads their questions in the brief, as typed, after their words', (tester) async {
    final e = allScreens.firstWhere((x) => x.id == 'P15');
    await tester.pumpWidget(
      phone(
        Navigator(
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => PorcelainScope(
              mode: PorcelainMode.day,
              child: Builder(builder: e.build),
            ),
          ),
        ),
        reducedMotion: true,
        overrides: [
          onlineProvider.overrideWith((ref) => Stream.value(true)),
          launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Their questions for you'), findsOneWidget);
    expect(find.text('“Can I keep going to the gym?”'), findsOneWidget);
  });
}
