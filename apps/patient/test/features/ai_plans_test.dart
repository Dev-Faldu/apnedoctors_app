// The assistant only for a paid plan, with limits like Anthropic's (founder, 2026-12-27): what the app reads from the
// server and how it says it. AIPF-01 … AIPF-04, AIPF-07 (AIPF-05 and AIPF-08 are on AI settings, AIPF-06 in Ask).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/today/today.dart';

void main() {
  test('AIPF-01 no plan and a spent limit are read as the server sends them, in Ask and on the card', () {
    expect((askAnswerFrom({'kind': 'needs_plan'}) as AskProblem).word, 'needs_plan');
    final l = askAnswerFrom({'kind': 'limit', 'which': 'week', 'resets_at': '2026-12-31T09:30:00+00:00'}) as AskProblem;
    expect((l.word, l.which, l.resetsAt), ('limit', 'week', DateTime.utc(2026, 12, 31, 9, 30)));
    final odd = askAnswerFrom({'kind': 'limit', 'which': 'year'}) as AskProblem;
    expect((odd.which, odd.resetsAt), ('window', null));
    expect((cardReadFrom({'kind': 'needs_plan'}) as CardReadProblem).word, 'needs_plan');
    final c =
        cardReadFrom({'kind': 'limit', 'which': 'window', 'resets_at': '2026-12-27T14:10:00Z'}) as CardReadProblem;
    expect((c.word, c.which, c.resetsAt), ('limit', 'window', DateTime.utc(2026, 12, 27, 14, 10)));
  });

  test('AIPF-02 your plan and its limits as my_ai_usage sends them: shares only, never money', () {
    expect(aiUseFrom({'plan': null}).plan, isNull);
    expect(aiUseFrom('x').plan, isNull);
    expect(aiUseFrom({'plan': 'gold'}).plan, isNull);
    final u = aiUseFrom({
      'plan': 'pro',
      'ends_at': '2027-01-26T10:00:00+00:00',
      'cancelled': true,
      'session': {'used': 140, 'resets_at': '2026-12-27T14:10:00+00:00'},
      'week': {'used': 20, 'resets_at': null},
    });
    expect((u.plan, u.cancelled, u.endsAt), ('pro', true, DateTime.utc(2027, 1, 26, 10)));
    expect((u.session.used, u.session.resetsAt), (100, DateTime.utc(2026, 12, 27, 14, 10)));
    expect((u.week.used, u.week.resetsAt), (20, null));
  });

  test('AIPF-03 the words: how much is used, when it resets, which limit is spent', () {
    final now = DateTime.utc(2026, 12, 27, 6); // 11:30 am in India
    expect(
      AiPlanCopy.used(AiLimit(used: 26, resetsAt: DateTime.utc(2026, 12, 27, 10, 10)), now),
      '26% used · resets at 3:40 pm',
    );
    expect(
      AiPlanCopy.used(AiLimit(used: 20, resetsAt: DateTime.utc(2027, 1, 1, 4)), now),
      '20% used · resets Fri 1 Jan, 9:30 am',
    );
    expect(AiPlanCopy.used(const AiLimit(), now), AiPlanCopy.fresh);
    expect(
      AiPlanCopy.spent('window', DateTime.utc(2026, 12, 27, 10, 10), now),
      'You’ve used this window’s questions. More at 3:40 pm. SOS works any time.',
    );
    expect(
      AiPlanCopy.spent('week', DateTime.utc(2026, 12, 28, 4), now),
      'You’ve used this week’s questions. More tomorrow, 9:30 am. SOS works any time.',
    );
    expect(AiPlanCopy.plan(AiUse(plan: 'plus', endsAt: DateTime.utc(2027, 1, 26, 6)), now), 'Plus, renews Tue 26 Jan');
    expect(
      AiPlanCopy.plan(AiUse(plan: 'family', endsAt: DateTime.utc(2026, 12, 28, 6), cancelled: true), now),
      'Family, ends tomorrow',
    );
    // never a judging word or fake urgency
    for (final w in [AiPlanCopy.comesWith, AiPlanCopy.payingSoon, AiPlanCopy.cardByHand]) {
      expect(w, isNot(matches(RegExp(r'hurry|only \d|last chance|now!', caseSensitive: false))));
    }
  });

  test('AIPF-04 the app reads the deployed function, and the server sends exactly the kinds the app reads', () {
    final app = File('lib/features/companion/companion.dart').readAsStringSync();
    expect(app, contains("_rpc('my_ai_usage')"));
    final sql = File('../../supabase/migrations/20261227120000_ai_plans.sql').readAsStringSync();
    expect(sql, contains('create function public.my_ai_usage()'));
    expect(sql, contains('grant execute on function public.my_ai_usage() to authenticated;'));
    final ask = File('../../supabase/functions/ask/assistant.ts').readAsStringSync();
    expect(ask, contains("body: { kind: 'needs_plan' }"));
    expect(ask, contains("kind: 'limit', which: x.why, resets_at:"));
  });

  test(
    'AIPF-07 the model you pick, your credit and a family\'s pool, as the server sends them; Deepest asks for credit',
    () {
      final u = aiUseFrom({
        'plan': 'family',
        'session': {'used': 10, 'resets_at': null},
        'week': {'used': 4, 'resets_at': null},
        'model': 'claude-sonnet-5-6',
        'models': [
          {'id': 'claude-haiku-5-5', 'label': 'Fast', 'faster': 1},
          {'id': 'claude-sonnet-5-6', 'label': 'Deeper', 'faster': 20},
          {'id': 'claude-opus-5-6', 'label': 'Deepest', 'faster': 40},
          {'id': 7},
        ],
        'credit_rupees': 97.21,
        'shared_by': 'Priya',
        'members': null,
      });
      expect(u.model, 'claude-sonnet-5-6');
      expect(u.models.map((m) => (m.label, m.faster)).toList(), [('Fast', 1), ('Deeper', 20), ('Deepest', 40)]);
      expect((u.creditRupees, u.sharedBy, u.members), (97.21, 'Priya', null));
      // no plan still says what credit is yours
      expect(aiUseFrom({'plan': null, 'credit_rupees': 12.5}).creditRupees, 12.5);
      final f = familyPlanFrom({
        'family': true,
        'room': 3,
        'on': [
          {'link_id': 'l1', 'name': 'Papa'},
        ],
        'can_add': [
          {'link_id': 'l2', 'name': 'Ba'},
          {'name': 'nobody'},
        ],
      });
      expect((f.room, f.on.single.name, f.canAdd.single.linkId), (3, 'Papa', 'l2'));
      expect(familyPlanFrom({'family': false}).family, isFalse);
      expect(AiPlanCopy.peopleLine(f), 'Papa · 3 more can join');
      expect(AiPlanCopy.modelLine(u.models.first), 'Quick answers for every day.');
      expect(AiPlanCopy.modelLine(u.models[1]), 'Thinks deeper. Uses your plan’s limits about 20 times faster.');
      expect(AiPlanCopy.extraLine(0), contains('switches on soon'));
      expect(AiPlanCopy.extraLine(97.21), startsWith('₹97.21 of credit left.'));
      expect((askAnswerFrom({'kind': 'needs_credit'}) as AskProblem).word, 'needs_credit');
      expect((cardReadFrom({'kind': 'needs_credit'}) as CardReadProblem).word, 'needs_credit');
      // every call names a deployed function with exactly its arguments
      final app = File('lib/features/companion/companion.dart').readAsStringSync();
      final extra = File('../../supabase/migrations/20261227130000_ai_extra_usage.sql').readAsStringSync();
      final pool = File('../../supabase/migrations/20261227140000_ai_family_pool.sql').readAsStringSync();
      expect(app, contains("_write('set_ai_model', {'model': id})"));
      expect(extra, contains('create function public.set_ai_model(model text)'));
      expect(app, contains("_rpc('family_plan')"));
      expect(app, contains("_write('family_plan_set', {'link_id': linkId, 'on_plan': on})"));
      expect(pool, contains('create function public.family_plan_set(link_id uuid, on_plan boolean)'));
      expect(app, contains("_write('family_plan_leave', const {})"));
      expect(pool, contains('create function public.family_plan_leave()'));
      final ask = File('../../supabase/functions/ask/assistant.ts').readAsStringSync();
      expect(ask, contains("body: { kind: 'needs_credit' }"));
    },
  );
}
