import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../shared/format.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/filter_chips.dart';
import '../../shared/widgets/form_dialog.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';
import 'admin_shell.dart';

class AdminPartnersScreen extends StatefulWidget {
  const AdminPartnersScreen({super.key});
  @override
  State<AdminPartnersScreen> createState() => _AdminPartnersScreenState();
}

class _AdminPartnersScreenState extends State<AdminPartnersScreen> {
  List<dynamic> _partners = [];
  bool _isLoading = true;
  String? _error;
  String? _statusFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final rows = await context.read<ApiClient>().getAll('/api/partnerships', 'partnerships');
      setState(() {
        _partners = rows;
        _isLoading = false;
      });
    } catch (e) {
      setState(() { _error = ApiClient.getErrorMessage(e); _isLoading = false; });
    }
  }

  Future<void> _act(String id, String action) async {
    try {
      await context.read<ApiClient>().patch('/api/partnerships/$id', data: {'action': action});
      await _load();
    } catch (e) {
      if (mounted) _showError(ApiClient.getErrorMessage(e));
    }
  }

  Future<void> _suspend(String id, String name) async {
    final ok = await confirmAction(
      context,
      title: 'Tangguhkan mitra?',
      message: '$name tidak bisa mengerjakan tugas pickup sampai diaktifkan lagi.',
      action: 'Tangguhkan',
    );
    if (ok && mounted) await _act(id, 'suspend');
  }

  Future<void> _remove(String id, String name) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Hapus Kemitraan?'),
      content: Text('Hapus kemitraan dengan "$name"?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Hapus', style: TextStyle(color: ReLoopColors.danger))),
      ],
    ));
    if (ok != true || !mounted) return;
    await _act(id, 'remove');
  }

  Future<void> _invite() async {
    final emailCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => FormDialog(
        title: Text('Undang Pengepul'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email pengepul', hintText: 'pengepul@reloop.id'), keyboardType: TextInputType.emailAddress),
          const SizedBox(height: 8),
          TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Catatan (opsional)'), maxLines: 2),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(ctx, {'email': emailCtrl.text.trim(), 'notes': notesCtrl.text.trim()}), child: Text('Undang')),
        ],
      ),
    );
    if (result == null || (result['email']?.isEmpty ?? true) || !mounted) return;
    try {
      await context.read<ApiClient>().post('/api/partnerships', data: {
        'collectorEmail': result['email'],
        if ((result['notes']?.isNotEmpty ?? false)) 'notes': result['notes'],
      });
      await _load();
      _showSuccess('Undangan dikirim');
    } catch (e) {
      if (mounted) _showError(ApiClient.getErrorMessage(e));
    }
  }

  void _showError(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: ReLoopColors.danger));
  void _showSuccess(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: ReLoopColors.success));

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      title: 'Mitra Pengepul',
      child: Column(
        children: [
          _buildFilterChips(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _buildBody(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    return ReLoopFilterChips(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      options: const ['REQUESTED', 'ACTIVE', 'SUSPENDED', 'INVITED'],
      labelOf: StatusBadge.labelFor,
      selected: _statusFilter,
      onSelected: (status) => setState(() => _statusFilter = status),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return PageListView(padding: const EdgeInsets.all(16), children: const [SkeletonListTile(), SizedBox(height: 8), SkeletonListTile()]);
    if (_error != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(ReLoopIcons.offline, size: 48, color: context.reloopMutedSoft), const SizedBox(height: 12),
        Text(_error ?? '', style: TextStyle(color: context.reloopMuted)),
        TextButton(onPressed: _load, child: Text('Coba Lagi')),
      ]));
    }
    
    final filtered = _statusFilter == null
        ? _partners
        : _partners.where((p) => p['status'] == _statusFilter).toList();

    return PageListView(padding: const EdgeInsets.all(16), children: [
      PageControl(child: ReLoopButton(label: 'Undang Pengepul', icon: ReLoopIcons.addUser, variant: ReLoopButtonVariant.primary, onPressed: _invite)),
      const SizedBox(height: 16),
      if (filtered.isEmpty)
        SizedBox(height: 120, child: Center(child: Text('Belum ada mitra.', style: TextStyle(color: context.reloopMutedSoft))))
      else
        CardGrid(children: filtered.map((p) {
          final partner = p as Map<String, dynamic>;
          final collector = partner['collectorUser'] as Map<String, dynamic>?;
          final org = partner['organization'] as Map<String, dynamic>?;
          final status = (partner['status'] as String?) ?? 'REQUESTED';
          final id = (partner['id'] as String?) ?? '';
          final serviceArea = partner['serviceAreaJson'] as Map<String, dynamic>?;
          final regions = (serviceArea?['regions'] as List?)?.join(', ') ?? '';

          return Padding(padding: const EdgeInsets.only(bottom: 8), child: ReLoopCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((collector?['name'] as String?) ?? 'Pengepul', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: context.reloopForeground)),
                const SizedBox(height: 2),
                _facts([collector?['email'] as String?, collector?['phone'] as String?]),
                _facts([org?['name'] as String?]),
                if (regions.isNotEmpty) _facts(['Wilayah: $regions']),
              ])),
              StatusBadge(statusKey: status),
            ]),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: _actions(status, id, collector?['name'] as String? ?? '')),
          ])));
        }).toList()),
      const SizedBox(height: 80),
    ]);
  }

  /// One line of facts; nothing when all of them are missing.
  Widget _facts(Iterable<String?> facts) {
    final line = joinFacts(facts);
    if (line.isEmpty) return const SizedBox.shrink();
    return Text(line, style: TextStyle(fontSize: 13, color: context.reloopMuted));
  }

  List<Widget> _actions(String status, String id, String name) {
    final buttons = <Widget>[];
    switch (status) {
      case 'REQUESTED':
        buttons.addAll([
          ReLoopButton(label: 'Terima', variant: ReLoopButtonVariant.primary, size: ReLoopButtonSize.sm, expanded: false, onPressed: () => _act(id, 'accept')),
          const SizedBox(width: 8),
          ReLoopButton(label: 'Tolak', variant: ReLoopButtonVariant.dangerText, size: ReLoopButtonSize.sm, expanded: false, onPressed: () => _act(id, 'decline')),
        ]);
        break;
      case 'ACTIVE':
        buttons.addAll([
          ReLoopButton(label: 'Tangguhkan', variant: ReLoopButtonVariant.dangerText, size: ReLoopButtonSize.sm, expanded: false, onPressed: () => _suspend(id, name)),
          const SizedBox(width: 8),
          ReLoopButton(label: 'Hapus', variant: ReLoopButtonVariant.dangerText, size: ReLoopButtonSize.sm, expanded: false, onPressed: () => _remove(id, name)),
        ]);
        break;
      case 'SUSPENDED':
        buttons.addAll([
          ReLoopButton(label: 'Aktifkan', variant: ReLoopButtonVariant.outline, size: ReLoopButtonSize.sm, expanded: false, onPressed: () => _act(id, 'reactivate')),
          const SizedBox(width: 8),
          ReLoopButton(label: 'Hapus', variant: ReLoopButtonVariant.dangerText, size: ReLoopButtonSize.sm, expanded: false, onPressed: () => _remove(id, name)),
        ]);
        break;
      case 'INVITED':
      case 'PENDING_SUPERADMIN_APPROVAL':
        buttons.add(ReLoopButton(label: 'Hapus', variant: ReLoopButtonVariant.dangerText, size: ReLoopButtonSize.sm, expanded: false, onPressed: () => _remove(id, name)));
        break;
    }
    return buttons;
  }
}
