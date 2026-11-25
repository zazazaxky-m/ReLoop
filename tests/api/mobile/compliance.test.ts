import { describe, expect, it, vi, beforeEach } from 'vitest';
import { GET } from '@/app/api/mobile/compliance/route';
import * as rbac from '@/lib/rbac';
import * as compliance from '@/lib/compliance';

vi.mock('@/lib/rbac', () => ({
  requireApiUser: vi.fn(),
  HttpError: class HttpError extends Error {
    constructor(public status: number, message: string) { super(message); }
  },
}));

vi.mock('@/lib/compliance', () => ({ getOrgCompliance: vi.fn() }));

const result = {
  summary: { totalTrips: 137, compliant: 127, needsReview: 3, nonCompliant: 5 },
  agents: [],
};

describe('/api/mobile/compliance GET', () => {
  beforeEach(() => vi.clearAllMocks());

  it('is ADMIN-only', async () => {
    vi.mocked(rbac.requireApiUser).mockRejectedValue(new (rbac as any).HttpError(403, 'Forbidden'));
    const res = await GET();
    expect(res.status).toBe(403);
    expect(rbac.requireApiUser).toHaveBeenCalledWith(['ADMIN']);
  });

  it("returns the admin's organization compliance", async () => {
    vi.mocked(rbac.requireApiUser).mockResolvedValue({ id: 'a1', role: 'ADMIN', organizationId: 'org1' } as any);
    vi.mocked(compliance.getOrgCompliance).mockResolvedValue(result as any);

    const res = await GET();
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual(result);
    expect(compliance.getOrgCompliance).toHaveBeenCalledWith('org1');
  });

  it('scopes an admin without an organization to nothing', async () => {
    vi.mocked(rbac.requireApiUser).mockResolvedValue({ id: 'a1', role: 'ADMIN', organizationId: null } as any);
    vi.mocked(compliance.getOrgCompliance).mockResolvedValue(result as any);

    await GET();
    expect(compliance.getOrgCompliance).toHaveBeenCalledWith('__none__');
  });
});
