import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/models.dart';
import '../../shared/format.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import '../../shared/widgets/tab_app_bar.dart';
import '../../theme/icons.dart';

class PickupScreen extends StatefulWidget {
  const PickupScreen({super.key});

  @override
  State<PickupScreen> createState() => _PickupScreenState();
}

class _PickupScreenState extends State<PickupScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _pickups = [];
  List<dynamic> _wasteTypes = [];
  bool _isLoading = true;
  String? _error;

  final Map<String, bool> _expandedForms = {};
  final Map<String, dynamic> _materialForms = {};

  @override
  void initState() {
    super.initState();
    // B05: pickup is admin dispatch; there is no pool of tasks to claim.
    _tabController = TabController(length: 2, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = context.read<ApiClient>();
      final auth = context.read<AuthProvider>();

      final queryParams = <String, String>{};
      if (auth.user?.role == AppRole.PENGEPUL) {
        queryParams['scope'] = 'collector';
      }

      final results = await Future.wait([
        api.get('/api/pickups', queryParameters: queryParams),
        api.get('/api/waste-types'),
      ]);

      final pickupsData = results[0].data as Map<String, dynamic>;
      final wasteData = results[1].data as Map<String, dynamic>;

      setState(() {
        _pickups = (pickupsData['pickups'] as List? ?? []).cast<dynamic>();
        _wasteTypes = (wasteData['wasteTypes'] as List? ?? []).cast<dynamic>();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = ApiClient.getErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  /// B05: every step carries the `version` of the task this screen loaded.
  Future<void> _updatePickupStatus(String pickupId, String action, {String? notes, String? reason}) async {
    try {
      final api = context.read<ApiClient>();
      final body = <String, dynamic>{'action': action};
      final version = _versionOf(pickupId);
      if (version != null) body['expectedVersion'] = version;
      // coverage:ignore-start
      if (notes != null) body['notes'] = notes;
      // coverage:ignore-end
      if (reason != null) body['reason'] = reason;
      await api.patch('/api/pickups/$pickupId', data: body);
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ApiClient.getErrorMessage(e)),
            backgroundColor: ReLoopColors.danger,
          ),
        );
      }
      // 409/403: the task changed (another step, reassigned or cancelled); reload it.
      final status = e is DioException ? e.response?.statusCode : null;
      if ((status == 409 || status == 403) && mounted) await _loadAll();
    }
  }

  int? _versionOf(String pickupId) {
    for (final p in _pickups) {
      final map = p as Map<String, dynamic>;
      if (map['id'] == pickupId) return (map['version'] as num?)?.toInt();
    }
    return null;
  }

  Future<void> _recordMaterial(String pickupId) async {
    final form = _materialForms[pickupId];
    if (form == null) return;

    final wasteTypeId = form['wasteTypeId'] as String?;
    final itemCountStr = (form['itemCount'] as String?) ?? '';
    final weightStr = (form['weight'] as String?) ?? '';
    final notes = (form['notes'] as String?) ?? '';

    try {
      final api = context.read<ApiClient>();
      await api.post('/api/pickups/$pickupId/items', data: {
        if (wasteTypeId != null && wasteTypeId.isNotEmpty) 'wasteTypeId': wasteTypeId,
        if (itemCountStr.isNotEmpty) 'itemCount': int.parse(itemCountStr),
        if (weightStr.isNotEmpty) 'actualWeightKg': double.parse(weightStr),
        'source': 'MANUAL_WEIGHING',
        if (notes.isNotEmpty) 'notes': notes,
      });
      if (!mounted) return;

      _materialForms.remove(pickupId);
      _expandedForms.remove(pickupId);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Material berhasil dicatat'),
          backgroundColor: ReLoopColors.success,
        ),
      );

      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mencatat material: ${ApiClient.getErrorMessage(e)}'),
            backgroundColor: ReLoopColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _confirmFail(String pickupId) async {
    var reason = '';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gagalkan Pickup?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Apakah Anda yakin ingin menandai pickup ini sebagai gagal?'),
            const SizedBox(height: 12),
            TextField(
              maxLines: 2,
              onChanged: (v) => reason = v,
              decoration: const InputDecoration(
                labelText: 'Alasan gagal',
                hintText: 'Wajib; dikirim ke admin untuk tugas pengganti',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ReLoopColors.danger),
            child: const Text('Ya, Gagalkan'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    if (reason.trim().length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Alasan wajib diisi (3-500 karakter)'),
          backgroundColor: ReLoopColors.danger,
        ),
      );
      return;
    }
    await _updatePickupStatus(pickupId, 'fail', reason: reason.trim());
  }

  void _toggleMaterialForm(String pickupId) {
    setState(() {
      if (_expandedForms[pickupId] == true) {
        _expandedForms.remove(pickupId);
        _materialForms.remove(pickupId);
      } else {
        _expandedForms[pickupId] = true;
        _materialForms[pickupId] = {
          'wasteTypeId': null,
          'itemCount': '',
          'weight': '',
          'notes': '',
        };
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isCollector = auth.user?.role == AppRole.PENGEPUL;

    return Scaffold(
      appBar: reloopTabAppBar(context, 'Tugas Pickup'),
      body: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: context.reloopSurface,
              border: Border(bottom: BorderSide(color: context.reloopBorder, width: 0.5)),
            ),
            child: TabBar(
              controller: _tabController,
              labelColor: context.isDarkMode ? ReLoopColors.brand400 : ReLoopColors.brand600,
              unselectedLabelColor: context.reloopMutedSoft,
              indicatorColor: context.isDarkMode ? ReLoopColors.brand400 : ReLoopColors.brand500,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(text: 'Tugas Aktif'),
                Tab(text: 'Selesai/Gagal'),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadAll,
              child: _buildBody(isCollector, context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(bool isCollector, BuildContext context) {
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ReLoopIcons.offline, size: 48, color: context.reloopMutedSoft),
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: context.reloopMuted)),
            const SizedBox(height: 12),
            TextButton(onPressed: _loadAll, child: const Text('Coba Lagi')),
          ],
        ),
      );
    }

    final activeTasks = _pickups.where((p) {
      final s = (p as Map)['status'] as String?;
      return !['COMPLETED', 'CANCELLED', 'FAILED'].contains(s);
    }).toList();

    final doneTasks = _pickups.where((p) {
      final s = (p as Map)['status'] as String?;
      return ['COMPLETED', 'CANCELLED', 'FAILED'].contains(s);
    }).toList();

    return TabBarView(
      controller: _tabController,
      children: [
        _buildList(
          activeTasks,
          isCollector,
          context,
          emptyMessage: 'Menunggu penugasan admin',
          emptyHint: 'Admin organisasi mitra menugaskan setiap pickup kepada satu pengepul. '
              'Tugas yang ditugaskan kepada Anda akan muncul di sini.',
        ),
        _buildList(doneTasks, isCollector, context, emptyMessage: 'Tidak ada riwayat tugas'),
      ],
    );
  }

  Widget _buildList(List<dynamic> list, bool isCollector, BuildContext context, {required String emptyMessage, String? emptyHint}) {
    if (list.isEmpty) {
      return ListView(
        children: [
          SizedBox(
            height: 200,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(ReLoopIcons.pickup, size: 48, color: context.reloopMutedSoft),
                  const SizedBox(height: 12),
                  Text(
                    emptyMessage,
                    style: TextStyle(color: context.reloopMutedSoft, fontSize: 14),
                  ),
                  if (emptyHint != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(32, 6, 32, 0),
                      child: Text(
                        emptyHint,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.reloopMutedSoft, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return PageListView(
      padding: const EdgeInsets.all(16),
      children: [
        // A card unfolds to record materials.
        CardGrid(
          equalHeights: false,
          children: list.map((p) => _buildPickupCard(p, isCollector, context)).toList(),
        ),
      ],
    );
  }

  Widget _buildPickupCard(dynamic p, bool isCollector, BuildContext context) {
    final pickup = p as Map<String, dynamic>;
    final machine = pickup['machine'] as Map<String, dynamic>?;
    final org = pickup['organization'] as Map<String, dynamic>?;
    final status = pickup['status'] as String? ?? 'REQUESTED';
    final reason = pickup['reason'] as String? ?? 'MANUAL';
    final priority = (pickup['priority'] as num?)?.toInt() ?? 0;
    final itemCount = (pickup['_count']?['items'] as num?)?.toInt() ?? 0;
    final recordedItems = pickup['items'] as List<dynamic>? ?? [];
    final pickupId = (pickup['id'] as String?) ?? '';
    final isFormExpanded = _expandedForms[pickupId] == true;
    final dispatch = pickup['dispatch'] as Map<String, dynamic>?;
    final overdue = dispatch?['overdue'] == true;
    final nextLabel = dispatch?['nextLabel'] as String?;
    final assignedAt = pickup['assignedAt'] as String?;
    final deadline = pickup['expectedStartAt'] as String?;
    final closedReason = pickup['closedReason'] as String?;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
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
                        machine?['name'] as String? ?? 'Mesin #${pickup['machineId']}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: context.reloopForeground,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        joinFacts([machine?['machineCode'] as String?, org?['name'] as String?]),
                        style: TextStyle(color: context.reloopMuted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    StatusBadge(statusKey: status),
                    if (priority > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: ReLoopColors.statusError.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'P1',
                            style: TextStyle(
                              color: ReLoopColors.statusError,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            _line(joinFacts([
              _reasonLabel(reason),
              if (machine?['fillLevelPercent'] != null) 'terisi ${machine!['fillLevelPercent']}%',
              if (itemCount > 0) '$itemCount material',
            ])),
            _line(org?['address'] as String?),
            _line(joinFacts([org?['contactName'] as String?, org?['contactPhone'] as String?])),

            // B05: the next step, when admin dispatched it, and the admin's start deadline.
            if (nextLabel != null && nextLabel != StatusBadge.labelFor(status)) ...[
              const SizedBox(height: 10),
              Text(
                nextLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: overdue ? context.reloopTone('danger').text : context.reloopForeground,
                ),
              ),
            ],
            if (assignedAt != null) _line('Ditugaskan admin ${formatDateTimeIso(assignedAt)}'),
            if (deadline != null)
              _line(
                'Tenggat mulai: ${formatDateTimeIso(deadline)}${overdue ? ' (terlambat)' : ''}',
                danger: overdue,
              ),
            if (closedReason != null) _line('Alasan ditutup: $closedReason'),

            if (recordedItems.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Material tercatat',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.reloopForeground,
                ),
              ),
              for (final item in recordedItems.cast<Map<String, dynamic>>())
                _line(
                  '${item['wasteType']?['name'] ?? 'Item'}: ${item['itemCount'] ?? '-'} pcs, ${item['actualWeightKg'] ?? '-'} kg',
                ),
            ],
            if (isCollector) ...[
              const SizedBox(height: 12),
              _buildActionButtons(pickupId, status, isFormExpanded, context),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons(String pickupId, String status, bool isFormExpanded, BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            if (status == 'ASSIGNED')
              Expanded(
                child: ReLoopButton(
                  label: 'Mulai Perjalanan',
                  icon: ReLoopIcons.start,
                  variant: ReLoopButtonVariant.primary,
                  size: ReLoopButtonSize.sm,
                  onPressed: () => _updatePickupStatus(pickupId, 'start'),
                ),
              ),
            if (status == 'ON_THE_WAY') ...[
              Expanded(
                child: ReLoopButton(
                  label: 'Tiba',
                  icon: ReLoopIcons.location,
                  variant: ReLoopButtonVariant.primary,
                  size: ReLoopButtonSize.sm,
                  onPressed: () => _updatePickupStatus(pickupId, 'arrive'),
                ),
              ),
              const SizedBox(width: 8),
              ReLoopButton(
                label: 'Gagal',
                variant: ReLoopButtonVariant.dangerText,
                size: ReLoopButtonSize.sm,
                expanded: false,
                onPressed: () => _confirmFail(pickupId),
              ),
            ],
            if (status == 'ARRIVED') ...[
              Expanded(
                child: ReLoopButton(
                  label: 'Ambil Sampah',
                  icon: ReLoopIcons.item,
                  variant: ReLoopButtonVariant.primary,
                  size: ReLoopButtonSize.sm,
                  onPressed: () => _updatePickupStatus(pickupId, 'collect'),
                ),
              ),
              const SizedBox(width: 8),
              ReLoopButton(
                label: 'Gagal',
                variant: ReLoopButtonVariant.dangerText,
                size: ReLoopButtonSize.sm,
                expanded: false,
                onPressed: () => _confirmFail(pickupId),
              ),
            ],
            if (status == 'COLLECTED') ...[
              Expanded(
                child: ReLoopButton(
                  label: 'Selesai',
                  icon: ReLoopIcons.check,
                  variant: ReLoopButtonVariant.primary,
                  size: ReLoopButtonSize.sm,
                  onPressed: () => _updatePickupStatus(pickupId, 'complete'),
                ),
              ),
              const SizedBox(width: 8),
              ReLoopButton(
                label: 'Gagal',
                variant: ReLoopButtonVariant.dangerText,
                size: ReLoopButtonSize.sm,
                expanded: false,
                onPressed: () => _confirmFail(pickupId),
              ),
            ],
            if (status == 'ASSIGNED') ...[
              const SizedBox(width: 8),
              ReLoopButton(
                label: 'Gagal',
                variant: ReLoopButtonVariant.dangerText,
                size: ReLoopButtonSize.sm,
                expanded: false,
                onPressed: () => _confirmFail(pickupId),
              ),
            ],
          ],
        ),
        if (status == 'ARRIVED' || status == 'COLLECTED') ...[
          const SizedBox(height: 8),
          ReLoopButton(
            label: isFormExpanded ? 'Tutup Form Material' : 'Catat Material',
            icon: isFormExpanded ? ReLoopIcons.collapse : ReLoopIcons.add,
            variant: ReLoopButtonVariant.outline,
            size: ReLoopButtonSize.sm,
            onPressed: () => _toggleMaterialForm(pickupId),
          ),
          if (isFormExpanded) _buildMaterialForm(pickupId, context),
        ],
      ],
    );
  }

  Widget _buildMaterialForm(String pickupId, BuildContext context) {
    final form = _materialForms[pickupId];
    if (form == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.reloopBackground,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.reloopBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Catat Material',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.reloopForeground,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: form['wasteTypeId'] as String?,
              isExpanded: true,
              dropdownColor: context.reloopSurface,
              decoration: InputDecoration(
                labelText: 'Jenis Material',
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                labelStyle: TextStyle(color: context.reloopMuted),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: context.reloopBorder),
                  borderRadius: BorderRadius.circular(8),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: const BorderSide(color: ReLoopColors.brand500),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: [
                DropdownMenuItem<String>(
                  value: null,
                  child: Text('Pilih jenis...', style: TextStyle(color: context.reloopMutedSoft)),
                ),
                ..._wasteTypes.map((wt) {
                  final w = wt as Map<String, dynamic>;
                  return DropdownMenuItem<String>(
                    value: (w['id'] as String?) ?? '',
                    child: Text(
                      (w['name'] as String?) ?? '',
                      style: TextStyle(color: context.reloopForeground),
                    ),
                  );
                }),
              ],
              onChanged: (v) {
                setState(() => form['wasteTypeId'] = v);
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: form['itemCount'] as String?,
              keyboardType: TextInputType.number,
              style: TextStyle(color: context.reloopForeground),
              decoration: InputDecoration(
                labelText: 'Jumlah (pcs)',
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                labelStyle: TextStyle(color: context.reloopMuted),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: context.reloopBorder),
                  borderRadius: BorderRadius.circular(8),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: const BorderSide(color: ReLoopColors.brand500),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (v) {
                setState(() => form['itemCount'] = v);
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: form['weight'] as String?,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(color: context.reloopForeground),
              decoration: InputDecoration(
                labelText: 'Berat aktual (kg)',
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                labelStyle: TextStyle(color: context.reloopMuted),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: context.reloopBorder),
                  borderRadius: BorderRadius.circular(8),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: const BorderSide(color: ReLoopColors.brand500),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (v) {
                setState(() => form['weight'] = v);
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: form['notes'] as String?,
              maxLines: 2,
              style: TextStyle(color: context.reloopForeground),
              decoration: InputDecoration(
                labelText: 'Catatan',
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                labelStyle: TextStyle(color: context.reloopMuted),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: context.reloopBorder),
                  borderRadius: BorderRadius.circular(8),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: const BorderSide(color: ReLoopColors.brand500),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (v) {
                setState(() => form['notes'] = v);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ReLoopButton(
                    label: 'Simpan Material',
                    icon: ReLoopIcons.save,
                    variant: ReLoopButtonVariant.primary,
                    size: ReLoopButtonSize.sm,
                    onPressed: () => _recordMaterial(pickupId),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ReLoopButton(
                    label: 'Batal',
                    variant: ReLoopButtonVariant.outline,
                    size: ReLoopButtonSize.sm,
                    onPressed: () => _toggleMaterialForm(pickupId),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// One line of secondary text on a task card; nothing when it is empty.
  Widget _line(String? text, {bool danger = false}) {
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        color: danger ? context.reloopTone('danger').text : context.reloopMuted,
      ),
    );
  }

  String _reasonLabel(String reason) {
    switch (reason) {
      case 'FULL':
        return 'Penuh';
      case 'SCHEDULED':
        return 'Terjadwal';
      case 'MANUAL':
        return 'Manual';
      case 'ERROR':
        return 'Gangguan mesin';
      default:
        return reason;
    }
  }
}
