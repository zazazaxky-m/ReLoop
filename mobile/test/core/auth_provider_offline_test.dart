import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/core/models.dart';
import 'package:reloop_mobile/services/offline_service.dart';

import '../helpers/mocks.dart';

/// Opening the app without internet: the session is most likely still valid,
/// so the user stays signed in until the server says otherwise.
void main() {
  late MockApiClient api;
  late Directory tempDir;

  Response<dynamic> me() => Response(
        requestOptions: RequestOptions(path: '/api/auth/me'),
        data: {
          'user': {'id': 'u1', 'name': 'Budi', 'email': 'budi@reloop.id', 'role': 'PENGEPUL'},
        },
      );
  DioException noConnection() => DioException(
        requestOptions: RequestOptions(path: '/api/auth/me'),
        type: DioExceptionType.connectionError,
      );
  DioException answer(int status) => DioException(
        requestOptions: RequestOptions(path: '/api/auth/me'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/api/auth/me'),
          statusCode: status,
        ),
      );
  void serverSends(Object result) {
    if (result is Exception) {
      when(() => api.get('/api/auth/me')).thenThrow(result);
    } else {
      when(() => api.get('/api/auth/me')).thenAnswer((_) async => result as Response);
    }
  }

  /// A new start of the app: only what is on the phone is left.
  Future<AuthProvider> openApp() async {
    final auth = AuthProvider(api);
    await auth.checkSession();
    return auth;
  }

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('auth_offline_test');
    Hive.init(tempDir.path);
    await OfflineService().init(encrypted: false);
    api = MockApiClient();
    when(() => api.clearCookies()).thenAnswer((_) async {});
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('keeps the user signed in when there is no connection', () async {
    serverSends(me());
    await openApp();

    serverSends(noConnection());
    final auth = await openApp();

    expect(auth.user?.name, 'Budi');
    expect(auth.user?.role, AppRole.PENGEPUL);
    expect(auth.dashboardRoute, '/pengepul/dashboard');
  });

  test('keeps the user signed in while the server is down', () async {
    serverSends(me());
    await openApp();

    serverSends(answer(503));
    expect((await openApp()).isAuthenticated, isTrue);
  });

  test('a session that the server refuses is over, also at the next start', () async {
    serverSends(me());
    await openApp();

    serverSends(answer(401));
    expect((await openApp()).isAuthenticated, isFalse);

    serverSends(noConnection());
    expect((await openApp()).isAuthenticated, isFalse);
  });

  test('tells someone who was never signed in that there is no connection', () async {
    serverSends(noConnection());
    final auth = await openApp();

    expect(auth.isAuthenticated, isFalse);
    expect(auth.error, contains('Periksa koneksi internet'));
  });

  test('a session that has simply ended is no error', () async {
    serverSends(answer(401));
    expect((await openApp()).error, isNull);
  });

  test('signing out leaves nobody to come back to', () async {
    serverSends(me());
    final auth = await openApp();
    when(() => api.post('/api/auth/logout')).thenThrow(noConnection());
    await auth.logout();

    serverSends(noConnection());
    expect((await openApp()).isAuthenticated, isFalse);
  });

  test('signing in is remembered for a start without connection', () async {
    serverSends(me());
    when(() => api.post('/api/auth/login', data: any(named: 'data'))).thenAnswer((_) async => me());
    await AuthProvider(api).login('budi@reloop.id', 'password');

    serverSends(noConnection());
    expect((await openApp()).user?.name, 'Budi');
  });

  group('back online', () {
    test('checks a session that was only taken from the phone', () async {
      serverSends(me());
      await openApp();
      serverSends(noConnection());
      final auth = await openApp();

      serverSends(answer(401));
      await auth.confirmSession();

      expect(auth.isAuthenticated, isFalse);
    });

    test('leaves a session alone that the server already confirmed', () async {
      serverSends(me());
      final auth = await openApp();
      clearInteractions(api);

      await auth.confirmSession();

      verifyNever(() => api.get(any()));
    });
  });
}
