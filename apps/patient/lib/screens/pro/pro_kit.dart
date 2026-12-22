// What every Pro screen shares (Porcelain 6e: the same white ground and components, indigo where the patient app has
// pastels): where its desk is (the real app's, or the atlas's stand-in at a stage), the role, moving between screens,
// a line that says what didn't go through, the can't-reach card and the skeleton.
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/pro/pro_words.dart';
import '../atlas.dart' show ScreenEntry;
import '../kit.dart';
import 'pro_sample.dart';

/// The atlas's stand-in Pro holders, one per stage, kept while the atlas runs (so a flow through a stage keeps what
/// was typed); tests start them over.
final _samples = <ProStage, (LivePro, SampleProDesk)>{};

(LivePro, SampleProDesk) _sample(ProStage s) => _samples.putIfAbsent(s, () {
  final desk = SampleProDesk(s);
  return (LivePro(desk: () => desk, picker: () => const SamplePicker()), desk);
});

/// For tests: every stand-in starts over.
void resetProSamples() => _samples.clear();

/// For tests: the stand-in desk at [s].
SampleProDesk sampleProDesk(ProStage s) => _sample(s).$2;

/// The stand-in a Pro screen in the atlas reads.
class ProSampleScope extends InheritedWidget {
  const ProSampleScope({super.key, required this.pro, required super.child});
  final LivePro pro;

  static LivePro? of(BuildContext context) => context.getInheritedWidgetOfExactType<ProSampleScope>()?.pro;

  @override
  bool updateShouldNotify(ProSampleScope old) => old.pro != pro;
}

/// The Pro holder this screen reads: the real app's, or the atlas's stand-in.
LivePro proOf(BuildContext context) =>
    LiveWorld.read(context)?.pro ?? ProSampleScope.of(context) ?? _sample(ProStage.verified).$1;

/// Whether this is the atlas's stand-in (the real app has no sample desk).
bool proSampled(BuildContext context) => LiveWorld.read(context)?.pro == null;

/// One Pro screen in the atlas, at its stage, in Pro's indigo.
ScreenEntry proEntry(
  String id,
  String name,
  WidgetBuilder build, {
  required String part,
  ProStage stage = ProStage.verified,
}) => ScreenEntry(
  id,
  name,
  (context) => ProSampleScope(
    pro: LiveWorld.maybeOf(context)?.pro ?? _sample(stage).$1,
    child: Porcelain(
      data: Porcelain.of(context).withRole(PorcelainRole.pro),
      child: Builder(builder: build),
    ),
  ),
  part: part,
  app: 'Pro app',
);

/// Opens a Pro screen on top; answers what it closed with. Outside a router (a screen test) nothing opens.
Future<Object?> proOpen(BuildContext context, String id) async => GoRouter.maybeOf(context)?.push<Object?>('/s/$id');

/// Replaces everything with a Pro screen (after sending, after setting up).
void proGo(BuildContext context, String id) => GoRouter.maybeOf(context)?.go('/s/$id');

/// Closes this screen with [value] for the one below (Navigator's own pop when nothing routes it).
void proPop(BuildContext context, [Object? value]) {
  final r = GoRouter.maybeOf(context);
  if (r != null && r.canPop()) {
    r.pop(value);
  } else {
    Navigator.of(context).maybePop(value);
  }
}

/// Closes this screen, telling the one below that something changed.
void proDone(BuildContext context) {
  final r = GoRouter.maybeOf(context);
  if (r == null) {
    Navigator.of(context).maybePop(true);
  } else {
    r.canPop() ? r.pop(true) : r.go('/s/P5');
  }
}

/// Back to the patient side.
void proToPatient(BuildContext context) {
  final p = proOf(context);
  if (p.toPatient case final go?) {
    go(context);
  } else {
    proGo(context, 'TODAY');
  }
}

/// A line that says what didn't go through, where they're looking.
Widget proWrong(BuildContext context, String line) {
  final c = Porcelain.of(context).colors;
  return Semantics(liveRegion: true, child: Txt.sub(line, color: c.warningDeep));
}

/// Can't reach the desk, nothing kept: say so, and Try again.
class ProCantReach extends StatelessWidget {
  const ProCantReach({
    super.key,
    required this.onRetry,
    this.line = 'This couldn’t load. Check your connection, then try again.',
  });
  final VoidCallback onRetry;
  final String line;

  @override
  Widget build(BuildContext context) => Stacked([
    const OfflinePill(label: ProWords.cantReach),
    Txt.sub(line),
    CapsuleButton(label: ProWords.tryAgain, tone: CapsuleTone.white, onPressed: onRetry),
  ], gap: 12);
}

/// The screen's own shape in soft blocks while the first read lands.
class ProSkeleton extends StatelessWidget {
  const ProSkeleton({super.key, this.label, this.rows = 3, this.cards = 2});
  final String? label;
  final int rows;
  final int cards;

  @override
  Widget build(BuildContext context) => Stacked([
    for (var k = 0; k < cards; k++)
      PorcelainCard(
        child: Skeleton(
          label: k == 0 ? label : null,
          child: Column(children: [for (var i = 0; i < rows; i++) SkeletonRow(seed: k * 3 + i)]),
        ),
      ),
  ], gap: 12);
}

/// A small riso icon in an indigo circle (Pro's icon circle).
class ProIcon extends StatelessWidget {
  const ProIcon(this.glyph, {super.key, this.size = 44});
  final RisoGlyph glyph;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.pro, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: RisoIcon(glyph, size: size * .5, color: c.proInk, print: c.proDeep.withValues(alpha: .35)),
    );
  }
}

/// A small indigo capsule that names a kind of thing ("Follow-up", "Shared for today").
class ProPill extends StatelessWidget {
  const ProPill(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return KindPill(
      label: label,
      palette: RolePalette(fill: c.pro, deep: c.proDeep, print: c.proDeep),
    );
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "21 Dec", or "21 Dec 2025" in another year.
String proDate(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  return d.year == n.year ? '${d.day} ${_months[d.month - 1]}' : '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// "10:15 am", India's wall clock.
String proTime(DateTime t) {
  final i = indiaTime(t);
  final h = i.hour % 12 == 0 ? 12 : i.hour % 12;
  return '$h:${i.minute.toString().padLeft(2, '0')} ${i.hour < 12 ? 'am' : 'pm'}';
}

/// "today", "yesterday", "6 days ago", or a date.
String proAgo(DateTime day, DateTime today) {
  final d = today.difference(day).inDays;
  return switch (d) {
    0 => 'today',
    1 => 'yesterday',
    < 14 when d > 1 => '$d days ago',
    _ => proDate(day, now: today),
  };
}

/// Asks for a line of text in a sheet whose field owns its controller (so nothing is used after it closes); the text
/// typed, trimmed, or null when closed.
Future<String?> proAskText(
  BuildContext context, {
  required String title,
  required String hint,
  required String button,
  String? line,
  int lines = 1,
}) => showPorcelainSheet<String>(
  context,
  title: title,
  builder: (context) => _TextSheet(hint: hint, button: button, line: line, lines: lines),
);

class _TextSheet extends StatefulWidget {
  const _TextSheet({required this.hint, required this.button, this.line, this.lines = 1});
  final String hint;
  final String button;
  final String? line;
  final int lines;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    if (widget.line case final l?) Txt.sub(l),
    PzInput(hint: widget.hint, controller: _ctrl, lines: widget.lines, autofocus: true),
    CapsuleButton(label: widget.button, expand: true, onPressed: () => Navigator.of(context).pop(_ctrl.text.trim())),
  ], gap: 12);
}

/// A thin band across the very top of a detail page (under the island, notch or camera, then its words): what this
/// page is limited to, or the allergy a patient shared today.
class ProBand extends StatelessWidget {
  const ProBand(this.text, {super.key, required this.fill, required this.ink, this.glyph, this.bold = true});
  final String text;
  final Color fill;
  final Color ink;
  final RisoGlyph? glyph;
  final bool bold;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Container(
      width: double.infinity,
      color: fill,
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, MediaQuery.paddingOf(context).top + 6, PorcelainSpace.s5, 8),
      child: Row(
        children: [
          if (glyph case final g?) ...[RisoIcon(g, size: 18, color: ink, printed: false), const SizedBox(width: 8)],
          Expanded(
            child: Txt.label(text, color: ink, bold: bold),
          ),
        ],
      ),
    ),
  );
}
