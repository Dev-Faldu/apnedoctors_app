// MSG, messages with your doctor (MSGF-01 … MSGF-05): what the server sends read as it sends it, every call naming a
// deployed function with exactly its arguments, a reply late past the doctor's own time (MSG-01), the three prompts
// joined as the doctor reads them, the stand-in keeping the server's rules (PM-01 … PM-09 on the server) and the words.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart';

import '../support/book_driver.dart';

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

void main() {
  test('MSGF-01 the patient\'s and the doctor\'s side as the server sends them; a row it can\'t read is left out', () {
    final ds = msgDoctorsFrom([
      {
        'id': 'd1',
        'name': 'Asha Rao',
        'takes': true,
        'reply_hours': 24,
        'seen': '2026-11-30T05:00:00Z',
        'last': {'text': 'Keep it dry.', 'at': '2026-12-01T03:00:00Z', 'from_doctor': true},
        'unread': 1,
      },
      {'id': 'd2', 'name': 'Kiran Desai', 'takes': false, 'reply_hours': 48, 'last': null, 'unread': 0},
      {'name': 'no id'},
    ]);
    expect(
      [for (final d in ds) (d.id, d.takes, d.replyHours, d.unread, d.last?.fromDoctor)],
      [('d1', true, 24, 1, true), ('d2', false, 48, 0, null)],
    );
    final t = msgThreadFrom({
      'doctor': {'id': 'd1', 'name': 'Asha Rao', 'takes': true, 'reply_hours': 24},
      'messages': [
        {'id': 'm1', 'from_doctor': false, 'text': 'It spread.', 'at': '2026-12-01T02:00:00Z', 'seen_at': null},
        {'id': 'm2', 'from_doctor': true, 'text': 'Keep it dry.', 'at': '2026-12-01T03:00:00Z'},
        {'id': 'm3', 'from_doctor': false, 'text': 'no time'},
      ],
    })!;
    expect([for (final m in t.messages) m.id], ['m1', 'm2']);
    expect(msgThreadFrom({'messages': []}), isNull, reason: 'no doctor, no conversation');
    final mine = doctorMsgsFrom({
      'takes': true,
      'reply_hours': 72,
      'threads': [
        {
          'id': 't1',
          'name': 'Meera Joshi',
          'unread': 2,
          'waiting_since': '2026-12-01T02:00:00Z',
          'last': {'text': 'Still itchy', 'at': '2026-12-01T02:30:00Z', 'from_doctor': false},
        },
        {'name': 'no id'},
      ],
    });
    expect(
      (mine.takes, mine.replyHours, mine.threads.single.name, mine.threads.single.unread),
      (true, 72, 'Meera Joshi', 2),
    );
    expect(doctorMsgsFrom(null).threads, isEmpty);
    expect(doctorMsgThreadFrom({'id': 't1', 'name': 'Meera Joshi', 'messages': []})!.name, 'Meera Joshi');
    expect(doctorMsgThreadFrom({'name': 'no id'}), isNull);
  });

  test('MSGF-02 every call names a deployed function with exactly its arguments', () async {
    final fns = _serverFunctions();
    final sent = <(String, Map<String, Object?>)>[];
    final svc = SupabaseBookService.withRpc((fn, params) async {
      sent.add((fn, params));
      return switch (fn) {
        'msg_doctors' => [],
        'doctor_threads' => {'takes': false, 'reply_hours': 48, 'threads': []},
        _ => null,
      };
    });
    await svc.msgDoctors(person: 'ba');
    await svc.msgThread('d1', person: 'ba');
    await svc.msgSend('d1', 'It spread to my arm.', person: 'ba');
    await svc.doctorMsgs();
    await svc.doctorMsgThread('t1');
    await svc.doctorReply('t1', 'Keep it dry.');
    await svc.doctorSetMessages(on: true, hours: 24);
    expect(
      [for (final s in sent) s.$1],
      [
        'msg_doctors',
        'msg_thread',
        'msg_send',
        'doctor_threads',
        'doctor_thread',
        'doctor_reply',
        'doctor_set_messages',
      ],
    );
    for (final (fn, params) in sent) {
      expect(fns[fn], {...params.keys}, reason: fn);
    }
    expect(sent[2].$2, {'p_doctor': 'd1', 'p_text': 'It spread to my arm.', 'p_person': 'ba'});
    expect(sent.last.$2, {'p_on': true, 'p_hours': 24});
  });

  test('MSGF-03 MSG-01 a reply late past the doctor\'s own time; the three prompts as the doctor reads them', () {
    const d = MsgDoctor(id: 'd1', name: 'Asha Rao', takes: true, replyHours: 24);
    final at = DateTime.utc(2026, 12, 1, 4);
    Msg mine(int h) => Msg(
      fromDoctor: false,
      text: 'x',
      at: at.add(Duration(hours: h)),
    );
    expect(noReplyInTime(MsgThread(doctor: d, messages: [mine(0)]), at.add(const Duration(hours: 23))), isFalse);
    expect(
      noReplyInTime(MsgThread(doctor: d, messages: [mine(0), mine(20)]), at.add(const Duration(hours: 25))),
      isTrue,
      reason: 'counted from the first message still waiting',
    );
    final answered = [mine(0), Msg(fromDoctor: true, text: 'ok', at: at.add(const Duration(hours: 2)))];
    expect(noReplyInTime(MsgThread(doctor: d, messages: answered), at.add(const Duration(days: 3))), isFalse);
    expect(noReplyInTime(MsgThread(doctor: d, messages: const []), at), isFalse);
    expect(
      writeClearly(happening: ' The rash spread ', since: 'yesterday', tried: '', more: 'Is that okay?'),
      'What’s happening: The rash spread\nSince when: yesterday\nIs that okay?',
    );
    expect(writeClearly(), '');
  });

  test(
    'MSGF-04 the stand-in keeps the server\'s rules: seen first, taking messages, ten a day, her own only',
    () async {
      final asha = ashaRao();
      final book = FakeBookService(
        visits: [visitOf(asha, bookNow.subtract(const Duration(days: 2)), status: VisitStatus.done)],
      );
      expect(await book.msgSend(kiranDesai().id, 'Hello'), 'not_your_doctor');
      expect(await book.msgSend(asha.id, 'Hello'), 'not_taking');
      book.takesMessages[asha.id] = 24;
      expect(await book.msgSend(asha.id, '   '), 'field_invalid');
      for (var i = 0; i < 10; i++) {
        expect(await book.msgSend(asha.id, 'Message $i'), isNull);
      }
      expect(await book.msgSend(asha.id, 'One more'), 'too_many');
      final mine = await book.doctorMsgs();
      expect((mine.takes, mine.threads.single.name, mine.threads.single.unread), (true, 'Priya Sharma', 10));
      expect(await book.doctorReply(mine.threads.single.id, 'Come in tomorrow.'), isNull);
      final t = await book.msgThread(asha.id);
      expect(t!.messages.last.fromDoctor, isTrue);
      expect((await book.msgDoctors()).single.unread, 0, reason: 'opening the conversation reads the reply');
      expect(await book.doctorSetMessages(on: true, hours: 12), 'field_invalid');
    },
  );

  test('MSGF-05 the words: how quickly they reply, every refusal said, no reply in time', () {
    expect(MsgCopy.takes(24), 'Usually replies within a day');
    expect(MsgCopy.takes(72), 'Usually replies within 72 hours');
    for (final w in ['not_your_doctor', 'not_taking', 'parent_needed', 'consent_needed', 'field_invalid', 'too_many']) {
      expect(MsgCopy.refused(w), isNot(MsgCopy.refused('failed')), reason: w);
    }
    expect(MsgCopy.noReply('Asha Rao', 24), 'Asha Rao hasn’t replied in their usual day. A visit is quicker.');
    expect(MsgCopy.replyRule, contains('Only you write replies'));
  });
}
