// The optician and every partner's shared screens (plan "Partners": O1, B2, PPAY, PSET, PNOTE; deep 14; look 6f).
// O1: an order from a glasses prescription the eye doctor signed (S42), sent with the patient's yes; the power is copied
// exactly as written and never changed here; frames and lenses chosen, a ready date, a pickup code typed at the counter.
// Drawn on a sample shop in memory; payouts say they switch on with payments; push says it switches on with Firebase.

import 'package:flutter/widgets.dart';

import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';

const _part = 'Every partner';

ScreenEntry _e(String id, String name, ProKind kind, WidgetBuilder b) => partnerEntry(_part, id, name, kind, b);

final List<ScreenEntry> partnerSharedScreens = [
  _e('O1', 'Optician: glasses orders', ProKind.optician, (c) => const OpticianOrdersPage()),
  _e('O1-one', 'Optician: one order', ProKind.optician, (c) => const OpticianOrderPage()),
  _e('B2', 'Go to ApneDoctors OS', ProKind.hospital, (c) => const PartnerToOsPage()),
  _e('PPAY', 'Payouts', ProKind.pharmacy, (c) => const PartnerPayoutsPage()),
  _e('PSET', 'Settings', ProKind.pharmacy, (c) => const PartnerSettingsPage()),
  _e('PNOTE', 'Notifications', ProKind.pharmacy, (c) => const PartnerNotifyPage()),
];

// --------------------------------------------------------------------------------------------------------- optician

enum GlassesStep {
  asked('Asked'),
  chosen('Frame and lenses chosen'),
  making('Being made'),
  ready('Ready to collect'),
  collected('Collected');

  const GlassesStep(this.label);
  final String label;
}

/// One eye's power, exactly as the doctor wrote it; nothing here can change it.
class EyePower {
  const EyePower(this.sphere, this.cylinder, this.axis, this.add);
  final String sphere;
  final String cylinder;
  final String axis;
  final String add;
}

class GlassesOrder {
  GlassesOrder(
    this.id,
    this.patient,
    this.doctor,
    this.right,
    this.left,
    this.pd,
    this.note, {
    this.step = GlassesStep.asked,
  });
  final String id;
  final String patient;
  final String doctor;
  final EyePower right;
  final EyePower left;
  final String pd;
  final String note;
  GlassesStep step;
  String? frame;
  String? lenses;
  DateTime? ready;
  String? code;
  int tries = 0;
}

class OpticianShop {
  OpticianShop();

  final orders = [
    GlassesOrder(
      'g1',
      'Priya Sharma',
      'Dr Kavya Iyer, optometrist (ICO-11902)',
      const EyePower('-1.75', '-0.50', '180', '—'),
      const EyePower('-2.00', '-0.75', '170', '—'),
      '62 mm',
      'For distance; anti-glare if she wants it.',
    ),
    GlassesOrder(
      'g2',
      'Ramesh Patel',
      'Dr Vikram Shah, eye doctor (GMC G-18877)',
      const EyePower('+1.25', '0.00', '—', '+2.00'),
      const EyePower('+1.50', '-0.25', '90', '+2.00'),
      '64 mm',
      'Reading and near work.',
      step: GlassesStep.making,
    ),
  ];
  final DateTime today = DateTime(2026, 12, 24);

  void choose(GlassesOrder o, String frame, String lenses) {
    o
      ..frame = frame
      ..lenses = lenses
      ..step = GlassesStep.chosen;
  }

  void making(GlassesOrder o, DateTime ready) {
    o
      ..ready = ready
      ..step = GlassesStep.making;
  }

  /// Ready: a six-character code for the patient's phone only (no 0/O/1/I).
  void readyNow(GlassesOrder o) {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final seed = o.id.codeUnits.fold<int>(7, (a, b) => a * 31 + b);
    o
      ..code = List.generate(6, (i) => letters[(seed >> (i * 3)).abs() % letters.length]).join()
      ..step = GlassesStep.ready;
  }

  /// Handed over only with the code, typed any way; five wrong tries lock it until the patient makes a new one.
  String? collect(GlassesOrder o, String typed) {
    if (o.tries >= 5) return 'locked';
    final t = typed.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (t != o.code) {
      o.tries++;
      return o.tries >= 5 ? 'locked' : 'code_wrong';
    }
    o.step = GlassesStep.collected;
    return null;
  }
}

String _day(DateTime d) => '${d.day} ${PartnerWords.months[d.month - 1]}';

class OpticianOrdersPage extends StatelessWidget {
  const OpticianOrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final shop = OpticianShop();
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: 'Glasses orders', palette: p.palette),
      greeting: 'Orders',
      rolling: Text(
        'From an eye doctor’s signed prescription, sent by the patient. The power is never changed here.',
        style: PorcelainText.body.copyWith(color: p.colors.muted),
      ),
      sections: [
        Section(
          '${shop.orders.where((o) => o.step != GlassesStep.collected).length} open',
          child: Stacked([
            for (final o in shop.orders)
              ListRow(
                leading: const PartnerCircle(RisoGlyph.records),
                title: o.patient,
                subtitle: o.step.label,
                onTap: () => to(context, 'O1-one'),
              ),
          ], gap: 8),
        ),
      ],
      bar: partnerBar(context, ProKind.optician, 1),
    );
  }
}

class OpticianOrderPage extends StatefulWidget {
  const OpticianOrderPage({super.key, this.id = 'g1'});
  final String id;

  @override
  State<OpticianOrderPage> createState() => _OpticianOrderPageState();
}

class _OpticianOrderPageState extends State<OpticianOrderPage> {
  final _shop = OpticianShop();
  final _frame = TextEditingController();
  final _lenses = TextEditingController();
  final _code = TextEditingController();
  String? _word;

  GlassesOrder get _o => _shop.orders.firstWhere((o) => o.id == widget.id);

  @override
  void dispose() {
    _frame.dispose();
    _lenses.dispose();
    _code.dispose();
    super.dispose();
  }

  Widget _power(String eye, EyePower e) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Stacked([
      Txt.row(eye),
      Txt.sub('Sphere ${e.sphere} · Cylinder ${e.cylinder} · Axis ${e.axis} · Add ${e.add}', tabular: true),
    ], gap: 2),
  );

  @override
  Widget build(BuildContext context) {
    final o = _o;
    final action = switch (o.step) {
      GlassesStep.asked => dock('Save the frame and lenses', () {
        if (_frame.text.trim().isEmpty || _lenses.text.trim().isEmpty) {
          setState(() => _word = 'Write the frame and the lenses as you’ll make them.');
          return;
        }
        setState(() {
          _word = null;
          _shop.choose(o, _frame.text.trim(), _lenses.text.trim());
        });
      }),
      GlassesStep.chosen => dock('Ready on ${_day(_shop.today.add(const Duration(days: 3)))}', () {
        setState(() => _shop.making(o, _shop.today.add(const Duration(days: 3))));
      }),
      GlassesStep.making => dock('They’re ready', () => setState(() => _shop.readyNow(o))),
      GlassesStep.ready => dock('Hand them over', () {
        final w = _shop.collect(o, _code.text);
        setState(
          () => _word = switch (w) {
            null => null,
            'locked' => 'Locked after five tries. The patient makes a new code on their phone.',
            _ => 'That’s not their code. Ask them to read it from their phone.',
          },
        );
      }),
      GlassesStep.collected => null,
    };
    return DetailScaffold(
      title: o.patient,
      hero: Txt.sub(o.step.label, muted: true),
      sections: [
        Section(
          'As the doctor wrote it',
          child: Stacked([
            _power('Right eye', o.right),
            _power('Left eye', o.left),
            Txt.sub('Distance between pupils: ${o.pd}', tabular: true),
            Txt.sub('“${o.note}”', muted: true),
            Txt.sub('Signed by ${o.doctor}', muted: true),
          ], gap: 6),
        ),
        if (o.step == GlassesStep.asked)
          Section(
            'What you’ll make',
            child: Stacked([
              PzInput(controller: _frame, hint: 'The frame, as named in your shop'),
              PzInput(controller: _lenses, hint: 'The lenses (kind, coating)'),
              const Txt.sub('Ask them first; the price goes on their phone before you start.', muted: true),
            ]),
          ),
        if (o.frame != null) Section('Making', child: Txt.sub('${o.frame} · ${o.lenses}')),
        if (o.ready != null && o.step == GlassesStep.making) Txt.sub('Ready on ${_day(o.ready!)}'),
        if (o.step == GlassesStep.ready)
          Section(
            'Their code',
            child: Stacked([
              const Txt.sub('The patient shows the six-letter code on their phone. Type it here.', muted: true),
              PzInput(controller: _code, hint: 'Their code'),
            ]),
          ),
        if (o.step == GlassesStep.collected) const Txt.row('Collected. It’s in their records.'),
        if (_word != null) Txt.sub(_word!),
      ],
      action: action,
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- B2

class PartnerToOsPage extends StatelessWidget {
  const PartnerToOsPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your hospital',
    hero: const Txt.sub(
      'You’re part of Sahyog Hospital. Its ApneDoctors OS opens right here on this phone, with the same sign-in, and '
      'shows only your part.',
      muted: true,
    ),
    sections: [
      ListRow(
        leading: const PartnerCircle(RisoGlyph.patients),
        title: 'Sahyog Hospital',
        subtitle: 'Ahmedabad · your role: pharmacy',
      ),
      const SizedBox(height: 12),
      const Txt.sub('No laptop or PC needed.', muted: true),
    ],
    action: dock('Open ApneDoctors OS', () => to(context, 'OS-all')),
  );
}

// ------------------------------------------------------------------------------------------------------------- PPAY

class PartnerPayoutsPage extends StatelessWidget {
  const PartnerPayoutsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    Widget line(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Txt.sub(a, muted: true)),
          const SizedBox(width: 12),
          Flexible(child: Txt.sub(b, tabular: true)),
        ],
      ),
    );
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: 'Money', palette: p.palette),
      greeting: 'Payouts',
      rolling: Text(
        'Patients pay at your counter or door today.',
        style: PorcelainText.body.copyWith(color: p.colors.muted),
      ),
      stack: const SoonCard(
        title: 'Payments in the app switch on soon',
        line:
            'Then each order’s payout, the platform fee, GST on the fee, TDS and your statements land here. Nothing '
            'is paid out or charged until then.',
      ),
      sections: [
        Section(
          'How a payout will read (sample numbers)',
          child: Stacked([
            line('An order paid in the app', '₹1,240.00'),
            line('Platform fee (5%)', '−₹62.00'),
            line('GST on the fee (18%)', '−₹11.16'),
            line('TDS under section 194-O (0.1%)', '−₹1.24'),
            line('To your bank', '₹1,165.60'),
          ], gap: 0),
        ),
        const Section(
          'Your bank',
          child: Txt.sub(
            'Checked with ₹1 before the first payout, with your PAN and GSTIN. Form 16A for the TDS each quarter.',
            muted: true,
          ),
        ),
      ],
      bar: partnerBar(context, ProKind.pharmacy, 3),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- PSET

class PartnerSettingsPage extends StatelessWidget {
  const PartnerSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Settings',
    hero: const Txt.sub('Shree Medical Stores · only the owner changes these.', muted: true),
    sections: [
      ListRow(leading: const PartnerCircle(RisoGlyph.clock), title: 'Hours', subtitle: 'Mon–Sat 9:00 am – 10:00 pm'),
      ListRow(
        leading: const PartnerCircle(RisoGlyph.pin),
        title: 'Where you deliver',
        subtitle: 'PIN codes 380015, 380054',
      ),
      ListRow(
        leading: const PartnerCircle(RisoGlyph.rupee),
        title: 'Prices',
        subtitle: 'Per pack on each order, never above the MRP',
        onTap: () => to(context, 'Q6'),
      ),
      ListRow(leading: const PartnerCircle(RisoGlyph.patients), title: 'Your team', onTap: () => to(context, 'PT3')),
      ListRow(leading: const PartnerCircle(RisoGlyph.idcard), title: 'Licences', onTap: () => to(context, 'Q2')),
      ListRow(
        leading: const PartnerCircle(RisoGlyph.forward),
        title: 'Your other businesses',
        onTap: () => to(context, 'B1'),
      ),
      ListRow(leading: const PartnerCircle(RisoGlyph.bell), title: 'Notifications', onTap: () => to(context, 'PNOTE')),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------------ PNOTE

class PartnerNotifyPage extends StatefulWidget {
  const PartnerNotifyPage({super.key});

  @override
  State<PartnerNotifyPage> createState() => _PartnerNotifyPageState();
}

class _PartnerNotifyPageState extends State<PartnerNotifyPage> {
  var _orders = true;
  var _licences = true;
  var _stock = true;
  var _quiet = false;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Notifications',
    hero: const Txt.sub(
      'Push to this phone switches on soon (Firebase). Until then each one waits on your Today.',
      muted: true,
    ),
    sections: [
      const ToggleRow(
        'Critical values',
        subtitle: 'Always on, even in quiet hours. A lab can’t turn this off.',
        on: true,
        glyph: RisoGlyph.bell,
      ),
      ToggleRow('New orders', on: _orders, glyph: RisoGlyph.ticket, onChanged: (v) => setState(() => _orders = v)),
      ToggleRow(
        'Licences running out',
        subtitle: '90, 30 and 7 days before',
        on: _licences,
        glyph: RisoGlyph.idcard,
        onChanged: (v) => setState(() => _licences = v),
      ),
      ToggleRow(
        'Stock running low',
        on: _stock,
        glyph: RisoGlyph.capsule,
        onChanged: (v) => setState(() => _stock = v),
      ),
      ToggleRow(
        'Quiet hours',
        subtitle: '10:00 pm – 7:00 am, except critical values',
        on: _quiet,
        glyph: RisoGlyph.moon,
        onChanged: (v) => setState(() => _quiet = v),
      ),
    ],
  );
}
