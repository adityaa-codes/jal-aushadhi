import type { Env, LinkRow } from "./env";
import { sendOpaqueWakeupToUser } from "./fcm";
import { isWithinQuietHours } from "./schedule_math";

export type AlertType =
  | "missed_dose_30m"
  | "missed_dose_60m"
  | "dose_taken_late"
  | "dose_activity"
  | "low_stock"
  | "hydration_deficit"
  | "manual_nudge"
  | "remote_edit_applied"
  | "proposal_created"
  | "proposal_reminder"
  | "proposal_decided"
  | "partner_claimed"
  | "partner_approved"
  | "partner_revoked";

export interface EmitAlertInput {
  ownerUserId: string;
  recipientUserId: string;
  linkId: string | null;
  alertType: AlertType;
  dedupKey: string;
  entityId?: string | null;
  title: string;
  body: string;
  redactedBody: string;
  rev: number;
  nowMs: number;
  respectQuietHours?: {
    recipientTimezoneId: string;
    link: Pick<LinkRow, "receiver_muted" | "quiet_start_hhmm" | "quiet_end_hhmm">;
  };
}

/** Inserts an idempotent alert row and sends an opaque FCM wakeup ping (zero health text). */
export async function emitAlert(env: Env, input: EmitAlertInput): Promise<string | null> {
  if (input.respectQuietHours) {
    const { link, recipientTimezoneId } = input.respectQuietHours;
    if (link.receiver_muted === 1) return null;
    if (
      isWithinQuietHours(
        input.nowMs,
        recipientTimezoneId,
        link.quiet_start_hhmm,
        link.quiet_end_hhmm,
      )
    ) {
      // Still store alert in inbox silently without buzzing during quiet hours
      const quietId = crypto.randomUUID();
      await env.DB.prepare(
        `INSERT OR IGNORE INTO alerts
          (id, owner_user_id, recipient_user_id, link_id, alert_type, dedup_key, entity_id, title, body, redacted_body, created_at_ms)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      )
        .bind(
          quietId,
          input.ownerUserId,
          input.recipientUserId,
          input.linkId,
          input.alertType,
          input.dedupKey,
          input.entityId ?? null,
          input.title.slice(0, 120),
          input.body.slice(0, 240),
          input.redactedBody.slice(0, 120),
          input.nowMs,
        )
        .run();
      return quietId;
    }
  }

  const id = crypto.randomUUID();
  const res = await env.DB.prepare(
    `INSERT OR IGNORE INTO alerts
      (id, owner_user_id, recipient_user_id, link_id, alert_type, dedup_key, entity_id, title, body, redacted_body, delivered_at_ms, created_at_ms)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(
      id,
      input.ownerUserId,
      input.recipientUserId,
      input.linkId,
      input.alertType,
      input.dedupKey,
      input.entityId ?? null,
      input.title.slice(0, 120),
      input.body.slice(0, 240),
      input.redactedBody.slice(0, 120),
      input.nowMs,
      input.nowMs,
    )
    .run();

  if ((res.meta.changes ?? 0) === 0) {
    return null;
  }

  await sendOpaqueWakeupToUser(env, input.recipientUserId, {
    ownerUserId: input.ownerUserId,
    alertId: id,
    rev: input.rev,
    kind: input.alertType,
  });
  return id;
}

export async function writeAuditLog(
  env: Env,
  params: {
    ownerUserId: string;
    actorUserId: string;
    actorDisplayName: string;
    entityType: "medicine" | "hydration_profile" | "partner_link" | "dose_log" | "water_log" | "proposal";
    entityId: string;
    action: string;
    before?: unknown;
    after?: unknown;
    nowMs: number;
  },
): Promise<void> {
  await env.DB.prepare(
    `INSERT INTO audit_logs
      (id, owner_user_id, actor_user_id, actor_display_name, entity_type, entity_id, action, before_json, after_json, created_at_ms)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(
      crypto.randomUUID(),
      params.ownerUserId,
      params.actorUserId,
      params.actorDisplayName,
      params.entityType,
      params.entityId,
      params.action,
      params.before !== undefined ? JSON.stringify(params.before) : null,
      params.after !== undefined ? JSON.stringify(params.after) : null,
      params.nowMs,
    )
    .run();
}
