// Pro: the doctor's account (deep 13): PROSET your profile and settings, P10a insights about your practice, P10b how
// patients find you, L13 your desk code and booking link, PROPLAN the Pro plan, P11a–P11d money, PRONOTE what reaches
// you. In the real app PROSET, P10a, P10b, L13, PROPLAN and P11a run on the live services (`LiveWorld.pro`); money
// moves only once Razorpay is set up, so P11a says so and patients pay at the desk. The atlas draws every screen with
// Dr Anjali Mehta's sample practice.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/pro/insights.dart';
import '../../features/pro/practice.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'Account and money';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

abstract final class AccountWords {
  static const verified = 'Verified';
  static const patientsSee = 'What patients see';
  static String fee(int r) => r == 0 ? 'Free visits' : '₹$r a visit, paid at your desk';
  static String followUp(int d) => d == 0 ? 'No free follow-up' : 'Free follow-up within $d days';
  static String minutes(int m) => '$m minutes a visit';
  static const change = 'Change what patients see';
  static const noPractice = 'Patients can’t book you yet';
  static const noPracticeLine = 'Add your fee, your clinic and your hours, and you appear in search the same day.';
  static const addPractice = 'Add your practice';
  static const yourPro = 'Your Pro';
  static const insights = 'Insights';
  static const insightsLine = 'Counts by week, nothing about a patient';
  static const found = 'How patients find you';
  static const deskCode = 'Desk code and booking link';
  static const money = 'Money';
  static const moneyLine = 'Patients pay at your desk for now';
  static const plan = 'Your plan';
  static const planLine = 'Free. Pro switches on soon';
  static const notify = 'What reaches you';
  static const hours = 'Hours';
  static const tools = 'Tools switched on';
  static const letterhead = 'Your letterhead and signature switch on soon';
  static const letterheadLine = 'Your prescriptions carry your name, council and registration until then.';
  static const pharmacy = 'Linking your pharmacy switches on soon';
  static const pharmacyLine = 'It comes with pharmacies on ApneDoctors.';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const cantReadNone = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';

  // P10a
  static const insightsTitle = 'Your practice';
  static const thisWeek = 'This week';
  static const seen = 'seen';
  static const missed = 'didn’t come';
  static const wait = 'middle wait';
  static String waitMin(int? m) => m == null ? 'not yet' : '$m min';
  static const byWeek = 'By week';
  static String weekOf(DateTime d) => 'Week of ${d.day} ${BookCopy.chipMonth(d)}';
  static String weekLine(PracticeWeek w) => [
    '${w.seen} seen',
    if (w.missed > 0) '${w.missed} didn’t come',
    if (w.cancelledByPatient > 0) '${w.cancelledByPatient} cancelled',
    if (w.cancelledByYou > 0) '${w.cancelledByYou} cancelled by you',
    if (w.followUps > 0) w.followUps == 1 ? '1 follow-up' : '${w.followUps} follow-ups',
    if (w.waitMinutes != null) 'wait about ${w.waitMinutes} min',
  ].join(' · ');
  static const quietWeek = 'No visits';
  static const countsOnly = 'Counts only. No patient’s details are in these numbers, and there’s nothing to export.';
  static const noneYet = 'No visits yet';
  static const noneYetLine = 'Your weeks show here once patients book you.';
  static const notApproved = 'Insights open once you’re approved.';

  // P10b
  static const foundTitle = 'How patients find you';
  static const foundSoon = 'Counts by route switch on soon';
  static const foundSoonLine = 'Search, your booking link, the desk code, Discover and referrals, each counted.';
  static const neverForSale = 'Where you appear is never for sale';
  static const neverForSaleLine =
      'Search lists doctors by what the patient asked for, the wait and the distance. No one pays to be higher, and '
      'there are no featured badges or paid reviews.';

  // L13
  static const linkTitle = 'Your desk code';
  static const deskLine = 'Patients type it at your desk to check in. It only ever checks people in.';
  static const shareCode = 'Share the code';
  static String shareText(String clinic, String code) =>
      'At $clinic, check in on ApneDoctors with the desk code $code.';
  static const noCode = 'Your desk code comes with your practice';
  static const noCodeLine = 'Add your clinic and it’s made for you.';
  static const linkSoon = 'Your booking link and desk QR switch on soon';
  static const linkSoonLine = 'They need ApneDoctors’ own link address. Until then patients find you in search.';

  // PROPLAN
  static const planTitle = 'Pro';
  static const monthly = 'Monthly';
  static const yearly = 'Yearly';
  static const perMonth = '₹499 a month';
  static const perYear = '₹4,990 a year';
  static const trial = 'Free for the first 7 days';
  static const includes = [
    '0% platform fee (5% without Pro)',
    'Next-day payouts',
    'Your own booking link and desk QR',
    'Your own video calendar',
    'Follow-up messages',
    'Unlimited templates',
    'Full insights',
    'The assistant',
  ];
  static const freeNote = 'Care and safety are free on every plan. Ranking, badges and reviews are never sold.';
  static const startTrial = 'Start my 7-day trial';
  static const paySoon = 'Paying switches on soon. Nothing is charged, and you stay on Free.';
  static const onFree = 'You’re on Free';

  // P11a–d
  static const moneyTitle = 'Money';
  static const moneySoon = 'Payments in the app switch on soon';
  static const moneySoonLine =
      'Until then patients pay at your desk and nothing passes through ApneDoctors. Payouts, the platform fee, GST and '
      'TDS show here once they do.';
  static const paid = 'Paid to you';
  static const onTheWay = 'On the way';
  static String nextPayout(DateTime d) => 'Next payout ${BookCopy.date(d)}';
  static const thisMonth = 'This month';
  static const payouts = 'Payouts';
  static const bankTax = 'Bank and tax';
  static const sample = 'Sample numbers';
  static const consults = 'Consults';
  static const fees = 'Fees';
  static const refunds = 'Refunds';
  static const ourFee = 'Platform fee';
  static const gst = 'GST on the platform fee';
  static const tds = 'TDS (section 194-O)';
  static const net = 'Paid to you';
  static const accountant = 'Your accountant confirms these. TDS certificates come each quarter.';
  static const bank = 'Bank account';
  static const pan = 'PAN';
  static const gstin = 'GSTIN';
  static const gstinNone = 'Not added';
  static const form16a = 'TDS certificates (Form 16A)';

  // PRONOTE
  static const notifyTitle = 'What reaches you';
  static const redFlags = 'Red flags';
  static const redFlagsLine = 'Always on. Quiet hours never hold one back.';
  static const brief = 'The morning brief';
  static const briefLine = 'At 8:00 am, before your first token';
  static const messages = 'Messages from doctors and partners';
  static const reports = 'Reports waiting for you';
  static const payoutsNote = 'Payouts';
  static const quiet = 'Quiet hours, 10 pm to 7 am';
  static const pushSoon = 'Notifications to your phone switch on soon';
  static const pushSoonLine = 'Until then everything shows when you open Pro.';
}

String _rupees(int r) {
  final s = r.toString();
  if (s.length <= 3) return '₹$s';
  final last = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '₹${groups.join(',')},$last';
}

// ---------------------------------------------------------------------------------------------------------- samples

const _samplePractice = MyPractice(
  practice: Practice(
    feeRupees: 500,
    clinicName: 'Mehta Clinic',
    address: '12 Vastrapur Lake Road',
    city: 'Ahmedabad',
    pincode: '380015',
    about: 'General medicine, 14 years in Ahmedabad.',
    languages: ['English', 'Hindi', 'Gujarati'],
    visitMinutes: 15,
    followUpDays: 7,
    deskCode: 'MEHT7K',
  ),
  hours: [HoursRange(1, 600, 780), HoursRange(2, 600, 780), HoursRange(3, 600, 780)],
);

/// Eight sample weeks for the atlas, oldest first, ending this week.
List<PracticeWeek> _sampleWeeks() {
  final t = istDay(clock.now());
  final monday = t.subtract(Duration(days: t.weekday - 1));
  const seen = [41, 46, 38, 52, 49, 44, 55, 31];
  const missed = [3, 2, 4, 3, 1, 2, 3, 2];
  const waits = [14, 12, 16, 11, 13, 12, 10, 12];
  return [
    for (var k = 7; k >= 0; k--)
      PracticeWeek(
        week: monday.subtract(Duration(days: 7 * k)),
        booked: seen[7 - k] + missed[7 - k] + 1,
        seen: seen[7 - k],
        missed: missed[7 - k],
        cancelledByPatient: 1,
        followUps: seen[7 - k] ~/ 5,
        waitMinutes: waits[7 - k],
      ),
  ];
}

final List<ScreenEntry> proAccountScreens = [
  _e('PROSET', 'Your profile and settings', (c) => const ProProfileScreen(sample: _samplePractice)),
  _e('PROSET-none', 'Your profile: no practice yet', (c) => const ProProfileScreen(sample: MyPractice())),
  _e('P10a', 'Insights: your practice', (c) => InsightsScreen(sample: MemoryInsightsService(weeks: _sampleWeeks()))),
  _e('P10a-none', 'Insights: no visits yet', (c) => InsightsScreen(sample: MemoryInsightsService())),
  _e('P10a-offline', 'Insights: can’t reach', (c) => InsightsScreen(sample: MemoryInsightsService(offline: true))),
  _e('P10b', 'Insights: how patients find you', (c) => const FoundYouScreen()),
  _e('L13', 'Your desk code and booking link', (c) => const DeskCodeScreen(sample: _samplePractice)),
  _e('L13-none', 'Desk code: no practice yet', (c) => const DeskCodeScreen(sample: MyPractice())),
  _e('PROPLAN', 'The Pro plan', (c) => const ProPlanScreen()),
  _e('P11a', 'Money: earnings', (c) => const MoneyScreen(sample: true)),
  _e('P11a-soon', 'Money: switches on soon', (c) => const MoneyScreen()),
  _e('P11b', 'Money: this month', (c) => const MonthScreen()),
  _e('P11c', 'Money: a payout, line by line', (c) => const PayoutScreen()),
  _e('P11d', 'Money: bank and tax', (c) => const BankTaxScreen()),
  _e('PRONOTE', 'What reaches you', (c) => const ProNotifyScreen()),
];

// ---------------------------------------------------------------------------------------------------------- pieces

Widget _line(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Txt.label(label, muted: true), const SizedBox(height: 2), Txt(value)],
  ),
);

Widget _skeleton(String label) => PorcelainCard(
  child: Skeleton(
    label: label,
    child: Stacked([
      SkeletonLine(style: PorcelainText.row, widthFactor: .6),
      SkeletonLine(style: PorcelainText.sub, widthFactor: .8),
      SkeletonLine(style: PorcelainText.sub, widthFactor: .5),
    ], gap: 6),
  ),
);

/// The practice as the real app last read it, read again once per opening; the atlas's sample otherwise.
mixin _ReadsPractice<T extends StatefulWidget> on State<T> {
  MyPractice? get sample;

  MyPractice? practice;
  bool read = false;
  bool stale = false;

  void startPractice() {
    final pro = LiveWorld.read(context)?.pro;
    if (pro == null) {
      practice = sample;
      read = true;
      return;
    }
    practice = pro.practiceRead;
    unawaited(_read());
  }

  Future<void> _read() async {
    final pro = LiveWorld.read(context)?.pro;
    if (pro == null) return;
    try {
      final got = await pro.practice.mine();
      pro.practiceRead = got;
      if (mounted) {
        setState(() {
          practice = got;
          read = true;
          stale = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          read = true;
          stale = practice != null;
        });
      }
    }
  }

  Future<void> again() async {
    setState(() => read = false);
    await _read();
  }
}

// ---------------------------------------------------------------------------------------------------------- PROSET

/// PROSET: who you are as patients see you (your council details read only), and every part of your Pro.
class ProProfileScreen extends StatefulWidget {
  const ProProfileScreen({super.key, this.sample});

  final MyPractice? sample;

  @override
  State<ProProfileScreen> createState() => _ProProfileScreenState();
}

class _ProProfileScreenState extends State<ProProfileScreen> with _ReadsPractice {
  @override
  MyPractice? get sample => widget.sample;

  @override
  void initState() {
    super.initState();
    startPractice();
  }

  @override
  Widget build(BuildContext context) {
    final world = LiveWorld.read(context);
    final pro = world?.pro;
    final details = pro?.app?.details ?? const <String, String>{};
    // the real app: their verified name, else their application's, else their account's; never the sample's
    final name = pro == null
        ? 'Anjali Mehta'
        : (pro.me?.fullName ?? details['full_name'] ?? (world!.me.full.isEmpty ? world.me.first : world.me.full));
    final speciality = pro == null ? 'General medicine' : details['speciality'];
    final council = pro == null ? 'Gujarat Medical Council' : details['council'];
    final reg = pro == null ? 'G-24518' : details['registration_number'];
    final regLine = [?council, ?reg].join(' · ');
    final p = practice?.practice;
    return DetailScaffold(
      onBack: () => back(context),
      title: 'Dr $name',
      sections: [
        PorcelainCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Initial(name, kind: PorcelainKind.visit, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (speciality != null) Txt.row(speciality),
                    if (regLine.isNotEmpty) Txt.sub(regLine, muted: true),
                    const SizedBox(height: 8),
                    KindPill(label: AccountWords.verified, palette: Porcelain.of(context).palette),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (stale) ...[const OfflinePill(label: AccountWords.cantRead), const SizedBox(height: 12)],
        Section(
          AccountWords.patientsSee,
          child: !read && p == null
              ? _skeleton(AccountWords.patientsSee)
              : p == null
              ? ProNote(
                  title: AccountWords.noPractice,
                  body: AccountWords.noPracticeLine,
                  glyph: RisoGlyph.pin,
                  footer: CapsuleButton(label: AccountWords.addPractice, onPressed: () => to(context, 'S2')),
                )
              : PorcelainCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(AccountWords.fees, AccountWords.fee(p.feeRupees)),
                      _line('Where', '${p.clinicName}, ${p.city}'),
                      _line('Languages', p.languages.join(', ')),
                      _line(
                        'Visits',
                        '${AccountWords.minutes(p.visitMinutes)} · ${AccountWords.followUp(p.followUpDays)}',
                      ),
                      if (p.about case final a?) _line('About you', a),
                      const SizedBox(height: 8),
                      TextLink(label: AccountWords.change, onPressed: () => to(context, 'S2')),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 20),
        Section(
          AccountWords.yourPro,
          child: ListCard(
            children: [
              ListRow(
                title: AccountWords.insights,
                subtitle: AccountWords.insightsLine,
                leading: const ProIconCircle(RisoGlyph.patients),
                onTap: () => to(context, 'P10a'),
              ),
              ListRow(
                title: AccountWords.deskCode,
                subtitle: p?.deskCode ?? AccountWords.noCode,
                leading: const ProIconCircle(RisoGlyph.ticket),
                onTap: () => to(context, 'L13'),
              ),
              ListRow(
                title: AccountWords.hours,
                subtitle: practice == null || practice!.hours.isEmpty ? AccountWords.addPractice : null,
                leading: const ProIconCircle(RisoGlyph.clock),
                onTap: () => to(context, 'SCHED'),
              ),
              ListRow(
                title: AccountWords.money,
                subtitle: AccountWords.moneyLine,
                leading: const ProIconCircle(RisoGlyph.rupee),
                onTap: () => to(context, 'P11a'),
              ),
              ListRow(
                title: AccountWords.plan,
                subtitle: AccountWords.planLine,
                leading: const ProIconCircle(RisoGlyph.studio),
                onTap: () => to(context, 'PROPLAN'),
              ),
              ListRow(
                title: AccountWords.notify,
                leading: const ProIconCircle(RisoGlyph.bell),
                onTap: () => to(context, 'PRONOTE'),
              ),
              ListRow(
                title: AccountWords.tools,
                leading: const ProIconCircle(RisoGlyph.degree),
                onTap: () => to(context, 'S3'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const SoonCard(title: AccountWords.letterhead, line: AccountWords.letterheadLine),
        const SizedBox(height: 12),
        const SoonCard(title: AccountWords.pharmacy, line: AccountWords.pharmacyLine),
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerLeft,
          child: TextLink(label: 'Use ApneDoctors as a patient', onPressed: () => to(context, 'P1-back')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P10a

/// Seen and didn't come, week by week, as bars that rise once (still with reduced motion).
class _WeekBars extends StatelessWidget {
  const _WeekBars(this.weeks);

  final List<PracticeWeek> weeks;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final top = weeks.fold<int>(1, (m, w) => w.seen + w.missed > m ? w.seen + w.missed : m);
    Widget bars(double t) => SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, w) in weeks.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (w.missed > 0)
                    Container(
                      height: 104 * t * w.missed / top,
                      decoration: BoxDecoration(
                        color: c.hairlineStrong,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ),
                  Container(
                    height: (104 * t * w.seen / top).clamp(2, 104),
                    decoration: BoxDecoration(
                      color: i == weeks.length - 1 ? c.ink : p.palette.deep,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(w.missed > 0 ? 0 : 6)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
    final label = [for (final w in weeks) '${AccountWords.weekOf(w.week)}: ${w.seen} seen, ${w.missed} didn’t come'];
    return Semantics(
      label: label.join('. '),
      excludeSemantics: true,
      child: RepaintBoundary(
        child: porcelainMotion(context)
            ? TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: PorcelainTimes.glide,
                curve: Curves.easeOutCubic,
                builder: (context, t, _) => bars(t),
              )
            : bars(1),
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Txt.title(value, tabular: true), Txt.label(label, muted: true)],
  );
}

/// P10a: your practice by week, counts only, from the server (`my_practice_weeks`).
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key, this.sample});

  final InsightsService? sample;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  List<PracticeWeek>? _weeks;
  bool _read = false;
  bool _stale = false;
  String? _refused;

  InsightsService get _service => LiveWorld.read(context)?.pro?.insights ?? widget.sample ?? MemoryInsightsService();

  @override
  void initState() {
    super.initState();
    _weeks = LiveWorld.read(context)?.pro?.weeks;
    unawaited(_load());
  }

  Future<void> _load() async {
    final pro = LiveWorld.read(context)?.pro;
    final service = _service;
    try {
      final got = await service.weeks();
      pro?.weeks = got;
      if (mounted) {
        setState(() {
          _weeks = got;
          _read = true;
          _stale = false;
          _refused = null;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _read = true;
          _stale = _weeks != null;
          _refused = '$e'.contains('not_a_verified_doctor') ? AccountWords.notApproved : null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final weeks = _weeks;
    final none = weeks != null && weeks.every((w) => w.quiet);
    final now = weeks == null || weeks.isEmpty ? null : weeks.last;
    return DetailScaffold(
      onBack: () => back(context),
      title: AccountWords.insightsTitle,
      sections: [
        if (_refused case final r?)
          ProNote(title: r, glyph: RisoGlyph.degree)
        else if (weeks == null && !_read)
          _skeleton(AccountWords.insightsTitle)
        else if (weeks == null)
          Stacked([
            const OfflinePill(label: AccountWords.cantReadNone),
            Align(
              alignment: Alignment.centerLeft,
              child: CapsuleButton(
                label: AccountWords.tryAgain,
                tone: CapsuleTone.white,
                onPressed: () {
                  setState(() => _read = false);
                  unawaited(_load());
                },
              ),
            ),
          ])
        else if (none)
          ProNote(title: AccountWords.noneYet, body: AccountWords.noneYetLine, glyph: RisoGlyph.patients)
        else ...[
          if (_stale) ...[const OfflinePill(label: AccountWords.cantRead), const SizedBox(height: 12)],
          Section(
            AccountWords.thisWeek,
            child: PorcelainCard(
              child: Stacked([
                Wrap(
                  spacing: 28,
                  runSpacing: 12,
                  children: [
                    _Big('${now!.seen}', AccountWords.seen),
                    _Big('${now.missed}', AccountWords.missed),
                    _Big(AccountWords.waitMin(now.waitMinutes), AccountWords.wait),
                  ],
                ),
                _WeekBars(weeks),
              ], gap: 18),
            ),
          ),
          const SizedBox(height: 20),
          Section(
            AccountWords.byWeek,
            child: ListCard(
              children: [
                for (final w in weeks.reversed)
                  ListRow(
                    title: AccountWords.weekOf(w.week),
                    subtitle: w.quiet ? AccountWords.quietWeek : AccountWords.weekLine(w),
                    chevron: false,
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        const Txt.label(AccountWords.countsOnly, muted: true),
        const SizedBox(height: 16),
        ListCard(
          children: [
            ListRow(
              title: AccountWords.found,
              leading: const ProIconCircle(RisoGlyph.search),
              onTap: () => to(context, 'P10b'),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P10b

/// P10b: how patients find you, by route; not counted yet, said so, and that ranking is never for sale.
class FoundYouScreen extends StatelessWidget {
  const FoundYouScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    onBack: () => back(context),
    title: AccountWords.foundTitle,
    sections: const [
      SoonCard(title: AccountWords.foundSoon, line: AccountWords.foundSoonLine),
      SizedBox(height: 16),
      ProNote(title: AccountWords.neverForSale, body: AccountWords.neverForSaleLine, glyph: RisoGlyph.search),
    ],
  );
}

// ---------------------------------------------------------------------------------------------------------- L13

/// L13: the desk code patients type to check in (live, from the practice), shared by you; the booking link and the
/// printable QR wait for ApneDoctors' own link address.
class DeskCodeScreen extends StatefulWidget {
  const DeskCodeScreen({super.key, this.sample});

  final MyPractice? sample;

  @override
  State<DeskCodeScreen> createState() => _DeskCodeScreenState();
}

class _DeskCodeScreenState extends State<DeskCodeScreen> with _ReadsPractice {
  @override
  MyPractice? get sample => widget.sample;

  String? _said;

  @override
  void initState() {
    super.initState();
    startPractice();
  }

  Future<void> _share(Practice p) async {
    final code = p.deskCode;
    if (code == null) return;
    final world = LiveWorld.read(context);
    final wrong = await world?.save(ShareText(AccountWords.shareText(p.clinicName, code)));
    if (mounted) setState(() => _said = wrong);
  }

  @override
  Widget build(BuildContext context) {
    final p = practice?.practice;
    final code = p?.deskCode;
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      onBack: () => back(context),
      title: AccountWords.linkTitle,
      sections: [
        if (stale) ...[const OfflinePill(label: AccountWords.cantRead), const SizedBox(height: 12)],
        if (!read && p == null)
          _skeleton(AccountWords.linkTitle)
        else if (p == null || code == null)
          ProNote(
            title: AccountWords.noCode,
            body: AccountWords.noCodeLine,
            glyph: RisoGlyph.ticket,
            footer: CapsuleButton(label: AccountWords.addPractice, onPressed: () => to(context, 'S2')),
          )
        else ...[
          PorcelainCard(
            hero: true,
            child: Stacked([
              Txt.label(p.clinicName, muted: true),
              Semantics(
                label: 'Desk code ${code.split('').join(' ')}',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    code.length == 6 ? '${code.substring(0, 4)} · ${code.substring(4)}' : code,
                    style: PorcelainText.display.copyWith(color: c.ink, letterSpacing: 4),
                  ),
                ),
              ),
              const Txt.sub(AccountWords.deskLine, muted: true),
            ], gap: 10),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(label: AccountWords.shareCode, onPressed: () => unawaited(_share(p))),
          ),
          if (_said case final s?) ...[const SizedBox(height: 12), Txt.sub(s, color: c.warningDeep)],
        ],
        const SizedBox(height: 20),
        const SoonCard(title: AccountWords.linkSoon, line: AccountWords.linkSoonLine),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- PROPLAN

/// PROPLAN: Pro at the founder's prices, a 7-day trial; paying switches on soon, so the trial says so and charges
/// nothing.
class ProPlanScreen extends StatefulWidget {
  const ProPlanScreen({super.key});

  @override
  State<ProPlanScreen> createState() => _ProPlanScreenState();
}

class _ProPlanScreenState extends State<ProPlanScreen> {
  String _every = 'month';
  bool _asked = false;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return DetailScaffold(
      onBack: () => back(context),
      title: AccountWords.planTitle,
      sections: [
        Align(
          alignment: Alignment.centerLeft,
          child: KindPill(label: AccountWords.onFree, palette: PorcelainKind.later.palette(p.colors)),
        ),
        const SizedBox(height: 16),
        SegmentedCapsule<String>(
          options: const [('month', AccountWords.monthly), ('year', AccountWords.yearly)],
          selected: _every,
          onChanged: (v) => setState(() => _every = v),
        ),
        const SizedBox(height: 16),
        PorcelainCard(
          hero: true,
          child: Stacked([
            Txt.title(_every == 'month' ? AccountWords.perMonth : AccountWords.perYear),
            const Txt.sub(AccountWords.trial, muted: true),
            for (final f in AccountWords.includes)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: RisoIcon(RisoGlyph.check, size: 20, color: p.palette.deep, printed: false),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Txt(f)),
                ],
              ),
          ], gap: 10),
        ),
        const SizedBox(height: 12),
        const Txt.label(AccountWords.freeNote, muted: true),
        if (_asked) ...[
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: const SoonCard(title: AccountWords.paySoon, line: ''),
          ),
        ],
      ],
      action: CapsuleButton(
        label: AccountWords.startTrial,
        large: true,
        expand: true,
        onPressed: _asked ? null : () => setState(() => _asked = true),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P11a–d

/// P11a: what's paid, what's on the way, the next payout. In the real app (and P11a-soon) money doesn't move through
/// ApneDoctors yet, so it says that and nothing else; the atlas draws the screen with sample numbers, marked so.
class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key, this.sample = false});

  final bool sample;

  @override
  Widget build(BuildContext context) {
    final drawn = sample && LiveWorld.read(context)?.pro == null;
    final p = Porcelain.of(context);
    final next = istDay(clock.now()).add(Duration(days: (DateTime.friday - istDay(clock.now()).weekday) % 7 + 1));
    return DetailScaffold(
      onBack: () => back(context),
      title: AccountWords.moneyTitle,
      sections: drawn
          ? [
              Align(
                alignment: Alignment.centerLeft,
                child: KindPill(label: AccountWords.sample, palette: PorcelainKind.later.palette(p.colors)),
              ),
              const SizedBox(height: 12),
              PorcelainCard(
                hero: true,
                child: Wrap(
                  spacing: 28,
                  runSpacing: 12,
                  children: [_Big(_rupees(38400), AccountWords.paid), _Big(_rupees(6200), AccountWords.onTheWay)],
                ),
              ),
              const SizedBox(height: 8),
              Txt.sub(AccountWords.nextPayout(next), muted: true),
              const SizedBox(height: 20),
              ListCard(
                children: [
                  ListRow(
                    title: AccountWords.thisMonth,
                    leading: const ProIconCircle(RisoGlyph.calendar),
                    onTap: () => to(context, 'P11b'),
                  ),
                  ListRow(
                    title: AccountWords.payouts,
                    leading: const ProIconCircle(RisoGlyph.rupee),
                    onTap: () => to(context, 'P11c'),
                  ),
                  ListRow(
                    title: AccountWords.bankTax,
                    leading: const ProIconCircle(RisoGlyph.idcard),
                    onTap: () => to(context, 'P11d'),
                  ),
                ],
              ),
            ]
          : const [SoonCard(title: AccountWords.moneySoon, line: AccountWords.moneySoonLine)],
    );
  }
}

Widget _amounts(List<(String, int)> rows, {String? total}) => PorcelainCard(
  child: Stacked([
    for (final (k, v) in rows)
      Row(
        children: [
          Expanded(child: Txt(k)),
          Txt(v < 0 ? '− ${_rupees(-v)}' : _rupees(v), tabular: true),
        ],
      ),
    if (total != null) Txt.row(total),
  ], gap: 10),
);

/// P11b: this month's consults, fees, refunds and the platform fee (sample numbers).
class MonthScreen extends StatelessWidget {
  const MonthScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    onBack: () => back(context),
    title: AccountWords.thisMonth,
    sections: [
      Align(
        alignment: Alignment.centerLeft,
        child: KindPill(label: AccountWords.sample, palette: PorcelainKind.later.palette(Porcelain.of(context).colors)),
      ),
      const SizedBox(height: 12),
      _amounts(const [(AccountWords.fees, 89000), (AccountWords.refunds, -1000), (AccountWords.ourFee, -4400)]),
      const SizedBox(height: 8),
      const Txt.sub('178 consults', muted: true),
    ],
  );
}

/// P11c: one payout, line by line: fees, the platform fee, GST on it, TDS, and what reached you (sample numbers).
class PayoutScreen extends StatelessWidget {
  const PayoutScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    onBack: () => back(context),
    title: AccountWords.payouts,
    sections: [
      Align(
        alignment: Alignment.centerLeft,
        child: KindPill(label: AccountWords.sample, palette: PorcelainKind.later.palette(Porcelain.of(context).colors)),
      ),
      const SizedBox(height: 12),
      _amounts(const [
        ('${AccountWords.consults}: 14', 7000),
        (AccountWords.ourFee, -350),
        (AccountWords.gst, -63),
        (AccountWords.tds, -7),
        (AccountWords.net, 6580),
      ]),
      const SizedBox(height: 12),
      const Txt.label(AccountWords.accountant, muted: true),
    ],
  );
}

/// P11d: the bank account, PAN, GSTIN and TDS certificates (sample, masked).
class BankTaxScreen extends StatelessWidget {
  const BankTaxScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    onBack: () => back(context),
    title: AccountWords.bankTax,
    sections: [
      Align(
        alignment: Alignment.centerLeft,
        child: KindPill(label: AccountWords.sample, palette: PorcelainKind.later.palette(Porcelain.of(context).colors)),
      ),
      const SizedBox(height: 12),
      PorcelainCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _line(AccountWords.bank, 'HDFC Bank ···· 4821 · checked with a ₹1 deposit'),
            _line(AccountWords.pan, '·····1234F'),
            _line(AccountWords.gstin, AccountWords.gstinNone),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const SoonCard(title: AccountWords.form16a, line: 'One each quarter, to download.'),
    ],
  );
}

// ---------------------------------------------------------------------------------------------------------- PRONOTE

/// PRONOTE: what reaches you and when. Red flags are always on; nothing reaches the phone until notifications
/// switch on, so it says so.
class ProNotifyScreen extends StatefulWidget {
  const ProNotifyScreen({super.key});

  @override
  State<ProNotifyScreen> createState() => _ProNotifyScreenState();
}

class _ProNotifyScreenState extends State<ProNotifyScreen> {
  final Map<String, bool> _on = {'brief': true, 'messages': true, 'reports': true, 'payouts': true, 'quiet': true};

  Widget _toggle(String key, String title, {String? subtitle}) =>
      ToggleRow(title, subtitle: subtitle, on: _on[key]!, onChanged: (v) => setState(() => _on[key] = v));

  @override
  Widget build(BuildContext context) => DetailScaffold(
    onBack: () => back(context),
    title: AccountWords.notifyTitle,
    sections: [
      const SoonCard(title: AccountWords.pushSoon, line: AccountWords.pushSoonLine),
      const SizedBox(height: 16),
      PorcelainCard(
        child: Stacked([
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ProIconCircle(RisoGlyph.bell),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Txt.row(AccountWords.redFlags), Txt.sub(AccountWords.redFlagsLine, muted: true)],
                ),
              ),
            ],
          ),
          _toggle('brief', AccountWords.brief, subtitle: AccountWords.briefLine),
          _toggle('messages', AccountWords.messages),
          _toggle('reports', AccountWords.reports),
          _toggle('payouts', AccountWords.payoutsNote),
          _toggle('quiet', AccountWords.quiet),
        ], gap: 12),
      ),
    ],
  );
}
