// Mirrors lib/domain/models/domain_bounds.dart and architecture spec limits (Q11, Q14, Q15, Q22).

export const DOMAIN_BOUNDS = {
  minStock: 0,
  maxStock: 100_000,
  defaultRefillThreshold: 7,
  defaultTotalQuantity: 30,

  minWaterLogMl: 1,
  maxWaterLogMl: 5_000,

  minBodyWeightKg: 30.0,
  maxBodyWeightKg: 200.0,
  minCalorieTarget: 1_000,
  maxCalorieTarget: 5_000,
  minPauseMinutes: 0,
  maxPauseMinutes: 120,
  minDailyTargetMl: 500,
  maxDailyTargetMl: 6_000,

  validDoseActions: new Set(["taken", "snooze", "skip"]),
  validActivityLevels: new Set(["sedentary", "moderate", "intense"]),
} as const;

export const SERVICE_LIMITS = {
  maxActiveMedicinesPerOwner: 50,
  maxActiveLinksPerAccount: 3,
  maxInvitesPerDayPerOwner: 10,
  maxSyncBatchBytes: 100 * 1024,
  maxSyncPullLimit: 1_000,
  maxNudgesPerHourPerLink: 3,
  maxProposalsPayloadBytes: 8_192,
  hydrationDeficitThresholdMl: 500,

  minPasswordLength: 8,
  maxPasswordLength: 128,
  passwordPbkdf2Iterations: 100_000, // Cloudflare Workers WebCrypto ceiling
  authRegisterRatePerIpPerHour: 10,
  authLoginRatePerIpPerHour: 30,
  authLoginRatePerEmailPerHour: 10,
  authResetRatePerIpPerHour: 10,
  authResetRatePerEmailPerHour: 5,

  accessTokenTtlMs: 15 * 60 * 1000,
  refreshTokenTtlMs: 30 * 24 * 60 * 60 * 1000,
  inviteTtlMs: 10 * 60 * 1000,
  wsTicketTtlMs: 60 * 1000,
  proposalReminderMs: 24 * 60 * 60 * 1000,
  proposalTtlMs: 7 * 24 * 60 * 60 * 1000,
  idempotencyTtlMs: 24 * 60 * 60 * 1000,

  logRetentionMs: 548 * 24 * 60 * 60 * 1000, // 18 months rolling
  alertRetentionMs: 30 * 24 * 60 * 60 * 1000,
} as const;

export const HHMM_REGEX = /^([01]\d|2[0-3]):[0-5]\d$/;
export const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export function sanitizeDisplayText(raw: string, maxLen: number): string {
  // Strip ASCII control characters and collapse runs of whitespace
  return raw
    .replace(/[\u0000-\u001F\u007F]/g, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, maxLen);
}

export function isValidTimeZone(tz: string): boolean {
  if (!tz || tz.length > 64) return false;
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: tz });
    return true;
  } catch {
    return false;
  }
}

export function normalizeEmail(raw: string): string {
  return raw.trim().toLowerCase();
}
