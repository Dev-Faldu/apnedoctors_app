import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Paints the a (its [child], laid out at [size]) in its seat, wherever the page has put the box keyed [seatKey]: beside
/// the headline, in the top bar, scrolled. As [progress] runs 0 → 1 it carries it on a little hop to the box keyed
/// [toKey] (a sheet's slot), scaling to fit. Painted on top of everything, so it can land on a sheet. Decorative (GI-61).
class SeatFlight extends SingleChildRenderObjectWidget {
  const SeatFlight({
    super.key,
    required this.seatKey,
    required this.toKey,
    required this.progress,
    required this.repaint,
    required this.size,
    required super.child,
  });

  final GlobalKey seatKey;
  final GlobalKey toKey;
  final Animation<double> progress;

  /// Everything that can move the seat or the slot (the screen's clock, its scroll, the sheet).
  final Listenable repaint;
  final Size size;

  @override
  RenderSeatFlight createRenderObject(BuildContext context) =>
      RenderSeatFlight(seatKey, toKey, progress, repaint, size);

  @override
  void updateRenderObject(BuildContext context, RenderSeatFlight renderObject) {
    renderObject
      ..seatKey = seatKey
      ..toKey = toKey
      ..progress = progress
      ..repaint = repaint
      ..childSize = size
      ..markNeedsPaint(); // the page may have moved the seat
  }
}

class RenderSeatFlight extends RenderProxyBox {
  RenderSeatFlight(this.seatKey, this.toKey, this.progress, this._repaint, this.childSize);

  GlobalKey seatKey;
  GlobalKey toKey;
  Animation<double> progress;
  Size childSize;
  Listenable _repaint;
  set repaint(Listenable v) {
    if (v == _repaint) return;
    if (attached) {
      _repaint.removeListener(markNeedsPaint);
      v.addListener(markNeedsPaint);
    }
    _repaint = v;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _repaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _repaint.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    child!.layout(BoxConstraints.tight(childSize));
    size = constraints.biggest;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;

  Rect? _painted;
  bool _watching = false;

  /// Where the slot was when the a was last painted there (null while it sits in its seat).
  @visibleForTesting
  Rect? get paintedSlot => _painted;

  /// The page can still move round the slot after it was painted (a box above it growing, a list settling): after
  /// every frame, look again, and paint again if the slot moved. Costs nothing between frames.
  void _watch() {
    if (_watching) return;
    _watching = true;
    void look(Duration _) {
      if (!attached || _painted == null || progress.value <= 0) {
        _watching = false;
        return;
      }
      if (_rect(toKey) != _painted) markNeedsPaint();
      SchedulerBinding.instance.addPostFrameCallback(look);
    }

    SchedulerBinding.instance.addPostFrameCallback(look);
  }

  Rect? _rect(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    final global = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
    final topLeft = globalToLocal(global.topLeft);
    return topLeft & global.size;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final seat = _rect(seatKey);
    if (seat == null || child == null) return;
    var at = seat.topLeft;
    var scale = seat.width / childSize.width;
    final v = progress.value;
    final slot = v > 0 ? _rect(toKey) : null;
    _painted = slot;
    if (slot != null) _watch();
    if (slot != null) {
      // a hop: up a little, then down onto the sheet
      final e = Curves.easeInOutCubic.transform(v);
      final p0 = seat.topLeft, p2 = slot.topLeft;
      final p1 = Offset((p0.dx + p2.dx) / 2, math.min(p0.dy, p2.dy) - 48);
      final u = 1 - e;
      at = p0 * (u * u) + p1 * (2 * u * e) + p2 * (e * e);
      final s1 = slot.width / childSize.width;
      scale = scale + (s1 - scale) * e;
    }
    context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.identity()
        ..translateByDouble(at.dx, at.dy, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1),
      (c, o) => c.paintChild(child!, o),
    );
  }
}
