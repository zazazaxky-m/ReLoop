import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../shared/format.dart';
import '../../core/models/redemption.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../shared/widgets/show_more_button.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import '../../shared/thousands_input_formatter.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../theme/icons.dart';

class RedemptionScreen extends StatefulWidget {
  const RedemptionScreen({super.key});

  @override
  State<RedemptionScreen> createState() => RedemptionScreenState();
}

class RedemptionScreenState extends State<RedemptionScreen> {
  List<Redemption> _redemptions = [];
  bool _moreRedemptions = false;
  List<PayoutAccountModel> _accounts = [];
  int _available = 0;
  int _minRedemption = 0;
  bool _isLoading = true;
  String? _error;
  final _amountCtrl = TextEditingController();
  String? _selectedAccountId;

  /// Test-only helper: clears the auto-selected payout account so callers can
  /// exercise the "no account selected" validation path.
  @visibleForTesting
  void debugClearSelectedAccount() {
    setState(() {
      _selectedAccountId = null;
    });
  }

  /// Test-only helper: invokes the redemption request flow directly to
  /// exercise the defensive "no accounts" / "no selection" branches that
  /// are otherwise unreachable from the UI.
  @visibleForTesting
  Future<void> debugRequestRedemption() => _requestRedemption();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAllRedemptions() async {
    final rows = await context.read<ApiClient>().getAll('/api/redemptions', 'redemptions');
    if (!mounted) return;
    setState(() {
      _redemptions = [for (final row in rows) Redemption.fromJson(row as Map<String, dynamic>)];
      _moreRedemptions = false;
    });
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = context.read<ApiClient>();
      final response = await api.get('/api/wallet');

      final data = response.data as Map<String, dynamic>;
      final balance = data['balance'] as Map<String, dynamic>?;

      final accounts = (data['payoutAccounts'] as List? ?? [])
          .map((e) => PayoutAccountModel.fromJson(e as Map<String, dynamic>))
          .toList();

      setState(() {
        _available = (balance?['available'] as num?)?.toInt() ?? 0;
        _minRedemption = (data['minRedemption'] as num?)?.toInt() ?? 0;
        _accounts = accounts;
        _redemptions = (data['redemptions'] as List? ?? [])
            .map((e) => Redemption.fromJson(e as Map<String, dynamic>))
            .toList();
        _moreRedemptions = _redemptions.length >= Redemption.inWallet;
        _isLoading = false;
        if (_accounts.isNotEmpty && _selectedAccountId == null) {
          _selectedAccountId = _accounts.first.id;
        }
        if (_amountCtrl.text.isEmpty && _available > 0) {
          _amountCtrl.text = formatThousands(_available);
        }
      });
    } catch (e) {
      setState(() {
        _error = ApiClient.getErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  Future<void> _requestRedemption() async {
    if (_accounts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambahkan akun pencairan terlebih dahulu')),
      );
      return;
    }

    final amountText = _amountCtrl.text.trim();
    if (amountText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan jumlah pencairan')),
      );
      return;
    }

    final amount = parseThousands(amountText);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jumlah tidak valid')),
      );
      return;
    }

    if (amount < _minRedemption) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Minimal pencairan ${formatRupiah(_minRedemption)}')),
      );
      return;
    }

    if (amount > _available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saldo tidak mencukupi. Maks ${formatRupiah(_available)}')),
      );
      return;
    }

    if (_selectedAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih akun tujuan')),
      );
      return;
    }

    final selectedAcc = _accounts.firstWhere((a) => a.id == _selectedAccountId);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cairkan Saldo'),
        content: Text(
          'Ajukan pencairan ${formatRupiah(amount)} ke ${selectedAcc.provider} (${selectedAcc.accountIdentifier})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya, Cairkan'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      final api = context.read<ApiClient>();
      await api.post('/api/redemptions', data: {
        'amount': amount,
        'payoutAccountId': _selectedAccountId,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pengajuan pencairan berhasil'),
          backgroundColor: ReLoopColors.success,
        ),
      );
      _amountCtrl.clear();
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ApiClient.getErrorMessage(e)),
            backgroundColor: ReLoopColors.danger,
          ),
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
      _loadData();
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
      appBar: AppBar(title: const Text('Pencairan Saldo')),
      body: _isLoading
          ? const SkeletonDashboard()
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(ReLoopIcons.offline, size: 48, color: ReLoopColors.mutedSoft),
                      const SizedBox(height: 12),
                      Text(_error!, style: TextStyle(color: context.reloopMuted)),
                      const SizedBox(height: 12),
                      TextButton(onPressed: _loadData, child: const Text('Coba Lagi')),
                    ],
                  ),
                )
              : PageListView(
                  maxWidth: PageWidth.form,
                  padding: const EdgeInsets.all(16),
                  children: [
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
                            formatRupiah(_available),
                            style: TextStyle(
                              color: context.reloopForeground,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _amountCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [ThousandsInputFormatter()],
                            decoration: InputDecoration(
                              labelText: 'Jumlah',
                              prefixText: 'Rp ',
                              helperText: 'Minimal ${formatRupiah(_minRedemption)}',
                            ),
                          ),
                          if (_accounts.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedAccountId,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Rekening Tujuan'),
                              items: [
                                for (final a in _accounts)
                                  DropdownMenuItem(
                                    value: a.id,
                                    child: Text(
                                      '${a.provider} · ${a.accountIdentifier}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _selectedAccountId = v),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => context.push('/wallet/add-account'),
                                child: const Text('Kelola akun'),
                              ),
                            ),
                          ] else
                            const SizedBox(height: 16),
                          ReLoopButton(
                            label: _accounts.isEmpty
                                ? 'Tambah Akun Dulu'
                                : _available >= _minRedemption
                                    ? 'Cairkan Sekarang'
                                    : 'Saldo Belum Mencukupi',
                            onPressed: _accounts.isEmpty
                                ? () => context.push('/wallet/add-account')
                                : _available >= _minRedemption ? _requestRedemption : null,
                            size: ReLoopButtonSize.md,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Riwayat Pencairan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.reloopForeground,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_redemptions.isEmpty)
                      ReLoopCard(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                const Icon(ReLoopIcons.history,
                                    size: 40, color: ReLoopColors.mutedSoft),
                                const SizedBox(height: 8),
                                Text(
                                  'Belum ada pencairan',
                                  style: TextStyle(color: context.reloopMutedSoft),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      ..._redemptions.map((r) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: ReLoopCard(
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
                                      icon: const Icon(ReLoopIcons.cancel, size: 16, color: ReLoopColors.danger),
                                      tooltip: 'Batalkan',
                                      onPressed: () => _cancelRedemption(r.id),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                    ),
                                ],
                              ),
                            ),
                          )),
                    if (_moreRedemptions) ShowMoreButton(onMore: _loadAllRedemptions),
                    const SizedBox(height: 80),
                  ],
                ),
    );
  }
}
