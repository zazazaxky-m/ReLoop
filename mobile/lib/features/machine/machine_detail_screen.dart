import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../shared/format.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../shared/widgets/word_fit_text.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';
import 'machine_report_form.dart';

class MachineDetailScreen extends StatefulWidget {
  final String machineCode;

  const MachineDetailScreen({super.key, required this.machineCode}); // coverage:ignore-line

  @override
  State<MachineDetailScreen> createState() => _MachineDetailScreenState();
}

class _MachineDetailScreenState extends State<MachineDetailScreen> {
  MachineInfo? _machine;
  List<DepositSession> _sessions = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMachine();
  }

  Future<void> _loadMachine() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = context.read<ApiClient>();
      final response = await api.get('/api/public/machines/${widget.machineCode}');
      final data = response.data as Map<String, dynamic>;

      setState(() {
        _machine = MachineInfo.fromJson(data['machine'] as Map<String, dynamic>);
        _sessions = (data['recentSessions'] as List? ?? [])
            .map((e) => DepositSession.fromJson(e as Map<String, dynamic>))
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = ApiClient.getErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Mesin')),
      body: _isLoading
          ? const SkeletonDashboard()
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(ReLoopIcons.offline, size: 48, color: context.reloopMutedSoft),
                      const SizedBox(height: 12),
                      Text(_error!, style: TextStyle(color: context.reloopMuted)),
                      const SizedBox(height: 12),
                      TextButton(onPressed: _loadMachine, child: const Text('Coba Lagi')),
                    ],
                  ),
                )
              : PageListView(
                  maxWidth: PageWidth.reading,
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildStatusCard(),
                    const SizedBox(height: 16),
                    _buildWasteTypesCard(),
                    const SizedBox(height: 16),
                    _buildSessionsCard(),
                    const SizedBox(height: 16),
                    _buildReportButton(),
                    const SizedBox(height: 80),
                  ],
                ),
    );
  }

  Widget _buildStatusCard() {
    final m = _machine!;
    final statusColor = switch (m.status) {
      'ONLINE' => ReLoopColors.statusOnline,
      'FULL' => ReLoopColors.statusFull,
      'ERROR' => ReLoopColors.statusError,
      'MAINTENANCE' => ReLoopColors.statusMaintenance,
      _ => ReLoopColors.statusOffline,
    };

    return ReLoopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: WordFitText(
                  m.name,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    color: context.reloopForeground,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              StatusBadge(statusKey: m.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [m.machineCode, if (m.organizationName != null) m.organizationName!].join(' · '),
            style: TextStyle(color: context.reloopMuted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: m.fillLevelPercent / 100,
              minHeight: 8,
              backgroundColor: context.reloopSurfaceSoft,
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Terisi ${m.fillLevelPercent}%',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.reloopForeground,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWasteTypesCard() {
    final m = _machine!;
    if (m.supportedWasteTypes == null || m.supportedWasteTypes!.isEmpty) {
      return const SizedBox.shrink();
    }

    return ReLoopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ReLoopCardTitle(title: 'Jenis Sampah Didukung'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: m.supportedWasteTypes!
                .map((wt) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: context.reloopBrandSoft,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: context.reloopBrandSoftStrong),
                      ),
                      child: Text(
                        wt.name,
                        style: TextStyle(
                          color: context.reloopBrandText,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionsCard() {
    if (_sessions.isEmpty) return const SizedBox.shrink();

    return ReLoopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ReLoopCardTitle(title: 'Sesi Terakhir'),
            ],
          ),
          const SizedBox(height: 12),
          ..._sessions.take(5).map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatDateTimeIso(s.startedAt),
                        style: TextStyle(
                          color: context.reloopForeground,
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    StatusBadge(statusKey: s.status),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildReportButton() {
    return PageControl(child: ReLoopButton(
      label: 'Laporkan Masalah',
      icon: ReLoopIcons.warning,
      variant: ReLoopButtonVariant.outline,
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MachineReportForm(machineCode: widget.machineCode),
          ),
        );
      },
    ));
  }
}
