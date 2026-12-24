import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/theme/colors.dart';

/// The system draws the first splash screen from its own files. Its colours
/// must match the app's, or the background jumps when the app takes over.
void main() {
  String hex(Color color) =>
      color.toARGB32().toRadixString(16).substring(2).toUpperCase();

  test('Android starts on the background colour of the app', () {
    String colour(String folder) {
      final xml = File('android/app/src/main/res/$folder/colors.xml').readAsStringSync();
      return RegExp('name="splash_background">#([0-9A-F]{6})<').firstMatch(xml)!.group(1)!;
    }

    expect(colour('values'), hex(ReLoopColors.background));
    expect(colour('values-night'), hex(ReLoopColors.backgroundDark));
  });

  test('iOS starts on the background colour of the app', () {
    final json = jsonDecode(
      File('ios/Runner/Assets.xcassets/LaunchBackground.colorset/Contents.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final colours = [
      for (final entry in json['colors'] as List)
        [
          for (final part in ['red', 'green', 'blue'])
            (entry['color']['components'][part] as String).substring(2),
        ].join(),
    ];
    expect(colours, [hex(ReLoopColors.background), hex(ReLoopColors.backgroundDark)]);
  });
}
