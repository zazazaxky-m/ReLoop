import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/metric_card.dart';
import '../../shared/widgets/notification_bell.dart';
import '../../shared/widgets/promo_carousel.dart';
import '../../shared/widgets/quick_action.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';

class PengepulDashboardScreen extends StatefulWidget {
  const PengepulDashboardScreen({super.key});

  @override
  State<PengepulDashboardScreen> createState() =>
      _PengepulDashboardScreenState();
}

class _PengepulDashboardScreenState extends State<PengepulDashboardScreen> {
  int _activeTasks = 0;
  int _activePartners = 0;
  int _fullMachines = 0;
  List<dynamic> _tasks = [];
  List<dynamic> _machines = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = context.read<ApiClient>();

      final results = await Future.wait([
        api.get('/api/pickups', queryParameters: {'scope': 'collector'}),
        api.get('/api/public/machines', queryParameters: {'scope': 'partners'}),
        api.get('/api/partnerships', queryParameters: {'status': 'ACTIVE'}),
      ]);

      final pickupsData = results[0].data as Map<String, dynamic>;
      final machinesData = results[1].data as Map<String, dynamic>;
      final partnershipsData = results[2].data;

      final pickups = (pickupsData['pickups'] as List? ?? []).cast<dynamic>();
      final machines = (machinesData['machines'] as List? ?? [])
          .cast<dynamic>();
      final partnerships =
          (partnershipsData is Map
                  ? (partnershipsData['partnerships'] as List? ?? [])
                  : [])
              .cast<dynamic>();

      if (mounted) {
        setState(() {
          _activeTasks = pickups.where((p) {
            final status = (p as Map<String, dynamic>)['status'] as String? ?? '';
            return !['COMPLETED', 'CANCELLED', 'FAILED'].contains(status);
          }).length;
          _fullMachines = machines.where((m) {
            return (m as Map<String, dynamic>)['status'] == 'FULL';
          }).length;
          _activePartners = partnerships.where((p) {
            return (p as Map<String, dynamic>)['status'] == 'ACTIVE';
          }).length;
          _tasks = pickups;
          _machines = machines;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = ApiClient.getErrorMessage(e);
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(onRefresh: _loadDashboard, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const SkeletonDashboard();
    }

    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 140),
          Icon(
            ReLoopIcons.offline,
            size: 48,
            color: context.reloopMutedSoft,
          ),
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center),
          TextButton(onPressed: _loadDashboard, child: const Text('Coba lagi')),
        ],
      );
    }

    final user = context.watch<AuthProvider>().user;
    final firstName = (user?.name ?? 'Mitra').split(' ').first;

    return PageListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Halo, $firstName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.reloopForeground,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4,
                ),
              ),
            ),
            const NotificationBell(),
          ],
        ),
        const SizedBox(height: 6),
        const PromoCarousel(),
        const SizedBox(height: 16),
        Text(
          'Akses cepat',
          style: TextStyle(
            color: context.reloopForeground,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -.2,
          ),
        ),
        const SizedBox(height: 12),
        QuickActionGrid(
          spacing: 8,
          children: [
            QuickAction(
              icon: ReLoopIcons.pickup,
              title: 'Tugas Pickup',
              onTap: () => context.push('/pickup'),
            ),
            QuickAction(
              icon: ReLoopIcons.tourism,
              title: 'Wisata',
              onTap: () => context.push('/pengepul/tourism-pickups'),
            ),
            QuickAction(
              icon: ReLoopIcons.map,
              title: 'Peta Mesin',
              onTap: () => context.push('/map'),
            ),
            QuickAction(
              icon: ReLoopIcons.location,
              title: 'Area Layanan',
              onTap: () => context.push('/pengepul/area'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Ringkasan Operasional',
          style: TextStyle(
            color: context.reloopForeground,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -.2,
          ),
        ),
        const SizedBox(height: 12),
        MetricRows(children: [
          MetricCard(
            label: 'Tugas aktif',
            value: _activeTasks.toString(),
            emphasis: _activeTasks > 0,
            icon: ReLoopIcons.pickup,
          ),
          MetricCard(
            label: 'Mesin penuh',
            value: _fullMachines.toString(),
            icon: ReLoopIcons.fillLevel,
          ),
          MetricCard(
            label: 'Mitra aktif',
            value: _activePartners.toString(),
            icon: ReLoopIcons.partner,
          ),
        ]),
        const SizedBox(height: 24),
        _SectionTitle(
          title: 'Tugas pickup terbaru',
          action: 'Lihat semua',
          onAction: () => context.push('/pickup'),
        ),
        const SizedBox(height: 10),
        ..._buildTaskList(),
        const SizedBox(height: 22),
        _SectionTitle(
          title: 'Mesin penuh dari mitra',
          action: 'Lihat peta',
          onAction: () => context.push('/map'),
        ),
        const SizedBox(height: 10),
        ..._buildMachineList(),
      ],
    );
  }

  List<Widget> _buildTaskList() {
    if (_tasks.isEmpty) {
      return const [_EmptyRow('Belum ada tugas pickup saat ini.')];
    }

    return [
      CardGrid(children: _tasks.take(4).map((t) {
        final task = t as Map<String, dynamic>;
        final machine = task['machine'] as Map<String, dynamic>?;
        final org = task['organization'] as Map<String, dynamic>?;
        final status = task['status'] as String? ?? 'REQUESTED';

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ReLoopCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        machine?['name'] as String? ??
                            org?['name'] as String? ??
                            'Mesin',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        org?['name'] as String? ?? 'Lokasi',
                        style: TextStyle(
                          color: context.reloopMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge(statusKey: status),
              ],
            ),
          ),
        );
      }).toList()),
    ];
  }

  List<Widget> _buildMachineList() {
    final fullList = _machines.where((m) {
      return (m as Map<String, dynamic>)['status'] == 'FULL';
    }).toList();

    if (fullList.isEmpty) {
      return const [_EmptyRow('Tidak ada mesin penuh saat ini.')];
    }

    return [
      CardGrid(children: fullList.take(4).map((m) {
        final machine = m as Map<String, dynamic>;
        final org = machine['organization'] as Map<String, dynamic>?;
        final fillLevel = machine['fillLevelPercent'] as num? ?? 0;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ReLoopCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        machine['name'] as String? ?? 'Mesin',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        org?['name'] as String? ?? 'Mitra',
                        style: TextStyle(
                          color: context.reloopMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: ReLoopColors.danger.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$fillLevel%',
                    style: const TextStyle(
                      color: ReLoopColors.danger,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList()),
    ];
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: context.reloopForeground,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Center(
        child: Text(
          message,
          style: TextStyle(color: context.reloopMuted, fontSize: 12),
        ),
      ),
    );
  }
}
