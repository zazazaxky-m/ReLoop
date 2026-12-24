import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reloop_mobile/features/scan/scan_screen.dart';
import 'package:reloop_mobile/shared/widgets/bag_qr_scanner.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_camera.dart';

void main() {
  late FakeCamera camera;
  setUpAll(AppHarness.loadFonts);
  setUp(() => MobileScannerPlatform.instance = camera = FakeCamera());

  const session = {
    '/api/scan': {
      'machine': {'id': 'm1', 'machineCode': 'RLP-001', 'name': 'Mesin Alun-alun', 'status': 'ONLINE'},
      'session': {'id': 's1', 'status': 'ACTIVE', 'items': <dynamic>[]},
    },
  };

  Finder overlay() => find.byKey(const Key('scan-reticle'));

  for (final (name, size) in [
    ('phone', const Size(360, 800)),
    ('small phone', const Size(320, 640)),
    ('phone held sideways', const Size(800, 360)),
    ('tablet', const Size(1280, 800)),
  ]) {
    testWidgets('the frame stays inside the camera picture on a $name', (tester) async {
      final app = AppHarness(tester);
      await app.open('/scan', size: size);

      expect(tester.takeException(), isNull);
      final picture = tester.getRect(find.byType(MobileScanner));
      final frame = tester.getRect(overlay());
      expect(picture.contains(frame.topLeft), isTrue, reason: '$frame in $picture');
      expect(picture.contains(frame.bottomRight), isTrue, reason: '$frame in $picture');
      expect(frame.width, greaterThanOrEqualTo(180), reason: 'large enough to aim');
      expect(find.text('Arahkan kamera ke QR mesin').hitTestable(), findsOneWidget);
    });
  }

  /// The scanner package waits for a stream that the fake clock never finishes.
  Future<void> realTime(WidgetTester tester) =>
      tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));

  testWidgets('turning the phone keeps the camera running', (tester) async {
    final app = AppHarness(tester);
    await app.open('/scan');
    expect((camera.starts, camera.stops), (1, 0));
    tester.view.physicalSize = const Size(800, 360);
    await app.settle();
    await realTime(tester);
    expect((camera.starts, camera.stops), (1, 0));
  });

  testWidgets('turning the phone keeps the camera of the bag scanner running', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const BagQrScannerScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    tester.view.physicalSize = const Size(800, 360);
    await tester.pump(const Duration(milliseconds: 100));
    await realTime(tester);
    expect((camera.starts, camera.stops), (1, 0));
  });

  group('without access to the camera', () {
    final opened = <String>[];
    setUp(() {
      camera.denied = true;
      opened.clear();
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('id.reloop/app_settings'), (call) async {
        opened.add(call.method);
        return true;
      });
    });

    testWidgets('the settings of the app are one tap away', (tester) async {
      final app = AppHarness(tester);
      await app.open('/scan');
      await app.tap(find.text('Buka Pengaturan'));
      expect(opened, ['open']);
    });

    testWidgets('the camera starts by itself after allowing it there', (tester) async {
      final app = AppHarness(tester);
      await app.open('/scan');
      await app.tap(find.text('Buka Pengaturan'));
      final before = camera.starts;

      camera.denied = false;
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await app.settle();

      expect(camera.starts, greaterThan(before));
      expect(find.text('Buka Pengaturan'), findsNothing);
      expect(overlay(), findsOneWidget);
    });

    // Android's own question also pauses the app. Starting the camera again
    // when it closes would ask a second time right away.
    testWidgets('coming back from elsewhere does not ask again', (tester) async {
      final app = AppHarness(tester);
      await app.open('/scan');
      final before = camera.starts;
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await app.settle();
      expect(camera.starts, before);
    });

    testWidgets('fits a phone held sideways', (tester) async {
      final app = AppHarness(tester);
      await app.open('/scan', size: const Size(800, 360));
      expect(tester.takeException(), isNull);
      expect(find.text('Buka Pengaturan').hitTestable(), findsOneWidget);
    });

    testWidgets('the bag scanner leads to the settings too', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const BagQrScannerScreen()));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Buka Pengaturan'));
      expect(opened, ['open']);
    });
  });

  group('typing instead of scanning', () {
    testWidgets('asks for the link in the QR code, which is what works', (tester) async {
      final app = AppHarness(tester);
      await app.open('/scan');
      await app.tap(find.text('Tempel tautan QR'));
      expect(find.byType(TextField), findsOneWidget);
      expect(find.textContaining('Kode mesin atau'), findsNothing);
    });

    testWidgets('sends the pasted link', (tester) async {
      final app = AppHarness(tester, answers: session);
      await app.open('/scan');
      await app.tap(find.text('Tempel tautan QR'));
      await tester.enterText(find.byType(TextField), ' https://reloop.id/scan?machine=RLP-001&token=abc ');
      await app.tap(find.text('Lanjut'));

      expect(tester.takeException(), isNull);
      verify(() => app.api.post('/api/scan', data: {'machineCode': 'RLP-001', 'token': 'abc'})).called(1);
      expect(find.text('Mesin Alun-alun'), findsOneWidget);
    });

    testWidgets('explains that a machine code alone is not enough', (tester) async {
      final app = AppHarness(tester);
      await app.open('/scan');
      final scan = tester.state<ScanScreenState>(find.byType(ScanScreen));
      await scan.debugHandleQrCode('RLP-001');
      await app.settle();

      expect(find.textContaining('Kode mesin saja tidak cukup'), findsOneWidget);
      verifyNever(() => app.api.post('/api/scan', data: any(named: 'data')));
    });
  });

  testWidgets('an answer that arrives after leaving does not break anything', (tester) async {
    final app = AppHarness(tester);
    await app.open('/scan');
    final answer = Completer<Response<dynamic>>();
    when(() => app.api.post('/api/scan', data: any(named: 'data'))).thenAnswer((_) => answer.future);
    final scan = tester.state<ScanScreenState>(find.byType(ScanScreen));
    final request = scan.debugHandleQrCode('https://reloop.id/scan?machine=RLP-001&token=abc');

    app.router.go('/dashboard');
    await app.settle();
    expect(find.byType(ScanScreen), findsNothing);
    answer.complete(
      Response(requestOptions: RequestOptions(path: '/api/scan'), data: session['/api/scan']),
    );
    await request;
    expect(tester.takeException(), isNull);
  });

  testWidgets('the bag scanner fits a phone held sideways with the keyboard up', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 360);
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const BagQrScannerScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull, reason: 'without keyboard');

    await tester.showKeyboard(find.byType(EditableText));
    tester.view.viewInsets = const FakeViewPadding(bottom: 236);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull, reason: 'with keyboard');
    expect(tester.getRect(find.byType(EditableText)).bottom, lessThanOrEqualTo(360 - 236));
    expect(find.text('Pakai').hitTestable(), findsOneWidget);
  });
}
