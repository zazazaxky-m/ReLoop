import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/reloop_card.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

void main() {
  group('ReLoopCard', () {
    testWidgets('renders child widget', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReLoopCard(child: const Text('Card Content')),
          ),
        ),
      );
      expect(find.text('Card Content'), findsOneWidget);
    });

    testWidgets('applies decoration', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReLoopCard(child: const SizedBox(height: 50)),
          ),
        ),
      );
      final container = tester.widget<Container>(find.byType(Container).first);
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.border, isNotNull);
      expect(decoration.borderRadius, isNotNull);
      expect(decoration.color, isNotNull);
    });
  });

  group('ReLoopCardTitle', () {
    testWidgets('renders title text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReLoopCardTitle(title: 'Card Title'),
          ),
        ),
      );
      expect(find.text('Card Title'), findsOneWidget);
    });
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets('is flat with readable text by default (${theme.brightness.name})', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: ReLoopCard(child: Text('Judul'))),
        ),
      );

      final box = tester.widget<Container>(find.byType(Container)).decoration as BoxDecoration;
      expect(box.boxShadow ?? const [], isEmpty);
      // Text that sets no colour is body text, not muted text.
      final style = DefaultTextStyle.of(tester.element(find.text('Judul'))).style;
      expect(style.color, theme.textTheme.titleMedium!.color);
    });
  }
}
