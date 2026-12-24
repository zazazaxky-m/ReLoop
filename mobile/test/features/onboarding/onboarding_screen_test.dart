import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:reloop_mobile/features/onboarding/onboarding_art.dart';
import 'package:reloop_mobile/features/onboarding/onboarding_ribbon.dart';
import 'package:reloop_mobile/features/onboarding/onboarding_screen.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/theme/dimens.dart';

const _titles = ['Botol bekasmu ada nilainya', 'Scan, lalu masukkan', 'Cairkan ke e-wallet'];

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(393, 852),
    double textScale = 1,
    bool reduceMotion = false,
    ThemeData? theme,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      initialLocation: '/onboarding',
      routes: [
        GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
        GoRoute(path: '/login', builder: (_, _) => const Scaffold(body: Text('LOGIN PAGE'))),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: theme ?? AppTheme.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: reduceMotion,
          ),
          child: child!,
        ),
      ),
    );
    // The ribbon on the first page never stops, so this cannot settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('starts with the bottle and what it is worth', (tester) async {
    await pumpApp(tester);

    expect(find.text(_titles[0]), findsOneWidget);
    expect(find.text('Lanjut'), findsOneWidget);
    expect(find.text('Lewati'), findsOneWidget);
  });

  testWidgets('Lanjut walks through the pages and Mulai opens login', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text(_titles[1]).hitTestable(), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text(_titles[2]).hitTestable(), findsOneWidget);
    expect(find.text('Lanjut'), findsNothing);

    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN PAGE'), findsOneWidget);
    expect(await const FlutterSecureStorage().read(key: 'onboarding_completed'), 'true');
  });

  testWidgets('Lewati jumps to the last page, where it is gone', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    expect(find.text(_titles[2]).hitTestable(), findsOneWidget);
    expect(find.text('Lewati').hitTestable(), findsNothing);
    expect(find.text('Mulai'), findsOneWidget);
  });

  testWidgets('the main button is wide and easy to hit', (tester) async {
    await pumpApp(tester);

    final button = tester.getSize(find.widgetWithText(ElevatedButton, 'Lanjut'));
    expect(button.width, greaterThan(300));
    expect(button.height, greaterThanOrEqualTo(ReLoopA11y.minTouchTarget));
  });

  testWidgets('the bottle ends up inside the opening of the machine', (tester) async {
    await pumpApp(tester);
    final before = tester.getRect(find.byKey(OnboardingArt.bottleKey));
    expect(before.height, greaterThan(200));

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    final machine = tester.getRect(find.byKey(OnboardingArt.machineKey));
    final bottle = tester.getRect(find.byKey(OnboardingArt.bottleKey));
    // Where the opening is in machine.webp.
    final opening = Rect.fromCenter(
      center: machine.topLeft + Offset(machine.width * .181, machine.height * .405),
      width: machine.width * .16,
      height: machine.height * .15,
    );
    expect(opening.contains(bottle.center), isTrue);
    expect(bottle.height, lessThanOrEqualTo(opening.height));
  });

  testWidgets('the artwork follows the finger', (tester) async {
    await pumpApp(tester);
    final start = tester.getRect(find.byKey(OnboardingArt.bottleKey));

    final gesture = await tester.startGesture(const Offset(300, 300));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump();

    final halfway = tester.getRect(find.byKey(OnboardingArt.bottleKey));
    expect(halfway.height, lessThan(start.height));
    expect(halfway.height, greaterThan(60));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the artwork never covers the text while swiping', (tester) async {
    await pumpApp(tester);
    final controller = tester.widget<PageView>(find.byType(PageView)).controller!;
    for (var step = 0; step <= 20; step++) {
      controller.jumpTo(393 * step / 10);
      await tester.pump();
      final art = [
        for (final piece in find
            .descendant(of: find.byType(OnboardingArt), matching: find.byType(Text))
            .evaluate())
          tester.getRect(find.byWidget(piece.widget)).bottom,
        if (find.byKey(OnboardingArt.bottleKey).evaluate().isNotEmpty)
          tester.getRect(find.byKey(OnboardingArt.bottleKey)).bottom,
      ];
      for (final title in _titles) {
        final text = find.text(title);
        if (text.evaluate().isEmpty) continue;
        for (final bottom in art) {
          expect(bottom, lessThanOrEqualTo(tester.getRect(text).top), reason: 'page ${step / 10}');
        }
      }
    }
  });

  testWidgets('light runs along the ribbon while the first page shows', (tester) async {
    await pumpApp(tester);
    expect(tester.hasRunningAnimations, isTrue);
    double phase() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<RibbonPainter>()
        .first
        .phase!
        .value;
    final before = phase();
    await tester.pump(const Duration(seconds: 1));
    expect(phase(), closeTo((before + .25) % 1, .01));

    // Nothing runs once the ribbon is off the screen.
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the ribbon stands still with reduced motion', (tester) async {
    await pumpApp(tester, reduceMotion: true);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('with reduced motion pages change at once', (tester) async {
    await pumpApp(tester, reduceMotion: true);

    await tester.tap(find.text('Lanjut'));
    await tester.pump();
    await tester.pump();

    expect(find.text(_titles[1]).hitTestable(), findsOneWidget);
    expect(find.text(_titles[0]).hitTestable(), findsNothing);
  });

  testWidgets('the last page shows a deposit in rupiah, marked as an example', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    expect(find.text('+ Rp300'), findsOneWidget);
    expect(find.text('CONTOH'), findsOneWidget);
    expect(find.text('GoPay'), findsOneWidget);
    expect(find.textContaining(RegExp('poin', caseSensitive: false)), findsNothing);
  });

  for (final (name, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
    testWidgets('fits a 320 px phone with large text ($name)', (tester) async {
      await pumpApp(tester, size: const Size(320, 640), textScale: 1.3, theme: theme);

      for (final title in _titles) {
        expect(tester.takeException(), isNull);
        final text = tester.getRect(find.text(title));
        final button = tester.getRect(find.byType(ElevatedButton));
        expect(text.left, greaterThanOrEqualTo(0));
        expect(text.bottom, lessThan(button.top));
        expect(button.bottom, lessThanOrEqualTo(640));
        if (title != _titles.last) {
          await tester.tap(find.text('Lanjut'));
          await tester.pumpAndSettle();
        }
      }
    });
  }

  testWidgets('screen readers get the text and not the artwork', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel(_titles[2]), findsOneWidget);
    expect(find.bySemanticsLabel('+ Rp300'), findsNothing);
    semantics.dispose();
  });
}
