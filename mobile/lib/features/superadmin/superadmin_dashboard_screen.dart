import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api_client.dart';
import '../../shared/share_origin.dart';
import '../../shared/widgets/metric_card.dart';
import '../../shared/widgets/quick_action.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import '../admin/admin_shell.dart';
import '../../shared/format.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../theme/dimens.dart';
import '../../theme/icons.dart';

class SuperadminDashboardScreen extends StatefulWidget {
  const SuperadminDashboardScreen({super.key});

  @override
  State<SuperadminDashboardScreen> createState() =>
      _SuperadminDashboardScreenState();
}

class _SuperadminDashboardScreenState extends State<SuperadminDashboardScreen> {

  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final response = await context.read<ApiClient>().get(
        '/api/mobile/overview',
      );
      if (mounted) {
        setState(() => _data = response.data as Map<String, dynamic>);
      }
    } catch (error) {
      if (mounted) setState(() => _error = ApiClient.getErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      title: 'Dashboard Superadmin',
      child: RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _body() {
    if (_data == null && _error == null) {
      return const SkeletonDashboard();
    }
    if (_error != null) {
      return _ErrorState(message: _error!, onRetry: _load);
    }

    final data = _data!;
    final security =
        data['securitySummary'] as Map<String, dynamic>? ?? const {};
    final alerts24h = (security['alerts24h'] as num?)?.toInt() ?? 0;
    final pendingPartners = (data['pendingPartners'] as num?)?.toInt() ?? 0;

    return PageListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        if (alerts24h > 0) ...[
          _AlertNotice(
            count: alerts24h,
            onTap: () => context.push('/superadmin/security'),
          ),
          const SizedBox(height: ReLoopSpacing.md),
        ],
        MetricRows(children: [
          MetricCard(
            label: 'Organisasi',
            value: '${data['organizationCount'] ?? 0}',
            icon: ReLoopIcons.organization,
          ),
          MetricCard(
            label: 'Mesin',
            value: '${data['machineCount'] ?? 0}',
            icon: ReLoopIcons.machine,
          ),
          MetricCard(
            label: 'Pengguna',
            value: '${data['userCount'] ?? 0}',
            icon: ReLoopIcons.users,
          ),
          MetricCard(
            label: 'Item diterima',
            value: '${data['depositCount'] ?? 0}',
            icon: ReLoopIcons.item,
          ),
          MetricCard(
            label: 'Reward tersedia',
            value: formatRupiah((data['rewardAvailable'] as num?) ?? 0),
            icon: ReLoopIcons.reward,
          ),
          MetricCard(
            label: 'Mitra menunggu',
            value: '$pendingPartners',
            emphasis: pendingPartners > 0,
            icon: ReLoopIcons.partner,
          ),
        ]),
        const SizedBox(height: 24),
        const _SectionTitle(title: 'Akses cepat'),
        const SizedBox(height: 12),
        QuickActionGrid(
          children: [
            QuickAction(
              icon: ReLoopIcons.users,
              title: 'Pengguna',
              onTap: () => context.push('/superadmin/users'),
            ),
            QuickAction(
              icon: ReLoopIcons.partner,
              title: 'Kemitraan',
              onTap: () => context.push('/superadmin/partnerships'),
            ),
            QuickAction(
              icon: ReLoopIcons.redemption,
              title: 'Pencairan',
              onTap: () => context.push('/superadmin/redemptions'),
            ),
            QuickAction(
              icon: ReLoopIcons.reconciliation,
              title: 'Rekonsiliasi',
              onTap: () => context.push('/superadmin/reconciliation'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const _SectionTitle(title: 'Ekspor Laporan'),
        const SizedBox(height: 12),
        _EksporLaporanCard(onDownload: _downloadCsv),
      ],
    );
  }

  Future<void> _downloadCsv(String type, Rect origin) async {
    final api = context.read<ApiClient>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final response = await api.dio.get<ResponseBody>(
        '/api/reports',
        queryParameters: {'type': type},
        options: Options(responseType: ResponseType.stream),
      );
      // File write + share_plus require platform channels.
      // coverage:ignore-start
      final stream = response.data!.stream;
      final bytes = await stream.fold<List<int>>(
        <int>[],
        (acc, chunk) => acc..addAll(chunk),
      );
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/$type-${DateTime.now().millisecondsSinceEpoch}.csv',
      );
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'text/csv')],
        subject: 'ReLoop $type CSV',
        sharePositionOrigin: origin,
      );
      // coverage:ignore-end
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(ApiClient.getErrorMessage(error))),
      );
    }
  }
}

class _AlertNotice extends StatelessWidget {
  const _AlertNotice({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = context.reloopTone('warning');
    return Material(
      color: tone.bg,
      shape: RoundedRectangleBorder(
        borderRadius: ReLoopRadius.brLg,
        side: BorderSide(color: tone.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: ReLoopRadius.brLg,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(ReLoopIcons.securityAlert, size: 20, color: tone.text),
              const SizedBox(width: ReLoopSpacing.md),
              Expanded(
                child: Text(
                  '$count alert keamanan dalam 24 jam terakhir',
                  style: TextStyle(color: tone.text, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              Icon(ReLoopIcons.next, size: 18, color: tone.text),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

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
        Icon(
          ReLoopIcons.offline,
          size: 48,
          color: context.reloopMutedSoft,
        ),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.reloopMuted),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(onPressed: onRetry, child: Text('Coba lagi')),
        ),
      ],
    );
  }
}

class _EksporLaporanCard extends StatelessWidget {
  const _EksporLaporanCard({required this.onDownload});
  final void Function(String type, Rect origin) onDownload;

  @override
  Widget build(BuildContext context) {
    final reports = const [
      _ReportItem(type: 'deposits', label: 'Deposit', icon: ReLoopIcons.item),
      _ReportItem(type: 'rewards', label: 'Reward', icon: ReLoopIcons.reward),
      _ReportItem(type: 'pickups', label: 'Pickup', icon: ReLoopIcons.pickup),
    ];
    return ReLoopCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Data seluruh organisasi akan diekspor ke file CSV.',
            style: TextStyle(
              fontSize: 11.5,
              color: context.reloopMuted,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (int i = 0; i < reports.length; i++) ...[
                Expanded(
                  child: Builder(builder: (button) => OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.reloopBrandText,
                      side: BorderSide(
                        color: context.reloopBrandText.withValues(alpha: .4),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () => onDownload(reports[i].type, shareOrigin(button)),
                    icon: Icon(reports[i].icon, size: 16),
                    label: Text(
                      reports[i].label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )),
                ),
                if (i < reports.length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ReportItem {
  final String type;
  final String label;
  final IconData icon;
  const _ReportItem({
    required this.type,
    required this.label,
    required this.icon,
  });
}
