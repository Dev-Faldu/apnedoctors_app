// DID and WORK on the phone (DIDF-01 … DIDF-05, WRK-01 … WRK-04): the agent's log as `my_ai_log` sends it, every
// call naming a deployed function with exactly its arguments, the windows of Undo (DID-01), whose a step was (DID-02),
// why one failed and where to try again (DID-03), the plan card's Undo through the server, and the desk built only from
// the account's own reads.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/agent/agent.dart';
import 'package:apnedoctors/features/book/book.dart' show Msg, MsgDoctor;
import 'package:apnedoctors/features/companion/agent.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/companion/did.dart';
import 'package:apnedoctors/features/companion/plan_card.dart';
import 'package:apnedoctors/features/companion/work.dart';
import 'package:apnedoctors/features/network/network.dart' show Referral;
import 'package:apnedoctors/features/partners/homecare.dart';
import 'package:apnedoctors/features/partners/lab.dart';
import 'package:apnedoctors/features/partners/orders.dart' show PharmacyOrder;
import 'package:apnedoctors/screens/sample_agent.dart';

/// Every public function the migrations create, with its argument names.
Map<String, Set<String>> _serverFunctions() {
  final out = <String, Set<String>>{};
  final files = Directory('../../supabase/migrations').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final re = RegExp(r'create (?:or replace )?function public\.(\w+)\s*\(([^)]*)\)', caseSensitive: false);
  for (final f in files) {
    for (final m in re.allMatches(f.readAsStringSync())) {
      out[m[1]!] = {
        for (final p in m[2]!.split(','))
          if (p.trim().isNotEmpty) p.trim().split(RegExp(r'\s+')).first,
      };
    }
  }
  return out;
}

final _now = DateTime.utc(2026, 12, 28, 4, 30); // 10:00 am in India

Map<String, Object?> _row(
  String id, {
  String intent = 'book',
  String outcome = 'done',
  DateTime? at,
  Map<String, Object?>? person,
  String? kind,
  List<String> refs = const [],
  DateTime? until,
  String? reason,
  String? undoes,
  DateTime? undoneAt,
  Map<String, Object?>? visit,
}) => {
  'id': id,
  'intent': intent,
  'summary': 'Booked token 9 with Dr Asha Rao',
  'outcome': outcome,
  'at': (at ?? _now.subtract(const Duration(hours: 1))).toIso8601String(),
  'person': person,
  'ref_kind': kind,
  'ref_ids': refs,
  'undo_until': until?.toIso8601String(),
  'reason': reason,
  'undoes': undoes,
  'undone_at': undoneAt?.toIso8601String(),
  'visit': visit,
};

void main() {
  test('DIDF-01 every call names a deployed function with exactly its arguments', () async {
    final fns = _serverFunctions();
    final sent = <(String, Set<String>)>[];
    final svc = SupabaseCompanionService.withRpc((fn, params) async {
      sent.add((fn, {...params.keys}));
      return switch (fn) {
        'log_ai_step' => 'a1',
        'my_ai_log' => <Object>[],
        _ => {'undone': true},
      };
    });
    expect(
      await svc.logStep(
        intent: 'book',
        summary: 'Booked',
        outcome: 'failed',
        personId: 'p1',
        refKind: 'doctor',
        refIds: const ['d1'],
        reason: 'time_taken',
      ),
      'a1',
    );
    expect(await svc.aiLog(), isEmpty);
    expect(await svc.undoStep('a1'), isNull);
    for (final (fn, args) in sent) {
      expect(fns.containsKey(fn), isTrue, reason: '$fn is not a deployed function');
      expect(args, fns[fn], reason: '$fn takes ${fns[fn]}, the app sends $args');
    }
    expect(sent.map((s) => s.$1), ['log_ai_step', 'my_ai_log', 'undo_ai_step']);
  });

  test('DIDF-02 the log is read as the server sends it; Undo only inside its window (DID-01)', () {
    final steps = aiStepsFrom([
      _row(
        'a1',
        kind: 'visit',
        refs: ['v1'],
        until: _now.add(const Duration(days: 2)),
        visit: {'starts_at': _now.add(const Duration(days: 2, minutes: 15)).toIso8601String(), 'status': 'booked'},
      ),
      _row(
        'a2',
        kind: 'visit',
        refs: ['v2'],
        until: _now.subtract(const Duration(minutes: 1)),
        visit: {'starts_at': _now.add(const Duration(minutes: 14)).toIso8601String(), 'status': 'booked'},
      ),
      _row('a3', intent: 'mark_dose', kind: 'doses', refs: ['d1'], until: _now.add(const Duration(hours: 3))),
      {'id': 'broken'},
    ]);
    expect(steps.map((s) => s.id), ['a1', 'a2', 'a3'], reason: 'a row without its words is skipped');
    final (a1, a2, a3) = (steps[0], steps[1], steps[2]);
    expect((a1.canUndo(_now), a1.pastWindow(_now)), (true, false));
    expect((a2.canUndo(_now), a2.pastWindow(_now)), (false, true));
    expect(DidWords.pastWindow(a2), contains('Cancel it from your token'));
    expect(a3.canUndo(_now), isTrue);
    expect(a1.visitStatus, 'booked');
    expect(a1.refIds, ['v1']);
  });

  test('DIDF-03 someone you manage is under their name; an undo line folds into the line it undid (DID-02)', () {
    final steps = aiStepsFrom([
      _row('a1', person: {'id': 'ba', 'name': 'Savitaben Shah'}, intent: 'mark_dose'),
      _row('a2', undoneAt: _now),
      _row('a3', outcome: 'undone', undoes: 'a2', at: _now),
      _row('a4', outcome: 'failed', reason: 'time_taken', kind: 'doctor', refs: ['d1']),
      _row('a5'),
    ]);
    final groups = didGroups(steps);
    expect(groups.map((g) => g.personName), [null, 'Savitaben Shah'], reason: 'yours first');
    expect(groups.first.done.map((s) => s.id), ['a5']);
    expect(groups.first.notDone.map((s) => s.id).toSet(), {'a2', 'a4'}, reason: 'the undo line itself is folded');
    expect(groups.last.done.single.id, 'a1');
    expect(DidWords.forWhom('Savitaben Shah'), 'For Savitaben');
  });

  test('DIDF-04 a failed step says why and where to try again (DID-03)', () {
    final s = aiStepsFrom([
      _row('a1', outcome: 'failed', reason: 'time_taken', kind: 'doctor', refs: ['d1']),
    ]).single;
    expect(DidWords.reason(s.reason), 'That token was taken by someone else just before.');
    expect(s.tryAgainAt, 'F5');
    expect(DidWords.reason('something_new'), 'It didn’t go through.', reason: 'never a code on screen');
    final dose = aiStepsFrom([_row('a2', intent: 'mark_dose', outcome: 'failed', reason: 'failed')]).single;
    expect(dose.tryAgainAt, 'MD1');
    expect(DidWords.refusal('undo_window_passed'), 'Too late to undo this one now.');
  });

  testWidgets('DIDF-05 the plan card logs what a step touched, and Undo runs on the server once it is logged', (
    tester,
  ) async {
    final logged = <(String, AgentOutcome?)>[];
    final undone = <String>[];
    var cardUndo = 0;
    final p = Proposal(
      intent: 'book',
      title: 'Token 9 with Dr Asha Rao',
      yes: 'Book it',
      personId: 'ba',
      run: () async => AgentOutcome(
        ok: true,
        text: 'Booked.',
        ref: const AgentRef('visit', ['v1']),
        undo: () async {
          cardUndo++;
          return null;
        },
      ),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PlanCard(
          proposal: p,
          onLink: (_) {},
          onLog: (p, outcome, o) async {
            logged.add((outcome, o));
            return 'log-1';
          },
          onUndo: (id) async {
            undone.add(id);
            return null;
          },
        ),
      ),
    );
    await tester.tap(find.text('Book it'));
    await tester.pumpAndSettle();
    expect(logged.single.$1, 'done');
    expect(logged.single.$2?.ref?.kind, 'visit');
    expect(logged.single.$2?.ref?.ids, ['v1']);
    expect(p.personId, 'ba');
    await tester.tap(find.text(AgentCopy.undo));
    await tester.pumpAndSettle();
    expect(undone, ['log-1'], reason: 'the server undoes it and keeps a new line');
    expect(cardUndo, 0, reason: 'not undone twice');
    expect(logged.length, 1, reason: 'the server writes the undone line, not the card');
  });

  group('WORK', () {
    PharmacyOrder order(String status, {String forName = 'Priya Sharma'}) => PharmacyOrder.from({
      'id': 'o-$status',
      'prescription_id': 'rx',
      'status': status,
      'sent_at': _now.subtract(const Duration(hours: 2)).toIso8601String(),
      'pharmacy': {'id': 'ph', 'name': 'Shree Medical'},
      'for': forName,
    })!;

    LabOrderMine lab(LabStatus s, {String how = 'home'}) => LabOrderMine(
      id: 'l-${s.name}',
      status: s,
      how: how,
      day: DateTime.utc(2026, 12, 29),
      slot: '07-09',
      forName: 'Priya Sharma',
      sentAt: _now.subtract(const Duration(hours: 3)),
      lab: (id: 'lab', name: 'Pathcare Labs', city: null, nabl: null),
    );

    Referral ref(String status) => Referral.parse({
      'id': 'r-$status',
      'status': status,
      'why': 'A second look',
      'from': {'id': 'd1', 'full_name': 'Asha Rao'},
      'to': {'id': 'd2', 'full_name': 'Ravi Iyer'},
      'patient': {'name': 'Priya Sharma', 'for_self': true},
      'times': [if (status == 'accepted') _now.add(const Duration(days: 1)).toIso8601String()],
      'created_at': _now.subtract(const Duration(days: 1)).toIso8601String(),
    })!;

    test('WRK-01 what needs you, what is moving and with whom, only from the account’s own reads', () {
      final items = workDesk(
        WorkReads(
          orders: [order('sent'), order('ready'), order('handed_over'), order('declined')],
          labs: [lab(LabStatus.accepted), lab(LabStatus.testing), lab(LabStatus.signed)],
          referrals: [ref('waiting_patient'), ref('waiting_doctor'), ref('accepted'), ref('withdrawn')],
          messages: [
            MsgDoctor(
              id: 'd1',
              name: 'Asha Rao',
              takes: true,
              replyHours: 48,
              last: Msg(fromDoctor: false, text: 'Better today', at: _now.subtract(const Duration(hours: 5))),
            ),
            MsgDoctor(
              id: 'd3',
              name: 'Meera Shah',
              takes: true,
              replyHours: 24,
              unread: 1,
              last: Msg(fromDoctor: true, text: 'Come on Monday', at: _now.subtract(const Duration(hours: 1))),
            ),
          ],
        ),
        now: _now,
        myName: 'Priya Sharma',
      );
      String g(String key) => items.firstWhere((i) => i.key == key).group.name;
      expect(g('order:o-sent'), 'moving');
      expect(items.firstWhere((i) => i.key == 'order:o-sent').waitsOn, 'Shree Medical');
      expect(g('order:o-ready'), 'needsYou');
      expect(items.firstWhere((i) => i.key == 'order:o-ready').opens, 'PICKUP');
      expect(g('order:o-declined'), 'needsYou', reason: 'a declined order leaves her without medicines');
      expect(items.where((i) => i.key == 'order:o-handed_over'), isEmpty, reason: 'done is not a job');
      expect(g('lab:l-accepted'), 'needsYou');
      expect(items.firstWhere((i) => i.key == 'lab:l-accepted').opens, 'M7');
      expect(g('lab:l-testing'), 'moving');
      expect(items.where((i) => i.key == 'lab:l-signed'), isEmpty);
      expect(g('ref:r-waiting_patient'), 'needsYou');
      expect(items.firstWhere((i) => i.key == 'ref:r-waiting_patient').opens, 'REFYES');
      expect(g('ref:r-waiting_doctor'), 'moving');
      expect(items.firstWhere((i) => i.key == 'ref:r-waiting_doctor').waitsOn, 'Ravi Iyer');
      expect(g('ref:r-accepted'), 'needsYou', reason: 'times offered: hers to pick');
      expect(items.where((i) => i.key == 'ref:r-withdrawn'), isEmpty);
      expect(g('msg:d1'), 'moving');
      expect(items.firstWhere((i) => i.key == 'msg:d1').line, contains('within 48 hours'));
      expect(g('msg:d3'), 'needsYou');
      expect(items.every((i) => i.whose == null), isTrue);
    });

    test('WRK-02 someone you manage is under their name, and the agent’s loops keep their owner', () {
      final loops = SampleAgent.day.loopsAt(SampleAgent.morning);
      final items = workDesk(
        WorkReads(
          loops: loops,
          homeCare: [
            MyCareVisit(
              id: 'c1',
              agency: 'CareNest',
              orgId: 'o',
              forName: 'Ba',
              name: 'Dressing change',
              day: DateTime.utc(2026, 12, 28),
              slot: '17-19',
              status: CareStatus.confirmed,
              nurse: 'Sunita',
            ),
          ],
        ),
        now: _now,
        myName: 'Priya',
      );
      final care = items.firstWhere((i) => i.key == 'care:c1');
      expect((care.whose, care.group, care.waitsOn), ('Ba', WorkGroup.moving, 'CareNest'));
      expect(care.line, startsWith('Sunita comes'));
      for (final l in loops.where((l) => l.live)) {
        final i = items.firstWhere((i) => i.key == 'loop:${l.id}');
        expect(i.group, l.owner == Owner.you ? WorkGroup.needsYou : WorkGroup.moving);
        expect(i.whose, l.whose.me ? null : l.whose.name);
      }
      final parts = deskParts(items);
      expect(parts.first.whose, isNull, reason: 'yours first');
      expect(parts.map((p) => p.whose), contains('Ba'));
    });

    test('WRK-03 done this week is the agent’s own done lines, never undone or older ones', () {
      final steps = aiStepsFrom([
        _row('a1'),
        _row('a2', undoneAt: _now),
        _row('a3', outcome: 'undone', undoes: 'a2'),
        _row('a4', at: _now.subtract(const Duration(days: 8))),
        _row('a5', outcome: 'failed'),
      ]);
      final done = workDesk(
        WorkReads(steps: steps),
        now: _now,
        myName: 'Priya',
      ).where((i) => i.group == WorkGroup.done);
      expect(done.map((i) => i.step?.id), ['a1']);
      expect(done.single.opens, 'DID');
    });

    test('WRK-04 a source that can’t be read keeps its last read; nothing read is said so', () {
      final first = WorkReads(orders: [order('sent')], steps: const []);
      final next = const WorkReads(steps: []).over(first);
      expect(next.orders?.single.id, 'o-sent');
      expect(const WorkReads().none, isTrue);
      expect(first.none, isFalse);
      expect(
        workDesk(const WorkReads(), now: _now, myName: 'Priya'),
        isEmpty,
        reason: 'an empty desk is empty',
      );
    });
  });
}
