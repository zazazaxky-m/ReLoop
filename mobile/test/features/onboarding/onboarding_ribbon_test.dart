import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/features/onboarding/onboarding_ribbon.dart';

void main() {
  final shape = RibbonShape.instance;

  void expectBounds(Rect actual, Rect expected) {
    expect(actual.left, closeTo(expected.left, .5));
    expect(actual.top, closeTo(expected.top, .5));
    expect(actual.right, closeTo(expected.right, .5));
    expect(actual.bottom, closeTo(expected.bottom, .5));
  }

  test('has the same outline as the ribbon on the web', () {
    // Bounds of `front` and `rear` from components/landing/editorial/ribbon-geometry.js.
    expectBounds(shape.front.getBounds(), const Rect.fromLTRB(450.25, 454, 792.35, 623.28));
    expectBounds(shape.coilBack.getBounds(), const Rect.fromLTRB(454.99, 323.99, 930.98, 615.41));
  });

  test('the highlight runs from the lower left to the upper right', () {
    final centers = [
      for (final phase in [.05, .45, .95]) shape.highlights(phase).last.getBounds().center,
    ];
    final first = shape.highlights(.05).first.getBounds().center;
    expect(first.dx, lessThan(150));
    expect(first.dy, greaterThan(700));
    expect(centers.last.dx, greaterThan(900));
    expect(centers.last.dy, lessThan(330));
  });

  test('the loop has no jump', () {
    Set<String> places(double phase) => {
          for (final path in shape.highlights(phase))
            if (!path.getBounds().isEmpty)
              '${path.getBounds().center.dx.round()},${path.getBounds().center.dy.round()}',
        };
    expect(places(1), places(0));
  });
}
