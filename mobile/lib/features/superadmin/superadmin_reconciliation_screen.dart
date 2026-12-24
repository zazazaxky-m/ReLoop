import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../services/offline_service.dart';
import '../../shared/format.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/metric_card.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../shared/widgets/status_badge.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import '../../theme/icons.dart';
import '../admin/admin_shell.dart';

/// SUPERADMIN financial reconciliation, mirroring the web page
/// `/dashboard/superadmin/reconciliation`. Reads `/api/reports/reconciliation`
/// which returns `{ report: ReconciliationReport }` (contract
/// tests/fixtures/contracts/reconciliation-report.v1.json; net figures are
/// parsed by [ReconciliationLiability.fromJson]).
class SuperadminReconciliationScreen extends StatefulWidget {
  const SuperadminReconciliationScreen({super.key});

  @override
  State<SuperadminReconciliationScreen> createState() =>
      _SuperadminReconciliationScreenState();
}

class _SuperadminReconciliationScreenState
    extends State<SuperadminReconciliationScreen> {
  static const _cacheKey = 'reconciliation';

  Map<String, dynamic>? _report;
  bool _loading = true;
  bool _isOffline = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response =
          await context.read<ApiClient>().get('/api/reports/reconciliation');
      final data = response.data;
      final report = data is Map<String, dynamic>
          ? data['report'] as Map<String, dynamic>?
          : null;
      if (report == null) {
        throw Exception('Format rekonsiliasi tidak valid');
      }
      await OfflineService().cache(_cacheKey, report);
      if (mounted) {
        setState(() {
          _report = report;
          _loading = false;
          _isOffline = false;
        });
      }
    } catch (error) {
      final cached = OfflineService().get(_cacheKey);
      if (cached is Map<String, dynamic>) {
        if (mounted) {
          setState(() {
            _report = cached;
            _loading = false;
            _isOffline = true;
            _error = null;
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _error = ApiClient.getErrorMessage(error);
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      title: 'Rekonsiliasi Keuangan',
      child: RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    if (_loading) {
      return PageListView(
        padding: const EdgeInsets.all(16),
        children: const [
          SkeletonListTile(),
          SizedBox(height: 8),
          SkeletonListTile(),
          SizedBox(height: 8),
          SkeletonListTile(),
        ],
      );
    }
    if (_error != null) {
      return _ErrorState(message: _error!, onRetry: _load);
    }

    final report = _report!;
    int money(String key) => (report[key] as num?)?.round() ?? 0;

    final liability = ReconciliationLiability.fromJson(report);
    final organizations =
        (report['organizations'] as List?)?.cast<Map<String, dynamic>>() ??
            const [];
    final generatedAt = report['generatedAt'] as String?;

    return PageListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        if (_isOffline) ...[
          _OfflineBanner(),
          const SizedBox(height: 12),
        ],
        MetricCard(
          label: 'Total kewajiban',
          value: formatRupiah(liability.totalObligation),
          hint: [
            if (generatedAt != null) 'Per ${formatDateTimeIso(generatedAt)}',
            'di luar yang sudah dibayar',
          ].join(', '),
          icon: ReLoopIcons.total,
        ),
        const SizedBox(height: ReLoopSpacing.md),
        MetricRows(children: [
          MetricCard(
            label: 'Saldo tersedia',
            value: formatRupiah(liability.availableLiability),
            hint: 'Dapat dicairkan',
            icon: ReLoopIcons.wallet,
          ),
          MetricCard(
            label: 'Menunggu pemeriksaan',
            value: formatRupiah(liability.pendingLiability),
            hint: 'Belum dapat dicairkan',
            icon: ReLoopIcons.waiting,
          ),
          MetricCard(
            label: 'Sedang dicairkan',
            value: formatRupiah(liability.reservedLiability),
            hint: 'Ditahan untuk pengajuan',
            icon: ReLoopIcons.pending,
          ),
          MetricCard(
            label: 'Sudah dibayar',
            value: formatRupiah(liability.paidTotal),
            hint: 'Bukan lagi kewajiban',
            icon: ReLoopIcons.redemption,
          ),
        ]),
        if (liability.overdrawnUsers > 0) ...[
          const SizedBox(height: 12),
          _NoticeCard(
            message: '${liability.overdrawnUsers} pengguna bersaldo minus '
                '(kekurangan ${formatRupiah(liability.overdrawnShortfall)}). '
                'Tidak dikurangkan dari kewajiban kepada pengguna lain; '
                'tangani sebagai kasus pemulihan.',
          ),
        ],
        const SizedBox(height: 20),
        _SectionTitle('Pencocokan pencairan'),
        const SizedBox(height: 12),
        ReLoopCard(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              _MatchStatusRow(
                hasDiscrepancy: liability.hasDiscrepancy,
                mismatchCount: liability.payoutMismatchCount,
              ),
              Divider(height: 1, color: context.reloopBorder),
              _MatchHeaderRow(),
              _MatchRow(
                label: 'Sudah dibayar',
                ledger: money('ledgerRedeemed'),
                payout: money('redemptionSuccessTotal'),
                diff: liability.redeemedDiscrepancy,
              ),
              Divider(height: 1, color: context.reloopBorder),
              _MatchRow(
                label: 'Sedang dicairkan',
                ledger: money('ledgerReserved'),
                payout: money('redemptionInFlightTotal'),
                diff: liability.reservedDiscrepancy,
              ),
              // Only then can the difference look wrong next to the totals.
              if (liability.hasDiscrepancy) ...[
                Divider(height: 1, color: context.reloopBorder),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Selisih dihitung per pengajuan; selisih yang berlawanan '
                    'tidak saling menutupi.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: context.reloopMuted,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (liability.payoutMismatches.isNotEmpty) ...[
          const SizedBox(height: 20),
          _SectionTitle(
              'Pengajuan yang tidak cocok (${liability.payoutMismatchCount})'),
          const SizedBox(height: 12),
          CardGrid(children: liability.payoutMismatches.map((row) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _MismatchCard(row: row),
              )).toList()),
        ],
        const SizedBox(height: 20),
        _SectionTitle('Saldo per organisasi'),
        const SizedBox(height: 12),
        _UnallocatedCard(amount: liability.unallocatedLegacyAmount),
        const SizedBox(height: 8),
        if (organizations.isEmpty)
          ReLoopCard(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'Belum ada data ledger.',
                style: TextStyle(color: context.reloopMuted, fontSize: 13),
              ),
            ),
          )
        else
          CardGrid(children: organizations.map((org) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _OrgLiabilityCard(org: org),
              )).toList()),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        color: context.reloopForeground,
        fontSize: 16,
        fontWeight: FontWeight.w800,
        letterSpacing: -.2,
      ),
    );
  }
}

class _MatchStatusRow extends StatelessWidget {
  const _MatchStatusRow({
    required this.hasDiscrepancy,
    required this.mismatchCount,
  });
  final bool hasDiscrepancy;
  final int mismatchCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(
            hasDiscrepancy
                ? ReLoopIcons.warning
                : ReLoopIcons.verified,
            size: 20,
            color: hasDiscrepancy ? ReLoopColors.danger : ReLoopColors.brand600,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hasDiscrepancy
                  ? 'Selisih rekonsiliasi pada $mismatchCount catatan'
                  : 'Ledger cocok dengan pencairan',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: context.reloopForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchHeaderRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      letterSpacing: .3,
      color: context.reloopMutedSoft,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text('METRIK', style: style)),
          Expanded(
            flex: 3,
            child: Text('LEDGER', style: style, textAlign: TextAlign.right),
          ),
          Expanded(
            flex: 3,
            child: Text('SELISIH', style: style, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}

class _MatchRow extends StatelessWidget {
  const _MatchRow({
    required this.label,
    required this.ledger,
    required this.payout,
    required this.diff,
  });

  final String label;
  final int ledger;
  final int payout;
  final int diff;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.reloopForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Pencairan ${formatRupiah(payout)}',
                  style: TextStyle(fontSize: 11, color: context.reloopMutedSoft),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              formatRupiah(ledger),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5,
                color: context.reloopForeground,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              formatRupiah(diff),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: diff == 0 ? context.reloopMuted : ReLoopColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrgLiabilityCard extends StatelessWidget {
  const _OrgLiabilityCard({required this.org});
  final Map<String, dynamic> org;

  @override
  Widget build(BuildContext context) {
    int money(String key) => (org[key] as num?)?.round() ?? 0;
    final name = org['organizationName'] as String? ?? 'Tanpa organisasi';
    return ReLoopCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.reloopForeground,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _MiniStat(label: 'Diterbitkan (bruto)', value: formatRupiah(money('earnAvailable'))),
              _MiniStat(label: 'Menunggu (bruto)', value: formatRupiah(money('earnPending'))),
              _MiniStat(label: 'Teralokasi', value: formatRupiah(money('outstanding'))),
            ],
          ),
        ],
      ),
    );
  }
}

class _UnallocatedCard extends StatelessWidget {
  const _UnallocatedCard({required this.amount});
  final int amount;

  @override
  Widget build(BuildContext context) {
    final strong = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: context.reloopForeground,
    );
    return ReLoopCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text('Belum teralokasi ke organisasi', style: strong),
              ),
              const SizedBox(width: 12),
              Text(formatRupiah(amount), style: strong),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Pencairan dicatat per pengguna, belum per organisasi. Angka bruto '
            'di bawah belum dikurangi pencairan.',
            style: TextStyle(
              fontSize: 12,
              color: context.reloopMuted,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ReLoopColors.warning.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ReLoopColors.warning.withValues(alpha: .3)),
      ),
      child: Text(
        message,
        style: TextStyle(fontSize: 11.5, color: context.reloopMuted, height: 1.35),
      ),
    );
  }
}

const _problemLabels = <String, String>{
  'RESERVE_MISSING': 'Saldo tahanan tidak ada',
  'DUPLICATE_RESERVE': 'Saldo tahanan ganda',
  'RESERVE_STATE_MISMATCH': 'Status tahanan tidak sesuai',
  'AMOUNT_MISMATCH': 'Nominal tidak sesuai',
  'NOT_LINKED_TO_REDEMPTION': 'Tidak terhubung ke pengajuan',
  'MISSING_REFERENCE': 'Referensi pengajuan kosong',
  'REQUEST_NOT_FOUND': 'Pengajuan tidak ditemukan',
  'OWNER_MISMATCH': 'Pemilik berbeda',
};

String _signedRupiah(int value) {
  if (value == 0) return formatRupiah(0);
  return '${value > 0 ? '+' : '−'}${formatRupiah(value.abs())}';
}

class _MismatchCard extends StatelessWidget {
  const _MismatchCard({required this.row});
  final PayoutMismatch row;

  @override
  Widget build(BuildContext context) {
    final label = TextStyle(fontSize: 11.5, color: context.reloopMuted);
    return ReLoopCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _problemLabels[row.problem] ?? row.problem,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: ReLoopColors.danger,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            row.redemptionId ?? '-',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: context.reloopMutedSoft),
          ),
          const SizedBox(height: 4),
          // Indonesian status labels, the same mapping as the web StatusBadge.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Pengajuan', style: label),
              if (row.requestStatus == null)
                Text('tidak ada', style: label)
              else
                StatusBadge(statusKey: row.requestStatus!),
              Text('Ledger', style: label),
              if (row.reserveStatuses.isEmpty)
                Text('tidak ada', style: label)
              else
                ...row.reserveStatuses
                    .map((status) => StatusBadge(statusKey: status)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _MiniStat(
                label: 'Nominal',
                value: row.requestAmount == null
                    ? '-'
                    : formatRupiah(row.requestAmount!),
              ),
              _MiniStat(
                label: 'Selisih dibayar',
                value: _signedRupiah(row.paidDifference),
              ),
              _MiniStat(
                label: 'Selisih ditahan',
                value: _signedRupiah(row.reservedDifference),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10.5, color: context.reloopMutedSoft),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: context.reloopForeground,
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: ReLoopColors.warning.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ReLoopColors.warning.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Icon(ReLoopIcons.offline, size: 16, color: ReLoopColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Menampilkan data tersimpan (offline).',
              style: TextStyle(fontSize: 12, color: context.reloopMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 120),
        Icon(ReLoopIcons.offline, size: 48, color: context.reloopMutedSoft),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.reloopMuted),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ),
      ],
    );
  }
}
