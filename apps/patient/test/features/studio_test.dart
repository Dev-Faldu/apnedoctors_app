// Studio's checks (deep 13, P7, P8c, P9c): ST-01–ST-06.
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pro/studio.dart';

Set<StudioRule> _rules(String s) => {for (final f in studioCheck(s, now: DateTime(2026, 12, 24))) f.rule};

void main() {
  test('ST-01 a patient’s details are flagged, the network’s own check', () {
    expect(_rules('Call Meera on 98765 43210 for this'), {StudioRule.patient});
    expect(_rules('WhatsApp me on 98765 43210'), {StudioRule.patient, StudioRule.promotion});
    expect(_rules('She was born 12/03/1998 and has it'), {StudioRule.patient});
    expect(_rules('Most headaches settle with rest and water.'), isEmpty);
  });

  test('ST-02 promotion of herself, a clinic, a brand or an offer is flagged', () {
    expect(_rules('Visit my clinic in Ahmedabad'), {StudioRule.promotion});
    expect(_rules('Book me for a free consultation'), {StudioRule.promotion});
    expect(_rules('More at www.example.com'), {StudioRule.promotion});
    expect(_rules('I’m the best doctor for this'), {StudioRule.promotion});
    expect(_rules('A clinic near you can check it.'), isEmpty, reason: 'a clinic, not hers');
  });

  test('ST-03 a dose is flagged, with the words that set it off', () {
    final f = studioCheck('Take 500 mg twice a day', now: DateTime(2026, 12, 24));
    expect(f.single.rule, StudioRule.dose);
    expect(f.single.words, '500 mg');
    expect(_rules('It’s usually 1-0-1 after food'), {StudioRule.dose});
    expect(_rules('Take it twice a day'), {StudioRule.dose});
    expect(_rules('Your doctor will tell you your dose.'), isEmpty);
  });

  test('ST-04 a promise of a cure is flagged; P8c names exactly one line', () {
    expect(_rules('This cures acne for good'), {StudioRule.cure});
    expect(_rules('Results are guaranteed'), {StudioRule.cure});
    final one = oneLineToLook(['Hi, I’m Dr Mehta.', 'Acne is common.', 'This cures it, 100%.', 'Visit my clinic.']);
    expect(one!.index, 2);
    expect(one.flag.rule, StudioRule.cure);
    expect(oneLineToLook(['Acne is common.', 'A dermatologist can help.']), isNull);
  });

  test('ST-05 a live question about the asker’s own body is personal; a general one stays', () {
    expect(isPersonal('My period is 10 days late, is it normal?'), isTrue);
    expect(isPersonal('Can I take paracetamol with my BP tablet?'), isTrue);
    expect(isPersonal('What causes migraines?'), isFalse);
    expect(isPersonal('Is it normal for periods to change in your 40s?'), isFalse);
  });

  test('ST-06 questions grouped by the asker’s topic, the biggest first, oldest first inside', () {
    final t0 = DateTime.utc(2026, 12, 24, 4);
    final g = byTopic([
      StudioQuestion(id: 'a', topic: 'Periods', text: 'a', at: t0.add(const Duration(minutes: 5))),
      StudioQuestion(id: 'b', topic: 'Skin', text: 'b', at: t0),
      StudioQuestion(id: 'c', topic: 'Periods', text: 'c', at: t0.add(const Duration(minutes: 1))),
    ]);
    expect(g.map((t) => t.topic), ['Periods', 'Skin']);
    expect(g.first.questions.map((q) => q.id), ['c', 'a']);
  });
}
