import { handleApiError, jsonOk } from "@/lib/api";
import { requireApiUser } from "@/lib/rbac";
import { getOrgCompliance } from "@/lib/compliance";

/** Tourism compliance of the admin's organization (same data as the web page). */
export async function GET() {
  try {
    const user = await requireApiUser(["ADMIN"]);
    return jsonOk(await getOrgCompliance(user.organizationId ?? "__none__"));
  } catch (error) {
    return handleApiError(error);
  }
}
