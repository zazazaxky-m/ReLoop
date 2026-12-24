import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";
import { OrganizationManager } from "@/components/admin/OrganizationManager";
import { RegionManager } from "@/components/admin/RegionManager";
import { UserManager } from "@/components/admin/UserManager";
import { MachineForm } from "@/components/machine/MachineForm";
import { statusLabel } from "@/components/ui";
import { ACCOUNT_STATUS_LABELS, ORGANIZATION_TYPE_LABELS, organizationTypeLabel, REGION_TYPE_LABELS, regionTypeLabel } from "@/lib/enum-labels";

vi.mock("next/navigation", () => ({ useRouter: () => ({ refresh: vi.fn() }) }));

/** Visible text of every <option>, keyed by its value. */
function options(html: string): Record<string, string> {
  return Object.fromEntries([...html.matchAll(/<option[^>]*value="([^"]*)"[^>]*>([^<]*)<\/option>/g)].map((m) => [m[1], m[2]]));
}

describe("superadmin dropdowns show Indonesian labels, not enum values", () => {
  it("labels the role and status options of a user row", () => {
    const html = renderToStaticMarkup(
      createElement(UserManager, {
        organizations: [],
        users: [
          { id: "u1", name: "Budi", email: "budi@example.com", role: "USER", status: "ACTIVE", organizationId: null, organizationName: null },
        ],
      }),
    );
    const opts = options(html);
    expect(opts).toMatchObject({
      SUPERADMIN: "Superadmin",
      ADMIN: "Admin Organisasi",
      PENGEPUL: "Pengepul",
      USER: "Pengguna",
      ACTIVE: "Aktif",
      INACTIVE: "Nonaktif",
      SUSPENDED: "Ditangguhkan",
    });
  });

  it("labels the status options and the type column of an organization row", () => {
    const html = renderToStaticMarkup(
      createElement(OrganizationManager, {
        regions: [],
        organizations: [
          { id: "o1", name: "Pantai Kuta", type: "TOURISM_SITE", status: "SUSPENDED", regionName: null, machineCount: 0, userCount: 0 },
        ],
      }),
    );
    expect(options(html)).toMatchObject({ ACTIVE: "Aktif", INACTIVE: "Nonaktif", SUSPENDED: "Ditangguhkan" });
    expect(html).toContain("Lokasi wisata");
    expect(html).not.toMatch(/>TOURISM_SITE</);
  });

  it("covers every organization type and account status", () => {
    expect(Object.keys(ORGANIZATION_TYPE_LABELS)).toEqual([
      "SCHOOL", "CAMPUS", "VILLAGE", "TOURISM_SITE", "OFFICE", "COMMUNITY", "WASTE_BANK", "OTHER",
    ]);
    expect(Object.keys(ACCOUNT_STATUS_LABELS)).toEqual(["ACTIVE", "INACTIVE", "SUSPENDED"]);
    expect(organizationTypeLabel("SOMETHING_NEW")).toBe("SOMETHING_NEW");
  });

  it("labels region types in the table", () => {
    const html = renderToStaticMarkup(
      createElement(RegionManager, {
        regions: [{ id: "r1", type: "PROVINCE", name: "Bali", parentName: null, childCount: 0, orgCount: 0 }],
      }),
    );
    expect(html).toContain("Provinsi");
    expect(REGION_TYPE_LABELS).toEqual({
      PROVINCE: "Provinsi",
      REGENCY: "Kabupaten/Kota",
      DISTRICT: "Kecamatan",
      VILLAGE: "Desa/Kelurahan",
    });
    expect(html).not.toMatch(/>PROVINCE</);
    expect(regionTypeLabel("UNKNOWN")).toBe("UNKNOWN");
  });

  it("labels machine status options", () => {
    const html = renderToStaticMarkup(
      createElement(MachineForm, { mode: "create", wasteTypes: [], organizations: [], regions: [] }),
    );
    expect(options(html)).toMatchObject({
      ONLINE: "Online",
      OFFLINE: "Offline",
      FULL: "Penuh",
      MAINTENANCE: "Maintenance",
      ERROR: "Error",
    });
  });

  it("uses the status badge wording for campaign statuses", () => {
    expect(["DRAFT", "ACTIVE", "PAUSED", "ENDED"].map(statusLabel)).toEqual(["Draft", "Aktif", "Dijeda", "Berakhir"]);
    expect(statusLabel("SOME_NEW_STATE")).toBe("Some New State");
  });
});
