import { SERVICE_LIMITS } from "./bounds";
import { sha256Hex } from "./crypto";
import type { Env } from "./env";
import { ApiError } from "./errors";

export function compareSemVer(a: string, b: string): number {
  const parse = (v: string): [number, number, number] => {
    const clean = v.trim().replace(/^v/i, "").split("+")[0]?.split("-")[0] ?? "0.0.0";
    const parts = clean.split(".").map((p) => Number.parseInt(p, 10) || 0);
    return [parts[0] ?? 0, parts[1] ?? 0, parts[2] ?? 0];
  };
  const [a0, a1, a2] = parse(a);
  const [b0, b1, b2] = parse(b);
  if (a0 !== b0) return a0 < b0 ? -1 : 1;
  if (a1 !== b1) return a1 < b1 ? -1 : 1;
  if (a2 !== b2) return a2 < b2 ? -1 : 1;
  return 0;
}

export function isPartnerModeEnabled(env: Env): boolean {
  return env.PARTNER_MODE_ENABLED.toLowerCase() !== "false";
}

export function assertPartnerModeAndVersion(request: Request, env: Env): void {
  if (!isPartnerModeEnabled(env)) {
    throw new ApiError(503, "partner_mode_paused", env.MAINTENANCE_MESSAGE || "Partner Mode is temporarily paused");
  }
  const clientVersion = request.headers.get("X-Client-Version");
  if (clientVersion && env.MIN_APP_VERSION && compareSemVer(clientVersion, env.MIN_APP_VERSION) < 0) {
    throw new ApiError(426, "upgrade_required", `Minimum app version is ${env.MIN_APP_VERSION}`, {
      minAppVersion: env.MIN_APP_VERSION,
    });
  }
}

export async function readJsonBody<T>(
  request: Request,
  maxBytes: number = SERVICE_LIMITS.maxSyncBatchBytes,
): Promise<{ body: T; rawText: string }> {
  const contentLengthHeader = request.headers.get("Content-Length");
  if (contentLengthHeader) {
    const declared = Number.parseInt(contentLengthHeader, 10);
    if (Number.isFinite(declared) && declared > maxBytes) {
      throw new ApiError(413, "payload_too_large", `Request body exceeds ${maxBytes} bytes`);
    }
  }
  const reader = request.body?.getReader();
  if (!reader) {
    throw new ApiError(400, "invalid_json", "Request body is required");
  }
  const chunks: Uint8Array[] = [];
  let total = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > maxBytes) {
      await reader.cancel();
      throw new ApiError(413, "payload_too_large", `Request body exceeds ${maxBytes} bytes`);
    }
    chunks.push(value);
  }
  const combined = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    combined.set(chunk, offset);
    offset += chunk.byteLength;
  }
  const rawText = new TextDecoder().decode(combined);
  try {
    return { body: JSON.parse(rawText) as T, rawText };
  } catch {
    throw new ApiError(400, "invalid_json", "Request body must be valid JSON");
  }
}

export async function checkRateLimit(
  db: D1Database,
  bucketKey: string,
  limit: number,
  windowMs: number,
  nowMs: number,
): Promise<void> {
  const existing = await db
    .prepare("SELECT window_start_ms, count FROM rate_limits WHERE bucket_key = ?")
    .bind(bucketKey)
    .first<{ window_start_ms: number; count: number }>();

  if (!existing || nowMs - existing.window_start_ms >= windowMs) {
    await db
      .prepare(
        `INSERT INTO rate_limits (bucket_key, window_start_ms, count, expires_at_ms)
         VALUES (?, ?, 1, ?)
         ON CONFLICT(bucket_key) DO UPDATE SET
           window_start_ms = excluded.window_start_ms,
           count = 1,
           expires_at_ms = excluded.expires_at_ms`,
      )
      .bind(bucketKey, nowMs, nowMs + windowMs)
      .run();
    return;
  }

  if (existing.count >= limit) {
    const retryAfterSeconds = Math.max(1, Math.ceil((existing.window_start_ms + windowMs - nowMs) / 1000));
    throw new ApiError(429, "rate_limited", "Too many requests, try again shortly", {
      retryAfterSeconds,
    });
  }

  await db
    .prepare("UPDATE rate_limits SET count = count + 1 WHERE bucket_key = ?")
    .bind(bucketKey)
    .run();
}

export interface IdempotencyRecord {
  key: string;
  requestHash: string;
  cachedResponse?: Response;
}

export async function beginIdempotency(
  request: Request,
  db: D1Database,
  userId: string,
  rawBody: string,
  nowMs: number,
): Promise<IdempotencyRecord> {
  const key = request.headers.get("Idempotency-Key")?.trim();
  if (!key || key.length < 8 || key.length > 128) {
    throw new ApiError(400, "missing_idempotency_key", "Valid Idempotency-Key header is required");
  }
  const requestHash = await sha256Hex(`${request.method}:${new URL(request.url).pathname}:${rawBody}`);
  const row = await db
    .prepare(
      "SELECT request_hash, response_status, response_json, expires_at_ms FROM idempotency_keys WHERE user_id = ? AND idem_key = ?",
    )
    .bind(userId, key)
    .first<{
      request_hash: string;
      response_status: number;
      response_json: string;
      expires_at_ms: number;
    }>();

  if (row && row.expires_at_ms > nowMs) {
    if (row.request_hash !== requestHash) {
      throw new ApiError(409, "idempotency_mismatch", "Idempotency-Key was reused with a different payload");
    }
    return {
      key,
      requestHash,
      cachedResponse: new Response(row.response_json, {
        status: row.response_status,
        headers: { "Content-Type": "application/json", "X-Idempotent-Replay": "true" },
      }),
    };
  }
  return { key, requestHash };
}

export async function commitIdempotency(
  db: D1Database,
  userId: string,
  record: IdempotencyRecord,
  status: number,
  payload: unknown,
  nowMs: number,
): Promise<Response> {
  const body = JSON.stringify(payload);
  await db
    .prepare(
      `INSERT INTO idempotency_keys (user_id, idem_key, request_hash, response_status, response_json, expires_at_ms)
       VALUES (?, ?, ?, ?, ?, ?)
       ON CONFLICT(user_id, idem_key) DO UPDATE SET
         request_hash = excluded.request_hash,
         response_status = excluded.response_status,
         response_json = excluded.response_json,
         expires_at_ms = excluded.expires_at_ms`,
    )
    .bind(userId, record.key, record.requestHash, status, body, nowMs + SERVICE_LIMITS.idempotencyTtlMs)
    .run();
  return new Response(body, { status, headers: { "Content-Type": "application/json" } });
}
