import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/quick_action.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/theme/icons.dart';

QuickAction _action(String title) => QuickAction(
      icon: ReLoopIcons.campaign,
      title: title,
      onTap: () {},
    );

Future<void> _pump(WidgetTester tester, {required double width, double textScale = 1}) async {
  await tester.binding.setSurfaceSize(Size(width, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: QuickActionGrid(
              spacing: 10,
              children: [for (final t in ['Campaign', 'Mitra', 'Jenis & Tarif', 'Trip', 'Audit']) _action(t)],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('rows size to their content: no overflow on a narrow phone with large text',
      (tester) async {
    await _pump(tester, width: 320, textScale: 1.3);
    expect(tester.takeException(), isNull);
    expect(find.byType(QuickAction), findsNWidgets(5));
  });

  testWidgets('lays children out four per row', (tester) async {
    await _pump(tester, width: 411);
    final first = tester.getTopLeft(find.text('Campaign'));
    final fourth = tester.getTopLeft(find.text('Trip'));
    final fifth = tester.getTopLeft(find.text('Audit'));
    expect(fourth.dy, first.dy);
    expect(fifth.dy, greaterThan(first.dy));
    expect(tester.takeException(), isNull);
  });

  double? sizeOf(WidgetTester tester, String title) =>
      tester.widget<Text>(find.text(title)).style?.fontSize;

  testWidgets('titles shrink together, so they all have the same size', (tester) async {
    await _pump(tester, width: 320, textScale: 1.3);
    final sizes = {
      for (final t in ['Campaign', 'Mitra', 'Jenis & Tarif', 'Trip', 'Audit']) sizeOf(tester, t),
    };
    expect(sizes, hasLength(1));
    expect(sizes.single, lessThan(13));
  });

  testWidgets('grids that belong together share one title size', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: Column(
              children: [
                for (final titles in [
                  ['Rekonsiliasi', 'Laporan'],
                  ['Profil'],
                ])
                  QuickActionGrid(
                    fitTitles: const ['Rekonsiliasi', 'Laporan', 'Profil'],
                    children: [for (final t in titles) _action(t)],
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(sizeOf(tester, 'Profil'), sizeOf(tester, 'Rekonsiliasi'));
    expect(sizeOf(tester, 'Profil'), lessThan(13));
  });
}
