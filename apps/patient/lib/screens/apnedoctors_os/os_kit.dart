// ApneDoctors OS on the phone: the pieces every hospital screen shares (founder, 2026-12-25: "its there in the phone
// itself make it handy for all the people … no need of laptop or pc"). The hospital's pair (Porcelain's hospital blue)
// in small places only; one bar: Today, Beds, the orb (ask about the hospital), Desk, Everything.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/apnedoctors_os/apnedoctors_os.dart';
import '../../features/apnedoctors_os/apnedoctors_os_memory.dart';
import '../atlas.dart';
import '../kit.dart';

const osApp = 'ApneDoctors OS';

/// An ApneDoctors OS screen in the atlas, in the hospital's pair.
ScreenEntry osEntry(String part, String id, String name, WidgetBuilder b) => ScreenEntry(
  id,
  name,
  (c) => Porcelain(data: Porcelain.of(c).withRole(PorcelainRole.hospital), child: b(c)),
  part: part,
  app: osApp,
);

/// The bar: Today (OS1), Beds (OS7), the orb (OS-ask), Desk (your role's work), Everything (OS-all).
Widget osBar(BuildContext context, int current, OsRole role) => PorcelainBar(
  tabs: const [
    BarTab(RisoGlyph.today, 'Today'),
    BarTab(RisoGlyph.patients, 'Beds'),
    BarTab(RisoGlyph.ticket, 'Desk'),
    BarTab(RisoGlyph.records, 'Everything'),
  ],
  current: current,
  orbLabel: 'Ask about your hospital',
  onTab: (i) => to(context, ['OS1', 'OS7', osDesk(role), 'OS-all'][i]),
  onAsk: () => to(context, 'OS-ask'),
);

/// Each role's own desk: where its work is.
String osDesk(OsRole r) => switch (r) {
  OsRole.doctor => 'OS5',
  OsRole.nurse => 'OS6',
  OsRole.lab => 'OS9',
  OsRole.radiology => 'OS10',
  OsRole.pharmacy => 'OS11',
  OsRole.billing => 'OS13',
  OsRole.insurance => 'OS14',
  OsRole.ot => 'OS8',
  OsRole.er => 'OS15',
  OsRole.admin || OsRole.reception => 'OS3',
};

/// A module's riso mark.
RisoGlyph osGlyph(OsModule m) => switch (m) {
  OsModule.command => RisoGlyph.today,
  OsModule.forecast || OsModule.discharge => RisoGlyph.calendar,
  OsModule.reception || OsModule.balancer => RisoGlyph.ticket,
  OsModule.console => RisoGlyph.care,
  OsModule.nursing => RisoGlyph.heart,
  OsModule.beds || OsModule.staff => RisoGlyph.patients,
  OsModule.ot => RisoGlyph.clock,
  OsModule.lab => RisoGlyph.tube,
  OsModule.radiology => RisoGlyph.camera,
  OsModule.pharmacy || OsModule.inventory => RisoGlyph.capsule,
  OsModule.billing || OsModule.claims || OsModule.estimate => RisoGlyph.rupee,
  OsModule.er => RisoGlyph.pressure,
  OsModule.referrals => RisoGlyph.forward,
  OsModule.management => RisoGlyph.steps,
  OsModule.settings => RisoGlyph.lock,
  OsModule.enquiries || OsModule.helpdesk => RisoGlyph.chat,
  OsModule.consent => RisoGlyph.check,
  OsModule.attendance => RisoGlyph.idcard,
  OsModule.audit => RisoGlyph.search,
  OsModule.international => RisoGlyph.records,
};

/// An icon circle in the hospital's own fill.
class OsCircle extends StatelessWidget {
  const OsCircle(this.glyph, {super.key, this.alive = true});
  final RisoGlyph glyph;

  /// Still in a long list (every open token), so a still page redraws nothing.
  final bool alive;

  @override
  Widget build(BuildContext context) {
    final pal = Porcelain.of(context).palette;
    const size = PorcelainSize.iconCircle;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: RisoIcon(glyph, size: size * .55, color: pal.deep, print: pal.print, alive: alive),
    );
  }
}

/// Every word that more than one screen says.
abstract final class OsWords {
  static const app = osApp;
  static const offline = 'Can’t reach ApneDoctors right now. Showing what was read last.';
  static const notRead = 'Can’t reach ApneDoctors yet. Try again in a moment.';
  static const tryAgain = 'Try again';
  static const signedInAs = 'Signed in as';

  static String refusal(String? w) => switch (w) {
    null => '',
    'offline' => 'Can’t reach ApneDoctors. Check the connection and try again.',
    'soon' => 'This part of ApneDoctors OS switches on soon.',
    'still_held' => 'Something still holds them going home.',
    'already_cleared' => 'That’s already done.',
    'bed_not_ready' => 'That bed isn’t ready for that.',
    'not_your_part' => 'That’s another role’s part. Ask them, or your hospital admin.',
    'bill_not_final' => 'Finalise the bill first.',
    'not_insured' => 'They’re paying themselves; there’s no insurer to ask.',
    'patient_not_yet' => 'The patient hasn’t said yes yet.',
    'already_asked' => 'They’ve been asked already.',
    'already_given' => 'That dose is already ticked.',
    'already_sent' => 'Already sent.',
    'bed_taken' => 'That bed isn’t free any more. Pick another.',
    'not_cleaning' => 'That bed isn’t being cleaned.',
    'code_wrong' => 'That’s not this hospital’s desk code.',
    'already_in' => 'You’ve already started your shift today.',
    'field_invalid:recommendation' => 'Write your recommendation first.',
    'field_invalid:answer' => 'Write the answer first.',
    'field_invalid' => 'Something there isn’t filled in right. Check each line and try again.',
    'not_found' => 'That’s gone or moved. Pull to read again.',
    'not_in_org' => 'You’re not in this hospital’s team.',
    'ward_exists' => 'There’s already a ward with that name.',
    'bed_exists' => 'That ward already has a bed with that label.',
    'dept_exists' => 'That department is already there.',
    'not_admitted' => 'They’re not in a bed any more.',
    'too_early' => 'That dose isn’t due for more than an hour. Tick it once you give it.',
    'nothing_planned' => 'Add a case to that day first.',
    'case_state' => 'That case has already moved on.',
    'sample_state' => 'That sample isn’t at that step yet.',
    'already_seen' => 'A doctor has already seen it.',
    'already_reported' => 'That study is already reported.',
    'already_issued' => 'That indent is already issued.',
    'already_opened' => 'That medicine already has its opening balance.',
    'ndps_short' => 'The register doesn’t hold that many. Check the count.',
    'bill_final' => 'The bill is final; it can’t change now.',
    'bill_empty' => 'Add the bill’s lines first.',
    'paper_unknown' => 'That isn’t one of the papers the insurer asks for.',
    'not_enough' => 'The shelf doesn’t hold that many. Count it first.',
    'item_exists' => 'That item is already in your stores.',
    'already_moved' => 'They’ve already moved on from the ER.',
    'not_member' => 'They’re not in your hospital’s team.',
    'already_acknowledged' => 'It’s already acknowledged.',
    'already_answered' => 'It’s already answered.',
    'already_linked' => 'Their stay is already linked to their app.',
    'already_signed' => 'The summary is already signed. It can’t change now.',
    'not_linked' => 'Link their stay to their app first: give them a code at the desk.',
    'hospital_unavailable' => 'That hospital can’t take referrals right now. Pick another.',
    'referral_state' => 'That referral has already moved on.',
    'too_many' => 'There are too many waiting. Finish those first.',
    'not_given' => 'Give them the estimate first.',
    'already_yes' => 'They already said yes to it.',
    'still_held_discharge' => 'Something still holds them going home.',
    'not_a_doctor' => 'Only someone in your team with the doctor role sits in OPD.',
    'opd_paused' => 'That doctor isn’t taking new tokens right now.',
    'tokens_waiting' => 'Someone still waits for them today. Finish or move those first.',
    'day_full' => 'That doctor’s day is full.',
    'step_invalid' => 'That token isn’t at that step.',
    'not_your_queue' => 'That’s another doctor’s queue.',
    'token_closed' => 'That token was for another day.',
    'token_not_waiting' => 'They’re not waiting any more.',
    'same_doctor' => 'They’re already with that doctor.',
    'not_same_department' => 'Only to a doctor of the same department.',
    'said_no' => 'They said no to moving. They keep their place and aren’t asked again.',
    'not_sooner' => 'That wouldn’t be sooner for them.',
    'ask_on_phone' => 'They follow their token on their phone, so they answer there.',
    'already_received' => 'They’re already on your board.',
    'not_coming' => 'That ambulance isn’t coming here any more.',
    _ => 'That didn’t go through. Try again.',
  };

  static String time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'am' : 'pm'}';
  }

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String day(DateTime d) => '${d.day} ${_months[d.month - 1]}';
  static String dayTime(DateTime d, DateTime now) =>
      d.year == now.year && d.month == now.month && d.day == now.day ? time(d) : '${day(d)}, ${time(d)}';

  static String ago(DateTime d, DateTime now) {
    final m = now.difference(d).inMinutes;
    if (m < 1) return 'just now';
    if (m < 60) return '$m min ago';
    final h = m ~/ 60;
    if (h < 24) return h == 1 ? '1 hour ago' : '$h hours ago';
    return day(d);
  }

  static String minutes(int m) => m < 60 ? '$m min' : '${m ~/ 60} h ${m % 60} min';
}

/// Reads the hospital once a screen opens and every [every]; keeps the last good read (cache-first).
/// Hands OS pages one hospital service directly (a hospital's own tablet view, a screen test); without it they read the
/// live hospital open in the real app, or the sample hospital.
class OsServiceScope extends InheritedWidget {
  const OsServiceScope({super.key, required this.service, required super.child});
  final ApneDoctorsOsService service;

  static ApneDoctorsOsService? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<OsServiceScope>()?.service;

  @override
  bool updateShouldNotify(OsServiceScope oldWidget) => service != oldWidget.service;
}

mixin OsRead<T extends StatefulWidget> on State<T> {
  late ApneDoctorsOsService svc;
  OsHospital? h;
  bool ready = false;
  String? word;
  bool busy = false;
  Timer? _tick;

  void startOs(OsRole role, {Duration every = const Duration(seconds: 30)}) {
    // the real app: the hospital open on the live server, as this person's own role; the atlas: the sample hospital
    svc =
        OsServiceScope.maybeOf(context) ??
        LiveWorld.read(context)?.pro?.partners.os ??
        MemoryApneDoctorsOsService(role: role);
    unawaited(read());
    _tick = Timer.periodic(every, (_) => unawaited(read()));
  }

  Future<void> read() async {
    final r = await svc.hospital();
    if (!mounted) return;
    setState(() {
      ready = true;
      if (r.value case final got?) h = got;
      word = r.ok ? null : r.word;
    });
  }

  /// Runs one change, then reads again; a refusal is said in words where it was asked.
  Future<bool> act(Future<OsAnswer<bool>> Function() f) async {
    if (busy) return false;
    setState(() => busy = true);
    final r = await f();
    if (!mounted) return false;
    setState(() {
      busy = false;
      word = r.ok ? null : r.word;
    });
    if (r.ok) await read();
    return r.ok;
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// While the first read hasn't landed: the screen's own skeleton; when it can't land: say so, with Try again.
  Widget? waiting() {
    if (h != null) return null;
    if (!ready) return const Skeleton(child: SkeletonBlock(height: 170));
    return Stacked([
      const Txt.sub(OsWords.notRead, muted: true),
      CapsuleButton(label: OsWords.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(read())),
    ]);
  }

  /// A refusal's words, shown just above the button that was tapped.
  Widget refusalLine() => word == null
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.only(bottom: 10), child: Txt.sub(OsWords.refusal(word)));
}

/// A pastel count tile: what it is and the number.
class OsCount extends StatelessWidget {
  const OsCount(this.label, this.value, {super.key, this.kind = PorcelainKind.visit, this.onTap});
  final String label;
  final String value;
  final PorcelainKind kind;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      PastelTile(label: label, body: value, palette: kind.palette(Porcelain.of(context).colors), onTap: onTap);
}

/// Two tiles side by side, stacked at large text so nothing squeezes.
class OsPair extends StatelessWidget {
  const OsPair(this.a, this.b, {super.key});
  final Widget a;
  final Widget b;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(16) > 24) return Stacked([a, b]);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
  }
}

/// A sheet that asks for words, returns them.
Future<String?> osWords(BuildContext context, String title, String line, String hint, String yes, {String? initial}) =>
    showPorcelainSheet<String>(
      context,
      title: title,
      builder: (c) => _WordsSheet(line: line, hint: hint, yes: yes, initial: initial),
    );

class _WordsSheet extends StatefulWidget {
  const _WordsSheet({required this.line, required this.hint, required this.yes, this.initial});
  final String line;
  final String hint;
  final String yes;
  final String? initial;

  @override
  State<_WordsSheet> createState() => _WordsSheetState();
}

class _WordsSheetState extends State<_WordsSheet> {
  late final _f = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    Txt.sub(widget.line, muted: true),
    PzInput(controller: _f, hint: widget.hint, lines: 3),
    CapsuleButton(label: widget.yes, expand: true, onPressed: () => Navigator.of(context).pop(_f.text)),
  ]);
}

/// A yes-or-not-now sheet; true on yes.
Future<bool> osAsk(BuildContext context, String title, String line, String yes) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (c) => Stacked([
        Txt.sub(line, muted: true),
        CapsuleButton(label: yes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: 'Not now',
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    ) ??
    false;

/// A label and its value on one line that wraps instead of overflowing (large text, long words).
class OsLine extends StatelessWidget {
  const OsLine(this.left, this.right, {super.key, this.bold = false});
  final String left;
  final String right;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 3, child: bold ? Txt.row(left) : Txt.sub(left, muted: true)),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: Align(
            alignment: Alignment.topRight,
            child: bold ? Txt.row(right, tabular: true) : Txt.sub(right, tabular: true),
          ),
        ),
      ],
    ),
  );
}

/// One line of a form sheet.
class OsField {
  const OsField(this.label, {this.hint, this.initial, this.number = false, this.long = false});
  final String label;
  final String? hint;
  final String? initial;
  final bool number;
  final bool long;
}

/// A sheet with several fields; what was typed, line by line, or null if closed.
Future<List<String>?> osForm(BuildContext context, String title, String line, List<OsField> fields, String yes) =>
    showPorcelainSheet<List<String>>(
      context,
      title: title,
      builder: (c) => _FormSheet(line: line, fields: fields, yes: yes),
    );

class _FormSheet extends StatefulWidget {
  const _FormSheet({required this.line, required this.fields, required this.yes});
  final String line;
  final List<OsField> fields;
  final String yes;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  late final _c = [for (final f in widget.fields) TextEditingController(text: f.initial)];

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    Txt.sub(widget.line, muted: true),
    for (var i = 0; i < widget.fields.length; i++) ...[
      Txt.row(widget.fields[i].label),
      PzInput(
        controller: _c[i],
        hint: widget.fields[i].hint,
        lines: widget.fields[i].long ? 3 : 1,
        keyboardType: widget.fields[i].number ? const TextInputType.numberWithOptions(decimal: true) : null,
      ),
    ],
    CapsuleButton(
      label: widget.yes,
      expand: true,
      onPressed: () => Navigator.of(context).pop([for (final c in _c) c.text.trim()]),
    ),
  ], gap: 8);
}

/// A sheet of choices; the one tapped, or null.
Future<T?> osPick<T>(BuildContext context, String title, List<(String, T)> options, {String? line}) =>
    showPorcelainSheet<T>(
      context,
      title: title,
      builder: (c) => Stacked([
        if (line != null) Txt.sub(line, muted: true),
        for (final o in options)
          CapsuleButton(label: o.$1, tone: CapsuleTone.white, expand: true, onPressed: () => Navigator.of(c).pop(o.$2)),
      ], gap: 8),
    );

/// Rupees as typed ("2,500", "₹ 2500.50") to paise; null when it isn't a sum.
int? osPaise(String s) {
  final t = s.replaceAll(RegExp(r'[₹,\s]'), '');
  final v = double.tryParse(t);
  if (v == null || v < 0 || v > 1e9) return null;
  return (v * 100).round();
}

/// A whole number as typed, or null.
int? osInt(String s) => int.tryParse(s.replaceAll(RegExp(r'[,\s]'), ''));

/// A day typed as 25/12/2026 (or 25-12-2026), or null.
DateTime? osDate(String s) {
  final m = RegExp(r'^(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})$').firstMatch(s.trim());
  if (m == null) return null;
  final d = DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
  return d.day == int.parse(m[1]!) && d.month == int.parse(m[2]!) ? d : null;
}

/// Says that a part of the live hospital switches on soon (OPD queues, the patient's phone, referrals).
Widget osSoon(String title, String line) => SoonCard(title: title, line: line);
