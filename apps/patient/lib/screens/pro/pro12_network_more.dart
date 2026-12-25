// The rest of the network (plan deep 20, section 1): NET4 a case to discuss, NET7 transfer of care, NET8 shift handover.
// NET4 takes a patient's details out by fixed rules on the phone (their name from the visit, phone, Aadhaar, ABHA, email,
// a birth date); faces in images need the private AI, so images switch on with it; nothing goes until the doctor has
// looked at what was taken out (NET-07). NET7 and NET8 are drafted from the chart, edited and signed by the person.
// Drawn on samples in memory; they connect with ApneDoctors OS's wards.

import 'package:flutter/widgets.dart';

import '../../features/network/network.dart' show looksLikePatient;
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'The network: cases, transfers, handovers';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

final List<ScreenEntry> proNetworkMoreScreens = [
  _e('NET4', 'A case to discuss', (c) => const CaseToDiscussPage()),
  _e('NET7', 'Transfer of care', (c) => const TransferPage()),
  _e('NET8', 'Shift handover', (c) => const ShiftHandoverPage()),
];

/// Takes a patient's details out of [text] by fixed rules: their name as on the visit, then anything
/// `looksLikePatient` would stop, word by word. Returns the new text and what was taken out.
(String, List<String>) scrubCase(String text, {required String name, DateTime? now}) {
  final out = <String>[];
  void took(String label) {
    if (!out.contains(label)) out.add(label);
  }

  String label(String hit) => switch (hit) {
    'phone' => 'A phone number',
    'aadhaar' => 'An Aadhaar number',
    'abha' => 'An ABHA number',
    'email' => 'An email',
    _ => 'A birth date',
  };

  // numbers first, as people type them (spaces and dashes inside): phone, Aadhaar, ABHA
  var t = text.replaceAllMapped(RegExp(r'\+?\d[\d \-().]{7,}\d'), (m) {
    final hit = looksLikePatient(m.group(0)!, now: now);
    if (hit == null || hit == 'birth_date' || hit == 'email') return m.group(0)!;
    took(label(hit));
    return '[$hit]';
  });
  // then word by word: an email, a whole birth date (keeping the punctuation after it)
  t = t.replaceAllMapped(RegExp(r'\S+'), (m) {
    final w = m.group(0)!;
    if (w.startsWith('[')) return w;
    final hit = looksLikePatient(w, now: now);
    if (hit == null) return w;
    took(label(hit));
    final end = RegExp(r'[,.;:!?]+$').firstMatch(w)?.group(0) ?? '';
    return '[${hit.replaceAll('_', ' ')}]$end';
  });
  // their name as on the visit, last
  for (final part in name.split(RegExp(r'\s+')).where((p) => p.length > 1)) {
    final re = RegExp(r'\b' + RegExp.escape(part) + r'\b', caseSensitive: false);
    if (re.hasMatch(t)) {
      t = t.replaceAll(re, '[name]');
      took('Their name');
    }
  }
  return (t.replaceAll(RegExp(r'\[name\](\s+\[name\])+'), '[name]'), out);
}

// ------------------------------------------------------------------------------------------------------------- NET4

class CaseToDiscussPage extends StatefulWidget {
  const CaseToDiscussPage({super.key});

  @override
  State<CaseToDiscussPage> createState() => _CaseToDiscussPageState();
}

class _CaseToDiscussPageState extends State<CaseToDiscussPage> {
  static const _patient = 'Ravi Kumar';
  final _words = TextEditingController(
    text:
        'Ravi Kumar, born 12/03/1991, phone 9876543210. Fever for 9 days, tests attached. What would you look at next?',
  );
  var _checked = false;
  var _sent = false;

  @override
  void initState() {
    super.initState();
    // what goes is worked out again as the doctor types, and a change means reading it again (NET-07)
    _words.addListener(() => setState(() => _checked = false));
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (clean, taken) = scrubCase(_words.text, name: _patient, now: DateTime(2026, 12, 24));
    return DetailScaffold(
      title: 'A case to discuss',
      hero: const Txt.sub(
        'Ask the doctors you trust. Their details come out before anyone sees it; you check what goes.',
        muted: true,
      ),
      sections: [
        Section(
          'Your words',
          child: PzInput(controller: _words, hint: 'What you’d like to ask', lines: 4),
        ),
        Section('What goes', child: PorcelainCard(child: Txt.sub(clean))),
        Section(
          'Taken out',
          child: Stacked([
            if (taken.isEmpty) const Txt.sub('Nothing found. Read it once more yourself.', muted: true),
            for (final t in taken) Txt.sub('· $t'),
          ], gap: 4),
        ),
        const SoonCard(
          title: 'Reports and images',
          line: 'Faces, names on scans and stamps need ApneDoctors’ private AI to take out. They switch on with it.',
        ),
        const SizedBox(height: 12),
        ToggleRow(
          'I’ve read what goes',
          subtitle: 'Nothing is sent until you have',
          on: _checked,
          onChanged: _sent ? null : (v) => setState(() => _checked = v),
        ),
        if (_sent) const Txt.row('Sent to Ahmedabad physicians. Only verified doctors see it.'),
      ],
      action: _sent ? null : dock('Send to a group', _checked ? () => setState(() => _sent = true) : null),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- NET7

enum TransferStep {
  draft('Handover drafted'),
  asked('Bed asked'),
  accepted('Accepted, bed ready'),
  onWay('On the way'),
  arrived('Arrived');

  const TransferStep(this.label);
  final String label;
}

class TransferPage extends StatefulWidget {
  const TransferPage({super.key});

  @override
  State<TransferPage> createState() => _TransferPageState();
}

class _TransferPageState extends State<TransferPage> {
  var _step = TransferStep.draft;
  var _familyYes = false;
  var _signed = false;
  String? _word;
  final _rec = TextEditingController();

  @override
  void dispose() {
    _rec.dispose();
    super.dispose();
  }

  void _next() {
    setState(() {
      _word = null;
      switch (_step) {
        case TransferStep.draft:
          if (!_familyYes) {
            _word = 'Record the family’s yes first (or the emergency the law allows).';
          } else if (_rec.text.trim().isEmpty) {
            _word = 'Write your recommendation; the rest is drafted from the chart.';
          } else {
            _signed = true;
            _step = TransferStep.asked;
          }
        case TransferStep.asked:
          _step = TransferStep.accepted;
        case TransferStep.accepted:
          _step = TransferStep.onWay;
        case TransferStep.onWay:
          _step = TransferStep.arrived;
        case TransferStep.arrived:
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Transfer of care',
    hero: const Txt.sub('Sunita Rao, Ward 2, bed 2-01 → ICU, Civil Hospital', muted: true),
    sections: [
      StatePill(_step.label, tone: _step == TransferStep.arrived ? Tone.done : Tone.waiting),
      const SizedBox(height: 12),
      Section(
        'ISBAR, drafted from the chart',
        child: Stacked([
          const Txt.sub('Identify: Sunita Rao, 58, Ward 2 bed 2-01, Dr Anjali Mehta'),
          const Txt.sub('Situation: needs a higher level of care than the ward has'),
          const Txt.sub('Background: as in her chart and today’s notes'),
          const Txt.sub('Assessment: NEWS2 8 at 10:00 am; vitals as taken'),
          if (_signed) Txt.sub('Recommendation: ${_rec.text.trim()}'),
          if (!_signed) PzInput(controller: _rec, hint: 'Recommendation, in your words', lines: 2),
        ], gap: 6),
      ),
      ToggleRow(
        'The family said yes',
        subtitle: 'Recorded with the time',
        on: _familyYes,
        onChanged: _signed ? null : (v) => setState(() => _familyYes = v),
      ),
      if (_word != null) Txt.sub(_word!),
      const SizedBox(height: 8),
      const Txt.sub(
        'A transfer accepted without a bed is refused. The ambulance comes from SOS’s services.',
        muted: true,
      ),
    ],
    action: _step == TransferStep.arrived
        ? null
        : dock(switch (_step) {
            TransferStep.draft => 'Sign and ask for a bed',
            TransferStep.asked => 'They accepted (sample)',
            TransferStep.accepted => 'She’s on the way',
            _ => 'She’s arrived',
          }, _next),
  );
}

// ------------------------------------------------------------------------------------------------------------- NET8

class ShiftHandoverPage extends StatefulWidget {
  const ShiftHandoverPage({super.key});

  @override
  State<ShiftHandoverPage> createState() => _ShiftHandoverPageState();
}

class _ShiftHandoverPageState extends State<ShiftHandoverPage> {
  var _acked = false;
  final _added = <String>[];
  final _more = TextEditingController();

  @override
  void dispose() {
    _more.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Shift handover',
    hero: const Txt.sub(
      'Ward 2, morning to evening. From Sister Leela Thomas to Sister Mary Joseph. Not read in 30 minutes, it goes to '
      'the in-charge.',
      muted: true,
    ),
    sections: [
      Section(
        'Drafted from the shift’s notes',
        child: Stacked([
          const Txt.sub('Sunita Rao, 2-01: NEWS2 8 at 10:00 am, doctor told at 10:05 am.'),
          const Txt.sub('Kamla Ben Patel, 2-04: going home today; bill waiting.'),
          const Txt.sub('Imran Khan, ICU-2: fluids as charted.'),
          for (final a in _added) Txt.sub('Added: $a'),
        ], gap: 6),
      ),
      if (_acked) ...[
        const Txt.row('Read by Sister Mary Joseph at 2:04 pm.'),
        const Txt.sub('It can’t be changed now, only added to.', muted: true),
        PzInput(controller: _more, hint: 'Add a line'),
        CapsuleButton(
          label: 'Add it',
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () {
            if (_more.text.trim().isEmpty) return;
            setState(() {
              _added.add(_more.text.trim());
              _more.clear();
            });
          },
        ),
      ],
    ],
    action: _acked ? null : dock('I’ve read it (Sister Mary Joseph)', () => setState(() => _acked = true)),
  );
}
