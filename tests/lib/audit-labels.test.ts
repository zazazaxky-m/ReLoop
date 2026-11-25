import { describe, expect, it } from "vitest";
import { auditActionLabel, auditEntityLabel } from "@/lib/audit-labels";

// Every action code the backend writes (logAudit calls in app/ and lib/,
// including the ones built from a verb, e.g. `PICKUP_${action}`).
const ACTIONS = [
  "ACCOUNT_DELETION_REQUESTED",
  "BIOMETRIC_VERIFY_FAILED",
  "CAMPAIGN_CREATE",
  "CAMPAIGN_DELETE",
  "CAMPAIGN_END",
  "CAMPAIGN_UPDATE",
  "CONFIG_UPDATE",
  "CONSENT_GIVEN",
  "CONSENT_WITHDRAWN",
  "DATA_DELETION_REQUESTED",
  "DATA_ERASURE",
  "DATA_ERASURE_COMPLETED",
  "DATA_ERASURE_HELD",
  "DATA_ERASURE_VERIFIED",
  "DEPOSIT_REVIEW_APPROVED",
  "DEPOSIT_REVIEW_REJECTED",
  "DEPOSIT_SESSION_CANCEL",
  "DEPOSIT_SESSION_CLOSE_WATERMARK",
  "DEPOSIT_SESSION_EXPIRE",
  "DEPOSIT_SESSION_FINISH",
  "DEPOSIT_SESSION_START",
  "EMAIL_VERIFIED",
  "HERO_IMAGE_UPLOAD",
  "LOGIN_FAILED",
  "MACHINE_CREATE",
  "MACHINE_DELETE",
  "MACHINE_MEDIA_DELETE",
  "MACHINE_MEDIA_UPDATE",
  "MACHINE_MEDIA_UPLOAD",
  "MACHINE_PROBLEM_REPORTED",
  "MACHINE_ROTATE_SECRET",
  "MACHINE_UPDATE",
  "MANUAL_VALIDATION",
  "MFA_CHALLENGE_ISSUED",
  "MFA_DISABLED",
  "MFA_DISABLE_FAILED",
  "MFA_ENABLED",
  "MFA_ENABLE_FAILED",
  "MFA_REPLACED",
  "MFA_SETUP_CANCELLED",
  "MFA_SETUP_PROOF_FAILED",
  "MFA_SETUP_STARTED",
  "MFA_VERIFY_FAILED",
  "MFA_VERIFY_SUCCESS",
  "ORGANIZATION_CREATE",
  "ORGANIZATION_UPDATE",
  "PARTNERSHIP_ACCEPT",
  "PARTNERSHIP_APPROVE",
  "PARTNERSHIP_DECLINE",
  "PARTNERSHIP_INVITE",
  "PARTNERSHIP_REACTIVATE",
  "PARTNERSHIP_REJECT",
  "PARTNERSHIP_REMOVE",
  "PARTNERSHIP_REQUEST",
  "PARTNERSHIP_SET_AREA",
  "PARTNERSHIP_SUSPEND",
  "PASSWORD_RESET",
  "PASSWORD_RESET_REQUEST",
  "PAYOUT_ACCOUNT_CREATE",
  "PAYOUT_ACCOUNT_DISABLE",
  "PAYOUT_ACCOUNT_UPDATE",
  "PICKUP_ARRIVE",
  "PICKUP_ASSIGN",
  "PICKUP_CANCEL",
  "PICKUP_COLLECT",
  "PICKUP_COMPLETE",
  "PICKUP_CREATE",
  "PICKUP_ESCALATE",
  "PICKUP_FAIL",
  "PICKUP_ITEM_RECORD",
  "PICKUP_START",
  "REDEMPTION_APPROVE",
  "REDEMPTION_CANCEL",
  "REDEMPTION_FAIL",
  "REDEMPTION_FLAG_RECONCILIATION",
  "REDEMPTION_PROCESS",
  "REDEMPTION_PROOF_UPLOAD",
  "REDEMPTION_REQUEST",
  "REDEMPTION_SUCCESS",
  "REGION_CREATE",
  "REGION_DELETE",
  "REGION_UPDATE",
  "REWARD_CASE_RESOLVED",
  "REWARD_FUNDING_CORRECTION",
  "REWARD_FUNDING_TOPUP",
  "REWARD_RATE_ACTIVATE",
  "REWARD_RATE_CREATE",
  "REWARD_RATE_DEACTIVATE",
  "REWARD_RESERVATION_RELEASE",
  "RVM_REMOTE_COMMAND_CREATED",
  "TRASH_BAG_ASSIGN",
  "TRASH_BAG_CORRECTION",
  "TRASH_BAG_SCAN_UPDATE",
  "TRAVEL_AGENT_INVITE",
  "TRAVEL_AGENT_INVITE_ACCEPTED",
  "TRAVEL_AGENT_INVITE_RESEND",
  "TRAVEL_AGENT_STATUS",
  "TRIP_CREATE",
  "TRIP_STATUS",
  "USER_CREATE",
  "USER_LOGIN",
  "USER_REGISTER",
  "USER_UPDATE",
  "WASTE_TYPE_CREATE",
  "WASTE_TYPE_DEACTIVATE",
  "WASTE_TYPE_DELETE",
  "WASTE_TYPE_UPDATE",
];

describe("auditActionLabel", () => {
  it.each(ACTIONS)("%s has an Indonesian label", (code) => {
    const label = auditActionLabel(code);
    expect(label).not.toContain("_");
    expect(label).not.toBe(code);
    expect(label.length).toBeGreaterThan(2);
  });

  it.each([
    ["USER_LOGIN", "Login"],
    ["CAMPAIGN_CREATE", "Campaign dibuat"],
    ["WASTE_TYPE_DELETE", "Jenis sampah dihapus"],
    ["REDEMPTION_FAIL", "Pencairan gagal"],
    ["PARTNERSHIP_APPROVE", "Kemitraan disetujui"],
    ["PICKUP_ARRIVE", "Pickup: pengepul tiba"],
    ["MACHINE_PROBLEM_REPORTED", "Laporan masalah mesin"],
    ["MFA_VERIFY_FAILED", "Kode MFA salah"],
  ])("%s -> %s", (code, label) => {
    expect(auditActionLabel(code)).toBe(label);
  });

  it("falls back to a readable form for a code it does not know", () => {
    expect(auditActionLabel("SOMETHING_NEW_HAPPENED")).toBe("Something new happened");
  });
});

describe("auditEntityLabel", () => {
  it.each([
    ["DepositSession", "Sesi setor"],
    ["OrganizationCollectorPartner", "Kemitraan"],
    ["PayoutAccount", "Rekening pencairan"],
    ["User", "Pengguna"],
  ])("%s -> %s", (type, label) => {
    expect(auditEntityLabel(type)).toBe(label);
  });

  it("keeps an unknown type as is", () => {
    expect(auditEntityLabel("NewModel")).toBe("NewModel");
  });
});
