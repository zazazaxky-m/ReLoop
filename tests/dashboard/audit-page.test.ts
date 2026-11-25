import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it, vi } from 'vitest';
import SuperadminAuditPage from '@/app/dashboard/superadmin/audit/page';

vi.mock('@/lib/rbac', () => ({ requirePageUser: vi.fn(async () => ({ id: 's1', role: 'SUPERADMIN' })) }));
vi.mock('@/components/security/AuditChainVerifier', () => ({ AuditChainVerifier: () => null }));
vi.mock('@/lib/prisma', () => ({
  prisma: {
    auditLog: {
      findMany: vi.fn(async () => [
        { id: 'a1', action: 'CAMPAIGN_CREATE', entityType: 'Campaign', entityId: 'c1', actorId: null, createdAt: new Date('2026-11-25T10:00:00Z') },
        { id: 'a2', action: 'USER_LOGIN', entityType: 'User', entityId: 'u1', actorId: null, createdAt: new Date('2026-11-25T11:00:00Z') },
      ]),
      count: vi.fn(async () => 2),
    },
    user: { findMany: vi.fn(async () => []) },
  },
}));

describe('superadmin audit page', () => {
  it('labels actions and entities in Indonesian and keeps the raw code', async () => {
    const html = renderToStaticMarkup(await SuperadminAuditPage({ searchParams: Promise.resolve({}) }));

    expect(html).toContain('Campaign dibuat');
    expect(html).toContain('Login');
    expect(html).toContain('CAMPAIGN_CREATE'); // still searchable
    expect(html).toContain('Pengguna');
    // Filters show readable entity names.
    expect(html).toContain('Sesi setor');
    expect(html).not.toMatch(/>DepositSession</);
  });
});
