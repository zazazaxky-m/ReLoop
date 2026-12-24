import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/core/models.dart';

import '../helpers/app_harness.dart';

/// Android lets people double the size of all text.
void main() {
  setUpAll(AppHarness.loadFonts);

  const partnership = {
    'id': 'p1',
    'status': 'ACTIVE',
    'organization': {'id': 'o1', 'name': 'Bank Sampah Pangandaran'},
  };
  for (final (role, path) in [
    (AppRole.ADMIN, '/admin'),
    (AppRole.SUPERADMIN, '/superadmin'),
    (AppRole.PENGEPUL, '/pengepul/area'),
  ]) {
    for (final status in ['ACTIVE', 'PENDING_SUPERADMIN_APPROVAL', 'SUSPENDED']) {
      testWidgets('$path fits at twice the text size ($status)', (tester) async {
        final app = AppHarness(tester, role: role, answers: {
          '/api/partnerships': {
            'partnerships': [{...partnership, 'status': status}],
          },
        });
        await app.open(path, textScale: 2);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
