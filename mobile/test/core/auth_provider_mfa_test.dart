import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/core/models.dart';
import '../helpers/mocks.dart';

Response<dynamic> _ok(String path, Map<String, dynamic> data) =>
    Response(requestOptions: RequestOptions(path: path), statusCode: 200, data: data);

DioException _err(String path, int status, String message) => DioException(
      requestOptions: RequestOptions(path: path),
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: RequestOptions(path: path),
        statusCode: status,
        data: {'error': message},
      ),
    );

const _loginUser = {'id': 'a1', 'name': 'Admin', 'email': 'admin@reloop.id', 'role': 'ADMIN'};
const _fullUser = {
  'id': 'a1',
  'name': 'Admin',
  'email': 'admin@reloop.id',
  'role': 'ADMIN',
  'phone': '081100000001',
};

void main() {
  late MockApiClient api;
  late AuthProvider auth;

  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));

  setUp(() {
    api = MockApiClient();
    auth = AuthProvider(api);
  });

  group('sign-in loads the full profile', () {
    test('login replaces the short login payload with /api/auth/me', () async {
      when(() => api.post('/api/auth/login', data: any(named: 'data')))
          .thenAnswer((_) async => _ok('/api/auth/login', {'user': _loginUser}));
      when(() => api.get('/api/auth/me'))
          .thenAnswer((_) async => _ok('/api/auth/me', {'user': _fullUser}));

      final ok = await auth.login('admin@reloop.id', 'pw');

      expect(ok, isTrue);
      expect(auth.user?.phone, '081100000001');
    });

    test('login keeps the login payload when /api/auth/me fails', () async {
      when(() => api.post('/api/auth/login', data: any(named: 'data')))
          .thenAnswer((_) async => _ok('/api/auth/login', {'user': _loginUser}));
      when(() => api.get('/api/auth/me')).thenThrow(_err('/api/auth/me', 500, 'x'));

      final ok = await auth.login('admin@reloop.id', 'pw');

      expect(ok, isTrue);
      expect(auth.user?.name, 'Admin');
      expect(auth.user?.phone, isNull);
    });
  });

  group('MFA challenge', () {
    void stubChallenge() {
      when(() => api.post('/api/auth/login', data: any(named: 'data'))).thenAnswer(
        (_) async => _ok('/api/auth/login', {
          'requiresMfa': true,
          'challengeToken': 'tok-1',
          'message': 'Masukkan kode dari aplikasi authenticator Anda',
        }),
      );
    }

    test('login that requires MFA is not a sign-in yet', () async {
      stubChallenge();

      final ok = await auth.login('admin@reloop.id', 'pw');

      expect(ok, isFalse);
      expect(auth.mfaPending, isTrue);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.error, isNull);
    });

    test('verifyMfa sends the challenge token and code, then signs in', () async {
      stubChallenge();
      when(() => api.post('/api/auth/mfa/verify', data: any(named: 'data')))
          .thenAnswer((_) async => _ok('/api/auth/mfa/verify', {'user': _loginUser}));
      when(() => api.get('/api/auth/me'))
          .thenAnswer((_) async => _ok('/api/auth/me', {'user': _fullUser}));

      await auth.login('admin@reloop.id', 'pw');
      final ok = await auth.verifyMfa('123456');

      expect(ok, isTrue);
      expect(auth.mfaPending, isFalse);
      expect(auth.user?.role, AppRole.ADMIN);
      expect(auth.user?.phone, '081100000001');
      verify(() => api.post('/api/auth/mfa/verify',
          data: {'challengeToken': 'tok-1', 'code': '123456'})).called(1);
    });

    test('verifyMfa with a wrong code keeps the challenge and shows the error', () async {
      stubChallenge();
      when(() => api.post('/api/auth/mfa/verify', data: any(named: 'data')))
          .thenThrow(_err('/api/auth/mfa/verify', 401, 'Kode MFA tidak valid'));

      await auth.login('admin@reloop.id', 'pw');
      final ok = await auth.verifyMfa('000000');

      expect(ok, isFalse);
      expect(auth.mfaPending, isTrue);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.error, 'Kode MFA tidak valid');
    });

    test('cancelMfa drops the pending challenge', () async {
      stubChallenge();
      await auth.login('admin@reloop.id', 'pw');

      auth.cancelMfa();

      expect(auth.mfaPending, isFalse);
      expect(auth.error, isNull);
    });

    test('verifyMfa shows a generic error on an unexpected failure', () async {
      stubChallenge();
      when(() => api.post('/api/auth/mfa/verify', data: any(named: 'data')))
          .thenThrow(StateError('boom'));

      await auth.login('admin@reloop.id', 'pw');
      final ok = await auth.verifyMfa('123456');

      expect(ok, isFalse);
      expect(auth.mfaPending, isTrue);
      expect(auth.error, 'Terjadi kesalahan. Coba lagi.');
    });

    test('verifyMfa without a pending challenge does nothing', () async {
      expect(await auth.verifyMfa('123456'), isFalse);
      verifyNever(() => api.post('/api/auth/mfa/verify', data: any(named: 'data')));
    });
  });
}
