import { z } from "zod";
import { prisma } from "@/lib/prisma";
import { requireApiUser } from "@/lib/rbac";
import { handleApiError, jsonError, jsonOk } from "@/lib/api";
import { logAudit } from "@/lib/audit";
import { checkRateLimit } from "@/lib/rate-limit";
import { notifyOrgAdmins } from "@/lib/machine-events/fraud";

// Labels match the options in the mobile report form
// (mobile/lib/features/machine/machine_report_form.dart).
const ISSUE_LABELS = {
  PENUH: "Penuh/Tidak bisa menampung",
  RUSAK: "Mesin rusak",
  BAU: "Bau menyengat",
  KOTOR: "Kotor/tidak terawat",
  LAINNYA: "Lainnya",
} as const;

const schema = z.object({
  issueType: z.enum(Object.keys(ISSUE_LABELS) as [keyof typeof ISSUE_LABELS, ...(keyof typeof ISSUE_LABELS)[]]),
  description: z.string().trim().max(1000).optional(),
});

const RATE_LIMIT = 5;
const RATE_WINDOW_MS = 60 * 60 * 1000;

/**
 * A signed-in user reports a problem with a machine (full, broken, dirty...).
 * The report is audited and sent as a notification to every active admin of
 * the organization that owns the machine. `id` is the machine code shown to
 * users, or the machine id.
 */
export async function POST(req: Request, { params }: { params: Promise<{ id: string }> }) {
  try {
    const user = await requireApiUser();
    const { id } = await params;
    const { issueType, description } = schema.parse(await req.json());

    const rl = await checkRateLimit(`machine-report:${user.id}`, RATE_LIMIT, RATE_WINDOW_MS);
    if (rl.unavailable) return jsonError(503, "Layanan laporan sementara tidak tersedia. Coba lagi nanti.");
    if (!rl.allowed) return jsonError(429, "Terlalu banyak laporan. Coba lagi nanti.");

    const machine = await prisma.machine.findFirst({
      where: { OR: [{ machineCode: id }, { id }] },
      select: { id: true, machineCode: true, name: true, organizationId: true },
    });
    if (!machine) return jsonError(404, "Mesin tidak ditemukan");

    const label = ISSUE_LABELS[issueType];
    const text = description || undefined;

    await notifyOrgAdmins(machine.organizationId, {
      type: "MACHINE_PROBLEM_REPORTED",
      title: `Laporan masalah: ${machine.name}`,
      body: text ? `${label}: ${text}` : label,
      data: { machineId: machine.id, machineCode: machine.machineCode, issueType },
    });
    await logAudit({
      actorId: user.id,
      action: "MACHINE_PROBLEM_REPORTED",
      entityType: "Machine",
      entityId: machine.id,
      metadata: { issueType, description: text },
    });

    return jsonOk({ ok: true }, 201);
  } catch (error) {
    return handleApiError(error);
  }
}
