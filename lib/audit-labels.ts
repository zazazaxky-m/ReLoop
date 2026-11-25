/**
 * Indonesian labels for audit log action codes and entity types, shown by the
 * web audit page and sent to the mobile app (/api/mobile/audit-security) so
 * both say the same thing. The raw code stays visible next to the label.
 *
 * Most codes are SUBJECT_VERB (CAMPAIGN_CREATE) and are labelled from the two
 * tables below; codes that do not fit that shape are listed in OVERRIDES.
 */

const OVERRIDES: Record<string, string> = {
  USER_LOGIN: "Login",
  USER_REGISTER: "Pendaftaran akun",
  LOGIN_FAILED: "Login gagal",
  PASSWORD_RESET: "Password direset",
  PASSWORD_RESET_REQUEST: "Permintaan reset password",
  EMAIL_VERIFIED: "Email terverifikasi",
  BIOMETRIC_VERIFY_FAILED: "Verifikasi biometrik gagal",

  MFA_ENABLED: "MFA diaktifkan",
  MFA_DISABLED: "MFA dinonaktifkan",
  MFA_REPLACED: "Perangkat MFA diganti",
  MFA_SETUP_STARTED: "Setup MFA dimulai",
  MFA_SETUP_CANCELLED: "Setup MFA dibatalkan",
  MFA_SETUP_PROOF_FAILED: "Verifikasi setup MFA gagal",
  MFA_ENABLE_FAILED: "Aktivasi MFA gagal",
  MFA_DISABLE_FAILED: "Penonaktifan MFA gagal",
  MFA_CHALLENGE_ISSUED: "Kode MFA diminta",
  MFA_VERIFY_SUCCESS: "Login MFA berhasil",
  MFA_VERIFY_FAILED: "Kode MFA salah",

  CONSENT_GIVEN: "Persetujuan diberikan",
  CONSENT_WITHDRAWN: "Persetujuan dicabut",
  ACCOUNT_DELETION_REQUESTED: "Permintaan hapus akun",
  DATA_DELETION_REQUESTED: "Permintaan hapus data",
  DATA_ERASURE: "Penghapusan data",
  DATA_ERASURE_COMPLETED: "Penghapusan data selesai",
  DATA_ERASURE_HELD: "Penghapusan data ditahan",
  DATA_ERASURE_VERIFIED: "Penghapusan data terverifikasi",

  CONFIG_UPDATE: "Konfigurasi diubah",
  HERO_IMAGE_UPLOAD: "Gambar hero diunggah",
  MANUAL_VALIDATION: "Validasi manual",
  MACHINE_PROBLEM_REPORTED: "Laporan masalah mesin",
  MACHINE_ROTATE_SECRET: "Secret mesin dirotasi",
  RVM_REMOTE_COMMAND_CREATED: "Perintah jarak jauh dikirim",
  DEPOSIT_SESSION_CLOSE_WATERMARK: "Sinkronisasi sesi setor ditutup",
  DEPOSIT_REVIEW_APPROVED: "Setoran disetujui",
  DEPOSIT_REVIEW_REJECTED: "Setoran ditolak",

  PARTNERSHIP_SET_AREA: "Area kemitraan diatur",
  REDEMPTION_FLAG_RECONCILIATION: "Pencairan ditandai untuk rekonsiliasi",
  REDEMPTION_PROOF_UPLOAD: "Bukti transfer diunggah",
  REWARD_CASE_RESOLVED: "Kasus reward diselesaikan",
  REWARD_RESERVATION_RELEASE: "Reservasi reward dilepas",
  REWARD_FUNDING_TOPUP: "Dana reward ditambah",
  REWARD_FUNDING_CORRECTION: "Koreksi dana reward",

  TRASH_BAG_CORRECTION: "Koreksi trash bag",
  TRASH_BAG_SCAN_UPDATE: "Scan trash bag",
  TRAVEL_AGENT_INVITE_ACCEPTED: "Undangan travel agent diterima",
  TRAVEL_AGENT_STATUS: "Status travel agent diubah",
  TRIP_STATUS: "Status trip diubah",

  PICKUP_ITEM_RECORD: "Item pickup dicatat",
  PICKUP_START: "Pickup: pengepul berangkat",
  PICKUP_ARRIVE: "Pickup: pengepul tiba",
  PICKUP_COLLECT: "Pickup: sampah diambil",
};

/** Subjects, longest first so MACHINE_MEDIA wins over MACHINE. */
const SUBJECTS: [string, string][] = [
  ["TRAVEL_AGENT_INVITE", "Undangan travel agent"],
  ["TRAVEL_AGENT", "Travel agent"],
  ["PAYOUT_ACCOUNT", "Rekening pencairan"],
  ["MACHINE_MEDIA", "Media mesin"],
  ["DEPOSIT_SESSION", "Sesi setor"],
  ["REWARD_RATE", "Tarif reward"],
  ["WASTE_TYPE", "Jenis sampah"],
  ["ORGANIZATION", "Organisasi"],
  ["PARTNERSHIP", "Kemitraan"],
  ["REDEMPTION", "Pencairan"],
  ["TRASH_BAG", "Trash bag"],
  ["CAMPAIGN", "Campaign"],
  ["MACHINE", "Mesin"],
  ["PICKUP", "Pickup"],
  ["REGION", "Wilayah"],
  ["TRIP", "Trip"],
  ["USER", "Pengguna"],
];

const VERBS: Record<string, string> = {
  CREATE: "dibuat",
  UPDATE: "diubah",
  DELETE: "dihapus",
  REMOVE: "dihapus",
  ACTIVATE: "diaktifkan",
  DEACTIVATE: "dinonaktifkan",
  REACTIVATE: "diaktifkan kembali",
  SUSPEND: "ditangguhkan",
  APPROVE: "disetujui",
  REJECT: "ditolak",
  ACCEPT: "diterima",
  DECLINE: "ditolak",
  REQUEST: "diajukan",
  INVITE: "diundang",
  RESEND: "dikirim ulang",
  ASSIGN: "ditugaskan",
  ESCALATE: "dieskalasi",
  PROCESS: "diproses",
  SUCCESS: "berhasil",
  FAIL: "gagal",
  CANCEL: "dibatalkan",
  COMPLETE: "selesai",
  FINISH: "selesai",
  START: "dimulai",
  EXPIRE: "kedaluwarsa",
  END: "diakhiri",
  UPLOAD: "diunggah",
};

function humanize(code: string): string {
  const words = code.toLowerCase().split("_").filter(Boolean).join(" ");
  return words.charAt(0).toUpperCase() + words.slice(1);
}

export function auditActionLabel(code: string): string {
  const override = OVERRIDES[code];
  if (override) return override;
  for (const [subject, label] of SUBJECTS) {
    if (!code.startsWith(`${subject}_`)) continue;
    const verb = VERBS[code.slice(subject.length + 1)];
    if (verb) return `${label} ${verb}`;
  }
  return humanize(code);
}

const ENTITIES: Record<string, string> = {
  Campaign: "Campaign",
  ConsentRecord: "Persetujuan",
  DeletionRequest: "Permintaan penghapusan",
  DepositItem: "Item setoran",
  DepositSession: "Sesi setor",
  FundingEntry: "Pendanaan reward",
  Machine: "Mesin",
  MachineMedia: "Media mesin",
  MachineRemoteCommand: "Perintah mesin",
  ManualValidation: "Validasi manual",
  Organization: "Organisasi",
  OrganizationCollectorPartner: "Kemitraan",
  PayoutAccount: "Rekening pencairan",
  PickupItem: "Item pickup",
  PickupRequest: "Pickup",
  Redemption: "Pencairan",
  Region: "Wilayah",
  RewardBudgetReservation: "Reservasi reward",
  RewardRate: "Tarif reward",
  RewardReconciliationCase: "Kasus rekonsiliasi",
  SystemConfig: "Konfigurasi",
  TrashBagAssignment: "Trash bag",
  TravelAgent: "Travel agent",
  TravelAgentInvite: "Undangan travel agent",
  TravelAgentOrganization: "Travel agent organisasi",
  Trip: "Trip",
  User: "Pengguna",
  WasteType: "Jenis sampah",
};

export function auditEntityLabel(type: string): string {
  return ENTITIES[type] ?? type;
}
