import { describe, expect, it, vi, beforeEach } from 'vitest';
import { POST } from '@/app/api/machines/[id]/report/route';
import { prisma } from '@/lib/prisma';
import * as rbac from '@/lib/rbac';
import * as rateLimit from '@/lib/rate-limit';
import * as audit from '@/lib/audit';
import * as fraud from '@/lib/machine-events/fraud';

vi.mock('@/lib/prisma', () => ({
  prisma: { machine: { findFirst: vi.fn() } },
}));

vi.mock('@/lib/rbac', () => ({
  requireApiUser: vi.fn(),
  HttpError: class HttpError extends Error {
    constructor(public status: number, message: string) { super(message); }
  },
}));

vi.mock('@/lib/rate-limit', () => ({ checkRateLimit: vi.fn() }));
vi.mock('@/lib/audit', () => ({ logAudit: vi.fn() }));
vi.mock('@/lib/machine-events/fraud', () => ({ notifyOrgAdmins: vi.fn() }));

const params = (id: string) => ({ params: Promise.resolve({ id }) });
const req = (body: unknown) =>
  new Request('http://localhost/api/machines/RLP-001/report', {
    method: 'POST',
    body: JSON.stringify(body),
  });

const machine = { id: 'm1', machineCode: 'RLP-001', name: 'Mesin Pantai', organizationId: 'org1' };

describe('/api/machines/[id]/report POST', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(rbac.requireApiUser).mockResolvedValue({ id: 'u1', role: 'USER' } as any);
    vi.mocked(rateLimit.checkRateLimit).mockResolvedValue({ allowed: true } as any);
    vi.mocked(prisma.machine.findFirst).mockResolvedValue(machine as any);
  });

  it('requires a signed-in user', async () => {
    vi.mocked(rbac.requireApiUser).mockRejectedValue(new (rbac as any).HttpError(401, 'Unauthorized'));
    const res = await POST(req({ issueType: 'RUSAK' }), params('RLP-001'));
    expect(res.status).toBe(401);
    expect(fraud.notifyOrgAdmins).not.toHaveBeenCalled();
  });

  it('rejects an unknown issue type', async () => {
    const res = await POST(req({ issueType: 'MELEDAK' }), params('RLP-001'));
    expect(res.status).toBe(422);
    expect(fraud.notifyOrgAdmins).not.toHaveBeenCalled();
  });

  it('returns 404 for an unknown machine', async () => {
    vi.mocked(prisma.machine.findFirst).mockResolvedValue(null);
    const res = await POST(req({ issueType: 'RUSAK' }), params('NOPE'));
    expect(res.status).toBe(404);
  });

  it('returns 429 when the reporter hits the rate limit', async () => {
    vi.mocked(rateLimit.checkRateLimit).mockResolvedValue({ allowed: false } as any);
    const res = await POST(req({ issueType: 'RUSAK' }), params('RLP-001'));
    expect(res.status).toBe(429);
    expect(fraud.notifyOrgAdmins).not.toHaveBeenCalled();
  });

  it('returns 503 when the rate limiter is unavailable', async () => {
    vi.mocked(rateLimit.checkRateLimit).mockResolvedValue({ allowed: false, unavailable: true } as any);
    const res = await POST(req({ issueType: 'RUSAK' }), params('RLP-001'));
    expect(res.status).toBe(503);
  });

  it('finds the machine by code or id, notifies its org admins and audits the report', async () => {
    const res = await POST(
      req({ issueType: 'RUSAK', description: '  Layar mati sejak pagi  ' }),
      params('RLP-001'),
    );

    expect(res.status).toBe(201);
    expect(prisma.machine.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { OR: [{ machineCode: 'RLP-001' }, { id: 'RLP-001' }] },
      }),
    );
    expect(rateLimit.checkRateLimit).toHaveBeenCalledWith('machine-report:u1', expect.any(Number), expect.any(Number));
    expect(fraud.notifyOrgAdmins).toHaveBeenCalledWith('org1', {
      type: 'MACHINE_PROBLEM_REPORTED',
      title: 'Laporan masalah: Mesin Pantai',
      body: 'Mesin rusak: Layar mati sejak pagi',
      data: { machineId: 'm1', machineCode: 'RLP-001', issueType: 'RUSAK' },
    });
    expect(audit.logAudit).toHaveBeenCalledWith({
      actorId: 'u1',
      action: 'MACHINE_PROBLEM_REPORTED',
      entityType: 'Machine',
      entityId: 'm1',
      metadata: { issueType: 'RUSAK', description: 'Layar mati sejak pagi' },
    });
  });

  it('uses just the issue label when there is no description', async () => {
    const res = await POST(req({ issueType: 'PENUH' }), params('m1'));
    expect(res.status).toBe(201);
    expect(fraud.notifyOrgAdmins).toHaveBeenCalledWith(
      'org1',
      expect.objectContaining({ body: 'Penuh/Tidak bisa menampung' }),
    );
  });

  it('rejects a description longer than 1000 characters', async () => {
    const res = await POST(req({ issueType: 'LAINNYA', description: 'x'.repeat(1001) }), params('RLP-001'));
    expect(res.status).toBe(422);
  });
});
