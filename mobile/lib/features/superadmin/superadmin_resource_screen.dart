import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../shared/format.dart';
import '../../core/api_client.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/form_dialog.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/search_bar.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../shared/widgets/status_badge.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';
import '../admin/admin_shell.dart';

enum SuperadminResourceAction {
  none,
  partnership,
  redemption,
  user,
  organization,
}

class SuperadminResourceScreen extends StatefulWidget {
  const SuperadminResourceScreen({
    super.key,
    required this.title,
    required this.endpoint,
    required this.rootKey,
    required this.primaryFields,
    this.secondaryFields = const [],
    this.action = SuperadminResourceAction.none,
  });

  final String title;
  final String endpoint;
  final String rootKey;
  final List<String> primaryFields;
  final List<String> secondaryFields;
  final SuperadminResourceAction action;

  @override
  State<SuperadminResourceScreen> createState() =>
      _SuperadminResourceScreenState();
}

class _SuperadminResourceScreenState extends State<SuperadminResourceScreen> {
  List<dynamic>? _rows;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final uri = Uri.parse(widget.endpoint);
      final rows = await context.read<ApiClient>().getAll(
        uri.path,
        widget.rootKey,
        queryParameters: uri.queryParameters.isEmpty
            ? null
            : uri.queryParameters,
      );
      if (mounted) setState(() => _rows = rows);
    } catch (error) {
      if (mounted) setState(() => _error = ApiClient.getErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = (_rows ?? []).where((row) {
      if (_query.isEmpty) return true;
      return jsonEncode(row).toLowerCase().contains(_query.toLowerCase());
    }).toList();

    return AdminShell(
      title: widget.title,
      child: RefreshIndicator(
        onRefresh: _load,
        child: PageListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
          children: [
            PageControl(
              maxWidth: 480,
              child: ReLoopSearchBar(
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            const SizedBox(height: 16),
            if (_rows == null && _error == null)
              const SkeletonListTile()
            else if (_error != null)
              _ErrorState(message: _error!, retry: _load)
            else if (rows.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: Text('Belum ada data.')),
              )
            else
              CardGrid(children: [
                for (final raw in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ResourceCard(
                      row: raw as Map<String, dynamic>,
                      primaryFields: widget.primaryFields,
                      secondaryFields: widget.secondaryFields,
                      action: widget.action,
                      onChanged: _load,
                    ),
                  ),
              ]),
          ],
        ),
      ),
    );
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({
    required this.row,
    required this.primaryFields,
    required this.secondaryFields,
    required this.action,
    required this.onChanged,
  });

  final Map<String, dynamic> row;
  final List<String> primaryFields;
  final List<String> secondaryFields;
  final SuperadminResourceAction action;
  final Future<void> Function() onChanged;

  String _value(String key) {
    final value = row[key];
    if (value == null) return '';
    if (value is Map) return value['name']?.toString() ?? '';
    if (key == 'amount' && value is num) return formatRupiah(value);
    return value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final title = primaryFields
        .map(_value)
        .where((e) => e.isNotEmpty)
        .join(' · ');
    final subtitle = secondaryFields
        .map(_value)
        .where((e) => e.isNotEmpty)
        .toSet()
        .join(' · ');

    return ReLoopCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _showDetails(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // A long status moves below the name instead of squeezing it.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.isEmpty ? 'ReLoop' : title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.reloopMuted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                    if (row['status'] != null)
                      StatusBadge(statusKey: row['status'].toString()),
                  ],
                ),
              ),
              if (_actions().isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final item in _actions())
                        ReLoopButton(
                          label: item.$1,
                          variant: _negativeActions.contains(item.$2)
                              ? ReLoopButtonVariant.dangerText
                              : ReLoopButtonVariant.outline,
                          size: ReLoopButtonSize.sm,
                          expanded: false,
                          onPressed: () => _handleActionTap(context, item.$2),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Actions that turn someone down or switch something off.
  static const _negativeActions = {'reject', 'fail', 'suspend', 'SUSPENDED', 'INACTIVE'};

  List<(String, String)> _actions() {
    final status = row['status']?.toString();
    if (action == SuperadminResourceAction.partnership) {
      if (status == 'PENDING_SUPERADMIN_APPROVAL') {
        return [('Setujui', 'approve'), ('Tolak', 'reject')];
      }
      if (status == 'ACTIVE') return [('Tangguhkan', 'suspend')];
      if (status == 'SUSPENDED') return [('Aktifkan', 'reactivate')];
    }
    if (action == SuperadminResourceAction.redemption) {
      // Matches the web queue: a redemption can be failed from any open
      // status; before the transfer it is a rejection.
      if (status == 'REQUESTED') return [('Setujui', 'approve'), ('Tolak', 'fail')];
      if (status == 'APPROVED') return [('Proses', 'process'), ('Tolak', 'fail')];
      if (status == 'PROCESSING') {
        return [('Berhasil', 'success'), ('Gagal', 'fail')];
      }
    }
    if (action == SuperadminResourceAction.user) {
      return [
        (
          status == 'ACTIVE' ? 'Nonaktifkan' : 'Aktifkan',
          status == 'ACTIVE' ? 'INACTIVE' : 'ACTIVE',
        ),
      ];
    }
    if (action == SuperadminResourceAction.organization) {
      return [
        (
          status == 'ACTIVE' ? 'Tangguhkan' : 'Aktifkan',
          status == 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE',
        ),
      ];
    }
    return [];
  }

  /// The server requires either a providerReference or an already-uploaded
  /// bank transfer proof before a redemption can be marked `success` (proof
  /// upload itself is web-only for now). Prompt for a reference here instead
  /// of letting the PATCH fail with a 422 the user won't understand.
  Future<void> _handleActionTap(BuildContext context, String value) async {
    if (action == SuperadminResourceAction.redemption && value == 'success') {
      final controller = TextEditingController();
      final reference = await showDialog<String>(
        context: context,
        builder: (dialogContext) => FormDialog(
          title: const Text('Konfirmasi Pembayaran'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nomor referensi transfer',
              hintText: 'Contoh: TRX-20260706-001',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('Konfirmasi'),
            ),
          ],
        ),
      );
      // Dispose after the dialog route has fully left the tree.
      WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
      if (!context.mounted) return;
      if (reference == null) return;
      if (reference.isEmpty) {
        // coverage:ignore-start
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Nomor referensi wajib diisi, atau unggah bukti transfer lewat dashboard web.',
              ),
            ),
          );
        }
        return;
        // coverage:ignore-end
      }
      await _runAction(context, value, extra: {'providerReference': reference});
      return;
    }
    if (action == SuperadminResourceAction.redemption && value == 'fail') {
      final note = await _askFailReason(context);
      if (note == null || !context.mounted) return;
      await _runAction(context, value, extra: note.isEmpty ? null : {'note': note});
      return;
    }
    final question = _question(value);
    if (question != null) {
      final ok = await confirmAction(
        context,
        title: question.title,
        message: question.message,
        action: question.action,
      );
      if (!ok || !context.mounted) return;
    }
    await _runAction(context, value);
  }

  /// Asked before an action that stops someone's work.
  ({String title, String message, String action})? _question(String value) {
    return switch ((action, value)) {
      (SuperadminResourceAction.partnership, 'suspend') => (
          title: 'Tangguhkan mitra?',
          message:
              '${(row['collectorUser'] as Map?)?['name'] ?? 'Mitra ini'} tidak bisa mengerjakan tugas pickup sampai diaktifkan lagi.',
          action: 'Tangguhkan',
        ),
      (SuperadminResourceAction.organization, 'SUSPENDED') => (
          title: 'Tangguhkan organisasi?',
          message:
              'Mesin milik ${row['name'] ?? 'organisasi ini'} tidak menerima setoran sampai diaktifkan lagi.',
          action: 'Tangguhkan',
        ),
      (SuperadminResourceAction.user, 'INACTIVE') => (
          title: 'Nonaktifkan pengguna?',
          message: '${row['name'] ?? 'Pengguna ini'} tidak bisa masuk sampai diaktifkan lagi.',
          action: 'Nonaktifkan',
        ),
      _ => null,
    };
  }

  /// Asks for an optional reason before failing a redemption (the user's
  /// funds are released). Returns null when cancelled.
  Future<String?> _askFailReason(BuildContext context) async {
    final beforeTransfer = row['status'] != 'PROCESSING';
    final label = beforeTransfer ? 'Tolak' : 'Gagal';
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => FormDialog(
        title: Text(beforeTransfer ? 'Tolak pencairan?' : 'Tandai pencairan gagal?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Saldo yang ditahan dikembalikan ke pengguna.'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLength: 500,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Alasan (opsional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ReLoopColors.danger),
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(label),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    return note;
  }

  Future<void> _runAction(
    BuildContext context,
    String value, {
    Map<String, dynamic>? extra,
  }) async {
    final api = context.read<ApiClient>();
    try {
      if (action == SuperadminResourceAction.partnership) {
        await api.patch(
          '/api/partnerships/${row['id']}',
          data: {'action': value},
        );
      } else if (action == SuperadminResourceAction.redemption) {
        await api.patch(
          '/api/redemptions/${row['id']}',
          data: {'action': value, ...?extra},
        );
      } else if (action == SuperadminResourceAction.user) {
        await api.patch('/api/users/${row['id']}', data: {'status': value});
      } else if (action == SuperadminResourceAction.organization) {
        await api.patch(
          '/api/organizations/${row['id']}',
          data: {'status': value},
        );
      }
      await onChanged();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perubahan berhasil disimpan.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.getErrorMessage(error))),
        );
      }
    }
  }

  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .72,
        maxChildSize: .94,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Text('Detail', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            for (final entry in row.entries)
              if (entry.value != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(entry.key),
                  subtitle: SelectableText(
                    entry.value is Map || entry.value is List
                        ? const JsonEncoder.withIndent(
                            '  ',
                          ).convert(entry.value)
                        : entry.value.toString(),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Icon(
            ReLoopIcons.offline,
            size: 48,
            color: context.reloopMutedSoft,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          TextButton(onPressed: retry, child: Text('Coba lagi')),
        ],
      ),
    );
  }
}
