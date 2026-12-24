import 'dart:io';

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
import 'package:reloop_mobile/features/admin/admin_reports_screen.dart';
import 'package:reloop_mobile/features/admin/admin_trips_screen.dart';
import 'package:reloop_mobile/features/campaigns/campaigns_screen.dart';
import 'package:reloop_mobile/features/superadmin/superadmin_dashboard_screen.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

class _MockAuth extends Mock implements AuthProvider {}

class _MockDio extends Mock implements Dio {}

/// Answers every path with everything the screens below read.
class _Api extends Mock implements ApiClient {
  @override
  final Dio dio = _MockDio();

  @override
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) async => Response(
        requestOptions: RequestOptions(path: path),
        data: path == '/api/reports'
            ? 'id\n1\n'
            : <String, dynamic>{
                'campaigns': [
                  {'id': 'c1', 'name': 'Gerakan Bersih Pantai', 'campaignType': 'BEACH_CLEANUP', 'status': 'ACTIVE'},
                ],
                'trips': [
                  {'id': 't1', 'groupName': 'Grup A', 'status': 'PLANNED', '_count': {'bagAssignments': 1, 'validations': 0}},
                ],
                'bags': [
                  {'id': 'b1', 'bagQrCode': 'BAG-1'},
                ],
              },
      );
}

const _screen = Size(1024, 768);
const _share = MethodChannel('dev.fluttercommunity.plus/share');
const _paths = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  late Map<dynamic, dynamic>? shared;
  late Directory temp;

  setUp(() {
    shared = null;
    temp = Directory.systemTemp.createTempSync('reloop_share');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_share, (call) async {
      shared = call.arguments as Map;
      return 'ok';
    });
    messenger.setMockMethodCallHandler(_paths, (_) async => temp.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(_share, null);
      messenger.setMockMethodCallHandler(_paths, null);
      temp.deleteSync(recursive: true);
    });
  });

  Future<void> open(WidgetTester tester, Widget screen, AppRole role) async {
    tester.view
      ..physicalSize = _screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = _MockAuth();
    when(() => auth.user).thenReturn(CurrentUser(id: 'u1', name: 'Uji', email: 'uji@reloop.id', role: role));
    when(() => auth.hasRole(AppRole.SUPERADMIN)).thenReturn(role == AppRole.SUPERADMIN);
    final api = _Api();
    when(() => api.dio.get<ResponseBody>(any(), queryParameters: any(named: 'queryParameters'), options: any(named: 'options')))
        .thenAnswer((_) async => Response(requestOptions: RequestOptions(), data: ResponseBody.fromString('id\n1\n', 200)));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        Provider<ApiClient>.value(value: api),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => screen)]),
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// An iPad opens the share sheet next to a rectangle. It refuses to open
  /// without one, or with one that leaves the screen.
  Future<void> tapAndExpectSheetAtButton(WidgetTester tester, Finder button) async {
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    final tapped = tester.getCenter(button);
    await tester.runAsync(() async {
      await tester.tap(button);
      for (var i = 0; i < 50 && shared == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(shared, isNotNull, reason: 'nothing was shared');
    expect(shared!['originX'], isNotNull, reason: 'no position for the sheet');
    final origin = Rect.fromLTWH(shared!['originX'], shared!['originY'], shared!['originWidth'], shared!['originHeight']);
    expect(origin.isEmpty, isFalse);
    expect(origin.contains(tapped), isTrue, reason: '$origin is not at $tapped');
    expect((Offset.zero & _screen).expandToInclude(origin), Offset.zero & _screen);
  }

  testWidgets('a program', (tester) async {
    await open(tester, const CampaignsScreen(), AppRole.USER);
    await tapAndExpectSheetAtButton(tester, find.byTooltip('Bagikan program'));
  });

  testWidgets('the codes of the bags of a trip', (tester) async {
    await open(tester, const AdminTripsScreen(), AppRole.ADMIN);
    await tester.tap(find.byTooltip('Aksi lain').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat QR'));
    await tester.pumpAndSettle();
    await tapAndExpectSheetAtButton(tester, find.text('Bagikan'));
  });

  testWidgets('a report of an admin', (tester) async {
    await open(tester, const AdminReportsScreen(), AppRole.ADMIN);
    await tapAndExpectSheetAtButton(tester, find.text('Laporan Deposit'));
  });

  testWidgets('a report of a superadmin', (tester) async {
    await open(tester, const SuperadminDashboardScreen(), AppRole.SUPERADMIN);
    await tapAndExpectSheetAtButton(tester, find.text('Pickup'));
  });
}
