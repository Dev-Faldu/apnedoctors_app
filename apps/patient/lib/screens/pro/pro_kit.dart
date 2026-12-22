// Pro, the doctors' app (plan "Pro"; deep 11–13; look 6e): what every Pro screen shares. The same white ground and
// components as the patient app; Pro's indigo pair replaces the patient pastels only on pills, badges and icon
// circles (1-roles.md), and its bar is Today, Patients, the Assistant orb, Inbox and Studio.

import 'package:flutter/widgets.dart';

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
