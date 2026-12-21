import {
  EMAIL_REGEX,
  SERVICE_LIMITS,
  isValidTimeZone,
  normalizeEmail,
  sanitizeDisplayText,
} from "../bounds";
import {
  hmacSha256Hex,
  randomOtpCode,
  randomToken,
  sha256Hex,
  signAccessToken,
  timingSafeEqualString,
} from "../crypto";
import { sendOtpEmail } from "../email";
import type { Env } from "../env";
import { ApiError, jsonOk } from "../errors";
import { checkRateLimit, readJsonBody } from "../http";

async function issueSessionTokens(
  env: Env,
  params: {
    userId: string;
    deviceId: string;
    nowMs: number;
    rotatedFromId?: string;
  },
): Promise<{ accessToken: string; refreshToken: string; sessionId: string; expiresInSeconds: number }> {
  const sessionId = crypto.randomUUID();
  const refreshToken = randomToken(32);
  const refreshHash = await sha256Hex(refreshToken);

  await env.DB.prepare(
    `INSERT INTO sessions (id, user_id, device_id, refresh_token_hash, expires_at_ms, rotated_from_id, created_at_ms)
     VALUES (?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(
      sessionId,
      params.userId,
      params.deviceId,
      refreshHash,
      params.nowMs + SERVICE_LIMITS.refreshTokenTtlMs,
      params.rotatedFromId ?? null,
      params.nowMs,
    )
    .run();

  const iat = Math.floor(params.nowMs / 1000);
  const exp = iat + Math.floor(SERVICE_LIMITS.accessTokenTtlMs / 1000);
  const accessToken = await signAccessToken(env.JWT_SECRET, {
    sub: params.userId,
    did: params.deviceId,
    sid: sessionId,
    iat,
    exp,
  });

  return {
    accessToken,
    refreshToken,
    sessionId,
    expiresInSeconds: Math.floor(SERVICE_LIMITS.accessTokenTtlMs / 1000),
  };
}

export async function handleRequestOtp(request: Request, env: Env, nowMs: number): Promise<Response> {
  const { body } = await readJsonBody<{ email?: string }>(request, 4_096);
  const email = typeof body.email === "string" ? normalizeEmail(body.email) : "";
  if (!EMAIL_REGEX.test(email) || email.length > 160) {
    throw new ApiError(400, "invalid_email", "Provide a valid email address");
  }

  const clientIp = request.headers.get("CF-Connecting-IP") ?? "unknown";
  const ipHash = await sha256Hex(clientIp);
  await checkRateLimit(env.DB, `otp:ip:${ipHash}`, SERVICE_LIMITS.otpRatePerIpPerHour, 60 * 60 * 1000, nowMs);
  await checkRateLimit(env.DB, `otp:email:${email}`, SERVICE_LIMITS.otpRatePerEmailPerHour, 60 * 60 * 1000, nowMs);

  const recent = await env.DB.prepare(
    "SELECT created_at_ms FROM otp_challenges WHERE email_normalized = ? AND purpose = 'login' ORDER BY created_at_ms DESC LIMIT 1",
  )
    .bind(email)
    .first<{ created_at_ms: number }>();

  if (recent && nowMs - recent.created_at_ms < SERVICE_LIMITS.otpResendCooldownMs) {
    const retryAfterSeconds = Math.ceil(
      (SERVICE_LIMITS.otpResendCooldownMs - (nowMs - recent.created_at_ms)) / 1000,
    );
    throw new ApiError(429, "otp_cooldown", "Wait before requesting another code", {
      retryAfterSeconds,
    });
  }

  const challengeId = crypto.randomUUID();
  const code = randomOtpCode(SERVICE_LIMITS.otpLength);
  const codeHash = await hmacSha256Hex(env.OTP_PEPPER, `${challengeId}:${code}`);

  await env.DB.prepare(
    `INSERT INTO otp_challenges (id, email_normalized, purpose, code_hash, attempts, expires_at_ms, request_ip_hash, created_at_ms)
     VALUES (?, ?, 'login', ?, 0, ?, ?, ?)`,
  )
    .bind(challengeId, email, codeHash, nowMs + SERVICE_LIMITS.otpTtlMs, ipHash, nowMs)
    .run();

  await sendOtpEmail(env, email, code, "login");
  return jsonOk({
    challengeId,
    expiresInSeconds: Math.floor(SERVICE_LIMITS.otpTtlMs / 1000),
    resendAfterSeconds: Math.floor(SERVICE_LIMITS.otpResendCooldownMs / 1000),
  });
}

export async function handleVerifyOtp(request: Request, env: Env, nowMs: number): Promise<Response> {
  const { body } = await readJsonBody<{
    challengeId?: string;
    email?: string;
    code?: string;
    deviceLabel?: string;
    displayName?: string;
    timezoneId?: string;
    appVersion?: string;
    fcmToken?: string;
  }>(request, 8_192);

  const challengeId = typeof body.challengeId === "string" ? body.challengeId.trim() : "";
  const email = typeof body.email === "string" ? normalizeEmail(body.email) : "";
  const code = typeof body.code === "string" ? body.code.trim() : "";
  if (!challengeId || !EMAIL_REGEX.test(email) || !/^\d{6}$/.test(code)) {
    throw new ApiError(400, "invalid_otp_request", "Valid challengeId, email, and 6-digit code are required");
  }

  const challenge = await env.DB.prepare(
    "SELECT id, email_normalized, purpose, code_hash, attempts, expires_at_ms, consumed_at_ms FROM otp_challenges WHERE id = ? AND email_normalized = ? AND purpose = 'login'",
  )
    .bind(challengeId, email)
    .first<{
      id: string;
      email_normalized: string;
      purpose: string;
      code_hash: string;
      attempts: number;
      expires_at_ms: number;
      consumed_at_ms: number | null;
    }>();

  if (!challenge || challenge.consumed_at_ms !== null) {
    throw new ApiError(401, "otp_invalid", "Verification code is invalid or already used");
  }
  if (challenge.expires_at_ms <= nowMs) {
    throw new ApiError(401, "otp_expired", "Verification code expired");
  }
  if (challenge.attempts >= SERVICE_LIMITS.otpMaxAttempts) {
    throw new ApiError(429, "otp_attempts_exceeded", "Too many wrong attempts; request a new code");
  }

  const expectedHash = await hmacSha256Hex(env.OTP_PEPPER, `${challenge.id}:${code}`);
  if (!timingSafeEqualString(expectedHash, challenge.code_hash)) {
    await env.DB.prepare("UPDATE otp_challenges SET attempts = attempts + 1 WHERE id = ?")
      .bind(challenge.id)
      .run();
    throw new ApiError(401, "otp_invalid", "Incorrect verification code");
  }

  await env.DB.prepare("UPDATE otp_challenges SET consumed_at_ms = ? WHERE id = ?")
    .bind(nowMs, challenge.id)
    .run();

  let user = await env.DB.prepare(
    "SELECT id, email_normalized, display_name, timezone_id FROM users WHERE email_normalized = ? AND deleted_at_ms IS NULL",
  )
    .bind(email)
    .first<{ id: string; email_normalized: string; display_name: string; timezone_id: string }>();

  let isNewUser = false;
  if (!user) {
    isNewUser = true;
    const defaultName =
      typeof body.displayName === "string" && body.displayName.trim()
        ? sanitizeDisplayText(body.displayName, 64)
        : sanitizeDisplayText(email.split("@")[0] ?? "User", 64) || "User";
    const tz =
      typeof body.timezoneId === "string" && isValidTimeZone(body.timezoneId)
        ? body.timezoneId
        : "UTC";
    const userId = crypto.randomUUID();
    await env.DB.prepare(
      `INSERT INTO users (id, email_normalized, display_name, timezone_id, created_at_ms, updated_at_ms)
       VALUES (?, ?, ?, ?, ?, ?)`,
    )
      .bind(userId, email, defaultName, tz, nowMs, nowMs)
      .run();
    user = { id: userId, email_normalized: email, display_name: defaultName, timezone_id: tz };
  }

  const deviceId = crypto.randomUUID();
  const deviceLabel =
    typeof body.deviceLabel === "string" && body.deviceLabel.trim()
      ? sanitizeDisplayText(body.deviceLabel, 64)
      : "Android phone";
  const appVersion =
    typeof body.appVersion === "string" && body.appVersion.trim()
      ? sanitizeDisplayText(body.appVersion, 32)
      : request.headers.get("X-Client-Version") ?? "1.2.0";
  const fcmToken =
    typeof body.fcmToken === "string" && body.fcmToken.trim() ? body.fcmToken.trim().slice(0, 512) : null;

  await env.DB.prepare(
    `INSERT INTO devices (id, user_id, platform, device_label, fcm_token, app_version, last_seen_at_ms, created_at_ms)
     VALUES (?, ?, 'android', ?, ?, ?, ?, ?)`,
  )
    .bind(deviceId, user.id, deviceLabel, fcmToken, appVersion, nowMs, nowMs)
    .run();

  const tokens = await issueSessionTokens(env, { userId: user.id, deviceId, nowMs });

  return jsonOk({
    ...tokens,
    deviceId,
    isNewUser,
    user: {
      id: user.id,
      email: user.email_normalized,
      displayName: user.display_name,
      timezoneId: user.timezone_id,
    },
  });
}

export async function handleRefreshToken(request: Request, env: Env, nowMs: number): Promise<Response> {
  const { body } = await readJsonBody<{ refreshToken?: string }>(request, 4_096);
  const rawToken = typeof body.refreshToken === "string" ? body.refreshToken.trim() : "";
  if (!rawToken) {
    throw new ApiError(400, "invalid_request", "refreshToken is required");
  }
  const hash = await sha256Hex(rawToken);
  const session = await env.DB.prepare(
    "SELECT id, user_id, device_id, expires_at_ms, revoked_at_ms FROM sessions WHERE refresh_token_hash = ?",
  )
    .bind(hash)
    .first<{
      id: string;
      user_id: string;
      device_id: string;
      expires_at_ms: number;
      revoked_at_ms: number | null;
    }>();

  if (!session) {
    throw new ApiError(401, "invalid_refresh_token", "Refresh token is invalid");
  }
  if (session.revoked_at_ms !== null) {
    // Reuse detection: revoke all sessions for this user immediately.
    await env.DB.prepare("UPDATE sessions SET revoked_at_ms = ? WHERE user_id = ? AND revoked_at_ms IS NULL")
      .bind(nowMs, session.user_id)
      .run();
    throw new ApiError(401, "refresh_token_reused", "Session chain revoked due to token reuse");
  }
  if (session.expires_at_ms <= nowMs) {
    throw new ApiError(401, "refresh_token_expired", "Refresh token expired");
  }

  await env.DB.prepare("UPDATE sessions SET revoked_at_ms = ? WHERE id = ?")
    .bind(nowMs, session.id)
    .run();
  await env.DB.prepare("UPDATE devices SET last_seen_at_ms = ? WHERE id = ?")
    .bind(nowMs, session.device_id)
    .run();

  const tokens = await issueSessionTokens(env, {
    userId: session.user_id,
    deviceId: session.device_id,
    nowMs,
    rotatedFromId: session.id,
  });
  return jsonOk(tokens);
}

export async function handleLogout(env: Env, sessionId: string, deviceId: string, nowMs: number): Promise<Response> {
  await env.DB.batch([
    env.DB.prepare("UPDATE sessions SET revoked_at_ms = ? WHERE id = ?").bind(nowMs, sessionId),
    env.DB.prepare("UPDATE devices SET fcm_token = NULL, revoked_at_ms = ? WHERE id = ?").bind(nowMs, deviceId),
  ]);
  return jsonOk({ ok: true });
}
