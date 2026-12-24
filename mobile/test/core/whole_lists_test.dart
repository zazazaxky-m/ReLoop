import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/core/api_client.dart';

/// Pages [rows] the way the server does: 50 at a time unless asked for more,
/// and never more than 100.
class _PagedApi extends ApiClient {
  _PagedApi(this.rows);

  List<Map<String, dynamic>> rows;
  final requests = <Map<String, dynamic>>[];
  int running = 0;
  int mostAtOnce = 0;
  void Function(int page)? onPage;

  @override
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) async {
    final query = queryParameters ?? const {};
    requests.add(query);
    mostAtOnce = ++running > mostAtOnce ? running : mostAtOnce;
    await Future<void>.delayed(Duration.zero);
    running--;
    final page = query['page'] as int? ?? 1;
    final limit = (query['limit'] as int? ?? 50).clamp(1, 100);
    onPage?.call(page);
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {
        'users': rows.skip((page - 1) * limit).take(limit).toList(),
        'pagination': {'page': page, 'limit': limit, 'total': rows.length, 'totalPages': (rows.length / limit).ceil()},
      },
    );
  }
}

List<Map<String, dynamic>> _users(int count) => [for (var i = 0; i < count; i++) {'id': 'u$i'}];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a list of one page takes one request', () async {
    final api = _PagedApi(_users(50));
    expect(await api.getAll('/api/users', 'users'), hasLength(50));
    expect(api.requests, [isEmpty]);
  });

  test('a longer list arrives whole and in order', () async {
    final api = _PagedApi(_users(730));
    final rows = await api.getAll('/api/users', 'users');
    expect(rows, api.rows);
    expect(api.requests.length, lessThanOrEqualTo(9));
    expect(api.mostAtOnce, lessThanOrEqualTo(4));
  });

  test('every page keeps the filters', () async {
    final api = _PagedApi(_users(230));
    await api.getAll('/api/users', 'users', queryParameters: {'status': 'ACTIVE'});
    expect(api.requests, everyElement(containsPair('status', 'ACTIVE')));
  });

  test('a row pushed to the next page by a new one is listed once', () async {
    final api = _PagedApi(_users(150));
    var added = false;
    api.onPage = (page) {
      if (page != 2 || added) return;
      added = true;
      api.rows = [{'id': 'new'}, ...api.rows];
    };
    final ids = (await api.getAll('/api/users', 'users')).map((row) => row['id']).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids, containsAll(_users(150).map((row) => row['id'])));
  });

  test('a page that fails fails the list, so nobody mistakes a part for the whole', () async {
    final api = _PagedApi(_users(230))
      ..onPage = (page) {
        if (page == 3) throw DioException(requestOptions: RequestOptions(path: '/api/users'));
      };
    await expectLater(api.getAll('/api/users', 'users'), throwsA(isA<DioException>()));
  });

  test('an answer without page data counts as whole', () async {
    final api = _NoPages();
    expect(await api.getAll('/api/users', 'users'), hasLength(2));
    expect(await api.getAll('/api/users', 'missing'), isEmpty);
  });
}

class _NoPages extends ApiClient {
  @override
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) async =>
      Response(requestOptions: RequestOptions(path: path), data: {'users': _users(2)});
}
