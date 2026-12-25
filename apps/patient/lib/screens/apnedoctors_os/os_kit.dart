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
};

/// An icon circle in the hospital's own fill.
class OsCircle extends StatelessWidget {
  const OsCircle(this.glyph, {super.key});
  final RisoGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final pal = Porcelain.of(context).palette;
    const size = PorcelainSize.iconCircle;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: RisoIcon(glyph, size: size * .55, color: pal.deep, print: pal.print, alive: true),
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
mixin OsRead<T extends StatefulWidget> on State<T> {
  late ApneDoctorsOsService svc;
  OsHospital? h;
  bool ready = false;
  String? word;
  bool busy = false;
  Timer? _tick;

  void startOs(OsRole role, {Duration every = const Duration(seconds: 30)}) {
    // the real app: the hospital open on the live server, as this person's own role; the atlas: the sample hospital
    svc = LiveWorld.read(context)?.pro?.partners.os ?? MemoryApneDoctorsOsService(role: role);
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
