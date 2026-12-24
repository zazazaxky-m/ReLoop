import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/quick_action.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/theme/colors.dart';
import 'package:reloop_mobile/theme/icons.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child, {ThemeData? theme}) {
    return tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(body: Center(child: child)),
      ),
    );
  }

  testWidgets('shows its icon and title and reacts to a tap', (tester) async {
    var tapped = false;
    await pump(
      tester,
      QuickAction(icon: Icons.ac_unit, title: 'Salju', onTap: () => tapped = true),
    );

    expect(find.text('Salju'), findsOneWidget);
    expect(find.byIcon(Icons.ac_unit), findsOneWidget);
    await tester.tap(find.byType(QuickAction));
    expect(tapped, isTrue);
  });

  for (final dark in [false, true]) {
    testWidgets('is a flat neutral tile (${dark ? 'dark' : 'light'})', (tester) async {
      await pump(
        tester,
        const QuickAction(icon: Icons.ac_unit, title: 'Salju'),
        theme: dark ? AppTheme.dark : AppTheme.light,
      );

      final tile = tester
          .widgetList<DecoratedBox>(find.descendant(
            of: find.byType(QuickAction),
            matching: find.byType(DecoratedBox),
          ))
          .map((box) => box.decoration as BoxDecoration)
          .single;
      expect(tile.color, dark ? const Color(0xFF202A23) : ReLoopColors.surface);
      expect(tile.gradient, isNull);
      expect(tile.boxShadow ?? const [], isEmpty);
    });
  }

  testWidgets('a two-word title wraps instead of being cut', (tester) async {
    await pump(
      tester,
      const SizedBox(width: 86, child: QuickAction(icon: Icons.ac_unit, title: 'Tugas Pickup')),
    );

    final title = tester.renderObject<RenderBox>(find.text('Tugas Pickup'));
    expect(title.size.height, greaterThan(20));
  });

  testWidgets('is announced as a button with its title', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, QuickAction(icon: Icons.ac_unit, title: 'Salju', onTap: () {}));

    expect(
      tester.getSemantics(find.byType(QuickAction)),
      matchesSemantics(label: 'Salju', isButton: true, hasTapAction: true, isFocusable: true, hasFocusAction: true),
    );
    semantics.dispose();
  });

  testWidgets('a long word shrinks instead of breaking in the middle', (tester) async {
    Future<double> labelHeight(double width) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: const QuickAction(icon: ReLoopIcons.reconciliation, title: 'Rekonsiliasi'),
              ),
            ),
          ),
        ),
      );
      return tester.getSize(find.text('Rekonsiliasi')).height;
    }

    final oneLine = await labelHeight(400);
    expect(await labelHeight(80), lessThanOrEqualTo(oneLine));
  });
}
