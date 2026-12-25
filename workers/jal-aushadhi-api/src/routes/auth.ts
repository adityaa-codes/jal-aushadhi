import {
  EMAIL_REGEX,
  SERVICE_LIMITS,
  isValidTimeZone,
  normalizeEmail,
  sanitizeDisplayText,
} from "../bounds";
import {
  hashPassword,
  hashRecoveryCode,
  normalizeRecoveryCode,
  randomRecoveryCode,
  randomToken,
  sha256Hex,
  signAccessToken,
  timingSafeEqualString,
  verifyPassword,
} from "../crypto";
import type { Env } from "../env";
import { ApiError, jsonOk } from "../errors";
import { checkRateLimit, readJsonBody } from "../http";

function validatePassword(raw: unknown): string {
  if (typeof raw !== "string") {
    throw new ApiError(400, "invalid_password", "Password is required");
  }
  if (raw.length < SERVICE_LIMITS.minPasswordLength) {
    throw new ApiError(
      400,
      "password_too_short",
      `Password must be at least ${SERVICE_LIMITS.minPasswordLength} characters`,
    );
  }
  if (raw.length > SERVICE_LIMITS.maxPasswordLength) {
    throw new ApiError(
      400,
      "password_too_long",
      `Password must be at most ${SERVICE_LIMITS.maxPasswordLength} characters`,
    );
  }
  return raw;
}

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

async function createDevice(
  env: Env,
  request: Request,
  userId: string,
  body: { deviceLabel?: string; appVersion?: string; fcmToken?: string },
  nowMs: number,
): Promise<string> {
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
    .bind(deviceId, userId, deviceLabel, fcmToken, appVersion, nowMs, nowMs)
    .run();
  return deviceId;
}

export async function handleRegister(request: Request, env: Env, nowMs: number): Promise<Response> {
  const { body } = await readJsonBody<{
    email?: string;
    password?: string;
    displayName?: string;
    timezoneId?: string;
    deviceLabel?: string;
    appVersion?: string;
    fcmToken?: string;
  }>(request, 8_192);

  const email = typeof body.email === "string" ? normalizeEmail(body.email) : "";
  if (!EMAIL_REGEX.test(email) || email.length > 160) {
    throw new ApiError(400, "invalid_email", "Provide a valid email address");
  }
  const password = validatePassword(body.password);

  const clientIp = request.headers.get("CF-Connecting-IP") ?? "unknown";
  const ipHash = await sha256Hex(clientIp);
  await checkRateLimit(
    env.DB,
    `auth:register:ip:${ipHash}`,
    SERVICE_LIMITS.authRegisterRatePerIpPerHour,
    60 * 60 * 1000,
    nowMs,
  );

  const existing = await env.DB.prepare(
    "SELECT id FROM users WHERE email_normalized = ? AND deleted_at_ms IS NULL",
  )
    .bind(email)
    .first<{ id: string }>();
  if (existing) {
    throw new ApiError(409, "email_in_use", "An account with that email already exists");
  }

  const displayName =
    typeof body.displayName === "string" && body.displayName.trim()
      ? sanitizeDisplayText(body.displayName, 64)
      : sanitizeDisplayText(email.split("@")[0] ?? "User", 64) || "User";
  const timezoneId =
    typeof body.timezoneId === "string" && isValidTimeZone(body.timezoneId)
      ? body.timezoneId
      : "UTC";

  const userId = crypto.randomUUID();
  const recoveryCode = randomRecoveryCode();
  const [pw, recoveryHash] = await Promise.all([
    hashPassword(env.PASSWORD_PEPPER, password, undefined, SERVICE_LIMITS.passwordPbkdf2Iterations),
    hashRecoveryCode(env.PASSWORD_PEPPER, userId, recoveryCode),
  ]);

  try {
    await env.DB.prepare(
      `INSERT INTO users (
        id, email_normalized, display_name, timezone_id,
        password_hash, password_salt, password_iterations, recovery_code_hash, password_updated_at_ms,
        created_at_ms, updated_at_ms
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    )
      .bind(
        userId,
        email,
        displayName,
        timezoneId,
        pw.hashHex,
        pw.saltHex,
        pw.iterations,
        recoveryHash,
        nowMs,
        nowMs,
        nowMs,
      )
      .run();
  } catch (err) {
    if (String(err).includes("UNIQUE constraint failed")) {
      throw new ApiError(409, "email_in_use", "An account with that email already exists");
    }
    throw err;
  }

  const deviceId = await createDevice(env, request, userId, body, nowMs);
  const tokens = await issueSessionTokens(env, { userId, deviceId, nowMs });

  return jsonOk(
    {
      ...tokens,
      deviceId,
      isNewUser: true,
      recoveryCode,
      user: {
        id: userId,
        email,
        displayName,
        timezoneId,
      },
    },
    201,
  );
}

export async function handleLogin(request: Request, env: Env, nowMs: number): Promise<Response> {
  const { body } = await readJsonBody<{
    email?: string;
    password?: string;
    deviceLabel?: string;
    appVersion?: string;
    fcmToken?: string;
  }>(request, 8_192);

  const email = typeof body.email === "string" ? normalizeEmail(body.email) : "";
  const password = typeof body.password === "string" ? body.password : "";
  if (!EMAIL_REGEX.test(email) || email.length > 160 || !password) {
    throw new ApiError(400, "invalid_credentials", "Provide a valid email and password");
  }

  const clientIp = request.headers.get("CF-Connecting-IP") ?? "unknown";
  const ipHash = await sha256Hex(clientIp);
  await checkRateLimit(
    env.DB,
    `auth:login:ip:${ipHash}`,
    SERVICE_LIMITS.authLoginRatePerIpPerHour,
    60 * 60 * 1000,
    nowMs,
  );
  await checkRateLimit(
    env.DB,
    `auth:login:email:${email}`,
    SERVICE_LIMITS.authLoginRatePerEmailPerHour,
    60 * 60 * 1000,
    nowMs,
  );

  const user = await env.DB.prepare(
    `SELECT id, email_normalized, display_name, timezone_id, password_hash, password_salt, password_iterations
     FROM users WHERE email_normalized = ? AND deleted_at_ms IS NULL`,
  )
    .bind(email)
    .first<{
      id: string;
      email_normalized: string;
      display_name: string;
      timezone_id: string;
      password_hash: string;
      password_salt: string;
      password_iterations: number;
    }>();

  if (!user) {
    // Run equivalent PBKDF2 work so missing emails do not return faster.
    await hashPassword(
      env.PASSWORD_PEPPER,
      password,
      "00000000000000000000000000000000",
      SERVICE_LIMITS.passwordPbkdf2Iterations,
    );
    throw new ApiError(401, "invalid_credentials", "Incorrect email or password");
  }

  const ok = await verifyPassword(
    env.PASSWORD_PEPPER,
    password,
    user.password_hash,
    user.password_salt,
    user.password_iterations,
  );
  if (!ok) {
    throw new ApiError(401, "invalid_credentials", "Incorrect email or password");
  }

  const deviceId = await createDevice(env, request, user.id, body, nowMs);
  const tokens = await issueSessionTokens(env, { userId: user.id, deviceId, nowMs });

  return jsonOk({
    ...tokens,
    deviceId,
    isNewUser: false,
    user: {
      id: user.id,
      email: user.email_normalized,
      displayName: user.display_name,
      timezoneId: user.timezone_id,
    },
  });
}

export async function handleResetPassword(
  request: Request,
  env: Env,
  nowMs: number,
): Promise<Response> {
  const { body } = await readJsonBody<{
    email?: string;
    recoveryCode?: string;
    newPassword?: string;
  }>(request, 4_096);

  const email = typeof body.email === "string" ? normalizeEmail(body.email) : "";
  const normalizedCode =
    typeof body.recoveryCode === "string" ? normalizeRecoveryCode(body.recoveryCode) : "";
  if (!EMAIL_REGEX.test(email) || email.length > 160 || normalizedCode.length !== 16) {
    throw new ApiError(400, "invalid_recovery_request", "Valid email and 16-character recovery code are required");
  }
  const newPassword = validatePassword(body.newPassword);

  const clientIp = request.headers.get("CF-Connecting-IP") ?? "unknown";
  const ipHash = await sha256Hex(clientIp);
  await checkRateLimit(
    env.DB,
    `auth:reset:ip:${ipHash}`,
    SERVICE_LIMITS.authResetRatePerIpPerHour,
    60 * 60 * 1000,
    nowMs,
  );
  await checkRateLimit(
    env.DB,
    `auth:reset:email:${email}`,
    SERVICE_LIMITS.authResetRatePerEmailPerHour,
    60 * 60 * 1000,
    nowMs,
  );

  const user = await env.DB.prepare(
    "SELECT id, recovery_code_hash FROM users WHERE email_normalized = ? AND deleted_at_ms IS NULL",
  )
    .bind(email)
    .first<{ id: string; recovery_code_hash: string }>();

  if (!user || !user.recovery_code_hash) {
    throw new ApiError(401, "invalid_recovery_code", "Invalid email or recovery code");
  }

  const expectedHash = await hashRecoveryCode(env.PASSWORD_PEPPER, user.id, normalizedCode);
  if (!timingSafeEqualString(expectedHash, user.recovery_code_hash)) {
    throw new ApiError(401, "invalid_recovery_code", "Invalid email or recovery code");
  }

  const nextRecoveryCode = randomRecoveryCode();
  const [nextPw, nextRecoveryHash] = await Promise.all([
    hashPassword(env.PASSWORD_PEPPER, newPassword, undefined, SERVICE_LIMITS.passwordPbkdf2Iterations),
    hashRecoveryCode(env.PASSWORD_PEPPER, user.id, nextRecoveryCode),
  ]);

  await env.DB.batch([
    env.DB.prepare(
      `UPDATE users
       SET password_hash = ?, password_salt = ?, password_iterations = ?,
           recovery_code_hash = ?, password_updated_at_ms = ?, updated_at_ms = ?
       WHERE id = ?`,
    ).bind(
      nextPw.hashHex,
      nextPw.saltHex,
      nextPw.iterations,
      nextRecoveryHash,
      nowMs,
      nowMs,
      user.id,
    ),
    env.DB.prepare("UPDATE sessions SET revoked_at_ms = ? WHERE user_id = ? AND revoked_at_ms IS NULL")
      .bind(nowMs, user.id),
    env.DB.prepare("UPDATE devices SET fcm_token = NULL, revoked_at_ms = ? WHERE user_id = ? AND revoked_at_ms IS NULL")
      .bind(nowMs, user.id),
  ]);

  return jsonOk({ ok: true, recoveryCode: nextRecoveryCode });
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
