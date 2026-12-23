// Pro, the doctors' app (plan "Pro"; deep 11–13; look 6e): what every Pro screen shares. The same white ground and
// components as the patient app; Pro's indigo pair replaces the patient pastels only on pills, badges and icon
// circles (1-roles.md), and its bar is Today, Patients, the Assistant orb, Inbox and Studio.

import 'package:flutter/widgets.dart';

import '../../shared/headline_fit.dart';
import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';

/// Puts Pro's role under [child]: indigo on pills, badges, icon circles, the orb's ring and the active tab's print.
class ProScope extends StatelessWidget {
  const ProScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Porcelain(data: Porcelain.of(context).withRole(PorcelainRole.pro), child: child);
}

/// A Pro screen in the atlas: its own app, Pro's role.
ScreenEntry proEntry(String part, String id, String name, WidgetBuilder b) => ScreenEntry(
  id,
  name,
  (c) => ProScope(child: b(c)),
  part: part,
  app: 'Pro',
);

/// Pro's bar (board ProToday): Today, Patients, the orb, Inbox, Studio. Money lives in Pro's profile.
const proTabs = [
  BarTab(RisoGlyph.today, 'Today'),
  BarTab(RisoGlyph.patients, 'Patients'),
  BarTab(RisoGlyph.chat, 'Inbox'),
  BarTab(RisoGlyph.studio, 'Studio'),
];

/// Where each tab of Pro's bar goes.
const proTabIds = ['P5', 'PLIST', 'INBOX', 'P6'];

/// The sample doctor and her day. Dr Anjali Mehta is the same doctor patients book in the sample world: general
/// medicine, twelve years, Gujarat Medical Council. Fictional; nothing names a condition, and every medicine and dose
/// is hers to write.
abstract final class ProSample {
  static const doctor = 'Dr Anjali Mehta';
  static const name = 'Anjali Mehta';
  static const short = 'Dr Mehta';
  static const first = 'Anjali';
  static const initials = 'AM';
  static const clinic = 'Mehta Clinic';
  static const area = 'Vastrapur, Ahmedabad';
  static const council = 'Gujarat Medical Council';
  static const councilShort = 'GMC';
  static const number = 'G-24518';
  static const registeredYear = '2010';
  static const today = Sample.today;
  static const phone = '+91 98••• ••614';

  /// As the register lists them.
  static const qualifications = [
    ('MBBS', '2010', 'B. J. Medical College, Ahmedabad'),
    ('MD (General Medicine)', '2013', 'B. J. Medical College, Ahmedabad'),
  ];

  /// What the register's qualifications map to (deep 11, S1's fixed table).
  static const specialty = 'General medicine';
  static const specialtyAs = 'a general physician';
}

/// Pro's icon circle (board ProToday, "Needs you"): the indigo fill, the icon's line in indigo, its pastel print
/// offset as everywhere else. A report keeps its mint circle ([kind]), as the board draws it.
class ProIconCircle extends StatelessWidget {
  const ProIconCircle(this.glyph, {super.key, this.kind, this.size = PorcelainSize.iconCircle});

  final RisoGlyph glyph;

  /// A thing with its own kind (a report's mint) instead of Pro's indigo.
  final PorcelainKind? kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final own = kind?.palette(c);
    final pro = PorcelainRole.pro.palette(c);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: own?.fill ?? pro.fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: RisoIcon(
        glyph,
        size: size * .55,
        color: own == null ? pro.deep : c.ink,
        print: own?.print ?? PorcelainKind.visit.palette(c).print,
        alive: true,
      ),
    );
  }
}

/// A note in a Pro screen: plain (white), or `warning` for something to fix or check. Never a verdict colour.
class ProNote extends StatelessWidget {
  const ProNote({
    super.key,
    required this.title,
    this.body,
    this.glyph = RisoGlyph.records,
    this.warning = false,
    this.footer,
  });

  final String title;
  final String? body;
  final RisoGlyph glyph;
  final bool warning;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ink = warning ? c.warningDeep : c.ink;
    final b = body;
    final f = footer;
    return Semantics(
      container: true,
      liveRegion: warning,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: warning ? c.warning : c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
          border: Border.all(color: warning ? c.warning : c.hairline),
          boxShadow: warning ? const [] : p.shadows.floatCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (warning)
                  Container(
                    width: PorcelainSize.iconCircle,
                    height: PorcelainSize.iconCircle,
                    decoration: BoxDecoration(color: c.card.withValues(alpha: .6), shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: RisoIcon(glyph, size: 22, color: c.warningDeep, printed: false),
                  )
                else
                  ProIconCircle(glyph),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: PorcelainText.row.copyWith(color: ink)),
                      if (b != null) ...[
                        const SizedBox(height: 4),
                        Text(b, style: PorcelainText.body.copyWith(color: warning ? c.warningDeep : c.muted)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (f != null) ...[const SizedBox(height: 14), f],
          ],
        ),
      ),
    );
  }
}

/// Text that grows with large text only until its longest word fills the line, so a long word ("Orthopaedics") never
/// breaks in two on a small phone.
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final most = HeadlineFit.grow(style, HeadlineFit.longestWord(style, text), box.maxWidth);
      return Text(
        text,
        style: style,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: most),
      );
    },
  );
}

/// A dashed outline in the card's radius: a free slot, a place still empty.
class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, this.radius = PorcelainRadius.card, this.color});

  final Widget child;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DashedBoxPainter(color ?? Porcelain.of(context).colors.hairlineStrong, radius),
    child: child,
  );
}

class _DashedBoxPainter extends CustomPainter {
  _DashedBoxPainter(this.colour, this.radius);

  final Color colour;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBoxPainter old) => old.colour != colour || old.radius != radius;
}
