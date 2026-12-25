// Porcelain's own boards, built from the kit with the boards' sample words, for the kit's tests and goldens. These
// are design checks, never shipped: the real screens fill the same scaffolds with real data.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/moving.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/riso_icon.dart';
import 'package:apnedoctors/core/porcelain/scaffolds.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';

/// Today, as board "1. Porcelain" (docs/design/porcelain/canvas/Main.dc.html).
class SampleToday extends StatefulWidget {
  const SampleToday({super.key});

  @override
  State<SampleToday> createState() => _SampleTodayState();
}

class _SampleTodayState extends State<SampleToday> {
  var taken = false;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return PorcelainHomeScaffold(
      topLeft: RotatingPill(
        faces: [
          (
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const RisoIcon(RisoGlyph.sun, size: 20, alive: true),
                  const SizedBox(width: 10),
                  Text(
                    '24°',
                    style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 10),
                  Container(width: 1, height: 18, color: c.hairline),
                  const SizedBox(width: 10),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: c.airModerate, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text('AQI 152', style: PorcelainText.label.copyWith(color: c.ink)),
                ],
              ),
            ),
            '24 degrees, air quality 152',
          ),
          (
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RisoIcon(RisoGlyph.search, size: 20, color: c.muted),
                  const SizedBox(width: 10),
                  Text('Search everything', style: PorcelainText.sub.copyWith(color: c.muted)),
                ],
              ),
            ),
            'Search everything',
          ),
        ],
      ),
      topRight: Container(
        height: 52,
        padding: const EdgeInsets.all(4),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 44, height: 44, child: Center(child: RisoIcon(RisoGlyph.bell, size: 24))),
            const SizedBox(width: 2),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: c.blush, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text('P', style: PorcelainText.row.copyWith(color: c.blushDeep)),
            ),
          ],
        ),
      ),
      dateLine: Row(
        children: [
          const RisoIcon(RisoGlyph.today, size: 18),
          const SizedBox(width: 7),
          Text('Tuesday, 1 December', style: PorcelainText.label.copyWith(color: c.muted)),
        ],
      ),
      greeting: 'Good morning, Priya',
      rolling: RollingText(
        style: PorcelainText.body.copyWith(color: c.muted, height: 22 / 16),
        lines: [('4 things today. Swipe through them.', c.peachPrint), ('Ba took her 9:00 tablets.', c.blushPrint)],
      ),
      stack: FloatStack(
        cards: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        KindPill(label: 'Now', palette: PorcelainKind.now.palette(c), now: true),
                        Text('9:00, after breakfast', style: PorcelainText.label.copyWith(color: c.muted)),
                      ],
                    ),
                  ),
                  const StackCount(index: 0, total: 4),
                ],
              ),
              const SizedBox(height: 6),
              Text('Your morning dose', style: PorcelainText.title.copyWith(color: c.ink)),
              Text('2 tablets, as Dr Mehta wrote', style: PorcelainText.sub.copyWith(color: c.muted)),
              const SizedBox(height: 18),
              if (!taken)
                Row(
                  children: [
                    Expanded(
                      child: CapsuleButton(
                        label: 'Mark as taken',
                        icon: RisoGlyph.check,
                        expand: true,
                        onPressed: () => setState(() => taken = true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    CapsuleButton(label: 'Later', icon: RisoGlyph.clock, tone: CapsuleTone.white, onPressed: () {}),
                  ],
                )
              else
                TakenPill(label: 'Taken at 9:02', onUndo: () => setState(() => taken = false)),
              TextLink(label: 'Why am I seeing this?', onPressed: () {}),
            ],
          ),
          Text('Leave by 10:20 for Dr Mehta.', style: PorcelainText.title.copyWith(color: c.ink)),
          Text('Your blood test is in.', style: PorcelainText.title.copyWith(color: c.ink)),
          Text('Ba took her 9:00 tablets.', style: PorcelainText.title.copyWith(color: c.ink)),
        ],
      ),
      sections: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle('Later today'),
            ListCard(
              children: [
                ListRow(
                  leading: const IconCircle(glyph: RisoGlyph.ticket, kind: PorcelainKind.visit),
                  title: 'Dr Mehta, token 14',
                  subtitle: 'Live: 4 ahead, leave by 10:20',
                  live: true,
                  onTap: () {},
                ),
                ListRow(
                  leading: const IconCircle(glyph: RisoGlyph.tube, kind: PorcelainKind.report),
                  title: 'Your blood test is in',
                  subtitle: '6 values ready, 2 with Dr Mehta',
                  onTap: () {},
                ),
                ListRow(
                  leading: const IconCircle(glyph: RisoGlyph.fam, kind: PorcelainKind.fam),
                  title: 'Ba took her 9:00 tablets',
                  subtitle: 'Fam, 8 minutes ago',
                ),
              ],
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Drift(
                phase: .3,
                child: PastelTile(
                  label: "Your body's chat",
                  body: 'Heart: 7,800 steps yesterday. Proud of us.',
                  palette: PorcelainKind.now.palette(c),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Drift(
                phase: .7,
                child: PastelTile(
                  label: 'ApneDoctors Mind',
                  body: 'One slow minute, whenever you need it',
                  palette: PorcelainRole.mind.palette(c),
                ),
              ),
            ),
          ],
        ),
      ],
      bar: PorcelainBar(current: 0, onTab: (_) {}, onAsk: () {}),
    );
  }
}

/// G1, "What's your number?", as board SignNumber.
class SampleNumber extends StatelessWidget {
  const SampleNumber({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return FlowStepScaffold(
      onBack: () {},
      step: 0,
      total: 5,
      question: "What's your number?",
      line: "We'll text you a code to sign in. No calls, no spam.",
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.ink, width: 1.5),
              boxShadow: p.shadows.floatCard,
            ),
            child: Row(
              children: [
                Text(
                  '+91',
                  style: PorcelainText.title.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 14),
                Container(width: 1, height: 26, color: c.hairlineStrong),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    '98250 41312',
                    style: PorcelainText.title.copyWith(color: c.ink, fontWeight: FontWeight.w600, letterSpacing: 1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: Container(height: 1, color: c.hairline)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('or', style: PorcelainText.caption.copyWith(color: c.muted)),
              ),
              Expanded(child: Container(height: 1, color: c.hairline)),
            ],
          ),
          const SizedBox(height: 18),
          CapsuleButton(label: 'Continue with Google', tone: CapsuleTone.white, large: true, onPressed: () {}),
        ],
      ),
      action: CapsuleButton(label: 'Send code', large: true, expand: true, onPressed: () {}),
      footer: Text(
        'By continuing you agree to our Terms and Privacy.',
        textAlign: TextAlign.center,
        style: PorcelainText.caption.copyWith(color: c.muted),
      ),
    );
  }
}

/// F8, "You're in", as a Full moment.
class SampleTokenMoment extends StatelessWidget {
  const SampleTokenMoment({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      onClose: () {},
      hero: Column(
        children: [
          const RisoIcon(RisoGlyph.ticket, size: 120, alive: true),
          Text('14', style: PorcelainText.display.copyWith(color: c.ink, fontSize: 64, height: 1)),
        ],
      ),
      title: "You're in. Token 14.",
      line: 'Leave by 10:20. Your place goes live on the day.',
      actions: [
        CapsuleButton(label: 'Add to calendar', icon: RisoGlyph.calendar, tone: CapsuleTone.white, onPressed: () {}),
        CapsuleButton(label: 'Done', large: true, expand: true, onPressed: () {}),
      ],
    );
  }
}

/// A sample's journey, as a Detail page with the status line and a "switches on soon" card.
class SampleJourney extends StatelessWidget {
  const SampleJourney({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    onBack: () {},
    title: "Your sample's journey",
    hero: const StatusLine(
      current: 2,
      steps: [('Collected', '8:10 am'), ('At the lab', '9:02 am'), ('Testing', 'Now'), ('Signed off', null)],
    ),
    sections: [
      const SoonCard(
        title: 'Reading switches on soon',
        line: 'Photos of paper reports will be read for you. Until then, type the values as printed.',
        manual: 'Type them in',
      ),
      ListCard(
        children: [
          ListRow(
            leading: const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.report),
            title: 'City Diagnostics',
            subtitle: 'NABL accredited',
            onTap: () {},
          ),
        ],
      ),
    ],
    action: CapsuleButton(label: 'Back to Today', large: true, expand: true, onPressed: () {}),
  );
}

/// Pumps a sample in Porcelain at a size, text scale and theme, with motion off so every frame is exact.
Future<void> pumpPorcelain(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
  double textScale = 1,
  bool night = false,
  bool motion = false,
  GlobalKey? key,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
          disableAnimations: !motion,
          padding: const EdgeInsets.only(top: 47, bottom: 34),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Navigator(
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) =>
                  PorcelainScope(mode: night ? PorcelainMode.night : PorcelainMode.day, child: child),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
