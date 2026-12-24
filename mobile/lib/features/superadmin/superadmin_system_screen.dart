import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../shared/format.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/filter_chips.dart';
import '../../shared/widgets/metric_card.dart';
import '../../shared/widgets/reloop_card.dart';
import '../../shared/widgets/skeleton_loading.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';
import '../admin/admin_shell.dart';

enum SuperadminSystemMode { security, audit, config }

class SuperadminSystemScreen extends StatefulWidget {
  const SuperadminSystemScreen({
    super.key,
    required this.title,
    required this.mode,
  });

  final String title;
  final SuperadminSystemMode mode;

  @override
  State<SuperadminSystemScreen> createState() => _SuperadminSystemScreenState();
}

class _SuperadminSystemScreenState extends State<SuperadminSystemScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _saving = false;
  String? _auditFilter;
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, Map<String, TextEditingController>> _slideControllers =
      {};
  List<Map<String, dynamic>> _mobileSlides = [];
  List<Map<String, dynamic>> _landingSlides = [];

  /// Labels for the config keys the API returns and accepts
  /// (lib/config.ts CONFIG_KEYS, app/api/config/route.ts). Any other key is
  /// rendered generically with the key as its label.
  static const Map<String, _ConfigFieldMeta> _knownFields = {
    'min_redemption': _ConfigFieldMeta(
      label: 'Minimum pencairan (Rp)',
      hint: '10000',
      helper: 'Saldo minimum yang harus dimiliki pengguna untuk mengajukan pencairan.',
      isNumber: true,
    ),
    'default_qr_rotation_seconds': _ConfigFieldMeta(
      label: 'Rotasi QR default (detik)',
      hint: '30',
      helper: 'Durasi rotasi kode QR deposit untuk mencegah screenshot.',
      isNumber: true,
    ),
    'points_to_rupiah': _ConfigFieldMeta(
      label: 'Poin ke Rupiah',
      hint: '1',
      helper: 'Faktor konversi: 1 poin = Rp x.',
      isNumber: true,
    ),
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final map in _slideControllers.values) {
      for (final controller in map.values) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final api = context.read<ApiClient>();
      final response = widget.mode == SuperadminSystemMode.config
          ? await api.get('/api/config')
          : await api.get('/api/mobile/audit-security');
      final data = response.data as Map<String, dynamic>;
      if (widget.mode == SuperadminSystemMode.config) {
        final config = data['config'] as Map<String, dynamic>? ?? {};

        try {
          if (config['mobile_hero_slides'] != null) {
            _mobileSlides = List<Map<String, dynamic>>.from(
              jsonDecode(config['mobile_hero_slides'].toString()),
            );
          }
        } catch (_) {}
        try {
          if (config['landing_hero_slides'] != null) {
            _landingSlides = List<Map<String, dynamic>>.from(
              jsonDecode(config['landing_hero_slides'].toString()),
            );
          }
        } catch (_) {}

        for (final entry in config.entries) {
          if (entry.key == 'landing_hero_slides' ||
              entry.key == 'mobile_hero_slides') {
            continue;
          }
          _controllers.putIfAbsent(
            entry.key,
            () => TextEditingController(text: entry.value.toString()),
          );
        }
        _ensureSlideControllers('mobile', _mobileSlides);
        _ensureSlideControllers('landing', _landingSlides);
      }
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = ApiClient.getErrorMessage(error));
    }
  }

  void _ensureSlideControllers(String key, List<Map<String, dynamic>> slides) {
    for (int i = 0; i < slides.length; i++) {
      final prefix = '$key-$i';
      final existing = _slideControllers[prefix];
      if (existing == null) {
        _slideControllers[prefix] = {
          'title': TextEditingController(
            text: slides[i]['title']?.toString() ?? '',
          ),
          'description': TextEditingController(
            text: slides[i]['description']?.toString() ?? '',
          ),
          'href': TextEditingController(
            text: slides[i]['href']?.toString() ?? '',
          ),
          'image': TextEditingController(
            text: slides[i]['image']?.toString() ?? '',
          ),
        };
      }
    }
  }

  Future<void> _saveConfig() async {
    setState(() => _saving = true);
    try {
      await context.read<ApiClient>().patch(
        '/api/config',
        data: {
          for (final entry in _controllers.entries)
            entry.key: int.tryParse(entry.value.text) ?? entry.value.text,
          'mobile_hero_slides': jsonEncode(_mobileSlides),
          'landing_hero_slides': jsonEncode(_landingSlides),
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Konfigurasi berhasil disimpan.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.getErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      title: widget.title,
      child: RefreshIndicator(onRefresh: _load, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_data == null && _error == null) {
      return PageListView(
        maxWidth: PageWidth.reading,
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
    if (widget.mode == SuperadminSystemMode.config) return _config();
    if (widget.mode == SuperadminSystemMode.security) return _security();
    return _audit();
  }

  Widget _security() {
    final summary =
        _data!['securitySummary'] as Map<String, dynamic>? ?? const {};
    final events = _data!['securityEvents'] as List? ?? const [];
    final alerts24h = (summary['alerts24h'] as num?)?.toInt() ?? 0;
    final fraud7d = (summary['fraud7d'] as num?)?.toInt() ?? 0;
    final vandalism7d = (summary['vandalism7d'] as num?)?.toInt() ?? 0;
    final affectedMachines = (summary['affectedMachines7d'] as num?)?.toInt() ?? 0;
    return PageListView(
      maxWidth: PageWidth.reading,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        MetricRows(children: [
          MetricCard(
            icon: ReLoopIcons.notificationActive,
            label: 'Alert 24 jam',
            value: '$alerts24h',
            emphasis: alerts24h > 0,
          ),
          MetricCard(
            icon: ReLoopIcons.securityAlert,
            label: 'Fraud 7 hari',
            value: '$fraud7d',
          ),
          MetricCard(
            icon: ReLoopIcons.warning,
            label: 'Vandalisme 7 hari',
            value: '$vandalism7d',
          ),
          MetricCard(
            icon: ReLoopIcons.machine,
            label: 'Mesin terdampak',
            value: '$affectedMachines',
          ),
        ]),
        const SizedBox(height: 20),
        Text(
          'Alert terbaru',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: context.reloopForeground,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 12),
        if (events.isEmpty)
          const EmptyState(
            icon: ReLoopIcons.securityAlert,
            title: 'Tidak ada alert keamanan',
            description: 'Fraud dan vandalisme yang terdeteksi akan muncul di sini.',
          )
        else
          ReLoopCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, event) in events.indexed) ...[
                  if (i > 0) Divider(height: 1, color: context.reloopBorder),
                  _SecurityEventRow(data: event as Map<String, dynamic>),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _audit() {
    final logs = _data!['auditLogs'] as List? ?? const [];

    final filteredLogs = logs
        .cast<Map<String, dynamic>>()
        .where((log) => _auditFilter == null || log['entityType'] == _auditFilter)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReLoopFilterChips(
          maxWidth: PageWidth.reading,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          options: _auditEntityLabels.keys.toList(),
          labelOf: (type) => _auditEntityLabels[type]!,
          selected: _auditFilter,
          onSelected: (type) => setState(() => _auditFilter = type),
        ),
        Expanded(
          child: filteredLogs.isEmpty
              ? EmptyState(
                  icon: ReLoopIcons.audit,
                  title: 'Belum ada log aktivitas',
                  description: _auditFilter != null
                      ? 'Tidak ada log untuk kategori ${_auditEntityLabels[_auditFilter]}.'
                      : 'Aktivitas sistem akan tercatat di sini.',
                )
              : PageListView(
                  maxWidth: PageWidth.reading,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
                  children: [
                    ReLoopCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (final (i, log) in filteredLogs.indexed) ...[
                            if (i > 0) Divider(height: 1, color: context.reloopBorder),
                            _AuditRow(data: log),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _config() {
    // Urutkan field: yang dikenal dulu, sisanya urut abjad.
    final entries = _controllers.entries.toList();
    entries.sort((a, b) {
      final aKnown = _knownFields.containsKey(a.key) ? 0 : 1;
      final bKnown = _knownFields.containsKey(b.key) ? 0 : 1;
      if (aKnown != bKnown) return aKnown - bKnown;
      return a.key.compareTo(b.key);
    });

    return PageListView(
      maxWidth: PageWidth.form,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
      children: [
        Text(
          'Kebijakan sistem',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          'Perubahan berlaku untuk seluruh organisasi dan aplikasi.',
          style: TextStyle(color: context.reloopMuted),
        ),
        const SizedBox(height: 20),
        ReLoopCard(
          child: Column(
            children: [
              for (final entry in entries) ...[
                _ConfigField(
                  keyName: entry.key,
                  controller: entry.value,
                  meta: _knownFields[entry.key],
                  onChanged: (v) => _controllers[entry.key]!.text = v,
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Konten Carousel Mobile',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < _mobileSlides.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _SlideEditor(
              title: 'Slide ${i + 1}',
              controllers: _slideControllers['mobile-$i']!,
              onDelete: () => _removeSlide('mobile', i),
            ),
          ),
        OutlinedButton.icon(
          onPressed: _addMobileSlide,
          icon: const Icon(ReLoopIcons.add),
          label: const Text('Tambah Slide'),
        ),
        const SizedBox(height: 32),
        Text(
          'Konten Carousel Landing Page',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < _landingSlides.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _SlideEditor(
              title: 'Slide ${i + 1}',
              controllers: _slideControllers['landing-$i']!,
              onDelete: () => _removeSlide('landing', i),
            ),
          ),
        OutlinedButton.icon(
          onPressed: _addLandingSlide,
          icon: const Icon(ReLoopIcons.add),
          label: const Text('Tambah Slide'),
        ),
        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _saving ? null : _saveConfig,
            icon: const Icon(ReLoopIcons.check),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan perubahan'),
          ),
        ),
      ],
    );
  }

  void _addMobileSlide() {
    _addSlide('mobile', _mobileSlides, '/campaigns');
  }

  void _addLandingSlide() {
    _addSlide('landing', _landingSlides, '/register');
  }

  void _addSlide(
    String key,
    List<Map<String, dynamic>> target,
    String defaultHref,
  ) {
    setState(() {
      target.add({
        'title': 'Judul baru',
        'description': 'Deskripsi singkat.',
        'href': defaultHref,
        'image': '',
      });
      final i = target.length - 1;
      _slideControllers['$key-$i'] = {
        'title': TextEditingController(text: target[i]['title']),
        'description': TextEditingController(text: target[i]['description']),
        'href': TextEditingController(text: target[i]['href']),
        'image': TextEditingController(text: target[i]['image']),
      };
    });
  }

  void _removeSlide(String key, int index) {
    setState(() {
      // Buang controller untuk index yang dihapus & geser sisanya.
      _slideControllers['$key-$index']?.forEach((_, c) => c.dispose());
      _slideControllers.remove('$key-$index');
      if (key == 'mobile') {
        _mobileSlides.removeAt(index);
        _reindexSlideControllers('mobile', _mobileSlides.length);
      } else {
        _landingSlides.removeAt(index);
        _reindexSlideControllers('landing', _landingSlides.length);
      }
    });
  }

  void _reindexSlideControllers(String key, int newLength) {
    final remaining = <String, Map<String, TextEditingController>>{};
    for (int i = 0; i < newLength; i++) {
      final old = _slideControllers['$key-${i + 1}'];
      if (old != null) {
        remaining['$key-$i'] = old;
      }
    }
    _slideControllers.removeWhere((k, v) => k.startsWith('$key-'));
    _slideControllers.addAll(remaining);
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

/// What happened, who did it and when. The technical fields are one tap away.
class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.data});

  final Map<String, dynamic> data;

  String get _action => (data['eventType'] ?? data['action'] ?? 'Aktivitas').toString();

  // Labels come from the API (lib/audit-labels.ts, shared with the web).
  String get _title => data['actionLabel']?.toString() ?? _action;

  String? get _timestamp =>
      data['occurredAt']?.toString() ?? data['createdAt']?.toString();

  String get _actor {
    final actor = data['actor'] as Map<String, dynamic>?;
    final name = actor?['name']?.toString();
    if (name == null) return 'Sistem';
    final role = actor?['role']?.toString();
    return role == null ? name : '$name (${AppRoleX.fromString(role).label})';
  }

  String? get _machine => (data['machine'] as Map<String, dynamic>?)?['name']?.toString();

  @override
  Widget build(BuildContext context) {
    final timestamp = _timestamp;
    return InkWell(
      onTap: () => _showDetail(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_icon(data['entityType']?.toString()), size: 20, color: context.reloopMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                      color: context.reloopForeground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    joinFacts([_actor, _machine]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: context.reloopMuted),
                  ),
                ],
              ),
            ),
            if (timestamp != null) ...[
              const SizedBox(width: 12),
              Text(
                _shortTime(timestamp),
                style: TextStyle(fontSize: 12, height: 1.6, color: context.reloopMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showDetail(BuildContext context) {
    final timestamp = _timestamp;
    final entityLabel = data['entityLabel'] ?? data['entityType'];
    final facts = <(String, String?)>[
      ('Waktu', timestamp == null ? null : formatDateTimeIso(timestamp)),
      ('Pelaku', _actor),
      ('Mesin', _machine),
      ('Jenis data', entityLabel?.toString()),
      ('ID data', data['entityId']?.toString()),
      ('Kode aksi', _action),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final (label, value) in facts)
                if (value != null && value.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 96,
                          child: Text(
                            label,
                            style: TextStyle(fontSize: 13, color: context.reloopMuted),
                          ),
                        ),
                        Expanded(
                          child: SelectableText(
                            value,
                            style: TextStyle(fontSize: 13, color: context.reloopForeground),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _icon(String? entityType) => switch (entityType) {
        'Machine' => ReLoopIcons.machine,
        'DepositSession' => ReLoopIcons.receipt,
        'OrganizationCollectorPartner' => ReLoopIcons.partner,
        'PickupRequest' => ReLoopIcons.pickup,
        'Redemption' => ReLoopIcons.redemption,
        'Campaign' => ReLoopIcons.campaign,
        'WasteType' => ReLoopIcons.wasteType,
        'Trip' => ReLoopIcons.trip,
        _ => ReLoopIcons.audit,
      };

  /// Relative within a week, then the date; the detail has the exact time.
  static String _shortTime(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final recent = DateTime.now().difference(parsed).inDays < 7;
    return recent ? formatRelativeIso(iso) : formatDateIso(iso);
  }
}

class _ConfigFieldMeta {
  const _ConfigFieldMeta({
    required this.label,
    this.hint,
    this.helper,
    this.isNumber = false,
  });

  final String label;
  final String? hint;
  final String? helper;
  final bool isNumber;
}

class _ConfigField extends StatelessWidget {
  const _ConfigField({
    required this.keyName,
    required this.controller,
    required this.onChanged,
    this.meta,
  });

  final String keyName;
  final TextEditingController controller;
  final _ConfigFieldMeta? meta;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final m = meta;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: m?.isNumber == true
          ? const TextInputType.numberWithOptions(decimal: false)
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: m?.label ?? keyName,
        hintText: m?.hint,
        helperText: m?.helper,
        helperStyle: TextStyle(
          color: context.reloopMuted,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _SlideEditor extends StatelessWidget {
  const _SlideEditor({
    required this.title,
    required this.controllers,
    required this.onDelete,
  });

  final String title;
  final Map<String, TextEditingController> controllers;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final imageText = controllers['image']?.text ?? '';
    final hasImage = imageText.isNotEmpty;
    return ReLoopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              IconButton(
                tooltip: 'Hapus $title',
                icon: const Icon(
                  ReLoopIcons.delete,
                  color: ReLoopColors.warning,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
          if (hasImage) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                imageText,
                height: 120,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 120,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: context.reloopBrandSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Gagal memuat gambar',
                    style: TextStyle(color: context.reloopMuted, fontSize: 11),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            decoration: const InputDecoration(labelText: 'Judul'),
            controller: controllers['title'],
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(labelText: 'Deskripsi'),
            controller: controllers['description'],
            maxLines: 2,
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Link (opsional)',
              hintText: '/campaigns',
            ),
            controller: controllers['href'],
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              labelText: 'URL Gambar (opsional)',
              hintText: 'https://...',
            ),
            controller: controllers['image'],
            keyboardType: TextInputType.url,
          ),
        ],
      ),
    );
  }
}

class _SecurityEventRow extends StatelessWidget {
  const _SecurityEventRow({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final type = (data['eventType'] ?? data['action'] ?? 'Aktivitas').toString();
    // Label from the API (lib/security-events.ts, shared with the web).
    final title = data['eventLabel']?.toString() ?? type;
    final machine = data['machine'] as Map<String, dynamic>?;
    final timestamp =
        data['occurredAt']?.toString() ?? data['createdAt']?.toString();
    final detail = [
      machine?['name']?.toString(),
      if (timestamp != null) formatRelativeIso(timestamp),
    ].whereType<String>().join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _icon(type),
            size: 20,
            // Red for vandalism, amber for the rest, as on the web.
            color: type == 'VANDALISM_DETECTED'
                ? ReLoopColors.danger
                : ReLoopColors.warning,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: context.reloopForeground,
                  ),
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: context.reloopMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static IconData _icon(String type) {
    switch (type) {
      case 'FRAUD_DETECTED':
        return ReLoopIcons.securityAlert;
      case 'SAFE_STATE_ENTERED':
        return ReLoopIcons.lock;
      default:
        return ReLoopIcons.warning;
    }
  }
}

/// Names for the audit entity filters, matching lib/audit-labels.ts on the
/// server (log rows carry their own entityLabel).
const _auditEntityLabels = {
  'Machine': 'Mesin',
  'DepositSession': 'Sesi setor',
  'OrganizationCollectorPartner': 'Kemitraan',
  'PickupRequest': 'Pickup',
  'Redemption': 'Pencairan',
  'Campaign': 'Campaign',
  'WasteType': 'Jenis sampah',
  'Trip': 'Trip',
};
