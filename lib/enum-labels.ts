// Client-safe Indonesian labels for enum values shown in dropdowns and tables
// (no Prisma import so this can be used in client components).

export const ORGANIZATION_TYPE_LABELS = {
  SCHOOL: "Sekolah",
  CAMPUS: "Kampus",
  VILLAGE: "Desa",
  TOURISM_SITE: "Lokasi wisata",
  OFFICE: "Kantor",
  COMMUNITY: "Komunitas",
  WASTE_BANK: "Bank sampah",
  OTHER: "Lainnya",
} as const;

/** Status of a user account or an organization. */
export const ACCOUNT_STATUS_LABELS = {
  ACTIVE: "Aktif",
  INACTIVE: "Nonaktif",
  SUSPENDED: "Ditangguhkan",
} as const;

export type OrganizationType = keyof typeof ORGANIZATION_TYPE_LABELS;
export type AccountStatus = keyof typeof ACCOUNT_STATUS_LABELS;

export const ORGANIZATION_TYPES = Object.keys(ORGANIZATION_TYPE_LABELS) as OrganizationType[];
export const ACCOUNT_STATUSES = Object.keys(ACCOUNT_STATUS_LABELS) as AccountStatus[];

/** Label for an organization type; an unknown value is shown as-is. */
export function organizationTypeLabel(type: string): string {
  return (ORGANIZATION_TYPE_LABELS as Record<string, string>)[type] ?? type;
}

export const REGION_TYPE_LABELS = {
  PROVINCE: "Provinsi",
  REGENCY: "Kabupaten/Kota",
  DISTRICT: "Kecamatan",
  VILLAGE: "Desa/Kelurahan",
} as const;

export type RegionType = keyof typeof REGION_TYPE_LABELS;
export const REGION_TYPES = Object.keys(REGION_TYPE_LABELS) as RegionType[];

/** Label for a region type; an unknown value is shown as-is. */
export function regionTypeLabel(type: string): string {
  return (REGION_TYPE_LABELS as Record<string, string>)[type] ?? type;
}
