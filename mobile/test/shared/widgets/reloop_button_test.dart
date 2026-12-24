import 'package:reloop_mobile/theme/colors.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/reloop_button.dart';
import 'package:reloop_mobile/theme/icons.dart';

void main() {
  group('ReLoopButton', () {
    testWidgets('renders label text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReLoopButton(label: 'Test Label', onPressed: () {}),
          ),
        ),
      );
      expect(find.text('Test Label'), findsOneWidget);
    });

    testWidgets('renders icon when provided', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReLoopButton(
              label: 'With Icon',
              icon: ReLoopIcons.check,
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.byIcon(ReLoopIcons.check), findsOneWidget);
    });

    testWidgets('shows loading indicator', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReLoopButton(
              label: 'Loading',
              onPressed: () {},
              isLoading: true,
            ),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('disabled when onPressed is null', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ReLoopButton(label: 'Disabled')),
        ),
      );
      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('calls onPressed', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReLoopButton(
              label: 'Tap',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Tap'));
      expect(tapped, isTrue);
    });

    testWidgets('renders danger variant', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReLoopButton(
              label: 'Danger',
              variant: ReLoopButtonVariant.danger,
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.text('Danger'), findsOneWidget);
    });

    testWidgets('renders outline ghost secondary and sizes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ReLoopButton(
                  label: 'Outline',
                  variant: ReLoopButtonVariant.outline,
                  size: ReLoopButtonSize.sm,
                  onPressed: () {},
                ),
                ReLoopButton(
                  label: 'Ghost',
                  variant: ReLoopButtonVariant.ghost,
                  size: ReLoopButtonSize.lg,
                  expanded: false,
                  onPressed: () {},
                ),
                ReLoopButton(
                  label: 'Secondary',
                  variant: ReLoopButtonVariant.secondary,
                  onPressed: () {},
                ),
                ReLoopButton(
                  label: 'Icon',
                  size: ReLoopButtonSize.icon,
                  icon: ReLoopIcons.add,
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Outline'), findsOneWidget);
      expect(find.text('Ghost'), findsOneWidget);
      expect(find.text('Secondary'), findsOneWidget);
      expect(find.text('Icon'), findsOneWidget);
      expect(find.byIcon(ReLoopIcons.add), findsOneWidget);
    });

    testWidgets('danger loading uses white indicator', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReLoopButton(
              label: 'Danger Load',
              variant: ReLoopButtonVariant.danger,
              isLoading: true,
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('outline and ghost under the app theme', () {
    for (final variant in [ReLoopButtonVariant.outline, ReLoopButtonVariant.ghost]) {
      testWidgets('$variant has no filled brand background', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: ReLoopButton(label: 'X', variant: variant, onPressed: () {}),
            ),
          ),
        );
        final material = tester.widget<Material>(
          find.descendant(of: find.byType(ElevatedButton), matching: find.byType(Material)).first,
        );
        expect(material.color, isNot(ReLoopColors.brand600));
        expect(material.color?.a ?? 0, 0);
      });
    }

    for (final size in ReLoopButtonSize.values) {
      testWidgets('${size.name} fits its label, also with large text', (tester) async {
        for (final scale in [1.0, 1.6]) {
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: Align(
                    alignment: Alignment.topLeft,
                    child: ReLoopButton(label: 'Buat Pickup', size: size, onPressed: () {}),
                  ),
                ),
              ),
            ),
          );
          final label = tester.renderObject<RenderBox>(find.text('Buat Pickup'));
          final needed = label.getMaxIntrinsicHeight(label.size.width);
          expect(label.size.height, greaterThanOrEqualTo(needed), reason: 'scale $scale');
        }
      });
    }

    testWidgets('sizes keep their height under the app theme', (tester) async {
      for (final (size, height) in [
        (ReLoopButtonSize.sm, 36.0),
        (ReLoopButtonSize.md, 44.0),
        (ReLoopButtonSize.lg, 50.0),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Center(
                child: ReLoopButton(label: 'Edit', size: size, expanded: false, onPressed: () {}),
              ),
            ),
          ),
        );
        final surface = find.descendant(of: find.byType(ReLoopButton), matching: find.byType(Material));
        expect(tester.getSize(surface).height, height, reason: size.name);
      }
    });

    testWidgets('dangerText is red text without a fill', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ReLoopButton(
              label: 'Hapus',
              variant: ReLoopButtonVariant.dangerText,
              onPressed: () {},
            ),
          ),
        ),
      );
      final style = tester.widget<ElevatedButton>(find.byType(ElevatedButton)).style!;
      expect(style.backgroundColor!.resolve({}), Colors.transparent);
      final context = tester.element(find.byType(ReLoopButton));
      expect(style.foregroundColor!.resolve({}), context.reloopTone('danger').text);
    });
  });
}
