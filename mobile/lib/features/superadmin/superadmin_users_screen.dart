import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/filter_chips.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/search_bar.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../shared/widgets/status_badge.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import '../../theme/icons.dart';
import '../admin/admin_shell.dart';

class SuperadminUsersScreen extends StatefulWidget {
  const SuperadminUsersScreen({super.key});

  @override
  State<SuperadminUsersScreen> createState() => _SuperadminUsersScreenState();
}

const _roles = ['SUPERADMIN', 'ADMIN', 'PENGEPUL', 'USER'];
const _statuses = ['ACTIVE', 'INACTIVE', 'SUSPENDED'];

String _roleLabel(String role) => switch (role) {
      'SUPERADMIN' => 'Superadmin',
      'ADMIN' => 'Admin',
      'PENGEPUL' => 'Pengepul',
      'USER' => 'User',
      _ => role,
    };

class _SuperadminUsersScreenState extends State<SuperadminUsersScreen> {
  List<dynamic>? _rows;
  List<dynamic>? _organizations;
  String? _error;
  String _query = '';
  String? _roleFilter;
  String? _statusFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final api = context.read<ApiClient>();
      final results = await Future.wait([
        api.getAll('/api/users', 'users'),
        api.getAll('/api/organizations', 'organizations'),
      ]);

      if (mounted) {
        setState(() {
          _rows = results[0];
          _organizations = results[1];
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = ApiClient.getErrorMessage(error));
    }
  }

  Future<void> _update(String id, Map<String, dynamic> data) async {
    try {
      await context.read<ApiClient>().patch('/api/users/$id', data: data);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perubahan berhasil disimpan')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.getErrorMessage(error))),
        );
      }
    }
  }

  Future<void> _changeRole(Map<String, dynamic> user, String role) async {
    final from = _roleLabel(user['role'] ?? 'USER');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah peran pengguna?'),
        content: Text(
          'Peran ${user['name'] ?? 'pengguna ini'} akan diubah dari $from menjadi ${_roleLabel(role)}. Hak aksesnya ikut berubah.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ubah Peran'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _update(user['id'], {'role': role});
  }

  Future<void> _changeStatus(Map<String, dynamic> user, String status) async {
    if (status != 'ACTIVE') {
      final ok = await confirmAction(
        context,
        title: status == 'SUSPENDED' ? 'Tangguhkan pengguna?' : 'Nonaktifkan pengguna?',
        message: '${user['name'] ?? 'Pengguna ini'} tidak bisa masuk sampai diaktifkan lagi.',
        action: status == 'SUSPENDED' ? 'Tangguhkan' : 'Nonaktifkan',
      );
      if (!ok || !mounted) return;
    }
    await _update(user['id'], {'status': status});
  }

  void _showForm() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) =>
          _UserForm(organizations: _organizations ?? [], onSaved: _load),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = (_rows ?? []).where((row) {
      final r = row as Map<String, dynamic>;
      if (_roleFilter != null && r['role'] != _roleFilter) return false;
      if (_statusFilter != null && r['status'] != _statusFilter) return false;
      if (_query.isEmpty) return true;
      return jsonEncode(r).toLowerCase().contains(_query.toLowerCase());
    }).toList();

    return AdminShell(
      title: 'Pengguna & Peran',
      actions: [IconButton(tooltip: 'Tambah pengguna', icon: const Icon(ReLoopIcons.add), onPressed: _showForm)],
      child: RefreshIndicator(
        onRefresh: _load,
        child: _body(rows),
      ),
    );
  }

  Widget _body(List<dynamic> rows) {
    if (_rows == null && _error == null) {
      return PageListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
        children: const [
          SkeletonListTile(),
          SizedBox(height: 10),
          SkeletonListTile(),
          SizedBox(height: 10),
          SkeletonListTile(),
          SizedBox(height: 10),
          SkeletonListTile(),
        ],
      );
    }
    if (_error != null) {
      return _ErrorState(message: _error!, onRetry: _load);
    }
    return PageGutters(
      builder: (context, gutter) => CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16 + gutter, 10, 16 + gutter, 8),
            sliver: SliverToBoxAdapter(
              child: PageControl(maxWidth: 480, child: ReLoopSearchBar(
                hintText: 'Cari pengguna...',
                onChanged: (v) => setState(() => _query = v),
              )),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 8),
            sliver: SliverToBoxAdapter(
              child: _FilterRow(
                roleFilter: _roleFilter,
                statusFilter: _statusFilter,
                onRoleChanged: (v) => setState(() => _roleFilter = v),
                onStatusChanged: (v) => setState(() => _statusFilter = v),
              ),
            ),
          ),
          if (rows.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: ReLoopIcons.users,
                title: 'Belum ada pengguna',
                description: _query.isNotEmpty || _roleFilter != null || _statusFilter != null
                    ? 'Coba ubah pencarian atau filter.'
                    : 'Tambahkan pengguna baru dengan tombol + di kanan atas.',
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16 + gutter, 0, 16 + gutter, 100),
              sliver: SliverCardGrid(
                itemCount: rows.length,
                itemBuilder: (context, index) {
                  final raw = rows[index] as Map<String, dynamic>;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _UserCard(
                      row: raw,
                      onStatusSelected: (status) => _changeStatus(raw, status),
                      onRoleSelected: (role) => _changeRole(raw, role),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.roleFilter,
    required this.statusFilter,
    required this.onRoleChanged,
    required this.onStatusChanged,
  });

  final String? roleFilter;
  final String? statusFilter;
  final ValueChanged<String?> onRoleChanged;
  final ValueChanged<String?> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReLoopFilterChips(
          allLabel: 'Semua peran',
          padding: const EdgeInsets.symmetric(horizontal: 16),
          options: _roles,
          labelOf: _roleLabel,
          selected: roleFilter,
          onSelected: onRoleChanged,
        ),
        ReLoopFilterChips(
          allLabel: 'Semua status',
          padding: const EdgeInsets.symmetric(horizontal: 16),
          options: _statuses,
          labelOf: StatusBadge.labelFor,
          selected: statusFilter,
          onSelected: onStatusChanged,
        ),
      ],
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

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.row,
    required this.onStatusSelected,
    required this.onRoleSelected,
  });
  final Map<String, dynamic> row;
  final ValueChanged<String> onStatusSelected;
  final ValueChanged<String> onRoleSelected;

  @override
  Widget build(BuildContext context) {
    return ReLoopCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            row['name'] ?? '',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            '${row['email']}',
            style: TextStyle(color: context.reloopMuted, fontSize: 13),
          ),
          Text(
            row['organization']?['name'] ?? 'Tanpa organisasi',
            style: TextStyle(color: context.reloopMuted, fontSize: 13),
          ),
          const SizedBox(height: 4),
          // Role and status are shown once, by the control that changes them.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Picker(
                tooltip: 'Ubah peran',
                value: row['role'] ?? 'USER',
                options: _roles,
                itemBuilder: (role) => Text(
                  _roleLabel(role),
                  style: TextStyle(fontSize: 13, color: context.reloopForeground),
                ),
                onChanged: onRoleSelected,
              ),
              _Picker(
                tooltip: 'Ubah status',
                value: row['status'] ?? 'ACTIVE',
                options: _statuses,
                itemBuilder: (status) => StatusBadge(statusKey: status),
                onChanged: onStatusSelected,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The current value with an arrow right beside it; tapping lists the others.
class _Picker extends StatelessWidget {
  const _Picker({
    required this.tooltip,
    required this.value,
    required this.options,
    required this.itemBuilder,
    required this.onChanged,
  });

  final String tooltip;
  final String value;
  final List<String> options;
  final Widget Function(String option) itemBuilder;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: tooltip,
      initialValue: value,
      onSelected: (option) {
        if (option != value) onChanged(option);
      },
      itemBuilder: (_) => [
        for (final option in options)
          PopupMenuItem(value: option, child: itemBuilder(option)),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: ReLoopA11y.minTouchTarget),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            itemBuilder(value),
            const SizedBox(width: 4),
            Icon(ReLoopIcons.choose, size: 18, color: context.reloopMuted),
          ],
        ),
      ),
    );
  }
}

class _UserForm extends StatefulWidget {
  const _UserForm({required this.organizations, required this.onSaved});
  final List<dynamic> organizations;
  final VoidCallback onSaved;

  @override
  State<_UserForm> createState() => _UserFormState();
}

class _UserFormState extends State<_UserForm> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  String _role = 'USER';
  String? _organizationId;
  bool _saving = false;

  Future<void> _save() async {
    if (_name.text.isEmpty || _email.text.isEmpty || _password.text.isEmpty) {
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<ApiClient>().post(
        '/api/users',
        data: {
          'name': _name.text,
          'email': _email.text,
          'password': _password.text,
          'role': _role,
          if (_organizationId != null) 'organizationId': _organizationId,
          if (_phone.text.isNotEmpty) 'phone': _phone.text,
        },
      );
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ApiClient.getErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tambah Pengguna',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Nama',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _role,
              items: _roles
                  .map((r) => DropdownMenuItem(value: r, child: Text(_roleLabel(r))))
                  .toList(),
              onChanged: (v) => setState(() => _role = v!),
              decoration: const InputDecoration(
                labelText: 'Peran',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: _organizationId,
              items: [
                DropdownMenuItem(value: null, child: Text('- Tidak ada -')),
                ...widget.organizations.map(
                  (o) => DropdownMenuItem(
                    value: o['id'] as String,
                    child: Text(o['name']),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _organizationId = v),
              decoration: const InputDecoration(
                labelText: 'Organisasi (wajib untuk Admin)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Telepon',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
