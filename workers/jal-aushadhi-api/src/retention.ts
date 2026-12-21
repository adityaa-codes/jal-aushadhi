import { SERVICE_LIMITS } from "./bounds";
import type { Env } from "./env";

const PRUNE_BATCH_LIMIT = 500;

/** Runs daily retention cleanup matching Q14 (18m logs, 30d alerts, expired tokens/invites/proposals). */
export async function runRetentionPrune(env: Env, nowMs: number): Promise<void> {
  const logCutoff = nowMs - SERVICE_LIMITS.logRetentionMs;
  const alertCutoff = nowMs - SERVICE_LIMITS.alertRetentionMs;

  await env.DB.batch([
    env.DB.prepare(
      "DELETE FROM dose_logs WHERE id IN (SELECT id FROM dose_logs WHERE created_at_ms < ? LIMIT ?)",
    ).bind(logCutoff, PRUNE_BATCH_LIMIT),
    env.DB.prepare(
      "DELETE FROM water_logs WHERE id IN (SELECT id FROM water_logs WHERE created_at_ms < ? LIMIT ?)",
    ).bind(logCutoff, PRUNE_BATCH_LIMIT),
    env.DB.prepare(
      "DELETE FROM audit_logs WHERE id IN (SELECT id FROM audit_logs WHERE created_at_ms < ? LIMIT ?)",
    ).bind(logCutoff, PRUNE_BATCH_LIMIT),
    env.DB.prepare(
      "DELETE FROM alerts WHERE id IN (SELECT id FROM alerts WHERE created_at_ms < ? LIMIT ?)",
    ).bind(alertCutoff, PRUNE_BATCH_LIMIT),
    env.DB.prepare("DELETE FROM otp_challenges WHERE expires_at_ms < ?").bind(nowMs),
    env.DB.prepare("DELETE FROM sessions WHERE expires_at_ms < ? OR revoked_at_ms IS NOT NULL AND revoked_at_ms < ?")
      .bind(nowMs, nowMs - 7 * 24 * 60 * 60 * 1000),
    env.DB.prepare("DELETE FROM security_action_tokens WHERE expires_at_ms < ?").bind(nowMs),
    env.DB.prepare("DELETE FROM idempotency_keys WHERE expires_at_ms < ?").bind(nowMs),
    env.DB.prepare("DELETE FROM rate_limits WHERE expires_at_ms < ?").bind(nowMs),
    env.DB.prepare(
      "UPDATE invites SET status = 'expired', updated_at_ms = ? WHERE status IN ('open', 'claimed') AND expires_at_ms < ?",
    ).bind(nowMs, nowMs),
    env.DB.prepare(
      "UPDATE change_proposals SET status = 'expired', updated_at_ms = ? WHERE status = 'pending' AND expires_at_ms < ?",
    ).bind(nowMs, nowMs),
  ]);
}
