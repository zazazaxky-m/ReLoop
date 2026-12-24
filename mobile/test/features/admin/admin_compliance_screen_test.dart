import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:reloop_mobile/core/api_client.dart';
import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/core/models.dart';
import 'package:reloop_mobile/features/admin/admin_compliance_screen.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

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
          message.contains('ListTile background color or ink splashes may be invisible.')) {
        return;
      }
      previousOnError?.call(details);
    };
    mockApi = MockApiClient();
    mockAuth = MockAuthProvider();
    when(() => mockAuth.user).thenReturn(
      CurrentUser(
        id: 'u1',
        name: 'Admin',
        email: 'admin@example.com',
        role: AppRole.ADMIN,
        status: 'ACTIVE',
      ),
    );
    when(() => mockAuth.hasRole(AppRole.SUPERADMIN)).thenReturn(false);
    when(() => mockAuth.logout()).thenAnswer((_) async {});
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
            initialLocation: '/admin/compliance',
            routes: [
              GoRoute(
                path: '/admin/compliance',
                builder: (context, state) => const AdminComplianceScreen(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Response ok(String path, Map<String, dynamic> data) => Response(
        requestOptions: RequestOptions(path: path),
        data: data,
      );

  DioException serverError(String path) => DioException(
        requestOptions: RequestOptions(path: path),
        response: Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 500,
          data: {'error': 'Terjadi kesalahan pada server.'},
        ),
        type: DioExceptionType.badResponse,
      );

  const defaultAgents = [
    {
      'name': 'Agent Patuh',
      'email': 'ok@example.com',
      'tripCount': 5,
      'compliantCount': 5,
      'nonCompliantCount': 0,
      'reviewCount': 0,
    },
    {
      'name': 'Agent Review',
      'email': 'rev@example.com',
      'tripCount': 4,
      'compliantCount': 2,
      'nonCompliantCount': 0,
      'reviewCount': 2,
    },
    {
      'name': 'Agent Tidak Patuh',
      'email': 'bad@example.com',
      'tripCount': 3,
      'compliantCount': 1,
      'nonCompliantCount': 2,
      'reviewCount': 0,
    },
  ];

  void stubLoad({
    Map<String, dynamic>? summary,
    List<Map<String, dynamic>>? agents,
  }) {
    when(() => mockApi.get('/api/mobile/compliance')).thenAnswer(
      (_) async => ok('/api/mobile/compliance', {
        'summary': summary ??
            {'totalTrips': 3, 'compliant': 1, 'needsReview': 1, 'nonCompliant': 1},
        'agents': agents ?? defaultAgents,
      }),
    );
  }

  testWidgets('trip totals come from the server, covering every trip', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    stubLoad(summary: {'totalTrips': 137, 'compliant': 127, 'needsReview': 3, 'nonCompliant': 5});

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('137'), findsOneWidget);
    expect(find.text('127'), findsOneWidget);
    expect(find.text('3'), findsWidgets);
    expect(find.text('5'), findsWidgets);
    verifyNever(() => mockApi.get('/api/trips'));
  });

  testWidgets('loads compliance metrics and agent rows', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    stubLoad();

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Kepatuhan Wisata'), findsOneWidget);
    expect(find.text('Total Trip'), findsOneWidget);
    expect(find.text('Trip Patuh'), findsOneWidget);
    expect(find.text('Perlu ditinjau'), findsOneWidget);
    expect(find.text('Tidak Patuh'), findsWidgets); // metric and badge
    expect(find.text('Agent Patuh'), findsOneWidget);
    expect(find.text('Agent Review'), findsOneWidget);
    expect(find.text('Agent Tidak Patuh'), findsOneWidget);
    expect(find.textContaining('2 perlu ditinjau'), findsOneWidget);
    expect(find.textContaining('tidak patuh'), findsWidgets);
    expect(emphasizedMetrics(tester), ['Perlu ditinjau']);
  });

  testWidgets('empty agents shows empty copy', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    stubLoad(summary: {'totalTrips': 0, 'compliant': 0, 'needsReview': 0, 'nonCompliant': 0}, agents: []);

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Belum ada data kepatuhan.'), findsOneWidget);
    expect(emphasizedMetrics(tester), isEmpty);
  });

  testWidgets('shows retry on error and recovers', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    var calls = 0;
    when(() => mockApi.get('/api/mobile/compliance')).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw serverError('/api/mobile/compliance');
      return ok('/api/mobile/compliance', {
        'summary': {'totalTrips': 1, 'compliant': 1, 'needsReview': 0, 'nonCompliant': 0},
        'agents': [
          {
            'name': 'Agent Recovered',
            'email': 'r@example.com',
            'tripCount': 1,
            'compliantCount': 1,
            'nonCompliantCount': 0,
            'reviewCount': 0,
          },
        ],
      });
    });

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Terjadi kesalahan pada server.'), findsOneWidget);
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Agent Recovered'), findsOneWidget);
  });

  testWidgets('missing summary and agents fall back to empty', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    when(() => mockApi.get('/api/mobile/compliance')).thenAnswer(
      (_) async => ok('/api/mobile/compliance', {'summary': null, 'agents': null}),
    );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Belum ada data kepatuhan.'), findsOneWidget);
  });
}
