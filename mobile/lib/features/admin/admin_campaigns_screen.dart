import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../shared/format.dart';
import '../../core/api_client.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';
import 'admin_shell.dart';
import 'campaign_form_screen.dart';

class AdminCampaignsScreen extends StatefulWidget {
  const AdminCampaignsScreen({super.key});

  @override
  State<AdminCampaignsScreen> createState() => _AdminCampaignsScreenState();
}

class _AdminCampaignsScreenState extends State<AdminCampaignsScreen> {
  List<dynamic> _campaigns = [];
  bool _isLoading = true;
  String? _error;


  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final res = await context.read<ApiClient>().get('/api/campaigns');
      setState(() {
        _campaigns = ((res.data as Map)['campaigns'] as List?)?.cast<dynamic>() ?? [];
        _isLoading = false;
      });
    } catch (e) {
      setState(() { _error = ApiClient.getErrorMessage(e); _isLoading = false; });
    }
  }

  Future<void> _save({String? id}) async {
    final isEdit = id != null;
    final existing = isEdit ? _campaigns.firstWhere((c) => c['id'] == id) as Map<String, dynamic> : null;

    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => CampaignFormScreen(initial: existing)),
    );
    if (result == null || !mounted) return;

    try {
      final api = context.read<ApiClient>();
      if (isEdit) {
        await api.patch('/api/campaigns/$id', data: result);
      } else {
        await api.post('/api/campaigns', data: result);
      }
      await _load();
    } catch (e) {
      if (mounted) _showError(ApiClient.getErrorMessage(e));
    }
  }

  Future<void> _delete(String id) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Hapus Campaign?'),
      content: Text('Campaign dengan sesi akan diakhiri, bukan dihapus.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Hapus', style: TextStyle(color: ReLoopColors.danger))),
      ],
    ));
    if (confirm != true || !mounted) return;
    try {
      await context.read<ApiClient>().delete('/api/campaigns/$id');
      await _load();
    } catch (e) {
      if (mounted) _showError(ApiClient.getErrorMessage(e));
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: ReLoopColors.danger));
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(title: 'Campaign', child: RefreshIndicator(onRefresh: _load, child: _buildBody()));
  }

  Widget _buildBody() {
    if (_isLoading) return PageListView(padding: const EdgeInsets.all(16), children: const [SkeletonListTile(), SizedBox(height: 8), SkeletonListTile()]);
    if (_error != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(ReLoopIcons.offline, size: 48, color: context.reloopMutedSoft),
        const SizedBox(height: 12), Text(_error ?? '', style: TextStyle(color: context.reloopMuted)),
        TextButton(onPressed: _load, child: Text('Coba Lagi')),
      ]));
    }
    return PageListView(
      padding: const EdgeInsets.all(16),
      children: [
        PageControl(child: ReLoopButton(label: 'Buat Campaign', icon: ReLoopIcons.add, variant: ReLoopButtonVariant.primary, onPressed: () => _save())),
        const SizedBox(height: 16),
        if (_campaigns.isEmpty)
          SizedBox(height: 120, child: Center(child: Text('Belum ada campaign.', style: TextStyle(color: context.reloopMutedSoft))))
        else
          CardGrid(children: _campaigns.map(_buildCard).toList()),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildCard(dynamic c) {
    final campaign = c as Map<String, dynamic>;
    final status = (campaign['status'] as String?) ?? 'DRAFT';
    final sessions = (campaign['_count']?['sessions'] as num?)?.toInt() ?? 0;
    final id = (campaign['id'] as String?) ?? '';
    final allowedDomains = campaign['allowedEmailDomains'] as List?;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ReLoopCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text((campaign['name'] as String?) ?? '', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: context.reloopForeground))),
            StatusBadge(statusKey: status),
          ]),
          if (campaign['description'] != null) ...[
            const SizedBox(height: 4),
            Text(campaign['description'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: context.reloopMutedSoft)),
          ],
          const SizedBox(height: 8),
          _facts([
            campaignTypeLabel(campaign['campaignType'] as String? ?? 'MACHINE_DEPOSIT'),
            campaignRewardModeLabel(campaign['rewardMode'] as String? ?? 'MONEY_REWARD'),
            if (campaign['visibility'] != 'PRIVATE')
              'Publik'
            else
              'Privat${allowedDomains != null && allowedDomains.isNotEmpty ? ' (${allowedDomains.join(', ')})' : ''}',
          ]),
          _facts([
            formatPeriod(campaign['startAt'] as String?, campaign['endAt'] as String?),
            if (campaign['rewardMultiplier'] != null) 'Reward ${campaign['rewardMultiplier']}x',
            if (sessions > 0) '$sessions sesi',
          ]),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            ReLoopButton(label: 'Edit', variant: ReLoopButtonVariant.outline, size: ReLoopButtonSize.sm, expanded: false, onPressed: () => _save(id: id)),
            const SizedBox(width: 8),
            ReLoopButton(label: 'Hapus', variant: ReLoopButtonVariant.dangerText, size: ReLoopButtonSize.sm, expanded: false, onPressed: () => _delete(id)),
          ]),
        ]),
      ),
    );
  }

  /// One line of facts under the campaign's name; nothing when all are missing.
  Widget _facts(List<String?> facts) {
    final line = joinFacts(facts);
    if (line.isEmpty) return const SizedBox.shrink();
    return Text(line, style: TextStyle(fontSize: 13, color: context.reloopMuted));
  }
}
