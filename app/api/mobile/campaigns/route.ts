import { prisma } from "@/lib/prisma";
import { handleApiError, jsonOk } from "@/lib/api";
import { requireApiUser } from "@/lib/rbac";
import { isCampaignEligible } from "@/lib/campaign";

/**
 * Active campaigns the signed-in user can join: every PUBLIC one plus the
 * PRIVATE ones whose allowed email domains match the user's email. Same rule
 * as the web campaign page (app/dashboard/user/campaigns/page.tsx);
 * /api/public/campaigns only ever lists PUBLIC campaigns.
 */
export async function GET() {
  try {
    const user = await requireApiUser();
    const campaigns = await prisma.campaign.findMany({
      where: { status: "ACTIVE" },
      include: { organization: { select: { name: true } } },
      orderBy: { startAt: "desc" },
    });

    return jsonOk({
      campaigns: campaigns
        .filter((campaign) => isCampaignEligible(campaign, user.email).eligible)
        .map((campaign) => ({
          ...campaign,
          allowedEmailDomains: (campaign.allowedEmailDomainsJson as string[] | null) ?? [],
        })),
    });
  } catch (error) {
    return handleApiError(error);
  }
}
