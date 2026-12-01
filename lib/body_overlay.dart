import 'package:material_ui/material_ui.dart';

/// Draws an upper-body guide silhouette (head to hips) plus head/shoulder/hip lines so every progress photo is
/// framed the same way. [pose] is 'front', 'side' or 'back'.
class BodyOverlayPainter extends CustomPainter {
  final String pose;
  BodyOverlayPainter(this.pose);

  // Half outline of the body (right side), in units of figure height H.
  // x = offset from centre line, y = from top of head. Mirrored for left side.
  static const _frontHalf = <Offset>[
    Offset(0.028, 0.128), // neck
    Offset(0.030, 0.150),
    Offset(0.085, 0.168), // trapezius
    Offset(0.118, 0.190), // shoulder
    Offset(0.130, 0.250),
    Offset(0.140, 0.330), // upper arm
    Offset(0.150, 0.410), // elbow
    Offset(0.165, 0.480), // forearm
    Offset(0.175, 0.535), // hand outer
    Offset(0.155, 0.555), // fingertips
    Offset(0.140, 0.520), // hand inner
    Offset(0.125, 0.420),
    Offset(0.108, 0.330),
    Offset(0.098, 0.255), // armpit
    Offset(0.090, 0.320), // chest/lat
    Offset(0.078, 0.400), // waist
    Offset(0.092, 0.480), // hip
    Offset(0.090, 0.560),
    Offset(0.078, 0.710), // knee outer
    Offset(0.068, 0.800),
    Offset(0.052, 0.945), // ankle
    Offset(0.062, 0.985), // foot
    Offset(0.045, 1.000),
    Offset(0.018, 0.995),
    Offset(0.020, 0.945),
    Offset(0.026, 0.800),
    Offset(0.028, 0.710), // knee inner
    Offset(0.020, 0.600),
    Offset(0.000, 0.525), // crotch
  ];

  static const _sideHalf = <Offset>[
    Offset(0.030, 0.128),
    Offset(0.034, 0.150),
    Offset(0.058, 0.180),
    Offset(0.068, 0.240),
    Offset(0.070, 0.300),
    Offset(0.062, 0.400),
    Offset(0.070, 0.480),
    Offset(0.068, 0.560),
    Offset(0.052, 0.710),
    Offset(0.048, 0.800),
    Offset(0.036, 0.945),
    Offset(0.040, 0.985),
    Offset(0.030, 1.000),
    Offset(0.000, 1.000),
  ];

  /// Portion of the full-body outline shown (head to upper thigh).
  static const _cut = 0.60;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final top = size.height * 0.06;
    // Scale so head→hips fills the frame, but keep arms inside the width.
    final byHeight = (size.height - top) / _cut;
    final side = pose == 'side';
    // Same scale for every pose so you stand at the same distance each time.
    // (In the side pose the outstretched arm may run off the edge — that's fine.)
    final byWidth = (size.width * 0.47) / 0.18;
    final H = byHeight < byWidth ? byHeight : byWidth;
    final cx = side ? size.width * 0.40 : size.width / 2;
    double y(double f) => top + f * H;

    final guide = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 1.5;
    final soft = Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..strokeWidth = 1.2;
    _dashed(canvas, Offset(0, top), Offset(size.width, top), guide);
    _dashed(canvas, Offset(0, y(0.19)), Offset(size.width, y(0.19)), soft);
    _dashed(canvas, Offset(0, y(0.48)), Offset(size.width, y(0.48)), guide);
    _dashed(canvas, Offset(cx, 0), Offset(cx, size.height), soft);
    _label(canvas, 'top of head', Offset(8, top + 4));
    _label(canvas, 'shoulders', Offset(8, y(0.19) + 4));
    _label(canvas, 'waistband / hips', Offset(8, y(0.48) + 4));

    final half = pose == 'side' ? _sideHalf : _frontHalf;
    Offset p(Offset o, double sign) => Offset(cx + sign * o.dx * H, y(o.dy));
    final pts = <Offset>[
      ...half.map((o) => p(o, 1)),
      ...half.reversed.skip(1).map((o) => p(o, -1)),
    ];

    var body = _smoothClosed(pts);
    if (side) {
      // Arm stretched straight out in front at shoulder height.
      final arm = Path()
        ..moveTo(cx + 0.02 * H, y(0.172))
        ..lineTo(cx + 0.30 * H, y(0.178))
        ..quadraticBezierTo(cx + 0.355 * H, y(0.180), cx + 0.365 * H, y(0.200))
        ..quadraticBezierTo(cx + 0.355 * H, y(0.222), cx + 0.30 * H, y(0.218))
        ..lineTo(cx + 0.05 * H, y(0.225))
        ..lineTo(cx + 0.02 * H, y(0.24))
        ..close();
      body = Path.combine(PathOperation.union, body, arm);
    }
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.08);
    final stroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawPath(body, fill);
    canvas.drawPath(body, stroke);

    final headCenter = Offset(cx + (pose == 'side' ? 0.012 * H : 0), y(0.065));
    final head = Rect.fromCenter(
      center: headCenter,
      width: 0.095 * H,
      height: 0.128 * H,
    );
    canvas.drawOval(head, fill);
    canvas.drawOval(head, stroke);
  }

  Path _smoothClosed(List<Offset> pts) {
    final path = Path();
    final n = pts.length;
    Offset mid(Offset a, Offset b) =>
        Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    path.moveTo(mid(pts[n - 1], pts[0]).dx, mid(pts[n - 1], pts[0]).dy);
    for (var i = 0; i < n; i++) {
      final cur = pts[i];
      final next = pts[(i + 1) % n];
      final m = mid(cur, next);
      path.quadraticBezierTo(cur.dx, cur.dy, m.dx, m.dy);
    }
    path.close();
    return path;
  }

  void _dashed(Canvas c, Offset a, Offset b, Paint p) {
    const dash = 8.0, gap = 6.0;
    final d = (b - a);
    final len = d.distance;
    final dir = d / len;
    var t = 0.0;
    while (t < len) {
      final e = (t + dash).clamp(0, len).toDouble();
      c.drawLine(a + dir * t, a + dir * e, p);
      t += dash + gap;
    }
  }

  void _label(Canvas c, String s, Offset at) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at);
  }

  @override
  bool shouldRepaint(covariant BodyOverlayPainter old) => old.pose != pose;
}
