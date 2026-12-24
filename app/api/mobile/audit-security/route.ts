import { auditActionLabel, auditEntityLabel } from "@/lib/audit-labels";
import { prisma } from "@/lib/prisma";
import { handleApiError, jsonOk } from "@/lib/api";
import { requireApiUser } from "@/lib/rbac";
import { getSecurityEvents, getSecuritySummary, securityEventLabel } from "@/lib/security-events";
import { displayUsers } from "@/lib/display-user";

export async function GET(req: Request) {
  try {
    await requireApiUser(["SUPERADMIN"]);
    const url = new URL(req.url);
    const take = Math.min(
      Math.max(Number(url.searchParams.get("take") ?? 50), 1),
      200,
    );
    const machineId = url.searchParams.get("machineId") ?? undefined;

    const [auditLogs, securityEvents, securitySummary] = await Promise.all([
      prisma.auditLog.findMany({
        orderBy: { createdAt: "desc" },
        take,
      }),
      getSecurityEvents({ take, machineId }),
      getSecuritySummary(),
    ]);

    // Ambil data actor (nama & role) untuk audit logs yang punya actorId
    const actorIds = Array.from(
      new Set(
        auditLogs.map((l) => l.actorId).filter((x): x is string => Boolean(x)),
      ),
    );
    const actors = actorIds.length
      ? await prisma.user.findMany({
          where: { id: { in: actorIds } },
          select: { id: true, name: true, role: true },
        })
      : [];
    const decryptedActors = displayUsers(actors);
    const actorById = new Map(decryptedActors.map((a) => [a.id, a]));

    const enrichedLogs = auditLogs.map((l) => ({
      ...l,
      // BigInt is not JSON: the chain position (A05) is sent as a string.
      chainSequence: l.chainSequence == null ? null : l.chainSequence.toString(),
      actor: l.actorId ? actorById.get(l.actorId) ?? null : null,
      actionLabel: auditActionLabel(l.action),
      entityLabel: auditEntityLabel(l.entityType),
    }));

    return jsonOk({
      auditLogs: enrichedLogs,
      securityEvents: securityEvents.map((e) => ({ ...e, eventLabel: securityEventLabel(e.eventType) })),
      securitySummary,
    });
  } catch (error) {
    return handleApiError(error);
  }
}
