import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/colors.dart';
import '../../theme/dimens.dart';

/// The square to aim with, over a camera picture. It shrinks with the picture,
/// so it never covers what stands beside it.
class ScanFrame extends StatelessWidget {
  const ScanFrame({super.key, this.child});

  /// Shown inside the square, such as a moving line.
  final Widget? child;

  static const double _largest = 260;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.biggest.shortestSide - 2 * ReLoopSpacing.md;
        final size = math.max(0.0, math.min(_largest, room));
        return CustomPaint(
          painter: _ScanFramePainter(size: size, color: ReLoopColors.brand400),
          child: Center(
            child: SizedBox.square(
              key: const Key('scan-reticle'),
              dimension: size,
              child: child == null ? null : ClipRRect(borderRadius: ReLoopRadius.brLg, child: child),
            ),
          ),
        );
      },
    );
  }
}

class _ScanFramePainter extends CustomPainter {
  _ScanFramePainter({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  void paint(Canvas canvas, Size picture) {
    final center = Offset(picture.width / 2, picture.height / 2);
    final cutout = Rect.fromCenter(
      center: center,
      width: size,
      height: size,
    );
    const double r = ReLoopRadius.lg;
    final rrect = RRect.fromRectAndRadius(cutout, const Radius.circular(r));

    final dimPath = Path()
      ..addRect(Offset.zero & picture)
      ..addRRect(rrect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(dimPath, Paint()..color = Colors.black.withValues(alpha: 0.55));

    const double len = 26;
    final markerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final topLeft = Path()
      ..moveTo(cutout.left, cutout.top + r + len)
      ..lineTo(cutout.left, cutout.top + r)
      ..quadraticBezierTo(cutout.left, cutout.top, cutout.left + r, cutout.top)
      ..lineTo(cutout.left + r + len, cutout.top);

    final topRight = Path()
      ..moveTo(cutout.right - r - len, cutout.top)
      ..lineTo(cutout.right - r, cutout.top)
      ..quadraticBezierTo(cutout.right, cutout.top, cutout.right, cutout.top + r)
      ..lineTo(cutout.right, cutout.top + r + len);

    final bottomRight = Path()
      ..moveTo(cutout.right, cutout.bottom - r - len)
      ..lineTo(cutout.right, cutout.bottom - r)
      ..quadraticBezierTo(
          cutout.right, cutout.bottom, cutout.right - r, cutout.bottom)
      ..lineTo(cutout.right - r - len, cutout.bottom);

    final bottomLeft = Path()
      ..moveTo(cutout.left + r + len, cutout.bottom)
      ..lineTo(cutout.left + r, cutout.bottom)
      ..quadraticBezierTo(
          cutout.left, cutout.bottom, cutout.left, cutout.bottom - r)
      ..lineTo(cutout.left, cutout.bottom - r - len);

    canvas
      ..drawPath(topLeft, markerPaint)
      ..drawPath(topRight, markerPaint)
      ..drawPath(bottomRight, markerPaint)
      ..drawPath(bottomLeft, markerPaint);
  }

  @override
  bool shouldRepaint(covariant _ScanFramePainter oldDelegate) =>
      oldDelegate.size != size || oldDelegate.color != color;
}
