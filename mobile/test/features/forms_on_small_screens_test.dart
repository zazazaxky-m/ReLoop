import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/core/models.dart';

import '../helpers/app_harness.dart';

/// Every form that has to work on a phone held sideways: with the keyboard up
/// there is a strip of about 100 px left for it.
void main() {
  setUpAll(AppHarness.loadFonts);

  const partnership = {
    'id': 'p1',
    'status': 'ACTIVE',
    'organization': {'id': 'o1', 'name': 'Bank Sampah Pangandaran'},
    'collectorUser': {'id': 'c1', 'name': 'Pengepul Sejahtera', 'email': 'pengepul@reloop.id'},
    'serviceAreaJson': {'regions': ['Pangandaran'], 'note': 'Pesisir'},
  };
  const machine = {
    'id': 'm1',
    'name': 'Mesin Alun-alun',
    'machineCode': 'RLP-002',
    'status': 'FULL',
    'fillLevelPercent': 95,
  };
  Map<String, dynamic> pickup(String status) => {
        'id': 'k1',
        'status': status,
        'reason': 'FULL',
        'priority': 1,
        'machine': machine,
        'organization': {'id': 'o1', 'name': 'Bank Sampah'},
      };
  const regions = {
    'regions': [
      {'id': 'r1', 'name': 'Jawa Barat', 'type': 'PROVINCE'},
      {'id': 'r2', 'name': 'Kabupaten Pangandaran', 'type': 'REGENCY', 'parentId': 'r1'},
    ],
  };

  final forms = <({String name, AppRole role, String path, String open, Map<String, Map<String, dynamic>> answers})>[
    (
      name: 'Undang Pengepul',
      role: AppRole.ADMIN,
      path: '/admin/partners',
      open: 'Undang Pengepul',
      answers: {'/api/partnerships': {'partnerships': [partnership]}},
    ),
    (
      name: 'Tambah Travel Agent',
      role: AppRole.ADMIN,
      path: '/admin/travel-agents',
      open: 'Tambah Travel Agent',
      answers: {},
    ),
    (
      name: 'Tambah Jenis',
      role: AppRole.ADMIN,
      path: '/admin/waste-types',
      open: 'Tambah Jenis',
      answers: {},
    ),
    (
      name: 'Buat Pickup',
      role: AppRole.ADMIN,
      path: '/admin/pickups',
      open: 'Buat Pickup',
      answers: {},
    ),
    (
      name: 'Batalkan Pickup',
      role: AppRole.ADMIN,
      path: '/admin/pickups',
      open: 'Batalkan',
      answers: {'/api/pickups': {'pickups': [pickup('REQUESTED')]}},
    ),
    (
      name: 'Gagalkan Pickup',
      role: AppRole.PENGEPUL,
      path: '/pickup',
      open: 'Gagal',
      answers: {'/api/pickups': {'pickups': [pickup('ON_THE_WAY')]}},
    ),
    (
      name: 'Atur Area',
      role: AppRole.PENGEPUL,
      path: '/pengepul/area',
      open: 'Atur Area',
      answers: {'/api/partnerships': {'partnerships': [partnership]}},
    ),
    (
      name: 'Tambah Mesin',
      role: AppRole.SUPERADMIN,
      path: '/superadmin/machines',
      open: 'Tambah Mesin',
      answers: {'/api/machines': {'machines': [machine]}},
    ),
    (
      name: 'Edit Wilayah',
      role: AppRole.SUPERADMIN,
      path: '/superadmin/regions',
      open: 'Edit',
      answers: {'/api/regions': regions},
    ),
    (
      name: 'Tambah Pengguna',
      role: AppRole.SUPERADMIN,
      path: '/superadmin/users',
      open: 'Tambah pengguna',
      answers: {},
    ),
    (
      name: 'Tambah Organisasi',
      role: AppRole.SUPERADMIN,
      path: '/superadmin/organizations',
      open: 'Tambah organisasi',
      answers: {
        '/api/organizations': {
          'organizations': [
            {'id': 'o1', 'name': 'Bank Sampah Pangandaran', 'type': 'WASTE_BANK', 'status': 'ACTIVE'},
          ],
        },
        '/api/regions': regions,
      },
    ),
    (
      name: 'Tolak Pencairan',
      role: AppRole.SUPERADMIN,
      path: '/superadmin/redemptions',
      open: 'Tolak',
      answers: {
        '/api/redemptions': {
          'redemptions': [
            {'id': 'd1', 'amount': 4000, 'status': 'REQUESTED', 'provider': 'LINKAJA'},
          ],
        },
      },
    ),
  ];

  for (final form in forms) {
    testWidgets('${form.name}: every field works on a phone held sideways', (tester) async {
      final app = AppHarness(tester, role: form.role, answers: form.answers);
      await app.open(form.path, size: const Size(800, 360));
      expect(tester.takeException(), isNull, reason: 'the page itself');

      final button = find.text(form.open).evaluate().isNotEmpty
          ? find.text(form.open).first
          : find.byTooltip(form.open);
      await app.tap(button);
      expect(tester.takeException(), isNull, reason: 'before the keyboard');

      final fields = find.descendant(
        of: find.byWidgetPredicate((w) => w is Dialog || w is BottomSheet),
        matching: find.byType(EditableText),
      );
      final count = fields.evaluate().length;
      expect(count, greaterThan(0), reason: 'the form is open');
      for (var i = 0; i < count; i++) {
        await app.openKeyboard(fields.at(i));
        expect(tester.takeException(), isNull, reason: 'field $i');
        final caretLine = tester.getRect(fields.at(i)).topCenter + const Offset(0, 10);
        expect(app.room.contains(caretLine), isTrue, reason: 'field $i is in view');
      }
    });
  }

  testWidgets('Edit Wilayah fits a phone with long region names', (tester) async {
    final app = AppHarness(tester, role: AppRole.SUPERADMIN, answers: {'/api/regions': regions});
    await app.open('/superadmin/regions');
    await app.tap(find.text('Edit').first);
    expect(tester.takeException(), isNull);
  });
}
