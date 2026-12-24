import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/core/models.dart';

import '../helpers/app_harness.dart';

/// Android's own guidelines: a control has a name for TalkBack and is at least
/// 48 dp high and wide.
void main() {
  setUpAll(AppHarness.loadFonts);

  const machine = {
    'id': 'm1',
    'name': 'Mesin Alun-alun',
    'machineCode': 'RLP-002',
    'status': 'FULL',
    'fillLevelPercent': 95,
    'latitude': -7.6833,
    'longitude': 108.65,
  };
  const partnership = {
    'id': 'p1',
    'status': 'ACTIVE',
    'organization': {'id': 'o1', 'name': 'Bank Sampah Pangandaran'},
    'collectorUser': {'id': 'c1', 'name': 'Pengepul Sejahtera'},
  };
  final answers = <String, Map<String, dynamic>>{
    '/api/partnerships': {'partnerships': [partnership]},
    '/api/machines': {'machines': [machine]},
    '/api/public/machines': {'machines': [machine]},
    '/api/pickups': {
      'pickups': [{'id': 'k1', 'status': 'REQUESTED', 'reason': 'FULL', 'priority': 1, 'machine': machine}],
    },
    '/api/organizations': {
      'organizations': [{'id': 'o1', 'name': 'Bank Sampah', 'type': 'WASTE_BANK', 'status': 'ACTIVE'}],
    },
    '/api/regions': {'regions': [{'id': 'r1', 'name': 'Jawa Barat', 'type': 'PROVINCE'}]},
    '/api/users': {
      'users': [{'id': 'u9', 'name': 'Siti', 'email': 'siti@reloop.id', 'role': 'USER', 'status': 'ACTIVE'}],
    },
    '/api/waste-types': {'wasteTypes': [{'id': 'w1', 'name': 'Botol', 'unit': 'ITEM', 'active': true}]},
  };

  const screens = <AppRole?, List<String>>{
    null: ['/onboarding', '/login', '/register', '/forgot-password'],
    AppRole.USER: ['/dashboard', '/wallet', '/wallet/redemption', '/profile', '/notifications', '/trash-bags', '/campaigns'],
    AppRole.PENGEPUL: ['/pengepul/dashboard', '/pickup', '/pengepul/area'],
    AppRole.ADMIN: ['/admin', '/admin/machines', '/admin/pickups', '/admin/partners', '/admin/campaigns', '/admin/waste-types', '/admin/trips'],
    AppRole.SUPERADMIN: ['/superadmin', '/superadmin/organizations', '/superadmin/users', '/superadmin/regions', '/superadmin/partnerships', '/superadmin/config'],
  };

  for (final MapEntry(key: role, value: paths) in screens.entries) {
    for (final path in paths) {
      testWidgets('$path: controls have a name and can be hit', (tester) async {
        final semantics = tester.ensureSemantics();
        final app = AppHarness(tester, role: role, answers: answers);
        await app.open(path);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        semantics.dispose();
      });
    }
  }

  // The credit on the map is a small link by nature, so only the names count.
  for (final (role, path) in [(AppRole.USER, '/map'), (AppRole.PENGEPUL, '/map')]) {
    testWidgets('$path ($role): machines have a name', (tester) async {
      final semantics = tester.ensureSemantics();
      final app = AppHarness(tester, role: role, answers: answers);
      await app.open(path);
      final marker = find.bySemanticsLabel(RegExp('Mesin Alun-alun'));
      expect(marker, findsOneWidget);
      expect(tester.getSize(marker).shortestSide, greaterThanOrEqualTo(48));
      semantics.dispose();
    });
  }

  testWidgets('the password can be shown by name', (tester) async {
    final app = AppHarness(tester, role: null);
    await app.open('/login');
    await app.tap(find.byTooltip('Tampilkan password'));
    expect(find.byTooltip('Sembunyikan password'), findsOneWidget);
  });
}
