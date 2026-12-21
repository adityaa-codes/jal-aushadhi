import {
  EMAIL_REGEX,
  SERVICE_LIMITS,
  isValidTimeZone,
  normalizeEmail,
  sanitizeDisplayText,
} from "../bounds";
import { hmacSha256Hex, randomOtpCode, randomToken, sha256Hex, timingSafeEqualString } from "../crypto";
import { sendEmailChangedAlert, sendOtpEmail } from "../email";
import type { AuthenticatedContext, Env } from "../env";
import { ApiError, jsonOk } from "../errors";
import { checkRateLimit, readJsonBody } from "../http";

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

export async function handleRequestEmailChange(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  nowMs: number,
): Promise<Response> {
  const { body } = await readJsonBody<{ newEmail?: string }>(request, 4_096);
  const newEmail = typeof body.newEmail === "string" ? normalizeEmail(body.newEmail) : "";
  if (!EMAIL_REGEX.test(newEmail) || newEmail === auth.email) {
    throw new ApiError(400, "invalid_email", "Provide a different valid email address");
  }

  const existing = await env.DB.prepare(
    "SELECT id FROM users WHERE email_normalized = ? AND deleted_at_ms IS NULL",
  )
    .bind(newEmail)
    .first<{ id: string }>();
  if (existing) {
    throw new ApiError(409, "email_in_use", "That email is already registered");
  }

  await checkRateLimit(
    env.DB,
    `email_change:${auth.userId}`,
    SERVICE_LIMITS.otpRatePerEmailPerHour,
    60 * 60 * 1000,
    nowMs,
  );

  const clientIp = request.headers.get("CF-Connecting-IP") ?? "unknown";
  const ipHash = await sha256Hex(clientIp);
  const challengeId = crypto.randomUUID();
  const code = randomOtpCode(SERVICE_LIMITS.otpLength);
  const codeHash = await hmacSha256Hex(env.OTP_PEPPER, `${challengeId}:${code}`);

  await env.DB.prepare(
    `INSERT INTO otp_challenges (id, email_normalized, purpose, user_id, code_hash, attempts, expires_at_ms, request_ip_hash, created_at_ms)
     VALUES (?, ?, 'change_email', ?, ?, 0, ?, ?, ?)`,
  )
    .bind(challengeId, newEmail, auth.userId, codeHash, nowMs + SERVICE_LIMITS.otpTtlMs, ipHash, nowMs)
    .run();

  await sendOtpEmail(env, newEmail, code, "change_email");
  return jsonOk({ challengeId, expiresInSeconds: Math.floor(SERVICE_LIMITS.otpTtlMs / 1000) });
}

export async function handleVerifyEmailChange(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  nowMs: number,
): Promise<Response> {
  const { body } = await readJsonBody<{ challengeId?: string; newEmail?: string; code?: string }>(request, 4_096);
  const challengeId = typeof body.challengeId === "string" ? body.challengeId.trim() : "";
  const newEmail = typeof body.newEmail === "string" ? normalizeEmail(body.newEmail) : "";
  const code = typeof body.code === "string" ? body.code.trim() : "";

  const challenge = await env.DB.prepare(
    `SELECT id, code_hash, attempts, expires_at_ms, consumed_at_ms
     FROM otp_challenges
     WHERE id = ? AND email_normalized = ? AND purpose = 'change_email' AND user_id = ?`,
  )
    .bind(challengeId, newEmail, auth.userId)
    .first<{
      id: string;
      code_hash: string;
      attempts: number;
      expires_at_ms: number;
      consumed_at_ms: number | null;
    }>();

  if (!challenge || challenge.consumed_at_ms !== null || challenge.expires_at_ms <= nowMs) {
    throw new ApiError(401, "otp_invalid", "Verification code is invalid or expired");
  }
  if (challenge.attempts >= SERVICE_LIMITS.otpMaxAttempts) {
    throw new ApiError(429, "otp_attempts_exceeded", "Too many wrong attempts");
  }
  const expectedHash = await hmacSha256Hex(env.OTP_PEPPER, `${challenge.id}:${code}`);
  if (!timingSafeEqualString(expectedHash, challenge.code_hash)) {
    await env.DB.prepare("UPDATE otp_challenges SET attempts = attempts + 1 WHERE id = ?")
      .bind(challenge.id)
      .run();
    throw new ApiError(401, "otp_invalid", "Incorrect verification code");
  }

  const revokeToken = randomToken(32);
  const revokeTokenHash = await sha256Hex(revokeToken);
  const oldEmail = auth.email;

  await env.DB.batch([
    env.DB.prepare("UPDATE otp_challenges SET consumed_at_ms = ? WHERE id = ?").bind(nowMs, challenge.id),
    env.DB.prepare("UPDATE users SET email_normalized = ?, updated_at_ms = ? WHERE id = ?").bind(
      newEmail,
      nowMs,
      auth.userId,
    ),
    env.DB.prepare(
      `INSERT INTO security_action_tokens (id, user_id, action, token_hash, expires_at_ms, created_at_ms)
       VALUES (?, ?, 'revoke_all_sessions', ?, ?, ?)`,
    ).bind(crypto.randomUUID(), auth.userId, revokeTokenHash, nowMs + SERVICE_LIMITS.securityTokenTtlMs, nowMs),
  ]);

  await sendEmailChangedAlert(env, oldEmail, newEmail, revokeToken);
  return jsonOk({ ok: true, email: newEmail });
}

export async function handleRevokeAllSessions(
  token: string,
  env: Env,
  nowMs: number,
): Promise<Response> {
  if (!token) {
    throw new ApiError(400, "missing_token", "Security token is required");
  }
  const hash = await sha256Hex(token);
  const row = await env.DB.prepare(
    "SELECT id, user_id, expires_at_ms, used_at_ms FROM security_action_tokens WHERE token_hash = ? AND action = 'revoke_all_sessions'",
  )
    .bind(hash)
    .first<{ id: string; user_id: string; expires_at_ms: number; used_at_ms: number | null }>();

  if (!row || row.used_at_ms !== null || row.expires_at_ms <= nowMs) {
    throw new ApiError(401, "token_invalid", "Security link is invalid or expired");
  }

  await env.DB.batch([
    env.DB.prepare("UPDATE security_action_tokens SET used_at_ms = ? WHERE id = ?").bind(nowMs, row.id),
    env.DB.prepare("UPDATE sessions SET revoked_at_ms = ? WHERE user_id = ? AND revoked_at_ms IS NULL").bind(
      nowMs,
      row.user_id,
    ),
    env.DB.prepare("UPDATE devices SET fcm_token = NULL, revoked_at_ms = ? WHERE user_id = ? AND revoked_at_ms IS NULL").bind(
      nowMs,
      row.user_id,
    ),
  ]);

  return jsonOk({ ok: true, message: "All active sessions have been revoked." });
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
