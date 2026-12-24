// The network (deep 20): what the app reads from the server, the phone-side check for a patient's details (NET-03), and
// the referral rules end to end on the memory network, which keeps the server's own rules (NET-08, NET-15, NET-16).
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/network/network.dart';
import 'package:apnedoctors/features/network/network_memory.dart';

final _now = DateTime.utc(2026, 12, 23, 6);

void main() {
  group('NET-P01 reads exactly what the server sends', () {
    test('a card from net_people: the account, the doctor, the register', () {
      final p = NetPerson.parse({
        'id': 'u-bela',
        'doctor_id': 'd-bela',
        'kind': 'doctor',
        'name': 'Bela Iyer',
        'title': 'ENT surgeon',
        'council': 'Gujarat Medical Council',
        'registration_number': 'G-31907',
        'place': 'Iyer ENT Clinic',
        'city': 'Ahmedabad',
        'referrals': true,
      })!;
      expect(
        (p.id, p.doctorId, p.shown, p.registration, p.referrals),
        ('u-bela', 'd-bela', 'Dr Bela Iyer', 'G-31907', true),
      );
      final shop = NetPerson.parse({'id': 'u-shree', 'doctor_id': null, 'kind': 'pharmacy', 'name': 'Shree Medicals'})!;
      expect((shop.doctorId, shop.shown, shop.doctor), (null, 'Shree Medicals', false));
      expect(NetPerson.parse({'name': 'no id'}), isNull);
    });

    test('a conversation from thread_json: who, the last line, unread, read-only', () {
      final t = NetThread.parse({
        'id': 't1',
        'kind': 'pair',
        'title': 'Bela Iyer',
        'with': {'id': 'u-bela', 'kind': 'doctor', 'name': 'Bela Iyer'},
        'maker': false,
        'left': false,
        'read_only': false,
        'members': 2,
        'last': {'body': 'Tuesday works.', 'at': '2026-12-23T05:00:00Z', 'mine': false},
        'unread': 1,
      })!;
      expect(
        (t.group, t.other?.shown, t.lastBody, t.lastMine, t.unread, t.readOnly),
        (false, 'Dr Bela Iyer', 'Tuesday works.', false, 1, false),
      );
      final g = NetThread.parse({
        'id': 'g1',
        'kind': 'group',
        'title': 'ENT, Ahmedabad',
        'for_kinds': ['doctor', 'lab'],
        'maker': true,
        'members': 3,
        'last': {'body': null, 'at': '2026-12-23T05:00:00Z', 'mine': true},
      })!;
      expect((g.group, g.maker, g.lastBody), (true, true, null));
      expect(g.forKinds, ['doctor', 'lab']);
    });

    test('a referral from referral_json: the steps, the patient, only what was shared', () {
      final r = Referral.parse({
        'id': 'r1',
        'status': 'waiting_doctor',
        'why': 'Ear pain for two weeks.',
        'share': ['reason', 'plan'],
        'urgent': false,
        'times': ['2026-12-24T04:30:00Z'],
        'from': {'id': 'd-asha', 'full_name': 'Asha Rao', 'speciality': 'General physician'},
        'to': {'id': 'd-bela', 'full_name': 'Bela Iyer', 'registration_number': 'G-31907'},
        'patient': {'name': 'Priya Sharma', 'age': 21, 'for_self': true},
        'case': {
          'reason': 'Ear pain',
          'plan': {
            'items': [
              {'name': 'Paracetamol'},
            ],
          },
          'card': null,
        },
        'created_at': '2026-12-23T04:00:00Z',
        'expires_at': '2026-12-30T04:00:00Z',
      })!;
      expect(
        (r.status, r.from.shown, r.to.shown, r.patientFirst, r.patientAge),
        (RefStatus.waitingDoctor, 'Dr Asha Rao', 'Dr Bela Iyer', 'Priya', 21),
      );
      expect(r.share, {RefShare.reason, RefShare.plan});
      expect(r.casePlan, ['Paracetamol']);
      expect((r.caseShown, r.caseReason, r.caseCard), (true, 'Ear pain', null));
      expect(r.times.single, DateTime.utc(2026, 12, 24, 4, 30));
      // the patient's own copy carries no case
      final mine = Referral.parse({
        'id': 'r1',
        'status': 'waiting_patient',
        'why': 'x',
        'from': {},
        'to': {},
        'patient': {'name': 'Priya Sharma'},
        'case': null,
      })!;
      expect(mine.caseShown, isFalse);
      expect(mine.casePlan, isEmpty);
    });
  });

  group('NET-03 a patient\'s details are stopped on the phone before they are sent', () {
    for (final (text, what) in [
      ('Call her on 98250 12345', 'phone'),
      ('+91 98250-12345 is the son', 'phone'),
      ('Aadhaar 2345 6789 0123', 'aadhaar'),
      ('ABHA 91-2345-6789-0123', 'abha'),
      ('mail meera.shah@gmail.com', 'email'),
      ('born 12/03/1990', 'birth_date'),
    ]) {
      test('"$text" reads as $what', () => expect(looksLikePatient(text, now: _now), what));
    }
    for (final text in [
      'See her on 24/12/2026 at 10:30',
      'Token 14 at 10:30',
      'BP was 120/80 today',
      'Two patients with ear pain this week',
      'Are you seeing ENT referrals?',
    ]) {
      test('"$text" goes', () => expect(looksLikePatient(text, now: _now), isNull));
    }
    test('the words say what it looks like and what to do', () {
      expect(NetWords.refused('looks_like_patient', 'name'), contains('a patient’s name'));
      expect(NetWords.refused('looks_like_patient', 'phone'), contains('Share it through a referral'));
    });
  });

  group('the referral\'s steps, on the network\'s own rules', () {
    MemoryNetworkService net() => NetSample.pro();

    test('NET-16 a referral names the doctor\'s own id; their account is refused', () async {
      final n = net();
      final byAccount = await n.refer(visitId: 'v-ravi', toDoctor: 'nobody', why: 'Please see him.', share: const {});
      expect(byAccount.word, 'doctor_unavailable');
      final ok = await n.refer(visitId: 'v-ravi', toDoctor: 'd-bela', why: 'Please see him.', share: const {});
      expect((ok.ok, ok.value?.status, ok.value?.to.shown), (true, RefStatus.waitingPatient, 'Dr Bela Iyer'));
      final again = await n.refer(visitId: 'v-ravi', toDoctor: 'd-bela', why: 'Again.', share: const {});
      expect(again.word, 'already_referred');
      expect(
        (await n.refer(visitId: 'v-somebody', toDoctor: 'd-bela', why: 'x y', share: const {})).word,
        'not_your_patient',
      );
      expect(
        (await n.refer(visitId: 'v-ravi', toDoctor: 'd-anjali', why: 'x y', share: const {})).word,
        'self_referral',
      );
    });

    test('NET-08 nothing reaches the other doctor before the patient\'s yes; NET-15 only what was shared', () async {
      final n = net();
      final sent = await n.refer(
        visitId: 'v-ravi',
        toDoctor: 'd-bela',
        why: 'Ear pain for two weeks.',
        share: const {RefShare.plan},
      );
      final id = sent.value!.id;
      // as Bela: nothing yet
      n.me = 'd-bela';
      expect((await n.proReferrals()).value!.incoming.where((r) => r.id == id), isEmpty);
      // the patient says yes
      n.me = 'ravi';
      final yes = await n.answer(id, yes: true);
      expect(yes.value!.status, RefStatus.waitingDoctor);
      // now Bela sees it, with only the plan
      n.me = 'd-bela';
      final seen = (await n.proReferrals()).value!.incoming.firstWhere((r) => r.id == id);
      expect(seen.caseShown, isTrue);
      expect(seen.caseReason, isNull);
    });

    test('not now ends it; nobody else is told', () async {
      final n = net();
      final id = (await n.refer(visitId: 'v-ravi', toDoctor: 'd-bela', why: 'x y', share: const {})).value!.id;
      expect((await n.answer(id, yes: false)).value!.status, RefStatus.notNow);
      expect((await n.answer(id, yes: true)).word, 'referral_not_open');
      n.me = 'd-bela';
      expect((await n.proReferrals()).value!.incoming.where((r) => r.id == id), isEmpty);
    });

    test(
      'accepted with times, booked, the letter only once written',
      () => withClock(Clock.fixed(_now), () async {
        final n = net();
        final id = (await n.refer(visitId: 'v-ravi', toDoctor: 'd-bela', why: 'x y', share: const {})).value!.id;
        await n.answer(id, yes: true);
        n.me = 'd-bela';
        final times = [_now.add(const Duration(days: 1))];
        expect((await n.accept(id, times)).value!.status, RefStatus.accepted);
        n.me = 'ravi';
        final mine = (await n.mine()).value!.firstWhere((r) => r.id == id);
        expect((mine.status, mine.letter), (RefStatus.accepted, null));
        expect(mine.times, times);
        expect((await n.booked(id, 'v-new')).value!.status, RefStatus.booked);
      }),
    );

    test('a parent\'s okay first for a teen', () async {
      final n = NetSample.patient()..parentNeeded = true;
      expect((await n.answer('r-priya', yes: true)).word, 'parent_needed');
      expect(NetWords.referRefused('parent_needed'), contains('parent’s okay'));
    });
  });

  group('conversations, on the network\'s own rules', () {
    test('NET-03 the server stops a patient\'s name the phone can\'t know', () async {
      final n = NetSample.pro();
      final a = await n.send(NetSample.pairWithBela, 'Can you see Ravi Kumar on Tuesday?');
      expect((a.word, a.detail), ('looks_like_patient', 'name'));
      final ok = await n.send(NetSample.pairWithBela, 'Can you see two ear patients on Tuesday?');
      expect(ok.ok, isTrue);
    });

    test('NET-04 someone who left leaves the conversation read-only', () async {
      final n = NetSample.pro(gone: true);
      final c = (await n.read(NetSample.pairWithBela)).value!;
      expect((c.thread.readOnly, c.messages.length), (true, 2));
      expect((await n.send(NetSample.pairWithBela, 'Hello?')).word, 'read_only');
    });

    test('NET-05 a group takes only the kinds it\'s for; NET-06 removed sees nothing new', () async {
      final n = NetSample.pro();
      expect((await n.addToGroup(NetSample.groupId, NetSample.shree.id)).word, 'not_for_this_group');
      expect((await n.addToGroup(NetSample.groupId, NetSample.bela.id)).ok, isTrue);
      await n.removeFromGroup(NetSample.groupId, NetSample.bela.id);
      await withClock(Clock.fixed(DateTime.now().add(const Duration(minutes: 1))), () async {
        await n.send(NetSample.groupId, 'After Bela left');
      });
      n.me = NetSample.bela.id;
      final c = (await n.read(NetSample.groupId)).value!;
      expect(c.messages.map((m) => m.body), isNot(contains('After Bela left')));
      expect(c.thread.readOnly, isTrue);
    });

    test('only verified people are in the network', () async {
      final n = MemoryNetworkService(me: 'patient', notInNetwork: true);
      expect((await n.people()).word, 'not_in_network');
      expect(NetWords.refused('not_in_network'), NetWords.onlyVerified);
    });
  });
}
