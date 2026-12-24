import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';

// prisma/seed.ts wipes the database before seeding. A model it does not clear
// keeps rows that point at users or organizations, and the next seed run then
// fails on a foreign key (found with Notification rows left by testing).
const schema = readFileSync('prisma/schema.prisma', 'utf8');
const seed = readFileSync('prisma/seed.ts', 'utf8');
const models = [...schema.matchAll(/^model (\w+) \{/gm)].map((m) => m[1]);
const cleared = new Set([...seed.matchAll(/prisma\.(\w+)\.deleteMany\(\)/g)].map((m) => m[1]));

describe('prisma/seed.ts', () => {
  it.each(models)('clears %s before seeding', (model) => {
    expect(cleared).toContain(model.charAt(0).toLowerCase() + model.slice(1));
  });

  it('clears child tables before the users they reference', () => {
    const order = (name: string) => seed.indexOf(`prisma.${name}.deleteMany()`);
    for (const child of ['notification', 'deviceToken', 'passwordResetToken', 'emailVerificationToken', 'emailOutbox', 'rewardReconciliationCase']) {
      expect(order(child)).toBeLessThan(order('user'));
    }
    expect(order('rewardBudgetCommit')).toBeLessThan(order('rewardBudgetReservation'));
    expect(order('rewardBudgetReservation')).toBeLessThan(order('rewardFundingAccount'));
    expect(order('fundingEntry')).toBeLessThan(order('rewardFundingAccount'));
    expect(order('erasureJobStep')).toBeLessThan(order('deletionRequest'));
    expect(order('emailOutbox')).toBeLessThan(order('travelAgentInvite'));
  });
});
