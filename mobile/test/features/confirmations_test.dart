import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reloop_mobile/core/models.dart';

import '../helpers/app_harness.dart';

/// One wrong tap must not stop someone's work: these actions ask first.
void main() {
  setUpAll(AppHarness.loadFonts);

  const partnership = {
    'id': 'p1',
    'status': 'ACTIVE',
    'organization': {'id': 'o1', 'name': 'Bank Sampah Pangandaran'},
    'collectorUser': {'id': 'c1', 'name': 'Pengepul Sejahtera'},
  };

  final cases = <({String name, AppRole role, String path, String button, String confirm, Map<String, Map<String, dynamic>> answers, String sends})>[
    (
      name: 'admin suspends a partner',
      role: AppRole.ADMIN,
      path: '/admin/partners',
      button: 'Tangguhkan',
      confirm: 'Tangguhkan',
      answers: {'/api/partnerships': {'partnerships': [partnership]}},
      sends: '/api/partnerships/p1',
    ),
    (
      name: 'superadmin suspends a partnership',
      role: AppRole.SUPERADMIN,
      path: '/superadmin/partnerships',
      button: 'Tangguhkan',
      confirm: 'Tangguhkan',
      answers: {'/api/partnerships': {'partnerships': [partnership]}},
      sends: '/api/partnerships/p1',
    ),
    (
      name: 'superadmin suspends an organization',
      role: AppRole.SUPERADMIN,
      path: '/superadmin/organizations',
      button: 'Tangguhkan',
      confirm: 'Tangguhkan',
      answers: {
        '/api/organizations': {
          'organizations': [{'id': 'o1', 'name': 'Bank Sampah', 'type': 'WASTE_BANK', 'status': 'ACTIVE'}],
        },
      },
      sends: '/api/organizations/o1',
    ),
    (
      name: 'collector records a tourism pickup',
      role: AppRole.PENGEPUL,
      path: '/pengepul/tourism-pickups',
      button: 'Catat Pickup',
      confirm: 'Catat',
      answers: {
        '/api/mobile/tourism-pickups': {
          'trips': [{'id': 't1', 'groupName': 'Rombongan', 'bagCount': 8, 'pickedUp': false}],
        },
      },
      sends: '/api/manual-validations',
    ),
  ];

  for (final c in cases) {
    testWidgets('${c.name} only after confirming', (tester) async {
      final app = AppHarness(tester, role: c.role, answers: c.answers);
      await app.open(c.path);
      void nothingSent() {
        verifyNever(() => app.api.patch(c.sends, data: any(named: 'data')));
        verifyNever(() => app.api.post(c.sends, data: any(named: 'data')));
      }

      await app.tap(find.text(c.button).first);
      expect(find.byType(AlertDialog), findsOneWidget);
      nothingSent();

      await app.tap(find.text('Batal'));
      nothingSent();

      await app.tap(find.text(c.button).first);
      await app.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, c.confirm),
      ));
      if (c.sends == '/api/manual-validations') {
        verify(() => app.api.post(c.sends, data: any(named: 'data'))).called(1);
      } else {
        verify(() => app.api.patch(c.sends, data: any(named: 'data'))).called(1);
      }
    });
  }

  testWidgets('superadmin deactivates a user only after confirming', (tester) async {
    final app = AppHarness(tester, role: AppRole.SUPERADMIN, answers: {
      '/api/users': {
        'users': [{'id': 'u9', 'name': 'Siti', 'email': 'siti@reloop.id', 'role': 'USER', 'status': 'ACTIVE'}],
      },
    });
    await app.open('/superadmin/users');

    await app.tap(find.byTooltip('Ubah status'));
    await app.tap(find.text('Nonaktif').last);
    expect(find.byType(AlertDialog), findsOneWidget);
    verifyNever(() => app.api.patch(any(), data: any(named: 'data')));

    await app.tap(find.widgetWithText(FilledButton, 'Nonaktifkan'));
    verify(() => app.api.patch('/api/users/u9', data: {'status': 'INACTIVE'})).called(1);
  });

  testWidgets('the side menu of a tablet signs out only after confirming', (tester) async {
    final app = AppHarness(tester, role: AppRole.ADMIN);
    await app.open('/admin', size: const Size(1280, 800));

    await app.tap(find.text('Keluar'));
    verifyNever(() => app.auth.logout());
    await app.tap(find.text('Batal'));
    verifyNever(() => app.auth.logout());

    await app.tap(find.text('Keluar'));
    await app.tap(find.widgetWithText(FilledButton, 'Keluar'));
    verify(() => app.auth.logout()).called(1);
  });
}
