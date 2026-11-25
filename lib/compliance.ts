import { prisma } from "@/lib/prisma";

export interface AgentCompliance {
  id: string;
  name: string;
  email: string;
  tripCount: number;
  compliantCount: number;
  reviewCount: number;
  nonCompliantCount: number;
  /** Percentage of the agent's trips that are COMPLIANT, rounded. */
  rate: number;
}

export interface OrgCompliance {
  summary: { totalTrips: number; compliant: number; needsReview: number; nonCompliant: number };
  agents: AgentCompliance[];
}

/**
 * Tourism compliance of one organization, aggregated in the database so the
 * totals cover every trip (used by the web compliance page and
 * /api/mobile/compliance).
 */
export async function getOrgCompliance(organizationId: string): Promise<OrgCompliance> {
  const tripWhere = { campaign: { organizationId } };
  const [tripGroups, statusGroups, agents] = await Promise.all([
    prisma.trip.groupBy({
      by: ["travelAgentId", "complianceStatus"],
      where: tripWhere,
      _count: { id: true },
    }),
    prisma.trip.groupBy({
      by: ["complianceStatus"],
      where: tripWhere,
      _count: { id: true },
    }),
    prisma.travelAgent.findMany({
      where: { organizations: { some: { organizationId } } },
      orderBy: { name: "asc" },
      select: { id: true, name: true, email: true },
      take: 200,
    }),
  ]);

  const tripsByAgent = new Map<string, { total: number; compliant: number; review: number; nonCompliant: number }>();
  for (const group of tripGroups) {
    if (!group.travelAgentId) continue;
    const stats = tripsByAgent.get(group.travelAgentId) ?? { total: 0, compliant: 0, review: 0, nonCompliant: 0 };
    const count = group._count.id;
    stats.total += count;
    if (group.complianceStatus === "COMPLIANT") stats.compliant += count;
    else if (group.complianceStatus === "NEEDS_REVIEW") stats.review += count;
    else if (group.complianceStatus === "NON_COMPLIANT") stats.nonCompliant += count;
    tripsByAgent.set(group.travelAgentId, stats);
  }

  const countByStatus = new Map(statusGroups.map((g) => [g.complianceStatus, g._count.id]));
  return {
    summary: {
      totalTrips: statusGroups.reduce((sum, g) => sum + g._count.id, 0),
      compliant: countByStatus.get("COMPLIANT") ?? 0,
      needsReview: countByStatus.get("NEEDS_REVIEW") ?? 0,
      nonCompliant: countByStatus.get("NON_COMPLIANT") ?? 0,
    },
    agents: agents.map((agent) => {
      const stats = tripsByAgent.get(agent.id) ?? { total: 0, compliant: 0, review: 0, nonCompliant: 0 };
      return {
        id: agent.id,
        name: agent.name,
        email: agent.email,
        tripCount: stats.total,
        compliantCount: stats.compliant,
        reviewCount: stats.review,
        nonCompliantCount: stats.nonCompliant,
        rate: stats.total ? Math.round((stats.compliant / stats.total) * 100) : 0,
      };
    }),
  };
}
