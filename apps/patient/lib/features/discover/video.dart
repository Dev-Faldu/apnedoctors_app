// Recording and playing shorts on the phone, free and open source: the `camera` plugin records the front camera at
// 720p H.264 with a capped bitrate (so the file is small: the compression happens as it records), `video_player` plays
// the file from its one-hour link. Both are Flutter's own plugins. In tests and the atlas a drawn frame stands in.

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../../core/porcelain/porcelain.dart';
import '../../core/porcelain/widgets.dart' show PorcelainCard;

import 'shorts.dart';

/// The camera for a short: open, record up to 90 seconds, stop with the file and its length.
abstract class ShortCamera {
  /// Null when ready, else a word ('camera_off').
  Future<String?> open();
  Widget preview();
  Future<String?> start();
  Future<({String file, int seconds})?> stop();
  Future<void> close();
}

class PhoneShortCamera implements ShortCamera {
  CameraController? _c;
  DateTime? _from;

  @override
  Future<String?> open() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) return 'camera_off';
      final front = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cams.first);
      final c = CameraController(
        front,
        ResolutionPreset.high,
        enableAudio: true,
        fps: 30,
        videoBitrate: shortVideoBitrate,
        audioBitrate: shortAudioBitrate,
      );
      await c.initialize();
      _c = c;
      return null;
    } catch (_) {
      return 'camera_off';
    }
  }

  @override
  Widget preview() {
    final c = _c;
    if (c == null || !c.value.isInitialized) return const SizedBox.expand();
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: c.value.previewSize?.height ?? 720,
        height: c.value.previewSize?.width ?? 1280,
        child: CameraPreview(c),
      ),
    );
  }

  @override
  Future<String?> start() async {
    try {
      await _c?.startVideoRecording();
      _from = DateTime.now();
      return null;
    } catch (_) {
      return 'camera_off';
    }
  }

  @override
  Future<({String file, int seconds})?> stop() async {
    final c = _c;
    if (c == null || !c.value.isRecordingVideo) return null;
    try {
      final f = await c.stopVideoRecording();
      final s = DateTime.now().difference(_from ?? DateTime.now()).inSeconds;
      return (file: f.path, seconds: s.clamp(0, shortMaxSeconds));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> close() async {
    final c = _c;
    _c = null;
    await c?.dispose();
  }
}

/// A short playing from its link: tap to play or pause, its own aspect, a word when it can't play.
class ShortVideo extends StatefulWidget {
  const ShortVideo({super.key, required this.link, required this.still});

  final Future<Uri?> Function() link;

  /// Drawn under it until the first frame, and in its place when it can't play.
  final Widget still;

  @override
  State<ShortVideo> createState() => _ShortVideoState();
}

class _ShortVideoState extends State<ShortVideo> {
  VideoPlayerController? _c;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final url = await widget.link();
    if (!mounted) return;
    if (url == null) return setState(() => _failed = true);
    final c = VideoPlayerController.networkUrl(url);
    try {
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _c = c);
      c.addListener(_tick);
      await c.play();
    } catch (_) {
      await c.dispose();
      if (mounted) setState(() => _failed = true);
    }
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c?.removeListener(_tick);
    unawaited(_c?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null || _failed) {
      return Stack(
        fit: StackFit.expand,
        children: [
          widget.still,
          if (_failed)
            Align(
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.all(PorcelainSpace.s5),
                child: PorcelainCard(
                  child: Text(ShortWords.cantPlay, textAlign: TextAlign.center, style: PorcelainText.body),
                ),
              ),
            ),
        ],
      );
    }
    final paused = !c.value.isPlaying;
    return Semantics(
      button: true,
      label: c.value.isPlaying ? ShortWords.pause : ShortWords.play,
      child: GestureDetector(
        onTap: () => c.value.isPlaying ? c.pause() : c.play(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
            ),
            if (paused) const Center(child: _PlayDisc()),
          ],
        ),
      ),
    );
  }
}

/// Paused: a white disc with the play mark, where her thumb goes.
class _PlayDisc extends StatelessWidget {
  const _PlayDisc();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      width: PorcelainSize.orb,
      height: PorcelainSize.orb,
      decoration: BoxDecoration(
        color: c.card,
        shape: BoxShape.circle,
        boxShadow: Porcelain.of(context).shadows.floatChrome,
      ),
      child: CustomPaint(painter: _PlayMark(c.ink)),
    );
  }
}

class _PlayMark extends CustomPainter {
  _PlayMark(this.ink);

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final path = Path()
      ..moveTo(w * .41, w * .32)
      ..lineTo(w * .70, w * .5)
      ..lineTo(w * .41, w * .68)
      ..close();
    canvas.drawPath(path, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_PlayMark old) => old.ink != ink;
}

/// The camera where there is none (the atlas and the tests): a still frame, and a 48-second take when stopped.
class DrawnShortCamera implements ShortCamera {
  DrawnShortCamera({this.seconds = 48});

  final int seconds;
  var recording = false;

  @override
  Future<String?> open() async => null;

  @override
  // the page's own camera ground shows through
  Widget preview() => const SizedBox.shrink();

  @override
  Future<String?> start() async {
    recording = true;
    return null;
  }

  @override
  Future<({String file, int seconds})?> stop() async {
    if (!recording) return null;
    recording = false;
    return (file: 'drawn-take.mp4', seconds: seconds);
  }

  @override
  Future<void> close() async {}
}
