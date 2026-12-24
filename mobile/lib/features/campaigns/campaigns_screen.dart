import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../shared/format.dart';
import '../../shared/share_origin.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';

class CampaignsScreen extends StatefulWidget {
  const CampaignsScreen({super.key});

  @override
  State<CampaignsScreen> createState() => _CampaignsScreenState();
}

class _CampaignsScreenState extends State<CampaignsScreen> {
  List<CampaignInfo> _eligible = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCampaigns();
  }

  Future<void> _loadCampaigns() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = context.read<ApiClient>();
      // The server returns only the campaigns this user can join (public ones
      // and private ones matching their email domain).
      final response = await api.get('/api/mobile/campaigns');
      final data = response.data as Map<String, dynamic>;
      final eligible = (data['campaigns'] as List? ?? [])
          .map((e) => CampaignInfo.fromJson(e as Map<String, dynamic>))
          .toList();

      setState(() {
        _eligible = eligible;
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
      appBar: AppBar(
        title: const Text('Program Aktif'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadCampaigns,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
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
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(ReLoopIcons.offline, size: 48, color: context.reloopMutedSoft),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center,
                  style: TextStyle(color: context.reloopMuted)),
              const SizedBox(height: 12),
              TextButton(onPressed: _loadCampaigns, child: const Text('Coba Lagi')),
            ],
          ),
        ),
      );
    }

    if (_eligible.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 80),
          Center(
            child: Column(
              children: [
                Icon(ReLoopIcons.campaign, size: 48, color: context.reloopMutedSoft),
                const SizedBox(height: 12),
                Text(
                  'Tidak ada program yang memenuhi syarat Anda.',
                  style: TextStyle(color: context.reloopMuted, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return PageListView(
      padding: const EdgeInsets.all(16),
      children: [
        CardGrid(children: _eligible.map((c) => _buildCampaignCard(c)).toList()),
      ],
    );
  }

  Widget _buildCampaignCard(CampaignInfo c) {
    final reward = c.rewardMultiplier;
    final terms = joinFacts([
      if (reward != null) 'Reward ${reward.toStringAsFixed(1)}x',
      formatPeriod(c.startAt?.toIso8601String(), c.endAt?.toIso8601String()),
    ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ReLoopCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              ReLoopIcons.campaignType(c.campaignType),
              color: context.reloopBrandText,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: context.reloopForeground,
                      fontSize: 15,
                    ),
                  ),
                  if (c.organizationName != null)
                    Text(
                      c.organizationName!,
                      style: TextStyle(color: context.reloopMuted, fontSize: 13),
                    ),
                  if (c.description != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      c.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.reloopForeground, fontSize: 13),
                    ),
                  ],
                  if (terms.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(terms, style: TextStyle(color: context.reloopMuted, fontSize: 13)),
                  ],
                ],
              ),
            ),
            Builder(
              builder: (button) => IconButton(
                tooltip: 'Bagikan program',
                icon: Icon(ReLoopIcons.share, size: 20, color: context.reloopMuted),
                onPressed: () => Share.share(
                  'Yuk ikutan program ${c.name} di ReLoop! '
                  '${c.description ?? ''} '
                  'Download ReLoop sekarang.',
                  sharePositionOrigin: shareOrigin(button),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
