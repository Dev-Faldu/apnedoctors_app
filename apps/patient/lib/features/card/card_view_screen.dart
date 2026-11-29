import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/kp_icons.dart';
import '../launch/launch_store.dart';
import '../space/space.dart' show SpaceKind;
import 'card.dart';
import 'card_art.dart';

/// Your card, to show: the card big on paper, rising into place; tap to flip it to who to call, drag to tilt it.
class CardViewScreen extends ConsumerStatefulWidget {
  const CardViewScreen({super.key, required this.kind, this.firstName = '', this.onBack});
  final SpaceKind kind;
  final String firstName;
  final VoidCallback? onBack;

  @override
  ConsumerState<CardViewScreen> createState() => _CardViewScreenState();
}

class _CardViewScreenState extends ConsumerState<CardViewScreen> with TickerProviderStateMixin {
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6);
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  bool _flipped = false;

  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 120), () {
      if (mounted) MediaQuery.disableAnimationsOf(context) ? _enter.value = 1 : _enter.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && _ticker.isActive) _ticker.stop();
    if (!reduced && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _enter.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final room = mq.size.width - 2 * AdSpace.side;
    final card = EmergencyCard.decode(ref.read(launchStoreProvider).emergencyCard) ?? const EmergencyCard();
    final h1 = HeadlineFit.fitted(KpType.h1(), 'speaks for you.', room);
    return ColoredBox(
      color: AdColors.paper,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AdSpace.side, mq.padding.top + 8, AdSpace.side, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: const Offset(-12, 0),
                child: KpBackButton(onTap: widget.onBack ?? () => Navigator.of(context).maybePop()),
              ),
            ),
            const SizedBox(height: 8),
            Semantics(header: true, child: CssParagraph(CardCopy.headline(CardStep.ready), style: h1)),
            const SizedBox(height: 10),
            Text('Tap to flip it. Drag to tilt it. It works without internet.', style: KpType.why),
            const SizedBox(height: 40),
            CardStage(
              card: card,
              name: widget.firstName,
              kind: widget.kind,
              time: _clock,
              width: room,
              flipped: _flipped,
              enter: _enter,
              onFlip: () => setState(() => _flipped = !_flipped),
              reduced: mq.disableAnimations,
            ),
          ],
        ),
      ),
    );
  }
}
