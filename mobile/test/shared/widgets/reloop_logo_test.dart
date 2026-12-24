import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/reloop_logo.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

void main() {
  Future<String> assetFor(WidgetTester tester, ThemeData theme, {bool compact = false}) async {
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(body: ReLoopLogo(compact: compact)),
    ));
    await tester.pumpAndSettle();
    final picture = tester.widget<SvgPicture>(find.byType(SvgPicture));
    return (picture.bytesLoader as SvgAssetLoader).assetName;
  }

  testWidgets('ReLoopLogo renders SvgPicture', (WidgetTester tester) async {
    expect(await assetFor(tester, AppTheme.light, compact: true), 'assets/images/reloop-logo.svg');
  });

  testWidgets('the wordmark uses light letters on a dark background', (tester) async {
    expect(await assetFor(tester, AppTheme.light), 'assets/images/reloop-logo-name.svg');
    expect(await assetFor(tester, AppTheme.dark), 'assets/images/reloop-logo-name-dark.svg');
    expect(tester.takeException(), isNull);
  });
}
