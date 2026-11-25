import type { Prisma } from "@prisma/client";
import { lockDepositItem, lockDepositSession, lockUser } from "../db-locks";
import { depositItemEarnKey, getWalletBalance } from "../ledger";
import { prisma } from "../prisma";
import { sendPushToUsersBestEffort } from "../notifications";
import { publishRealtime } from "../realtime";
import { CASE_ALREADY_PAID_OUT, openRewardReconciliationCase } from "../reward-credit";
import { markCommitReviewPending } from "../reward-funding";
import { isReviewFinal } from "./shared";

/**
 * Marks the session (then the item: DepositSession before DepositItem, the
 * global lock order) as under review after an anomaly.
 *
 * The item is only put in review while it is still undecided (PENDING or
 * REVIEW, no acceptance point yet); a decided item is never reopened, and an
 * existing reason (e.g. UNKNOWN_WASTE_TYPE) is never overwritten.
 */
export async function flagAnomaly(
  tx: Prisma.TransactionClient,
  sessionId: string,
  depositItemId: string | null | undefined,
  reason: string,
) {
  const session = await tx.depositSession.findUnique({
    where: { id: sessionId },
  });
  if (session && !["COMPLETED", "CANCELLED", "EXPIRED"].includes(session.status)) {
    await tx.depositSession.update({
      where: { id: sessionId },
      data: {
        status: ["ACTIVE", "PROCESSING_ITEM"].includes(session.status)
          ? "REVIEW"
          : session.status,
        anomalyCount: { increment: 1 },
      },
    });
  }
  if (depositItemId) {
    const item = await tx.depositItem.findUnique({
      where: { id: depositItemId },
      select: { status: true, acceptanceEventId: true, validationReasonCode: true },
    });
    const undecided = item && item.acceptanceEventId === null && (item.status === "PENDING" || item.status === "REVIEW");
    if (undecided) {
      await tx.depositItem.update({
        where: { id: depositItemId },
        data: { status: "REVIEW", ...(item.validationReasonCode === null ? { validationReasonCode: reason } : {}) },
      });
    }
  }
}

/** Business key of the case a fraud hold opens when the earning was already paid out or reserved. */
export function fraudHoldKey(depositItemId: string): string {
  return `fraud:${depositItemId}:hold:v1`;
}

export interface FraudHoldResult {
  sessionId: string;
  /** The item was already decided (REJECTED, or a reviewer's final decision): only the flag was recorded. */
  decided: boolean;
  /** Rupiah moved from AVAILABLE to PENDING by this hold. */
  heldAmount: number;
  /** Case opened instead of a hold that would have made the balance negative. */
  reconciliationCaseId: string | null;
}

/**
 * FRAUD_DETECTED / VANDALISM_DETECTED for one item (task M04).
 *
 * Locks the reward recipient User -> DepositSession -> DepositItem (learned
 * from the immutable relations) and re-reads the item's status, acceptance and
 * reason under those locks:
 *
 * - REJECTED (by the machine, the weight check or a reviewer) or a reviewer's
 *   final decision: only `externalFraudFlag` is recorded. The item is never
 *   reopened, so a fraud signal can never turn a refused deposit into a
 *   payable one.
 * - PENDING / ACCEPTED: back to REVIEW with the (machine-namespaced) fraud
 *   reason. REVIEW: stays in review and keeps its decisive reason (e.g.
 *   UNKNOWN_WASTE_TYPE, which still forces a reclassification on approval).
 * - For those, each AVAILABLE earning moves to PENDING only while the
 *   recipient's available balance (read under the User lock, reserves
 *   included) still covers it; otherwise it stays AVAILABLE and an OPEN
 *   reconciliation case `fraud:<itemId>:hold:v1` records it.
 */
export async function holdItemForFraud(
  tx: Prisma.TransactionClient,
  depositItemId: string,
  reason: string,
): Promise<FraudHoldResult | null> {
  const ref = await tx.depositItem.findUnique({
    where: { id: depositItemId },
    select: { sessionId: true, session: { select: { userId: true } } },
  });
  if (!ref) return null;
  const userId = ref.session.userId;
  await lockUser(tx, userId);
  await lockDepositSession(tx, ref.sessionId);
  await lockDepositItem(tx, depositItemId);

  const item = await tx.depositItem.findUnique({
    where: { id: depositItemId },
    select: { status: true, acceptanceEventId: true, validationReasonCode: true },
  });
  if (!item) return null;
  if (item.status === "REJECTED" || isReviewFinal(item)) {
    await tx.depositItem.update({ where: { id: depositItemId }, data: { externalFraudFlag: true } });
    return { sessionId: ref.sessionId, decided: true, heldAmount: 0, reconciliationCaseId: null };
  }

  await tx.depositItem.update({
    where: { id: depositItemId },
    data: {
      status: "REVIEW",
      externalFraudFlag: true,
      // An item already in review keeps its decisive reason.
      ...(item.status === "PENDING" || item.status === "ACCEPTED" ? { validationReasonCode: reason } : {}),
    },
  });

  let heldAmount = 0;
  let reconciliationCaseId: string | null = null;
  // B01: whatever happens to the ledger row, the item is under review again,
  // so its funding obligation must not be drawn by a payout until a reviewer
  // settles it (owner User lock held; no counter changes).
  await markCommitReviewPending(tx, depositItemEarnKey(depositItemId));
  const earnings = await tx.rewardLedger.findMany({
    where: { depositItemId, userId, entryType: "EARN", status: "AVAILABLE" },
    orderBy: { id: "asc" },
  });
  for (const earn of earnings) {
    const { available } = await getWalletBalance(userId, tx);
    if (available >= earn.amount) {
      // Only `status` changes: the ledger stays append-only.
      const { count } = await tx.rewardLedger.updateMany({
        where: { id: earn.id, status: "AVAILABLE" },
        data: { status: "PENDING" },
      });
      if (count !== 1) throw new Error("REWARD_LEDGER_CHANGED");
      heldAmount += earn.amount;
    } else {
      const opened = await openRewardReconciliationCase(tx, {
        businessKey: fraudHoldKey(depositItemId),
        userId,
        amount: earn.amount,
        entryType: "EARN",
        reasonCode: CASE_ALREADY_PAID_OUT,
        depositItemId,
        referenceType: "DepositItem",
        referenceId: depositItemId,
      });
      reconciliationCaseId = opened.id;
    }
  }
  return { sessionId: ref.sessionId, decided: false, heldAmount, reconciliationCaseId };
}

/** Best-effort fan-out to every ACTIVE admin of an organization. Used for
 * machine FULL/fraud alerts and user problem reports, which are operational signals the org's own
 * admins need to act on (superadmins already have the global security
 * dashboard). */
export async function notifyOrgAdmins(
  organizationId: string,
  params: { type: "MACHINE_FULL" | "MACHINE_FRAUD" | "MACHINE_PROBLEM_REPORTED"; title: string; body: string; data?: Record<string, unknown> },
) {
  try {
    const admins = await prisma.user.findMany({
      where: { organizationId, role: "ADMIN", status: "ACTIVE" },
      select: { id: true },
    });
    if (admins.length === 0) return;

    await prisma.notification.createMany({
      data: admins.map((admin) => ({
        userId: admin.id,
        type: params.type,
        title: params.title,
        body: params.body,
        dataJson: (params.data ?? undefined) as object | undefined,
      })),
    });

    void sendPushToUsersBestEffort(
      admins.map((admin) => admin.id),
      params.title,
      params.body,
      params.data,
    );
  } catch (err) {
    console.error("[machine-events] notifyOrgAdmins failed:", err);
  }
}

/**
 * R04: admin-only realtime `security-alert` for a FRAUD/VANDALISM event,
 * scoped to `organizationId`, which callers take from the machine's database
 * row (never from the machine payload). Fire-and-forget; run it only after
 * the event committed. Without an organization or machine code nothing is
 * published: an unscoped alert is never broadcast globally.
 */
export function publishSecurityAlert(input: {
  organizationId: string;
  machineCode: string | null | undefined;
  eventType: "FRAUD_DETECTED" | "VANDALISM_DETECTED";
  eventId: string;
  occurredAt?: string | null;
}) {
  if (!input.organizationId || !input.machineCode) return;
  const occurredMs = input.occurredAt ? Date.parse(input.occurredAt) : Number.NaN;
  void publishRealtime({
    topic: "security-alert",
    organizationId: input.organizationId,
    machineCode: input.machineCode,
    eventType: input.eventType,
    eventId: input.eventId,
    ...(Number.isFinite(occurredMs) ? { occurredAt: new Date(occurredMs).toISOString() } : {}),
  });
}
