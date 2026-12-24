import 'package:flutter/material.dart';

import '../../shared/format.dart';
import '../../shared/thousands_input_formatter.dart';
import '../../shared/widgets/adaptive_layout.dart';
import '../../theme/colors.dart';
import '../../theme/icons.dart';

const campaignTypes = ['MACHINE_DEPOSIT', 'TRASH_BAG', 'EVENT', 'SCHOOL_PROGRAM', 'TOURISM_PROGRAM'];
const campaignRewardModes = ['MONEY_REWARD', 'COMPLIANCE_ONLY'];
const campaignStatuses = ['DRAFT', 'ACTIVE', 'PAUSED', 'ENDED'];

String campaignTypeLabel(String type) => switch (type) {
      'MACHINE_DEPOSIT' => 'Deposit Mesin',
      'TRASH_BAG' => 'Trash Bag',
      'EVENT' => 'Event',
      'SCHOOL_PROGRAM' => 'Sekolah',
      'TOURISM_PROGRAM' => 'Wisata',
      _ => type,
    };

String campaignRewardModeLabel(String mode) => switch (mode) {
      'MONEY_REWARD' => 'Reward uang',
      'COMPLIANCE_ONLY' => 'Kepatuhan saja',
      _ => mode,
    };

String campaignStatusLabel(String status) => switch (status) {
      'DRAFT' => 'Draft',
      'ACTIVE' => 'Aktif',
      'PAUSED' => 'Dijeda',
      'ENDED' => 'Berakhir',
      _ => status,
    };

/// Create or edit a campaign on a full page (it has too many fields for a
/// dialog). Pops with the request body for POST/PATCH /api/campaigns, or
/// nothing when closed. Pass [initial] (a campaign from the list) to edit.
class CampaignFormScreen extends StatefulWidget {
  const CampaignFormScreen({super.key, this.initial});

  final Map<String, dynamic>? initial;

  @override
  State<CampaignFormScreen> createState() => _CampaignFormScreenState();
}

class _CampaignFormScreenState extends State<CampaignFormScreen> {
  late final _name = TextEditingController(text: widget.initial?['name'] as String? ?? '');
  late final _description = TextEditingController(text: widget.initial?['description'] as String? ?? '');
  late final _multiplier = TextEditingController(text: widget.initial?['rewardMultiplier']?.toString() ?? '');
  late final _budget = TextEditingController(text: _rupiahText(widget.initial?['rewardBudgetRupiah']));
  late final _sessionCap = TextEditingController(text: _rupiahText(widget.initial?['maxRewardPerSessionRupiah']));
  late final _domains = TextEditingController(
    text: ((widget.initial?['allowedEmailDomains'] as List?) ?? const []).join('\n'),
  );

  late String _type = widget.initial?['campaignType'] as String? ?? 'MACHINE_DEPOSIT';
  late String _rewardMode = widget.initial?['rewardMode'] as String? ?? 'MONEY_REWARD';
  late String _visibility = widget.initial?['visibility'] as String? ?? 'PUBLIC';
  late String _status = widget.initial?['status'] as String? ?? 'DRAFT';
  late DateTime? _startAt = _calendarDate(widget.initial?['startAt']);
  late DateTime? _endAt = _calendarDate(widget.initial?['endAt']);

  String? _nameError;
  String? _dateError;

  bool get _isEdit => widget.initial != null;
  bool get _isTourism => _type == 'TRASH_BAG' || _type == 'TOURISM_PROGRAM';

  @override
  void dispose() {
    for (final c in [_name, _description, _multiplier, _budget, _sessionCap, _domains]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _rupiahText(Object? value) => value is num ? formatThousands(value) : '';

  /// The web sends a date as UTC midnight (`new Date("2026-01-05")`), so the
  /// calendar date is the UTC date of the stored value.
  static DateTime? _calendarDate(Object? iso) {
    final parsed = iso is String ? DateTime.tryParse(iso)?.toUtc() : null;
    return parsed == null ? null : DateTime.utc(parsed.year, parsed.month, parsed.day);
  }

  static String _display(DateTime d) => '${d.day}/${d.month}/${d.year}';

  Future<void> _pickDate({required bool start}) async {
    // Otherwise the last text field gets focus (and the keyboard) back when
    // the picker closes.
    FocusScope.of(context).unfocus();
    final current = start ? _startAt : _endAt;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime(now.year, now.month, now.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return; // coverage:ignore-line
    setState(() {
      final date = DateTime.utc(picked.year, picked.month, picked.day);
      if (start) {
        _startAt = date;
      } else {
        _endAt = date;
      }
      _dateError = null;
    });
  }

  void _save() {
    final name = _name.text.trim();
    final nameError = name.length < 2 ? 'Nama minimal 2 karakter' : null;
    final dateError = _startAt != null && _endAt != null && _endAt!.isBefore(_startAt!)
        ? 'Tanggal selesai harus setelah tanggal mulai'
        : null;
    setState(() {
      _nameError = nameError;
      _dateError = dateError;
    });
    if (nameError != null || dateError != null) return;

    final description = _description.text.trim();
    Navigator.of(context).pop<Map<String, dynamic>>({
      'name': name,
      'description': description.isEmpty ? null : description,
      'campaignType': _type,
      'rewardMode': _rewardMode,
      'visibility': _visibility,
      'status': _status,
      'startAt': _startAt?.toIso8601String(),
      'endAt': _endAt?.toIso8601String(),
      'rewardMultiplier': double.tryParse(_multiplier.text.trim().replaceAll(',', '.')),
      'allowedEmailDomains': _visibility == 'PRIVATE'
          ? _domains.text.split('\n').map((d) => d.trim()).where((d) => d.isNotEmpty).toList()
          : <String>[],
      // Money caps only exist for money programs; leave them untouched otherwise.
      if (_rewardMode == 'MONEY_REWARD') ...{
        'rewardBudgetRupiah': parseThousands(_budget.text),
        'maxRewardPerSessionRupiah': parseThousands(_sessionCap.text),
      },
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Tutup',
          icon: const Icon(ReLoopIcons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(_isEdit ? 'Edit Campaign' : 'Campaign Baru'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Simpan')),
          const SizedBox(width: 8),
        ],
      ),
      body: PageListView(
        maxWidth: PageWidth.form,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _section('Info'),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'Nama', errorText: _nameError),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            maxLines: 3,
            minLines: 2,
            decoration: const InputDecoration(labelText: 'Deskripsi'),
          ),
          _section('Reward'),
          _dropdown('Tipe', _type, campaignTypes, campaignTypeLabel, (v) => _type = v),
          const SizedBox(height: 12),
          _dropdown(
            'Mode reward',
            _rewardMode,
            campaignRewardModes,
            campaignRewardModeLabel,
            (v) => _rewardMode = v,
            helper: _isTourism ? 'Kepatuhan saja = tanpa uang. Multiplier memengaruhi Rp/tas.' : null,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _multiplier,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Multiplier reward',
              hintText: 'cth: 1.5',
              helperText: _isTourism ? 'Trash bag: Rp2.000 × multiplier × skor compliance' : 'Setor mesin: 1.2 = +20%',
            ),
          ),
          if (_rewardMode == 'MONEY_REWARD') ...[
            const SizedBox(height: 12),
            _rupiahField(
              _budget,
              'Kuota reward program (Rp)',
              'Wajib sebelum program berhadiah diaktifkan. Setoran baru ditolak saat kuota habis.',
            ),
            const SizedBox(height: 12),
            _rupiahField(
              _sessionCap,
              'Batas reward per sesi (Rp)',
              'Dana sebesar ini direservasi setiap sesi setor dimulai. Wajib untuk program di mesin.',
            ),
          ],
          _section('Akses'),
          _dropdown('Visibilitas', _visibility, const ['PUBLIC', 'PRIVATE'],
              (v) => v == 'PRIVATE' ? 'Privat' : 'Publik', (v) => _visibility = v),
          if (_visibility == 'PRIVATE') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _domains,
              maxLines: 4,
              minLines: 2,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                labelText: 'Domain email yang diizinkan',
                hintText: '@sekolah.sch.id',
                helperText: 'Satu domain per baris',
              ),
            ),
          ],
          _section('Jadwal'),
          _dropdown('Status', _status, campaignStatuses, campaignStatusLabel, (v) => _status = v),
          const SizedBox(height: 12),
          _dateField('Mulai', _startAt, start: true),
          const SizedBox(height: 12),
          _dateField('Selesai', _endAt, start: false),
          if (_dateError != null) ...[
            const SizedBox(height: 6),
            Text(_dateError!, style: const TextStyle(color: ReLoopColors.danger, fontSize: 12)),
          ],
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: context.reloopForeground,
                fontWeight: FontWeight.w800,
              ),
        ),
      );

  Widget _dropdown(
    String label,
    String value,
    List<String> options,
    String Function(String) labelOf,
    void Function(String) onChanged, {
    String? helper,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: options.contains(value) ? value : options.first,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, helperText: helper, helperMaxLines: 2),
      items: [for (final o in options) DropdownMenuItem(value: o, child: Text(labelOf(o)))],
      onChanged: (v) => setState(() => onChanged(v ?? options.first)),
    );
  }

  Widget _rupiahField(TextEditingController controller, String label, String helper) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [ThousandsInputFormatter()],
      decoration: InputDecoration(
        labelText: label,
        prefixText: 'Rp ',
        hintText: 'kosongkan bila tanpa batas',
        helperText: helper,
        helperMaxLines: 2,
      ),
    );
  }

  Widget _dateField(String label, DateTime? value, {required bool start}) {
    return InkWell(
      onTap: () => _pickDate(start: start),
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: value == null
              ? const Icon(ReLoopIcons.calendar, size: 18)
              : IconButton(
                  tooltip: start ? 'Hapus tanggal mulai' : 'Hapus tanggal selesai',
                  icon: const Icon(ReLoopIcons.close, size: 18),
                  onPressed: () => setState(() {
                    if (start) {
                      _startAt = null;
                    } else {
                      _endAt = null;
                    }
                    _dateError = null;
                  }),
                ),
        ),
        child: Text(
          value == null ? 'Tidak ditentukan' : _display(value),
          style: TextStyle(color: value == null ? context.reloopMuted : context.reloopForeground),
        ),
      ),
    );
  }
}
