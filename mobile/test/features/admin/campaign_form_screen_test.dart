import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reloop_mobile/features/admin/campaign_form_screen.dart';
import 'package:reloop_mobile/theme/app_theme.dart';

void main() {
  late Map<String, dynamic>? result;

  /// Opens the form from a host page and records what it returns.
  Future<void> open(WidgetTester tester, {Map<String, dynamic>? initial}) async {
    result = null;
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<Map<String, dynamic>>(
                MaterialPageRoute(fullscreenDialog: true, builder: (_) => CampaignFormScreen(initial: initial)),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  testWidgets('is a full page with grouped sections', (tester) async {
    await open(tester);

    expect(find.widgetWithText(AppBar, 'Campaign Baru'), findsOneWidget);
    for (final section in ['Info', 'Reward', 'Akses', 'Jadwal']) {
      expect(find.text(section), findsOneWidget, reason: section);
    }
  });

  testWidgets('a new campaign returns its fields with no dates', (tester) async {
    await open(tester);
    await tester.enterText(field('Nama'), 'Bersih Pantai');
    await save(tester);

    expect(result, isNotNull);
    expect(result!['name'], 'Bersih Pantai');
    expect(result!['campaignType'], 'MACHINE_DEPOSIT');
    expect(result!['rewardMode'], 'MONEY_REWARD');
    expect(result!['visibility'], 'PUBLIC');
    expect(result!['status'], 'DRAFT');
    expect(result!['startAt'], isNull);
    expect(result!['endAt'], isNull);
  });

  testWidgets('a name shorter than 2 characters is refused', (tester) async {
    await open(tester);
    await tester.enterText(field('Nama'), 'A');
    await save(tester);

    expect(result, isNull);
    expect(find.text('Nama minimal 2 karakter'), findsOneWidget);
  });

  testWidgets('dates show as d/m/yyyy and are sent as ISO datetimes the API accepts', (tester) async {
    await open(tester, initial: {
      'id': 'c1',
      'name': 'Program Januari',
      'startAt': '2026-01-05T00:00:00.000Z',
      'endAt': '2026-01-31T00:00:00.000Z',
    });

    expect(find.widgetWithText(AppBar, 'Edit Campaign'), findsOneWidget);
    expect(find.text('5/1/2026'), findsOneWidget);
    expect(find.text('31/1/2026'), findsOneWidget);
    await save(tester);

    expect(result!['startAt'], '2026-01-05T00:00:00.000Z');
    expect(result!['endAt'], '2026-01-31T00:00:00.000Z');
  });

  testWidgets('a date can be cleared', (tester) async {
    await open(tester, initial: {'id': 'c1', 'name': 'Program', 'startAt': '2026-01-05T00:00:00.000Z'});
    await tester.tap(find.byTooltip('Hapus tanggal mulai'));
    await tester.pump();
    await save(tester);

    expect(result!['startAt'], isNull);
  });

  testWidgets('the end date can be cleared too', (tester) async {
    await open(tester, initial: {'id': 'c1', 'name': 'Program', 'endAt': '2026-01-31T00:00:00.000Z'});
    await tester.tap(find.byTooltip('Hapus tanggal selesai'));
    await tester.pump();
    await save(tester);

    expect(result!['endAt'], isNull);
  });

  testWidgets('an end date before the start date is refused', (tester) async {
    await open(tester, initial: {
      'id': 'c1',
      'name': 'Program',
      'startAt': '2026-02-10T00:00:00.000Z',
      'endAt': '2026-02-01T00:00:00.000Z',
    });
    await save(tester);

    expect(result, isNull);
    expect(find.text('Tanggal selesai harus setelah tanggal mulai'), findsOneWidget);
  });

  testWidgets('budget and per-session cap are entered with separators and sent as rupiah', (tester) async {
    await open(tester);
    await tester.enterText(field('Nama'), 'Program Uang');
    await tester.enterText(field('Kuota reward program (Rp)'), '1500000');
    await tester.enterText(field('Batas reward per sesi (Rp)'), '5000');
    await tester.pump();
    expect(find.text('1.500.000'), findsOneWidget);
    await save(tester);

    expect(result!['rewardBudgetRupiah'], 1500000);
    expect(result!['maxRewardPerSessionRupiah'], 5000);
  });

  testWidgets('editing shows the saved caps; emptying one clears it', (tester) async {
    await open(tester, initial: {
      'id': 'c1',
      'name': 'Program',
      'rewardBudgetRupiah': 2000000,
      'maxRewardPerSessionRupiah': 10000,
    });
    expect(find.text('2.000.000'), findsOneWidget);
    await tester.enterText(field('Batas reward per sesi (Rp)'), '');
    await save(tester);

    expect(result!['rewardBudgetRupiah'], 2000000);
    expect(result!['maxRewardPerSessionRupiah'], isNull);
  });

  testWidgets('compliance-only programs have no money caps', (tester) async {
    await open(tester, initial: {'id': 'c1', 'name': 'Trash Bag', 'campaignType': 'TRASH_BAG', 'rewardMode': 'COMPLIANCE_ONLY'});

    expect(field('Kuota reward program (Rp)'), findsNothing);
    await save(tester);
    expect(result!.containsKey('rewardBudgetRupiah'), isFalse);
  });

  testWidgets('private campaigns take email domains, one per line', (tester) async {
    await open(tester, initial: {'id': 'c1', 'name': 'Sekolah', 'visibility': 'PRIVATE', 'allowedEmailDomains': ['@sekolah.sch.id']});

    expect(field('Domain email yang diizinkan'), findsOneWidget);
    await tester.enterText(field('Domain email yang diizinkan'), '@sekolah.sch.id\n\n@guru.sch.id ');
    await save(tester);

    expect(result!['allowedEmailDomains'], ['@sekolah.sch.id', '@guru.sch.id']);
  });

  testWidgets('closing without saving returns nothing', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();

    expect(result, isNull);
    expect(find.text('open'), findsOneWidget);
  });
}
