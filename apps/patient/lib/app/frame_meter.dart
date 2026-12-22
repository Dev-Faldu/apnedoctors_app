import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/porcelain/porcelain_tokens.g.dart';

/// The frame meter, in the "Every screen" build only: switched on from the atlas, a small pill under the island says
/// how smoothly the app runs on this very phone, from the phone's own frame timings (they work in release builds):
/// the screen's refresh rate, the share of frames drawn in time for it, and the slowest one. A still screen draws no
/// frames at all, and says so.
final frameMeterOn = ValueNotifier<bool>(false);

/// What the meter says for a set of frames at [hz]: on time is a frame whose build and draw each fit one refresh.
@visibleForTesting
String frameMeterLine(List<({Duration build, Duration raster})> frames, double hz) {
  final rate = hz <= 0 ? 60.0 : hz;
  if (frames.isEmpty) return '${rate.round()} Hz · still, nothing to draw';
  final budget = Duration(microseconds: (1e6 / rate).round());
  var onTime = 0;
  var worst = Duration.zero;
  for (final f in frames) {
    if (f.build <= budget && f.raster <= budget) onTime++;
    final slowest = f.build > f.raster ? f.build : f.raster;
    if (slowest > worst) worst = slowest;
  }
  final share = (100 * onTime / frames.length).floor();
  final ms = (worst.inMicroseconds / 1000).toStringAsFixed(1);
  return '${rate.round()} Hz · $share% on time · slowest $ms ms';
}

class FrameMeter extends StatefulWidget {
  const FrameMeter({super.key, required this.child});

  final Widget child;

  @override
  State<FrameMeter> createState() => _FrameMeterState();
}

class _FrameMeterState extends State<FrameMeter> {
  /// The last two seconds of frames.
  final _frames = <({Duration build, Duration raster, int at})>[];
  String _line = '';
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    frameMeterOn.addListener(_toggle);
    if (frameMeterOn.value) SchedulerBinding.instance.addPostFrameCallback((_) => mounted ? _toggle() : null);
  }

  void _toggle() {
    final on = frameMeterOn.value;
    if (on && !_listening) {
      SchedulerBinding.instance.addTimingsCallback(_took);
      _listening = true;
    } else if (!on && _listening) {
      SchedulerBinding.instance.removeTimingsCallback(_took);
      _listening = false;
      _frames.clear();
    }
    setState(() => _line = on ? _say() : '');
  }

  void _took(List<FrameTiming> timings) {
    for (final t in timings) {
      _frames.add((
        build: t.buildDuration,
        raster: t.rasterDuration,
        at: t.timestampInMicroseconds(FramePhase.vsyncStart),
      ));
    }
    final since = _frames.isEmpty ? 0 : _frames.last.at - 2000000;
    _frames.removeWhere((f) => f.at < since);
    final line = _say();
    if (line != _line && mounted) setState(() => _line = line);
  }

  String _say() {
    final views = SchedulerBinding.instance.platformDispatcher.views;
    final hz = views.isEmpty ? 60.0 : views.first.display.refreshRate;
    return frameMeterLine([for (final f in _frames) (build: f.build, raster: f.raster)], hz);
  }

  @override
  void dispose() {
    frameMeterOn.removeListener(_toggle);
    if (_listening) SchedulerBinding.instance.removeTimingsCallback(_took);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_line.isEmpty) return widget.child;
    final top = MediaQuery.paddingOf(context).top;
    const c = PorcelainColors.day;
    return Stack(
      children: [
        widget.child,
        Positioned(
          top: top + 6,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: DecoratedBox(
                decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.ink),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Text(
                    _line,
                    textScaler: TextScaler.noScaling,
                    style: PorcelainText.caption.copyWith(color: c.card),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
