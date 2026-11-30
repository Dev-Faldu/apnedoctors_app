// The a, painted on top, follows its slot while the page settles round it (the space welcome's ready step: the
// emblem above the headline grows in after the a has already flown down).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/shared/widgets/seat_flight.dart';

class _Page extends StatefulWidget {
  const _Page({required this.seat, required this.slot});
  final GlobalKey seat;
  final GlobalKey slot;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  double above = 0;

  void grow() => setState(() => above = 200);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        // the page lays out and paints on its own, as a scroll view's content does, so its moves neither re-lay out
        // nor repaint the flight
        Positioned.fill(
          child: RepaintBoundary(
            child: Align(
              alignment: Alignment.topLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(key: widget.seat, width: 100, height: 88),
                  // a box above the slot that grows on its own, without the flight being rebuilt
                  AnimatedContainer(duration: const Duration(milliseconds: 1), height: above),
                  SizedBox(key: widget.slot, width: 84, height: 74),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: SeatFlight(
            seatKey: widget.seat,
            toKey: widget.slot,
            progress: kAlwaysCompleteAnimation,
            repaint: const AlwaysStoppedAnimation(0),
            size: const Size(100, 88),
            child: const SizedBox(width: 100, height: 88),
          ),
        ),
      ],
    ),
  );
}

void main() {
  testWidgets('the a follows its slot when the page moves it after the flight (space ready step)', (tester) async {
    final seat = GlobalKey(), slot = GlobalKey();
    await tester.pumpWidget(_Page(seat: seat, slot: slot));
    final flight = tester.renderObject<RenderSeatFlight>(find.byType(SeatFlight));
    expect(flight.paintedSlot?.top, 88);
    tester.state<_PageState>(find.byType(_Page)).grow();
    await tester.pumpAndSettle();
    expect(flight.paintedSlot?.top, 288, reason: 'painted again where the slot settled');
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'once settled, it asks for no more frames');
  });
}
