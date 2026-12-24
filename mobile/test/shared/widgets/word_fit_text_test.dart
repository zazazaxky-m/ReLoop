import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/widgets/word_fit_text.dart';

/// Like Android 14 and up at the largest setting: small letters double, large
/// ones grow less.
class _AndroidScaler extends TextScaler {
  const _AndroidScaler();

  @override
  double scale(double fontSize) =>
      fontSize <= 8 ? fontSize * 2 : fontSize * (2 - (fontSize.clamp(8, 30) - 8) / 22);

  @override
  double get textScaleFactor => 2;
}

void main() {
  for (final (name, scaler) in [
    ('linear', const TextScaler.linear(2)),
    ('Android 14', const _AndroidScaler()),
  ]) {
    testWidgets('does not break a word with $name text scaling', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: scaler),
            child: const Center(
              child: SizedBox(
                width: 90,
                child: WordFitText('Pencairan', style: TextStyle(fontSize: 14, height: 1)),
              ),
            ),
          ),
        ),
      );
      final text = tester.widget<Text>(find.text('Pencairan'));
      final line = scaler.scale(text.style!.fontSize!);
      expect(tester.getSize(find.text('Pencairan')).height, moreOrLessEquals(line, epsilon: 1.5));
    });
  }
}
