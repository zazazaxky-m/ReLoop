import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:reloop_mobile/core/api_client.dart';
import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/core/models.dart';
import 'package:reloop_mobile/core/router.dart';
import 'package:reloop_mobile/providers/theme_provider.dart';
import 'package:reloop_mobile/services/analytics_service.dart';
import 'package:reloop_mobile/services/notification_service.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

import 'mocks.dart';

class HarnessAuth extends Mock implements AuthProvider {}

class _Notifications extends Mock implements NotificationService {
  @override
  void Function(String route, Map<String, String>? params)? onNotificationTap;
}

class _Analytics extends Mock implements AnalyticsService {}

/// The real screens inside the real menus, with a server that answers from a
/// map. Layout errors are not filtered: one fails the test.
class AppHarness {
  AppHarness(this.tester, {this.role = AppRole.USER, this.answers = const {}});

  final WidgetTester tester;

  /// Null is someone who is not signed in.
  final AppRole? role;

  /// What `GET <path>` returns; `{}` for every other path.
  final Map<String, Map<String, dynamic>> answers;

  final api = MockApiClient();
  final auth = HarnessAuth();
  late final GoRouter router;

  /// The letters of a phone. The font of the test framework is much wider and
  /// makes text overflow that fits in the app.
  static Future<void> loadFonts() async {
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root == null) return;
    final loader = FontLoader('Roboto');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      final file = File('$root/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf');
      if (file.existsSync()) {
        loader.addFont(file.readAsBytes().then(ByteData.sublistView));
      }
    }
    await loader.load();
  }

  Future<void> open(
    String path, {
    Size size = const Size(360, 800),
    double textScale = 1,
  }) async {
    FlutterSecureStorage.setMockInitialValues({'onboarding_completed': 'true'});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewPadding = const FakeViewPadding(top: 24);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final role = this.role;
    final home = switch (role) {
      AppRole.USER => '/dashboard',
      AppRole.PENGEPUL => '/pengepul/dashboard',
      AppRole.ADMIN => '/admin',
      AppRole.SUPERADMIN => '/superadmin',
      null => '/login',
    };
    final user = role == null
        ? null
        : CurrentUser(id: 'u1', name: 'Budi', email: 'budi@reloop.id', role: role);
    when(() => auth.isAuthenticated).thenReturn(user != null);
    when(() => auth.mfaPending).thenReturn(false);
    when(() => auth.isLoading).thenReturn(false);
    when(() => auth.error).thenReturn(null);
    when(() => auth.user).thenReturn(user);
    when(() => auth.dashboardRoute).thenReturn(home);
    when(() => auth.checkSession()).thenAnswer((_) async => user);
    when(() => auth.logout()).thenAnswer((_) async {});
    for (final other in AppRole.values) {
      when(() => auth.hasRole(other)).thenReturn(other == role);
    }

    Future<Response<dynamic>> answer(Invocation call) async {
      final asked = call.positionalArguments.first as String;
      return Response(
        requestOptions: RequestOptions(path: asked),
        data: answers[asked] ?? <String, dynamic>{},
      );
    }

    when(() => api.get(any())).thenAnswer(answer);
    when(() => api.get(any(), queryParameters: any(named: 'queryParameters')))
        .thenAnswer(answer);
    when(() => api.post(any(), data: any(named: 'data'))).thenAnswer(answer);
    when(() => api.patch(any(), data: any(named: 'data'))).thenAnswer(answer);

    final analytics = _Analytics();
    when(() => analytics.logScreenView(screenName: any(named: 'screenName')))
        .thenAnswer((_) async {});

    router = AppRouter(auth, _Notifications(), analytics: analytics).router;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          Provider<ApiClient>.value(value: api),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await settle();
    router.go(path);
    await settle();
  }

  /// Long enough for pages, dialogs and answers. `pumpAndSettle` never ends on
  /// screens with an endless animation.
  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await settle();
    await tester.tap(finder);
    await settle();
  }

  /// Taps [field], and the keyboard comes up like on a phone held sideways.
  Future<void> openKeyboard(Finder field, {double height = 236}) async {
    await tester.ensureVisible(field);
    await settle();
    await tester.showKeyboard(field);
    tester.view.viewInsets = FakeViewPadding(bottom: height);
    await settle();
  }

  /// What is left of the screen between the status bar and the keyboard.
  Rect get room => Rect.fromLTRB(
        0,
        24,
        tester.view.physicalSize.width,
        tester.view.physicalSize.height - tester.view.viewInsets.bottom,
      );
}
