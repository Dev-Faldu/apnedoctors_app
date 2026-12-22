// G16, notifications. "Here's tomorrow on your lock screen." A dark lock screen plays your next day once: the clock
// runs from when you wake to when you sleep (your day, MD17), and each nudge drops in at its time, newest on top, the
// older ones folding into "3 earlier": your 8:00 one, Token 4 and when to leave, Ba tapped I'm okay, what was handled
// for you, a private note, your 8:30 one with Taken. At sleep the moon comes up: "Quiet till 7:00 am". Below, the four
// kinds are switches, and turning one off folds its cards away on the lock screen as you watch; "Say less on the lock
// screen" turns every one into "A note for you." A bead line under the clock can be dragged to see any time of day.
//
// The rules: nothing on the lock screen names a medicine, a doctor or a place (a dose is "Your 8:30 one."); a private
// note from your space always reads "A note for you."; quiet hours are your night, from your day, never a fixed 10 to 7.
// In them a medicine time still comes, silently, and everything else waits till you wake (G16-03). The phone is asked
// only after the preview, and only once: a no stays a no, the nudges wait in Today with a way to settings, never a
// loop (G16-01). A night shift's quiet hours fall in the day (G16-02). An older Android has nothing to ask: on already
// (G16-04). Every kind off: continue without them, and the phone is never asked (G16-05).
//
// 2026: GSMA's Mobile Gender Gap Report 2026 (June 2026) names India among the countries where women get online on
// someone else's phone noticeably more often than men, so a lock screen is often seen by others. That is why every
// line is private by default and "Say less" sits right here, for everyone; the screen is the same for women and men.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../kit.dart';
import 'p1_your_day.dart' show DaySky, dayClock;

// ------------------------------------------------------------------------------------------------------------ the rules

/// The kinds a person switches. A private note from your space isn't one: it's set in the space itself.
enum NfKind { visits, medicines, fam, handled }

extension NfKindLook on NfKind {
  String get label => switch (this) {
    NfKind.visits => 'Visits and tokens',
    NfKind.medicines => 'Medicine times',
    NfKind.fam => 'Fam',
    NfKind.handled => 'Handled for you',
  };

  String get line => switch (this) {
    NfKind.visits => 'Your token, and when to leave',
    NfKind.medicines => 'At your meals, from your day',
    NfKind.fam => 'When your people need you',
    NfKind.handled => 'Once a day, what we did',
  };

  RisoGlyph get glyph => switch (this) {
    NfKind.visits => RisoGlyph.ticket,
    NfKind.medicines => RisoGlyph.capsule,
    NfKind.fam => RisoGlyph.fam,
    NfKind.handled => RisoGlyph.check,
  };

  PorcelainKind get kind => switch (this) {
    NfKind.visits => PorcelainKind.visit,
    NfKind.medicines => PorcelainKind.now,
    NfKind.fam => PorcelainKind.fam,
    NfKind.handled => PorcelainKind.later,
  };
}

/// One nudge on tomorrow's lock screen.
@immutable
class NfNote {
  const NfNote({required this.at, required this.kind, required this.line});

  /// Minutes after midnight.
  final int at;

  /// Null: a private note from your space.
  final NfKind? kind;

  /// What it says, already private: never a medicine, a doctor or a place.
  final String line;

  bool get canTake => kind == NfKind.medicines;
}

/// "8:30", for "Your 8:30 one."
String nfShort(int minute) => dayClock(minute % 1440).split(' ').first;

/// Tomorrow's nudges, placed on your day: medicines at breakfast and dinner as your day has them, the rest at their
/// usual distance from waking or sleep, so a night shift's day carries them along (G16-02).
List<NfNote> nfTomorrow(DaySky day) {
  int fromWake(int m) => (day.wake + m) % 1440;
  int beforeSleep(int m) => (day.sleep - m) % 1440;
  final token = fromWake(150);
  final notes = [
    NfNote(at: day.breakfastAt % 1440, kind: NfKind.medicines, line: NfWords.dose(day.breakfastAt)),
    NfNote(at: token, kind: NfKind.visits, line: NfWords.token(token)),
    NfNote(at: fromWake(240), kind: NfKind.fam, line: NfWords.fam),
    NfNote(at: beforeSleep(330), kind: NfKind.handled, line: NfWords.handled),
    NfNote(at: beforeSleep(240), kind: null, line: NfWords.privateNote),
    NfNote(at: day.dinnerAt % 1440, kind: NfKind.medicines, line: NfWords.dose(day.dinnerAt)),
  ]..sort((a, b) => day.after(a.at).compareTo(day.after(b.at)));
  return notes;
}

/// Quiet hours are your night, from your day (MD17): from sleep until you wake. Never a fixed 10 to 7.
bool nfQuiet(DaySky day, int minute) => day.after(minute % 1440) >= day.span;

/// How a nudge arrives.
enum NfArrive { sound, silent, held }

/// G16-03: in quiet hours a medicine time still comes, without a sound; everything else waits till you wake.
NfArrive nfArrive(DaySky day, NfNote n) => !nfQuiet(day, n.at)
    ? NfArrive.sound
    : n.kind == NfKind.medicines
    ? NfArrive.silent
    : NfArrive.held;

/// What the lock screen shows. "Say less" turns every one into the private line; a private note always is.
String nfLine(NfNote n, {required bool sayLess}) => sayLess || n.kind == null ? NfWords.privateNote : n.line;

/// What the phone said when asked.
enum NfPhone {
  /// Not asked yet: asked only after the preview.
  notAsked,
  yes,

  /// G16-01: a no stays a no. Never asked again from here.
  no,

  /// G16-04: an older Android has nothing to ask; notifications are on already.
  noAsk,
}

/// What the dock does.
enum NfDock { ask, cont, without }

/// G16-05: every kind off means there's nothing to ask for. Otherwise the phone is asked once.
NfDock nfDock(NfPhone phone, {required bool anyOn}) {
  if (!anyOn && phone == NfPhone.notAsked) return NfDock.without;
  return phone == NfPhone.notAsked ? NfDock.ask : NfDock.cont;
}

abstract final class NfWords {
  static const title = 'A nudge, never a nag';
  static const line = 'Here’s tomorrow on your lock screen. None of it names a medicine, a doctor or a place.';
  static const tomorrow = 'Tomorrow';
  static const app = 'ApneDoctors';
  static const privateNote = 'A note for you.';
  static const taken = 'Taken';
  static const takenLine = 'Taken.';
  static const undo = 'Undo';
  static const nothing = 'Nothing from us tomorrow.';
  static const replay = 'Play tomorrow again';
  static const sayLess = 'Say less on the lock screen';
  static const sayLessLine = 'Every one reads “A note for you.”';
  static const quietLine = 'From your day. Medicine times still come, silently.';
  static const change = 'Change';
  static const turnOn = 'Turn on notifications';
  static const notNow = 'Not now';
  static const cont = 'Continue';
  static const without = 'Continue without them';
  static const withoutLine = 'Nothing will ring, and we won’t ask your phone.';
  static const onAlready = 'On already. This phone doesn’t ask.';
  static const no = 'Your phone said no. They’ll wait in Today.';
  static const settings = 'Open settings';
  static const fam = 'Ba tapped I’m okay.';
  static const handled = 'Handled for you today: 3 things.';

  static String dose(int at) => 'Your ${nfShort(at)} one.';
  static String token(int at) => 'Token 4 at ${dayClock((at + 60) % 1440)}. Leave by ${dayClock((at + 35) % 1440)}.';
  static String quietTill(DaySky d) => 'Quiet till ${dayClock(d.wake)}';
  static String quiet(DaySky d) => 'Quiet ${dayClock(d.sleep)} to ${dayClock(d.wake)}';
  static String earlier(int n) => '$n earlier';
  static String on(int first) => 'On. The first comes at ${dayClock(first % 1440)}.';
}

// ------------------------------------------------------------------------------------------------------------ the flow

/// Where the drawn flow starts (atlas states).
enum NfAt { start, on, no, old, night, off }

class NotificationsFlow extends StatefulWidget {
  const NotificationsFlow({super.key, this.at = NfAt.start, this.day = const DaySky(), this.phoneSays = NfPhone.yes});

  final NfAt at;
  final DaySky day;

  /// What the phone answers when asked (the drawn flow has no phone; the real one asks it).
  final NfPhone phoneSays;

  @override
  State<NotificationsFlow> createState() => NotificationsState();
}

class NotificationsState extends State<NotificationsFlow> with TickerProviderStateMixin {
  late final DaySky _day = widget.at == NfAt.night
      ? const DaySky(wake: 960, lunch: 30, sleep: 480)
      : _liveDay ?? widget.day;

  /// In the real app, the day set at MD17.
  DaySky? get _liveDay {
    final d = context.getInheritedWidgetOfExactType<LiveWorld>()?.setup.day;
    if (d == null) return null;
    int? at(String k) => d[k] is int ? d[k] as int : null;
    return DaySky(
      wake: at('wake') ?? 420,
      lunch: at('lunch') ?? 810,
      sleep: at('sleep') ?? 1410,
      breakfast: at('breakfast'),
      dinner: at('dinner'),
      skipsBreakfast: d['skips'] == true,
    );
  }

  var _saving = false;
  String? _note;
  late final List<NfNote> _notes = nfTomorrow(_day);

  late NfPhone _phone = switch (widget.at) {
    NfAt.on => NfPhone.yes,
    NfAt.no => NfPhone.no,
    NfAt.old => NfPhone.noAsk,
    _ => NfPhone.notAsked,
  };
  late final Map<NfKind, bool> _on = {for (final k in NfKind.values) k: widget.at != NfAt.off};
  bool _sayLess = false;
  final Set<int> _taken = {};
  int _asks = 0;

  /// The day plays once: a beat, the day from waking to sleep, then the moon.
  late final AnimationController _play = AnimationController(vsync: this, duration: const Duration(milliseconds: 7600));
  late final Map<NfKind, AnimationController> _kinds = {
    for (final k in NfKind.values)
      k: AnimationController(vsync: this, duration: PorcelainTimes.quick, value: _on[k]! ? 1 : 0),
  };
  bool _started = false;

  /// For tests.
  NfPhone get phone => _phone;
  int get asks => _asks;
  Map<NfKind, bool> get kinds => Map.unmodifiable(_on);
  bool get sayLess => _sayLess;
  List<NfNote> get notes => _notes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (porcelainMotion(context)) {
      _play.forward(from: 0);
    } else {
      _play.value = 1;
    }
  }

  @override
  void dispose() {
    _play.dispose();
    for (final k in _kinds.values) {
      k.dispose();
    }
    super.dispose();
  }

  bool get _anyOn => _on.values.any((v) => v);

  void _toggle(NfKind k, bool on) {
    HapticFeedback.selectionClick();
    setState(() => _on[k] = on);
    final a = _kinds[k]!;
    if (porcelainMotion(context)) {
      on ? a.forward() : a.reverse();
    } else {
      a.value = on ? 1 : 0;
    }
  }

  void _replay() {
    if (!porcelainMotion(context)) return;
    HapticFeedback.selectionClick();
    _play.forward(from: 0);
  }

  void _scrub(double t) {
    _play.stop();
    _play.value = (t * _dayEnd + _lead).clamp(0.0, 1.0);
  }

  void _take(NfNote n) {
    HapticFeedback.mediumImpact();
    setState(() => _taken.contains(n.at) ? _taken.remove(n.at) : _taken.add(n.at));
  }

  Future<void> _ask() async {
    // Asked once, only after the preview. In the real app the phone itself is asked (POST_NOTIFICATIONS, or iOS's
    // alert); the drawn flow takes [NotificationsFlow.phoneSays].
    final live = LiveWorld.read(context);
    var says = widget.phoneSays;
    if (live != null) {
      if (_saving) return;
      setState(() => _saving = true);
      says = await live.save(const AskPhone()) == null ? NfPhone.yes : NfPhone.no;
      if (!mounted) return;
      _saving = false;
    }
    setState(() {
      _asks++;
      _phone = says;
    });
    HapticFeedback.mediumImpact();
    if (_phone == NfPhone.yes) _replay();
  }

  /// On to entering the app; in the real app the choices are kept first (this finishes setup on the server).
  Future<void> _go() async {
    final live = LiveWorld.read(context);
    if (live == null) return to(context, 'EN');
    if (_saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final wrong = await live.save(
      SaveNotify(
        kinds: {for (final e in _on.entries) e.key.name: e.value},
        quietFrom: _day.sleep,
        quietTo: _day.wake,
        lessOnLock: _sayLess,
      ),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = wrong;
    });
    if (wrong == null) to(context, 'EN');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final dockKind = nfDock(_phone, anyOn: _anyOn);
    final first = _notes.where((n) => n.kind != null && _on[n.kind]!).firstOrNull;
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 28),
              children: [
                Entrance(
                  index: 0,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BackCircle(onPressed: () => back(context)),
                  ),
                ),
                const SizedBox(height: 14),
                Entrance(
                  index: 1,
                  child: Semantics(
                    header: true,
                    child: Text(NfWords.title, style: PorcelainText.greeting.copyWith(color: c.ink)),
                  ),
                ),
                const SizedBox(height: 8),
                Entrance(
                  index: 2,
                  child: Text(NfWords.line, style: PorcelainText.body.copyWith(color: c.muted)),
                ),
                const SizedBox(height: 18),
                Entrance(
                  index: 3,
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_play, ..._kinds.values]),
                      builder: (context, _) => _LockScreen(
                        day: _day,
                        notes: _notes,
                        t: _play.value,
                        on: {for (final e in _kinds.entries) e.key: e.value.value},
                        sayLess: _sayLess,
                        taken: _taken,
                        onTake: _take,
                        onReplay: _replay,
                        onScrub: _scrub,
                      ),
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
                  alignment: Alignment.topCenter,
                  child: switch (_phone) {
                    NfPhone.notAsked => const SizedBox(width: double.infinity),
                    NfPhone.yes => _Status(on: true, text: NfWords.on(first?.at ?? _day.wake)),
                    NfPhone.noAsk => const _Status(on: true, text: NfWords.onAlready),
                    NfPhone.no => _Status(on: false, text: NfWords.no, link: NfWords.settings, onLink: () {}),
                  },
                ),
                const SizedBox(height: 18),
                Entrance(
                  index: 4,
                  child: PorcelainCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final k in NfKind.values) ...[
                          if (k.index > 0)
                            Container(height: 1, margin: const EdgeInsets.only(left: 16), color: c.hairline),
                          ListRow(
                            title: k.label,
                            subtitle: k.line,
                            leading: IconCircle(glyph: k.glyph, kind: k.kind),
                            trailing: PzToggle(on: _on[k]!, label: k.label, onChanged: (v) => _toggle(k, v)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Entrance(
                  index: 5,
                  child: PorcelainCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListRow(
                          title: NfWords.sayLess,
                          subtitle: NfWords.sayLessLine,
                          leading: const IconCircle(glyph: RisoGlyph.lock),
                          trailing: PzToggle(
                            on: _sayLess,
                            label: NfWords.sayLess,
                            onChanged: (v) {
                              HapticFeedback.selectionClick();
                              setState(() => _sayLess = v);
                            },
                          ),
                        ),
                        Container(height: 1, margin: const EdgeInsets.only(left: 16), color: c.hairline),
                        ListRow(
                          title: NfWords.quiet(_day),
                          subtitle: NfWords.quietLine,
                          leading: const IconCircle(glyph: RisoGlyph.moon, kind: PorcelainKind.later),
                          trailing: Transform.translate(
                            offset: const Offset(8, 0),
                            child: TextLink(label: NfWords.change, onPressed: () => to(context, 'MD17')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 6, PorcelainSpace.s5, mq.padding.bottom + 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_note != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _note!,
                      style: PorcelainText.sub.copyWith(color: c.ink),
                      textAlign: TextAlign.center,
                    ),
                  ),
                switch (dockKind) {
                  NfDock.ask => dock(NfWords.turnOn, _saving ? null : _ask, busy: _saving),
                  NfDock.cont => dock(NfWords.cont, _saving ? null : _go, busy: _saving),
                  NfDock.without => dock(NfWords.without, _saving ? null : _go, busy: _saving),
                },
                SizedBox(
                  height: 48,
                  child: Center(
                    child: switch (dockKind) {
                      NfDock.ask => TextLink(label: NfWords.notNow, onPressed: _saving ? null : _go),
                      NfDock.without => Text(
                        NfWords.withoutLine,
                        textAlign: TextAlign.center,
                        style: PorcelainText.label.copyWith(color: c.muted),
                      ),
                      NfDock.cont => const SizedBox.shrink(),
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------- the pieces

/// Holds the cards' place on the lock screen (tests look past it).
@visibleForTesting
const nfSizer = ValueKey('nf-sizer');

/// The lock screen is dark by day and by night, so its words are always the day's white.
final _light = PorcelainColors.day.inkOn;

/// The fraction of the play before the day starts, and where the day ends (then the moon comes up).
const _lead = .06;
const _dayEnd = .82;

/// Tomorrow's lock screen at one moment of the play.
class _LockScreen extends StatelessWidget {
  const _LockScreen({
    required this.day,
    required this.notes,
    required this.t,
    required this.on,
    required this.sayLess,
    required this.taken,
    required this.onTake,
    required this.onReplay,
    required this.onScrub,
  });

  final DaySky day;
  final List<NfNote> notes;
  final double t;
  final Map<NfKind, double> on;
  final bool sayLess;
  final Set<int> taken;
  final ValueChanged<NfNote> onTake;
  final VoidCallback onReplay;
  final ValueChanged<double> onScrub;

  /// How far through the day, 0 at waking and 1 at sleep.
  double get _dayT => ((t - _lead) / _dayEnd).clamp(0.0, 1.0);

  /// How far the moon is up.
  double get _quiet => Curves.easeOutCubic.transform(((t - _lead - _dayEnd) / (1 - _lead - _dayEnd)).clamp(0.0, 1.0));

  int get _now => (day.wake + (_dayT * day.span).round()) % 1440;

  double _onOf(NfNote n) => n.kind == null ? on.values.fold(0.0, math.max) : on[n.kind]!;

  double _arrived(NfNote n) {
    final gone = _dayT * day.span - day.after(n.at);
    return Curves.easeOutCubic.transform((gone / 45).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final big = MediaQuery.textScalerOf(context).scale(16) > 22;
    // Newest first; each card folds into "earlier" once three newer ones are showing.
    final shown = <(NfNote, double)>[];
    var depth = 0.0;
    var earlier = 0;
    var any = 0.0;
    for (final n in notes.reversed) {
      final v = _arrived(n) * _onOf(n);
      any = math.max(any, v);
      final fold = (3 - depth).clamp(0.0, 1.0);
      if (v > .001 && fold > .001) shown.add((n, v * fold));
      if (v >= .5 && fold < .5) earlier++;
      depth += v;
    }
    final now = _now;
    final quiet = _quiet;
    final soft = _light.withValues(alpha: .66);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
      decoration: BoxDecoration(
        color: c.mindNight,
        borderRadius: BorderRadius.circular(PorcelainRadius.hero),
        border: Porcelain.of(context).night ? Border.all(color: c.hairline) : null,
        boxShadow: Porcelain.of(context).shadows.floatCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: onReplay,
            semanticLabel: NfWords.replay,
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RisoIcon(RisoGlyph.lock, size: 15, color: soft, printed: false),
                    const SizedBox(width: 6),
                    Text(NfWords.tomorrow, style: PorcelainText.label.copyWith(color: soft)),
                  ],
                ),
                ExcludeSemantics(
                  child: Text(
                    dayClock(now),
                    style: PorcelainText.display.copyWith(
                      color: _light,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          // the moon's place is kept, so nothing moves when it comes up
          Center(
            child: Opacity(
              opacity: quiet,
              child: Transform.translate(
                offset: Offset(0, 10 * (1 - quiet)),
                child: ExcludeSemantics(
                  excluding: quiet < .5,
                  child: _QuietPill(text: NfWords.quietTill(day)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // the cards' place is kept at its tallest (three cards and "earlier"), so nothing below moves
          Stack(
            children: [
              ExcludeSemantics(
                key: nfSizer,
                child: Visibility.maintain(
                  visible: false,
                  child: Column(
                    children: [
                      // the tallest real mix: the token's two lines, and two with Taken
                      _Card(
                        note: NfNote(at: day.dinnerAt, kind: NfKind.visits, line: NfWords.token(day.dinnerAt)),
                        line: NfWords.token(day.dinnerAt),
                        big: big,
                      ),
                      for (var i = 0; i < 2; i++) ...[
                        const SizedBox(height: 8),
                        _Card(
                          note: NfNote(at: day.dinnerAt, kind: NfKind.medicines, line: NfWords.dose(day.dinnerAt)),
                          line: NfWords.dose(day.dinnerAt),
                          big: big,
                          action: NfWords.taken,
                        ),
                      ],
                      const SizedBox(height: 8),
                      const _Earlier(n: 3),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    maxHeight: double.infinity,
                    child: Opacity(
                      opacity: 1 - .3 * quiet,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final (n, f) in shown)
                            ClipRect(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                heightFactor: f,
                                child: Opacity(
                                  opacity: f,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: _Card(
                                      note: n,
                                      line: n.canTake && taken.contains(n.at) && !sayLess
                                          ? NfWords.takenLine
                                          : nfLine(n, sayLess: sayLess),
                                      big: big,
                                      action: n.canTake && !sayLess
                                          ? (taken.contains(n.at) ? NfWords.undo : NfWords.taken)
                                          : null,
                                      onAction: () => onTake(n),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (earlier > 0) _Earlier(n: earlier),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (any < .5 && _dayT >= 1)
                Positioned.fill(
                  child: Center(
                    child: Text(
                      NfWords.nothing,
                      textAlign: TextAlign.center,
                      style: PorcelainText.body.copyWith(color: soft),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _DayLine(
            day: day,
            notes: notes,
            dayT: _dayT,
            now: now,
            on: [for (final n in notes) _onOf(n)],
            onScrub: onScrub,
          ),
        ],
      ),
    );
  }
}

class _QuietPill extends StatelessWidget {
  const _QuietPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.lilac),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RisoIcon(RisoGlyph.moon, size: 18, color: c.lilacDeep, printed: false),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: PorcelainText.label.copyWith(color: c.lilacDeep, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// One nudge as the lock screen shows it.
class _Card extends StatelessWidget {
  const _Card({required this.note, required this.line, required this.big, this.action, this.onAction});

  final NfNote note;
  final String line;
  final bool big;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final a = action;
    final button = a == null ? null : _Act(label: a, onTap: onAction);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
      decoration: BoxDecoration(
        color: _light.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(PorcelainRadius.card - 4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: PorcelainColors.day.card, borderRadius: BorderRadius.circular(10)),
            alignment: Alignment.center,
            // the app's icon is a white porcelain tile with the a, by day and by night
            child: const Porcelain(data: PorcelainData.day, child: AMark(size: 24)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        NfWords.app,
                        style: PorcelainText.label.copyWith(color: _light, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      dayClock(note.at % 1440),
                      style: PorcelainText.caption.copyWith(color: _light.withValues(alpha: .62)),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Semantics(
                  liveRegion: true,
                  child: Text(line, style: PorcelainText.sub.copyWith(color: _light)),
                ),
                if (button != null && big) ...[const SizedBox(height: 6), button],
              ],
            ),
          ),
          if (button != null && !big) ...[const SizedBox(width: 8), button],
        ],
      ),
    );
  }
}

/// Taken (or Undo), right on the lock screen.
class _Act extends StatelessWidget {
  const _Act({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: SizedBox(
        height: 44,
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: ShapeDecoration(shape: const StadiumBorder(), color: _light),
            child: Text(
              label,
              style: PorcelainText.label.copyWith(color: c.mindNight, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

class _Earlier extends StatelessWidget {
  const _Earlier({required this.n});

  final int n;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: _light.withValues(alpha: .1)),
        child: Text(NfWords.earlier(n), style: PorcelainText.caption.copyWith(color: _light.withValues(alpha: .72))),
      ),
    );
  }
}

/// The day as a line from waking to sleep, a bead at each nudge and a dot at now. Drag it to see any time.
class _DayLine extends StatelessWidget {
  const _DayLine({
    required this.day,
    required this.notes,
    required this.dayT,
    required this.now,
    required this.on,
    required this.onScrub,
  });

  final DaySky day;
  final List<NfNote> notes;
  final double dayT;
  final int now;
  final List<double> on;
  final ValueChanged<double> onScrub;

  @override
  Widget build(BuildContext context) {
    final soft = _light.withValues(alpha: .6);
    final beads = [
      for (var i = 0; i < notes.length; i++)
        (day.t(notes[i].at), (notes[i].kind?.kind ?? PorcelainKind.later).palette(PorcelainColors.day).print, on[i]),
    ];
    final step = 60 / day.span;
    return Semantics(
      container: true,
      slider: true,
      label: NfWords.tomorrow,
      value: dayClock(now),
      increasedValue: dayClock((now + 60) % 1440),
      decreasedValue: dayClock((now - 60) % 1440),
      onIncrease: () => onScrub((dayT + step).clamp(0.0, 1.0)),
      onDecrease: () => onScrub((dayT - step).clamp(0.0, 1.0)),
      child: LayoutBuilder(
        builder: (context, box) {
          double at(Offset p) => ((p.dx - 8) / (box.maxWidth - 16)).clamp(0.0, 1.0);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => onScrub(at(d.localPosition)),
            onHorizontalDragUpdate: (d) => onScrub(at(d.localPosition)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 26,
                  child: CustomPaint(
                    painter: _DayLinePainter(
                      beads: beads,
                      t: dayT,
                      track: _light.withValues(alpha: .22),
                      done: _light.withValues(alpha: .7),
                      dot: _light,
                    ),
                  ),
                ),
                ExcludeSemantics(
                  child: Row(
                    children: [
                      Text(dayClock(day.wake), style: PorcelainText.caption.copyWith(color: soft)),
                      const Spacer(),
                      Text(dayClock(day.sleep), style: PorcelainText.caption.copyWith(color: soft)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DayLinePainter extends CustomPainter {
  _DayLinePainter({required this.beads, required this.t, required this.track, required this.done, required this.dot});

  final List<(double, Color, double)> beads;
  final double t;
  final Color track;
  final Color done;
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 8.0;
    final y = size.height / 2;
    final w = size.width - inset * 2;
    final line = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(inset, y), Offset(inset + w, y), line..color = track);
    canvas.drawLine(Offset(inset, y), Offset(inset + w * t, y), line..color = done);
    for (final (bt, colour, on) in beads) {
      if (on <= .01) continue;
      final x = inset + w * bt;
      final r = 4.5 * (.6 + .4 * on);
      canvas.drawCircle(Offset(x, y), r, Paint()..color = colour.withValues(alpha: on));
    }
    final x = inset + w * t;
    canvas.drawCircle(Offset(x, y), 9, Paint()..color = dot.withValues(alpha: .18));
    canvas.drawCircle(Offset(x, y), 5.5, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_DayLinePainter old) =>
      old.t != t || old.beads.length != beads.length || !_same(old.beads, beads) || old.dot != dot;

  static bool _same(List<(double, Color, double)> a, List<(double, Color, double)> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The phone's answer, said once under the preview.
class _Status extends StatelessWidget {
  const _Status({required this.on, required this.text, this.link, this.onLink});

  final bool on;
  final String text;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final l = link;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: BoxDecoration(
            color: on ? c.mint : c.stack1,
            borderRadius: BorderRadius.circular(PorcelainRadius.chip),
          ),
          child: Row(
            children: [
              RisoIcon(
                on ? RisoGlyph.check : RisoGlyph.bell,
                size: 20,
                color: on ? c.mintDeep : c.muted,
                printed: false,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: PorcelainText.sub.copyWith(color: on ? c.mintDeep : c.ink, fontWeight: FontWeight.w600),
                ),
              ),
              if (l != null) TextLink(label: l, onPressed: onLink),
            ],
          ),
        ),
      ),
    );
  }
}
