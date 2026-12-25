// Location permission (LP; plan/deep/01-getting-in.md LP, Porcelain 6a). Asked in a sheet the first time Find care
// needs it. The idea is the picture: on a small map card your exact spot drops in as a dot, then melts into a soft
// lilac square of about 1 km, "Your area", while an ink chip says the exact spot stays on this phone. Only that square
// leaves the phone (to fetch places); how far each place is gets worked out on the phone. Allowed, the square takes the
// area's name and the places near it pop in. Rather not: type an area or a PIN code, and no location is used at all.
// Turned off: never asked again on our own; type an area, or Settings. Your exact spot is asked for only in its own
// sheet, each time: at a visit (one check near the place, to check you in; the desk code instead) and in SOS (only to
// the people you tell, until you're safe; calling 112 never waits for it).
//
// In the real app (a LiveWorld with booking) LP comes before the phone's own ask when someone sorts places by nearest:
// Allow asks the phone once, and where you are is never sent (find_places takes no location; distances are worked out
// here). Typed instead, the areas are the places' own cities and PIN codes, and no location is used. Refused or off:
// Type an area, or the phone's Settings. Nothing behind the sheet is a sample place.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration, InputBorder;

import '../../features/about_you/helpline.dart';
import '../../features/book/book.dart' show Place;
import '../kit.dart';

/// Which moment the atlas opens on.
enum LpAt { ask, near, area, off, exact, sos }

abstract final class LpWords {
  static const askTitle = 'Your area, not your exact spot';
  static const askLine =
      'To show places near you, we use about 1 km round you. Distances are worked out on this phone.';
  static const later = 'Your exact spot only at a visit or in SOS, and we ask each time.';
  static const allow = 'Allow';
  static const typeInstead = 'Type an area instead';

  static const yourArea = 'Your area';
  static const staysHere = 'Exact spot stays on this phone';
  static const noLocation = 'No location used';

  static String nearTitle(String area) => 'Places near $area';
  static const nearPhone = '4 places within 5 km. Your exact spot stayed on this phone.';
  static String nearTyped(String area) => '4 places within 5 km of the middle of $area. No location used.';
  static String aboutArea(String area) => '$area · about 1 km';
  static const showNearMe = 'Show places near me';
  static String showNear(String area) => 'Show places near $area';
  static const another = 'Use another area';

  static const areaTitle = 'Which area?';
  static const areaHint = 'Area or PIN code';
  static const areaLine = 'No location needed. Distances are from the middle of the area.';
  static String noMatch(String typed) => RegExp(r'^\d+$').hasMatch(typed)
      ? 'We don’t know the PIN $typed yet. Try the area’s name.'
      : 'No area called “$typed” yet. Try a nearby one, or its PIN code.';

  static const offTitle = 'Location is off for ApneDoctors';
  static const offLine = 'That’s okay. Type an area and we’ll show places there.';
  static const offHow = 'To turn it on: Settings, Apps, ApneDoctors, Location.';
  static const typeArea = 'Type an area';
  static const openSettings = 'Open Settings';

  static const exactTitle = 'Your exact spot, for this visit';
  static const exactLine =
      'When you’re within about 150 m of Shalby, we check you in. One check today, nothing after '
      'you’re seen.';
  static const ring = 'About 150 m';
  static const place = 'Shalby';
  static const allowVisit = 'Allow for this visit';
  static const deskCode = 'Use the desk code instead';

  static const sosTitle = 'Send Mumma your exact spot?';
  static const sosLine = 'Only to the people you tell, and only until you say you’re safe.';
  static const sos112 = 'Calling 112 never waits for this.';
  static const call112 = 'Call 112';
  static const toMumma = 'To Mumma';
  static const allowSend = 'Allow and send';
  static const sendWithout = 'Send without it';

  // the real app: location only sorts places, and nothing about where you are is sent
  static const liveAskLine =
      'To sort places by how far they are, this phone reads roughly where you are. It isn’t sent: distances are '
      'worked out here.';
  static const liveLater = 'Your exact spot only in SOS, when you tap, and we ask each time.';
  static const liveAreaLine = 'No location needed. The places there, by their PIN code.';
  static const reading = 'Reading the areas places are in…';
  static const noAreas = 'No places on ApneDoctors yet, so there’s no area to pick.';
  static const cantRead = 'Can’t reach ApneDoctors. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const noSettings = 'Your phone didn’t open its settings. Settings, Apps, ApneDoctors, Location.';
}

/// The square of about 1 km a spot falls in: all that leaves the phone to fetch places (LP-01). Two decimal places of
/// a degree are about 1.1 km north to south (a little less east to west in India); the square's middle is sent, never
/// the spot, and every spot in the square sends the same middle.
({double lat, double lng}) lpSquare(double lat, double lng) {
  double mid(double v) => double.parse((((v * 100).floorToDouble() + .5) / 100).toStringAsFixed(3));
  return (lat: mid(lat), lng: mid(lng));
}

/// An area people can type (the sample world's city), with its PIN code.
class LpArea {
  const LpArea(this.name, this.pin);
  final String name;
  final String pin;
}

const lpAreas = [
  LpArea('Navrangpura', '380009'),
  LpArea('Satellite', '380015'),
  LpArea('Vastrapur', '380015'),
  LpArea('Bodakdev', '380054'),
  LpArea('Thaltej', '380059'),
  LpArea('Maninagar', '380008'),
  LpArea('Paldi', '380007'),
];

/// Areas for what's typed (LP-03): any case and spacing; a name's start first, then anywhere in it; digits match a PIN
/// code from its start. Nothing typed: the first few. [areas] are the sample world's, or in the real app the places'
/// own cities and PIN codes.
List<LpArea> lpFind(String typed, [List<LpArea> areas = lpAreas]) {
  final q = typed.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (q.isEmpty) return areas.take(4).toList();
  if (RegExp(r'^\d+$').hasMatch(q)) {
    return [
      for (final a in areas)
        if (a.pin.startsWith(q)) a,
    ].take(5).toList();
  }
  final starts = [
    for (final a in areas)
      if (a.name.toLowerCase().startsWith(q)) a,
  ];
  final within = [
    for (final a in areas)
      if (!starts.contains(a) && a.name.toLowerCase().contains(q)) a,
  ];
  return [...starts, ...within].take(5).toList();
}

/// The areas the real app offers: each place's city and PIN code, once, by name then PIN; never an area with nothing.
List<LpArea> lpAreasOf(List<Place> places) {
  final seen = <String>{};
  final out = <LpArea>[
    for (final p in places)
      if (p.info.city.trim().isNotEmpty &&
          p.info.pincode.trim().isNotEmpty &&
          seen.add('${p.info.city}|${p.info.pincode}'))
        LpArea(p.info.city.trim(), p.info.pincode.trim()),
  ];
  return out..sort((a, b) => a.name == b.name ? a.pin.compareTo(b.pin) : a.name.compareTo(b.name));
}

/// The sheet, over the map it's asked from.
class LocationAsk extends ConsumerStatefulWidget {
  const LocationAsk({super.key, this.at = LpAt.ask});

  final LpAt at;

  @override
  ConsumerState<LocationAsk> createState() => _LocationAskState();
}

class _LocationAskState extends ConsumerState<LocationAsk> with TickerProviderStateMixin {
  late var _at = widget.at;

  /// The typed area, when the person typed one; null when it came from the phone.
  String? _area;

  final _text = TextEditingController();
  final _focus = FocusNode();

  /// The real app's booking, when a LiveWorld carries it: Allow asks the phone, the areas come from the places.
  LiveBook? _book;
  var _asking = false;
  List<LpArea>? _areas;
  var _areasFailed = false;
  String? _said;

  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  late final _pins = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
  var _motion = true;
  var _started = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = porcelainMotion(context);
    if (!_started) {
      _started = true;
      _book = LiveWorld.read(context)?.book;
      if (_book != null) unawaited(_readAreas());
      if (_motion) {
        _intro.forward();
        if (_at == LpAt.near) _pins.forward(from: 0);
      } else {
        _intro.value = 1;
        _pins.value = 1;
      }
    }
    if (_motion) {
      _loop.repeat();
    } else {
      _loop
        ..stop()
        ..value = .6;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _intro.dispose();
    _pins.dispose();
    _loop.dispose();
    super.dispose();
  }

  Future<void> _readAreas() async {
    setState(() => _areasFailed = false);
    try {
      final places = await _book!.service.places();
      if (mounted) setState(() => _areas = lpAreasOf(places));
    } catch (_) {
      if (mounted) setState(() => _areasFailed = true);
    }
  }

  /// Allow: the phone's own ask, once; refused or location off, never asked again on our own (LP-02).
  Future<void> _allow() async {
    final book = _book!;
    if (_asking) return;
    setState(() => _asking = true);
    final here = await book.where.here();
    if (!mounted) return;
    setState(() => _asking = false);
    if (here == null) return _go(LpAt.off);
    book
      ..here = here
      ..area = null;
    back(context);
  }

  void _pick(LpArea a) {
    final book = _book;
    if (book == null) return _go(LpAt.near, area: a.name);
    book
      ..area = (name: a.name, pin: a.pin)
      ..here = null;
    back(context);
  }

  Future<void> _settings() async {
    final opened = await _book!.where.settings();
    if (mounted && !opened) setState(() => _said = LpWords.noSettings);
  }

  void _go(LpAt at, {String? area}) {
    setState(() {
      _at = at;
      _area = area;
    });
    if (at == LpAt.near) _motion ? _pins.forward(from: 0) : _pins.value = 1;
    if (at == LpAt.area) {
      _text.clear();
      _focus.requestFocus();
    } else {
      _focus.unfocus();
    }
  }

  /// What the map card draws.
  _Mode get _mode => switch (_at) {
    LpAt.ask => _Mode.phone,
    LpAt.near => _area == null ? _Mode.phone : _Mode.typed,
    LpAt.area => _Mode.typed,
    LpAt.off => _Mode.off,
    LpAt.exact => _Mode.exact,
    LpAt.sos => _Mode.sos,
  };

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final keyboard = mq.viewInsets.bottom > 0;
    final short = mq.size.height < 700;
    final area = _area;
    final live = _book != null;

    final (title, lines) = switch (_at) {
      LpAt.ask when live => (LpWords.askTitle, [LpWords.liveAskLine, LpWords.liveLater]),
      LpAt.area when live => (LpWords.areaTitle, [LpWords.liveAreaLine]),
      LpAt.ask => (LpWords.askTitle, [LpWords.askLine, LpWords.later]),
      LpAt.near => (
        LpWords.nearTitle(area ?? 'Navrangpura'),
        [if (area == null) LpWords.nearPhone else LpWords.nearTyped(area)],
      ),
      LpAt.area => (LpWords.areaTitle, [LpWords.areaLine]),
      LpAt.off => (LpWords.offTitle, [LpWords.offLine, LpWords.offHow]),
      LpAt.exact => (LpWords.exactTitle, [LpWords.exactLine]),
      LpAt.sos => (LpWords.sosTitle, [LpWords.sosLine, LpWords.sos112]),
    };

    final label = switch (_at) {
      LpAt.near => area ?? LpWords.aboutArea('Navrangpura'),
      LpAt.area => area,
      _ => null,
    };

    final actions = switch (_at) {
      LpAt.ask when live => dock2(LpWords.allow, _asking ? null : _allow, LpWords.typeInstead, () => _go(LpAt.area)),
      LpAt.off when live => dock2(LpWords.typeArea, () => _go(LpAt.area), LpWords.openSettings, _settings),
      LpAt.ask => dock2(LpWords.allow, () => _go(LpAt.near), LpWords.typeInstead, () => _go(LpAt.area)),
      LpAt.near => dock2(
        area == null ? LpWords.showNearMe : LpWords.showNear(area),
        () => to(context, 'F1'),
        LpWords.another,
        () => _go(LpAt.area),
      ),
      LpAt.area => null,
      LpAt.off => dock2(LpWords.typeArea, () => _go(LpAt.area), LpWords.openSettings, () {}),
      LpAt.exact => dock2(LpWords.allowVisit, () => back(context), LpWords.deskCode, () => to(context, 'V4-desk')),
      LpAt.sos => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          dock2(LpWords.allowSend, () => back(context), LpWords.sendWithout, () => back(context)),
          const SizedBox(height: 4),
          Center(
            child: TextLink(label: LpWords.call112, onPressed: () => ref.read(diallerProvider)('112')),
          ),
        ],
      ),
    };

    return SheetScreen(
      behind: _Behind(at: _at, live: live),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: _motion ? PorcelainTimes.quick : Duration.zero,
            curve: PorcelainCurves.easeOutSoft,
            child: keyboard && _at == LpAt.area
                ? const SizedBox(width: double.infinity)
                : _MapCard(
                    mode: _mode,
                    height: short ? 150 : 184,
                    label: label,
                    showPins: _at == LpAt.near,
                    intro: _intro,
                    pins: _pins,
                    loop: _loop,
                  ),
          ),
          SizedBox(height: keyboard && _at == LpAt.area ? 0 : 18),
          AnimatedSwitcher(
            duration: _motion ? PorcelainTimes.quick : Duration.zero,
            child: Column(
              key: ValueKey(title),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: PorcelainText.title.copyWith(color: c.ink)),
                ),
                for (final (i, l) in lines.indexed) ...[
                  SizedBox(height: i == 0 ? 8 : 6),
                  Text(l, style: PorcelainText.body.copyWith(color: i == 0 ? c.ink : c.muted)),
                ],
              ],
            ),
          ),
          if (_at == LpAt.area) ...[
            const SizedBox(height: 16),
            _AreaField(controller: _text, focus: _focus),
            const SizedBox(height: 10),
            if (!live)
              _Suggestions(typed: _text.text, onPick: _pick)
            else if (_areasFailed)
              Stacked([
                const Txt.sub(LpWords.cantRead),
                CapsuleButton(label: LpWords.tryAgain, tone: CapsuleTone.white, onPressed: _readAreas),
              ], gap: 10)
            else if (_areas case final areas?)
              areas.isEmpty
                  ? const Txt.sub(LpWords.noAreas)
                  : _Suggestions(typed: _text.text, areas: areas, onPick: _pick)
            else
              const Txt.sub(LpWords.reading, muted: true),
          ],
          if (_said case final s?) ...[const SizedBox(height: 12), Txt.sub(s)],
          if (actions != null) ...[SizedBox(height: short ? 16 : 22), actions],
        ],
      ),
    );
  }
}

/// What the sheet is over: Find care's map before your dot is on it, the way to the place on a visit, SOS's map.
class _Behind extends StatelessWidget {
  const _Behind({required this.at, this.live = false});

  final LpAt at;

  /// In the real app nothing behind the sheet is a sample place or wait.
  final bool live;

  @override
  Widget build(BuildContext context) => switch (at) {
    _ when live => const MapScaffold(pins: []),
    LpAt.exact => const MapScaffold(pins: [MapPin(.3, .7, me: true), MapPin(.68, .3)], route: true),
    LpAt.sos => const MapScaffold(pins: [MapPin(.5, .45, me: true)]),
    _ => const MapScaffold(
      pins: [
        MapPin(.3, .32, label: '25–40 min'),
        MapPin(.72, .28, label: '10–20 min'),
        MapPin(.62, .62, label: '5–15 min'),
      ],
    ),
  };
}

// --------------------------------------------------------------------------------------------------------- the map

enum _Mode { phone, typed, off, exact, sos }

/// The small map card: the picture that says it.
class _MapCard extends StatelessWidget {
  const _MapCard({
    required this.mode,
    required this.height,
    required this.label,
    required this.showPins,
    required this.intro,
    required this.pins,
    required this.loop,
  });

  final _Mode mode;
  final double height;
  final String? label;
  final bool showPins;
  final Animation<double> intro;
  final Animation<double> pins;
  final Animation<double> loop;

  /// Where the places near you sit on the card.
  static const _places = [Offset(.86, .2), Offset(.9, .66), Offset(.3, .86), Offset(.6, .88)];

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final semantic = switch (mode) {
      _Mode.phone =>
        'A map. Your exact spot turns into a square of about 1 km: your area. The exact spot stays on this '
            'phone.',
      _Mode.typed => 'A map with the area you typed. No location used.',
      _Mode.off => 'A map with location off.',
      _Mode.exact => 'A map: your way to Shalby, and a ring of about 150 m round it where you’re checked in.',
      _Mode.sos => 'A map with your exact spot, going to Mumma.',
    };
    return Semantics(
      image: true,
      label: semantic,
      child: ExcludeSemantics(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Container(
            height: height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.stack1,
              borderRadius: BorderRadius.circular(PorcelainRadius.card),
              border: Border.all(color: c.hairline),
              boxShadow: p.shadows.floatCard,
            ),
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: Listenable.merge([intro, pins, loop]),
                builder: (context, _) => LayoutBuilder(
                  builder: (context, box) {
                    final w = box.maxWidth;
                    final h = box.maxHeight;
                    final t = intro.value;
                    final geo = _Geo(w, h);
                    final chip = _ease(t, .74, 1);
                    final labelIn = _ease(t, .6, .9);
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _MapPainter(c: c, mode: mode, t: t, loop: loop.value),
                          ),
                        ),
                        // The area's name on its square.
                        if (mode == _Mode.phone || mode == _Mode.typed)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: geo.mid.dy - 16,
                            child: Opacity(
                              opacity: labelIn,
                              child: Center(child: _AreaTag(label: label)),
                            ),
                          ),
                        // Places near you, popping in once allowed.
                        if (showPins)
                          for (final (i, o) in _places.indexed)
                            Positioned(
                              left: o.dx * w - 14,
                              top: o.dy * h - 14,
                              child: Transform.scale(
                                scale: Curves.easeOutBack.transform(_ease(pins.value, i * .14, i * .14 + .5)),
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  alignment: Alignment.center,
                                  decoration: ShapeDecoration(
                                    shape: const CircleBorder(),
                                    color: c.card,
                                    shadows: p.shadows.floatChrome,
                                  ),
                                  child: RisoIcon(RisoGlyph.pin, size: 16, print: c.skyPrint),
                                ),
                              ),
                            ),
                        if (mode == _Mode.off)
                          Positioned(
                            left: geo.mid.dx - 24,
                            top: geo.mid.dy - 24,
                            child: Container(
                              width: 48,
                              height: 48,
                              alignment: Alignment.center,
                              decoration: ShapeDecoration(
                                shape: const CircleBorder(),
                                color: c.card,
                                shadows: p.shadows.floatChrome,
                              ),
                              child: RisoIcon(RisoGlyph.lock, size: 24, color: c.muted),
                            ),
                          ),
                        if (mode == _Mode.exact) ...[
                          Positioned(
                            left: geo.place.dx - 12,
                            top: geo.place.dy - 12,
                            child: RisoIcon(RisoGlyph.pin, size: 24, print: c.mintPrint),
                          ),
                          Positioned(
                            left: geo.place.dx - 60,
                            width: 120,
                            top: geo.place.dy - geo.placeSize.height / 2 - 30,
                            child: Center(child: _Tag(LpWords.place)),
                          ),
                          Positioned(
                            left: geo.place.dx - 70,
                            width: 140,
                            top: geo.place.dy + geo.ring - 14,
                            child: Center(child: _Tag(LpWords.ring, tone: _TagTone.mint)),
                          ),
                        ],
                        if (mode == _Mode.sos)
                          Positioned(right: 12, top: 12, child: _Tag(LpWords.toMumma, tone: _TagTone.fam)),
                        // What stays here, said on the picture.
                        if (mode == _Mode.phone || mode == _Mode.typed)
                          Positioned(
                            left: 10,
                            top: 10,
                            child: Opacity(
                              opacity: mode == _Mode.typed ? 1 : chip,
                              child: Transform.translate(
                                offset: Offset(0, 6 * (1 - (mode == _Mode.typed ? 1 : chip))),
                                child: _InkChip(
                                  glyph: mode == _Mode.typed ? RisoGlyph.pin : RisoGlyph.lock,
                                  label: mode == _Mode.typed ? LpWords.noLocation : LpWords.staysHere,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double _ease(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

/// Where things sit on the card, in its own size.
class _Geo {
  _Geo(this.w, this.h);
  final double w;
  final double h;

  /// One square of about 1 km.
  double get cell => h * .5;

  /// The middle of your square, and your exact spot inside it.
  Offset get mid => Offset(w * .42, h * .5);
  Offset get spot => Offset(w * .42 - cell * .22, h * .5 + cell * .2);

  Rect get square => Rect.fromCenter(center: mid, width: cell, height: cell);

  /// The place on a visit, and the ring round it.
  Offset get place => Offset(w * .72, h * .4);
  Size get placeSize => Size(w * .16, h * .22);
  double get ring => h * .34;
  Offset get start => Offset(w * .1, h * .92);
}

class _MapPainter extends CustomPainter {
  _MapPainter({required this.c, required this.mode, required this.t, required this.loop});

  final PorcelainColors c;
  final _Mode mode;
  final double t;
  final double loop;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final g = _Geo(w, h);
    _streets(canvas, w, h);
    switch (mode) {
      case _Mode.phone || _Mode.typed:
        _area(canvas, g, w, h);
      case _Mode.off:
        canvas.drawRect(Offset.zero & size, Paint()..color = c.card.withValues(alpha: .55));
        _dashedRect(canvas, g.square, c.hairlineStrong, 1.6);
      case _Mode.exact:
        _visit(canvas, g);
      case _Mode.sos:
        _sos(canvas, g);
    }
  }

  /// A quiet city: the river (Ahmedabad's Sabarmati), a garden, a few roads and a bridge.
  void _streets(Canvas canvas, double w, double h) {
    final river = Paint()
      ..color = c.sky
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .13
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(w * .8, -10)
        ..quadraticBezierTo(w * .6, h * .5, w * .74, h + 10),
      river,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * .04, h * .62, w * .2, h * .26), const Radius.circular(14)),
      Paint()..color = c.mint.withValues(alpha: .75),
    );
    final road = Paint()
      ..color = c.card
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 9;
    final lane = Paint()
      ..color = c.card
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas
      ..drawLine(Offset(-10, h * .3), Offset(w + 10, h * .22), road)
      ..drawLine(Offset(w * .26, -10), Offset(w * .3, h + 10), road)
      ..drawLine(Offset(-10, h * .74), Offset(w + 10, h * .66), lane)
      ..drawLine(Offset(w * .52, -10), Offset(w * .56, h + 10), lane)
      ..drawLine(Offset(w * .9, -10), Offset(w * .94, h + 10), lane);
  }

  /// Your spot melting into your square.
  void _area(Canvas canvas, _Geo g, double w, double h) {
    final typed = mode == _Mode.typed;
    final grid = typed ? 1.0 : _ease(t, .28, .6);
    final melt = typed
        ? Curves.easeInOutCubic.transform(_ease(t, 0, .6))
        : Curves.easeInOutCubic.transform(_ease(t, .36, .82));

    // The grid of squares, faint.
    final line = Paint()
      ..color = c.lilacDeep.withValues(alpha: .16 * grid)
      ..strokeWidth = 1;
    for (var x = g.square.left - g.cell * 2; x < w + g.cell; x += g.cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), line);
    }
    for (var y = g.square.top - g.cell * 2; y < h + g.cell; y += g.cell) {
      canvas.drawLine(Offset(0, y), Offset(w, y), line);
    }

    // Your square grows out of your spot.
    if (melt > 0) {
      final from = Rect.fromCenter(center: typed ? g.mid : g.spot, width: 6, height: 6);
      final r = Rect.lerp(from, g.square, melt)!;
      final breathe = .5 + .5 * math.sin(loop * 2 * math.pi);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.inflate(10 + 5 * breathe), const Radius.circular(24)),
        Paint()
          ..color = c.lilacPrint.withValues(alpha: (.28 + .14 * breathe) * melt)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(14)),
        Paint()..color = c.lilac.withValues(alpha: .92 * melt),
      );
      _dashedRect(canvas, r, c.lilacDeep.withValues(alpha: .55 * melt), 1.4, radius: 14);
    }

    // The exact spot: drops in, then melts away into the square.
    if (!typed) {
      final drop = Curves.easeOutBack.transform(_ease(t, 0, .3));
      final gone = _ease(t, .5, .82);
      if (drop > 0 && gone < 1) {
        final s = drop * (1 - .6 * gone);
        final a = 1 - gone;
        canvas
          ..drawCircle(g.spot, 14 * s, Paint()..color = c.ink.withValues(alpha: .12 * a))
          ..drawCircle(g.spot, 9 * s, Paint()..color = c.card.withValues(alpha: a))
          ..drawCircle(g.spot, 6 * s, Paint()..color = c.ink.withValues(alpha: a));
      }
    }
  }

  /// The way to the place, and the ring where you're checked in.
  void _visit(Canvas canvas, _Geo g) {
    final grow = Curves.easeOutCubic.transform(_ease(t, 0, .5));
    canvas.drawCircle(g.place, g.ring * grow, Paint()..color = c.mint.withValues(alpha: .45));
    _dashedCircle(canvas, g.place, g.ring * grow, c.mintDeep.withValues(alpha: .7));
    final block = Rect.fromCenter(center: g.place, width: g.placeSize.width, height: g.placeSize.height);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(block.shift(const Offset(0, 2)), const Radius.circular(8)),
        Paint()..color = c.ink.withValues(alpha: .08),
      )
      ..drawRRect(RRect.fromRectAndRadius(block, const Radius.circular(8)), Paint()..color = c.card);

    // The way, dotted, and you on it.
    final path = Path()
      ..moveTo(g.start.dx, g.start.dy)
      ..quadraticBezierTo(g.w * .34, g.h * .5, g.place.dx - g.placeSize.width / 2 - 4, g.place.dy);
    final metric = path.computeMetrics().first;
    final dot = Paint()..color = c.ink.withValues(alpha: .55);
    for (var d = 0.0; d < metric.length; d += 9) {
      canvas.drawCircle(metric.getTangentForOffset(d)!.position, 1.6, dot);
    }
    final along = Curves.easeInOut.transform((loop * 1.15).clamp(0.0, 1.0)) * .78 + .05;
    final at = metric.getTangentForOffset(metric.length * along * _ease(t, .3, .8))!.position;
    canvas
      ..drawCircle(at, 12, Paint()..color = c.ink.withValues(alpha: .12))
      ..drawCircle(at, 8, Paint()..color = c.card)
      ..drawCircle(at, 5.5, Paint()..color = c.ink);
  }

  /// Your exact spot, going out in rings to the people you tell.
  void _sos(Canvas canvas, _Geo g) {
    final at = Offset(g.w * .46, g.h * .56);
    for (var i = 0; i < 2; i++) {
      final ph = (loop + i * .5) % 1;
      canvas.drawCircle(
        at,
        12 + ph * g.h * .42,
        Paint()
          ..color = c.blushDeep.withValues(alpha: .5 * (1 - ph))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    final drop = Curves.easeOutBack.transform(_ease(t, 0, .35));
    canvas
      ..drawCircle(at, 22 * drop, Paint()..color = c.blush.withValues(alpha: .9))
      ..drawCircle(at, 9 * drop, Paint()..color = c.card)
      ..drawCircle(at, 6 * drop, Paint()..color = c.ink);
  }

  void _dashedRect(Canvas canvas, Rect r, Color color, double width, {double radius = 14}) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final path = Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), p);
      }
    }
  }

  void _dashedCircle(Canvas canvas, Offset o, double r, Color color) {
    if (r <= 0) return;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final n = (2 * math.pi * r / 10).floor();
    for (var i = 0; i < n; i++) {
      final a = i / n * 2 * math.pi;
      canvas.drawArc(Rect.fromCircle(center: o, radius: r), a, math.pi * 2 / n * .55, false, p);
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.t != t || old.loop != loop || old.mode != mode || old.c != c;
}

/// The area's name on its square: "Your area" before you allow, then its name.
class _AreaTag extends StatelessWidget {
  const _AreaTag({required this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final l = label;
    return AnimatedSwitcher(
      duration: porcelainMotion(context) ? PorcelainTimes.quick : Duration.zero,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: .9, end: 1.0).animate(a), child: child),
      ),
      child: l == null
          ? Text(
              LpWords.yourArea.toUpperCase(),
              key: const ValueKey('your-area'),
              style: PorcelainText.caption.copyWith(
                color: c.lilacDeep,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            )
          : Container(
              key: ValueKey(l),
              padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
              decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.mint, shape: BoxShape.circle),
                    child: RisoIcon(RisoGlyph.check, size: 13, color: c.mintDeep),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l,
                    style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
    );
  }
}

/// The ink chip that says what stays here.
class _InkChip extends StatelessWidget {
  const _InkChip({required this.glyph, required this.label});

  final RisoGlyph glyph;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 11, 5),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.ink),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RisoIcon(glyph, size: 14, color: c.card),
          const SizedBox(width: 6),
          Text(
            label,
            style: PorcelainText.caption.copyWith(color: c.card, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

enum _TagTone { plain, mint, fam }

class _Tag extends StatelessWidget {
  const _Tag(this.label, {this.tone = _TagTone.plain});

  final String label;
  final _TagTone tone;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final (fill, ink) = switch (tone) {
      _TagTone.plain => (c.card, c.ink),
      _TagTone.mint => (c.mint, c.mintDeep),
      _TagTone.fam => (c.blush, c.blushDeep),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        color: fill,
        shadows: tone == _TagTone.plain ? p.shadows.floatChrome : null,
      ),
      child: Text(
        label,
        style: PorcelainText.caption.copyWith(color: ink, fontWeight: FontWeight.w700),
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------- type an area

class _AreaField extends StatelessWidget {
  const _AreaField({required this.controller, required this.focus});

  final TextEditingController controller;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final style = PorcelainText.row.copyWith(color: c.ink);
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: focus.hasFocus ? c.ink : c.hairline)),
        color: c.card,
        shadows: p.shadows.floatChrome,
      ),
      child: Row(
        children: [
          RisoIcon(RisoGlyph.search, size: 20, color: c.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: TextField(
                key: const ValueKey('lp-area'),
                controller: controller,
                focusNode: focus,
                style: style,
                cursorColor: c.ink,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: LpWords.areaHint,
                  hintStyle: style.copyWith(color: c.faint, fontWeight: FontWeight.w500),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.typed, required this.onPick, this.areas = lpAreas});

  final String typed;
  final ValueChanged<LpArea> onPick;
  final List<LpArea> areas;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final found = lpFind(typed, areas);
    if (found.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Text(LpWords.noMatch(typed.trim()), style: PorcelainText.body.copyWith(color: c.muted)),
      );
    }
    return ListCard(
      children: [
        for (final a in found)
          Pressable(
            key: ValueKey('area-${a.name}-${a.pin}'),
            onTap: () => onPick(a),
            semanticLabel: '${a.name}, PIN ${a.pin}',
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: PorcelainSize.touchMin + 4),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    RisoIcon(RisoGlyph.pin, size: 20, print: c.lilacPrint),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(a.name, style: PorcelainText.row.copyWith(color: c.ink)),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      a.pin,
                      style: PorcelainText.label.copyWith(
                        color: c.muted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
