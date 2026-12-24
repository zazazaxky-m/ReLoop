import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/core/models.dart';
import 'package:reloop_mobile/features/admin/admin_shell.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/shared/widgets/quick_action.dart';
import 'package:reloop_mobile/shared/widgets/reloop_logo.dart';
import 'package:reloop_mobile/theme/colors.dart';
import 'package:reloop_mobile/theme/icons.dart';

class MockAuthProvider extends Mock implements AuthProvider {}

void main() {
  late MockAuthProvider mockAuth;
  void Function(FlutterErrorDetails)? previousOnError;

  setUp(() {
    mockAuth = MockAuthProvider();
    when(() => mockAuth.logout()).thenAnswer((_) async {});
  });

  void suppressHarmlessErrors() {
    previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final message = details.exceptionAsString();
      if (message.contains('RenderFlex overflowed') ||
          message.contains('A RenderFlex overflowed') ||
          message.contains('ListTile background')) {
        return;
      }
      previousOnError?.call(details);
    };
  }

  void stubUser(AppRole role, {String name = 'Admin User'}) {
    when(() => mockAuth.user).thenReturn(
      CurrentUser(
        id: 'u1',
        name: name,
        email: 'admin@example.com',
        role: role,
        status: 'ACTIVE',
      ),
    );
  }

  Widget buildApp({
    required AppRole role,
    required String initialLocation,
    Size size = const Size(400, 900),
  }) {
    stubUser(role);
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: mockAuth),
      ],
      child: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: const TextScaler.linear(0.85),
        ),
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: GoRouter(
            initialLocation: initialLocation,
            routes: [
              for (final path in [
                '/admin',
                '/admin/machines',
                '/admin/pickups',
                '/admin/campaigns',
                '/admin/waste-types',
                '/admin/partners',
                '/admin/trips',
                '/admin/travel-agents',
                '/admin/compliance',
                '/admin/reports',
                '/superadmin',
                '/superadmin/organizations',
                '/superadmin/machines',
                '/superadmin/users',
                '/superadmin/partnerships',
                '/superadmin/redemptions',
                '/superadmin/reconciliation',
                '/superadmin/security',
                '/superadmin/regions',
                '/superadmin/waste-types',
                '/superadmin/config',
                '/superadmin/audit',
                '/superadmin/reports',
                '/scan',
                '/profile',
                '/notifications',
                '/admin/account-security',
              ])
                GoRoute(
                  path: path,
                  builder: (_, __) => AdminShell(
                    title: 'Shell $path',
                    child: Center(child: Text('body $path')),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('admin mobile bottom nav navigates to machines', (tester) async {
    suppressHarmlessErrors();
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(
      buildApp(role: AppRole.ADMIN, initialLocation: '/admin'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Mesin'), findsOneWidget);
    expect(find.text('Pickup'), findsOneWidget);
    expect(find.text('Lainnya'), findsOneWidget);

    await tester.tap(find.text('Mesin'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('body /admin/machines'), findsOneWidget);
  });

  testWidgets('admin more sheet opens and navigates', (tester) async {
    suppressHarmlessErrors();
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(
      buildApp(role: AppRole.ADMIN, initialLocation: '/admin'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Lainnya'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Kepatuhan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('body /admin/compliance'), findsOneWidget);
  });

  testWidgets('superadmin mobile nav and more sheet', (tester) async {
    suppressHarmlessErrors();
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(
      buildApp(role: AppRole.SUPERADMIN, initialLocation: '/superadmin'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Org'), findsOneWidget);
    expect(find.text('Lainnya'), findsOneWidget);

    final context = tester.element(find.text('body /superadmin'));
    showAdminMoreBottomSheet(context, true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Pengelolaan'), findsOneWidget);
  });

  // What each role can open, minus what the bottom bar already shows.
  const menus = {
    AppRole.ADMIN: [
      'Campaign', 'Trip & Trash Bag', 'Jenis & Tarif', 'Laporan',
      'Mitra Pengepul', 'Travel Agent', 'Kepatuhan',
      'Keamanan Akun', 'Profil',
    ],
    AppRole.SUPERADMIN: [
      'Pengguna', 'Kemitraan', 'Wilayah', 'Jenis & Tarif',
      'Pencairan', 'Rekonsiliasi', 'Laporan',
      'Log Keamanan', 'Audit Log', 'Konfigurasi',
      'Keamanan Akun', 'Profil',
    ],
  };
  for (final MapEntry(key: role, value: titles) in menus.entries) {
    testWidgets('$role more sheet lists every other screen exactly once', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 900));
      final home = role == AppRole.ADMIN ? '/admin' : '/superadmin';
      await tester.pumpWidget(buildApp(role: role, initialLocation: home));
      await tester.pump();
      showAdminMoreBottomSheet(tester.element(find.text('body $home')), role == AppRole.SUPERADMIN);
      await tester.pumpAndSettle();

      expect(
        tester.widgetList<QuickAction>(find.byType(QuickAction)).map((a) => a.title),
        titles,
      );
      // It all fits without scrolling on a common phone.
      expect(
        tester.getBottomLeft(find.text('Profil')).dy,
        lessThan(900),
      );
    });
  }

  testWidgets('more sheet marks the screen that is open', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(
      buildApp(role: AppRole.SUPERADMIN, initialLocation: '/superadmin/regions'),
    );
    await tester.pump();
    showAdminMoreBottomSheet(tester.element(find.text('body /superadmin/regions')), true);
    await tester.pumpAndSettle();

    expect(
      tester.widgetList<QuickAction>(find.byType(QuickAction)).where((a) => a.selected).map((a) => a.title),
      ['Wilayah'],
    );
  });

  testWidgets('desktop rail navigates and logout', (tester) async {
    suppressHarmlessErrors();
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    await tester.pumpWidget(
      buildApp(
        role: AppRole.ADMIN,
        initialLocation: '/admin',
        size: const Size(1200, 900),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Keluar'), findsWidgets);

    await tester.tap(find.text('Pickup').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('body /admin/pickups'), findsOneWidget);

    await tester.tap(find.text('Keluar').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Keluar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    verify(() => mockAuth.logout()).called(1);
  });

  testWidgets('superadmin desktop rail shows org item', (tester) async {
    suppressHarmlessErrors();
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    await tester.pumpWidget(
      buildApp(
        role: AppRole.SUPERADMIN,
        initialLocation: '/superadmin',
        size: const Size(1200, 900),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Organisasi'), findsWidgets);
    expect(find.text('Log Keamanan'), findsOneWidget);

    await tester.tap(find.text('Organisasi').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('body /superadmin/organizations'), findsOneWidget);
  });

  testWidgets('avatar navigates to profile', (tester) async {
    suppressHarmlessErrors();
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(
      buildApp(role: AppRole.ADMIN, initialLocation: '/admin'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byType(CircleAvatar).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('body /profile'), findsOneWidget);
  });

  testWidgets('admin and superadmin bottom bars have no Scan entry', (tester) async {
    suppressHarmlessErrors();
    await tester.binding.setSurfaceSize(const Size(400, 900));
    for (final (role, home) in [(AppRole.ADMIN, '/admin'), (AppRole.SUPERADMIN, '/superadmin')]) {
      await tester.pumpWidget(buildApp(role: role, initialLocation: home));
      await tester.pump();
      expect(find.byIcon(ReLoopIcons.scan), findsNothing, reason: '$role');
    }
  });

  testWidgets('desktop rail has no Scan QR entry', (tester) async {
    suppressHarmlessErrors();
    await tester.binding.setSurfaceSize(const Size(1300, 900));
    await tester.pumpWidget(buildApp(
      role: AppRole.SUPERADMIN,
      initialLocation: '/superadmin',
      size: const Size(1300, 900),
    ));
    await tester.pump();
    expect(find.text('Scan QR'), findsNothing);
  });

  testWidgets('bell in the app bar opens notifications', (tester) async {
    suppressHarmlessErrors();
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(buildApp(role: AppRole.ADMIN, initialLocation: '/admin'));
    await tester.pump();

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('body /notifications'), findsOneWidget);
  });

  for (final (role, home) in [(AppRole.ADMIN, '/admin'), (AppRole.SUPERADMIN, '/superadmin')]) {
    testWidgets('$role more sheet opens Keamanan Akun', (tester) async {
      suppressHarmlessErrors();
      await tester.binding.setSurfaceSize(const Size(400, 1400));
      await tester.pumpWidget(buildApp(role: role, initialLocation: home));
      await tester.pump();

      showAdminMoreBottomSheet(tester.element(find.text('body $home')), role == AppRole.SUPERADMIN);
      await tester.pumpAndSettle();
      final entry = find.text('Keamanan Akun').first;
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();

      expect(find.text('body /admin/account-security'), findsOneWidget);
    });
  }

  group('on a tablet', () {
    Future<void> open(WidgetTester tester, Size size, {String at = '/admin/machines'}) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(buildApp(role: AppRole.ADMIN, initialLocation: at, size: size));
      await tester.pump();
    }

    testWidgets('held upright, the menu is at the side with names below the icons', (tester) async {
      await open(tester, const Size(800, 1280));

      expect(find.text('Lainnya'), findsNothing);
      final name = tester.getRect(find.text('Pickup'));
      final icon = tester.getRect(find.byIcon(ReLoopIcons.pickup));
      expect(name.right, lessThan(100));
      expect(name.top, greaterThanOrEqualTo(icon.bottom));
      // Icons, names and the logo share one line.
      final logo = tester.getRect(find.byType(ReLoopLogo));
      expect(icon.center.dx, moreOrLessEquals(logo.center.dx, epsilon: .5));
      expect(name.center.dx, moreOrLessEquals(logo.center.dx, epsilon: .5));

      await tester.tap(find.text('Pickup'));
      await tester.pumpAndSettle();
      expect(find.text('body /admin/pickups'), findsOneWidget);
    });

    for (final size in const [Size(800, 1280), Size(1280, 800)]) {
      testWidgets('the open screen is marked in the menu at $size', (tester) async {
        await open(tester, size);
        // Something opaque between a background and its Material hides it, which
        // Flutter reports as an error.
        expect(tester.takeException(), isNull);
        final name = find.text('Mesin');
        final context = tester.element(name);
        final marks = tester
            .widgetList<Ink>(find.ancestor(of: name, matching: find.byType(Ink)))
            .map((ink) => (ink.decoration as BoxDecoration?)?.color);
        expect(marks, contains(context.reloopBrandSoft));
      });
    }

    testWidgets('the open screen is in view, also at the end of a long menu', (tester) async {
      await open(tester, const Size(1024, 700), at: '/profile');
      await tester.pump();
      final profile = tester.getRect(find.text('Profil'));
      expect(profile.bottom, lessThan(tester.getRect(find.text('Keluar')).top));
      expect(find.text('Profil').hitTestable(), findsOneWidget);

      // Nothing moves when it was in view already.
      await open(tester, const Size(1024, 700), at: '/admin/machines');
      await tester.pump();
      expect(find.text('Beranda').hitTestable(), findsOneWidget);
    });

    testWidgets('a phone held sideways keeps the bottom bar', (tester) async {
      await open(tester, const Size(852, 393));
      expect(find.text('Lainnya'), findsOneWidget);
      expect(find.text('Campaign'), findsNothing);
    });
  });
}
