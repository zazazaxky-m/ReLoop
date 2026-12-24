import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/features/auth/register_screen.dart';
import 'package:reloop_mobile/core/auth_provider.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:mocktail/mocktail.dart';
import 'package:go_router/go_router.dart';
import 'package:reloop_mobile/theme/icons.dart';

class MockAuthProvider extends Mock implements AuthProvider {}

void main() {
  late MockAuthProvider mockAuth;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    mockAuth = MockAuthProvider();
    when(() => mockAuth.isLoading).thenReturn(false);
    when(() => mockAuth.error).thenReturn(null);
  });

  Widget buildScreen({String initial = '/'}) {
    final router = GoRouter(
      initialLocation: initial,
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => const Scaffold(body: Text('login page')),
        ),
        GoRoute(
          path: '/',
          builder: (context, state) => const RegisterScreen(),
        ),
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const Scaffold(body: Text('dash')),
        ),
        GoRoute(
          path: '/onboarding',
          builder: (context, state) =>
              const Scaffold(body: Text('onboarding page')),
        ),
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

  testWidgets('RegisterScreen renders fields and button', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    expect(find.text('Daftar ReLoop'), findsOneWidget);
    expect(find.text('MULAI PERJALANANMU'), findsNothing);
    expect(find.text('Satu menit untuk mulai memberi dampak.'), findsNothing);
    expect(find.byType(TextFormField), findsNWidgets(4));
    expect(find.text('Daftar'), findsWidgets);
  });

  testWidgets('RegisterScreen calls auth register on valid submit',
      (tester) async {
    when(() => mockAuth.register(any(), any(), any(), any()))
        .thenAnswer((_) async => true);
    when(() => mockAuth.dashboardRoute).thenReturn('/dashboard');

    await tester.pumpWidget(buildScreen());
    await tester.pump();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'John Doe');
    await tester.enterText(fields.at(1), 'test@example.com');
    await tester.enterText(fields.at(2), '081234567890');
    await tester.enterText(fields.at(3), 'password1234');
    await tester.pumpAndSettle();

    final submitButton = find.text('Daftar').last;
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    verify(() => mockAuth.register(
          'John Doe',
          'test@example.com',
          'password1234',
          '081234567890',
        )).called(1);
    expect(find.text('dash'), findsOneWidget);
  });

  testWidgets('rejects a password the server would refuse', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'John Doe');
    await tester.enterText(fields.at(1), 'test@example.com');
    await tester.enterText(fields.at(2), '081234567890');
    await tester.enterText(fields.at(3), 'password123'); // 11 characters

    final submitButton = find.text('Daftar').last;
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Password minimal 12 karakter'), findsOneWidget);
    verifyNever(() => mockAuth.register(any(), any(), any(), any()));
  });

  testWidgets('toggles password visibility', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    expect(find.byIcon(ReLoopIcons.hide), findsOneWidget);
    await tester.ensureVisible(find.byIcon(ReLoopIcons.hide));
    await tester.tap(find.byIcon(ReLoopIcons.hide));
    await tester.pump();
    expect(find.byIcon(ReLoopIcons.show), findsOneWidget);
  });

  testWidgets('shows auth error banner', (tester) async {
    when(() => mockAuth.error).thenReturn('Email sudah terdaftar');
    await tester.pumpWidget(buildScreen());
    await tester.pump();
    expect(find.text('Email sudah terdaftar'), findsOneWidget);
  });

  testWidgets('pops to previous route on Sudah punya akun', (tester) async {
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/register'),
              child: const Text('Go register'),
            ),
          ),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) => const RegisterScreen(),
        ),
        GoRoute(
          path: '/onboarding',
          builder: (context, state) =>
              const Scaffold(body: Text('onboarding page')),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: mockAuth),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: router,
        ),
      ),
    );
    await tester.tap(find.text('Go register'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.textContaining('Sudah punya akun'));
    await tester.tap(find.textContaining('Sudah punya akun'));
    await tester.pumpAndSettle();
    expect(find.text('Go register'), findsOneWidget);
  });

  testWidgets('navigates to onboarding', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.pump();
    await tester.ensureVisible(find.textContaining('Kembali ke pengenalan'));
    await tester.tap(find.textContaining('Kembali ke pengenalan'));
    await tester.pumpAndSettle();
    expect(find.text('onboarding page'), findsOneWidget);
  });

  testWidgets('form keeps a readable width on a tablet', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(buildScreen());
    await tester.pump();

    expect(tester.getSize(find.byType(TextFormField).first).width, lessThanOrEqualTo(480));
  });
}
