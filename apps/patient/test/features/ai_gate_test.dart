// The phone's own gate before anything typed goes to the assistant (AIG-01–AIG-04): crisis words first, then only an
// account with a paid plan or credit, whatever the server answers (an older server can't answer someone without a plan).
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/companion/ai_gate.dart';
import 'package:apnedoctors/features/today/today.dart';

void main() {
  test('AIG-01 crisis words get the numbers on the phone, with no plan and signed out too', () {
    final g = aiGateFrom(words: 'I want to end my life', signedIn: false, usage: null)!;
    expect(g['kind'], 'screen');
    expect(g['call'], contains('14416'));
    final a = askAnswerFrom(g);
    expect(a, isA<AskScreened>());
  });

  test('AIG-02 no plan and no credit: nothing is sent, the plan line shows', () {
    final g = aiGateFrom(words: 'which doctor for a rash', signedIn: true, usage: {'plan': null, 'credit_rupees': 0});
    expect(g, {'kind': 'needs_plan'});
    expect((askAnswerFrom(g) as AskProblem).word, 'needs_plan');
    expect(cardReadFrom(g), isNot(isA<CardHeard>()));
  });

  test('AIG-03 a paid plan, or credit, may send', () {
    expect(aiGateFrom(words: 'book Dr Rao', signedIn: true, usage: {'plan': 'plus'}), isNull);
    expect(aiGateFrom(words: 'book Dr Rao', signedIn: true, usage: {'plan': null, 'credit_rupees': 12.5}), isNull);
  });

  test('AIG-04 signed out sends nothing; a plan name the app does not know counts as none', () {
    expect(aiGateFrom(words: 'hello', signedIn: false, usage: null), {'kind': 'sign_in'});
    expect(aiGateFrom(words: 'hello', signedIn: true, usage: {'plan': 'gold'}), {'kind': 'needs_plan'});
  });
}
