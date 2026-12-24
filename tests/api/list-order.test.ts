import { NextRequest } from "next/server";
import { beforeEach, describe, expect, it, vi } from "vitest";

/**
 * Clients walk these lists page by page. Rows that tie on the sort column come
 * back in any order, so without a unique last column a row can show up on two
 * pages while another shows up on none.
 */
const findMany = vi.hoisted(() => vi.fn());

vi.mock("@/lib/prisma", () => {
  const model = {
    findMany,
    count: async () => 0,
    findUnique: async () => null,
    findFirst: async () => null,
    aggregate: async () => ({ _sum: {} }),
    groupBy: async () => [],
  };
  return { prisma: new Proxy({}, { get: () => model }) };
});

vi.mock("@/lib/rbac", async (original) => ({
  ...(await original<typeof import("@/lib/rbac")>()),
  requireApiUser: async () => ({ id: "u1", role: "SUPERADMIN", organizationId: "o1" }),
}));

const LISTS = {
  campaigns: () => import("@/app/api/campaigns/route"),
  machines: () => import("@/app/api/machines/route"),
  organizations: () => import("@/app/api/organizations/route"),
  partnerships: () => import("@/app/api/partnerships/route"),
  pickups: () => import("@/app/api/pickups/route"),
  redemptions: () => import("@/app/api/redemptions/route"),
  regions: () => import("@/app/api/regions/route"),
  "reward-rates": () => import("@/app/api/reward-rates/route"),
  "travel-agents": () => import("@/app/api/travel-agents/route"),
  trips: () => import("@/app/api/trips/route"),
  users: () => import("@/app/api/users/route"),
  "waste-types": () => import("@/app/api/waste-types/route"),
};

function pagedOrder() {
  const paged = findMany.mock.calls.map(([args]) => args).filter((args) => args?.skip !== undefined);
  expect(paged).toHaveLength(1);
  return [paged[0].orderBy].flat().at(-1);
}

describe("order of paged lists", () => {
  beforeEach(() => {
    findMany.mockReset();
    findMany.mockResolvedValue([]);
  });

  it.each(Object.entries(LISTS))("%s ends on a unique column", async (name, load) => {
    const { GET } = await load();
    const res = await GET(new NextRequest(`http://localhost/api/${name}?page=2&organizationId=o1`));
    expect(res.status).toBe(200);
    expect(Object.keys(pagedOrder())).toEqual(["id"]);
  });

  it("wallet history ends on a unique column", async () => {
    const { getLedgerHistory } = await import("@/lib/ledger");
    await getLedgerHistory("u1", { skip: 50, take: 50 });
    expect(Object.keys(pagedOrder())).toEqual(["id"]);
  });
});
