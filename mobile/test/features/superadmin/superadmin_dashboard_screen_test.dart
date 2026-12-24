import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:reloop_mobile/core/api_client.dart';
import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/core/models.dart';
import 'package:reloop_mobile/features/superadmin/superadmin_dashboard_screen.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/shared/widgets/metric_card.dart';
import 'package:reloop_mobile/shared/widgets/promo_carousel.dart';
import 'package:reloop_mobile/shared/widgets/quick_action.dart';

import '../../helpers/test_helpers.dart';

class MockApiClient extends Mock implements ApiClient {}

class MockAuthProvider extends Mock implements AuthProvider {}

void main() {
  late MockApiClient mockApi;
  late MockAuthProvider mockAuth;
  void Function(FlutterErrorDetails)? previousOnError;

  setUp(() {
    previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final message = details.exceptionAsString();
      if (message.contains('RenderFlex overflowed') ||
          message.contains('A RenderFlex overflowed') ||
          message.contains('ListTile background color')) {
        return;
      }
      previousOnError?.call(details);
    };
    mockApi = MockApiClient();
    mockAuth = MockAuthProvider();
    when(() => mockAuth.user).thenReturn(
      CurrentUser(
        id: 'u1',
        name: 'Super Admin',
        email: 'super@example.com',
        role: AppRole.SUPERADMIN,
        status: 'ACTIVE',
      ),
    );
    when(() => mockAuth.logout()).thenAnswer((_) async {});
    when(() => mockApi.get('/api/public/hero-slides')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/public/hero-slides'),
        data: {'slides': <dynamic>[]},
      ),
    );
  });

  tearDown(() {
    FlutterError.onError = previousOnError;
  });

  Widget buildApp() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: mockAuth),
        Provider<ApiClient>.value(value: mockApi),
      ],
      child: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(0.85)),
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: GoRouter(
            initialLocation: '/superadmin',
            routes: [
              for (final path in [
                '/superadmin',
                '/superadmin/users',
                '/superadmin/security',
                '/superadmin/redemptions',
                '/superadmin/partnerships',
                '/superadmin/reconciliation',
                '/superadmin/regions',
                '/superadmin/waste-types',
                '/superadmin/machines',
                '/superadmin/audit',
                '/superadmin/reports',
                '/superadmin/config',
                '/profile',
              ])
                GoRoute(
                  path: path,
                  builder: (_, __) => path == '/superadmin'
                      ? const SuperadminDashboardScreen()
                      : Scaffold(body: Text('$path page')),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> overviewData({int alerts24h = 0}) => {
        'organizationCount': 3,
        'machineCount': 12,
        'userCount': 40,
        'rewardAvailable': 150000,
        'depositCount': 99,
        'pendingPartners': 2,
        'minRedemption': 10000,
        'securitySummary': {
          'alerts24h': alerts24h,
          'fraud7d': 0,
          'vandalism7d': 0,
        },
      };

  testWidgets('renders summary metrics and quick actions', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2000));
    when(() => mockApi.get('/api/mobile/overview')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/overview'),
        data: overviewData(),
      ),
    );

    await tester.pumpWidget(buildApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Dashboard Superadmin'), findsOneWidget);
    // Numbers first: no greeting card, and every figure is a metric card.
    expect(find.textContaining('Halo'), findsNothing);
    expect(
      tester.widgetList<MetricCard>(find.byType(MetricCard)).map((m) => '${m.label}: ${m.value}'),
      [
        'Organisasi: 3',
        'Mesin: 12',
        'Pengguna: 40',
        'Item diterima: 99',
        'Reward tersedia: Rp150.000',
        'Mitra menunggu: 2',
      ],
    );
    // The rest of the menu is one tap away in "Lainnya".
    expect(find.byType(QuickAction), findsNWidgets(4));
    expect(find.textContaining('alert'), findsNothing);
    expect(find.text('Ekspor Laporan'), findsOneWidget);
    expect(find.text('Deposit'), findsOneWidget);
    // Superadmins open the dashboard for numbers, not promo banners.
    expect(find.byType(PromoCarousel, skipOffstage: false), findsNothing);
    expect(emphasizedMetrics(tester), ['Mitra menunggu']);
  });

  testWidgets('shows alert banner and navigates to security', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2000));
    when(() => mockApi.get('/api/mobile/overview')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/overview'),
        data: overviewData(alerts24h: 5),
      ),
    );

    await tester.pumpWidget(buildApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('5 alert keamanan dalam 24 jam terakhir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('/superadmin/security page'), findsOneWidget);
  });

  testWidgets('quick actions navigate', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    when(() => mockApi.get('/api/mobile/overview')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/overview'),
        data: overviewData(),
      ),
    );

    final targets = <String, String>{
      'Pengguna': '/superadmin/users page',
      'Kemitraan': '/superadmin/partnerships page',
      'Pencairan': '/superadmin/redemptions page',
      'Rekonsiliasi': '/superadmin/reconciliation page',
    };

    for (final entry in targets.entries) {
      await tester.pumpWidget(buildApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.widgetWithText(QuickAction, entry.key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(entry.value), findsOneWidget);
    }
  });

  testWidgets('shows retry on load error', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    when(() => mockApi.get('/api/mobile/overview')).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/api/mobile/overview'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/mobile/overview'),
          statusCode: 500,
          data: {'error': 'Terjadi kesalahan pada server.'},
        ),
        type: DioExceptionType.badResponse,
      ),
    );

    await tester.pumpWidget(buildApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Terjadi kesalahan pada server.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    when(() => mockApi.get('/api/mobile/overview')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/overview'),
        data: overviewData(),
      ),
    );
    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(MetricCard), findsWidgets);
  });

  testWidgets('export deposit shows snackbar on failure', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    when(() => mockApi.get('/api/mobile/overview')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/overview'),
        data: overviewData(),
      ),
    );
    final mockDio = Dio();
    when(() => mockApi.dio).thenReturn(mockDio);

    await tester.pumpWidget(buildApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.scrollUntilVisible(
      find.text('Deposit', skipOffstage: false),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Deposit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(SnackBar), findsOneWidget);
  });
}
