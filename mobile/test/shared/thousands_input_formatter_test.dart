import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/shared/thousands_input_formatter.dart';

TextEditingValue _type(String text) => ThousandsInputFormatter().formatEditUpdate(
      TextEditingValue.empty,
      TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)),
    );

void main() {
  test('groups digits with dots as you type', () {
    expect(_type('1234567').text, '1.234.567');
    expect(_type('18500').text, '18.500');
    expect(_type('999').text, '999');
  });

  test('drops anything that is not a digit, and keeps the cursor at the end', () {
    final v = _type('1a2.3 4');
    expect(v.text, '1.234');
    expect(v.selection.baseOffset, v.text.length);
  });

  test('leading zeros and empty input', () {
    expect(_type('007').text, '7');
    expect(_type('').text, '');
  });

  test('parseThousands reads the formatted value back', () {
    expect(parseThousands('1.234.567'), 1234567);
    expect(parseThousands(''), isNull);
  });
}
