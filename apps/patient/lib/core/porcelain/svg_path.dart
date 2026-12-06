import 'dart:ui' show Offset, Path, Radius;

/// Reads an SVG path's `d` attribute into a Flutter [Path], so Porcelain's icons and marks are drawn from the very
/// path data on the founder's boards (`docs/design/porcelain/canvas`). Supports every command (M L H V C S Q T A Z,
/// absolute and relative).
Path parseSvgPath(String d) {
  final tokens = RegExp(r'[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?')
      .allMatches(d)
      .map((m) => m.group(0)!)
      .toList();
  final path = Path();
  var i = 0;
  var cmd = '';
  var x = 0.0, y = 0.0; // current point
  var sx = 0.0, sy = 0.0; // start of the current subpath
  double? cx2, cy2; // last cubic control (for S)
  double? qx, qy; // last quadratic control (for T)

  bool isCmd(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  double n() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    if (isCmd(tokens[i])) {
      cmd = tokens[i++];
    } else if (cmd.isEmpty) {
      throw FormatException('path data starts without a command', d);
    }
    final rel = cmd == cmd.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    switch (cmd.toUpperCase()) {
      case 'M':
        x = ox + n();
        y = oy + n();
        sx = x;
        sy = y;
        path.moveTo(x, y);
        cmd = rel ? 'l' : 'L'; // following pairs are line-tos
        cx2 = cy2 = qx = qy = null;
      case 'L':
        x = ox + n();
        y = oy + n();
        path.lineTo(x, y);
        cx2 = cy2 = qx = qy = null;
      case 'H':
        x = ox + n();
        path.lineTo(x, y);
        cx2 = cy2 = qx = qy = null;
      case 'V':
        y = oy + n();
        path.lineTo(x, y);
        cx2 = cy2 = qx = qy = null;
      case 'C':
        final x1 = ox + n(), y1 = oy + n(), x2 = ox + n(), y2 = oy + n();
        x = ox + n();
        y = oy + n();
        path.cubicTo(x1, y1, x2, y2, x, y);
        cx2 = x2;
        cy2 = y2;
        qx = qy = null;
      case 'S':
        final x1 = cx2 == null ? x : 2 * x - cx2;
        final y1 = cy2 == null ? y : 2 * y - cy2;
        final x2 = ox + n(), y2 = oy + n();
        x = ox + n();
        y = oy + n();
        path.cubicTo(x1, y1, x2, y2, x, y);
        cx2 = x2;
        cy2 = y2;
        qx = qy = null;
      case 'Q':
        final x1 = ox + n(), y1 = oy + n();
        x = ox + n();
        y = oy + n();
        path.quadraticBezierTo(x1, y1, x, y);
        qx = x1;
        qy = y1;
        cx2 = cy2 = null;
      case 'T':
        final x1 = qx == null ? x : 2 * x - qx;
        final y1 = qy == null ? y : 2 * y - qy;
        x = ox + n();
        y = oy + n();
        path.quadraticBezierTo(x1, y1, x, y);
        qx = x1;
        qy = y1;
        cx2 = cy2 = null;
      case 'A':
        final rx = n(), ry = n(), rot = n(), large = n() != 0, sweep = n() != 0;
        x = ox + n();
        y = oy + n();
        // SVG's sweep flag 1 runs clockwise on screen (y grows downwards), as Flutter's `clockwise` does.
        path.arcToPoint(
          Offset(x, y),
          radius: Radius.elliptical(rx, ry),
          rotation: rot,
          largeArc: large,
          clockwise: sweep,
        );
        cx2 = cy2 = qx = qy = null;
      case 'Z':
        path.close();
        x = sx;
        y = sy;
        cx2 = cy2 = qx = qy = null;
        cmd = ''; // numbers straight after Z are an error, never an endless loop
      default:
        throw FormatException('unknown path command $cmd', d);
    }
  }
  return path;
}
