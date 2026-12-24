import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/models/redemption.dart';
import '../../services/offline_service.dart';
import '../../shared/format.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/show_more_button.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import '../../shared/widgets/tab_app_bar.dart';
import '../../shared/widgets/payout_provider_icon.dart';
import '../../theme/icons.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  static const _cacheKey = 'wallet';

  WalletBalance? _balance;
  List<RewardLedgerEntry> _history = [];
  int _historyPage = 1;
  int _historyPages = 1;
  List<PayoutAccount> _accounts = [];
  List<Redemption> _redemptions = [];
  bool _moreRedemptions = false;
  bool _isLoading = true;
  bool _isOffline = false;
  String? _error;
  bool _showPoints = false;
  int _pointsToRupiah = 0;

  @override
  void initState() {
    super.initState();
    _loadWallet();
  }

  static List<RewardLedgerEntry> _historyOf(Map<String, dynamic> data) => (data['history'] as List? ?? [])
      .map((e) => RewardLedgerEntry.fromJson(e as Map<String, dynamic>))
      .toList();

  void _applyData(Map<String, dynamic> data) {
    _balance = WalletBalance.fromJson(data['balance'] as Map<String, dynamic>);
    _history = _historyOf(data);
    _historyPage = 1;
    _historyPages = (data['historyPagination'] as Map?)?['totalPages'] as int? ?? 1;
    _accounts = (data['payoutAccounts'] as List? ?? [])
        .map((e) => PayoutAccount.fromJson(e as Map<String, dynamic>))
        .toList();
    _redemptions = (data['redemptions'] as List? ?? [])
        .map((e) => Redemption.fromJson(e as Map<String, dynamic>))
        .toList();
    _moreRedemptions = _redemptions.length >= Redemption.inWallet;
    _showPoints = data['isTravelAgent'] as bool? ?? false;
    _pointsToRupiah = (data['pointsToRupiah'] as num?)?.toInt() ?? 0;
  }

  Future<void> _loadOlderHistory() async {
    final page = _historyPage + 1;
    final response = await context.read<ApiClient>().get('/api/wallet', queryParameters: {'page': page});
    if (!mounted) return;
    // A new transaction pushes older ones onto the next page.
    final shown = {for (final entry in _history) entry.id};
    setState(() {
      _history = [..._history, ..._historyOf(response.data as Map<String, dynamic>).where((e) => shown.add(e.id))];
      _historyPage = page;
    });
  }

  Future<void> _loadAllRedemptions() async {
    final rows = await context.read<ApiClient>().getAll('/api/redemptions', 'redemptions');
    if (!mounted) return;
    setState(() {
      _redemptions = [for (final row in rows) Redemption.fromJson(row as Map<String, dynamic>)];
      _moreRedemptions = false;
    });
  }

  Future<void> _loadWallet() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = context.read<ApiClient>();
      final response = await api.get('/api/wallet');
      final data = response.data as Map<String, dynamic>;
      await OfflineService().cache(_cacheKey, data);

      setState(() {
        _applyData(data);
        _isLoading = false;
        _isOffline = false;
      });
    } catch (e) {
      final cached = OfflineService().get(_cacheKey);
      if (cached is Map<String, dynamic>) {
        setState(() {
          _applyData(cached);
          _isLoading = false;
          _isOffline = true;
        });
        return;
      }
      setState(() {
        _error = ApiClient.getErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  Future<void> _disableAccount(String accountId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nonaktifkan Akun?'),
        content: const Text('Akun pencairan ini akan dinonaktifkan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ReLoopColors.danger),
            child: const Text('Nonaktifkan'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      final api = context.read<ApiClient>();
      await api.delete('/api/payout-accounts/$accountId');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Akun dinonaktifkan'), backgroundColor: ReLoopColors.success),
      );
      _loadWallet();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.getErrorMessage(e)), backgroundColor: ReLoopColors.danger),
        );
      }
    }
  }

  Future<void> _cancelRedemption(String redemptionId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Pencairan?'),
        content: const Text('Pencairan yang dibatalkan akan mengembalikan saldo ke akun Anda.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Tidak')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ReLoopColors.danger),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      final api = context.read<ApiClient>();
      await api.patch('/api/redemptions/$redemptionId', data: {'action': 'cancel'});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pencairan dibatalkan'), backgroundColor: ReLoopColors.success),
      );
      _loadWallet();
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
    return Scaffold(
      appBar: reloopTabAppBar(context, 'Dompet'),
      body: RefreshIndicator(
        onRefresh: _loadWallet,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const SkeletonWallet();
    }

    if (_error != null) {
      return ReLoopErrorStateScrollable(message: _error!, onRetry: _loadWallet);
    }

    final balance = _balance!;

    return PageListView(
      maxWidth: PageWidth.reading,
      padding: const EdgeInsets.all(16),
      children: [
        if (_isOffline) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: context.reloopTone('warning').bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.reloopTone('warning').border),
            ),
            child: Row(
              children: [
                Icon(ReLoopIcons.offline, size: 16, color: context.reloopTone('warning').text),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Menampilkan data tersimpan (offline). Tarik untuk menyegarkan.',
                    style: TextStyle(color: context.reloopTone('warning').text, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        ReLoopCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saldo tersedia',
                style: TextStyle(color: context.reloopMuted, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(
                balance.availableFormatted,
                style: TextStyle(
                  color: context.reloopForeground,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5,
                ),
              ),
              if (_showPoints)
                Text(
                  '${_points(balance.available, _pointsToRupiah)} poin tersedia',
                  style: TextStyle(
                    color: context.reloopBrandText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: ReLoopSpacing.lg),
              PageControl(child: ReLoopButton(
                label: 'Cairkan Saldo',
                icon: ReLoopIcons.redemption,
                onPressed: () => context.push('/wallet/redemption'),
              )),
              const SizedBox(height: ReLoopSpacing.lg),
              _balanceItem('Menunggu pemeriksaan', balance.pendingFormatted),
              _balanceItem('Sedang dicairkan', formatRupiah(balance.reserved)),
              _balanceItem('Sudah dicairkan', formatRupiah(balance.redeemed)),
              _balanceItem('Total diperoleh', balance.totalEarnedFormatted),
            ],
          ),
        ),
        const SizedBox(height: ReLoopSpacing.lg),

        // Accounts
        ReLoopCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    const Expanded(
                      child: ReLoopCardTitle(title: 'Rekening Pencairan'),
                    ),
                    ReLoopButton(
                      label: 'Tambah',
                      icon: ReLoopIcons.add,
                      variant: ReLoopButtonVariant.outline,
                      size: ReLoopButtonSize.sm,
                      expanded: false,
                      onPressed: () => context.push('/wallet/add-account'),
                    ),
                  ],
                ),
              ),
              if (_accounts.isEmpty)
                const ReLoopEmptyState(
                  icon: ReLoopIcons.bank,
                  title: 'Belum ada akun pencairan',
                  description: 'Tambahkan rekening supaya kamu bisa mencairkan saldo.',
                  compact: true,
                )
              else
                ...List.generate(_accounts.length, (index) {
                  final account = _accounts[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        PayoutProviderMark(provider: account.provider),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    account.provider,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: context.reloopForeground,
                                      fontSize: 14,
                                    ),
                                  ),
                                  StatusBadge(statusKey: account.status),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                account.accountIdentifier,
                                style: TextStyle(
                                  color: context.reloopMutedSoft,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(ReLoopIcons.delete, size: 20, color: context.reloopMutedSoft),
                          tooltip: 'Nonaktifkan Akun',
                          onPressed: () => _disableAccount(account.id),
                          constraints: const BoxConstraints(
                            minWidth: ReLoopA11y.minTouchTarget,
                            minHeight: ReLoopA11y.minTouchTarget,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 8),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Redemption history
        if (_redemptions.isNotEmpty) ...[
          ReLoopCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: ReLoopCardTitle(title: 'Riwayat Pencairan'),
                ),
                ..._redemptions.map((r) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.amountFormatted,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: context.reloopForeground,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '${r.provider} · ${formatDateTimeIso(r.createdAt)}',
                                  style: TextStyle(
                                    color: context.reloopMutedSoft,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(statusKey: r.status),
                          if (r.status == 'REQUESTED')
                            IconButton(
                              icon: const Icon(ReLoopIcons.cancel, size: 20, color: ReLoopColors.danger),
                              tooltip: 'Batalkan',
                              onPressed: () => _cancelRedemption(r.id),
                              constraints: const BoxConstraints(
                                minWidth: ReLoopA11y.minTouchTarget,
                                minHeight: ReLoopA11y.minTouchTarget,
                              ),
                            ),
                        ],
                      ),
                    )),
                if (_moreRedemptions && !_isOffline) ShowMoreButton(onMore: _loadAllRedemptions),
                const SizedBox(height: 8),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // History
        ReLoopCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: ReLoopCardTitle(title: 'Riwayat Transaksi'),
              ),
              Padding(
                padding: _history.isEmpty ? EdgeInsets.zero : const EdgeInsets.all(ReLoopSpacing.lg),
                child: _history.isEmpty
                    ? const ReLoopEmptyState(
                        icon: ReLoopIcons.receipt,
                        title: 'Belum ada transaksi',
                        description: 'Riwayat transaksimu akan muncul di sini.',
                        compact: true,
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        itemCount: _history.length,
                        separatorBuilder: (context, index) => Divider(
                          color: context.reloopBorder,
                          height: 24,
                        ),
                        itemBuilder: (context, index) {
                          final entry = _history[index];
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.wasteTypeName ?? entry.displayLabel,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: context.reloopForeground,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      formatDateTimeIso(entry.createdAt),
                                      style: TextStyle(
                                        color: context.reloopMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (entry.complianceMultiplier != null && entry.complianceMultiplier! < 1.0)
                                      Text(
                                        'Denda Kepatuhan: -${(100 - (entry.complianceMultiplier! * 100)).toInt()}% (Sblm: ${formatRupiah(entry.baseRewardAmount?.abs() ?? 0)})',
                                        style: TextStyle(
                                          color: context.reloopTone('warning').text,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${entry.amount >= 0 ? '+' : ''}${formatRupiah(entry.amount)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: entry.amount >= 0
                                          ? context.reloopBrandText
                                          : context.reloopTone('danger').text,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  StatusBadge(statusKey: entry.status),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
              ),
              if (_historyPage < _historyPages && !_isOffline) ShowMoreButton(onMore: _loadOlderHistory),
            ],
          ),
        ),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _balanceItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: ReLoopSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: context.reloopMuted, fontSize: 13)),
          ),
          Text(
            value,
            style: TextStyle(
              color: context.reloopForeground,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  String _points(int amount, int pointsToRupiah) {
    if (pointsToRupiah <= 0) return '0';
    return formatThousands(amount ~/ pointsToRupiah);
  }
}
