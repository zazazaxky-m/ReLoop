import { describe, expect, it, vi, beforeEach } from 'vitest';
import { GET } from '@/app/api/mobile/campaigns/route';
import { prisma } from '@/lib/prisma';
import * as rbac from '@/lib/rbac';

vi.mock('@/lib/prisma', () => ({
  prisma: { campaign: { findMany: vi.fn() } },
}));

vi.mock('@/lib/rbac', () => ({
  requireApiUser: vi.fn(),
  HttpError: class HttpError extends Error {
    constructor(public status: number, message: string) { super(message); }
  },
}));

const base = {
  status: 'ACTIVE',
  startAt: null,
  endAt: null,
  organization: { name: 'Org' },
};

describe('/api/mobile/campaigns GET', () => {
  beforeEach(() => vi.clearAllMocks());

  it('requires a signed-in user', async () => {
    vi.mocked(rbac.requireApiUser).mockRejectedValue(new (rbac as any).HttpError(401, 'Unauthorized'));
    const res = await GET();
    expect(res.status).toBe(401);
  });

  it('returns public campaigns and the private ones the user\'s email domain allows', async () => {
    vi.mocked(rbac.requireApiUser).mockResolvedValue({ id: 'u1', role: 'USER', email: 'siti@sman1.sch.id' } as any);
    vi.mocked(prisma.campaign.findMany).mockResolvedValue([
      { ...base, id: 'pub', visibility: 'PUBLIC', allowedEmailDomainsJson: null },
      { ...base, id: 'school', visibility: 'PRIVATE', allowedEmailDomainsJson: ['@sman1.sch.id'] },
      { ...base, id: 'other', visibility: 'PRIVATE', allowedEmailDomainsJson: ['@corp.example'] },
    ] as any);

    const res = await GET();
    expect(res.status).toBe(200);
    const data = await res.json();

    expect(data.campaigns.map((c: { id: string }) => c.id)).toEqual(['pub', 'school']);
    expect(data.campaigns[1].allowedEmailDomains).toEqual(['@sman1.sch.id']);
    expect(prisma.campaign.findMany).toHaveBeenCalledWith(
      expect.objectContaining({ where: { status: 'ACTIVE' } }),
    );
  });

  it('leaves out campaigns that have ended or not started', async () => {
    vi.mocked(rbac.requireApiUser).mockResolvedValue({ id: 'u1', role: 'USER', email: 'a@b.id' } as any);
    const day = 24 * 60 * 60 * 1000;
    vi.mocked(prisma.campaign.findMany).mockResolvedValue([
      { ...base, id: 'ended', visibility: 'PUBLIC', endAt: new Date(Date.now() - day) },
      { ...base, id: 'later', visibility: 'PUBLIC', startAt: new Date(Date.now() + day) },
    ] as any);

    const data = await (await GET()).json();
    expect(data.campaigns).toEqual([]);
  });
});
