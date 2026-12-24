import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/form_dialog.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

void main() {
  Future<void> open(WidgetTester tester, Size size, {int fields = 2}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialog) => FormDialog(
                title: const Text('Judul'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [for (var i = 0; i < fields; i++) TextField(key: Key('field$i'))],
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Batal')),
                  TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Simpan')),
                ],
              ),
            ),
            child: const Text('Buka'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
  }

  testWidgets('on a phone held sideways the open field stays above the keyboard', (tester) async {
    await open(tester, const Size(800, 360));
    await tester.enterText(find.byKey(const Key('field1')), 'isi');
    tester.view.viewInsets = const FakeViewPadding(bottom: 236);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final field = tester.getRect(find.byKey(const Key('field1')));
    expect(field.top, greaterThanOrEqualTo(24));
    expect(field.bottom, lessThanOrEqualTo(360 - 236));
  });

  testWidgets('keeps the text and the focus while the keyboard comes up', (tester) async {
    await open(tester, const Size(800, 360));
    await tester.enterText(find.byKey(const Key('field0')), 'isi');
    tester.view.viewInsets = const FakeViewPadding(bottom: 236);
    await tester.pumpAndSettle();

    expect(find.text('isi'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('its buttons can be reached above the keyboard', (tester) async {
    await open(tester, const Size(800, 360));
    tester.view.viewInsets = const FakeViewPadding(bottom: 236);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Judul'), findsNothing);
  });

  testWidgets('with room enough the buttons stay in place below a long form', (tester) async {
    await open(tester, const Size(360, 800), fields: 20);
    final before = tester.getRect(find.text('Simpan'));
    await tester.drag(find.byKey(const Key('field3')), const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Simpan')), before);
  });
}
