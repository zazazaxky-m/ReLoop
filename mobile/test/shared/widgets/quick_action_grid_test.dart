import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/quick_action.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

QuickAction _action(String title) => QuickAction(
      icon: Icons.campaign_outlined,
      title: title,
      description: 'Kelola program campaign.',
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
}
