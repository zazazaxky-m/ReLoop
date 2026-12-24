import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';

class ApiClient {
  static String _baseUrl = 'http://localhost:3000';
  static Dio? dioForNotification;
  late final Dio dio;
  CookieJar? _cookieJar;

  ApiClient({String? baseUrl}) {
    _baseUrl = baseUrl ?? _baseUrl;
    dio = Dio(BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ));
    dioForNotification = dio;
    _initCookies();
  }

  Future<void> _initCookies() async {
    try {
      // coverage:ignore-start
      final dir = await getApplicationDocumentsDirectory();
      _cookieJar = PersistCookieJar(
        storage: FileStorage('${dir.path}/.cookies'),
      );
      // coverage:ignore-end
    } catch (_) {
      // Fallback to in-memory cookie jar for tests or environments without path_provider
      _cookieJar = CookieJar();
    }
    if (_cookieJar != null) {
      dio.interceptors.add(CookieManager(_cookieJar!));
    }
    // coverage:ignore-start
    dio.interceptors.add(InterceptorsWrapper(
      onError: (error, handler) {
        handler.next(error);
      },
    ));
    // coverage:ignore-end
  }

  static void setBaseUrl(String url) {
    _baseUrl = url;
  }

  static String get baseUrl => _baseUrl;

  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) {
    return dio.get(path, queryParameters: queryParameters);
  }

  Future<Response> post(String path, {dynamic data}) {
    return dio.post(path, data: data);
  }

  Future<Response> patch(String path, {dynamic data}) {
    return dio.patch(path, data: data);
  }

  Future<Response> delete(String path) {
    return dio.delete(path);
  }

  Future<void> clearCookies() async {
    await _cookieJar?.deleteAll();
  }

  static String getErrorMessage(Object error, {bool includeDetails = false}) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
          return 'Koneksi timeout. Periksa koneksi internet Anda.';
        case DioExceptionType.sendTimeout:
          return 'Gagal mengirim data. Coba lagi.';
        case DioExceptionType.receiveTimeout:
          return 'Server tidak merespons. Coba lagi.';
        case DioExceptionType.badResponse:
          final statusCode = error.response?.statusCode;
          final errData = error.response?.data;
          // Only forward server error messages for 4xx (client/validation errors).
          // 5xx raw messages may leak internal details and must not reach the user.
          if (statusCode != null && statusCode >= 400 && statusCode < 500) {
            if (errData is Map) {
              // Validation errors name the actual problem in `issues`; `error`
              // is only a generic "Validasi gagal".
              final issues = errData['issues'];
              final issue = issues is List && issues.isNotEmpty ? issues.first : null;
              if (issue is Map && issue['message'] is String) {
                return issue['message'] as String;
              }
              if (errData['error'] is String) return errData['error'] as String;
            }
          }
          switch (statusCode) {
            case 400:
              return 'Permintaan tidak valid.';
            case 401:
              return 'Sesi berakhir. Silakan login kembali.';
            case 403:
              return 'Anda tidak memiliki akses.';
            case 404:
              return 'Data tidak ditemukan.';
            case 409:
              return 'Data sudah ada.';
            case 422:
              return 'Data tidak valid.';
            case 429:
              return 'Terlalu banyak permintaan. Coba lagi nanti.';
            case 500:
              return 'Terjadi kesalahan pada server.';
            case 502:
            case 503:
            case 504:
              return 'Server sedang tidak tersedia. Coba lagi nanti.';
            default:
              return 'Terjadi kesalahan. Coba lagi.';
          }
        case DioExceptionType.cancel:
          return 'Permintaan dibatalkan.';
        case DioExceptionType.connectionError:
          return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
        default:
          return 'Terjadi kesalahan jaringan.';
      }
    }
    if (includeDetails) return 'Terjadi kesalahan: $error';
    return 'Terjadi kesalahan yang tidak terduga.';
  }
}

/// Reads whole lists. The server answers with one page at a time, and a list
/// that stops there hides rows without telling anyone.
extension WholeLists on ApiClient {
  /// The most rows the server puts on a page.
  static const _pageSize = 100;
  static const _pagesAtOnce = 4;

  /// Every row under [key] in the answer of [path]. Fails when a page fails.
  Future<List<dynamic>> getAll(
    String path,
    String key, {
    Map<String, dynamic>? queryParameters,
  }) async {
    List<dynamic> rowsOf(Response response) => (response.data as Map)[key] as List? ?? const [];
    int pagesOf(Response response) =>
        ((response.data as Map)['pagination'] as Map?)?['totalPages'] as int? ?? 1;
    Future<Response> page(int number) =>
        get(path, queryParameters: {...?queryParameters, 'limit': _pageSize, 'page': number});

    // Most lists fit in the page the server sends by itself.
    final short = await get(path, queryParameters: queryParameters);
    if (pagesOf(short) <= 1) return rowsOf(short);

    final first = await page(1);
    final pages = [first];
    for (var next = 2; next <= pagesOf(first); next += _pagesAtOnce) {
      final last = math.min(pagesOf(first), next + _pagesAtOnce - 1);
      pages.addAll(await Future.wait([for (var number = next; number <= last; number++) page(number)]));
    }
    // A row added meanwhile pushes others onto the next page, where they come
    // back a second time.
    final seen = <Object?>{};
    return [
      for (final row in pages.expand(rowsOf))
        if (seen.add(row['id'])) row,
    ];
  }
}
