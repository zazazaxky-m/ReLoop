import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/widgets.dart';

/// The lime ribbon around the bottle, with the same shape as on the landing
/// page (`components/landing/editorial/ribbon-geometry.js`): a tail from the
/// lower left that winds around the bottle. The shape stands still; light runs
/// along it.
///
/// Coordinates are those of the landing page's plate of [plate] in size.
class RibbonShape {
  RibbonShape._() {
    final points = [for (var i = 0; i <= _segments; i++) _pointAt(i / _segments)];
    for (var i = 0; i < points.length; i++) {
      final before = points[math.max(0, i - 1)].at;
      final after = points[math.min(_segments, i + 1)].at;
      final along = after - before;
      final length = along.distance == 0 ? 1.0 : along.distance;
      points[i].normal = Offset(-along.dy, along.dx) / length;
    }

    // Split the coil where it passes from the front of the bottle to the back.
    var run = [points.first];
    void close() => (run[run.length ~/ 2].depth >= 0 ? front : coilBack)
        .addPath(_outline(run), Offset.zero);
    for (var i = 1; i < points.length; i++) {
      final last = points[i - 1], point = points[i];
      if ((point.depth >= 0) != (last.depth >= 0)) {
        final crossing = _RibbonPoint.lerp(last, point, last.depth / (last.depth - point.depth));
        run.add(crossing);
        close();
        run = [crossing, point];
      } else {
        run.add(point);
      }
    }
    close();

    final tailLine = Path()
      ..moveTo(-12, 734)
      ..cubicTo(118, 790, 307, 812, 421, 663)
      ..cubicTo(446, 637, 476, 618, 500, 610);
    final tailMetric = tailLine.computeMetrics().single;
    tail = _outline([
      for (var i = 0; i <= 80; i++)
        () {
          final tangent = tailMetric.getTangentForOffset(tailMetric.length * i / 80)!;
          return _RibbonPoint(tangent.position, 0, 10.5)
            ..normal = Offset(-tangent.vector.dy, tangent.vector.dx);
        }(),
    ]);

    // From the tail into the hidden lower end, then up the coil to its tip and
    // out. Front and back share this route, so the light passes from one to
    // the other without a jump.
    final end = points.last.at;
    final route = Path.from(tailLine)..cubicTo(545, 590, 602, 555, end.dx, end.dy);
    for (final point in points.reversed) {
      route.lineTo(point.at.dx, point.at.dy);
    }
    route
      ..cubicTo(920, 250, 915, 170, 949, 138)
      ..cubicTo(995, 152, 1065, 192, 1093, 230);
    _route = route.computeMetrics().single;
  }

  static final instance = RibbonShape._();

  static const plate = Size(1122, 800);
  static const _segments = 180;

  /// The parts of the ribbon in front of the bottle and behind it.
  final front = Path();
  final coilBack = Path();
  late final Path tail;
  late final Path back = Path()
    ..addPath(tail, Offset.zero)
    ..addPath(coilBack, Offset.zero);

  late final PathMetric _route;

  /// The lit stretches of the route at [phase], from 0 to 1. There are two
  /// lights, half the route apart, so 1 looks the same as 0.
  List<Path> highlights(double phase) {
    final gap = _route.length / 2, length = _route.length * .09;
    return [
      for (var i = -1; i <= 1; i++)
        if ((phase + i) * gap + length > 0 && (phase + i) * gap < _route.length)
          _route.extractPath((phase + i) * gap, (phase + i) * gap + length),
    ];
  }

  static _RibbonPoint _pointAt(double t) {
    const start = -2 * math.pi, end = .45 * math.pi;
    final turn = start + (end - start) * t;
    final double y, radius;
    if (turn < -math.pi) {
      final u = (turn + 2 * math.pi) / math.pi;
      y = 285 + 215 * u;
      radius = 110 + 115 * u;
    } else if (turn <= 0) {
      final u = (turn + math.pi) / math.pi;
      y = 500 + 70 * u;
      radius = 225 - 85 * u;
    } else {
      final u = turn / math.pi;
      y = 570 + 10 * u;
      radius = 140 + 15 * u;
    }
    final depth = -math.sin(turn), cross = math.cos(turn);
    final behind = (-depth / .5).clamp(0.0, 1.0);
    final bend = -40 * depth + 46 * depth * behind * behind * (3 - 2 * behind);
    return _RibbonPoint(
      Offset(830 - .6 * (y - 260) + radius * cross + bend, y + 40 * cross + 40 * depth),
      depth,
      (9 + math.max(0, depth) * 2) * math.min(1, math.min(t / .045, (1 - t) / .065)),
    );
  }

  static Path _outline(List<_RibbonPoint> points) => Path()
    ..addPolygon([
      for (final point in points) point.at + point.normal * point.halfWidth,
      for (final point in points.reversed) point.at - point.normal * point.halfWidth,
    ], true);
}

class _RibbonPoint {
  _RibbonPoint(this.at, this.depth, this.halfWidth);

  final Offset at;

  /// Positive in front of the bottle, negative behind it.
  final double depth;
  final double halfWidth;
  Offset normal = Offset.zero;

  static _RibbonPoint lerp(_RibbonPoint a, _RibbonPoint b, double t) => _RibbonPoint(
        Offset.lerp(a.at, b.at, t)!,
        a.depth + (b.depth - a.depth) * t,
        a.halfWidth + (b.halfWidth - a.halfWidth) * t,
      )..normal = Offset.lerp(a.normal, b.normal, t)!;
}

/// Paints the part of the ribbon [inFront] of the bottle or the part behind
/// it, with the light at [phase]. Without a phase there is no light.
class RibbonPainter extends CustomPainter {
  RibbonPainter({required this.inFront, this.phase}) : super(repaint: phase);

  final bool inFront;
  final Animation<double>? phase;

  static const _lime = Color(0xFFD6FA32);
  static const _limeBehind = Color(0xFFC7ED29);
  static final _light = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 30
    ..strokeCap = StrokeCap.round
    ..color = const Color(0x9EF2FF9E);

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RibbonShape.instance;
    canvas.scale(size.width / RibbonShape.plate.width);
    if (inFront) {
      canvas.drawPath(shape.front, Paint()..color = _lime);
    } else {
      canvas
        ..drawPath(shape.tail, Paint()..color = _lime)
        ..drawPath(shape.coilBack, Paint()..color = _limeBehind);
    }
    final phase = this.phase;
    if (phase == null) return;
    canvas.clipPath(inFront ? shape.front : shape.back);
    for (final light in shape.highlights(phase.value)) {
      canvas.drawPath(light, _light);
    }
  }

  @override
  bool shouldRepaint(RibbonPainter oldDelegate) =>
      inFront != oldDelegate.inFront || phase != oldDelegate.phase;
}
