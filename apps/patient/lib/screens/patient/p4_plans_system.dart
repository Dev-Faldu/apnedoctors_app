// Plans and System (plan Part 4, deep 10, look 6d). Plans are PL1–PL11 here (the lab owns L1–L6). Plus ₹99 a month or
// ₹999 a year, Family ₹199 or ₹1,999 (up to 5), a 7-day trial each (the founder's yes to the proposed prices, 2026-12-23);
// care and safety are free on every plan; paying says it switches on soon until the stores and Razorpay are set up.
// Never pushy: "Free is right for you" when it is, cancel in two taps. System: what to do next, never a code alone;
// SOS and the medical ID work on every system screen.

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/companion/companion.dart' show AiPlanCopy, AiUse;
import '../../shared/widgets/living_a.dart';

import '../atlas.dart';
import '../kit.dart';
import 'p4_system_live.dart';

const _plans = 'Plans';
const _system = 'System';

ScreenEntry _p(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _plans);
ScreenEntry _s(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _system);

final List<ScreenEntry> plansSystemScreens = [
  _p('PL1', 'Plans: Free, Plus, Family', (c) => const PlansPage()),
  _p('PL2', 'Start your free week', (c) => LiveWorld.maybeOf(c) != null ? const LiveTrialPage() : const TrialPage()),
  _p('PL3', 'Subscribe on your phone’s store', (c) => const StorePage()),
  _p('PL4', 'Welcome to Plus', (c) => const WelcomePlusPage()),
  _p('PL5', 'Your plan', (c) => LiveWorld.maybeOf(c) != null ? const LiveYourPlanPage() : const YourPlanPage()),
  _p('PL6', 'Family members', (c) => const FamilyPlanPage()),
  _p('PL7', 'Trial ends soon', (c) => const PlanNoticePage(kind: PlanNotice.trialEnds)),
  _p('PL8', 'Cancel', (c) => const PlanNoticePage(kind: PlanNotice.cancelled)),
  _p('PL9', 'Renewal didn’t go through', (c) => const PlanNoticePage(kind: PlanNotice.renewal)),
  _p('PL10', 'Plan ended', (c) => const PlanNoticePage(kind: PlanNotice.ended)),
  _p('PL11', 'Give a month, get a month', (c) => const GiveMonthPage()),
  // in the real app each is the live page (p4_system_live.dart): the launch gate, the launch check and the router open
  // them; the atlas keeps the drawn ones
  _s('X12', 'Signed out', (c) => _sys(c, const LiveSignedOut(), const SystemPage(kind: SystemState.signedOut))),
  _s('X13', 'Update required', (c) {
    return _sys(c, const LiveRequirementPage(paused: false), const SystemPage(kind: SystemState.update));
  }),
  _s('X14', 'Down for maintenance', (c) {
    return _sys(c, const LiveRequirementPage(paused: true), const SystemPage(kind: SystemState.maintenance));
  }),
  _s('X15', 'Something went wrong', (c) => _sys(c, const LiveWentWrong(), const SystemPage(kind: SystemState.wrong))),
  _s('X16', 'Account on hold', (c) => const SystemPage(kind: SystemState.hold)),
  _s('OFF', 'Offline', (c) => _sys(c, const LiveOfflinePage(), const OfflinePage())),
];

Widget _sys(BuildContext c, Widget live, Widget drawn) => LiveWorld.maybeOf(c) != null ? live : drawn;

/// What a plan would have saved from someone's own last 90 days: booking and delivery fees, family members.
({int plus, int family, String best}) planSaving({
  required int bookingFees,
  required int deliveryFees,
  required int people,
}) {
  final plus = bookingFees + deliveryFees - 99 * 3;
  final family = (people > 1 ? (bookingFees + deliveryFees) * people : bookingFees + deliveryFees) - 199 * 3;
  final best = plus <= 0 && family <= 0 ? 'Free' : (family > plus ? 'Family' : 'Plus');
  return (plus: plus, family: family, best: best);
}

/// Every word the plans say, and only what's true: what a plan has today is the assistant (the founder: Claude only for
/// people who pay); visits have no booking fee on any plan, so none is promised away.
abstract final class PlanWords {
  static const careFree =
      'Care and safety are free on every plan. SOS, crisis help, your visits and your records never cost anything.';
  static const freeRight = 'Free is right for you';
  static const freeRightLine = 'Everything you use today is free. A plan adds your own assistant.';
  static const free = 'Free';
  static const freeLine = 'Find, book, your visit day, medicines, records, fam and SOS.';
  static const plus = 'Plus';
  static const family = 'Family';
  static const plusPrice = '₹99 a month or ₹999 a year';
  static const familyPrice = '₹199 a month or ₹1,999 a year';
  static const freeWeek = '7 days free';
  static const plusLines = [
    'Your own assistant on Claude: it plans the steps and does them with your yes',
    'A 5-hour window and a week of questions, like Anthropic’s own plans',
    'More on credit you add, when you want it',
  ];
  static const familyLines = [
    'Plus for you and up to 4 people from your fam',
    'One shared window and week; each person’s credit stays their own',
    'Anyone can leave whenever they like',
  ];
  static const paySoon = 'Paying switches on soon';
  static const paySoonLine = 'Through your phone’s store. Until then you’re on Free and nothing is charged.';
  static const afterWeek = '₹99 a month or ₹999 a year after 7 free days, once paying switches on.';
  static const welcome = 'Welcome to Plus';
  static const welcomeLine = 'Your assistant is on. Care and safety stay free, as they always are.';
  static const yourPlan = 'Your plan';
  static const youreFree = 'You’re on Free';
  static const plansSoon = 'Plus and Family';
  static const plansSoonLine = 'Paying switches on soon, through your phone’s store.';
  static const member = 'Member';
  static const upToFive = 'Up to 5 of you';
}

MemberTier _tier(String? plan) => switch (plan) {
  'family' => MemberTier.family,
  'pro' => MemberTier.pro,
  _ => MemberTier.plus,
};

/// Five places on a Family card: the people on it, then the room left.
class _FamilyBeads extends StatelessWidget {
  const _FamilyBeads({this.names = const []});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final m = memberColours(c, MemberTier.family);
    return Semantics(
      label: names.isEmpty ? PlanWords.upToFive : '${names.join(', ')}, and room for ${5 - names.length} more',
      child: ExcludeSemantics(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < 5; i++)
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < names.length ? c.card : null,
                  border: Border.all(color: i < names.length ? m.foil : m.deep.withValues(alpha: .35)),
                ),
                child: i < names.length
                    ? Text(
                        names[i].characters.first.toUpperCase(),
                        style: PorcelainText.label.copyWith(color: m.deep, fontWeight: FontWeight.w700),
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PL1

class PlansPage extends StatelessWidget {
  const PlansPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final s = planSaving(bookingFees: 0, deliveryFees: 0, people: 1);
    final mint = PorcelainKind.report.palette(c);
    return DetailScaffold(
      title: 'Plans',
      hero: const Txt.sub(PlanWords.careFree, muted: true),
      sections: [
        if (s.best == 'Free')
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: mint.fill, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
            child: Stacked([
              Txt.row(PlanWords.freeRight, color: mint.deep),
              Txt.sub(PlanWords.freeRightLine, color: mint.deep),
            ], gap: 4),
          ),
        PorcelainCard(
          child: Stacked([
            const Txt.title(PlanWords.free),
            const Txt.sub('₹0', tabular: true),
            const Txt.sub(PlanWords.freeLine, muted: true),
          ], gap: 4),
        ),
        MemberCard(
          tier: MemberTier.plus,
          title: PlanWords.plus,
          price: PlanWords.plusPrice,
          badge: const MemberBadge(PlanWords.freeWeek),
          lines: PlanWords.plusLines,
          shine: MemberShine.loop,
          onTap: () => to(context, 'PL2'),
        ),
        MemberCard(
          tier: MemberTier.family,
          title: PlanWords.family,
          price: PlanWords.familyPrice,
          badge: const MemberBadge(PlanWords.freeWeek),
          lines: PlanWords.familyLines,
          footer: const _FamilyBeads(),
          onTap: () => to(context, 'PL2'),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PL2

class TrialPage extends StatelessWidget {
  const TrialPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Start your free week',
    hero: const Txt.sub('Plus, free for 7 days. It ends on 31 Dec; we remind you on 29 Dec.', muted: true),
    sections: const [
      MemberCard(
        tier: MemberTier.plus,
        title: PlanWords.plus,
        price: PlanWords.plusPrice,
        badge: MemberBadge(PlanWords.freeWeek),
        lines: PlanWords.plusLines,
        shine: MemberShine.loop,
      ),
      SoonCard(title: PlanWords.paySoon, line: 'Through your phone’s store. Nothing is charged until then.'),
    ],
    action: dock('Start free week', () => to(context, 'PL3')),
  );
}

/// PL2 in the real app: what Plus has, and that paying switches on soon. Nothing starts, nothing is charged, and you stay
/// on Free (no made-up end date).
class LiveTrialPage extends StatelessWidget {
  const LiveTrialPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Plus, free for a week',
    hero: const Txt.sub(PlanWords.afterWeek, muted: true),
    sections: const [
      MemberCard(
        tier: MemberTier.plus,
        title: PlanWords.plus,
        price: PlanWords.plusPrice,
        badge: MemberBadge(PlanWords.freeWeek),
        lines: PlanWords.plusLines,
        shine: MemberShine.loop,
      ),
      SoonCard(title: PlanWords.paySoon, line: PlanWords.paySoonLine),
    ],
    action: dock('Back to plans', () => back(context)),
  );
}

// -------------------------------------------------------------------------------------------------------------- PL5

/// PL5 in the real app: the plan the account has (`my_ai_usage`), as its member card; on Free until paying switches on.
class LiveYourPlanPage extends StatefulWidget {
  const LiveYourPlanPage({super.key});

  @override
  State<LiveYourPlanPage> createState() => _LiveYourPlanPageState();
}

class _LiveYourPlanPageState extends State<LiveYourPlanPage> {
  AiUse? _use;

  @override
  void initState() {
    super.initState();
    final you = LiveWorld.read(context)?.you;
    _use = you?.aiUseKept;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (you == null) return;
      try {
        final u = await you.companion.aiUse();
        if (mounted) setState(() => _use = you.aiUseKept = u);
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final u = _use;
    final now = clock.now();
    final plan = u?.plan;
    return DetailScaffold(
      title: PlanWords.yourPlan,
      sections: plan == null
          ? const [
              PorcelainCard(
                child: Stacked([
                  Txt.title(PlanWords.free),
                  Txt.sub('${PlanWords.freeLine} Care and safety are always free.'),
                ], gap: 6),
              ),
              SoonCard(title: PlanWords.plansSoon, line: PlanWords.plansSoonLine),
            ]
          : [
              MemberCard(
                tier: _tier(plan),
                title: AiPlanCopy.name[plan] ?? PlanWords.yourPlan,
                note: u!.sharedBy == null ? AiPlanCopy.plan(u, now) : AiPlanCopy.sharedPlan(u.sharedBy!),
                badge: const MemberBadge(PlanWords.member),
                shine: MemberShine.loop,
              ),
              ListCard(
                children: [
                  ListRow(title: AiPlanCopy.window, subtitle: AiPlanCopy.used(u.session, now), chevron: false),
                  ListRow(title: AiPlanCopy.week, subtitle: AiPlanCopy.used(u.week, now), chevron: false),
                  ListRow(title: 'AI settings', onTap: () => to(context, 'PF6')),
                ],
              ),
            ],
      action: dock('See plans', () => to(context, 'PL1')),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PL3

class StorePage extends StatelessWidget {
  const StorePage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Before the store opens',
    hero: const Txt.sub(
      'Plans are paid through the App Store or Google Play. Visits and medicines are paid separately.',
      muted: true,
    ),
    sections: const [
      MemberCard(
        tier: MemberTier.plus,
        compact: true,
        eyebrow: 'ApneDoctors Plus',
        title: 'Free for 7 days',
        note: 'Then ₹99 a month. Cancel any time in the store.',
      ),
      SoonCard(title: 'The store’s sheet', line: 'Opens here once subscriptions are set up with Apple and Google.'),
    ],
    action: dock('Continue', () => to(context, 'PL4')),
  );
}

// -------------------------------------------------------------------------------------------------------------- PL4

class WelcomePlusPage extends StatelessWidget {
  const WelcomePlusPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: MemberRing(
        child: Container(
          decoration: BoxDecoration(
            color: c.card,
            shape: BoxShape.circle,
            boxShadow: Porcelain.of(context).shadows.floatOrb,
          ),
          alignment: Alignment.center,
          child: LivingA(mood: AMood.happy, size: 54, eyes: c.brandEyes),
        ),
      ),
      title: PlanWords.welcome,
      line: PlanWords.welcomeLine,
      actions: [CapsuleButton(label: 'Back to Today', expand: true, onPressed: () => to(context, 'TODAY'))],
    );
  }
}

class YourPlanPage extends StatelessWidget {
  const YourPlanPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: PlanWords.yourPlan,
    sections: const [
      MemberCard(
        tier: MemberTier.plus,
        title: PlanWords.plus,
        price: '₹99 a month',
        note: 'Renews 24 Jan 2027',
        badge: MemberBadge(PlanWords.member),
        lines: PlanWords.plusLines,
        shine: MemberShine.loop,
      ),
    ],
    action: dock2('Change', () => to(context, 'PL1'), 'Cancel', () => to(context, 'PL8')),
  );
}

// -------------------------------------------------------------------------------------------------------------- PL6

class FamilyPlanPage extends StatelessWidget {
  const FamilyPlanPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Family members',
    hero: const Txt.sub('Up to 5. Each adult says yes on their own phone, like fam.', muted: true),
    sections: [
      const MemberCard(
        tier: MemberTier.family,
        compact: true,
        title: PlanWords.family,
        note: '2 of 5 on the plan',
        badge: MemberBadge(PlanWords.member),
        footer: _FamilyBeads(names: ['Priya', 'Mumma']),
      ),
      ListCard(
        children: [
          const ListRow(title: 'Priya (you)', subtitle: 'On Family', chevron: false),
          const ListRow(title: 'Mumma', subtitle: 'On Family', chevron: false),
          const ListRow(leading: LiveDot(), title: 'Papa', subtitle: 'Waiting for his yes', chevron: false),
          ListRow(title: 'Add someone', onTap: () => to(context, 'ADDFAM')),
        ],
      ),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------- PL7–PL10

enum PlanNotice { trialEnds, cancelled, renewal, ended }

class PlanNoticePage extends StatelessWidget {
  const PlanNoticePage({super.key, required this.kind});
  final PlanNotice kind;

  @override
  Widget build(BuildContext context) {
    final (title, line, action, go) = switch (kind) {
      PlanNotice.trialEnds => (
        'Your free week ends on 31 Dec',
        'Then ₹99 a month. Nothing changes if you cancel before then.',
        'Cancel',
        'PL8',
      ),
      PlanNotice.cancelled => (
        'Cancelled',
        'Plus stays until 14 Jan. Then you’re back on Free, with everything kept.',
        'Back to Today',
        'TODAY',
      ),
      PlanNotice.renewal => (
        'Renewal didn’t go through',
        'The store says the card was declined. Update it in the store; care features keep working, as they’re free.',
        'Open the store',
        'PL3',
      ),
      PlanNotice.ended => (
        'Plus has ended',
        'You’re on Free. Nothing of yours is lost; the assistant waits for a plan.',
        'See plans',
        'PL1',
      ),
    };
    return DetailScaffold(
      title: title,
      hero: const MemberBadge(PlanWords.plus),
      sections: [PorcelainCard(child: Txt.sub(line))],
      action: dock(action, () => to(context, go)),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- PL11

class GiveMonthPage extends StatelessWidget {
  const GiveMonthPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Give a month, get a month',
    hero: const Txt.sub(
      'When a friend subscribes with your code, you both get a month free. No pressure, no leaderboard.',
      muted: true,
    ),
    sections: const [
      MemberCard(
        tier: MemberTier.plus,
        eyebrow: 'Your code',
        title: 'PRIYA-7K4M',
        note: 'A month of Plus, for both of you',
      ),
      SoonCard(title: 'Codes switch on with subscriptions', line: 'Through the stores’ own offer codes.'),
    ],
    action: dock2('Share', () {}, 'Copy', () {}),
  );
}

// ----------------------------------------------------------------------------------------------------------- System

enum SystemState { signedOut, update, maintenance, wrong, hold }

class SystemPage extends StatelessWidget {
  const SystemPage({super.key, required this.kind});
  final SystemState kind;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final (title, line, ink, go) = switch (kind) {
      SystemState.signedOut => (
        'Welcome back',
        'You were signed out for your safety. Sign in again with your number.',
        'Continue',
        'G5',
      ),
      SystemState.update => ('A new version is ready', 'What’s new: your body’s chat and Discover.', 'Update', 'TODAY'),
      SystemState.maintenance => (
        'Back by 3:30 pm',
        'We’re making ApneDoctors better. What’s on this phone still works.',
        'Open your medicines',
        'MD1',
      ),
      SystemState.wrong => (
        'That didn’t work',
        'Something on our side went wrong. Try again, or go back to Today.',
        'Try again',
        'TODAY',
      ),
      SystemState.hold => (
        'Your account is on hold',
        'Many accounts were made from one phone in an hour. If that was your family, tell us.',
        'How to appeal',
        'PS7',
      ),
    };
    return FullMoment(
      hero: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: p.colors.card, shape: BoxShape.circle, boxShadow: p.shadows.floatCard),
        alignment: Alignment.center,
        child: RisoIcon(kind == SystemState.maintenance ? RisoGlyph.moon : RisoGlyph.bell, size: 40),
      ),
      title: title,
      line: line,
      actions: [
        CapsuleButton(label: ink, large: true, expand: true, onPressed: () => to(context, go)),
        if (kind == SystemState.wrong) ...[
          const SizedBox(height: 10),
          CapsuleButton(
            label: 'Go back to Today',
            tone: CapsuleTone.white,
            large: true,
            expand: true,
            onPressed: () => to(context, 'TODAY'),
          ),
          const SizedBox(height: 10),
          const Txt.caption('Send a report (no health details) only if you agree.'),
        ],
        if (kind == SystemState.maintenance) ...[
          const SizedBox(height: 12),
          const Txt.sub('Still works: SOS, your medical ID, medicines, one slow minute.', muted: true),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: CapsuleButton(
                label: 'SOS',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () => to(context, 'SOS1'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CapsuleButton(
                label: 'Medical ID',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () => to(context, 'PF7'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class OfflinePage extends StatelessWidget {
  const OfflinePage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Offline',
    hero: const OfflinePill(),
    sections: const [
      Txt.sub('These still work on this phone, and changes wait to sync:', muted: true),
      ListRow(title: 'Your medicines and today’s doses', chevron: false),
      ListRow(title: 'Your medical ID', chevron: false),
      ListRow(title: 'SOS and emergency numbers', chevron: false),
      ListRow(title: 'One slow minute', chevron: false),
      SizedBox(height: 8),
      Txt.sub(
        'A dose you mark is added, never overwritten. Anything a doctor signed always comes from the server.',
        muted: true,
      ),
    ],
  );
}
