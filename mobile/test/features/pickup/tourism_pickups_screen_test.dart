import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:reloop_mobile/core/api_client.dart';
import 'package:reloop_mobile/features/pickup/tourism_pickups_screen.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/theme/colors.dart';

class MockApiClient extends Mock implements ApiClient {}

void main() {
  late MockApiClient mockApi;

  setUp(() {
    mockApi = MockApiClient();
  });

  Widget buildApp() {
    return Provider<ApiClient>.value(
      value: mockApi,
      child: MaterialApp(
        theme: AppTheme.light,
        home: const TourismPickupsScreen(),
      ),
    );
  }

  List<Map<String, dynamic>> tripsJson() => [
        {
          'id': 'trip1',
          'groupName': 'Grup Nusantara',
          'campaignName': 'Wisata Hijau',
          'organizationName': 'Bank Sampah A',
          'travelAgentName': 'Travel X',
          'bagCount': 8,
          'complianceStatus': 'NON_COMPLIANT',
          'complianceScore': 92,
          'pickedUp': false,
        },
        {
          'id': 'trip2',
          'groupName': 'Grup Selesai',
          'campaignName': 'Wisata Hijau',
          'organizationName': 'Bank Sampah A',
          'travelAgentName': null,
          'bagCount': 4,
          'complianceStatus': 'COMPLIANT',
          'complianceScore': 80,
          'pickedUp': true,
        },
      ];

  testWidgets('loads tourism pickup list', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    when(() => mockApi.get('/api/mobile/tourism-pickups')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/tourism-pickups'),
        data: {'trips': tripsJson()},
      ),
    );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Pickup Wisata'), findsOneWidget);
    expect(find.text('Grup Nusantara'), findsOneWidget);
    expect(find.text('Catat Pickup'), findsOneWidget);
    expect(find.text('Sudah dijemput'), findsOneWidget);
    expect(find.text('8 kantong · Skor kepatuhan 92/100'), findsOneWidget);
    expect(find.text('Bank Sampah A · Travel X'), findsOneWidget);
    expect(find.text('Bank Sampah A · Tanpa agent'), findsOneWidget);
    // The campaign is a plain fact, not a green link.
    final campaign = tester.widget<Text>(find.text('Wisata Hijau').first);
    final context = tester.element(find.text('Wisata Hijau').first);
    expect(campaign.style?.color, context.reloopMuted);
    expect(campaign.style?.fontWeight, isNull);
    // Compliance as a labelled badge, not the raw enum.
    expect(find.text('Tidak Patuh'), findsOneWidget);
    expect(find.text('Patuh'), findsOneWidget);
    expect(find.text('NON_COMPLIANT'), findsNothing);
  });

  testWidgets('records pickup successfully', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    when(() => mockApi.get('/api/mobile/tourism-pickups')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/tourism-pickups'),
        data: {'trips': tripsJson()},
      ),
    );
    when(() => mockApi.post('/api/manual-validations', data: any(named: 'data'))).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/manual-validations'),
        data: {'ok': true},
      ),
    );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Catat Pickup'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Catat'));
    await tester.pumpAndSettle();

    expect(find.text('Pickup wisata berhasil dicatat'), findsOneWidget);
    verify(() => mockApi.post('/api/manual-validations', data: any(named: 'data'))).called(1);
  });

  testWidgets('shows snackbar on record failure', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    when(() => mockApi.get('/api/mobile/tourism-pickups')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/tourism-pickups'),
        data: {'trips': tripsJson()},
      ),
    );
    when(() => mockApi.post('/api/manual-validations', data: any(named: 'data'))).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/api/manual-validations'),
        type: DioExceptionType.connectionError,
      ),
    );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Catat Pickup'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Catat'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Tidak dapat terhubung ke server'), findsOneWidget);
  });

  testWidgets('shows empty state', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    when(() => mockApi.get('/api/mobile/tourism-pickups')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/tourism-pickups'),
        data: {'trips': []},
      ),
    );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.textContaining('Belum ada pickup wisata'), findsOneWidget);
  });

  testWidgets('shows error and retry', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    when(() => mockApi.get('/api/mobile/tourism-pickups')).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/api/mobile/tourism-pickups'),
        type: DioExceptionType.connectionError,
      ),
    );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Coba Lagi'), findsOneWidget);

    when(() => mockApi.get('/api/mobile/tourism-pickups')).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: '/api/mobile/tourism-pickups'),
        data: {'trips': []},
      ),
    );
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Belum ada pickup wisata'), findsOneWidget);
  });
}
