import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/features/auth/login_screen.dart';
import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:mocktail/mocktail.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:reloop_mobile/theme/icons.dart';

class MockAuthProvider extends Mock implements AuthProvider {}

void main() {
  late MockAuthProvider mockAuth;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    mockAuth = MockAuthProvider();
    when(() => mockAuth.isLoading).thenReturn(false);
    when(() => mockAuth.error).thenReturn(null);
    when(() => mockAuth.mfaPending).thenReturn(false);
  });

  Widget buildScreen({List<RouteBase> extraRoutes = const []}) {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (context, state) => const LoginScreen()),
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const Scaffold(body: Text('dash')),
        ),
        GoRoute(
          path: '/forgot-password',
          builder: (context, state) =>
              const Scaffold(body: Text('forgot page')),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) =>
              const Scaffold(body: Text('register page')),
        ),
        GoRoute(
          path: '/onboarding',
          builder: (context, state) =>
              const Scaffold(body: Text('onboarding page')),
        ),
        ...extraRoutes,
      ],
    );

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: mockAuth),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
      ),
    );
  }

  testWidgets('LoginScreen renders fields and button', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    // One heading: no kicker above it and no slogan below it.
    expect(find.text('Masuk ke ReLoop'), findsOneWidget);
    expect(find.text('SELAMAT DATANG KEMBALI'), findsNothing);
    expect(find.text('Lanjutkan aksi baikmu dari sini.'), findsNothing);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('Masuk'), findsWidgets);
  });

  testWidgets('LoginScreen calls auth login on valid submit', (tester) async {
    when(() => mockAuth.login(any(), any())).thenAnswer((_) async => true);
    when(() => mockAuth.dashboardRoute).thenReturn('/dashboard');

    await tester.pumpWidget(buildScreen());
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).first, 'test@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'password123');
    await tester.pumpAndSettle();

    final submitButton = find.text('Masuk').last;
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    verify(() => mockAuth.login('test@example.com', 'password123')).called(1);
    expect(find.text('dash'), findsOneWidget);
  });

  testWidgets('toggles password visibility', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    expect(find.byIcon(ReLoopIcons.hide), findsOneWidget);
    await tester.tap(find.byIcon(ReLoopIcons.hide));
    await tester.pump();
    expect(find.byIcon(ReLoopIcons.show), findsOneWidget);
  });

  testWidgets('shows auth error banner', (tester) async {
    when(() => mockAuth.error).thenReturn('Email atau password salah');
    await tester.pumpWidget(buildScreen());
    await tester.pump();
    expect(find.text('Email atau password salah'), findsOneWidget);
  });

  testWidgets('navigates to forgot password and register', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    await tester.ensureVisible(find.text('Lupa kata sandi?'));
    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();
    expect(find.text('forgot page'), findsOneWidget);

    // Go back via router by rebuilding at login
    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.ensureVisible(find.textContaining('Belum punya akun'));
    await tester.tap(find.textContaining('Belum punya akun'));
    await tester.pumpAndSettle();
    expect(find.text('register page'), findsOneWidget);
  });

  testWidgets('navigates to onboarding', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    await tester.ensureVisible(find.textContaining('Kembali ke pengenalan'));
    await tester.tap(find.textContaining('Kembali ke pengenalan'));
    await tester.pumpAndSettle();
    expect(find.text('onboarding page'), findsOneWidget);
  });

  testWidgets('submits via password field onFieldSubmitted', (tester) async {
    when(() => mockAuth.login(any(), any())).thenAnswer((_) async => true);
    when(() => mockAuth.dashboardRoute).thenReturn('/dashboard');

    await tester.pumpWidget(buildScreen());
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).first, 'a@b.com');
    await tester.enterText(find.byType(TextFormField).last, 'password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    verify(() => mockAuth.login('a@b.com', 'password')).called(1);
  });

  testWidgets('validation blocks empty submit', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    await tester.tap(find.text('Masuk').last);
    await tester.pumpAndSettle();
    verifyNever(() => mockAuth.login(any(), any()));
    expect(find.text('Email wajib diisi'), findsOneWidget);
  });

  testWidgets('invalid email format validation', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
    await tester.enterText(find.byType(TextFormField).last, 'password123');
    await tester.tap(find.text('Masuk').last);
    await tester.pumpAndSettle();

    expect(find.text('Format email tidak valid'), findsOneWidget);
    verifyNever(() => mockAuth.login(any(), any()));
  });

  testWidgets('empty password validation', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).first, 'a@b.com');
    await tester.tap(find.text('Masuk').last);
    await tester.pumpAndSettle();

    expect(find.text('Password wajib diisi'), findsOneWidget);
  });

  testWidgets('short password validation', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).first, 'a@b.com');
    await tester.enterText(find.byType(TextFormField).last, '12345');
    await tester.tap(find.text('Masuk').last);
    await tester.pumpAndSettle();

    expect(find.text('Password minimal 6 karakter'), findsOneWidget);
    verifyNever(() => mockAuth.login(any(), any()));
  });

  testWidgets('failed login stays on screen', (tester) async {
    when(() => mockAuth.login(any(), any())).thenAnswer((_) async => false);
    when(() => mockAuth.error).thenReturn('Email atau password salah');

    await tester.pumpWidget(buildScreen());
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).first, 'a@b.com');
    await tester.enterText(find.byType(TextFormField).last, 'password');
    await tester.tap(find.text('Masuk').last);
    await tester.pumpAndSettle();

    expect(find.text('dash'), findsNothing);
    expect(find.text('Masuk ke ReLoop'), findsOneWidget);
  });

  testWidgets('loading disables submit button', (tester) async {
    when(() => mockAuth.isLoading).thenReturn(true);
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    // isLoading replaces label with spinner
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    verifyNever(() => mockAuth.login(any(), any()));
  });

  group('MFA step', () {
    Future<void> submitLogin(WidgetTester tester) async {
      await tester.enterText(find.byType(TextFormField).first, 'admin@reloop.id');
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      final submit = find.text('Masuk').last;
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
    }

    setUp(() {
      when(() => mockAuth.login(any(), any())).thenAnswer((_) async => false);
      when(() => mockAuth.mfaPending).thenReturn(true);
      when(() => mockAuth.dashboardRoute).thenReturn('/dashboard');
    });

    testWidgets('asks for the authenticator code and signs in', (tester) async {
      when(() => mockAuth.verifyMfa(any())).thenAnswer((_) async => true);
      await tester.pumpWidget(buildScreen());
      await tester.pump();

      await submitLogin(tester);
      expect(find.text('Verifikasi MFA'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('mfa-code')), '123456');
      await tester.tap(find.text('Verifikasi'));
      await tester.pumpAndSettle();

      verify(() => mockAuth.verifyMfa('123456')).called(1);
      expect(find.text('dash'), findsOneWidget);
    });

    testWidgets('keeps the dialog open and shows a wrong-code error', (tester) async {
      when(() => mockAuth.verifyMfa(any())).thenAnswer((_) async => false);
      await tester.pumpWidget(buildScreen());
      await tester.pump();

      await submitLogin(tester);
      when(() => mockAuth.error).thenReturn('Kode MFA tidak valid');
      await tester.enterText(find.byKey(const Key('mfa-code')), '000000');
      await tester.tap(find.text('Verifikasi'));
      await tester.pumpAndSettle();

      expect(find.text('Verifikasi MFA'), findsOneWidget);
      expect(find.text('Kode MFA tidak valid'), findsWidgets);
      expect(find.text('dash'), findsNothing);
    });

    testWidgets('rejects a code that is not 6 digits without calling the API', (tester) async {
      await tester.pumpWidget(buildScreen());
      await tester.pump();

      await submitLogin(tester);
      await tester.enterText(find.byKey(const Key('mfa-code')), '12');
      await tester.tap(find.text('Verifikasi'));
      await tester.pumpAndSettle();

      expect(find.text('Kode MFA harus 6 digit'), findsOneWidget);
      verifyNever(() => mockAuth.verifyMfa(any()));
    });

    testWidgets('cancelling drops the challenge', (tester) async {
      when(() => mockAuth.cancelMfa()).thenReturn(null);
      await tester.pumpWidget(buildScreen());
      await tester.pump();

      await submitLogin(tester);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      verify(() => mockAuth.cancelMfa()).called(1);
      expect(find.text('Verifikasi MFA'), findsNothing);
    });

    testWidgets('submitting the code from the keyboard verifies it', (tester) async {
      when(() => mockAuth.verifyMfa(any())).thenAnswer((_) async => true);
      await tester.pumpWidget(buildScreen());
      await tester.pump();

      await submitLogin(tester);
      await tester.enterText(find.byKey(const Key('mfa-code')), '654321');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      verify(() => mockAuth.verifyMfa('654321')).called(1);
    });
  });

  testWidgets('form keeps a readable width on a tablet', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    expect(tester.getSize(find.byType(TextFormField).first).width, lessThanOrEqualTo(480));
  });
}
