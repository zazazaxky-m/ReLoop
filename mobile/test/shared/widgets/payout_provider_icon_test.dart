import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/payout_provider_icon.dart';
import 'package:reloop_mobile/theme/app_theme.dart';
import 'package:reloop_mobile/theme/icons.dart';

void main() {
  Future<void> pump(WidgetTester tester, String provider) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Center(child: PayoutProviderMark(provider: provider)),
        ),
      );

  // The mark as people tell it apart: its colour and its letters.
  (Color?, String) look(WidgetTester tester) => (
        (tester.widget<Container>(find.byType(Container)).decoration as BoxDecoration).color,
        tester.widget<Text>(find.byType(Text)).data!,
      );

  testWidgets('every e-wallet has its own mark', (tester) async {
    final looks = <(Color?, String)>{};
    for (final p in ['GOPAY', 'OVO', 'DANA', 'SHOPEEPAY', 'LINKAJA']) {
      await pump(tester, p);
      looks.add(look(tester));
    }
    expect(looks.map((l) => l.$1).toSet(), hasLength(5));
    expect(looks.map((l) => l.$2).toSet(), hasLength(5));
  });

  testWidgets('the provider code is matched in any case', (tester) async {
    await pump(tester, 'DANA');
    final upper = look(tester);
    await pump(tester, 'dana');
    expect(look(tester), upper);
  });

  testWidgets('banks and unknown providers get a bank icon', (tester) async {
    for (final p in ['BANK', 'BCA', 'OTHER', '']) {
      await pump(tester, p);
      expect(find.byIcon(ReLoopIcons.bank), findsOneWidget, reason: p);
      expect(find.byType(Text), findsNothing, reason: p);
    }
  });
}
