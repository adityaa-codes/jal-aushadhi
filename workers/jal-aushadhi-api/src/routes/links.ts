import { emitAlert, writeAuditLog } from "../alerts";
import { HHMM_REGEX, SERVICE_LIMITS } from "../bounds";
import { normalizeInviteCode, randomInviteCode, sha256Hex } from "../crypto";
import type { AuthenticatedContext, Env, LinkRow } from "../env";
import { ApiError, jsonOk } from "../errors";
import { beginIdempotency, commitIdempotency, readJsonBody } from "../http";
import { startAndEndOfLocalDayUtc } from "../schedule_math";

async function countActiveLinks(env: Env, userId: string): Promise<number> {
  const row = await env.DB.prepare(
    "SELECT COUNT(*) AS cnt FROM partner_links WHERE status IN ('pending_owner_approval', 'active') AND (owner_user_id = ? OR partner_user_id = ?)",
  )
    .bind(userId, userId)
    .first<{ cnt: number }>();
  return row?.cnt ?? 0;
}

export async function handleCreateInvite(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  nowMs: number,
): Promise<Response> {
  const { rawText } = await readJsonBody<Record<string, unknown>>(request, 1_024).catch(() => ({
    body: {},
    rawText: "{}",
  }));
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const activeCount = await countActiveLinks(env, auth.userId);
  if (activeCount >= SERVICE_LIMITS.maxActiveLinksPerAccount) {
    throw new ApiError(409, "link_limit_reached", `Maximum ${SERVICE_LIMITS.maxActiveLinksPerAccount} active links reached`);
  }

  const [dayStart] = startAndEndOfLocalDayUtc(nowMs, auth.timezoneId);
  const dailyInvites = await env.DB.prepare(
    "SELECT COUNT(*) AS cnt FROM invites WHERE owner_user_id = ? AND created_at_ms >= ?",
  )
    .bind(auth.userId, dayStart)
    .first<{ cnt: number }>();
  if ((dailyInvites?.cnt ?? 0) >= SERVICE_LIMITS.maxInvitesPerDayPerOwner) {
    throw new ApiError(429, "invite_limit_reached", "Daily invite limit reached");
  }

  const displayCode = randomInviteCode(8);
  const codeHash = await sha256Hex(normalizeInviteCode(displayCode));
  const id = crypto.randomUUID();
  const expiresAtMs = nowMs + SERVICE_LIMITS.inviteTtlMs;

  await env.DB.prepare(
    `INSERT INTO invites (id, owner_user_id, code_hash, status, expires_at_ms, created_at_ms, updated_at_ms)
     VALUES (?, ?, ?, 'open', ?, ?, ?)`,
  )
    .bind(id, auth.userId, codeHash, expiresAtMs, nowMs, nowMs)
    .run();

  return commitIdempotency(
    env.DB,
    auth.userId,
    idem,
    201,
    { id, code: displayCode, expiresAtMs },
    nowMs,
  );
}

export async function handleClaimInvite(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  nowMs: number,
): Promise<Response> {
  const { body, rawText } = await readJsonBody<{ code?: string }>(request, 2_048);
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const normalized = typeof body.code === "string" ? normalizeInviteCode(body.code) : "";
  if (normalized.length !== 8) {
    throw new ApiError(400, "invalid_invite_code", "Provide an 8-character invite code");
  }

  const codeHash = await sha256Hex(normalized);
  const invite = await env.DB.prepare(
    "SELECT id, owner_user_id, status, expires_at_ms FROM invites WHERE code_hash = ?",
  )
    .bind(codeHash)
    .first<{ id: string; owner_user_id: string; status: string; expires_at_ms: number }>();

  if (!invite) {
    throw new ApiError(404, "invite_not_found", "Invite code not found");
  }
  if (invite.expires_at_ms <= nowMs || invite.status === "expired" || invite.status === "revoked") {
    throw new ApiError(410, "invite_expired", "Invite code has expired");
  }
  if (invite.status !== "open") {
    throw new ApiError(409, "invite_already_used", "Invite code has already been claimed");
  }
  if (invite.owner_user_id === auth.userId) {
    throw new ApiError(400, "self_invite", "You cannot pair with your own account");
  }

  if ((await countActiveLinks(env, auth.userId)) >= SERVICE_LIMITS.maxActiveLinksPerAccount) {
    throw new ApiError(409, "link_limit_reached", "Your account reached the maximum active partner limit");
  }
  if ((await countActiveLinks(env, invite.owner_user_id)) >= SERVICE_LIMITS.maxActiveLinksPerAccount) {
    throw new ApiError(409, "owner_link_limit_reached", "The owner reached the maximum active partner limit");
  }

  const linkId = crypto.randomUUID();
  await env.DB.batch([
    env.DB.prepare(
      "UPDATE invites SET status = 'claimed', claimed_by_user_id = ?, updated_at_ms = ? WHERE id = ?",
    ).bind(auth.userId, nowMs, invite.id),
    env.DB.prepare(
      `INSERT INTO partner_links
        (id, owner_user_id, partner_user_id, status, apply_mode, created_at_ms, updated_at_ms)
       VALUES (?, ?, ?, 'pending_owner_approval', 'propose', ?, ?)
       ON CONFLICT(owner_user_id, partner_user_id) DO UPDATE SET
         status = 'pending_owner_approval',
         apply_mode = 'propose',
         can_view_meds = 1,
         can_manage_meds = 0,
         can_view_water = 1,
         can_manage_water_settings = 0,
         can_view_logs = 1,
         can_log_on_behalf = 0,
         can_receive_alerts = 1,
         revoked_at_ms = NULL,
         updated_at_ms = excluded.updated_at_ms`,
    ).bind(linkId, invite.owner_user_id, auth.userId, nowMs, nowMs),
  ]);

  const savedLink = await env.DB.prepare(
    "SELECT id FROM partner_links WHERE owner_user_id = ? AND partner_user_id = ?",
  )
    .bind(invite.owner_user_id, auth.userId)
    .first<{ id: string }>();

  const hub = env.OWNER_HUB.getByName(invite.owner_user_id);
  const rev = await hub.currentRev();
  await emitAlert(env, {
    ownerUserId: invite.owner_user_id,
    recipientUserId: invite.owner_user_id,
    linkId: savedLink?.id ?? linkId,
    alertType: "partner_claimed",
    dedupKey: `claim:${invite.id}`,
    title: "Partner request waiting",
    body: `${auth.displayName} claimed your invite code. Tap to review permissions.`,
    redactedBody: "New partner request awaiting approval.",
    rev,
    nowMs,
  });

  return commitIdempotency(
    env.DB,
    auth.userId,
    idem,
    201,
    { linkId: savedLink?.id ?? linkId, status: "pending_owner_approval" },
    nowMs,
  );
}

export async function handleListLinks(env: Env, auth: AuthenticatedContext): Promise<Response> {
  const rows = await env.DB.prepare(
    `SELECT l.*,
            o.display_name AS owner_display_name, o.timezone_id AS owner_timezone_id,
            p.display_name AS partner_display_name, p.timezone_id AS partner_timezone_id
     FROM partner_links l
     JOIN users o ON o.id = l.owner_user_id
     JOIN users p ON p.id = l.partner_user_id
     WHERE (l.owner_user_id = ? OR l.partner_user_id = ?) AND l.status <> 'revoked'
     ORDER BY l.updated_at_ms DESC`,
  )
    .bind(auth.userId, auth.userId)
    .all<
      LinkRow & {
        owner_display_name: string;
        owner_timezone_id: string;
        partner_display_name: string;
        partner_timezone_id: string;
      }
    >();

  return jsonOk({
    links: rows.results.map((r) => ({
      id: r.id,
      ownerUserId: r.owner_user_id,
      partnerUserId: r.partner_user_id,
      direction: r.owner_user_id === auth.userId ? "outgoing_owner" : "incoming_partner",
      ownerDisplayName: r.owner_display_name,
      ownerTimezoneId: r.owner_timezone_id,
      partnerDisplayName: r.partner_display_name,
      partnerTimezoneId: r.partner_timezone_id,
      status: r.status,
      applyMode: r.apply_mode,
      scopes: {
        canViewMeds: r.can_view_meds === 1,
        canManageMeds: r.can_manage_meds === 1,
        canViewWater: r.can_view_water === 1,
        canManageWaterSettings: r.can_manage_water_settings === 1,
        canViewLogs: r.can_view_logs === 1,
        canLogOnBehalf: r.can_log_on_behalf === 1,
        canReceiveAlerts: r.can_receive_alerts === 1,
      },
      alertPrefs: {
        notifyMissedCritical: r.notify_missed_critical === 1,
        notifyMissedStandard: r.notify_missed_standard === 1,
        notifyHydrationDeficit: r.notify_hydration_deficit === 1,
        notifyLowStock: r.notify_low_stock === 1,
        notifyDoseActivity: r.notify_dose_activity === 1,
      },
      receiverPriority: r.receiver_priority,
      receiverMuted: r.receiver_muted === 1,
      quietStartHhmm: r.quiet_start_hhmm,
      quietEndHhmm: r.quiet_end_hhmm,
      updatedAtMs: r.updated_at_ms,
    })),
  });
}

function asFlag(raw: unknown, fallback: number): number {
  if (typeof raw === "boolean") return raw ? 1 : 0;
  return fallback;
}

export async function handleApproveLink(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  linkId: string,
  nowMs: number,
): Promise<Response> {
  const { body, rawText } = await readJsonBody<{
    applyMode?: "propose" | "direct";
    scopes?: Record<string, unknown>;
  }>(request, 4_096);
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const link = await env.DB.prepare("SELECT * FROM partner_links WHERE id = ?")
    .bind(linkId)
    .first<LinkRow>();
  if (!link) throw new ApiError(404, "link_not_found", "Partner link not found");
  if (link.owner_user_id !== auth.userId) {
    throw new ApiError(403, "forbidden", "Only the owner can approve this link");
  }
  if (link.status === "revoked") {
    throw new ApiError(410, "pair_revoked", "Partner link was revoked");
  }

  const applyMode = body.applyMode === "direct" ? "direct" : "propose";
  const s = body.scopes ?? {};
  await env.DB.prepare(
    `UPDATE partner_links SET
      status = 'active',
      apply_mode = ?,
      can_view_meds = ?,
      can_manage_meds = ?,
      can_view_water = ?,
      can_manage_water_settings = ?,
      can_view_logs = ?,
      can_log_on_behalf = ?,
      can_receive_alerts = ?,
      updated_at_ms = ?
     WHERE id = ?`,
  )
    .bind(
      applyMode,
      asFlag(s["canViewMeds"], 1),
      asFlag(s["canManageMeds"], 0),
      asFlag(s["canViewWater"], 1),
      asFlag(s["canManageWaterSettings"], 0),
      asFlag(s["canViewLogs"], 1),
      asFlag(s["canLogOnBehalf"], 0),
      asFlag(s["canReceiveAlerts"], 1),
      nowMs,
      linkId,
    )
    .run();

  await writeAuditLog(env, {
    ownerUserId: auth.userId,
    actorUserId: auth.userId,
    actorDisplayName: auth.displayName,
    entityType: "partner_link",
    entityId: linkId,
    action: "approve",
    after: { applyMode, scopes: s },
    nowMs,
  });

  const rev = await env.OWNER_HUB.getByName(auth.userId).currentRev();
  await emitAlert(env, {
    ownerUserId: auth.userId,
    recipientUserId: link.partner_user_id,
    linkId,
    alertType: "partner_approved",
    dedupKey: `approved:${linkId}:${nowMs}`,
    title: "Partner link approved",
    body: `${auth.displayName} approved your partner link.`,
    redactedBody: "Partner link approved.",
    rev,
    nowMs,
  });

  return commitIdempotency(env.DB, auth.userId, idem, 200, { ok: true, linkId, status: "active" }, nowMs);
}

export async function handlePatchLink(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  linkId: string,
  nowMs: number,
): Promise<Response> {
  const { body } = await readJsonBody<{
    applyMode?: "propose" | "direct";
    scopes?: Record<string, unknown>;
    alertPrefs?: Record<string, unknown>;
    receiverPriority?: "standard" | "urgent";
    receiverMuted?: boolean;
    quietStartHhmm?: string | null;
    quietEndHhmm?: string | null;
  }>(request, 4_096);

  const link = await env.DB.prepare("SELECT * FROM partner_links WHERE id = ?")
    .bind(linkId)
    .first<LinkRow>();
  if (!link) throw new ApiError(404, "link_not_found", "Partner link not found");
  if (link.status === "revoked") throw new ApiError(410, "pair_revoked", "Partner link was revoked");

  const isOwner = link.owner_user_id === auth.userId;
  const isPartner = link.partner_user_id === auth.userId;
  if (!isOwner && !isPartner) throw new ApiError(403, "forbidden", "Not part of this partner link");

  if (isOwner) {
    const s = body.scopes ?? {};
    const applyMode =
      body.applyMode === "direct" || body.applyMode === "propose" ? body.applyMode : link.apply_mode;
    await env.DB.prepare(
      `UPDATE partner_links SET
        apply_mode = ?,
        can_view_meds = ?,
        can_manage_meds = ?,
        can_view_water = ?,
        can_manage_water_settings = ?,
        can_view_logs = ?,
        can_log_on_behalf = ?,
        can_receive_alerts = ?,
        updated_at_ms = ?
       WHERE id = ?`,
    )
      .bind(
        applyMode,
        asFlag(s["canViewMeds"], link.can_view_meds),
        asFlag(s["canManageMeds"], link.can_manage_meds),
        asFlag(s["canViewWater"], link.can_view_water),
        asFlag(s["canManageWaterSettings"], link.can_manage_water_settings),
        asFlag(s["canViewLogs"], link.can_view_logs),
        asFlag(s["canLogOnBehalf"], link.can_log_on_behalf),
        asFlag(s["canReceiveAlerts"], link.can_receive_alerts),
        nowMs,
        linkId,
      )
      .run();
    await writeAuditLog(env, {
      ownerUserId: auth.userId,
      actorUserId: auth.userId,
      actorDisplayName: auth.displayName,
      entityType: "partner_link",
      entityId: linkId,
      action: "update_scopes",
      after: { applyMode, scopes: s },
      nowMs,
    });
  } else {
    const a = body.alertPrefs ?? {};
    const priority =
      body.receiverPriority === "urgent" || body.receiverPriority === "standard"
        ? body.receiverPriority
        : link.receiver_priority;
    const quietStart =
      body.quietStartHhmm === undefined
        ? link.quiet_start_hhmm
        : body.quietStartHhmm === null
          ? null
          : HHMM_REGEX.test(body.quietStartHhmm)
            ? body.quietStartHhmm
            : (() => {
                throw new ApiError(400, "invalid_time", "quietStartHhmm must be HH:mm");
              })();
    const quietEnd =
      body.quietEndHhmm === undefined
        ? link.quiet_end_hhmm
        : body.quietEndHhmm === null
          ? null
          : HHMM_REGEX.test(body.quietEndHhmm)
            ? body.quietEndHhmm
            : (() => {
                throw new ApiError(400, "invalid_time", "quietEndHhmm must be HH:mm");
              })();

    await env.DB.prepare(
      `UPDATE partner_links SET
        notify_missed_critical = ?,
        notify_missed_standard = ?,
        notify_hydration_deficit = ?,
        notify_low_stock = ?,
        notify_dose_activity = ?,
        receiver_priority = ?,
        receiver_muted = ?,
        quiet_start_hhmm = ?,
        quiet_end_hhmm = ?,
        updated_at_ms = ?
       WHERE id = ?`,
    )
      .bind(
        asFlag(a["notifyMissedCritical"], link.notify_missed_critical),
        asFlag(a["notifyMissedStandard"], link.notify_missed_standard),
        asFlag(a["notifyHydrationDeficit"], link.notify_hydration_deficit),
        asFlag(a["notifyLowStock"], link.notify_low_stock),
        asFlag(a["notifyDoseActivity"], link.notify_dose_activity),
        priority,
        asFlag(body.receiverMuted, link.receiver_muted),
        quietStart,
        quietEnd,
        nowMs,
        linkId,
      )
      .run();
  }

  return jsonOk({ ok: true, linkId });
}

export async function handleRevokeLink(
  env: Env,
  auth: AuthenticatedContext,
  linkId: string,
  nowMs: number,
): Promise<Response> {
  const link = await env.DB.prepare("SELECT * FROM partner_links WHERE id = ?")
    .bind(linkId)
    .first<LinkRow>();
  if (!link) throw new ApiError(404, "link_not_found", "Partner link not found");
  if (link.owner_user_id !== auth.userId && link.partner_user_id !== auth.userId) {
    throw new ApiError(403, "forbidden", "Not part of this partner link");
  }

  await env.DB.prepare(
    "UPDATE partner_links SET status = 'revoked', revoked_at_ms = ?, updated_at_ms = ? WHERE id = ?",
  )
    .bind(nowMs, nowMs, linkId)
    .run();

  const peerUserId = link.owner_user_id === auth.userId ? link.partner_user_id : link.owner_user_id;
  const rev = await env.OWNER_HUB.getByName(link.owner_user_id).currentRev();
  await emitAlert(env, {
    ownerUserId: link.owner_user_id,
    recipientUserId: peerUserId,
    linkId: null,
    alertType: "partner_revoked",
    dedupKey: `revoked:${linkId}:${nowMs}`,
    title: "Partner link removed",
    body: `${auth.displayName} disconnected the partner link.`,
    redactedBody: "A partner link was disconnected.",
    rev,
    nowMs,
  });

  await writeAuditLog(env, {
    ownerUserId: link.owner_user_id,
    actorUserId: auth.userId,
    actorDisplayName: auth.displayName,
    entityType: "partner_link",
    entityId: linkId,
    action: "revoke",
    nowMs,
  });

  return jsonOk({ ok: true });
}

export async function handleManualNudge(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  linkId: string,
  nowMs: number,
): Promise<Response> {
  const { body, rawText } = await readJsonBody<{ kind?: "water" | "dose_checkin"; note?: string }>(
    request,
    2_048,
  );
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const link = await env.DB.prepare(
    `SELECT l.*, o.timezone_id AS owner_tz, p.timezone_id AS partner_tz
     FROM partner_links l
     JOIN users o ON o.id = l.owner_user_id
     JOIN users p ON p.id = l.partner_user_id
     WHERE l.id = ?`,
  )
    .bind(linkId)
    .first<LinkRow & { owner_tz: string; partner_tz: string }>();
  if (!link) throw new ApiError(404, "link_not_found", "Partner link not found");
  if (link.status === "revoked") throw new ApiError(410, "pair_revoked", "Partner link was revoked");
  if (link.status !== "active") throw new ApiError(403, "link_pending", "Partner link is not active");
  if (link.owner_user_id !== auth.userId && link.partner_user_id !== auth.userId) {
    throw new ApiError(403, "forbidden", "Not part of this partner link");
  }

  const hub = env.OWNER_HUB.getByName(link.owner_user_id);
  const quota = await hub.consumeNudgeQuota(linkId, nowMs);
  if (!quota.allowed) {
    throw new ApiError(429, "nudge_rate_limited", "Hourly nudge limit reached for this pair", {
      retryAfterSeconds: quota.retryAfterSeconds ?? 300,
    });
  }

  const recipientUserId =
    link.owner_user_id === auth.userId ? link.partner_user_id : link.owner_user_id;
  const recipientTz =
    link.owner_user_id === auth.userId ? link.partner_tz : link.owner_tz;
  const kindLabel = body.kind === "water" ? "drink some water" : "check in on your dose";
  const rev = await hub.currentRev();

  const alertId = await emitAlert(env, {
    ownerUserId: link.owner_user_id,
    recipientUserId,
    linkId,
    alertType: "manual_nudge",
    dedupKey: `nudge:${idem.key}`,
    title: `Check-in from ${auth.displayName}`,
    body: `${auth.displayName} sent a reminder to ${kindLabel}.`,
    redactedBody: `Check-in from ${auth.displayName}.`,
    rev,
    nowMs,
    respectQuietHours: { recipientTimezoneId: recipientTz, link },
  });

  return commitIdempotency(env.DB, auth.userId, idem, 201, { ok: true, alertId }, nowMs);
}
