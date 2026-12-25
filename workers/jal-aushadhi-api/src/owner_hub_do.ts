import { DurableObject } from "cloudflare:workers";
import { emitAlert } from "./alerts";
import { SERVICE_LIMITS } from "./bounds";
import { randomToken, sha256Hex } from "./crypto";
import type { Env, HydrationProfileRow, LinkRow, MedicineRow } from "./env";
import {
  expectedWaterIntakeAtMinute,
  getLocalParts,
  nextHydrationCheckpointsUtc,
  startAndEndOfLocalDayUtc,
  upcomingMedicineSlotsUtc,
} from "./schedule_math";

type JobKind =
  | "missed_dose_30m"
  | "missed_dose_60m"
  | "hydration_check"
  | "proposal_reminder_24h"
  | "proposal_expire_7d";

type ScheduledJobRow = {
  job_key: string;
  kind: JobKind;
  fire_at_ms: number;
  payload_json: string;
};

type WsTicketRow = {
  ticket_hash: string;
  user_id: string;
  expires_at_ms: number;
};

const DOSE_30M_MS = 30 * 60 * 1000;
const DOSE_60M_MS = 60 * 60 * 1000;

export class OwnerHubDO extends DurableObject<Env> {
  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    this.ctx.blockConcurrencyWhile(async () => {
      this.ctx.storage.sql.exec(`
        CREATE TABLE IF NOT EXISTS meta (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS scheduled_jobs (
          job_key TEXT PRIMARY KEY,
          kind TEXT NOT NULL,
          fire_at_ms INTEGER NOT NULL,
          payload_json TEXT NOT NULL
        );
        CREATE INDEX IF NOT EXISTS idx_jobs_fire ON scheduled_jobs (fire_at_ms);
        CREATE TABLE IF NOT EXISTS ws_tickets (
          ticket_hash TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          expires_at_ms INTEGER NOT NULL
        );
        CREATE TABLE IF NOT EXISTS nudge_log (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          link_id TEXT NOT NULL,
          sent_at_ms INTEGER NOT NULL
        );
        CREATE INDEX IF NOT EXISTS idx_nudge_link_ts ON nudge_log (link_id, sent_at_ms);
      `);
    });
  }

  private getMeta(key: string): string | null {
    const rows = this.ctx.storage.sql
      .exec<{ value: string }>("SELECT value FROM meta WHERE key = ?", key)
      .toArray();
    return rows[0]?.value ?? null;
  }

  private setMeta(key: string, value: string): void {
    this.ctx.storage.sql.exec(
      "INSERT INTO meta (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
      key,
      value,
    );
  }

  private async rescheduleNextAlarm(): Promise<void> {
    const next = this.ctx.storage.sql
      .exec<{ fire_at_ms: number }>("SELECT MIN(fire_at_ms) AS fire_at_ms FROM scheduled_jobs")
      .toArray()[0]?.fire_at_ms;
    if (typeof next === "number" && Number.isFinite(next)) {
      await this.ctx.storage.setAlarm(next);
    } else {
      await this.ctx.storage.deleteAlarm();
    }
  }

  private broadcastRev(ownerUserId: string, rev: number): void {
    const msg = JSON.stringify({ type: "rev_bumped", ownerUserId, rev });
    for (const ws of this.ctx.getWebSockets()) {
      try {
        ws.send(msg);
      } catch {
        // Ignore stale sockets closed concurrently.
      }
    }
  }

  /** Serializes a monotonic per-owner revision bump and notifies open WebSockets. */
  async bumpRev(ownerUserId: string): Promise<number> {
    this.setMeta("owner_user_id", ownerUserId);
    const current = Number.parseInt(this.getMeta("rev") ?? "0", 10) || 0;
    const next = current + 1;
    this.setMeta("rev", String(next));
    this.broadcastRev(ownerUserId, next);
    return next;
  }

  async currentRev(): Promise<number> {
    return Number.parseInt(this.getMeta("rev") ?? "0", 10) || 0;
  }

  /** Issues a 60s single-use WebSocket upgrade ticket. */
  async issueWsTicket(userId: string, nowMs: number): Promise<string> {
    const ticket = randomToken(24);
    const hash = await sha256Hex(ticket);
    this.ctx.storage.sql.exec("DELETE FROM ws_tickets WHERE expires_at_ms <= ?", nowMs);
    this.ctx.storage.sql.exec(
      "INSERT INTO ws_tickets (ticket_hash, user_id, expires_at_ms) VALUES (?, ?, ?)",
      hash,
      userId,
      nowMs + SERVICE_LIMITS.wsTicketTtlMs,
    );
    return ticket;
  }

  /** Enforces Q22: max 3 manual nudges per hour per link. */
  async consumeNudgeQuota(linkId: string, nowMs: number): Promise<{ allowed: boolean; retryAfterSeconds?: number }> {
    const cutoff = nowMs - 60 * 60 * 1000;
    this.ctx.storage.sql.exec("DELETE FROM nudge_log WHERE sent_at_ms < ?", cutoff);
    const rows = this.ctx.storage.sql
      .exec<{ sent_at_ms: number }>(
        "SELECT sent_at_ms FROM nudge_log WHERE link_id = ? ORDER BY sent_at_ms ASC",
        linkId,
      )
      .toArray();
    if (rows.length >= SERVICE_LIMITS.maxNudgesPerHourPerLink) {
      const oldest = rows[0]!.sent_at_ms;
      const retryAfterSeconds = Math.max(1, Math.ceil((oldest + 60 * 60 * 1000 - nowMs) / 1000));
      return { allowed: false, retryAfterSeconds };
    }
    this.ctx.storage.sql.exec(
      "INSERT INTO nudge_log (link_id, sent_at_ms) VALUES (?, ?)",
      linkId,
      nowMs,
    );
    return { allowed: true };
  }

  /** Recomputes upcoming 30m/60m missed-dose escalation jobs for a medicine. */
  async syncMedicineSchedule(ownerUserId: string, medicineId: string, nowMs: number): Promise<void> {
    this.setMeta("owner_user_id", ownerUserId);
    const medPrefix = `dose:${medicineId}:`;
    this.ctx.storage.sql.exec(
      "DELETE FROM scheduled_jobs WHERE substr(job_key, 1, ?) = ?",
      medPrefix.length,
      medPrefix,
    );

    const med = await this.env.DB.prepare(
      "SELECT id, owner_user_id, name, dosage, unit, scheduled_time, frequency, is_active, is_critical, deleted_at_ms FROM medicines WHERE id = ? AND owner_user_id = ?",
    )
      .bind(medicineId, ownerUserId)
      .first<MedicineRow>();

    if (!med || med.is_active !== 1 || med.deleted_at_ms !== null) {
      await this.rescheduleNextAlarm();
      return;
    }

    const owner = await this.env.DB.prepare("SELECT timezone_id FROM users WHERE id = ?")
      .bind(ownerUserId)
      .first<{ timezone_id: string }>();
    const tz = owner?.timezone_id ?? "UTC";

    const slots = upcomingMedicineSlotsUtc(med, tz, nowMs, DOSE_60M_MS).slice(0, 6);
    for (const slotMs of slots) {
      const existingLog = await this.env.DB.prepare(
        "SELECT id FROM dose_logs WHERE owner_user_id = ? AND medicine_id = ? AND scheduled_slot_ms = ? AND action IN ('taken', 'skip') AND deleted_at_ms IS NULL LIMIT 1",
      )
        .bind(ownerUserId, medicineId, slotMs)
        .first<{ id: string }>();
      if (existingLog) continue;

      const payload = JSON.stringify({ ownerUserId, medicineId, slotMs });
      if (slotMs + DOSE_30M_MS > nowMs) {
        this.ctx.storage.sql.exec(
          "INSERT OR REPLACE INTO scheduled_jobs (job_key, kind, fire_at_ms, payload_json) VALUES (?, ?, ?, ?)",
          `dose:${medicineId}:${slotMs}:30m`,
          "missed_dose_30m",
          slotMs + DOSE_30M_MS,
          payload,
        );
      }
      if (slotMs + DOSE_60M_MS > nowMs) {
        this.ctx.storage.sql.exec(
          "INSERT OR REPLACE INTO scheduled_jobs (job_key, kind, fire_at_ms, payload_json) VALUES (?, ?, ?, ?)",
          `dose:${medicineId}:${slotMs}:60m`,
          "missed_dose_60m",
          slotMs + DOSE_60M_MS,
          payload,
        );
      }
    }
    await this.rescheduleNextAlarm();
  }

  /** Cancels pending missed-dose escalation when taken/skip logs arrive; emits quiet taken-late if 30m fired. */
  async handleDoseLogged(
    ownerUserId: string,
    medicineId: string,
    scheduledSlotMs: number | null,
    action: "taken" | "snooze" | "skip",
    rev: number,
    nowMs: number,
  ): Promise<void> {
    if (action === "snooze" || scheduledSlotMs === null) {
      return;
    }
    const had30m =
      this.ctx.storage.sql
        .exec<{ job_key: string }>(
          "SELECT job_key FROM scheduled_jobs WHERE job_key = ?",
          `dose:${medicineId}:${scheduledSlotMs}:30m`,
        )
        .toArray().length > 0;
    this.ctx.storage.sql.exec(
      "DELETE FROM scheduled_jobs WHERE job_key IN (?, ?)",
      `dose:${medicineId}:${scheduledSlotMs}:30m`,
      `dose:${medicineId}:${scheduledSlotMs}:60m`,
    );
    await this.rescheduleNextAlarm();

    if (action === "taken" && !had30m && nowMs > scheduledSlotMs + DOSE_30M_MS) {
      const priorAlertRecipients = await this.env.DB.prepare(
        "SELECT DISTINCT recipient_user_id, link_id FROM alerts WHERE owner_user_id = ? AND dedup_key = ?",
      )
        .bind(ownerUserId, `missed30:${medicineId}:${scheduledSlotMs}`)
        .all<{ recipient_user_id: string; link_id: string | null }>();

      const owner = await this.env.DB.prepare("SELECT display_name FROM users WHERE id = ?")
        .bind(ownerUserId)
        .first<{ display_name: string }>();
      const med = await this.env.DB.prepare("SELECT name, dosage, unit FROM medicines WHERE id = ?")
        .bind(medicineId)
        .first<{ name: string; dosage: string; unit: string }>();

      const ownerName = owner?.display_name ?? "Your partner";
      for (const r of priorAlertRecipients.results) {
        await emitAlert(this.env, {
          ownerUserId,
          recipientUserId: r.recipient_user_id,
          linkId: r.link_id,
          alertType: "dose_taken_late",
          dedupKey: `late:${medicineId}:${scheduledSlotMs}`,
          entityId: medicineId,
          title: `${ownerName} took a late dose`,
          body: med
            ? `${ownerName} logged ${med.name} ${med.dosage} ${med.unit} late.`
            : `${ownerName} logged the overdue dose.`,
          redactedBody: `${ownerName} logged the overdue dose.`,
          rev,
          nowMs,
        });
      }
    }
  }

  async syncHydrationSchedule(ownerUserId: string, nowMs: number): Promise<void> {
    this.setMeta("owner_user_id", ownerUserId);
    this.ctx.storage.sql.exec("DELETE FROM scheduled_jobs WHERE kind = 'hydration_check'");
    const profile = await this.env.DB.prepare("SELECT * FROM hydration_profiles WHERE owner_user_id = ?")
      .bind(ownerUserId)
      .first<HydrationProfileRow>();
    if (!profile) {
      await this.rescheduleNextAlarm();
      return;
    }
    const checkpoints = nextHydrationCheckpointsUtc(profile, nowMs).slice(0, 4);
    for (const fireAt of checkpoints) {
      this.ctx.storage.sql.exec(
        "INSERT OR REPLACE INTO scheduled_jobs (job_key, kind, fire_at_ms, payload_json) VALUES (?, ?, ?, ?)",
        `hydration:${fireAt}`,
        "hydration_check",
        fireAt,
        JSON.stringify({ ownerUserId, checkpointMs: fireAt }),
      );
    }
    await this.rescheduleNextAlarm();
  }

  async scheduleProposalLifecycle(ownerUserId: string, proposalId: string, createdAtMs: number): Promise<void> {
    this.setMeta("owner_user_id", ownerUserId);
    const payload = JSON.stringify({ ownerUserId, proposalId });
    this.ctx.storage.sql.exec(
      "INSERT OR REPLACE INTO scheduled_jobs (job_key, kind, fire_at_ms, payload_json) VALUES (?, ?, ?, ?)",
      `proposal:${proposalId}:24h`,
      "proposal_reminder_24h",
      createdAtMs + SERVICE_LIMITS.proposalReminderMs,
      payload,
    );
    this.ctx.storage.sql.exec(
      "INSERT OR REPLACE INTO scheduled_jobs (job_key, kind, fire_at_ms, payload_json) VALUES (?, ?, ?, ?)",
      `proposal:${proposalId}:7d`,
      "proposal_expire_7d",
      createdAtMs + SERVICE_LIMITS.proposalTtlMs,
      payload,
    );
    await this.rescheduleNextAlarm();
  }

  async cancelProposalJobs(proposalId: string): Promise<void> {
    this.ctx.storage.sql.exec(
      "DELETE FROM scheduled_jobs WHERE job_key IN (?, ?)",
      `proposal:${proposalId}:24h`,
      `proposal:${proposalId}:7d`,
    );
    await this.rescheduleNextAlarm();
  }

  async purgeAll(): Promise<void> {
    for (const ws of this.ctx.getWebSockets()) {
      try {
        ws.close(1000, "account_deleted");
      } catch {
        // Ignore already-closed sockets.
      }
    }
    await this.ctx.storage.deleteAlarm();
    await this.ctx.storage.deleteAll();
  }

  override async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);
    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response("Expected WebSocket upgrade", { status: 426 });
    }
    const ticket = url.searchParams.get("ticket");
    if (!ticket) {
      return new Response("Missing ticket", { status: 401 });
    }
    const hash = await sha256Hex(ticket);
    const nowMs = Date.now();
    const row = this.ctx.storage.sql
      .exec<WsTicketRow>(
        "SELECT ticket_hash, user_id, expires_at_ms FROM ws_tickets WHERE ticket_hash = ?",
        hash,
      )
      .toArray()[0];
    this.ctx.storage.sql.exec("DELETE FROM ws_tickets WHERE ticket_hash = ?", hash);
    if (!row || row.expires_at_ms <= nowMs) {
      return new Response("Invalid or expired ticket", { status: 401 });
    }

    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair) as [WebSocket, WebSocket];
    this.ctx.acceptWebSocket(server, [row.user_id]);
    return new Response(null, { status: 101, webSocket: client });
  }

  override async webSocketMessage(ws: WebSocket, message: string | ArrayBuffer): Promise<void> {
    if (message === "ping") {
      ws.send("pong");
    }
  }

  override async webSocketClose(ws: WebSocket): Promise<void> {
    try {
      ws.close();
    } catch {
      // Ignore closed socket errors.
    }
  }

  override async alarm(): Promise<void> {
    const nowMs = Date.now();
    const dueJobs = this.ctx.storage.sql
      .exec<ScheduledJobRow>(
        "SELECT job_key, kind, fire_at_ms, payload_json FROM scheduled_jobs WHERE fire_at_ms <= ? ORDER BY fire_at_ms ASC",
        nowMs,
      )
      .toArray();

    for (const job of dueJobs) {
      this.ctx.storage.sql.exec("DELETE FROM scheduled_jobs WHERE job_key = ?", job.job_key);
      try {
        await this.executeJob(job, nowMs);
      } catch (err) {
        console.error(
          JSON.stringify({ level: "error", event: "do_alarm_job_failed", kind: job.kind, error: String(err) }),
        );
      }
    }

    await this.rescheduleNextAlarm();
  }

  private async executeJob(job: ScheduledJobRow, nowMs: number): Promise<void> {
    const rev = await this.currentRev();
    if (job.kind === "missed_dose_30m" || job.kind === "missed_dose_60m") {
      const payload = JSON.parse(job.payload_json) as {
        ownerUserId: string;
        medicineId: string;
        slotMs: number;
      };
      await this.fireMissedDose(payload.ownerUserId, payload.medicineId, payload.slotMs, job.kind, rev, nowMs);
      return;
    }
    if (job.kind === "hydration_check") {
      const payload = JSON.parse(job.payload_json) as { ownerUserId: string; checkpointMs: number };
      await this.fireHydrationCheck(payload.ownerUserId, payload.checkpointMs, rev, nowMs);
      return;
    }
    if (job.kind === "proposal_reminder_24h" || job.kind === "proposal_expire_7d") {
      const payload = JSON.parse(job.payload_json) as { ownerUserId: string; proposalId: string };
      await this.fireProposalJob(payload.ownerUserId, payload.proposalId, job.kind, rev, nowMs);
    }
  }

  private async fireMissedDose(
    ownerUserId: string,
    medicineId: string,
    slotMs: number,
    kind: "missed_dose_30m" | "missed_dose_60m",
    rev: number,
    nowMs: number,
  ): Promise<void> {
    const med = await this.env.DB.prepare(
      "SELECT * FROM medicines WHERE id = ? AND owner_user_id = ? AND deleted_at_ms IS NULL AND is_active = 1",
    )
      .bind(medicineId, ownerUserId)
      .first<MedicineRow>();
    if (!med) return;

    const logged = await this.env.DB.prepare(
      "SELECT id FROM dose_logs WHERE owner_user_id = ? AND medicine_id = ? AND scheduled_slot_ms = ? AND action IN ('taken', 'skip') AND deleted_at_ms IS NULL LIMIT 1",
    )
      .bind(ownerUserId, medicineId, slotMs)
      .first<{ id: string }>();
    if (logged) return;

    const owner = await this.env.DB.prepare("SELECT display_name FROM users WHERE id = ?")
      .bind(ownerUserId)
      .first<{ display_name: string }>();
    const ownerName = owner?.display_name ?? "Your partner";

    const links = await this.env.DB.prepare(
      `SELECT l.*, u.timezone_id AS recipient_tz
       FROM partner_links l
       JOIN users u ON u.id = l.partner_user_id
       WHERE l.owner_user_id = ? AND l.status = 'active' AND l.can_receive_alerts = 1`,
    )
      .bind(ownerUserId)
      .all<LinkRow & { recipient_tz: string }>();

    const isCritical = med.is_critical === 1;
    for (const link of links.results) {
      if (isCritical && link.notify_missed_critical !== 1) continue;
      if (!isCritical && link.notify_missed_standard !== 1) continue;
      const mins = kind === "missed_dose_30m" ? 30 : 60;
      const dedupKey = `${kind === "missed_dose_30m" ? "missed30" : "missed60"}:${medicineId}:${slotMs}`;
      await emitAlert(this.env, {
        ownerUserId,
        recipientUserId: link.partner_user_id,
        linkId: link.id,
        alertType: kind,
        dedupKey,
        entityId: medicineId,
        title: `${ownerName} missed a${isCritical ? " critical" : ""} dose`,
        body: `${med.name} ${med.dosage} ${med.unit} is ${mins} min overdue.`,
        redactedBody: `Partner alert from ${ownerName}, tap to review.`,
        rev,
        nowMs,
        respectQuietHours: { recipientTimezoneId: link.recipient_tz, link },
      });
    }

    if (kind === "missed_dose_60m") {
      await this.syncMedicineSchedule(ownerUserId, medicineId, nowMs);
    }
  }

  private async fireHydrationCheck(
    ownerUserId: string,
    checkpointMs: number,
    rev: number,
    nowMs: number,
  ): Promise<void> {
    const profile = await this.env.DB.prepare("SELECT * FROM hydration_profiles WHERE owner_user_id = ?")
      .bind(ownerUserId)
      .first<HydrationProfileRow>();
    if (!profile) return;

    const parts = getLocalParts(nowMs, profile.timezone_id);
    const minuteOfDay = parts.hour * 60 + parts.minute;
    const expectedMl = expectedWaterIntakeAtMinute(profile, minuteOfDay);
    const [dayStart, dayEnd] = startAndEndOfLocalDayUtc(nowMs, profile.timezone_id);

    const row = await this.env.DB.prepare(
      "SELECT COALESCE(SUM(amount_ml), 0) AS total_ml FROM water_logs WHERE owner_user_id = ? AND timestamp_ms >= ? AND timestamp_ms < ? AND deleted_at_ms IS NULL",
    )
      .bind(ownerUserId, dayStart, dayEnd)
      .first<{ total_ml: number }>();
    const actualMl = row?.total_ml ?? 0;
    const deficitMl = expectedMl - actualMl;

    if (deficitMl >= SERVICE_LIMITS.hydrationDeficitThresholdMl) {
      const owner = await this.env.DB.prepare("SELECT display_name FROM users WHERE id = ?")
        .bind(ownerUserId)
        .first<{ display_name: string }>();
      const ownerName = owner?.display_name ?? "Your partner";

      const links = await this.env.DB.prepare(
        `SELECT l.*, u.timezone_id AS recipient_tz
         FROM partner_links l
         JOIN users u ON u.id = l.partner_user_id
         WHERE l.owner_user_id = ? AND l.status = 'active' AND l.can_receive_alerts = 1 AND l.notify_hydration_deficit = 1`,
      )
        .bind(ownerUserId)
        .all<LinkRow & { recipient_tz: string }>();

      for (const link of links.results) {
        await emitAlert(this.env, {
          ownerUserId,
          recipientUserId: link.partner_user_id,
          linkId: link.id,
          alertType: "hydration_deficit",
          dedupKey: `hydration:${checkpointMs}`,
          title: `${ownerName} is behind on water`,
          body: `${deficitMl} mL behind daily pace (${actualMl} mL logged so far).`,
          redactedBody: `Hydration update from ${ownerName}, tap to view.`,
          rev,
          nowMs,
          respectQuietHours: { recipientTimezoneId: link.recipient_tz, link },
        });
      }
    }

    await this.syncHydrationSchedule(ownerUserId, nowMs);
  }

  private async fireProposalJob(
    ownerUserId: string,
    proposalId: string,
    kind: "proposal_reminder_24h" | "proposal_expire_7d",
    rev: number,
    nowMs: number,
  ): Promise<void> {
    const prop = await this.env.DB.prepare(
      "SELECT id, status, entity_type FROM change_proposals WHERE id = ? AND owner_user_id = ?",
    )
      .bind(proposalId, ownerUserId)
      .first<{ id: string; status: string; entity_type: string }>();
    if (!prop || prop.status !== "pending") return;

    if (kind === "proposal_reminder_24h") {
      await this.env.DB.prepare(
        "UPDATE change_proposals SET reminder_sent_at_ms = ?, updated_at_ms = ? WHERE id = ?",
      )
        .bind(nowMs, nowMs, proposalId)
        .run();
      await emitAlert(this.env, {
        ownerUserId,
        recipientUserId: ownerUserId,
        linkId: null,
        alertType: "proposal_reminder",
        dedupKey: `proposal_rem:${proposalId}`,
        entityId: proposalId,
        title: "Pending change awaiting approval",
        body: `A partner-proposed ${prop.entity_type.replace("_", " ")} update is still waiting for your review.`,
        redactedBody: "A proposed change is waiting for review.",
        rev,
        nowMs,
      });
      return;
    }

    await this.env.DB.prepare(
      "UPDATE change_proposals SET status = 'expired', updated_at_ms = ? WHERE id = ? AND status = 'pending'",
    )
      .bind(nowMs, proposalId)
      .run();
  }
}
