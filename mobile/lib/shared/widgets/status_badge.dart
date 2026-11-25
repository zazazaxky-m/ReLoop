import 'package:flutter/material.dart';
import 'reloop_badge.dart';

class StatusBadge extends StatelessWidget {
  final String statusKey;

  const StatusBadge({super.key, required this.statusKey});

  static const _registry = <String, _StatusEntry>{
    'ONLINE': _StatusEntry('Online', BadgeTone.success, Icons.signal_cellular_alt),
    'OFFLINE': _StatusEntry('Offline', BadgeTone.neutral, Icons.power_settings_new),
    'FULL': _StatusEntry('Penuh', BadgeTone.warning, Icons.inventory_2),
    'MAINTENANCE': _StatusEntry('Maintenance', BadgeTone.info, Icons.build),
    'ERROR': _StatusEntry('Error', BadgeTone.danger, Icons.warning_amber_rounded),
    'ACTIVE': _StatusEntry('Aktif', BadgeTone.brand, Icons.bolt),
    'PROCESSING_ITEM': _StatusEntry('Memproses', BadgeTone.info, Icons.schedule),
    'COMPLETED': _StatusEntry('Selesai', BadgeTone.success, Icons.check_circle),
    'REVIEW': _StatusEntry('Ditinjau', BadgeTone.warning, Icons.warning_amber_rounded),
    'CANCELLED': _StatusEntry('Dibatalkan', BadgeTone.neutral, Icons.cancel),
    'EXPIRED': _StatusEntry('Kedaluwarsa', BadgeTone.neutral, Icons.schedule),
    'PENDING': _StatusEntry('Pending', BadgeTone.warning, Icons.schedule),
    'ACCEPTED': _StatusEntry('Diterima', BadgeTone.success, Icons.check_circle),
    'REJECTED': _StatusEntry('Ditolak', BadgeTone.danger, Icons.cancel),
    'AVAILABLE': _StatusEntry('Tersedia', BadgeTone.success, Icons.check_circle),
    'REDEEMED': _StatusEntry('Dicairkan', BadgeTone.info, Icons.info),
    'REVERSED': _StatusEntry('Dikoreksi', BadgeTone.neutral, Icons.fiber_manual_record),
    'REQUESTED': _StatusEntry('Diminta', BadgeTone.info, Icons.schedule),
    'APPROVED': _StatusEntry('Disetujui', BadgeTone.info, Icons.check_circle),
    'PROCESSING': _StatusEntry('Diproses', BadgeTone.info, Icons.schedule),
    'SUCCESS': _StatusEntry('Sukses', BadgeTone.success, Icons.check_circle),
    'FAILED': _StatusEntry('Gagal', BadgeTone.danger, Icons.cancel),
    'ASSIGNED': _StatusEntry('Ditugaskan', BadgeTone.info, Icons.person),
    'ON_THE_WAY': _StatusEntry('Dalam Perjalanan', BadgeTone.brand, Icons.local_shipping),
    'ARRIVED': _StatusEntry('Tiba', BadgeTone.brand, Icons.location_on),
    'COLLECTED': _StatusEntry('Diambil', BadgeTone.success, Icons.check_circle),
    'INVITED': _StatusEntry('Diundang', BadgeTone.info, Icons.info),
    'PENDING_SUPERADMIN_APPROVAL': _StatusEntry('Menunggu Approval', BadgeTone.warning, Icons.schedule),
    'SUSPENDED': _StatusEntry('Ditangguhkan', BadgeTone.warning, Icons.warning_amber_rounded),
    'REMOVED': _StatusEntry('Dihapus', BadgeTone.neutral, Icons.cancel),
    'DRAFT': _StatusEntry('Draft', BadgeTone.neutral, Icons.fiber_manual_record),
    'PAUSED': _StatusEntry('Dijeda', BadgeTone.warning, Icons.schedule),
    'ENDED': _StatusEntry('Berakhir', BadgeTone.neutral, Icons.fiber_manual_record),
    'PICKUP_REQUESTED': _StatusEntry('Pickup Diminta', BadgeTone.info, Icons.local_shipping),
    'PENDING_REWARD': _StatusEntry('Reward Pending', BadgeTone.warning, Icons.schedule),
    'RESERVED': _StatusEntry('Direservasi', BadgeTone.info, Icons.bookmark),
    'PAID': _StatusEntry('Dibayar', BadgeTone.success, Icons.check_circle),
    // Tourism compliance and trash bags (same labels as the web StatusBadge).
    'NOT_STARTED': _StatusEntry('Belum Mulai', BadgeTone.neutral, Icons.fiber_manual_record),
    'CHECKED_IN': _StatusEntry('Sudah Masuk', BadgeTone.info, Icons.login),
    'COMPLIANT': _StatusEntry('Patuh', BadgeTone.success, Icons.check_circle),
    'NEEDS_REVIEW': _StatusEntry('Perlu Evaluasi', BadgeTone.warning, Icons.rule),
    'NON_COMPLIANT': _StatusEntry('Tidak Patuh', BadgeTone.danger, Icons.cancel),
    'CHECK_IN': _StatusEntry('Gerbang Masuk', BadgeTone.info, Icons.login),
    'CHECK_OUT': _StatusEntry('Gerbang Pulang', BadgeTone.brand, Icons.logout),
    'BANK_SAMPAH_PICKUP': _StatusEntry('Pickup Bank Sampah', BadgeTone.success, Icons.local_shipping),
    'GOOD': _StatusEntry('Baik', BadgeTone.success, Icons.check_circle),
    'PARTIAL': _StatusEntry('Sebagian', BadgeTone.warning, Icons.warning_amber_rounded),
    'POOR': _StatusEntry('Rusak', BadgeTone.danger, Icons.cancel),
    'NOT_RETURNED': _StatusEntry('Tidak Dikembalikan', BadgeTone.neutral, Icons.fiber_manual_record),
    // Payout accounts, users and trips.
    'VERIFIED': _StatusEntry('Terverifikasi', BadgeTone.success, Icons.verified),
    'UNVERIFIED': _StatusEntry('Belum Diverifikasi', BadgeTone.neutral, Icons.fiber_manual_record),
    'DISABLED': _StatusEntry('Nonaktif', BadgeTone.neutral, Icons.block),
    'INACTIVE': _StatusEntry('Nonaktif', BadgeTone.neutral, Icons.block),
    'PLANNED': _StatusEntry('Direncanakan', BadgeTone.info, Icons.event),
  };

  /// The Indonesian label for a status key, for chips and filters that show a
  /// status without the badge.
  static String labelFor(String key) => _registry[key]?.label ?? _humanize(key);

  @override
  Widget build(BuildContext context) {
    final entry = _registry[statusKey] ??
        _StatusEntry(_humanize(statusKey), BadgeTone.neutral, Icons.fiber_manual_record);

    return ReLoopBadge(
      label: entry.label,
      tone: entry.tone,
      icon: entry.icon,
    );
  }

  static String _humanize(String key) {
    return key
        .replaceAll('_', ' ')
        .split(' ')
        .map((w) => w.isEmpty ? '' : '${w[0]}${w.substring(1).toLowerCase()}')
        .join(' ');
  }
}

class _StatusEntry {
  final String label;
  final BadgeTone tone;
  final IconData icon;
  const _StatusEntry(this.label, this.tone, this.icon);
}
