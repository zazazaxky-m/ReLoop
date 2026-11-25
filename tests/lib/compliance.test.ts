import { describe, expect, it, vi, beforeEach } from 'vitest';
import { getOrgCompliance } from '@/lib/compliance';
import { prisma } from '@/lib/prisma';

vi.mock('@/lib/prisma', () => ({
  prisma: {
    trip: { groupBy: vi.fn() },
    travelAgent: { findMany: vi.fn() },
  },
}));

describe('getOrgCompliance', () => {
  beforeEach(() => vi.clearAllMocks());

  it('counts every trip of the organization, not one page of them', async () => {
    vi.mocked(prisma.trip.groupBy)
      // per agent and status
      .mockResolvedValueOnce([
        { travelAgentId: 'a1', complianceStatus: 'COMPLIANT', _count: { id: 120 } },
        { travelAgentId: 'a1', complianceStatus: 'NON_COMPLIANT', _count: { id: 5 } },
        { travelAgentId: 'a2', complianceStatus: 'NEEDS_REVIEW', _count: { id: 3 } },
        { travelAgentId: null, complianceStatus: 'COMPLIANT', _count: { id: 7 } },
      ] as any)
      // per status
      .mockResolvedValueOnce([
        { complianceStatus: 'COMPLIANT', _count: { id: 127 } },
        { complianceStatus: 'NON_COMPLIANT', _count: { id: 5 } },
        { complianceStatus: 'NEEDS_REVIEW', _count: { id: 3 } },
        { complianceStatus: 'NOT_STARTED', _count: { id: 2 } },
      ] as any);
    vi.mocked(prisma.travelAgent.findMany).mockResolvedValue([
      { id: 'a1', name: 'Cahaya Tour', email: 'cahaya@travel.test' },
      { id: 'a2', name: 'Nusantara', email: 'nusantara@travel.test' },
      { id: 'a3', name: 'Baru', email: 'baru@travel.test' },
    ] as any);

    const result = await getOrgCompliance('org1');

    expect(result.summary).toEqual({ totalTrips: 137, compliant: 127, needsReview: 3, nonCompliant: 5 });
    expect(result.agents).toEqual([
      { id: 'a1', name: 'Cahaya Tour', email: 'cahaya@travel.test', tripCount: 125, compliantCount: 120, reviewCount: 0, nonCompliantCount: 5, rate: 96 },
      { id: 'a2', name: 'Nusantara', email: 'nusantara@travel.test', tripCount: 3, compliantCount: 0, reviewCount: 3, nonCompliantCount: 0, rate: 0 },
      { id: 'a3', name: 'Baru', email: 'baru@travel.test', tripCount: 0, compliantCount: 0, reviewCount: 0, nonCompliantCount: 0, rate: 0 },
    ]);
    expect(prisma.trip.groupBy).toHaveBeenCalledWith(
      expect.objectContaining({ where: { campaign: { organizationId: 'org1' } } }),
    );
    expect(prisma.travelAgent.findMany).toHaveBeenCalledWith(
      expect.objectContaining({ where: { organizations: { some: { organizationId: 'org1' } } } }),
    );
  });
});
