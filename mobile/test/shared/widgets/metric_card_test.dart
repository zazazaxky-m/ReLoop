import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/metric_card.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/theme/colors.dart';
import 'package:reloop_mobile/theme/icons.dart';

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
        const MetricCard(label: 'Total Mesin', value: '2', icon: ReLoopIcons.machine),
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
      const MetricCard(label: 'Mesin Penuh', value: '1', icon: ReLoopIcons.item, emphasis: true),
    );

    expect(decorations(tester).single.color, ReLoopColors.ink);
    expect(tester.widget<Text>(find.text('1')).style?.color, ReLoopColors.lime);
  });

  testWidgets('a long amount shrinks instead of being cut', (tester) async {
    await pump(
      tester,
      const MetricCard(label: 'Saldo tersedia', value: 'Rp12.345.678.900', icon: ReLoopIcons.wallet),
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
      const MetricCard(label: 'Menunggu pemeriksaan', value: 'Rp200', icon: ReLoopIcons.waiting),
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
  });

  /// The label as drawn, with the width of its longest word.
  (RenderParagraph, double) labelOf(WidgetTester tester, String label) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(label), matching: find.byType(RichText)),
    );
    return (paragraph, paragraph.getMinIntrinsicWidth(double.infinity));
  }

  testWidgets('a long word in a label of several words is not broken', (tester) async {
    await pump(
      tester,
      const MetricCard(label: 'Menunggu pemeriksaan', value: 'Rp200', icon: ReLoopIcons.waiting),
      width: 150,
    );

    final (label, longestWord) = labelOf(tester, 'Menunggu pemeriksaan');
    expect(longestWord, lessThanOrEqualTo(label.constraints.maxWidth));
    expect(label.didExceedMaxLines, isFalse);
  });

  testWidgets('labels in MetricRows shrink together', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: Align(
          child: SizedBox(
            width: 320,
            child: MetricRows(columns: 3, children: [
              MetricCard(label: 'Aktif', value: '3'),
              MetricCard(label: 'Total', value: '3'),
              MetricCard(label: 'Ditangguhkan', value: '0'),
            ]),
          ),
        ),
      ),
    ));

    final sizes = {
      for (final label in ['Aktif', 'Total', 'Ditangguhkan'])
        tester.widget<Text>(find.text(label)).style!.fontSize,
    };
    expect(sizes, hasLength(1));
    expect(sizes.single, lessThan(13));
    final (label, longestWord) = labelOf(tester, 'Ditangguhkan');
    expect(longestWord, lessThanOrEqualTo(label.constraints.maxWidth));
  });

  testWidgets('MetricRows keeps cards in a row equally tall', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: Align(
          child: SizedBox(
            width: 460,
            child: MetricRows(children: [
              MetricCard(label: 'Tersedia', value: 'Rp1', icon: ReLoopIcons.wallet),
              MetricCard(label: 'Menunggu pemeriksaan', value: 'Rp2', icon: ReLoopIcons.waiting),
              MetricCard(label: 'Dibayar', value: 'Rp3', icon: ReLoopIcons.redemption),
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

  group('MetricRows on wider screens', () {
    Future<List<int>> rowsAt(WidgetTester tester, double width, int count, {bool fillLastRow = false}) async {
      await tester.binding.setSurfaceSize(Size(width, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: MetricRows(
              fillLastRow: fillLastRow,
              children: [for (var i = 0; i < count; i++) MetricCard(label: 'Angka $i', value: '$i')],
            ),
          ),
        ),
      ));
      final perRow = <double, int>{};
      for (var i = 0; i < count; i++) {
        final top = tester.getTopLeft(find.byType(MetricCard).at(i)).dy;
        perRow[top] = (perRow[top] ?? 0) + 1;
      }
      return perRow.values.toList();
    }

    testWidgets('use more columns, without gaps where possible', (tester) async {
      expect(await rowsAt(tester, 361, 4), [2, 2]);
      expect(await rowsAt(tester, 361, 3), [2, 1]);
      expect(await rowsAt(tester, 680, 4), [4]);
      expect(await rowsAt(tester, 680, 6), [3, 3]);
      expect(await rowsAt(tester, 1008, 3), [3]);
      expect(await rowsAt(tester, 1008, 5), [2, 2, 1]);
    });

    testWidgets('can stretch a last card that stands alone', (tester) async {
      expect(await rowsAt(tester, 361, 3, fillLastRow: true), [2, 1]);
      expect(tester.getSize(find.byType(MetricCard).last).width, 361);
    });
  });
}
