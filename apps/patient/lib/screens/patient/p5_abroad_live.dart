// Care in India, from abroad, on the live server (plan deep 18; `20261227160000_abroad_care`, AB-01–AB-15). In the real
// app every screen here reads the person's own case through `LiveWorld.abroad`; in the atlas and the screen tests Maya's
// case lives in memory with sample hospitals and sample fees (never a real hospital). The rules that never bend: we never
// say what treatment anyone needs; hospitals are listed by the cities you chose, then by name, never by who pays; quotes
// come in the order they arrived; every quote carries both of our fees, the same for every hospital; the hospital's
// package and the whole trip are written apart, and change only with your yes; consent for every share; emergencies go
// local, by where you live.

import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/pdf/paper.dart';
import '../../core/pdf/share_pdf.dart' show PaperWords;
import '../../features/abroad/abroad.dart';
import '../../features/partners/bloodbank.dart' show readBagDate;
import '../../features/partners/orders.dart' show rupees;
import '../../shared/safety_screen.dart' show screenText;
import '../atlas.dart';
import '../kit.dart';
import 'p5_abroad.dart' show LocalHelp, homeFromSignals;

part 'p5_abroad_trip_live.dart';

const _part = 'Care from abroad';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// The live screens, in the atlas on Maya's case in memory at each stage.
final List<ScreenEntry> abroadLiveScreens = [
  _e(
    'AB0',
    'Where do you live?',
    (c) => LiveWhereLive(sample: LiveAbroad.sample(stage: AbStage.closed, empty: true, home: null)),
  ),
  _e('AB1', 'Care in India, from abroad', (c) => LiveAbroadHome(sample: LiveAbroad.sample())),
  _e('AB1-none', 'From abroad, no case yet', (c) {
    return LiveAbroadHome(sample: LiveAbroad.sample(stage: AbStage.closed, empty: true));
  }),
  _e('AB1-new', 'Start your case', (c) => LiveStartCase(sample: LiveAbroad.sample(stage: AbStage.closed, empty: true))),
  _e('AB2', 'Your own sums', (c) => LiveRealSums(sample: LiveAbroad.sample(stage: AbStage.chosen))),
  _e('AB3', 'Can you travel?', (c) => LiveCanTravel(sample: LiveAbroad.sample(stage: AbStage.file))),
  _e('AB4', 'Your case file', (c) => LiveCaseFile(sample: LiveAbroad.sample())),
  _e('AB4-send', 'Send your case to hospitals', (c) => LiveSendCase(sample: LiveAbroad.sample(stage: AbStage.file))),
  _e('AB5', 'Your case manager', (c) => LiveCaseManager(sample: LiveAbroad.sample())),
  _e('AB7', 'Quotes, as they arrived', (c) => LiveQuotes(sample: LiveAbroad.sample())),
  _e('AB7-asked', 'Quotes: asked, none in yet', (c) => LiveQuotes(sample: LiveAbroad.sample(stage: AbStage.asked))),
  _e('AB7-one', 'One quote, as written', (c) => LiveQuotePaper(sample: LiveAbroad.sample(openFirst: true))),
  _e('AB8', 'Your plan, in writing', (c) => LivePlan(sample: LiveAbroad.sample(stage: AbStage.plan))),
  _e('AB11', 'Your care pass', (c) => LiveCarePass(sample: LiveAbroad.sample(stage: AbStage.going))),
  _e('AB10', 'Visa and papers', (c) => LiveVisaPapers(sample: LiveAbroad.sample(stage: AbStage.inIndia))),
  _e(
    'AB10-new',
    'Visa and papers, nothing added',
    (c) => LiveVisaPapers(sample: LiveAbroad.sample(stage: AbStage.going)),
  ),
  _e('AB12', 'Landing', (c) => LiveLanding(sample: LiveAbroad.sample(stage: AbStage.going))),
  _e('AB12-landed', 'Landed, a check-in a day', (c) => LiveLanding(sample: LiveAbroad.sample(stage: AbStage.inIndia))),
  _e('AB13', 'In India', (c) => LiveInIndia(sample: LiveAbroad.sample(stage: AbStage.inIndia))),
  _e('AB14', 'Fit to fly', (c) => LiveFitToFly(sample: LiveAbroad.sample(stage: AbStage.home))),
  _e(
    'AB14-none',
    'Fit to fly, not written yet',
    (c) => LiveFitToFly(sample: LiveAbroad.sample(stage: AbStage.inIndia)),
  ),
  _e('AB15', 'Records for home', (c) => LiveRecordsHome(sample: LiveAbroad.sample(stage: AbStage.home))),
  _e(
    'AB15-none',
    'Records for home, not signed yet',
    (c) => LiveRecordsHome(sample: LiveAbroad.sample(stage: AbStage.inIndia)),
  ),
  _e('AB16', 'Home, your doctor came too', (c) => LiveHomeAgain(sample: LiveAbroad.sample(stage: AbStage.home))),
];

LiveAbroad _abOf(BuildContext context, LiveAbroad? sample) =>
    LiveWorld.maybeOf(context)?.abroad ?? sample ?? LiveAbroad.sample();

abstract final class AbCopy {
  static const reading = 'Reading your case…';
  static const cantReach = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';

  static const whereTitle = 'Where do you live?';
  static String whereLine(String? guess) => guess == null || guess == 'IN'
      ? 'Your answer decides your home in the app. Travelling never changes it.'
      : 'Your phone says ${countryName(guess)}. Your answer decides your home in the app; travelling never changes it.';
  static const whereKept = 'Change it any time in your profile. Nothing is deleted.';
  static const indiaStays = 'Your home stays India';

  static const homeGreeting = 'Care in India, from home';
  static const startTitle = 'Start your case';
  static const startLine = 'Tell us what your own doctor told you. A named person from ApneDoctors helps from here on.';
  static const startButton = 'Start my case';
  static const adultsOnly = 'Care from abroad is for adults for now. Your doctor at home can help with what’s next.';
  static const needHome = 'Tell us where you live first. This part is for people who live outside India.';
  static const yourWords = 'What you’re coming for';
  static const yourWordsLine = 'In your words. The doctors decide what’s done; we never do.';
  static const lastClosed = 'Your last case is closed.';
  static const startAnother = 'Start a new case';
  static const close = 'Close this case';
  static const closeAsk = 'Close this case?';
  static const closeLine = 'Every hospital still quoting is told you’ve withdrawn, and nothing more is shared.';
  static const delete = 'Delete it and its files';
  static const deleteAsk = 'Delete this case?';
  static const deleteLine = 'Your words, files, quotes, plan and messages go for good. This can’t be undone.';
  static const notNow = 'Not now';

  static const what = 'What did your doctor tell you?';
  static const wordsLabel = 'In your words';
  static const wordsHint = 'What your doctor told you, and what you’d like to know';
  static const cities = 'Cities you could come to';
  static const citiesLine = 'None picked: every metro first, then hospitals in every other city.';
  static const when = 'When you could come';
  static const fromLabel = 'From';
  static const untilLabel = 'Until';
  static const notSure = 'Not sure';
  static const pickWhat = 'Pick what your doctor told you first.';
  static const wordsShort = 'Write at least a line, in your words (10 letters or more).';
  static const onlyManager = 'Only your case manager reads this, until you send it to the hospitals you pick.';
  static const crisisFirst = 'Before anything else, please talk to someone now.';
  static const crisisGo = 'Start my case too';
  static const transplantLine =
      'A transplant in India follows its transplant law: the hospital’s committee checks the '
      'donor’s papers first.';

  static const travelTitle = 'Can you travel?';
  static const travelLine = 'Only you answer these. The hospital’s doctors decide what’s safe, never the app.';
  static const passport = 'My passport is valid for 6 more months';
  static const away = 'I can be away for the dates I gave';
  static const companion = 'Someone can come with me';
  static const notThisWay = 'Not this way, for now';
  static const notThisWayLine =
      'From what you said, a trip isn’t ready yet. That’s not about your health: your doctor at '
      'home can help with what’s next, and your case stays here.';

  static const fileTitle = 'Your case file';
  static const fileLine = 'Each file says who it’s shared with. Nothing goes to a hospital without your yes.';
  static const addFile = 'Add a file';
  static const fileNone = 'No files yet. A scan, an X-ray or your doctor’s letter helps a hospital quote properly.';
  static const onlyYou = 'You and your case manager';
  static const whoLooked = 'Who looked';
  static const noLooks = 'Nobody has opened your case yet.';
  static const open = 'Open it';
  static const remove = 'Remove it';
  static const removeAsk = 'Remove this file?';
  static const removeLine = 'It goes from your case and from every hospital it was sent to.';
  static const fileKind = 'What is it?';
  static const fileName = 'What it’s called';
  static const choose = 'Choose a file';
  static const photo = 'Take a photo';
  static const tooBig = 'That file is over 10 MB. Try a smaller one.';
  static const notAllowed = 'Only PDF, JPG and PNG files can go in.';
  static const couldntOpen = 'That file couldn’t open. Check your connection, then try again.';

  static const sendTitle = 'Send your case';
  static const sendLine =
      'Pick up to three hospitals. Listed by the cities you chose, then by name. Never by who pays.';
  static const inYourCities = 'In the cities you picked';
  static const inMetros = 'In the metros';
  static const inOther = 'In other cities';
  static const noHospitals =
      'No hospital takes cases from abroad for this yet. Your case manager tells you when one does.';
  static String replies(int h) => 'Replies in about ${h < 48 ? '$h hours' : '${(h / 24).round()} days'}';
  static const asked = 'Asked';
  static const filesGo = 'The files they get';
  static const filesGoLine = 'Nothing is ticked: tick each one you want them to read.';
  static const whatGoes =
      'Only the hospitals you pick get this: what you’re coming for and your words, your first name '
      'and age, your country, the cities and dates, whether someone comes with you, and the files you tick. Never your '
      'records or your number.';
  static String sendTo(int n) => n == 1 ? 'Send to 1 hospital' : 'Send to $n hospitals';
  static const pickHospital = 'Pick a hospital first.';
  static const travelFirst = 'Tell us you can travel first';

  static const managerLine = 'Never medical advice: the trip, the papers and the replies.';
  static String managerHours(AbManager m) =>
      'Here ${istClock('${m.fromHour}:00')} to ${istClock('${m.toHour % 24}:00')} India time · never medical advice';
  static const noManager = 'Your case manager joins your case soon. Write anyway; they read it when they do.';
  static const writeHint = 'Write to your case manager';
  static const send = 'Send';
  static const noMessages = 'No messages yet.';
  static const sendAnyway = 'Send it to your case manager too';

  static const quotesTitle = 'Quotes, as they arrived';
  static const noneAsked = 'You haven’t asked a hospital yet.';
  static const askHospitals = 'Send your case';
  static String dueBy(DateTime d) => 'Asked. Replies by ${abDay(d.toLocal())}';
  static const late = 'Past its time. Your case manager chases it.';
  static const notOnCase = 'Not on your case';
  static String declined(String? w) => w == null ? 'Can’t take it.' : 'Can’t take it: “$w”';
  static const sample = 'Sample numbers';

  static String version(AbQuote q) => q.version == 1
      ? 'Sent ${abDay(q.sentAt?.toLocal() ?? q.firstDay)}'
      : 'Version '
            '${q.version}, sent ${abDay(q.sentAt?.toLocal() ?? q.firstDay)}';
  static const package = 'The hospital’s package';
  static const notIncludedHead = 'Not included';
  static const ifComplication = 'If there’s a complication';
  static const validUntil = 'Holds until';
  static const firstDay = 'Your first day';
  static const stay = 'In hospital, then in the city';
  static String stayLine(AbQuote q) =>
      '${q.nightsHospital == 0 ? 'No nights in hospital' : '${AbroadWords.nights(q.nightsHospital)} in hospital'} · '
      '${AbroadWords.nights(q.nightsCity)} in the city · home from ${abDay(q.lastDay)}';
  static const implantHead = 'Implant or device';
  static const ourFees = 'Our fees, the same for every hospital';
  static const wholeTrip = 'The whole trip';
  static const wholeLine = 'The package, our fee and your own trip estimates, each apart.';
  static const written = 'Written by the hospital. ApneDoctors never changes a word of it.';
  static const chooseThis = 'Choose this quote';
  static const chosenThis = 'You chose this quote';
  static const newerOne = 'A newer version came. Read it below.';
  static const chooseAsk = 'Choose this quote?';
  static const chooseLine =
      'The hospital writes your plan from it. You can still change your mind until you say yes to '
      'a plan.';
  static const withdraw = 'Withdraw from this hospital';
  static const withdrawAsk = 'Withdraw from this hospital?';
  static const withdrawLine = 'They’re told, and they can’t open your files any more.';
  static const shareIt = 'Share it';
  static const shareText = 'Share as text';
  static const expired = 'Past its holds-until day. Ask your case manager for a new one.';

  static const planTitle = 'Your plan, in writing';
  static const noPlan = 'The hospital writes your plan once you choose a quote.';
  static String signedBy(String h, AbPlan p) =>
      'Signed by $h, ${p.signedName}${p.signedAt == null ? '' : ', ${abDay(p.signedAt!.toLocal())}'}.';
  static const mayChange = 'What could change after they examine you';
  static const differs = 'Different from the quote';
  static const sameAsQuote = 'The same dates and nights as the quote you chose.';
  static const yes = 'Yes, this is my plan';
  static const no = 'Not this plan';
  static const yesAsk = 'Say yes to this plan?';
  static const yesLine =
      'Your care pass is made, and the hospital sees your whole name. Anything new needs your yes again.';
  static const noAsk = 'Say no to this plan?';
  static const noLine = 'The hospital is told and can write another. Your quote stays chosen.';
  static String saidNo(AbPlan p) =>
      'You said no${p.answeredAt == null ? '' : ' on ${abDay(p.answeredAt!.toLocal())}'}. The hospital can write another.';

  static const passTitle = 'Your care pass';
  static const passNone = 'Your care pass comes once you say yes to a plan.';
  static const showCode = 'Show this code at the hospital’s desk. They type it; nothing else of yours is needed.';
  static const changesOnly = 'Written; changes only with your yes.';
  static const shareDates = 'Share the dates';

  static const sumsTitle = 'Your own sums';
  static const sumsLine = 'Your own numbers, side by side. We never say what you’d save: you can see it.';
  static const atHome = 'Your quote at home';
  static const atHomeNone = 'Add your quote from home';
  static const atHomeLine = 'As your quote at home prints it, and the rate your bank gives you.';
  static const yourTrip = 'Your trip, apart from the package';
  static const byManager = 'Your case manager’s estimate';
  static const byYou = 'Your own estimate';
  static const addLine = 'Add a line';
  static const chooseFirst = 'Choose a quote to see its package here.';
  static const estimates = 'Flights and stays are estimates for your dates. The package is the hospital’s, as written.';
  static const amount = 'The amount';
  static const currency = 'Its currency (USD, GBP, EUR …)';
  static const rate = 'Rupees for one of it, at your bank';
  static const save = 'Save';
  static const tripWhat = 'What it’s for';
  static const tripWords = 'In your words';
  static const tripRupees = 'About how much, in rupees';
}

/// Reads `my_abroad` once a screen opens and every 20 s, keeping the last good read (cache-first).
mixin _AbReads<T extends StatefulWidget> on State<T> {
  LiveAbroad? _o;
  LiveAbroad get o => _o!;
  bool get started => _o != null;
  bool reading = false;
  String? failed;
  Timer? _tick;

  void startReading(LiveAbroad s, {bool repeat = true}) {
    _o = s;
    unawaited(read());
    if (repeat) _tick = Timer.periodic(const Duration(seconds: 20), (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (reading) return;
    reading = true;
    final r = await o.service.mine();
    if (!mounted) return;
    setState(() {
      reading = false;
      if (r.value case final got?) {
        o.kept = got;
        failed = null;
      } else {
        failed = r.word;
      }
    });
  }

  AbHome? get home => o.kept;
  AbCase? get kase => o.kept?.kase;

  /// While the first read hasn't landed, or never can: what to show instead of the page.
  Widget? notYet() {
    if (o.kept != null) return null;
    if (failed == null) {
      return const Skeleton(child: Stacked([SkeletonBlock(height: 120), SkeletonBlock(height: 72)], gap: 12));
    }
    return Stacked([
      Txt.sub(failed == 'off' ? AbroadWords.refusal('off') : AbCopy.neverRead, muted: true),
      if (failed != 'off')
        CapsuleButton(label: AbCopy.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(read())),
    ], gap: 12);
  }

  Widget offlineLine() =>
      failed != null && o.kept != null ? const Txt.caption(AbCopy.cantReach) : const SizedBox.shrink();

  /// Runs one change, then reads again; the refusal's words are returned (null when it went through).
  Future<String?> change(Future<MAnswer<Object?>> Function() f) async {
    final r = await f();
    if (!mounted) return null;
    if (r.ok) await read();
    return r.ok ? null : AbroadWords.refusal(r.word);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

Future<bool> _ask(BuildContext context, String title, String line, String yes) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (c) => Stacked([
        Txt.sub(line, muted: true),
        CapsuleButton(label: yes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: AbCopy.notNow,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    ) ??
    false;

Widget _refusal(BuildContext context, String? w) {
  if (w == null) return const SizedBox.shrink();
  final c = Porcelain.of(context).colors;
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(liveRegion: true, child: Txt.sub(w, color: c.errorDeep)),
  );
}

/// A sum and what it is, on one line that wraps instead of overflowing.
class AbSum extends StatelessWidget {
  const AbSum(this.what, this.paise, {super.key, this.covers, this.strong = false, this.home});
  final String what;
  final int paise;
  final String? covers;
  final bool strong;

  /// The same sum at the person's own rate.
  final String? home;

  @override
  Widget build(BuildContext context) {
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [strong ? Txt.row(what) : Txt.sub(what), if (covers case final cv?) Txt.caption(cv)],
    );
    final sum = strong ? Txt.row(rupees(paise), tabular: true) : Txt.sub(rupees(paise), tabular: true);
    // at large text the sum goes under what it is, never squeezed beside it
    final big = MediaQuery.textScalerOf(context).scale(16) > 22;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: big
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [label, sum, if (home case final h?) Txt.caption(h)],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // the sum takes only its own width; what it is takes the rest
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: label),
                    const SizedBox(width: 12),
                    sum,
                  ],
                ),
                if (home case final h?) Txt.caption(h),
              ],
            ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB0

/// AB0: where you live. The answer wins over every signal; India keeps the ordinary app.
class LiveWhereLive extends StatefulWidget {
  const LiveWhereLive({super.key, this.sample, this.region});
  final LiveAbroad? sample;

  /// The phone's own region (no permission), else read from the platform.
  final String? region;

  @override
  State<LiveWhereLive> createState() => _LiveWhereLiveState();
}

class _LiveWhereLiveState extends State<LiveWhereLive> with _AbReads {
  String? _pick;
  String? _bad;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample), repeat: false);
  }

  String? get _guess {
    final r = widget.region ?? WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    return homeFromSignals([r]).guess;
  }

  Future<void> _save() async {
    final p = _pick ?? home?.home;
    if (p == null || _busy) return;
    setState(() {
      _busy = true;
      _bad = null;
    });
    final w = await change(() => o.service.setHome(p));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = w;
    });
    if (w == null) to(context, p == 'IN' ? 'TODAY' : 'AB1');
  }

  @override
  Widget build(BuildContext context) {
    final guess = _guess;
    final chosen = _pick ?? home?.home;
    final list = [
      ('IN', 'India'),
      if (guess != null && guess != 'IN') ...abroadCountries.where((c) => c.$1 == guess),
      for (final c in abroadCountries)
        if (c.$1 != guess) c,
    ];
    return FlowStepScaffold(
      question: AbCopy.whereTitle,
      line: AbCopy.whereLine(guess),
      body: Stacked([
        ListCard(
          children: [
            for (final (code, name) in list)
              ListRow(
                title: name,
                chevron: false,
                trailing: chosen == code ? const RisoIcon(RisoGlyph.check, size: 22) : null,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _pick = code);
                },
              ),
          ],
        ),
        const Txt.sub(AbCopy.whereKept, muted: true),
      ], gap: 12),
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _refusal(context, _bad),
          dock('Continue', chosen == null ? null : () => unawaited(_save()), busy: _busy),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB1

const _abTabs = [
  BarTab(RisoGlyph.today, 'Trip'),
  BarTab(RisoGlyph.records, 'File'),
  BarTab(RisoGlyph.chat, 'Your person'),
  BarTab(RisoGlyph.ticket, 'Quotes'),
];

PorcelainBar abroadBar(BuildContext context, int current, {String? manager}) => PorcelainBar(
  tabs: [_abTabs[0], _abTabs[1], manager == null ? _abTabs[2] : BarTab(RisoGlyph.chat, manager), _abTabs[3]],
  current: current,
  onTab: (i) => to(context, const ['AB1', 'AB4', 'AB5', 'AB7'][i]),
  onAsk: () => to(context, 'AI2'),
);

/// AB1: the abroad home. Your case as it stands, what needs you first, and the local emergency number.
class LiveAbroadHome extends StatefulWidget {
  const LiveAbroadHome({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveAbroadHome> createState() => _LiveAbroadHomeState();
}

class _LiveAbroadHomeState extends State<LiveAbroadHome> with _AbReads {
  String? _bad;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  Future<void> _close(AbCase k) async {
    if (!await _ask(context, AbCopy.closeAsk, AbCopy.closeLine, AbCopy.close) || !mounted) return;
    final w = await change(() => o.service.close(k.id));
    if (mounted) setState(() => _bad = w);
  }

  Future<void> _delete(AbCase k) async {
    if (!await _ask(context, AbCopy.deleteAsk, AbCopy.deleteLine, AbCopy.delete) || !mounted) return;
    final w = await change(() => o.service.delete(k.id));
    if (mounted) setState(() => _bad = w);
  }

  /// What needs the person first, in one card: a reply, a plan waiting, quotes in, or who's joining.
  Widget? _first(AbCase k) {
    if (k.unread > 0) {
      return _floatRow(RisoGlyph.chat, '${k.manager?.name ?? 'Your case manager'} replied', 'AB5', dot: true);
    }
    if (k.stage == AbStage.plan) return _floatRow(RisoGlyph.records, 'Your plan waits for your yes', 'AB8', dot: true);
    if (k.stage == AbStage.home) {
      final next = k.journey.waiting.firstOrNull;
      return _floatRow(
        RisoGlyph.today,
        next == null ? TripWords.home : '${next.words}, ${abDay(next.dueOn)}',
        'AB16',
        dot: k.journey.today(clock.now()) == null,
      );
    }
    if (k.stage == AbStage.inIndia) {
      final today = k.journey.today(clock.now());
      return _floatRow(
        RisoGlyph.today,
        today == null ? TripWords.checkIn : TripWords.inIndia,
        today == null ? 'AB12' : 'AB13',
        dot: today == null,
      );
    }
    if (k.stage == AbStage.going) {
      if (k.journey.travel?.passportName == null) {
        return _floatRow(RisoGlyph.records, 'Add your passport name for the invitation letter', 'AB10', dot: true);
      }
      return _floatRow(RisoGlyph.ticket, 'Your care pass is ready', 'AB11');
    }
    if (k.stage == AbStage.quotes) {
      final n = [
        for (final r in k.requests)
          if (r.current != null) r,
      ].length;
      return _floatRow(RisoGlyph.ticket, n == 1 ? '1 quote is in' : '$n quotes are in', 'AB7', dot: true);
    }
    if (k.manager == null) return _floatRow(RisoGlyph.chat, AbCopy.noManager, 'AB5');
    return null;
  }

  Widget _floatRow(RisoGlyph g, String title, String id, {bool dot = false}) => PorcelainCard(
    onTap: () => to(context, id),
    child: Row(
      children: [
        IconCircle(glyph: g, kind: PorcelainKind.fam),
        const SizedBox(width: 12),
        Expanded(child: Txt.row(title)),
        if (dot) const NewDot(),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final h = home;
    final k = kase;
    final where = h?.home;
    final sections = <Widget>[];
    final wait = notYet();
    if (wait != null) {
      sections.add(wait);
    } else if (h != null && !h.abroad) {
      sections
        ..add(const Txt.sub(AbCopy.needHome, muted: true))
        ..add(CapsuleButton(label: AbCopy.whereTitle, onPressed: () => to(context, 'AB0')));
    } else if (h != null && !h.adult) {
      sections.add(const Txt.sub(AbCopy.adultsOnly, muted: true));
    } else if (k == null || !k.open) {
      sections.addAll([
        if (k != null) ...[const Txt.sub(AbCopy.lastClosed, muted: true), const SizedBox(height: 8)],
        PorcelainCard(
          onTap: () => to(context, 'AB1-new'),
          child: Stacked([const Txt.title(AbCopy.startTitle), Txt.sub(AbCopy.startLine, color: c.muted)], gap: 6),
        ),
        const SizedBox(height: 12),
        Txt.caption(AbroadWords.never, color: c.muted),
        if (k != null) ...[
          const SizedBox(height: 12),
          _refusal(context, _bad),
          CapsuleButton(label: AbCopy.delete, tone: CapsuleTone.white, onPressed: () => unawaited(_delete(k))),
        ],
      ]);
    } else {
      final first = _first(k);
      final quoted = [
        for (final r in k.requests)
          if (r.current != null) r,
      ].length;
      sections.addAll([
        ?first,
        Section(
          AbCopy.yourWords,
          child: PorcelainCard(
            child: Stacked([
              Txt.row(k.treatment.label),
              Txt.sub('“${k.words}”'),
              Txt.caption(AbCopy.yourWordsLine, color: c.muted),
              if (k.cities.isNotEmpty || k.fromDate != null)
                Txt.caption(
                  [
                    if (k.cities.isNotEmpty) k.cities.map((m) => m.label).join(', '),
                    if (k.fromDate != null)
                      k.toDate == null
                          ? 'From ${abMonth(k.fromDate!)}'
                          : '${abMonth(k.fromDate!)} to ${abMonth(k.toDate!)}',
                  ].join(' · '),
                  color: c.muted,
                ),
            ], gap: 6),
          ),
        ),
        Section(
          'Where it stands',
          child: ListCard(
            children: [
              ListRow(
                title: AbCopy.travelTitle,
                subtitle: k.canSend ? 'Passport and time away, ticked' : 'Passport, time away, someone to come',
                onTap: () => to(context, 'AB3'),
              ),
              ListRow(
                title: AbCopy.fileTitle,
                subtitle: k.files.isEmpty
                    ? 'Nothing added yet'
                    : '${k.files.length} ${k.files.length == 1 ? 'file' : 'files'}',
                onTap: () => to(context, 'AB4'),
              ),
              ListRow(
                title: 'Hospitals asked',
                subtitle: k.openRequests.isEmpty ? 'None yet' : '${k.openRequests.length} of 3 · $quoted quoted',
                onTap: () => to(context, k.openRequests.isEmpty ? 'AB4-send' : 'AB7'),
              ),
              if (k.plan != null)
                ListRow(title: AbCopy.planTitle, subtitle: AbroadWords.stage(k.stage), onTap: () => to(context, 'AB8')),
              if (k.agreedPlan != null) ...[
                ListRow(
                  title: AbCopy.passTitle,
                  subtitle: abDay(k.agreedPlan!.firstDay),
                  onTap: () => to(context, 'AB11'),
                ),
                ListRow(
                  title: TripWords.papers,
                  subtitle: switch (k.journey) {
                    final j when j.invitation != null =>
                      'The invitation letter is in · visa ${(j.travel?.visa ?? AbVisa.notYet).label.toLowerCase()}',
                    final j when j.travel?.passportName != null =>
                      'Visa ${(j.travel?.visa ?? AbVisa.notYet).label.toLowerCase()}',
                    _ => 'Your passport name, your visa, your flights',
                  },
                  onTap: () => to(context, 'AB10'),
                ),
                ListRow(
                  title: k.journey.landed ? TripWords.inIndia : TripWords.landing,
                  subtitle: k.journey.landed ? 'Your check-in, your visit day' : 'Who meets you, where you stay',
                  onTap: () => to(context, k.journey.landed ? 'AB13' : 'AB12'),
                ),
                if (k.journey.landed)
                  ListRow(
                    title: TripWords.fit,
                    subtitle: k.journey.fit == null
                        ? 'Not written yet'
                        : TripWords.earliest(abDay(k.journey.fit!.earliest)),
                    onTap: () => to(context, 'AB14'),
                  ),
                if (k.journey.records != null)
                  ListRow(
                    title: TripWords.records,
                    subtitle: TripWords.forHomeDoctor,
                    onTap: () => to(context, 'AB15'),
                  ),
                if (k.journey.home)
                  ListRow(title: TripWords.home, subtitle: TripWords.followups, onTap: () => to(context, 'AB16')),
              ],
              ListRow(
                title: AbCopy.sumsTitle,
                subtitle: k.homeQuote == null ? 'Your quote at home, your trip' : 'Side by side, apart',
                onTap: () => to(context, 'AB2'),
              ),
            ],
          ),
        ),
        _refusal(context, _bad),
        CapsuleButton(label: AbCopy.close, tone: CapsuleTone.white, onPressed: () => unawaited(_close(k))),
      ]);
    }
    if (k?.stage == AbStage.inIndia) {
      sections
        ..add(const SizedBox(height: 16))
        ..add(const LocalHelp(country: 'IN', where: 'India'));
    } else if (where != null && where != 'IN') {
      sections
        ..add(const SizedBox(height: 16))
        ..add(LocalHelp(country: where, where: countryIn(where)));
    }
    sections.add(offlineLine());
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Txt.caption(
        [abDay(now).split(' ').take(3).join(' '), if (where != null && where != 'IN') countryName(where)].join(' · '),
        color: c.muted,
      ),
      greeting: AbCopy.homeGreeting,
      bar: abroadBar(context, 0, manager: k?.manager?.name),
      sections: sections,
    );
  }
}

// -------------------------------------------------------------------------------------------------------- AB1-new

/// Start a case: what your own doctor told you, your words, the cities and months you could come.
class LiveStartCase extends StatefulWidget {
  const LiveStartCase({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveStartCase> createState() => _LiveStartCaseState();
}

class _LiveStartCaseState extends State<LiveStartCase> with _AbReads {
  final _words = TextEditingController();
  AbTreatment? _what;
  AbGroup? _group;
  final _cities = <AbMetro>{};
  DateTime? _from;
  DateTime? _to;
  String? _bad;
  bool _busy = false;
  String? _crisis;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample), repeat: false);
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  List<DateTime> get _months {
    final ist = clock.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    return [for (var i = 0; i < 12; i++) DateTime.utc(ist.year, ist.month + i)];
  }

  DateTime get _today {
    final ist = clock.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    return DateTime.utc(ist.year, ist.month, ist.day);
  }

  Future<void> _start() async {
    if (_busy) return;
    final w = _words.text.trim();
    final why = _what == null ? AbCopy.pickWhat : (w.length < 10 ? AbCopy.wordsShort : null);
    if (why != null) return setState(() => _bad = why);
    if (screenText(w) != null && _crisis != w) return setState(() => _crisis = w);
    setState(() {
      _busy = true;
      _bad = null;
    });
    // a month picked: from its first day (or today, this month), until its last day
    final from = _from == null ? null : (_from!.isBefore(_today) ? _today : _from);
    final until = _to == null ? null : DateTime.utc(_to!.year, _to!.month + 1).subtract(const Duration(days: 1));
    final r = await o.service.open(treatment: _what!, words: w, cities: [..._cities], from: from, to: until);
    if (!mounted) return;
    if (r.ok) await read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = r.ok ? null : AbroadWords.refusal(r.word);
    });
    if (r.ok) to(context, 'AB3');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    if (_crisis case final words?) return _crisisPage(words);
    final months = _months;
    return DetailScaffold(
      title: AbCopy.startTitle,
      hero: const Txt.sub(AbCopy.startLine, muted: true),
      sections: [
        Section(
          AbCopy.what,
          // the kind first, then that kind's treatments: never all of them at once
          child: Stacked([
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in AbGroup.values)
                  ChoiceCapsule(
                    label: g.label,
                    selected: (_group ?? _what?.group) == g,
                    expand: false,
                    onTap: () => setState(() {
                      _group = g;
                      if (_what?.group != g) _what = null;
                      _bad = null;
                    }),
                  ),
              ],
            ),
            if (_group ?? _what?.group case final g?) ...[
              const SizedBox(height: 6),
              Txt.caption(g.label, color: c.muted),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in AbTreatment.values)
                    if (t.group == g)
                      ChoiceCapsule(
                        label: t.label,
                        selected: _what == t,
                        expand: false,
                        onTap: () => setState(() {
                          _what = t;
                          _bad = null;
                        }),
                      ),
                ],
              ),
            ],
            if (_what?.group == AbGroup.transplant) Txt.caption(AbCopy.transplantLine, color: c.muted),
            Txt.caption(AbroadWords.never, color: c.muted),
          ], gap: 8),
        ),
        Section(
          AbCopy.wordsLabel,
          child: PzInput(controller: _words, hint: AbCopy.wordsHint, lines: 4, onChanged: (_) => setState(() {})),
        ),
        Section(
          AbCopy.cities,
          child: Stacked([
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in AbMetro.values)
                  ChoiceCapsule(
                    label: m.label,
                    selected: _cities.contains(m),
                    expand: false,
                    onTap: () => setState(() => _cities.contains(m) ? _cities.remove(m) : _cities.add(m)),
                  ),
              ],
            ),
            Txt.caption(AbCopy.citiesLine, color: c.muted),
          ], gap: 8),
        ),
        Section(
          AbCopy.when,
          child: Stacked([
            Txt.caption(AbCopy.fromLabel, color: c.muted),
            _monthRow(
              months,
              _from,
              (m) => setState(() {
                _from = m;
                if (_to != null && m != null && _to!.isBefore(m)) _to = null;
              }),
            ),
            if (_from != null) ...[
              Txt.caption(AbCopy.untilLabel, color: c.muted),
              _monthRow(
                [
                  for (final m in months)
                    if (!m.isBefore(_from!)) m,
                ],
                _to,
                (m) => setState(() => _to = m),
              ),
            ],
          ], gap: 8),
        ),
        Txt.caption(AbCopy.onlyManager, color: c.muted),
      ],
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _refusal(context, _bad),
          dock(AbCopy.startButton, () => unawaited(_start()), busy: _busy),
        ],
      ),
    );
  }

  Widget _monthRow(List<DateTime> months, DateTime? on, ValueChanged<DateTime?> pick) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        ChoiceCapsule(label: AbCopy.notSure, selected: on == null, expand: false, onTap: () => pick(null)),
        for (final m in months) ...[
          const SizedBox(width: 8),
          ChoiceCapsule(label: abMonth(m), selected: on == m, expand: false, onTap: () => pick(m)),
        ],
      ],
    ),
  );

  /// Crisis words: the numbers first, before anything is saved; the same words again start the case.
  Widget _crisisPage(String words) {
    final screened = screenText(words);
    final where = home?.home;
    return DetailScaffold(
      title: AbCopy.crisisFirst,
      onBack: () => setState(() => _crisis = null),
      sections: [
        if (where != null && where != 'IN') ...[
          LocalHelp(country: where, where: countryIn(where)),
          const SizedBox(height: 12),
        ],
        const LocalHelp(country: 'IN', where: 'India'),
        const SizedBox(height: 12),
        if (screened != null) Txt.sub(screened.reply, muted: true),
      ],
      action: CapsuleButton(
        label: AbCopy.crisisGo,
        tone: CapsuleTone.white,
        expand: true,
        busy: _busy,
        onPressed: () => unawaited(_start()),
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB2

/// AB2: your own sums. Your quote at home as printed, the chosen package, our fee and your trip, each apart.
class LiveRealSums extends StatefulWidget {
  const LiveRealSums({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveRealSums> createState() => _LiveRealSumsState();
}

class _LiveRealSumsState extends State<LiveRealSums> with _AbReads {
  String? _bad;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample), repeat: false);
  }

  static String _currencyFor(String? home) => switch (home) {
    'US' => 'USD',
    'GB' => 'GBP',
    'CA' => 'CAD',
    'AU' => 'AUD',
    'NZ' => 'NZD',
    'SG' => 'SGD',
    'AE' => 'AED',
    'DE' || 'NL' || 'IE' => 'EUR',
    _ => '',
  };

  Future<void> _homeQuote(AbCase k) async {
    final got = await showPorcelainSheet<List<String>>(
      context,
      title: AbCopy.atHome,
      builder: (c) => _Fields(
        line: AbCopy.atHomeLine,
        fields: [
          (AbCopy.amount, k.homeQuote == null ? '' : k.homeQuote!.round().toString(), true),
          (AbCopy.currency, k.homeCurrency ?? _currencyFor(k.country), false),
          (AbCopy.rate, k.rate == null ? '' : '${k.rate}', true),
        ],
        yes: AbCopy.save,
      ),
    );
    if (got == null || !mounted) return;
    final amount = double.tryParse(got[0].replaceAll(RegExp(r'[,\s$£€]'), ''));
    final cur = got[1].trim().toUpperCase();
    final rate = got[2].trim().isEmpty ? null : double.tryParse(got[2].replaceAll(RegExp(r'[,\s₹]'), ''));
    final w = await change(
      () => o.service.update(k.id, {'home_quote': amount, 'home_currency': amount == null ? null : cur, 'rate': rate}),
    );
    if (mounted) setState(() => _bad = w);
  }

  Future<void> _addLine(AbCase k) async {
    final what = await showPorcelainSheet<AbTripKind>(
      context,
      title: AbCopy.tripWhat,
      builder: (c) => Stacked([
        for (final t in AbTripKind.values)
          CapsuleButton(label: t.label, tone: CapsuleTone.white, expand: true, onPressed: () => Navigator.of(c).pop(t)),
      ], gap: 8),
    );
    if (what == null || !mounted) return;
    final got = await showPorcelainSheet<List<String>>(
      context,
      title: what.label,
      builder: (c) => _Fields(
        line: AbCopy.estimates,
        fields: const [(AbCopy.tripWords, '', false), (AbCopy.tripRupees, '', true)],
        yes: AbCopy.addLine,
      ),
    );
    if (got == null || !mounted) return;
    final rupeesTyped = double.tryParse(got[1].replaceAll(RegExp(r'[₹,\s]'), ''));
    if (rupeesTyped == null) return setState(() => _bad = AbroadWords.refusal('field_invalid'));
    final w = await change(() => o.service.addTrip(k.id, what, got[0], (rupeesTyped * 100).round()));
    if (mounted) setState(() => _bad = w);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final k = kase;
    final wait = notYet();
    if (wait != null || k == null) {
      return DetailScaffold(title: AbCopy.sumsTitle, sections: [wait ?? const Txt.sub(AbCopy.noneAsked, muted: true)]);
    }
    final q = k.chosenQuote;
    final total = (q?.packagePaise ?? 0) + (q?.caseFeePaise ?? 0) + k.tripPaise;
    String? home(int paise) => atYourRate(paise, k.rate, k.homeCurrency);
    return DetailScaffold(
      title: AbCopy.sumsTitle,
      hero: const Txt.sub(AbCopy.sumsLine, muted: true),
      sections: [
        PorcelainCard(
          onTap: () => unawaited(_homeQuote(k)),
          child: k.homeQuote == null
              ? const Txt.row(AbCopy.atHomeNone)
              : Stacked([
                  Txt.caption(AbCopy.atHome, color: c.muted),
                  Txt.title(homeMoney(k.homeQuote!, k.homeCurrency ?? '')),
                  if (k.rate != null) Txt.caption('At your bank’s rate, ₹${k.rate} for one', color: c.muted),
                ], gap: 4),
        ),
        const SizedBox(height: 12),
        PorcelainCard(
          child: Stacked([
            if (q == null)
              Txt.sub(AbCopy.chooseFirst, color: c.muted)
            else ...[
              AbSum(AbCopy.package, q.packagePaise, covers: k.chosen?.hospital, home: home(q.packagePaise)),
              if (q.caseFeePaise case final fee?)
                AbSum('Our case manager fee', fee, covers: 'The same for every hospital', home: home(fee)),
            ],
            for (final t in k.trip)
              Pressable(
                onTap: () => unawaited(_removeLine(t)),
                semanticLabel: '${t.what.label}, ${rupees(t.paise)}',
                child: AbSum(
                  t.what.label,
                  t.paise,
                  covers: '${t.words} · ${t.byManager ? AbCopy.byManager : AbCopy.byYou}',
                  home: home(t.paise),
                ),
              ),
            AbSum(AbCopy.wholeTrip, total, strong: true, home: home(total)),
          ], gap: 0),
        ),
        const SizedBox(height: 8),
        Txt.caption(AbCopy.estimates, color: c.muted),
        const SizedBox(height: 12),
        _refusal(context, _bad),
        CapsuleButton(label: AbCopy.addLine, tone: CapsuleTone.white, onPressed: () => unawaited(_addLine(k))),
      ],
    );
  }

  Future<void> _removeLine(AbTripLine t) async {
    if (!await _ask(context, 'Take this line off?', '${t.what.label}: ${t.words}', 'Take it off') || !mounted) return;
    final w = await change(() => o.service.removeTrip(t.id));
    if (mounted) setState(() => _bad = w);
  }
}

/// A sheet of fields: what was typed, line by line, or null if closed. Each field owns its controller.
class _Fields extends StatefulWidget {
  const _Fields({required this.line, required this.fields, required this.yes});
  final String line;
  final List<(String, String, bool)> fields;
  final String yes;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  late final _c = [for (final f in widget.fields) TextEditingController(text: f.$2)];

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
      Txt.row(widget.fields[i].$1),
      PzInput(
        controller: _c[i],
        keyboardType: widget.fields[i].$3 ? const TextInputType.numberWithOptions(decimal: true) : null,
      ),
    ],
    CapsuleButton(
      label: widget.yes,
      expand: true,
      onPressed: () => Navigator.of(context).pop([for (final c in _c) c.text.trim()]),
    ),
  ], gap: 8);
}

// ------------------------------------------------------------------------------------------------------------ AB3

/// AB3: can you travel? Only you answer; a no is kind and says what's next.
class LiveCanTravel extends StatefulWidget {
  const LiveCanTravel({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveCanTravel> createState() => _LiveCanTravelState();
}

class _LiveCanTravelState extends State<LiveCanTravel> with _AbReads {
  String? _bad;
  final _local = <String, bool?>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample), repeat: false);
  }

  Future<void> _set(AbCase k, String key, bool v) async {
    setState(() => _local[key] = v);
    final w = await change(() => o.service.update(k.id, {key: v}));
    if (mounted) setState(() => _bad = w);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final k = kase;
    final wait = notYet();
    if (wait != null || k == null) {
      return DetailScaffold(
        title: AbCopy.travelTitle,
        sections: [wait ?? const Txt.sub(AbCopy.noneAsked, muted: true)],
      );
    }
    final passport = _local['passport_ok'] ?? k.passportOk;
    final away = _local['away_ok'] ?? k.awayOk;
    final companion = _local['companion'] ?? k.companion;
    final no = passport == false || away == false;
    return DetailScaffold(
      title: AbCopy.travelTitle,
      hero: const Txt.sub(AbCopy.travelLine, muted: true),
      sections: [
        ToggleRow(AbCopy.passport, on: passport == true, onChanged: (v) => unawaited(_set(k, 'passport_ok', v))),
        ToggleRow(AbCopy.away, on: away == true, onChanged: (v) => unawaited(_set(k, 'away_ok', v))),
        ToggleRow(AbCopy.companion, on: companion == true, onChanged: (v) => unawaited(_set(k, 'companion', v))),
        if (no && (passport != null || away != null)) ...[
          const SizedBox(height: 12),
          PorcelainCard(
            child: Stacked([const Txt.row(AbCopy.notThisWay), Txt.sub(AbCopy.notThisWayLine, color: c.muted)], gap: 6),
          ),
        ],
        _refusal(context, _bad),
      ],
      action: dock('Continue', passport == true && away == true ? () => to(context, 'AB4') : null),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB4

/// AB4: your case file. Each file says who it's shared with; who looked is one tap away.
class LiveCaseFile extends StatefulWidget {
  const LiveCaseFile({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveCaseFile> createState() => _LiveCaseFileState();
}

class _LiveCaseFileState extends State<LiveCaseFile> with _AbReads {
  String? _bad;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  Future<void> _add(AbCase k) async {
    final kind = await showPorcelainSheet<AbFileKind>(
      context,
      title: AbCopy.fileKind,
      builder: (c) => Stacked([
        for (final f in AbFileKind.values)
          CapsuleButton(label: f.label, tone: CapsuleTone.white, expand: true, onPressed: () => Navigator.of(c).pop(f)),
      ], gap: 8),
    );
    if (kind == null || !mounted) return;
    final how = await showPorcelainSheet<bool>(
      context,
      title: kind.label,
      builder: (c) => Stacked([
        CapsuleButton(label: AbCopy.choose, expand: true, onPressed: () => Navigator.of(c).pop(false)),
        CapsuleButton(
          label: AbCopy.photo,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(true),
        ),
      ], gap: 8),
    );
    if (how == null || !mounted) return;
    final d = how ? await o.picker.takePhoto() : await o.picker.chooseFile();
    if (d == null || !mounted) return;
    if (d.mime == null) return setState(() => _bad = AbCopy.notAllowed);
    if (d.size > 10 * 1024 * 1024) return setState(() => _bad = AbCopy.tooBig);
    setState(() {
      _busy = true;
      _bad = null;
    });
    final name = kind == AbFileKind.other ? d.name : kind.label.replaceFirst('Your ', '');
    final w = await change(() => o.service.addFile(k.id, kind, name.length > 80 ? name.substring(0, 80) : name, d));
    if (mounted) {
      setState(() {
        _busy = false;
        _bad = w;
      });
    }
  }

  Future<void> _file(AbFile f) async {
    final act = await showPorcelainSheet<String>(
      context,
      title: f.name,
      builder: (c) => Stacked([
        Txt.sub(f.sharedWith.isEmpty ? AbCopy.onlyYou : 'Shared with ${f.sharedWith.join(', ')}', muted: true),
        CapsuleButton(label: AbCopy.open, expand: true, onPressed: () => Navigator.of(c).pop('open')),
        CapsuleButton(
          label: AbCopy.remove,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop('remove'),
        ),
      ], gap: 8),
    );
    if (!mounted || act == null) return;
    if (act == 'open') {
      final r = await o.service.fileLink(f.id);
      if (!mounted) return;
      if (r.value case final link?) {
        await LiveWorld.read(context)?.save(OpenLink(Uri.parse(link)));
      } else {
        setState(() => _bad = AbCopy.couldntOpen);
      }
      return;
    }
    if (!await _ask(context, AbCopy.removeAsk, AbCopy.removeLine, AbCopy.remove) || !mounted) return;
    final w = await change(() => o.service.removeFile(f.id));
    if (mounted) setState(() => _bad = w);
  }

  Future<void> _looks(AbCase k) => showPorcelainSheet<void>(
    context,
    title: AbCopy.whoLooked,
    builder: (c) => Stacked([
      if (k.looks.isEmpty) const Txt.sub(AbCopy.noLooks, muted: true),
      for (final l in k.looks.take(30))
        Line2(l.who, '${l.file == null ? 'Your case' : l.file!} · ${abDay(l.at.toLocal())}, ${_clock(l.at)}'),
    ], gap: 10),
  );

  @override
  Widget build(BuildContext context) {
    final k = kase;
    final wait = notYet();
    if (wait != null || k == null) {
      return DetailScaffold(title: AbCopy.fileTitle, sections: [wait ?? const Txt.sub(AbCopy.noneAsked, muted: true)]);
    }
    return DetailScaffold(
      title: AbCopy.fileTitle,
      hero: const Txt.sub(AbCopy.fileLine, muted: true),
      sections: [
        if (k.files.isEmpty) const Txt.sub(AbCopy.fileNone, muted: true),
        for (final f in k.files)
          ListRow(
            leading: const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.report),
            title: f.name,
            subtitle: [
              if (f.addedAt != null) 'Added ${abDay(f.addedAt!.toLocal())}',
              f.sharedWith.isEmpty ? AbCopy.onlyYou : 'With ${f.sharedWith.join(', ')}',
            ].join(' · '),
            onTap: () => unawaited(_file(f)),
          ),
        ListRow(
          title: AbCopy.whoLooked,
          subtitle: k.looks.isEmpty ? AbCopy.noLooks : '${k.looks.length} ${k.looks.length == 1 ? 'look' : 'looks'}',
          onTap: () => unawaited(_looks(k)),
        ),
        offlineLine(),
      ],
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _refusal(context, _bad),
          if (k.openRequests.isEmpty && k.files.isNotEmpty)
            dock2(
              AbCopy.askHospitals,
              () => to(context, 'AB4-send'),
              AbCopy.addFile,
              k.open ? () => unawaited(_add(k)) : null,
            )
          else
            dock(AbCopy.addFile, k.open ? () => unawaited(_add(k)) : null, busy: _busy),
        ],
      ),
    );
  }
}

String _clock(DateTime t) {
  final l = t.toLocal();
  return istClock('${l.hour}:${l.minute}');
}

// ------------------------------------------------------------------------------------------------------- AB4-send

/// Send your case to the hospitals you pick, with only the files you tick.
class LiveSendCase extends StatefulWidget {
  const LiveSendCase({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveSendCase> createState() => _LiveSendCaseState();
}

class _LiveSendCaseState extends State<LiveSendCase> with _AbReads {
  final _orgs = <String>{};
  final _files = <String>{};
  String? _bad;
  bool _busy = false;
  String? _listFailed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample), repeat: false);
    unawaited(_hospitals());
  }

  Future<void> _hospitals() async {
    final id = o.kept?.kase?.id ?? (await o.service.mine()).value?.kase?.id;
    if (id == null || !mounted) return;
    final r = await o.service.hospitals(id);
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) o.hospitals = got;
      _listFailed = r.ok ? null : r.word;
    });
  }

  Future<void> _send(AbCase k) async {
    if (_busy) return;
    if (_orgs.isEmpty) return setState(() => _bad = AbCopy.pickHospital);
    setState(() {
      _busy = true;
      _bad = null;
    });
    final w = await change(() => o.service.send(k.id, [..._orgs], [..._files]));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = w;
    });
    if (w == null) to(context, 'AB7');
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final k = kase;
    final wait = notYet();
    if (wait != null || k == null) {
      return DetailScaffold(title: AbCopy.sendTitle, sections: [wait ?? const Txt.sub(AbCopy.noneAsked, muted: true)]);
    }
    if (!k.canSend) {
      return DetailScaffold(
        title: AbCopy.sendTitle,
        hero: const Txt.sub(AbCopy.travelLine, muted: true),
        sections: [ListRow(title: AbCopy.travelFirst, subtitle: AbCopy.passport, onTap: () => to(context, 'AB3'))],
      );
    }
    final list = o.hospitals;
    final room = 3 - k.openRequests.length;
    Widget group(String label, List<AbHospital> hs) => Section(
      label,
      child: ListCard(
        children: [
          for (final h in hs)
            ListRow(
              title: h.name,
              subtitle: [
                h.city ?? '',
                AbroadWords.accreditedAs(h.accreditations),
                AbCopy.replies(h.replyHours),
              ].join(' · '),
              chevron: false,
              trailing: h.asked
                  ? const StatePill(AbCopy.asked, tone: Tone.waiting)
                  : (_orgs.contains(h.orgId) ? const RisoIcon(RisoGlyph.check, size: 22) : null),
              onTap: h.asked
                  ? null
                  : () => setState(() {
                      _bad = null;
                      if (_orgs.contains(h.orgId)) {
                        _orgs.remove(h.orgId);
                      } else if (_orgs.length < room) {
                        _orgs.add(h.orgId);
                      } else {
                        _bad = AbroadWords.refusal('too_many');
                      }
                    }),
            ),
        ],
      ),
    );
    final first = [
      for (final h in list ?? const <AbHospital>[])
        if (h.first) h,
    ];
    final rest = [
      for (final h in list ?? const <AbHospital>[])
        if (!h.first) h,
    ];
    return DetailScaffold(
      title: AbCopy.sendTitle,
      hero: const Txt.sub(AbCopy.sendLine, muted: true),
      sections: [
        if (list == null)
          _listFailed == null
              ? const Skeleton(child: SkeletonBlock(height: 160))
              : Stacked([
                  const Txt.sub(AbCopy.neverRead, muted: true),
                  CapsuleButton(
                    label: AbCopy.tryAgain,
                    tone: CapsuleTone.white,
                    onPressed: () => unawaited(_hospitals()),
                  ),
                ], gap: 10)
        else if (list.isEmpty)
          const Txt.sub(AbCopy.noHospitals, muted: true)
        else ...[
          if (first.isNotEmpty) group(k.cities.isEmpty ? AbCopy.inMetros : AbCopy.inYourCities, first),
          if (rest.isNotEmpty) group(AbCopy.inOther, rest),
        ],
        if (k.files.isNotEmpty)
          Section(
            AbCopy.filesGo,
            child: Stacked([
              Txt.caption(AbCopy.filesGoLine, color: c.muted),
              ListCard(
                children: [
                  for (final f in k.files)
                    ToggleRow(
                      f.name,
                      on: _files.contains(f.id),
                      onChanged: (v) => setState(() => v ? _files.add(f.id) : _files.remove(f.id)),
                    ),
                ],
              ),
            ], gap: 8),
          ),
        Txt.caption(AbCopy.whatGoes, color: c.muted),
      ],
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _refusal(context, _bad),
          dock(AbCopy.sendTo(math.max(_orgs.length, 1)), _orgs.isEmpty ? null : () => unawaited(_send(k)), busy: _busy),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB5

/// AB5: your case manager. A named person, never medical advice; crisis words get the local numbers first.
class LiveCaseManager extends StatefulWidget {
  const LiveCaseManager({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveCaseManager> createState() => _LiveCaseManagerState();
}

class _LiveCaseManagerState extends State<LiveCaseManager> with _AbReads {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  String? _bad;
  bool _sending = false;
  String? _crisis;
  bool _seen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Future<void> read() async {
    await super.read();
    final k = kase;
    if (!mounted || k == null) return;
    if (!_seen && k.unread > 0) {
      _seen = true;
      await o.service.seen(k.id);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send(AbCase k) async {
    final w = _text.text.trim();
    if (w.isEmpty || _sending) return;
    if (screenText(w) != null && _crisis != w) return setState(() => _crisis = w);
    setState(() {
      _sending = true;
      _bad = null;
    });
    final r = await change(() => o.service.say(k.id, w));
    if (!mounted) return;
    setState(() {
      _sending = false;
      _bad = r == null ? null : (r == AbroadWords.refusal('too_many') ? 'That’s 30 messages today. More tomorrow.' : r);
      if (r == null) {
        _text.clear();
        _crisis = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final k = kase;
    final m = k?.manager;
    final where = home?.home;
    final wait = notYet();
    final header = Container(
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 12),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: Row(
        children: [
          BackCircle(onPressed: () => back(context)),
          const SizedBox(width: 12),
          if (m != null) ...[Initial(m.name, kind: PorcelainKind.fam, size: 36), const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m == null ? 'Your case manager' : '${m.name}, your case manager',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PorcelainText.row.copyWith(color: c.ink),
                ),
                Text(
                  m == null ? AbCopy.managerLine : AbCopy.managerHours(m),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PorcelainText.caption.copyWith(color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final bottom = math.max(mq.viewInsets.bottom, mq.padding.bottom) + 14;
    Widget body;
    if (wait != null || k == null) {
      body = Padding(
        padding: const EdgeInsets.all(PorcelainSpace.s5),
        child: wait ?? const Txt.sub(AbCopy.noneAsked, muted: true),
      );
    } else if (_crisis case final words?) {
      final screened = screenText(words);
      body = ListView(
        padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 20, PorcelainSpace.s5, 16),
        children: [
          Semantics(liveRegion: true, child: const Txt.row(AbCopy.crisisFirst)),
          const SizedBox(height: 14),
          if (where != null && where != 'IN') ...[
            LocalHelp(country: where, where: countryIn(where)),
            const SizedBox(height: 12),
          ],
          const LocalHelp(country: 'IN', where: 'India'),
          const SizedBox(height: 12),
          if (screened != null) Txt.sub(screened.reply, muted: true),
          const SizedBox(height: 14),
          CapsuleButton(
            label: AbCopy.sendAnyway,
            tone: CapsuleTone.white,
            expand: true,
            busy: _sending,
            onPressed: () => unawaited(_send(k)),
          ),
        ],
      );
    } else {
      body = ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 16, PorcelainSpace.s5, 16),
        children: [
          if (where != null) ...[LocalHelp(country: where, where: countryIn(where)), const SizedBox(height: 12)],
          if (m == null) Txt.sub(AbCopy.noManager, muted: true),
          if (k.messages.isEmpty && m != null) Txt.sub(AbCopy.noMessages, muted: true, center: true),
          for (final x in k.messages)
            Bubble(
              x.words,
              mine: !x.fromManager,
              who: x.fromManager ? m?.name ?? 'Your case manager' : null,
              time: '${abDay(x.at.toLocal())}, ${_clock(x.at)}',
            ),
        ],
      );
    }
    return PorcelainPage(
      body: Column(
        children: [
          header,
          Expanded(child: body),
          if (k != null && _crisis == null)
            Padding(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 6, PorcelainSpace.s5, bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _refusal(context, _bad),
                  Row(
                    children: [
                      Expanded(
                        child: PzInput(controller: _text, hint: AbCopy.writeHint, onChanged: (_) {}),
                      ),
                      const SizedBox(width: 8),
                      Pressable(
                        onTap: _sending ? null : () => unawaited(_send(k)),
                        semanticLabel: AbCopy.send,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: _sending
                              ? BreathingDots(color: c.inkOn)
                              : RisoIcon(RisoGlyph.forward, size: 20, color: c.inkOn, printed: false),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB7

/// AB7: the quotes, in the order they arrived; both fees on each; never ranked by price or by who pays.
class LiveQuotes extends StatefulWidget {
  const LiveQuotes({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveQuotes> createState() => _LiveQuotesState();
}

class _LiveQuotesState extends State<LiveQuotes> with _AbReads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final k = kase;
    final wait = notYet();
    if (wait != null || k == null) {
      return DetailScaffold(
        title: AbCopy.quotesTitle,
        sections: [wait ?? const Txt.sub(AbCopy.noneAsked, muted: true)],
      );
    }
    final open = k.openRequests;
    // the order they arrived: quoted ones by when their quote came, then those still to reply, by when they were asked
    final quoted = [
      for (final r in open)
        if (r.current != null) r,
    ]..sort((a, b) => (a.current!.sentAt ?? now).compareTo(b.current!.sentAt ?? now));
    final waiting = [
      for (final r in open)
        if (r.current == null) r,
    ];
    final closed = [
      for (final r in k.requests)
        if (!r.status.open) r,
    ];
    return DetailScaffold(
      title: AbCopy.quotesTitle,
      hero: const Txt.sub(AbroadWords.order, muted: true),
      sections: [
        if (k.requests.isEmpty) ...[
          const Txt.sub(AbCopy.noneAsked, muted: true),
          const SizedBox(height: 12),
          CapsuleButton(label: AbCopy.askHospitals, onPressed: () => to(context, 'AB4-send')),
        ],
        for (final r in quoted)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PorcelainCard(
              onTap: () {
                o.quoteOpen = r.current!.id;
                to(context, 'AB7-one');
              },
              child: Stacked([
                Row(
                  children: [
                    Expanded(child: Txt.title(r.hospital)),
                    if (r.status == AbAsk.chosen) const StatePill(AbCopy.chosenThis, tone: Tone.done),
                  ],
                ),
                Txt.sub(
                  '${r.current!.doctorName} · ${[?r.city, AbroadWords.accreditedAs(r.accreditations)].join(' · ')}',
                  muted: true,
                ),
                AbSum(
                  AbCopy.package,
                  r.current!.packagePaise,
                  home: atYourRate(r.current!.packagePaise, k.rate, k.homeCurrency),
                ),
                Txt.caption('${AbCopy.firstDay}: ${abDay(r.current!.firstDay)} · ${AbCopy.stayLine(r.current!)}'),
                if (r.current!.caseFeePaise case final fee?) Txt.caption(AbroadWords.caseFee(fee)),
                if (r.current!.hospitalShare case final share?)
                  Txt.caption(AbroadWords.share(share, r.current!.sharePaise ?? 0)),
                if (r.newer != null) Txt.caption(AbCopy.newerOne, color: c.muted),
                if (r.current!.expired(now)) Txt.caption(AbCopy.expired, color: c.muted),
              ], gap: 4),
            ),
          ),
        if (waiting.isNotEmpty)
          Section(
            'Still to reply',
            child: ListCard(
              children: [
                for (final r in waiting)
                  ListRow(
                    title: r.hospital,
                    subtitle: r.late(now) ? AbCopy.late : (r.dueAt == null ? AbCopy.asked : AbCopy.dueBy(r.dueAt!)),
                    chevron: false,
                  ),
              ],
            ),
          ),
        if (closed.isNotEmpty)
          Section(
            AbCopy.notOnCase,
            child: ListCard(
              children: [
                for (final r in closed)
                  ListRow(
                    title: r.hospital,
                    subtitle: r.status == AbAsk.declined ? AbCopy.declined(r.declinedWords) : AbroadWords.ask(r.status),
                    chevron: false,
                  ),
              ],
            ),
          ),
        if (o.sampleFees) Txt.caption(AbCopy.sample, color: c.muted),
        offlineLine(),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------- AB7-one

/// One quote, as the hospital wrote it, on paper: every date, time and line, both fees, the whole trip.
class LiveQuotePaper extends StatefulWidget {
  const LiveQuotePaper({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveQuotePaper> createState() => _LiveQuotePaperState();
}

class _LiveQuotePaperState extends State<LiveQuotePaper> with _AbReads {
  String? _bad;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  Future<void> _choose(AbQuote q) async {
    if (!await _ask(context, AbCopy.chooseAsk, AbCopy.chooseLine, AbCopy.chooseThis) || !mounted) return;
    setState(() => _busy = true);
    final w = await change(() => o.service.choose(q.id));
    if (mounted) {
      setState(() {
        _busy = false;
        _bad = w;
      });
    }
  }

  Future<void> _pdf(AbQuote q, AbRequest r, AbCase k) async {
    final world = LiveWorld.read(context);
    if (world == null) return;
    final w = await world.save(
      SharePdf(
        quoteDoc(q, r, kase: k, forName: world.me.full.isEmpty ? null : world.me.full, sampleFees: o.sampleFees),
      ),
    );
    if (mounted && w != null) setState(() => _bad = w);
  }

  Future<void> _withdraw(AbRequest r) async {
    if (!await _ask(context, AbCopy.withdrawAsk, AbCopy.withdrawLine, AbCopy.withdraw) || !mounted) return;
    final w = await change(() => o.service.withdraw(r.id));
    if (!mounted) return;
    setState(() => _bad = w);
    if (w == null) back(context);
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final k = kase;
    final wait = notYet();
    final q = k?.quote(o.quoteOpen ?? '');
    final r = q == null ? null : k!.requestOf(q.id);
    if (wait != null || k == null || q == null || r == null) {
      return DetailScaffold(
        title: 'A quote',
        sections: [wait ?? const Txt.sub('This quote isn’t here any more.', muted: true)],
      );
    }
    final agreed = k.agreedPlan != null;
    final mayChoose = q.status == AbQuoteStatus.sent && !agreed && r.status.open && !q.expired(now);
    return DetailScaffold(
      title: r.hospital,
      hero: Txt.sub(
        '${[?r.city, AbroadWords.accreditedAs(r.accreditations)].join(' · ')} · ${AbCopy.version(q)}',
        muted: true,
      ),
      sections: [
        QuotePaper(quote: q, hospital: r.hospital, kase: k, sampleFees: o.sampleFees),
        const SizedBox(height: 12),
        if (r.newer case final n?)
          ListRow(title: AbCopy.newerOne, subtitle: AbCopy.version(n), onTap: () => setState(() => o.quoteOpen = n.id)),
        if (q.status == AbQuoteStatus.superseded)
          ListRow(
            title: 'An older version',
            subtitle: 'Read the newest',
            onTap: () => setState(() => o.quoteOpen = r.current?.id ?? q.id),
          ),
        if (r.status.open && !agreed)
          CapsuleButton(label: AbCopy.withdraw, tone: CapsuleTone.white, onPressed: () => unawaited(_withdraw(r))),
        const SizedBox(height: 8),
        CapsuleButton(label: PaperWords.shareAsPdf, tone: CapsuleTone.white, onPressed: () => unawaited(_pdf(q, r, k))),
        const SizedBox(height: 8),
        CapsuleButton(
          label: AbCopy.shareText,
          tone: CapsuleTone.white,
          onPressed: () => unawaited(LiveWorld.read(context)?.save(ShareText(quoteText(q, r.hospital)))),
        ),
      ],
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _refusal(context, _bad),
          if (q.status == AbQuoteStatus.chosen)
            dock(AbCopy.planTitle, () => to(context, 'AB8'))
          else
            dock(AbCopy.chooseThis, mayChoose ? () => unawaited(_choose(q)) : null, busy: _busy),
        ],
      ),
    );
  }
}

/// A quote as plain text, for the phone's share sheet: the hospital's words and numbers, nothing of ours added.
String quoteText(AbQuote q, String hospital) => [
  '$hospital · quote ${q.version}',
  '${q.doctorName} (${q.doctorReg})',
  ?q.packageWords,
  '${AbCopy.firstDay}: ${abDay(q.firstDay)}, ${istClock(q.firstTime)} India time',
  AbCopy.stayLine(q),
  for (final l in q.lines) '${l.included ? '' : 'Not included: '}${l.what}: ${rupees(l.paise)}',
  '${AbCopy.package}: ${rupees(q.packagePaise)}',
  '${AbCopy.notIncludedHead}: ${q.notIncluded}',
  '${AbCopy.ifComplication}: ${q.complicationRule}',
  if (q.caseFeePaise case final f?) AbroadWords.caseFee(f),
  if (q.hospitalShare case final s?) AbroadWords.share(s, q.sharePaise ?? 0),
  '${AbCopy.validUntil}: ${abDay(q.validUntil)}',
].join('\n');

/// The quote as a PDF made on the phone: the hospital's own words and numbers, every line as written, both of our fees
/// and the whole trip, exactly as [QuotePaper] shows them (AB-PDF-01). Only the footer is ours.
PaperDoc quoteDoc(
  AbQuote q,
  AbRequest r, {
  AbCase? kase,
  String? forName,
  bool sampleFees = false,
  DateTime? now,
  Duration? phoneOffset,
}) {
  final made = now ?? clock.now();
  final k = kase;
  String? home(int paise) => k == null ? null : atYourRate(paise, k.rate, k.homeCurrency);
  final yours = yourClock(q.firstDay, q.firstTime, phoneOffset: phoneOffset);
  final whole = q.packagePaise + (q.caseFeePaise ?? 0) + (k?.tripPaise ?? 0);
  final older = q.status == AbQuoteStatus.superseded || r.newer != null && r.newer!.id != q.id;
  return PaperDoc(
    kind: 'Quote ${q.version}',
    tone: PaperTone.hospital,
    issuer: r.hospital,
    issuerLines: [?r.city, AbroadWords.accreditedAs(r.accreditations)],
    reference: AbCopy.version(q),
    about: [
      if (forName != null && forName.trim().isNotEmpty) ('For', forName.trim()),
      if (k != null) ('Treatment', k.treatment.label),
      ('Their doctor', '${q.doctorName} · ${q.doctorReg}'),
      (AbCopy.validUntil, abDay(q.validUntil)),
    ],
    stamp: older
        ? 'An older version of this quote. A newer one came; read that one.'
        : (q.expired(made) ? AbCopy.expired : null),
    blocks: [
      if (q.packageWords case final w?) PaperText(w),
      const PaperHeading(AbCopy.firstDay),
      PaperText('${abDay(q.firstDay)}, ${istClock(q.firstTime)} India time', strong: true),
      ?yours == null ? null : PaperText(yours, muted: true),
      const PaperHeading(AbCopy.stay),
      PaperText(AbCopy.stayLine(q)),
      if (q.implant case final i?) ...[const PaperHeading(AbCopy.implantHead), PaperText(i)],
      const PaperHeading(AbCopy.package),
      for (final l in q.lines)
        if (l.included) PaperSum(l.what, rupees(l.paise)),
      PaperSum(AbCopy.package, rupees(q.packagePaise), strong: true, also: home(q.packagePaise)),
      const PaperHeading(AbCopy.notIncludedHead),
      for (final l in q.lines)
        if (!l.included) PaperSum(l.what, rupees(l.paise), note: 'Only if needed; never added in'),
      PaperText(q.notIncluded),
      const PaperHeading(AbCopy.ifComplication),
      PaperText(q.complicationRule),
      if (q.caseFeePaise != null || q.hospitalShare != null) ...[
        const PaperHeading(AbCopy.ourFees),
        if (q.caseFeePaise case final f?) PaperText(AbroadWords.caseFee(f)),
        if (q.hospitalShare case final sh?) PaperText(AbroadWords.share(sh, q.sharePaise ?? 0)),
        if (sampleFees) const PaperText(AbCopy.sample, muted: true),
      ],
      if (k != null) ...[
        const PaperHeading(AbCopy.wholeTrip),
        const PaperText(AbCopy.wholeLine, muted: true),
        PaperSum(AbCopy.package, rupees(q.packagePaise)),
        if (q.caseFeePaise case final f?) PaperSum('Our case manager fee', rupees(f)),
        for (final t in k.trip)
          PaperSum(
            t.what.label,
            rupees(t.paise),
            note: [
              if (t.words.trim().isNotEmpty && t.words.trim() != t.what.label) t.words.trim(),
              t.byManager ? AbCopy.byManager : AbCopy.byYou,
            ].join(' · '),
          ),
        PaperSum(AbCopy.wholeTrip, rupees(whole), strong: true, also: home(whole)),
      ],
    ],
    sign: PaperSign(
      label: 'Written by the hospital',
      name: q.doctorName,
      lines: ['Registration ${q.doctorReg}', r.hospital],
      at: q.sentAt == null ? null : 'Sent ${paperWhen(q.sentAt!)} India time',
    ),
    small: const [AbCopy.written, AbroadWords.order, AbroadWords.never],
    madeAt: made,
    fileName: paperFileName(['quote ${q.version}', r.hospital], made),
    title: 'Quote ${q.version} from ${r.hospital}',
  );
}

/// The quote as a finished paper: a letterhead, the doctor, the dates and times, every line, both fees, the whole trip.
class QuotePaper extends StatelessWidget {
  const QuotePaper({super.key, required this.quote, required this.hospital, this.kase, this.sampleFees = false});
  final AbQuote quote;
  final String hospital;
  final AbCase? kase;
  final bool sampleFees;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final q = quote;
    final k = kase;
    String? home(int paise) => k == null ? null : atYourRate(paise, k.rate, k.homeCurrency);
    final yours = yourClock(q.firstDay, q.firstTime);
    final included = [
      for (final l in q.lines)
        if (l.included) l,
    ];
    final extra = [
      for (final l in q.lines)
        if (!l.included) l,
    ];
    final whole = q.packagePaise + (q.caseFeePaise ?? 0) + (k?.tripPaise ?? 0);
    Widget head(String s) => Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Txt.caption(s.toUpperCase(), color: c.muted),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.hero),
        boxShadow: p.shadows.floatCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Txt.title(hospital),
                    Txt.caption('${q.doctorName} · ${q.doctorReg}', color: c.muted),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              KindPill(label: 'Quote ${q.version}', palette: PorcelainKind.visit.palette(c)),
            ],
          ),
          Container(margin: const EdgeInsets.symmetric(vertical: 12), height: 1, color: c.hairline),
          if (q.packageWords case final w?) Txt.sub(w),
          head(AbCopy.firstDay),
          Txt.row('${abDay(q.firstDay)}, ${istClock(q.firstTime)} India time'),
          if (yours != null) Txt.caption(yours, color: c.muted),
          head(AbCopy.stay),
          Txt.sub(AbCopy.stayLine(q)),
          if (q.implant case final i?) ...[head(AbCopy.implantHead), Txt.sub(i)],
          head(AbCopy.package),
          for (final l in included) AbSum(l.what, l.paise),
          Container(margin: const EdgeInsets.symmetric(vertical: 4), height: 1, color: c.hairline),
          AbSum(AbCopy.package, q.packagePaise, strong: true, home: home(q.packagePaise)),
          head(AbCopy.notIncludedHead),
          for (final l in extra) AbSum(l.what, l.paise, covers: 'Only if needed; never added in'),
          Txt.sub(q.notIncluded),
          head(AbCopy.ifComplication),
          Txt.sub(q.complicationRule),
          head(AbCopy.validUntil),
          Txt.sub(abDay(q.validUntil)),
          if (q.caseFeePaise != null || q.hospitalShare != null) ...[
            head(AbCopy.ourFees),
            if (q.caseFeePaise case final f?) Txt.sub(AbroadWords.caseFee(f)),
            if (q.hospitalShare case final s?) ...[
              const SizedBox(height: 4),
              Txt.sub(AbroadWords.share(s, q.sharePaise ?? 0)),
            ],
            if (sampleFees) Txt.caption(AbCopy.sample, color: c.muted),
          ],
          if (k != null) ...[
            head(AbCopy.wholeTrip),
            Txt.caption(AbCopy.wholeLine, color: c.muted),
            AbSum(AbCopy.package, q.packagePaise),
            if (q.caseFeePaise case final f?) AbSum('Our case manager fee', f),
            for (final t in k.trip) AbSum(t.what.label, t.paise, covers: t.byManager ? AbCopy.byManager : AbCopy.byYou),
            AbSum(AbCopy.wholeTrip, whole, strong: true, home: home(whole)),
          ],
          const SizedBox(height: 10),
          Txt.caption(AbCopy.written, color: c.muted),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB8

/// AB8: the plan as the hospital signed it, what differs from the quote, and your yes or no.
class LivePlan extends StatefulWidget {
  const LivePlan({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LivePlan> createState() => _LivePlanState();
}

class _LivePlanState extends State<LivePlan> with _AbReads {
  String? _bad;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample));
  }

  Future<void> _answer(AbPlan p, bool yes) async {
    if (!await _ask(
          context,
          yes ? AbCopy.yesAsk : AbCopy.noAsk,
          yes ? AbCopy.yesLine : AbCopy.noLine,
          yes ? AbCopy.yes : AbCopy.no,
        ) ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    final w = await change(() => o.service.answerPlan(p.id, yes: yes));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = w;
    });
    if (w == null && yes) to(context, 'AB11');
  }

  static List<String> _differs(AbPlan p, AbQuote? q) {
    if (q == null) return const [];
    return [
      if (p.firstDay != q.firstDay || p.firstTime != q.firstTime)
        'Your first day is ${abDay(p.firstDay)}, ${istClock(p.firstTime)}, not ${abDay(q.firstDay)}, ${istClock(q.firstTime)}.',
      if (p.nightsHospital != q.nightsHospital)
        '${AbroadWords.nights(p.nightsHospital)} in hospital, not ${q.nightsHospital}.',
      if (p.nightsCity != q.nightsCity) '${AbroadWords.nights(p.nightsCity)} in the city, not ${q.nightsCity}.',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final k = kase;
    final wait = notYet();
    final p = k?.plan;
    if (wait != null || k == null || p == null) {
      return DetailScaffold(title: AbCopy.planTitle, sections: [wait ?? const Txt.sub(AbCopy.noPlan, muted: true)]);
    }
    final r = k.requestOf(p.quoteId);
    final q = k.quote(p.quoteId);
    final diffs = _differs(p, q);
    final later = PorcelainKind.later.palette(c);
    return DetailScaffold(
      title: AbCopy.planTitle,
      hero: Txt.sub(AbCopy.signedBy(r?.hospital ?? 'the hospital', p), muted: true),
      sections: [
        PorcelainCard(
          child: Stacked([
            Txt.sub(p.words),
            Txt.caption(
              '${AbCopy.firstDay}: ${abDay(p.firstDay)}, ${istClock(p.firstTime)} India time',
              color: c.muted,
            ),
            Txt.caption(
              '${AbroadWords.nights(p.nightsHospital)} in hospital · ${AbroadWords.nights(p.nightsCity)} in the city · '
              'home from ${abDay(p.lastDay)}',
              color: c.muted,
            ),
          ], gap: 6),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: later.fill, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
          child: Stacked([
            Txt.caption(AbCopy.differs.toUpperCase(), color: later.deep),
            if (diffs.isEmpty) Txt.sub(AbCopy.sameAsQuote, color: later.deep),
            for (final d in diffs) Txt.sub(d, color: later.deep),
          ], gap: 4),
        ),
        const SizedBox(height: 12),
        ListRow(title: AbCopy.mayChange, subtitle: p.mayChange, chevron: false),
        if (p.answer == 'no') Txt.sub(AbCopy.saidNo(p), muted: true),
        if (p.answer == 'yes')
          ListRow(title: AbCopy.passTitle, subtitle: p.code ?? '', onTap: () => to(context, 'AB11')),
      ],
      action: p.waiting
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _refusal(context, _bad),
                dock2(
                  AbCopy.yes,
                  _busy ? null : () => unawaited(_answer(p, true)),
                  AbCopy.no,
                  _busy ? null : () => unawaited(_answer(p, false)),
                ),
              ],
            )
          : null,
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- AB11

/// AB11: your care pass. The code the hospital's desk types, the dates, the doctor, the package and the whole trip.
class LiveCarePass extends StatefulWidget {
  const LiveCarePass({super.key, this.sample});
  final LiveAbroad? sample;

  @override
  State<LiveCarePass> createState() => _LiveCarePassState();
}

class _LiveCarePassState extends State<LiveCarePass> with _AbReads {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_abOf(context, widget.sample), repeat: false);
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final k = kase;
    final wait = notYet();
    final plan = k?.agreedPlan;
    if (wait != null || k == null || plan == null || plan.code == null) {
      return DetailScaffold(title: AbCopy.passTitle, sections: [wait ?? const Txt.sub(AbCopy.passNone, muted: true)]);
    }
    final r = k.requestOf(plan.quoteId);
    final q = k.quote(plan.quoteId);
    final me = LiveWorld.maybeOf(context)?.me.first ?? 'Maya';
    final whole = (q?.packagePaise ?? 0) + (q?.caseFeePaise ?? 0) + k.tripPaise;
    final code = plan.code!;
    final dates = '${abDay(plan.firstDay)} to ${abDay(plan.lastDay)}';
    return DetailScaffold(
      title: AbCopy.passTitle,
      sections: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(PorcelainRadius.hero),
            boxShadow: p.shadows.floatCard,
          ),
          child: Stacked([
            Txt.caption('${me.toUpperCase()} · $dates'.toUpperCase(), color: c.muted),
            Txt.title([r?.hospital ?? '', ?r?.city].join(', ')),
            Txt.sub(
              '${plan.signedName} · the plan signed ${plan.signedAt == null ? '' : abDay(plan.signedAt!.toLocal())}',
            ),
            Txt.caption('${AbCopy.firstDay}: ${istClock(plan.firstTime)} India time', color: c.muted),
            if (q != null)
              AbSum(AbCopy.package, q.packagePaise, home: atYourRate(q.packagePaise, k.rate, k.homeCurrency)),
            AbSum(AbCopy.wholeTrip, whole, strong: true, home: atYourRate(whole, k.rate, k.homeCurrency)),
            Txt.caption(AbCopy.changesOnly, color: c.muted),
            const SizedBox(height: 6),
            Center(
              child: Semantics(
                label: 'Your code: ${code.split('').join(' ')}',
                excludeSemantics: true,
                child: Text(
                  '${code.substring(0, 3)} · ${code.substring(3)}',
                  style: PorcelainText.display.copyWith(letterSpacing: 3, color: c.ink),
                ),
              ),
            ),
            Txt.caption(AbCopy.showCode, color: c.muted, center: true),
          ], gap: 8),
        ),
      ],
      action: dock(
        AbCopy.shareDates,
        () => unawaited(
          LiveWorld.read(context)?.save(
            ShareText(
              'I’m at ${r?.hospital ?? 'the hospital'}${r?.city == null ? '' : ', '
                        '${r!.city}'} from $dates.',
            ),
          ),
        ),
      ),
    );
  }
}
