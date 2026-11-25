import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:reloop_mobile/core/api_client.dart';
import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/core/models.dart';
import 'package:reloop_mobile/features/admin/account_security_screen.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

class MockApiClient extends Mock implements ApiClient {}

class MockAuthProvider extends Mock implements AuthProvider {}

// 1x1 transparent PNG, as the server's qrDataUrl would carry.
const _png =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

void main() {
  late MockApiClient api;
  late MockAuthProvider auth;

  setUp(() {
    api = MockApiClient();
    auth = MockAuthProvider();
    when(() => auth.user).thenReturn(
      CurrentUser(id: 'a1', name: 'Admin', email: 'admin@reloop.id', role: AppRole.ADMIN, status: 'ACTIVE'),
    );
  });

  Response ok(String path, Map<String, dynamic> data) =>
      Response(requestOptions: RequestOptions(path: path), data: data);

  DioException fail(String path, int status, String message) => DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: RequestOptions(path: path), statusCode: status, data: {'error': message}),
      );

  void stubStatus(bool enabled) {
    when(() => api.get('/api/auth/mfa/status'))
        .thenAnswer((_) async => ok('/api/auth/mfa/status', {'mfaEnabled': enabled, 'requiredForRole': true}));
  }

  Map<String, dynamic> setupResponse({bool replacement = false}) => {
        'secret': 'JBSWY3DPEHPK3PXP',
        'otpauthUrl': 'otpauth://totp/ReLoop:admin@reloop.id?secret=JBSWY3DPEHPK3PXP',
        'qrDataUrl': _png,
        'replacement': replacement,
        'expiresAt': '2026-11-25T14:00:00.000Z',
        'message': replacement
            ? 'Scan QR di aplikasi authenticator pada perangkat baru.'
            : 'Scan QR di aplikasi authenticator, lalu masukkan kode 6 digit dalam 10 menit.',
      };

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 1400));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider<ApiClient>.value(value: api),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: GoRouter(
            initialLocation: '/admin/account-security',
            routes: [
              GoRoute(path: '/admin/account-security', builder: (_, _) => const AccountSecurityScreen()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    final button = find.widgetWithText(ElevatedButton, label).last;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('turns MFA on: password, QR and secret, then the first code', (tester) async {
    stubStatus(false);
    when(() => api.post('/api/auth/mfa/setup', data: any(named: 'data')))
        .thenAnswer((_) async => ok('/api/auth/mfa/setup', setupResponse()));
    when(() => api.post('/api/auth/mfa/enable', data: any(named: 'data'))).thenAnswer((_) async {
      stubStatus(true);
      return ok('/api/auth/mfa/enable', {'message': 'MFA berhasil diaktifkan. Sesi di perangkat lain telah dikeluarkan.'});
    });

    await pump(tester);
    expect(find.text('MFA belum aktif'), findsOneWidget);

    await tapButton(tester, 'Aktifkan MFA');
    await tester.enterText(find.byKey(const Key('mfa-password')), 'rahasia123');
    await tapButton(tester, 'Lanjutkan');

    verify(() => api.post('/api/auth/mfa/setup', data: {'currentPassword': 'rahasia123'})).called(1);
    expect(find.text('JBSWY3DPEHPK3PXP'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    await tester.enterText(find.byKey(const Key('mfa-new-code')), '123456');
    await tapButton(tester, 'Aktifkan MFA');

    verify(() => api.post('/api/auth/mfa/enable', data: {'code': '123456'})).called(1);
    expect(find.textContaining('MFA berhasil diaktifkan'), findsOneWidget);
    expect(find.text('MFA aktif'), findsOneWidget);
  });

  testWidgets('copies the setup key', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    stubStatus(false);
    when(() => api.post('/api/auth/mfa/setup', data: any(named: 'data')))
        .thenAnswer((_) async => ok('/api/auth/mfa/setup', setupResponse()));

    await pump(tester);
    await tapButton(tester, 'Aktifkan MFA');
    await tester.enterText(find.byKey(const Key('mfa-password')), 'rahasia123');
    await tapButton(tester, 'Lanjutkan');
    await tester.tap(find.byTooltip('Salin kunci'));
    await tester.pumpAndSettle();

    expect(copied, 'JBSWY3DPEHPK3PXP');
  });

  testWidgets('a wrong password shows the server error', (tester) async {
    stubStatus(false);
    when(() => api.post('/api/auth/mfa/setup', data: any(named: 'data')))
        .thenThrow(fail('/api/auth/mfa/setup', 400, 'Password saat ini salah'));

    await pump(tester);
    await tapButton(tester, 'Aktifkan MFA');
    await tester.enterText(find.byKey(const Key('mfa-password')), 'salah');
    await tapButton(tester, 'Lanjutkan');

    expect(find.text('Password saat ini salah'), findsOneWidget);
    expect(find.byKey(const Key('mfa-password')), findsOneWidget);
  });

  testWidgets('cancelling a pending setup tells the server', (tester) async {
    stubStatus(false);
    when(() => api.post('/api/auth/mfa/setup', data: any(named: 'data')))
        .thenAnswer((_) async => ok('/api/auth/mfa/setup', setupResponse()));
    when(() => api.delete('/api/auth/mfa/setup'))
        .thenAnswer((_) async => ok('/api/auth/mfa/setup', {'cancelled': true, 'message': 'Setup MFA dibatalkan.'}));

    await pump(tester);
    await tapButton(tester, 'Aktifkan MFA');
    await tester.enterText(find.byKey(const Key('mfa-password')), 'rahasia123');
    await tapButton(tester, 'Lanjutkan');
    await tester.ensureVisible(find.text('Batalkan setup'));
    await tester.tap(find.text('Batalkan setup'));
    await tester.pumpAndSettle();

    verify(() => api.delete('/api/auth/mfa/setup')).called(1);
    expect(find.text('JBSWY3DPEHPK3PXP'), findsNothing);
    expect(find.text('MFA belum aktif'), findsOneWidget);
  });

  testWidgets('codes must be 6 digits before anything is sent', (tester) async {
    stubStatus(true);

    await pump(tester);
    await tapButton(tester, 'Nonaktifkan MFA');
    await tester.enterText(find.byKey(const Key('mfa-password')), 'rahasia123');
    await tester.enterText(find.byKey(const Key('mfa-current-code')), '12');
    await tapButton(tester, 'Nonaktifkan');

    expect(find.text('Kode MFA harus 6 digit'), findsOneWidget);
    verifyNever(() => api.post(any(), data: any(named: 'data')));
  });

  testWidgets('turns MFA off with password and current code', (tester) async {
    stubStatus(true);
    when(() => api.post('/api/auth/mfa/disable', data: any(named: 'data'))).thenAnswer((_) async {
      stubStatus(false);
      return ok('/api/auth/mfa/disable', {'message': 'MFA berhasil dinonaktifkan. Sesi di perangkat lain telah dikeluarkan.'});
    });

    await pump(tester);
    expect(find.text('MFA aktif'), findsOneWidget);
    await tapButton(tester, 'Nonaktifkan MFA');
    await tester.enterText(find.byKey(const Key('mfa-password')), 'rahasia123');
    await tester.enterText(find.byKey(const Key('mfa-current-code')), '654321');
    await tapButton(tester, 'Nonaktifkan');

    verify(() => api.post('/api/auth/mfa/disable', data: {'currentPassword': 'rahasia123', 'code': '654321'}))
        .called(1);
    expect(find.textContaining('MFA berhasil dinonaktifkan'), findsOneWidget);
    expect(find.text('MFA belum aktif'), findsOneWidget);
  });

  testWidgets('replaces the device: current code first, then a code from the new device', (tester) async {
    stubStatus(true);
    when(() => api.post('/api/auth/mfa/setup', data: any(named: 'data')))
        .thenAnswer((_) async => ok('/api/auth/mfa/setup', setupResponse(replacement: true)));
    when(() => api.post('/api/auth/mfa/enable', data: any(named: 'data')))
        .thenAnswer((_) async => ok('/api/auth/mfa/enable', {'message': 'Perangkat MFA berhasil diganti.'}));

    await pump(tester);
    await tapButton(tester, 'Ganti perangkat');
    await tester.enterText(find.byKey(const Key('mfa-password')), 'rahasia123');
    await tester.enterText(find.byKey(const Key('mfa-current-code')), '111111');
    await tapButton(tester, 'Lanjutkan');

    verify(() => api.post('/api/auth/mfa/setup', data: {'currentPassword': 'rahasia123', 'currentCode': '111111'}))
        .called(1);
    expect(find.text('Kode dari perangkat baru'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('mfa-new-code')), '222222');
    await tapButton(tester, 'Konfirmasi penggantian');

    verify(() => api.post('/api/auth/mfa/enable', data: {'code': '222222'})).called(1);
    expect(find.textContaining('Perangkat MFA berhasil diganti'), findsOneWidget);
  });

  testWidgets('a status error offers a retry', (tester) async {
    var calls = 0;
    when(() => api.get('/api/auth/mfa/status')).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw fail('/api/auth/mfa/status', 500, 'Terjadi kesalahan pada server.');
      return ok('/api/auth/mfa/status', {'mfaEnabled': false, 'requiredForRole': true});
    });

    await pump(tester);
    expect(find.text('Terjadi kesalahan pada server.'), findsOneWidget);
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();
    expect(find.text('MFA belum aktif'), findsOneWidget);
  });

  testWidgets('an empty password is refused before anything is sent', (tester) async {
    stubStatus(false);

    await pump(tester);
    await tapButton(tester, 'Aktifkan MFA');
    await tapButton(tester, 'Lanjutkan');

    expect(find.text('Password saat ini wajib diisi'), findsOneWidget);
    verifyNever(() => api.post(any(), data: any(named: 'data')));
  });

  testWidgets('the setup code must be 6 digits too', (tester) async {
    stubStatus(false);
    when(() => api.post('/api/auth/mfa/setup', data: any(named: 'data')))
        .thenAnswer((_) async => ok('/api/auth/mfa/setup', setupResponse()));

    await pump(tester);
    await tapButton(tester, 'Aktifkan MFA');
    await tester.enterText(find.byKey(const Key('mfa-password')), 'rahasia123');
    await tapButton(tester, 'Lanjutkan');
    await tester.enterText(find.byKey(const Key('mfa-new-code')), '99');
    await tapButton(tester, 'Aktifkan MFA');

    expect(find.text('Kode MFA harus 6 digit'), findsOneWidget);
    verifyNever(() => api.post('/api/auth/mfa/enable', data: any(named: 'data')));
  });
}
