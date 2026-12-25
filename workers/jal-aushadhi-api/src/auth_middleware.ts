import { verifyAccessToken } from "./crypto";
import type { AuthenticatedContext, Env, LinkRow } from "./env";
import { ApiError } from "./errors";

export async function requireAuth(
  request: Request,
  env: Env,
  nowMs: number,
): Promise<AuthenticatedContext> {
  const header = request.headers.get("Authorization");
  if (!header || !header.startsWith("Bearer ")) {
    throw new ApiError(401, "unauthorized", "Bearer token required");
  }
  const token = header.slice("Bearer ".length).trim();
  const claims = await verifyAccessToken(env.JWT_SECRET, token, nowMs);
  if (!claims) {
    throw new ApiError(401, "unauthorized", "Invalid or expired access token");
  }

  const session = await env.DB.prepare(
    `SELECT s.id AS sid, s.revoked_at_ms AS s_revoked, s.expires_at_ms AS s_exp,
            u.id AS uid, u.email_normalized AS email, u.display_name AS display_name,
            u.timezone_id AS tz, u.deleted_at_ms AS u_deleted
     FROM sessions s
     JOIN users u ON u.id = s.user_id
     WHERE s.id = ? AND s.user_id = ? AND s.device_id = ?`,
  )
    .bind(claims.sid, claims.sub, claims.did)
    .first<{
      sid: string;
      s_revoked: number | null;
      s_exp: number;
      uid: string;
      email: string;
      display_name: string;
      tz: string;
      u_deleted: number | null;
    }>();

  if (!session || session.s_revoked !== null || session.s_exp <= nowMs || session.u_deleted !== null) {
    throw new ApiError(401, "session_revoked", "Session is no longer active");
  }

  return {
    userId: session.uid,
    deviceId: claims.did,
    sessionId: session.sid,
    displayName: session.display_name,
    email: session.email,
    timezoneId: session.tz,
  };
}

export type PartnerScope =
  | "can_view_meds"
  | "can_manage_meds"
  | "can_view_water"
  | "can_manage_water_settings"
  | "can_view_logs"
  | "can_log_on_behalf"
  | "can_receive_alerts";

export interface OwnerAccess {
  isOwner: boolean;
  link: LinkRow | null;
}

/** Enforces owner identity or active partner link with the required RBAC scope. */
export async function requireOwnerAccess(
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  requiredScope?: PartnerScope,
): Promise<OwnerAccess> {
  if (auth.userId === ownerUserId) {
    return { isOwner: true, link: null };
  }

  const link = await env.DB.prepare(
    "SELECT * FROM partner_links WHERE owner_user_id = ? AND partner_user_id = ?",
  )
    .bind(ownerUserId, auth.userId)
    .first<LinkRow>();

  if (!link) {
    throw new ApiError(403, "forbidden", "No partner access to this account");
  }
  if (link.status === "revoked") {
    throw new ApiError(410, "pair_revoked", "Partner link was revoked");
  }
  if (link.status !== "active") {
    throw new ApiError(403, "link_pending", "Partner link is awaiting owner approval");
  }
  if (requiredScope && link[requiredScope] !== 1) {
    throw new ApiError(403, "missing_scope", `Missing required scope: ${requiredScope}`);
  }
  return { isOwner: false, link };
}
