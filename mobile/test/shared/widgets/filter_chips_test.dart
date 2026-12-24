import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/adaptive_layout.dart';
import 'package:reloop_mobile/shared/widgets/filter_chips.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

void main() {
  Widget buildTestWidget(Widget child) {
    return MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: child),
    );
  }

  testWidgets('ReLoopFilterChips renders its options', (WidgetTester tester) async {
    String? selectedOption;
    
    await tester.pumpWidget(buildTestWidget(
      ReLoopFilterChips(
        options: const ['A', 'B', 'C'],
        selected: selectedOption,
        onSelected: (val) {
          selectedOption = val;
        },
      )
    ));

    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('C'), findsOneWidget);

    await tester.tap(find.text('A'));
    expect(selectedOption, equals('A'));
  });

  testWidgets('labelOf shows a readable label but reports the raw value', (tester) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ReLoopFilterChips(
          options: const ['ACTIVE', 'SUSPENDED'],
          labelOf: (v) => v == 'ACTIVE' ? 'Aktif' : 'Ditangguhkan',
          onSelected: (v) => picked = v,
        ),
      ),
    ));

    expect(find.text('ACTIVE'), findsNothing);
    await tester.tap(find.text('Ditangguhkan'));
    expect(picked, 'SUSPENDED');
  });

  testWidgets('many options stay on one scrolling row', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(buildTestWidget(
      ReLoopFilterChips(
        allLabel: 'Semua peran',
        options: const ['Superadmin', 'Admin', 'Pengepul', 'Warga'],
        onSelected: (_) {},
      ),
    ));

    final first = tester.getCenter(find.text('Semua peran'));
    final last = tester.getCenter(find.text('Warga', skipOffstage: false));
    expect(last.dy, first.dy);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starts where the content of the page starts', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1240, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          ReLoopFilterChips(options: const ['A', 'B'], onSelected: (_) {}),
          const Expanded(child: SizedBox.expand()),
        ]),
      ),
    ));
    expect(tester.getTopLeft(find.byType(FilterChip).first).dx, (1240 - PageWidth.page) / 2);
  });
}
