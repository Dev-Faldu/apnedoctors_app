// Plans and System (plan Part 4, deep 10, look 6d). Plans are PL1–PL11 here (the lab owns L1–L6). Plus ₹99 a month or
// ₹999 a year, Family ₹199 or ₹1,999 (up to 5), a 7-day trial each (the founder's yes to the proposed prices, 2026-12-23);
// care and safety are free on every plan; paying says it switches on soon until the stores and Razorpay are set up.
// Never pushy: "Free is right for you" when it is, cancel in two taps. System: what to do next, never a code alone;
// SOS and the medical ID work on every system screen.

import 'package:flutter/widgets.dart';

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

Widget _champagne(BuildContext context, String text) {
  final pal = PorcelainRole.plus.palette(Porcelain.of(context).colors);
  return KindPill(label: text, palette: pal);
}

// -------------------------------------------------------------------------------------------------------------- PL1

class PlansPage extends StatelessWidget {
  const PlansPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final s = planSaving(bookingFees: 0, deliveryFees: 0, people: 1);
    return DetailScaffold(
      title: 'Plans',
      hero: const Txt.sub(
        'Care and safety are free on every plan. SOS, crisis help and your records never cost anything.',
        muted: true,
      ),
      sections: [
        if (s.best == 'Free')
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: PorcelainKind.report.palette(c).fill,
              borderRadius: BorderRadius.circular(PorcelainRadius.card),
            ),
            child: Stacked([
              Txt.row('Free is right for you', color: PorcelainKind.report.palette(c).deep),
              Txt.sub(
                'From your last 90 days: no booking or delivery fees to save.',
                color: PorcelainKind.report.palette(c).deep,
              ),
            ], gap: 4),
          ),
        const SizedBox(height: 12),
        for (final (name, price, lines) in const [
          ('Free', '₹0', 'Find, book, your visit day, medicines, records, fam, SOS'),
          ('Plus', '₹99 a month or ₹999 a year', 'No booking fees, free delivery, the whole shared history'),
          ('Family', '₹199 a month or ₹1,999 a year', 'Plus for up to 5 people, each saying yes on their own phone'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PorcelainCard(
              onTap: name == 'Free' ? null : () => to(context, 'PL2'),
              child: Stacked([
                Row(
                  children: [
                    Expanded(child: Txt.title(name)),
                    if (name != 'Free') _champagne(context, '7 days free'),
                  ],
                ),
                Txt.sub(price, tabular: true),
                Txt.sub(lines, muted: true),
              ], gap: 4),
            ),
          ),
      ],
    );
  }
}

class TrialPage extends StatelessWidget {
  const TrialPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Start your free week',
    hero: const Txt.sub('Plus, free for 7 days. It ends on 31 Dec; we remind you on 29 Dec.', muted: true),
    sections: const [
      ListRow(title: 'No booking fees', chevron: false),
      ListRow(title: 'Free delivery on medicines', chevron: false),
      ListRow(title: 'Your whole shared history in one place', chevron: false),
      SizedBox(height: 12),
      SoonCard(title: 'Paying switches on soon', line: 'Through your phone’s store. Nothing is charged until then.'),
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
    hero: const Txt.sub('₹99 a month or ₹999 a year after 7 free days, once paying switches on.', muted: true),
    sections: const [
      ListRow(title: 'No booking fees', chevron: false),
      ListRow(title: 'Free delivery on medicines', chevron: false),
      ListRow(title: 'Your whole shared history in one place', chevron: false),
      SizedBox(height: 12),
      SoonCard(
        title: 'Paying switches on soon',
        line: 'Through your phone’s store. Until then you’re on Free and nothing is charged.',
      ),
    ],
    action: dock('Back to plans', () => back(context)),
  );
}

/// PL5 in the real app: everyone is on Free until paying switches on.
class LiveYourPlanPage extends StatelessWidget {
  const LiveYourPlanPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your plan',
    sections: const [
      PorcelainCard(
        child: Stacked([
          Txt.title('Free'),
          Txt.sub('Find, book, your visit day, medicines, records, fam and SOS. Care and safety are always free.'),
        ], gap: 6),
      ),
      SizedBox(height: 12),
      SoonCard(title: 'Plus and Family', line: 'Paying switches on soon, through your phone’s store.'),
    ],
    action: dock('See plans', () => to(context, 'PL1')),
  );
}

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
      PorcelainCard(
        child: Stacked([
          Txt.row('ApneDoctors Plus'),
          Txt.sub('Free for 7 days, then ₹99 a month. Cancel any time in the store.', tabular: true),
        ], gap: 4),
      ),
      SizedBox(height: 12),
      SoonCard(title: 'The store’s sheet', line: 'Opens here once subscriptions are set up with Apple and Google.'),
    ],
    action: dock('Continue', () => to(context, 'PL4')),
  );
}

class WelcomePlusPage extends StatelessWidget {
  const WelcomePlusPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = PorcelainRole.plus.palette(c);
    return FullMoment(
      hero: Container(
        width: 112,
        height: 112,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: pal.fill, width: 6),
          color: c.card,
        ),
        alignment: Alignment.center,
        child: RisoIcon(RisoGlyph.check, size: 40, color: pal.deep, printed: false),
      ),
      title: 'Welcome to Plus',
      line: 'No booking fees. Free delivery. Your whole history in one place.',
      actions: [CapsuleButton(label: 'Back to Today', expand: true, onPressed: () => to(context, 'TODAY'))],
    );
  }
}

class YourPlanPage extends StatelessWidget {
  const YourPlanPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your plan',
    sections: [
      PorcelainCard(
        child: Stacked([
          Row(
            children: [
              const Expanded(child: Txt.title('Plus')),
              _champagne(context, 'Member'),
            ],
          ),
          const Txt.sub('₹99 a month · renews 24 Jan 2027', tabular: true),
        ], gap: 6),
      ),
    ],
    action: dock2('Change', () => to(context, 'PL1'), 'Cancel', () => to(context, 'PL8')),
  );
}

class FamilyPlanPage extends StatelessWidget {
  const FamilyPlanPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Family members',
    hero: const Txt.sub('Up to 5. Each adult says yes on their own phone, like fam.', muted: true),
    sections: [
      const ListRow(title: 'Priya (you)', subtitle: 'On Family', chevron: false),
      const ListRow(title: 'Mumma', subtitle: 'On Family', chevron: false),
      const ListRow(leading: LiveDot(), title: 'Papa', subtitle: 'Waiting for his yes', chevron: false),
      ListRow(title: 'Add someone', onTap: () => to(context, 'ADDFAM')),
    ],
  );
}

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
        'You’re on Free. Nothing of yours is lost; booking fees are back.',
        'See plans',
        'PL1',
      ),
    };
    return DetailScaffold(
      title: title,
      sections: [PorcelainCard(child: Txt.sub(line))],
      action: dock(action, () => to(context, go)),
    );
  }
}

class GiveMonthPage extends StatelessWidget {
  const GiveMonthPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Give a month, get a month',
    hero: const Txt.sub(
      'When a friend subscribes with your code, you both get a month free. No pressure, no leaderboard.',
      muted: true,
    ),
    sections: [
      PorcelainCard(
        child: Center(child: Text('PRIYA-7K4M', style: PorcelainText.headline.copyWith(letterSpacing: 2))),
      ),
      const SizedBox(height: 12),
      const SoonCard(title: 'Codes switch on with subscriptions', line: 'Through the stores’ own offer codes.'),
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
