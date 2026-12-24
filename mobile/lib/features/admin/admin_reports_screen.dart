import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/api_client.dart';
import '../../shared/share_origin.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/metric_card.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import 'admin_shell.dart';
import '../../shared/format.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../theme/icons.dart';

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});
  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  int _depositCount = 0;
  int _pickupCount = 0;
  int _rewardTotal = 0;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  Future<void> _loadSummary() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final api = context.read<ApiClient>();
      
      // Load summary counts
      final res = await api.get('/api/mobile/reports');
      final data = res.data as Map<String, dynamic>;
      
      // Fetch rewards to compute aggregate total
      final resRewards = await api.get('/api/reports', queryParameters: {'type': 'rewards'});
      final csvData = resRewards.data.toString();
      
      int computedReward = 0;
      final lines = csvData.split('\n');
      for (var i = 1; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) continue;
        final parts = line.split(',');
        if (parts.length >= 4) {
          final type = parts[2].replaceAll('"', '').trim();
          final amountStr = parts[3].replaceAll('"', '').trim();
          if (type == 'EARN') {
            computedReward += int.tryParse(amountStr) ?? 0;
          }
        }
      }

      setState(() {
        _depositCount = (data['depositItemAccepted'] as num?)?.toInt() ?? 0;
        _pickupCount = (data['pickupCompleted'] as num?)?.toInt() ?? 0;
        _rewardTotal = computedReward;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = ApiClient.getErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  Future<void> _download(String type, String filename, Rect origin) async {
    try {
      final api = context.read<ApiClient>();
      // coverage:ignore-start
      final res = await api.get('/api/reports', queryParameters: {'type': type});
      final csv = res.data.toString();

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$filename');
      await file.writeAsString(csv);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'text/csv')],
        subject: filename,
        sharePositionOrigin: origin,
      );
      // coverage:ignore-end
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.getErrorMessage(e)), backgroundColor: ReLoopColors.danger),
        );
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return AdminShell(
      title: 'Laporan',
      child: _isLoading
          ? PageListView(padding: const EdgeInsets.all(16), children: const [SkeletonListTile(), SizedBox(height: 8), SkeletonListTile()])
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(ReLoopIcons.error, size: 48, color: context.reloopMutedSoft),
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: context.reloopMuted)),
                    const SizedBox(height: 16),
                    OutlinedButton(onPressed: _loadSummary, child: const Text('Coba Lagi')),
                  ],
                ),
              ),
            )
          : PageListView(padding: const EdgeInsets.all(16), children: [
        // Summary metrics
        MetricRows(fillLastRow: true, children: [
          MetricCard(label: 'Item Diterima', value: _depositCount.toString(), icon: ReLoopIcons.item),
          MetricCard(label: 'Pickup Selesai', value: _pickupCount.toString(), icon: ReLoopIcons.pickup),
          MetricCard(label: 'Reward Diterbitkan', value: formatRupiah(_rewardTotal), icon: ReLoopIcons.reward),
        ]),
        const SizedBox(height: 20),
        Text('Unduh Laporan CSV', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.reloopForeground)),
        const SizedBox(height: 12),
        _reportCard(context, 'Laporan Deposit', 'Data deposit per mesin, jenis sampah, dan user.', ReLoopIcons.item, 'deposits', 'laporan-deposit.csv'),
        const SizedBox(height: 8),
        _reportCard(context, 'Laporan Reward', 'Riwayat reward (earn, redeem, penalty, adjustment).', ReLoopIcons.reward, 'rewards', 'laporan-reward.csv'),
        const SizedBox(height: 8),
        _reportCard(context, 'Laporan Pickup', 'Riwayat pickup per mesin, status, dan pengepul.', ReLoopIcons.pickup, 'pickups', 'laporan-pickup.csv'),
        const SizedBox(height: 16),
        _infoBox(context),
        const SizedBox(height: 80),
      ]),
    );
  }

  Widget _reportCard(BuildContext context, String title, String desc, IconData icon, String type, String filename) {
    return ReLoopCard(
      // Without its own Material the ripple stays hidden behind the card.
      child: Material(
        type: MaterialType.transparency,
        child: Builder(
          builder: (card) => ListTile(
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: context.reloopBrandSoft, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: context.reloopBrandText, size: 22),
            ),
            title: Text(
              title,
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: context.reloopForeground),
            ),
            subtitle: Text(
              desc,
              style: TextStyle(fontSize: 12, color: context.reloopMutedSoft),
            ),
            trailing: Icon(ReLoopIcons.download, color: context.reloopBrandText),
            onTap: () => _download(type, filename, shareOrigin(card)),
          ),
        ),
      ),
    );
  }

  Widget _infoBox(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.reloopBrandSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.reloopBrandText.withValues(alpha: 0.18)),
      ),
      child: Row(children: [
        Icon(ReLoopIcons.info, size: 18, color: context.reloopBrandText),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Laporan CSV disimpan ke folder sementara dan dapat dibagikan langsung. Data dibatasi 5000 baris per laporan.',
            style: TextStyle(fontSize: 12, color: context.reloopBrandText),
          ),
        ),
      ]),
    );
  }
}
