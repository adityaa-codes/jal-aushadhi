import type { AuthenticatedContext, Env } from "../env";
import { ApiError, jsonOk } from "../errors";

export async function handleListAlerts(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
): Promise<Response> {
  const url = new URL(request.url);
  const sinceMs = Number.parseInt(url.searchParams.get("sinceMs") ?? "0", 10) || 0;
  const limit = Math.min(200, Math.max(1, Number.parseInt(url.searchParams.get("limit") ?? "100", 10) || 100));

  const [rows, unread] = await Promise.all([
    env.DB.prepare(
      `SELECT id, owner_user_id, link_id, alert_type, entity_id, title, body, redacted_body, delivered_at_ms, read_at_ms, created_at_ms
       FROM alerts
       WHERE recipient_user_id = ? AND created_at_ms >= ?
       ORDER BY created_at_ms DESC
       LIMIT ?`,
    )
      .bind(auth.userId, sinceMs, limit)
      .all(),
    env.DB.prepare(
      "SELECT COUNT(*) AS cnt FROM alerts WHERE recipient_user_id = ? AND read_at_ms IS NULL",
    )
      .bind(auth.userId)
      .first<{ cnt: number }>(),
  ]);

  return jsonOk({
    alerts: rows.results,
    unreadCount: unread?.cnt ?? 0,
  });
}

export async function handleMarkAlertRead(
  env: Env,
  auth: AuthenticatedContext,
  alertId: string,
  nowMs: number,
): Promise<Response> {
  const res = await env.DB.prepare(
    "UPDATE alerts SET read_at_ms = COALESCE(read_at_ms, ?) WHERE id = ? AND recipient_user_id = ?",
  )
    .bind(nowMs, alertId, auth.userId)
    .run();
  if ((res.meta.changes ?? 0) === 0) {
    throw new ApiError(404, "alert_not_found", "Alert not found");
  }
  return jsonOk({ ok: true });
}
