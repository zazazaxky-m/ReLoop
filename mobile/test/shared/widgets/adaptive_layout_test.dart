import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/adaptive_layout.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

void main() {
  Future<void> pump(WidgetTester tester, Size size, Widget body) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: Scaffold(body: body)));
  }

  Widget card(int i, {double height = 60}) =>
      SizedBox(key: ValueKey(i), height: height, child: Text('kartu $i'));

  Rect rect(WidgetTester tester, int i) => tester.getRect(find.byKey(ValueKey(i)));

  test('the menu moves to the side on tablets, not on a phone held sideways', () {
    expect(hasSideNavigation(const Size(800, 1280)), isTrue);
    expect(hasSideNavigation(const Size(1180, 820)), isTrue);
    expect(hasSideNavigation(const Size(744, 1133)), isTrue);
    expect(hasSideNavigation(const Size(393, 852)), isFalse);
    expect(hasSideNavigation(const Size(932, 430)), isFalse);
  });

  group('PageListView', () {
    testWidgets('fills a phone up to its padding', (tester) async {
      await pump(tester, const Size(393, 852),
          PageListView(padding: const EdgeInsets.all(16), children: [card(0)]));
      expect(rect(tester, 0), const Rect.fromLTWH(16, 16, 361, 60));
    });

    testWidgets('keeps the content in the middle of a wide screen', (tester) async {
      await pump(
        tester,
        const Size(1400, 900),
        PageListView(
          padding: const EdgeInsets.all(16),
          maxWidth: PageWidth.form,
          children: [card(0)],
        ),
      );
      expect(rect(tester, 0).width, PageWidth.form - 32);
      expect(rect(tester, 0).center.dx, 700);
    });

    testWidgets('scrolls from the empty sides, where the thumbs are', (tester) async {
      await pump(
        tester,
        const Size(1400, 900),
        PageListView(
          maxWidth: PageWidth.form,
          children: [for (var i = 0; i < 40; i++) card(i)],
        ),
      );
      await tester.dragFrom(const Offset(20, 600), const Offset(0, -300));
      await tester.pump();
      expect(rect(tester, 10).top, lessThan(400));
    });

    testWidgets('builds a long card grid only as far as it is seen', (tester) async {
      await pump(
        tester,
        const Size(1180, 820),
        PageListView(children: [
          CardGrid(children: [for (var i = 0; i < 400; i++) card(i)]),
        ]),
      );
      expect(find.byKey(const ValueKey(0)), findsOneWidget);
      expect(find.byKey(const ValueKey(399)), findsNothing);
    });
  });

  group('CardGrid', () {
    testWidgets('is a plain list on a phone', (tester) async {
      await pump(tester, const Size(393, 852),
          PageListView(padding: const EdgeInsets.all(16), children: [
            CardGrid(children: [card(0), card(1)]),
          ]));
      expect(rect(tester, 1).top, rect(tester, 0).bottom);
      expect(rect(tester, 1).width, 361);
    });

    testWidgets('puts cards side by side on a tablet', (tester) async {
      await pump(tester, const Size(712, 1280),
          PageListView(padding: const EdgeInsets.all(16), children: [
            CardGrid(children: [card(0), card(1), card(2)]),
          ]));
      expect(rect(tester, 1).top, rect(tester, 0).top);
      expect(rect(tester, 1).left, rect(tester, 0).right + 8);
      expect(rect(tester, 2).left, rect(tester, 0).left);
      expect(rect(tester, 2).width, rect(tester, 0).width);
    });

    testWidgets('makes cards in a row equally tall, unless told not to', (tester) async {
      Widget grid({required bool equalHeights}) => PageListView(children: [
            CardGrid(equalHeights: equalHeights, children: [
              Container(key: const ValueKey(0), child: const SizedBox(height: 60)),
              Container(key: const ValueKey(1), child: const SizedBox(height: 140)),
            ]),
          ]);
      await pump(tester, const Size(712, 1280), grid(equalHeights: true));
      expect(rect(tester, 0).height, 140);
      await pump(tester, const Size(712, 1280), grid(equalHeights: false));
      expect(rect(tester, 0).height, 60);
    });

    testWidgets('works as a sliver', (tester) async {
      await pump(
        tester,
        const Size(712, 1280),
        CustomScrollView(slivers: [
          SliverCardGrid(itemCount: 3, itemBuilder: (_, i) => card(i)),
        ]),
      );
      expect(rect(tester, 1).top, rect(tester, 0).top);
      expect(rect(tester, 2).top, greaterThan(rect(tester, 0).top));
    });
  });

  testWidgets('a page control fills a phone but not a tablet', (tester) async {
    Widget page() => PageListView(
          padding: const EdgeInsets.all(16),
          children: [PageControl(child: card(0))],
        );
    await pump(tester, const Size(393, 852), page());
    expect(rect(tester, 0).width, 361);
    await pump(tester, const Size(800, 1280), page());
    expect(rect(tester, 0).width, 320);
    expect(rect(tester, 0).left, 16);
  });
}
