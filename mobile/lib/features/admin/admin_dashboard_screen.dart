import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../shared/widgets/metric_card.dart';
import '../../shared/widgets/promo_carousel.dart';
import '../../shared/widgets/quick_action.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import 'admin_shell.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List<dynamic> _machines = [];
  List<dynamic> _pickups = [];
  int _campaignCount = 0;
  int _depositCount = 0;
  int _partnershipCount = 0;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final res = await context.read<ApiClient>().get('/api/mobile/overview');
      final data = res.data as Map<String, dynamic>;
      setState(() {
        _machines = (data['machines'] as List?)?.cast<dynamic>() ?? [];
        _pickups = (data['pickups'] as List?)?.cast<dynamic>() ?? [];
        _campaignCount = (data['campaignCount'] as num?)?.toInt() ?? 0;
        _depositCount = (data['depositCount'] as num?)?.toInt() ?? 0;
        _partnershipCount = (data['partnershipCount'] as num?)?.toInt() ?? 0;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = ApiClient.getErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  int get _fullCount => _machines.where((m) => m['status'] == 'FULL').length;
  int get _attentionCount => _machines
      .where((m) => ['OFFLINE', 'ERROR', 'MAINTENANCE'].contains(m['status']))
      .length;

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      title: 'Dashboard Admin',
      child: RefreshIndicator(onRefresh: _load, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          SkeletonListTile(),
          SizedBox(height: 8),
          SkeletonListTile(),
        ],
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off,
              size: 48,
              color: context.reloopMutedSoft,
            ),
            const SizedBox(height: 12),
            Text(
              _error ?? '',
              style: TextStyle(color: context.reloopMuted),
            ),
            TextButton(onPressed: _load, child: Text('Coba Lagi')),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      children: [
        const PromoCarousel(),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                label: 'Total Mesin',
                value: _machines.length.toString(),
                icon: Icons.recycling,
                tone: MetricTone.blue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MetricCard(
                label: 'Mesin Penuh',
                value: _fullCount.toString(),
                icon: Icons.inventory_2,
                tone: MetricTone.amber,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                label: 'Perlu Perhatian',
                value: _attentionCount.toString(),
                icon: Icons.warning_amber_rounded,
                tone: _attentionCount > 0 ? MetricTone.amber : MetricTone.green,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MetricCard(
                label: 'Campaign Aktif',
                value: _campaignCount.toString(),
                icon: Icons.campaign_outlined,
                tone: MetricTone.teal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                label: 'Sesi Selesai',
                value: _depositCount.toString(),
                icon: Icons.check_circle_outline,
                tone: MetricTone.green,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MetricCard(
                label: 'Mitra Aktif',
                value: _partnershipCount.toString(),
                icon: Icons.handshake_outlined,
                tone: MetricTone.teal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        QuickActionGrid(
          spacing: 10,
          children: [
            QuickAction(
              icon: Icons.campaign_outlined,
              title: 'Campaign',
              description: 'Program aktif',
              color: ReLoopColors.accent,
              onTap: () => context.push('/admin/campaigns'),
            ),
            QuickAction(
              icon: Icons.handshake,
              title: 'Mitra',
              description: 'Mitra pengepul',
              color: ReLoopColors.brand500,
              onTap: () => context.push('/admin/partners'),
            ),
            QuickAction(
              icon: Icons.delete_outline,
              title: 'Jenis & Tarif',
              description: 'Atur tarif',
              color: ReLoopColors.warning,
              onTap: () => context.push('/admin/waste-types'),
            ),
            QuickAction(
              icon: Icons.luggage_outlined,
              title: 'Trip',
              description: 'Trash bag',
              color: ReLoopColors.info,
              onTap: () => context.push('/admin/trips'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _buildSection(
          'Status Mesin',
          _machines.isEmpty ? 'Belum ada mesin.' : null,
          children: _machines.take(5).map(_buildMachineTile).toList(),
        ),
        const SizedBox(height: 24),
        _buildSection(
          'Pickup Aktif',
          _pickups.isEmpty ? 'Tidak ada pickup aktif.' : null,
          children: [
            ..._pickups.take(5).map(_buildPickupTile),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Total sesi selesai organisasi: $_depositCount',
                style: TextStyle(
                  color: context.reloopMutedSoft,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildSection(
    String title,
    String? emptyText, {
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: context.reloopForeground,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (emptyText != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                emptyText,
                style: TextStyle(
                  color: context.reloopMutedSoft,
                  fontSize: 13,
                ),
              ),
            ),
          )
        else
          ...children,
      ],
    );
  }

  Widget _buildMachineTile(dynamic m) {
    final fillLevel = (m['fillLevelPercent'] as num?)?.toInt() ?? 0;
    final fillColor = fillLevel >= 80
        ? ReLoopColors.statusFull
        : fillLevel >= 50
        ? ReLoopColors.statusFull.withValues(alpha: 0.7)
        : ReLoopColors.brand500;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ReLoopCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (m['name'] as String?) ?? 'Mesin',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: context.reloopForeground,
                        ),
                      ),
                      if (m['machineCode'] != null)
                        Text(
                          m['machineCode'] as String,
                          style: TextStyle(
                            fontSize: 11,
                            color: context.reloopMutedSoft,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$fillLevel%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fillColor,
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(statusKey: (m['status'] as String?) ?? 'OFFLINE'),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: fillLevel / 100,
                minHeight: 4,
                backgroundColor: context.reloopBorder,
                valueColor: AlwaysStoppedAnimation<Color>(fillColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPickupTile(dynamic p) {
    final machine = p['machine'] as Map<String, dynamic>?;
    final status = (p['status'] as String?) ?? 'REQUESTED';
    final itemCount = (p['_count']?['items'] as num?)?.toInt() ?? 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ReLoopCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    machine?['name'] as String? ?? 'Pickup #',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: context.reloopForeground,
                    ),
                  ),
                  if (p['notes'] != null)
                    Text(
                      p['notes'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: context.reloopMutedSoft,
                      ),
                    ),
                ],
              ),
            ),
            if (itemCount > 0)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  ' item',
                  style: TextStyle(
                    fontSize: 11,
                    color: context.reloopMutedSoft,
                  ),
                ),
              ),
            StatusBadge(statusKey: status),
          ],
        ),
      ),
    );
  }
}
