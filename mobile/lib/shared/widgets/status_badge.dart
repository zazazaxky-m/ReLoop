import 'package:flutter/material.dart';
import 'reloop_badge.dart';
import '../../theme/icons.dart';

class StatusBadge extends StatelessWidget {
  final String statusKey;

  const StatusBadge({super.key, required this.statusKey});

  static const _registry = <String, _StatusEntry>{
    'ONLINE': _StatusEntry('Online', BadgeTone.success, ReLoopIcons.online),
    'OFFLINE': _StatusEntry('Offline', BadgeTone.neutral, ReLoopIcons.power),
    'FULL': _StatusEntry('Penuh', BadgeTone.warning, ReLoopIcons.fillLevel),
    'MAINTENANCE': _StatusEntry('Maintenance', BadgeTone.info, ReLoopIcons.maintenance),
    'ERROR': _StatusEntry('Error', BadgeTone.danger, ReLoopIcons.warning),
    'ACTIVE': _StatusEntry('Aktif', BadgeTone.brand, ReLoopIcons.active),
    'PROCESSING_ITEM': _StatusEntry('Memproses', BadgeTone.info, ReLoopIcons.pending),
    'COMPLETED': _StatusEntry('Selesai', BadgeTone.success, ReLoopIcons.done),
    'REVIEW': _StatusEntry('Ditinjau', BadgeTone.warning, ReLoopIcons.warning),
    'CANCELLED': _StatusEntry('Dibatalkan', BadgeTone.neutral, ReLoopIcons.cancel),
    'EXPIRED': _StatusEntry('Kedaluwarsa', BadgeTone.neutral, ReLoopIcons.pending),
    'PENDING': _StatusEntry('Menunggu', BadgeTone.warning, ReLoopIcons.pending),
    'ACCEPTED': _StatusEntry('Diterima', BadgeTone.success, ReLoopIcons.done),
    'REJECTED': _StatusEntry('Ditolak', BadgeTone.danger, ReLoopIcons.cancel),
    'AVAILABLE': _StatusEntry('Tersedia', BadgeTone.success, ReLoopIcons.done),
    'REDEEMED': _StatusEntry('Dicairkan', BadgeTone.info, ReLoopIcons.info),
    'REVERSED': _StatusEntry('Dikoreksi', BadgeTone.neutral, ReLoopIcons.neutral),
    'REQUESTED': _StatusEntry('Diminta', BadgeTone.info, ReLoopIcons.pending),
    'APPROVED': _StatusEntry('Disetujui', BadgeTone.info, ReLoopIcons.done),
    'PROCESSING': _StatusEntry('Diproses', BadgeTone.info, ReLoopIcons.pending),
    'SUCCESS': _StatusEntry('Sukses', BadgeTone.success, ReLoopIcons.done),
    'FAILED': _StatusEntry('Gagal', BadgeTone.danger, ReLoopIcons.cancel),
    'ASSIGNED': _StatusEntry('Ditugaskan', BadgeTone.info, ReLoopIcons.user),
    'ON_THE_WAY': _StatusEntry('Dalam Perjalanan', BadgeTone.brand, ReLoopIcons.pickup),
    'ARRIVED': _StatusEntry('Tiba', BadgeTone.brand, ReLoopIcons.location),
    'COLLECTED': _StatusEntry('Diambil', BadgeTone.success, ReLoopIcons.done),
    'INVITED': _StatusEntry('Diundang', BadgeTone.info, ReLoopIcons.info),
    'PENDING_SUPERADMIN_APPROVAL': _StatusEntry('Menunggu Persetujuan', BadgeTone.warning, ReLoopIcons.pending),
    'SUSPENDED': _StatusEntry('Ditangguhkan', BadgeTone.warning, ReLoopIcons.warning),
    'REMOVED': _StatusEntry('Dihapus', BadgeTone.neutral, ReLoopIcons.cancel),
    'DRAFT': _StatusEntry('Draft', BadgeTone.neutral, ReLoopIcons.neutral),
    'PAUSED': _StatusEntry('Dijeda', BadgeTone.warning, ReLoopIcons.pending),
    'ENDED': _StatusEntry('Berakhir', BadgeTone.neutral, ReLoopIcons.neutral),
    'PICKUP_REQUESTED': _StatusEntry('Pickup Diminta', BadgeTone.info, ReLoopIcons.pickup),
    'PENDING_REWARD': _StatusEntry('Reward Menunggu', BadgeTone.warning, ReLoopIcons.pending),
    'RESERVED': _StatusEntry('Direservasi', BadgeTone.info, ReLoopIcons.reserved),
    'PAID': _StatusEntry('Dibayar', BadgeTone.success, ReLoopIcons.done),
    // Tourism compliance and trash bags (same labels as the web StatusBadge).
    'NOT_STARTED': _StatusEntry('Belum Mulai', BadgeTone.neutral, ReLoopIcons.neutral),
    'CHECKED_IN': _StatusEntry('Sudah Masuk', BadgeTone.info, ReLoopIcons.logIn),
    'COMPLIANT': _StatusEntry('Patuh', BadgeTone.success, ReLoopIcons.done),
    'NEEDS_REVIEW': _StatusEntry('Perlu Evaluasi', BadgeTone.warning, ReLoopIcons.warning),
    'NON_COMPLIANT': _StatusEntry('Tidak Patuh', BadgeTone.danger, ReLoopIcons.cancel),
    'CHECK_IN': _StatusEntry('Gerbang Masuk', BadgeTone.info, ReLoopIcons.logIn),
    'CHECK_OUT': _StatusEntry('Gerbang Pulang', BadgeTone.brand, ReLoopIcons.logOut),
    'BANK_SAMPAH_PICKUP': _StatusEntry('Pickup Bank Sampah', BadgeTone.success, ReLoopIcons.pickup),
    'GOOD': _StatusEntry('Baik', BadgeTone.success, ReLoopIcons.done),
    'PARTIAL': _StatusEntry('Sebagian', BadgeTone.warning, ReLoopIcons.warning),
    'POOR': _StatusEntry('Rusak', BadgeTone.danger, ReLoopIcons.cancel),
    'NOT_RETURNED': _StatusEntry('Tidak Dikembalikan', BadgeTone.neutral, ReLoopIcons.neutral),
    // Payout accounts, users and trips.
    'VERIFIED': _StatusEntry('Terverifikasi', BadgeTone.success, ReLoopIcons.verified),
    'UNVERIFIED': _StatusEntry('Belum Diverifikasi', BadgeTone.neutral, ReLoopIcons.neutral),
    'DISABLED': _StatusEntry('Nonaktif', BadgeTone.neutral, ReLoopIcons.blocked),
    'INACTIVE': _StatusEntry('Nonaktif', BadgeTone.neutral, ReLoopIcons.blocked),
    'PLANNED': _StatusEntry('Direncanakan', BadgeTone.info, ReLoopIcons.calendar),
  };

  /// The Indonesian label for a status key, for chips and filters that show a
  /// status without the badge.
  static String labelFor(String key) => _registry[key]?.label ?? _humanize(key);

  @override
  Widget build(BuildContext context) {
    final entry = _registry[statusKey] ??
        _StatusEntry(_humanize(statusKey), BadgeTone.neutral, ReLoopIcons.neutral);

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
