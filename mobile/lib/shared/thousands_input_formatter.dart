import 'package:flutter/services.dart';

import 'format.dart';

/// Keeps only digits and groups them with dots while typing ("18500" ->
/// "18.500"), matching how amounts are shown elsewhere. Read the value back
/// with [parseThousands].
class ThousandsInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final value = int.tryParse(digits);
    final text = value == null ? '' : formatThousands(value);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// The number in a [ThousandsInputFormatter] field, or null when empty.
int? parseThousands(String text) => int.tryParse(text.replaceAll('.', ''));
