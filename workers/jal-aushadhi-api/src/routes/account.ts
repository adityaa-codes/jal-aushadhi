import {
  EMAIL_REGEX,
  isValidTimeZone,
  normalizeEmail,
  sanitizeDisplayText,
} from "../bounds";
import { verifyPassword } from "../crypto";
import type { AuthenticatedContext, Env } from "../env";
import { ApiError, jsonOk } from "../errors";
import { readJsonBody } from "../http";

export async function handleGetMe(env: Env, auth: AuthenticatedContext): Promise<Response> {
  const devices = await env.DB.prepare(
    "SELECT id, platform, device_label, app_version, last_seen_at_ms, created_at_ms FROM devices WHERE user_id = ? AND revoked_at_ms IS NULL",
  )
    .bind(auth.userId)
    .all();

  return jsonOk({
    user: {
      id: auth.userId,
      email: auth.email,
      displayName: auth.displayName,
      timezoneId: auth.timezoneId,
    },
    devices: devices.results,
  });
}

export async function handlePatchMe(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  nowMs: number,
): Promise<Response> {
  const { body } = await readJsonBody<{
    displayName?: string;
    timezoneId?: string;
    fcmToken?: string | null;
    deviceLabel?: string;
  }>(request, 8_192);

  let nextName = auth.displayName;
  let nextTz = auth.timezoneId;
  let tzChanged = false;

  if (body.displayName !== undefined) {
    if (typeof body.displayName !== "string") {
      throw new ApiError(400, "invalid_display_name", "displayName must be a string");
    }
    const clean = sanitizeDisplayText(body.displayName, 64);
    if (!clean) {
      throw new ApiError(400, "invalid_display_name", "displayName cannot be empty");
    }
    nextName = clean;
  }

  if (body.timezoneId !== undefined) {
    if (typeof body.timezoneId !== "string" || !isValidTimeZone(body.timezoneId)) {
      throw new ApiError(400, "invalid_timezone", "timezoneId must be a valid IANA timezone");
    }
    if (body.timezoneId !== auth.timezoneId) {
      nextTz = body.timezoneId;
      tzChanged = true;
    }
  }

  await env.DB.prepare(
    "UPDATE users SET display_name = ?, timezone_id = ?, updated_at_ms = ? WHERE id = ?",
  )
    .bind(nextName, nextTz, nowMs, auth.userId)
    .run();

  if (body.fcmToken !== undefined || body.deviceLabel !== undefined) {
    const cleanToken =
      body.fcmToken === null
        ? null
        : typeof body.fcmToken === "string"
          ? body.fcmToken.trim().slice(0, 512) || null
          : undefined;
    if (cleanToken !== undefined) {
      await env.DB.prepare("UPDATE devices SET fcm_token = ?, last_seen_at_ms = ? WHERE id = ?")
        .bind(cleanToken, nowMs, auth.deviceId)
        .run();
    }
    if (typeof body.deviceLabel === "string" && body.deviceLabel.trim()) {
      await env.DB.prepare("UPDATE devices SET device_label = ?, last_seen_at_ms = ? WHERE id = ?")
        .bind(sanitizeDisplayText(body.deviceLabel, 64), nowMs, auth.deviceId)
        .run();
    }
  }

  if (tzChanged) {
    await env.DB.prepare("UPDATE hydration_profiles SET timezone_id = ?, updated_at_ms = ? WHERE owner_user_id = ?")
      .bind(nextTz, nowMs, auth.userId)
      .run();
    const hub = env.OWNER_HUB.getByName(auth.userId);
    await hub.syncHydrationSchedule(auth.userId, nowMs);
    const meds = await env.DB.prepare(
      "SELECT id FROM medicines WHERE owner_user_id = ? AND deleted_at_ms IS NULL AND is_active = 1",
    )
      .bind(auth.userId)
      .all<{ id: string }>();
    for (const m of meds.results) {
      await hub.syncMedicineSchedule(auth.userId, m.id, nowMs);
    }
  }

  return jsonOk({
    user: { id: auth.userId, email: auth.email, displayName: nextName, timezoneId: nextTz },
  });
}

export async function handleChangeEmail(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  nowMs: number,
): Promise<Response> {
  const { body } = await readJsonBody<{ currentPassword?: string; newEmail?: string }>(request, 4_096);
  const newEmail = typeof body.newEmail === "string" ? normalizeEmail(body.newEmail) : "";
  const currentPassword = typeof body.currentPassword === "string" ? body.currentPassword : "";
  if (!EMAIL_REGEX.test(newEmail) || newEmail.length > 160 || newEmail === auth.email) {
    throw new ApiError(400, "invalid_email", "Provide a different valid email address");
  }
  if (!currentPassword) {
    throw new ApiError(400, "invalid_password", "Current password is required");
  }

  const user = await env.DB.prepare(
    "SELECT password_hash, password_salt, password_iterations FROM users WHERE id = ? AND deleted_at_ms IS NULL",
  )
    .bind(auth.userId)
    .first<{ password_hash: string; password_salt: string; password_iterations: number }>();
  if (!user) {
    throw new ApiError(404, "user_not_found", "Account not found");
  }

  const ok = await verifyPassword(
    env.PASSWORD_PEPPER,
    currentPassword,
    user.password_hash,
    user.password_salt,
    user.password_iterations,
  );
  if (!ok) {
    throw new ApiError(401, "invalid_credentials", "Current password is incorrect");
  }

  const existing = await env.DB.prepare(
    "SELECT id FROM users WHERE email_normalized = ? AND deleted_at_ms IS NULL",
  )
    .bind(newEmail)
    .first<{ id: string }>();
  if (existing) {
    throw new ApiError(409, "email_in_use", "That email is already registered");
  }

  // Keep the current device signed in and revoke every other active session/device.
  await env.DB.batch([
    env.DB.prepare("UPDATE users SET email_normalized = ?, updated_at_ms = ? WHERE id = ?").bind(
      newEmail,
      nowMs,
      auth.userId,
    ),
    env.DB.prepare(
      "UPDATE sessions SET revoked_at_ms = ? WHERE user_id = ? AND id <> ? AND revoked_at_ms IS NULL",
    ).bind(nowMs, auth.userId, auth.sessionId),
    env.DB.prepare(
      "UPDATE devices SET fcm_token = NULL, revoked_at_ms = ? WHERE user_id = ? AND id <> ? AND revoked_at_ms IS NULL",
    ).bind(nowMs, auth.userId, auth.deviceId),
  ]);

  return jsonOk({ ok: true, email: newEmail });
}

export async function handleExportAccount(env: Env, auth: AuthenticatedContext): Promise<Response> {
  const [user, hydration, meds, doseLogs, waterLogs, links, auditLogs] = await Promise.all([
    env.DB.prepare("SELECT id, email_normalized, display_name, timezone_id, created_at_ms FROM users WHERE id = ?")
      .bind(auth.userId)
      .first(),
    env.DB.prepare("SELECT * FROM hydration_profiles WHERE owner_user_id = ?")
      .bind(auth.userId)
      .first(),
    env.DB.prepare("SELECT * FROM medicines WHERE owner_user_id = ?").bind(auth.userId).all(),
    env.DB.prepare("SELECT * FROM dose_logs WHERE owner_user_id = ?").bind(auth.userId).all(),
    env.DB.prepare("SELECT * FROM water_logs WHERE owner_user_id = ?").bind(auth.userId).all(),
    env.DB.prepare("SELECT * FROM partner_links WHERE owner_user_id = ? OR partner_user_id = ?")
      .bind(auth.userId, auth.userId)
      .all(),
    env.DB.prepare("SELECT * FROM audit_logs WHERE owner_user_id = ?").bind(auth.userId).all(),
  ]);

  return jsonOk({
    schema: "jal_aushadhi_cloud_export_v1",
    exportedAtMs: Date.now(),
    user,
    hydrationProfile: hydration,
    medicines: meds.results,
    doseLogs: doseLogs.results,
    waterLogs: waterLogs.results,
    partnerLinks: links.results,
    auditLogs: auditLogs.results,
  });
}

export async function handleDeleteAccount(env: Env, auth: AuthenticatedContext): Promise<Response> {
  const hub = env.OWNER_HUB.getByName(auth.userId);
  await hub.purgeAll();
  await env.DB.prepare("DELETE FROM users WHERE id = ?").bind(auth.userId).run();
  return jsonOk({ ok: true });
}
