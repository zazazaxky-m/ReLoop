import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:reloop_mobile/core/api_client.dart';
import 'package:reloop_mobile/shared/widgets/promo_carousel.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/theme/icons.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient mockApi;

  setUp(() {
    mockApi = MockApiClient();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => '.',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async => true,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      null,
    );
  });

  Widget wrap(Widget child, {List<RouteBase> extraRoutes = const []}) {
    return MultiProvider(
      providers: [Provider<ApiClient>.value(value: mockApi)],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (_, __) => Scaffold(body: child)),
            GoRoute(
              path: '/wallet',
              builder: (_, __) => const Scaffold(body: Text('Wallet route')),
            ),
            ...extraRoutes,
          ],
        ),
      ),
    );
  }

  testWidgets('shows placeholder when API fails', (tester) async {
    when(() => mockApi.get('/api/public/hero-slides')).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/api/public/hero-slides'),
        type: DioExceptionType.connectionError,
      ),
    );

    await tester.pumpWidget(wrap(const PromoCarousel()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byIcon(ReLoopIcons.machine), findsOneWidget);
  });

  testWidgets('renders slides from API and opens internal href', (tester) async {
    when(() => mockApi.get('/api/public/hero-slides')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/public/hero-slides'),
        statusCode: 200,
        data: {
          'slides': [
            {
              'id': 's1',
              'title': 'Promo Saldo',
              'imageUrl': '/uploads/a.jpg',
              'href': '/wallet',
            },
            {
              'id': 's2',
              'title': 'Promo External',
              'imageUrl': 'https://example.com/b.jpg',
              'href': 'https://example.com',
            },
          ],
        },
      ),
    );

    await tester.pumpWidget(wrap(const PromoCarousel()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(PageView), findsOneWidget);
    expect(find.bySemanticsLabel('Promo Saldo'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Promo Saldo'));
    await tester.pumpAndSettle();
    expect(find.text('Wallet route'), findsOneWidget);
  });

  testWidgets('auto-advances when multiple slides', (tester) async {
    when(() => mockApi.get('/api/public/hero-slides')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/public/hero-slides'),
        statusCode: 200,
        data: {
          'slides': [
            {
              'title': 'A',
              'imageUrl': 'https://example.com/a.jpg',
              'href': '',
            },
            {
              'title': 'B',
              'imageUrl': 'https://example.com/b.jpg',
              'href': '',
            },
          ],
        },
      ),
    );

    await tester.pumpWidget(wrap(const PromoCarousel()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(PageView), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('opens external https href via url_launcher', (tester) async {
    when(() => mockApi.get('/api/public/hero-slides')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/public/hero-slides'),
        statusCode: 200,
        data: {
          'slides': [
            {
              'title': 'External',
              'imageUrl': 'https://example.com/b.jpg',
              'href': 'https://example.com/promo',
            },
          ],
        },
      ),
    );

    await tester.pumpWidget(wrap(const PromoCarousel()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.bySemanticsLabel('External'));
    await tester.pumpAndSettle();
  });

  testWidgets('banner height is capped on wide screens', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    when(() => mockApi.get('/api/public/hero-slides')).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/api/public/hero-slides'),
        type: DioExceptionType.connectionError,
      ),
    );

    await tester.pumpWidget(wrap(const PromoCarousel()));
    await tester.pump();

    expect(tester.getSize(find.byType(PromoCarousel)).height, lessThanOrEqualTo(180));
  });

  group('size', () {
    Future<Rect> bannerAt(WidgetTester tester, Size size) async {
      when(() => mockApi.get('/api/public/hero-slides')).thenThrow(
        DioException(requestOptions: RequestOptions(path: '/api/public/hero-slides')),
      );
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(wrap(
        // A menu at the side, like in the app on a tablet.
        Row(children: [
          if (size.shortestSide >= 600) const SizedBox(width: 92),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: const [PromoCarousel()],
            ),
          ),
        ]),
      ));
      await tester.pump();
      return tester.getRect(find.ancestor(
        of: find.byIcon(ReLoopIcons.machine),
        matching: find.byType(DecoratedBox),
      ).first);
    }

    testWidgets('runs from edge to edge on a phone', (tester) async {
      expect(await bannerAt(tester, const Size(393, 852)),
          const Rect.fromLTWH(0, 0, 393, 393 / 2.4));
    });

    testWidgets('stays next to the menu on a tablet', (tester) async {
      final banner = await bannerAt(tester, const Size(800, 1280));
      expect(banner.left, 92 + 16);
      expect(banner.right, 800 - 16);
    });
  });

  group('banner', () {
    void serve({String href = ''}) {
      when(() => mockApi.get('/api/public/hero-slides')).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/api/public/hero-slides'),
          data: {
            'slides': [
              {
                'title': 'Setor sampah, kumpulkan reward.',
                'description': 'Temukan mesin dan program ReLoop di sekitar Anda.',
                'imageUrl': '/uploads/a.jpg',
                'href': href,
              },
            ],
          },
        ),
      );
    }

    Future<void> show(WidgetTester tester, Size size, {double textScale = 1}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(wrap(const Align(alignment: Alignment.topCenter, child: PromoCarousel())));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    // Android 11+ hides other apps from canLaunchUrl, so it says no although a
    // browser is there.
    testWidgets('opens a web link without asking whether that is possible', (tester) async {
      final launched = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          if (call.method != 'launch') return false;
          launched.add((call.arguments as Map)['url']);
          return true;
        },
      );
      serve(href: 'https://example.com/promo');
      await show(tester, const Size(360, 800));
      await tester.tap(find.byType(PageView));
      await tester.pump();

      expect(launched, ['https://example.com/promo']);
    });

    testWidgets('says so when a web link does not open', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async => false,
      );
      serve(href: 'https://example.com/promo');
      await show(tester, const Size(360, 800));
      await tester.tap(find.byType(PageView));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Tautan tidak bisa dibuka.'), findsOneWidget);
    });

    // The photos are 5:4. Wider than 2.4:1 the frame cuts off people's heads.
    for (final (name, size) in [
      ('phone', const Size(360, 800)),
      ('phone held sideways', const Size(800, 360)),
      ('small tablet', const Size(600, 960)),
      ('tablet', const Size(1280, 800)),
    ]) {
      testWidgets('does not crop its photo to a strip on a $name', (tester) async {
        serve();
        await show(tester, size);
        final photo = tester.getSize(find.byType(CachedNetworkImage));
        expect(photo.width / photo.height, lessThanOrEqualTo(2.41));
      });
    }

    testWidgets('leaves room for the page on a phone held sideways', (tester) async {
      serve();
      await show(tester, const Size(800, 360));
      expect(tester.getSize(find.byType(PromoCarousel)).height, lessThanOrEqualTo(360 / 3));
    });

    testWidgets('fills the space beside the photo with its text', (tester) async {
      serve();
      await show(tester, const Size(1280, 800));
      expect(find.text('Setor sampah, kumpulkan reward.'), findsOneWidget);
      expect(find.text('Temukan mesin dan program ReLoop di sekitar Anda.'), findsOneWidget);
    });

    testWidgets('fits its text at twice the text size', (tester) async {
      serve();
      await show(tester, const Size(800, 360), textScale: 2);
      expect(tester.takeException(), isNull);
    });
  });
}
