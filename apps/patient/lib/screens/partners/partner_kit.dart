// The Partners app's kit (look 6f): every partner wears its own pair (pharmacy pink, lab orange, imaging blue, home care
// green, ambulance red-soft, blood bank wine, equipment stone, optician teal); a hospital wears ApneDoctors OS blue. Ink capsules
// for the one main action; the kind's fill only on pills, badges and icon circles.

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/partners/partners.dart';
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';

/// Each kind's role in Porcelain.
PorcelainRole partnerRole(ProKind k) => switch (k) {
  ProKind.doctor => PorcelainRole.pro,
  ProKind.pharmacy => PorcelainRole.pharmacy,
  ProKind.lab => PorcelainRole.lab,
  ProKind.imaging => PorcelainRole.imaging,
  ProKind.homecare => PorcelainRole.homecare,
  ProKind.ambulance => PorcelainRole.ambulance,
  ProKind.bloodbank => PorcelainRole.bloodbank,
  ProKind.equipment => PorcelainRole.equipment,
  ProKind.optician => PorcelainRole.optician,
  ProKind.hospital => PorcelainRole.hospital,
};

/// Each kind's riso mark.
RisoGlyph partnerGlyph(ProKind k) => switch (k) {
  ProKind.doctor => RisoGlyph.care,
  ProKind.pharmacy => RisoGlyph.capsule,
  ProKind.lab => RisoGlyph.tube,
  ProKind.imaging => RisoGlyph.camera,
  ProKind.homecare => RisoGlyph.heart,
  ProKind.ambulance => RisoGlyph.pin,
  ProKind.bloodbank => RisoGlyph.drop,
  ProKind.equipment => RisoGlyph.pressure,
  ProKind.optician => RisoGlyph.search,
  ProKind.hospital => RisoGlyph.care,
};

/// The partners PT1 offers, in the plan's order; a hospital comes last (its home is ApneDoctors OS).
const partnerKinds = [
  ProKind.pharmacy,
  ProKind.lab,
  ProKind.imaging,
  ProKind.homecare,
  ProKind.ambulance,
  ProKind.bloodbank,
  ProKind.equipment,
  ProKind.optician,
];

/// A partner screen wears its kind's pair.
class PartnerScope extends StatelessWidget {
  const PartnerScope({super.key, required this.kind, required this.child});
  final ProKind kind;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Porcelain(data: Porcelain.of(context).withRole(partnerRole(kind)), child: child);
}

/// A Partners screen in the atlas.
ScreenEntry partnerEntry(String part, String id, String name, ProKind kind, WidgetBuilder b) => ScreenEntry(
  id,
  name,
  (c) => PartnerScope(kind: kind, child: b(c)),
  part: part,
  app: 'Partners',
);

/// An icon circle in the kind's own fill.
class PartnerCircle extends StatelessWidget {
  const PartnerCircle(this.glyph, {super.key, this.kind, this.size = PorcelainSize.iconCircle});
  final RisoGlyph glyph;

  /// Another kind's pair (PT1's list); null wears this screen's.
  final ProKind? kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final pal = kind == null ? p.palette : partnerRole(kind!).palette(p.colors);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: RisoIcon(glyph, size: size * .55, color: pal.deep, print: pal.print, alive: true),
    );
  }
}

/// A partner's bar (6f): Today, the kind's work, the orb, its records, Money.
List<BarTab> partnerTabs(ProKind k) => [
  const BarTab(RisoGlyph.today, 'Today'),
  BarTab(RisoGlyph.ticket, switch (k) {
    ProKind.lab => 'Samples',
    ProKind.imaging => 'Bookings',
    ProKind.homecare => 'Visits',
    ProKind.ambulance || ProKind.bloodbank => 'Requests',
    ProKind.equipment => 'Rentals',
    _ => 'Orders',
  }),
  BarTab(RisoGlyph.records, switch (k) {
    ProKind.lab || ProKind.imaging => 'Reports',
    ProKind.homecare => 'Notes',
    ProKind.ambulance => 'Jobs',
    ProKind.equipment => 'Items',
    _ => 'Stock',
  }),
  const BarTab(RisoGlyph.rupee, 'Money'),
];

/// Where each of the bar's tabs goes, by kind (screens not built yet say they switch on soon).
List<String> partnerTabIds(ProKind k) => switch (k) {
  ProKind.pharmacy => ['Q1', 'Q3', 'Q6', 'Q7'],
  ProKind.lab => ['L1', 'L2', 'L6', 'PPAY'],
  ProKind.imaging => ['PTODAY', 'I1', 'I3', 'PPAY'],
  ProKind.homecare => ['PTODAY', 'HC1', 'HC2', 'PPAY'],
  ProKind.ambulance => ['PTODAY', 'A1', 'A2', 'PPAY'],
  ProKind.bloodbank => ['PTODAY', 'BB1-req', 'BB1', 'PPAY'],
  ProKind.equipment => ['PTODAY', 'E1-req', 'E1', 'PPAY'],
  ProKind.optician => ['PTODAY', 'O1', 'O1', 'PPAY'],
  _ => ['PTODAY', 'PTODAY', 'PTODAY', 'PPAY'],
};

/// The home of each kind: the pharmacy's Q1, the lab's L1, every other kind's Today.
String partnerHome(ProKind k) => switch (k) {
  ProKind.pharmacy => 'Q1',
  ProKind.lab => 'L1',
  _ => 'PTODAY',
};

/// The bar for [kind] with [current] lit.
Widget partnerBar(BuildContext context, ProKind kind, int current) {
  final ids = partnerTabIds(kind);
  return PorcelainBar(
    tabs: partnerTabs(kind),
    current: current,
    orbLabel: 'Ask your assistant',
    onTab: (i) => to(context, ids[i]),
    onAsk: () => to(context, 'PAI4'),
  );
}

/// The state's palette for a licence's pill.
RolePalette licencePalette(PorcelainColors c, LicenceState s) => switch (s) {
  LicenceState.lapsed => RolePalette(fill: c.sosSoft, deep: c.sos, print: c.sos),
  LicenceState.due7 ||
  LicenceState.due30 ||
  LicenceState.due90 ||
  LicenceState.missing ||
  LicenceState.noDate => RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warning),
  LicenceState.ok => PorcelainKind.report.palette(c),
};

/// Every word of the Partners app's core, in one place.
abstract final class PartnerWords {
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String date(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';

  // PT1
  static const whatTitle = 'What do you run?';
  static const whatLine = 'Pick one. A person at ApneDoctors checks it before anything goes live.';
  static const hospital = 'A hospital';
  static const hospitalLine = 'Your hospital runs on ApneDoctors OS, right here on the phone. Apply here.';
  static const haveCode = 'I have a team code';
  static const doctor = 'I’m a doctor';
  static const next = 'Continue';
  static const pickFirst = 'Pick what you run first.';

  // PT2
  static const verifyTitle = 'Let’s verify you';
  static const verifyLine = 'Exactly as on your licences. A person checks each one against its register.';
  static const personApproves = 'A person approves';
  static const personLine = 'Nothing goes live until a person at ApneDoctors checks it and says yes.';
  static const saving = 'Saving';
  static const fixFirst = 'Fix the marked line first.';
  static const notSaved = 'That wasn’t saved. Check your connection and try again.';
  static const hospitalNote = 'Once approved, your hospital’s home is ApneDoctors OS, right here on the phone.';
  static const osOpen = 'ApneDoctors OS';
  static const osLine = 'Beds, admissions, vitals and who goes home today, for your part.';

  // PT3
  static const teamTitle = 'Your team';
  static const teamLine = 'Each role sees only its own part.';
  static const people = 'People';
  static const waiting = 'Invited, not joined yet';
  static const roles = 'What each role sees';
  static const invite = 'Invite someone';
  static const inviteTitle = 'Invite someone';
  static const inviteName = 'Their name';
  static const invitePhone = 'Their mobile number';
  static const inviteRole = 'Their role';
  static const send = 'Make their code';
  static const you = 'You';
  static const leave = 'Leave this team';
  static const leaveAsk = 'Leave this team?';
  static const leaveLine = 'You stop seeing its work at once. The owner can invite you again.';
  static const leaveYes = 'Leave';
  static const changeRole = 'Their role';
  static const remove = 'Take them off the team';
  static const removeAsk = 'Take them off the team?';
  static const removeLine = 'They stop seeing its work at once. What they did stays in the record.';
  static const removeYes = 'Take them off';
  static const notNow = 'Not now';
  static const cancelInvite = 'Cancel this invite';
  static const sendAgain = 'Send it again';
  static const ownerOnly = 'Only the owner changes the team.';
  static String codeTitle(String name) => 'Code for $name';
  static String codeLine(String name) =>
      'It works only from the number you typed, for 7 days. Send it yourself; $name types it in the app.';
  static String message(String org, String role, String code) =>
      'You’re invited to $org’s team on ApneDoctors as $role. Sign in with this number and type the code '
      '${codeGroups(code)}. It works for 7 days.';
  static const sendWhatsApp = 'Send on WhatsApp';
  static const sendText = 'Send as a text';
  static const done = 'Done';
  static String waitingLine(TeamInvite i) =>
      '${i.phone} · ${i.role.label}${i.expires == null ? '' : ' · until ${date(i.expires!)}'}';

  // join
  static const joinTitle = 'Type your team code';
  static const joinLine = 'The owner sent it to this number. It works for 7 days.';
  static const join = 'Join the team';
  static const joinHint = 'Eight letters and numbers';
  static const alreadyYours = 'You’re already in this team. Open it from your businesses.';

  // the home
  static String greeting(int hour, String first) {
    final part = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return first.isEmpty ? part : '$part, $first';
  }

  static String teamCount(int n) => n == 1 ? 'Just you in the team.' : '$n people in your team.';
  static const paused = 'New orders are paused';
  static String pausedLine(Licence l) => '${l.name} lapsed. Renew it and change it here, and orders start again.';
  static String dueTitle(Licence l) => switch (l.state) {
    LicenceState.missing => '${l.name} isn’t here yet',
    LicenceState.noDate => '${l.name} has no date',
    LicenceState.lapsed => '${l.name} lapsed',
    _ => '${l.name} runs out in ${l.daysLeft} day${l.daysLeft == 1 ? '' : 's'}',
  };
  static String dueLine(Licence l) => switch (l.state) {
    LicenceState.missing => 'Add its number, so a person can check it.',
    LicenceState.noDate => 'Add the date it’s valid until, so we can remind you 90, 30 and 7 days before.',
    LicenceState.lapsed => 'Renew it and change it here.',
    _ => 'Valid until ${date(l.validUntil!)}. Renew it before then.',
  };
  static const licencePill = 'Licence';
  static const teamPill = 'Team';
  static String invitedTitle(TeamInvite i) => '${i.name} hasn’t joined yet';
  static String invitedLine(TeamInvite i) => 'Invited as ${i.role.label}. Send the code again if they lost it.';
  static const seeLicences = 'See licences';
  static const seeTeam = 'See the team';
  static const nothing = 'Nothing needs you';
  static const nothingLine = 'Your licences are in date and everyone has joined.';
  static const business = 'Your business';
  static const ordersSoon = 'Orders switch on soon';
  static const samplesSoon = 'Samples switch on soon';
  static const workSoon = 'Requests switch on soon';
  static const ordersLine = 'When a patient sends you their doctor’s signed prescription, it lands here.';
  static const samplesLine = 'When a doctor asks for tests and the patient picks you, they land here.';
  static const workLine = 'When patients pick you, their requests land here.';
  static const licences = 'Licences';
  static String licencesLine(int n) => n == 0 ? 'All in date' : '$n need${n == 1 ? 's' : ''} a look';
  static const team = 'Team';
  static String teamLine2(int n) => n == 1 ? 'Just you' : '$n people';
  static const machines = 'Your machines';
  static const machinesLine = 'Results from your analysers, as printed';
  static const switchBusiness = 'Your businesses';
  static const asPatient = 'Use ApneDoctors as a patient';
  static const reading = 'Reading your business…';
  static const cantRead = 'Can’t reach ApneDoctors';
  static const cantReadLine = 'Check your connection. What was read last stays here.';
  static const tryAgain = 'Try again';
  static const offline = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const noOrg = 'Your business isn’t open yet';
  static const noOrgLine =
      'It opens once a person at ApneDoctors approves your application. Joining someone’s team? Type their code.';
  static const whereItStands = 'Where my application stands';
  static const caughtUp = 'That’s everything for now.';

  // Q2
  static const licencesTitle = 'Licences';
  static const licencesLede = 'Reminders 90, 30 and 7 days before each runs out.';
  static const needed = 'Needed to take orders';
  static const alsoKept = 'Also kept';
  static String validUntil(Licence l) => l.validUntil == null ? 'No date yet' : 'Valid until ${date(l.validUntil!)}';
  static String statePill(Licence l) => switch (l.state) {
    LicenceState.missing => 'Not added',
    LicenceState.noDate => 'No date',
    LicenceState.lapsed => 'Lapsed',
    LicenceState.ok => 'In date',
    _ => '${l.daysLeft} day${l.daysLeft == 1 ? '' : 's'} left',
  };
  static const ownerChanges = 'Only the owner changes them.';
  static const notYourPart = 'Licences are for the owner, the pharmacist or the pathologist.';
  static const number = 'Number, as on the licence';
  static const until = 'Valid until (day month year)';
  static const untilHint = '31 03 2027';
  static const save = 'Save';
  static const dateWrong = 'Type the date as day, month and year, like 31 03 2027.';

  /// The server's refusals, in words that say what to do next.
  static String refusal(String? word) => switch (word) {
    'not_signed_in' => 'Sign in again to carry on.',
    'not_in_org' => 'You’re not in this business’s team any more.',
    'owner_only' => ownerOnly,
    'owner_stays' => 'The owner stays on the team. Hand it over first.',
    'phone_invalid' => 'Type a 10-digit Indian mobile number.',
    'name_needed' => 'Type their name.',
    'role_unknown' => 'Pick one of this business’s roles.',
    'already_in_team' => 'They’re already in the team.',
    'too_many_invites' => 'Twenty people are invited and waiting. Cancel one first.',
    'code_wrong' => 'That code isn’t right. Check it with the owner.',
    'code_used' => 'That code was used already. Ask the owner for a new one.',
    'code_expired' => 'That code ran out. Ask the owner to invite you again.',
    'code_other_phone' => 'That code was sent to another number. Sign in with the number the owner invited.',
    'account_not_active' => 'This account can’t join a team right now.',
    'not_your_part' => notYourPart,
    'licence_unknown' => 'That licence isn’t one this business keeps.',
    'number_invalid' => 'Use letters, numbers and / . - only, 3 to 40 of them.',
    'date_invalid' => 'That date is too far off. Check the year.',
    'not_found' => 'That was changed on another phone. Read it again.',
    'off' => 'This switches on soon.',
    _ => 'That wasn’t saved. Check your connection and try again.',
  };
}

/// "31 03 2027", "31/03/2027", "31-3-2027" → that day; null when it isn't a real date.
DateTime? typedDate(String typed) {
  final parts = typed.trim().split(RegExp(r'[\s/.\-]+'));
  if (parts.length != 3) return null;
  final d = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final y = int.tryParse(parts[2]);
  if (d == null || m == null || y == null || y < 1900 || y > 2200 || m < 1 || m > 12 || d < 1) return null;
  final t = DateTime(y, m, d);
  return t.month == m && t.day == d ? t : null;
}

/// Today's date as India sees it, for greetings.
DateTime partnerNow() => indiaTime(clock.now());
