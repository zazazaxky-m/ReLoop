import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // One icon set, one icon per concept: screens take icons from
  // ReLoopIcons (lib/theme/icons.dart), never from a set directly.
  test('screens only use ReLoopIcons', () {
    final direct = RegExp(r'(?<![A-Za-z])(Cupertino|Lucide)?Icons\.[a-z]\w*');
    final offenders = <String>[
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && !file.path.endsWith('theme/icons.dart'))
          for (final match in direct.allMatches(file.readAsStringSync()))
            '${file.path}: ${match[0]}',
    ];

    expect(offenders, isEmpty);
  });
}
