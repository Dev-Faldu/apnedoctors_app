import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../book/book.dart';
import '../card/card.dart' show CardContact;
import '../her/her_art.dart' show CallMark;
import '../parent/parent.dart' show openerProvider;
import '../today/today.dart' show TodayCopy;
import 'companion.dart';

/// SOS, done properly (CO-05–CO-08): hold to call 112 (a ring fills in about a second, so a pocket can't call; a screen
/// reader calls with one double tap), 108 and the helplines one tap away, tell the people on your card where you are
/// (a text you send yourself, with a map link from this phone), "I'm safe" when it's over, and the nearest of our
/// places with a 24-hour emergency, with directions. Location is asked only when you tell your people.
class SosSheet extends ConsumerStatefulWidget {
  const SosSheet({
    super.key,
    required this.teen,
    required this.bottomPad,
    required this.onCall,
    required this.onClose,
    this.onCard,
    this.onAmbulance,
    this.contacts = const [],
    this.firstName,
  });
  final bool teen;
  final double bottomPad;
  final ValueChanged<String> onCall;
  final VoidCallback? onCard;

  /// Also ask a partner ambulance near you (AMB), never instead of 112 or 108; only where ambulances are on.
  final VoidCallback? onAmbulance;
  final VoidCallback onClose;
  final List<CardContact> contacts;
  final String? firstName;

  @override
  ConsumerState<SosSheet> createState() => _SosSheetState();
}

class _SosSheetState extends ConsumerState<SosSheet> {
  List<PlaceInfo>? _rooms;
  Here? _here;
  bool _locating = false;
  bool _noLocation = false;
  bool _told = false;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    try {
      final ps = await ref.read(bookServiceProvider).places();
      if (!mounted) return;
      setState(
        () => _rooms = [
          for (final p in ps)
            if (p.info.facilities.contains(Facility.emergency)) p.info,
        ],
      );
    } catch (_) {
      if (mounted) setState(() => _rooms = const []);
    }
  }

  List<PlaceInfo> get _nearest {
    final r = [...?_rooms];
    final h = _here;
    if (h != null) {
      double d(PlaceInfo p) => p.lat == null || p.lng == null ? 1e9 : distanceKm(h.lat, h.lng, p.lat!, p.lng!);
      r.sort((a, b) => d(a).compareTo(d(b)));
    }
    return r.take(3).toList();
  }

  Future<void> _tell({required bool safe}) async {
    if (widget.contacts.isEmpty) return;
    HapticFeedback.heavyImpact();
    String? link;
    if (!safe) {
      setState(() => _locating = true);
      final h = await ref.read(locationSourceProvider).here();
      if (!mounted) return;
      setState(() {
        _locating = false;
        _here = h ?? _here;
        _noLocation = h == null;
      });
      if (h != null) link = 'https://maps.google.com/?q=${h.lat.toStringAsFixed(5)},${h.lng.toStringAsFixed(5)}';
    }
    final to = widget.contacts.map((c) => '+91${c.phone}').join(',');
    final body = safe ? CompanionCopy.safeText(widget.firstName) : CompanionCopy.sosText(widget.firstName, link);
    await ref.read(openerProvider)(Uri.parse('sms:$to?body=${Uri.encodeComponent(body)}'));
    if (mounted && !safe) setState(() => _told = true);
  }

  @override
  Widget build(BuildContext context) {
    final lines = [
      ('108', 'Ambulance', 'Free, in most states.'),
      if (widget.teen) ('1098', 'Childline', 'If anyone hurts or scares you.'),
      ('14416', 'Tele-MANAS', 'Someone to talk to when it’s too much.'),
    ];
    final h = _here;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
      decoration: const BoxDecoration(
        color: AdColors.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AdSpace.side, 22, AdSpace.side, widget.bottomPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(TodayCopy.sosTitle, style: KpType.sheetTitle)),
            const SizedBox(height: 8),
            Text(TodayCopy.sosWhy, style: KpType.why),
            const SizedBox(height: 14),
            HoldToCall(onCall: () => widget.onCall('112')),
            const SizedBox(height: 10),
            for (final (n, name, why) in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Line(number: n, name: name, why: why, onTap: () => widget.onCall(n)),
              ),
            const SizedBox(height: 6),
            if (widget.onAmbulance case final amb?) ...[
              _Action(
                glyph: AdGlyph.hospital,
                title: CompanionCopy.ambulance,
                sub: CompanionCopy.ambulanceLine,
                onTap: amb,
              ),
              const SizedBox(height: 10),
            ],
            _Action(
              glyph: AdGlyph.family,
              title: CompanionCopy.tellPeople,
              sub: widget.contacts.isEmpty
                  ? CompanionCopy.noPeople
                  : _locating
                  ? CompanionCopy.locating
                  : _noLocation
                  ? CompanionCopy.noLocation
                  : '${CompanionCopy.tellPeopleLine} ${widget.contacts.map((c) => c.name).join(', ')}.',
              onTap: widget.contacts.isEmpty ? (widget.onCard ?? () {}) : () => _tell(safe: false),
            ),
            if (_told) ...[
              const SizedBox(height: 10),
              _Action(
                glyph: AdGlyph.check,
                title: CompanionCopy.imSafe,
                sub: CompanionCopy.imSafeLine,
                onTap: () => _tell(safe: true),
              ),
            ],
            const SizedBox(height: 20),
            ExcludeSemantics(child: Text(CompanionCopy.nearLabel, style: KpType.sectionLabel)),
            const SizedBox(height: 10),
            if (_rooms == null)
              const SizedBox(height: 24)
            else if (_rooms!.isEmpty)
              Text(CompanionCopy.nearNone, style: KpType.help)
            else
              for (final p in _nearest)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Action(
                    glyph: AdGlyph.hospital,
                    title: p.name,
                    sub: [
                      p.address,
                      if (h != null && p.lat != null && p.lng != null)
                        '${distanceKm(h.lat, h.lng, p.lat!, p.lng!).toStringAsFixed(1)} km',
                    ].join(' · '),
                    semantics: CompanionCopy.directions(p.name),
                    onTap: p.lat == null || p.lng == null
                        ? null
                        : () => ref.read(openerProvider)(
                            Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${p.lat},${p.lng}'),
                          ),
                  ),
                ),
            const SizedBox(height: 8),
            if (widget.onCard != null)
              Center(
                child: TextLinkButton(label: TodayCopy.showCard, onTap: widget.onCard!),
              ),
            Center(
              child: TextLinkButton(label: TodayCopy.close, onTap: widget.onClose),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hold to call 112: a ring fills around the button while it's held; let go early and it empties. A screen reader's
/// double tap calls at once (holding is hard with one).
class HoldToCall extends StatefulWidget {
  const HoldToCall({super.key, required this.onCall});
  final VoidCallback onCall;

  @override
  State<HoldToCall> createState() => _HoldToCallState();
}

class _HoldToCallState extends State<HoldToCall> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..addStatusListener(_done);
  bool _hint = false;

  void _done(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    HapticFeedback.heavyImpact();
    widget.onCall();
    _c.value = 0;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down() {
    HapticFeedback.mediumImpact();
    setState(() => _hint = true);
    _c.forward();
  }

  void _up() {
    if (_c.status != AnimationStatus.completed) _c.reverse();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Call 112, emergency. Police, ambulance, fire.',
    excludeSemantics: true,
    onTap: widget.onCall,
    child: Listener(
      onPointerDown: (_) => _down(),
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _up(),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
          decoration: const BoxDecoration(
            color: AdColors.vermilion,
            borderRadius: BorderRadius.all(Radius.circular(22)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('112', style: KpType.helpline.copyWith(color: AdColors.white)),
                    Text(
                      _hint ? CompanionCopy.holdHint : CompanionCopy.holdToCall,
                      style: KpType.help.copyWith(color: AdColors.white),
                    ),
                  ],
                ),
              ),
              SizedBox.square(
                dimension: 56,
                child: CustomPaint(
                  painter: _Ring(_c.value),
                  child: Center(
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: AdColors.white, shape: BoxShape.circle),
                      child: const CallMark(color: AdColors.vermilion),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Ring extends CustomPainter {
  const _Ring(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawArc(
      r.deflate(2),
      -1.5707963267948966,
      6.283185307179586,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AdColors.whiteClear.withValues(alpha: .35),
    );
    if (t > 0) {
      canvas.drawArc(
        r.deflate(2),
        -1.5707963267948966,
        6.283185307179586 * t,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = AdColors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.t != t;
}

class _Line extends StatelessWidget {
  const _Line({required this.number, required this.name, required this.why, required this.onTap});
  final String number;
  final String name;
  final String why;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Call $name, ${number.split('').join(' ')}. $why',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.heavyImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
        decoration: BoxDecoration(
          color: AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          border: Border.all(color: AdColors.line, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(number, style: KpType.helpline.copyWith(color: AdColors.vermilion)),
                  Text('$name · $why', style: KpType.help.copyWith(color: AdColors.muted)),
                ],
              ),
            ),
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AdColors.vermilion, shape: BoxShape.circle),
              child: const CallMark(color: AdColors.white),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action({required this.glyph, required this.title, required this.sub, this.onTap, this.semantics});
  final AdGlyph glyph;
  final String title;
  final String sub;
  final VoidCallback? onTap;
  final String? semantics;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: '${semantics ?? title}. $sub',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: const BoxDecoration(
          color: AdColors.white,
          borderRadius: BorderRadius.all(Radius.circular(22)),
          boxShadow: AdShadow.card,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdIcon(glyph, size: 26, color: AdColors.vermilion),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: KpType.tileTitle.copyWith(fontSize: 17)),
                  const SizedBox(height: 2),
                  Text(sub, style: KpType.help),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
