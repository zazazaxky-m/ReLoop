import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/metric_card.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/theme/colors.dart';

void main() {
  Future<void> pump(WidgetTester tester, MetricCard card, {ThemeData? theme, double width = 160}) {
    return tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(body: Align(child: SizedBox(width: width, child: card))),
    ));
  }

  List<BoxDecoration> decorations(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(
        find.descendant(of: find.byType(MetricCard), matching: find.byType(DecoratedBox)),
      )
      .map((box) => box.decoration)
      .whereType<BoxDecoration>()
      .toList();

  testWidgets('MetricCard renders label, value and icon', (tester) async {
    await pump(
      tester,
      const MetricCard(label: 'Total Poin', value: '100', hint: 'This is a hint', icon: Icons.star),
    );

    expect(find.text('Total Poin'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(find.text('This is a hint'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  for (final (name, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
    testWidgets('is a flat neutral card in $name mode', (tester) async {
      await pump(
        tester,
        const MetricCard(label: 'Total Mesin', value: '2', icon: Icons.recycling),
        theme: theme,
      );

      final context = tester.element(find.byType(MetricCard));
      final boxes = decorations(tester);
      expect(boxes, hasLength(1), reason: 'no boxed icon inside the card');
      expect(boxes.single.gradient, isNull);
      expect(boxes.single.boxShadow, isNull);
      expect(boxes.single.color, context.reloopSurfaceRaised);
      expect(tester.widget<Text>(find.text('2')).style?.color, context.reloopForeground);
    });
  }

  testWidgets('emphasis draws a lime value on ink', (tester) async {
    await pump(
      tester,
      const MetricCard(label: 'Mesin Penuh', value: '1', icon: Icons.inventory_2, emphasis: true),
    );

    expect(decorations(tester).single.color, ReLoopColors.ink);
    expect(tester.widget<Text>(find.text('1')).style?.color, ReLoopColors.lime);
  });

  testWidgets('a long amount shrinks instead of being cut', (tester) async {
    await pump(
      tester,
      const MetricCard(label: 'Saldo tersedia', value: 'Rp12.345.678.900', icon: Icons.wallet),
    );

    final value = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text('Rp12.345.678.900'), matching: find.byType(RichText)),
    );
    expect(value.didExceedMaxLines, isFalse);
    expect(tester.getRect(find.text('Rp12.345.678.900')).width, lessThanOrEqualTo(160));
  });

  testWidgets('a long label wraps instead of being cut', (tester) async {
    await pump(
      tester,
      const MetricCard(label: 'Menunggu pemeriksaan', value: 'Rp200', icon: Icons.hourglass_bottom),
      width: 220, // the test font is as wide as it is tall
    );

    final label = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text('Menunggu pemeriksaan'), matching: find.byType(RichText)),
    );
    expect(label.didExceedMaxLines, isFalse);
  });

  testWidgets('a one-word label shrinks instead of breaking inside the word', (tester) async {
    await pump(tester, const MetricCard(label: 'Ditangguhkan', value: '0'), width: 104);

    final label = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text('Ditangguhkan'), matching: find.byType(RichText)),
    );
    expect(label.size.width, greaterThanOrEqualTo(label.getMaxIntrinsicWidth(double.infinity)));
    // Rows measure the card before the label shrinks: no room for a second line.
    final measured =
        tester.renderObject<RenderBox>(find.byType(MetricCard)).getMaxIntrinsicHeight(104);
    await pump(tester, const MetricCard(label: 'Total', value: '0'), width: 104);
    expect(measured, closeTo(tester.getSize(find.byType(MetricCard)).height, 1));
  });

  testWidgets('MetricRows keeps cards in a row equally tall', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: Align(
          child: SizedBox(
            width: 460,
            child: MetricRows(children: [
              MetricCard(label: 'Tersedia', value: 'Rp1', icon: Icons.wallet),
              MetricCard(label: 'Menunggu pemeriksaan', value: 'Rp2', icon: Icons.hourglass_bottom),
              MetricCard(label: 'Dibayar', value: 'Rp3', icon: Icons.payments),
            ]),
          ),
        ),
      ),
    ));

    final cards = find.byType(MetricCard);
    expect(tester.getSize(cards.at(0)).height, tester.getSize(cards.at(1)).height);
    expect(tester.getSize(cards.at(2)).width, tester.getSize(cards.at(0)).width);
    expect(tester.getSize(cards.at(2)).height, lessThan(tester.getSize(cards.at(0)).height));
  });
}
