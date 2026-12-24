import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/api_client.dart';
import '../core/models.dart';
import '../services/notification_service.dart';
import '../services/analytics_service.dart';
import '../services/crashlytics_service.dart';
import '../services/offline_service.dart';

class AuthProvider extends ChangeNotifier {
  final ApiClient _api;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  CurrentUser? _user;
  bool _isLoading = false;
  String? _error;
  String? _mfaChallengeToken;
  bool _sessionUnconfirmed = false;

  /// Lives in the encrypted offline cache, which is emptied on every change of
  /// account.
  static const _userCacheKey = 'session_user';

  AuthProvider(this._api);

  CurrentUser? get user => _user;
  bool get isAuthenticated => _user != null;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// True after a login that the server answered with an MFA challenge:
  /// the password was right, but [verifyMfa] must succeed before sign-in.
  bool get mfaPending => _mfaChallengeToken != null;

  bool hasRole(AppRole role) => _user?.role == role;
  bool hasAnyRole(List<AppRole> roles) => _user != null && roles.contains(_user!.role);

  /// Asks the server who is signed in. Without an answer (no internet, server
  /// down) the last known user stays signed in: the session is most likely
  /// still valid, and the server checks it on every request anyway.
  Future<CurrentUser?> checkSession() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.get('/api/auth/me');
      final data = response.data as Map<String, dynamic>;
      final user = data['user'] as Map<String, dynamic>;
      _user = CurrentUser.fromJson(user);
      _error = null;
      _sessionUnconfirmed = false;
      await _rememberUser(user);
      return _user;
    } catch (e) {
      final status = e is DioException ? e.response?.statusCode : null;
      if (status != null && status < 500) {
        _user = null;
        _sessionUnconfirmed = false;
        await _forgetUser();
      } else {
        _user = _rememberedUser();
        _sessionUnconfirmed = _user != null;
        if (_user == null) _error = ApiClient.getErrorMessage(e);
      }
      return _user;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Back online: checks a session that [checkSession] had to take on trust.
  Future<void> confirmSession() async {
    if (_sessionUnconfirmed && !_isLoading) await checkSession();
  }

  Future<void> _rememberUser(Map<String, dynamic> user) async {
    try {
      await OfflineService().cache(_userCacheKey, user);
    } catch (_) {}
  }

  Future<void> _forgetUser() async {
    try {
      await OfflineService().remove(_userCacheKey);
    } catch (_) {}
  }

  CurrentUser? _rememberedUser() {
    try {
      final user = OfflineService().get(_userCacheKey);
      return user is Map<String, dynamic> ? CurrentUser.fromJson(user) : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _error = null;
    _mfaChallengeToken = null;
    notifyListeners();

    try {
      final response = await _api.post('/api/auth/login', data: {
        'email': email,
        'password': password,
      });
      final data = response.data as Map<String, dynamic>;
      if (data['requiresMfa'] == true) {
        _mfaChallengeToken = data['challengeToken'] as String?;
        _isLoading = false;
        notifyListeners();
        return false;
      }
      await _completeSignIn(data);
      return true;
    } on DioException catch (e) {
      _error = ApiClient.getErrorMessage(e);
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = 'Terjadi kesalahan. Coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Answers the pending MFA challenge with a 6-digit authenticator code.
  Future<bool> verifyMfa(String code) async {
    final token = _mfaChallengeToken;
    if (token == null) return false;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _api.post('/api/auth/mfa/verify', data: {
        'challengeToken': token,
        'code': code,
      });
      _mfaChallengeToken = null;
      await _completeSignIn(response.data as Map<String, dynamic>);
      return true;
    } on DioException catch (e) {
      _error = ApiClient.getErrorMessage(e);
    } catch (_) {
      _error = 'Terjadi kesalahan. Coba lagi.';
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  void cancelMfa() {
    _mfaChallengeToken = null;
    _error = null;
    notifyListeners();
  }

  /// The login and MFA responses carry only id, name, email and role, so the
  /// full profile (phone, organization, ...) is loaded from /api/auth/me.
  Future<void> _completeSignIn(Map<String, dynamic> data) async {
    await _clearOfflineCache();
    _sessionUnconfirmed = false;
    if (data['user'] != null) {
      var user = data['user'] as Map<String, dynamic>;
      _user = CurrentUser.fromJson(user);
      try {
        final me = await _api.get('/api/auth/me');
        final full = (me.data as Map<String, dynamic>)['user'] as Map<String, dynamic>;
        _user = CurrentUser.fromJson(full);
        user = full;
      } catch (_) {
        // Keep the login payload; the next session check refreshes it.
      }
      await _rememberUser(user);
      final analytics = AnalyticsService();
      analytics.setUserId(_user!.id);
      analytics.setUserProperties({
        'role': _user!.role.apiValue,
        'organization': _user!.organizationName,
      });
      final crashlytics = CrashlyticsService();
      crashlytics.setUserIdentifier(_user!.id);
      crashlytics.setUserEmail(_user!.email);
      crashlytics.setUserRole(_user!.role.apiValue);
    }
    _registerDeviceToken();
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> verifyPassword(String password) async {
    try {
      final response = await _api.post('/api/auth/verify-password', data: {
        'password': password,
      });
      final data = response.data as Map<String, dynamic>;
      return data['valid'] == true;
    } on DioException catch (e) {
      _error = ApiClient.getErrorMessage(e);
      return false;
    } catch (_) {
      _error = 'Terjadi kesalahan. Coba lagi.';
      return false;
    }
  }

  Future<bool> register(String name, String email, String password, String phone) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _api.post('/api/auth/register', data: {
        'name': name,
        'email': email,
        'password': password,
        'phone': phone,
      });
      final data = response.data as Map<String, dynamic>;
      await _clearOfflineCache();
      final user = data['user'] as Map<String, dynamic>;
      _user = CurrentUser.fromJson(user);
      _sessionUnconfirmed = false;
      await _rememberUser(user);
      await _storage.write(key: 'user_email', value: email);
      AnalyticsService().logLogin();
      _registerDeviceToken();
      _isLoading = false;
      notifyListeners();
      return true;
    } on DioException catch (e) {
      _error = ApiClient.getErrorMessage(e);
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = 'Terjadi kesalahan. Coba lagi.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    // Must run before the session ends: the server refuses the request without
    // one, and this phone would keep getting the account's notifications.
    try {
      await NotificationService().unregisterDeviceToken();
    } catch (_) {}
    try {
      await _api.post('/api/auth/logout');
    } catch (_) {}
    await _api.clearCookies();
    await _clearOfflineCache();
    await _storage.delete(key: 'user_email');
    _user = null;
    _error = null;
    _mfaChallengeToken = null;
    _sessionUnconfirmed = false;
    notifyListeners();
  }

  /// Cached screens are not stored per user, so nothing may survive a change
  /// of account. Also runs on sign-in: an expired session skips [logout].
  Future<void> _clearOfflineCache() async {
    try {
      await OfflineService().clear();
    } catch (_) {}
  }

  void _registerDeviceToken() {
    NotificationService().registerDeviceToken();
  }

  String get dashboardRoute {
    if (_user == null) return '/login';
    switch (_user!.role) {
      case AppRole.USER:
        return '/dashboard';
      case AppRole.PENGEPUL:
        return '/pengepul/dashboard';
      case AppRole.ADMIN:
        return '/admin';
      case AppRole.SUPERADMIN:
        return '/superadmin';
    }
  }
}


