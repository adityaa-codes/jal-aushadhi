import { base64UrlEncode } from "./crypto";
import type { Env } from "./env";

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
}

const HIGH_PRIORITY_KINDS = new Set([
  "missed_dose_30m",
  "missed_dose_60m",
  "remote_edit_applied",
  "manual_nudge",
]);

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const b64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i += 1) {
    bytes[i] = bin.charCodeAt(i);
  }
  return bytes.buffer;
}

async function fetchGoogleAccessToken(sa: ServiceAccount): Promise<string> {
  const nowSec = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const claim = base64UrlEncode(
    new TextEncoder().encode(
      JSON.stringify({
        iss: sa.client_email,
        scope: "https://www.googleapis.com/auth/firebase.messaging",
        aud: sa.token_uri ?? "https://oauth2.googleapis.com/token",
        iat: nowSec,
        exp: nowSec + 3600,
      }),
    ),
  );
  const signingInput = `${header}.${claim}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(signingInput)),
  );
  const assertion = `${signingInput}.${base64UrlEncode(sig)}`;

  const res = await fetch(sa.token_uri ?? "https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!res.ok) {
    throw new Error(`OAuth token exchange failed with ${res.status}`);
  }
  const json = (await res.json()) as { access_token: string };
  return json.access_token;
}

export interface FcmWakeupPayload {
  ownerUserId: string;
  alertId: string;
  rev: number;
  kind: string;
}

/** Sends opaque wakeup pings via FCM HTTP v1 FID targeting. Medicine names and dosages never enter FCM payloads. */
export async function sendOpaqueWakeupToUser(
  env: Env,
  recipientUserId: string,
  payload: FcmWakeupPayload,
): Promise<void> {
  if (!env.FCM_SERVICE_ACCOUNT_JSON) {
    return;
  }
  const devices = await env.DB.prepare(
    "SELECT id, fcm_token FROM devices WHERE user_id = ? AND revoked_at_ms IS NULL AND fcm_token IS NOT NULL",
  )
    .bind(recipientUserId)
    .all<{ id: string; fcm_token: string }>();

  if (!devices.results.length) return;

  const sa = JSON.parse(env.FCM_SERVICE_ACCOUNT_JSON) as ServiceAccount;
  const accessToken = await fetchGoogleAccessToken(sa);
  const priority = HIGH_PRIORITY_KINDS.has(payload.kind) ? "high" : "normal";
  const endpoint = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

  await Promise.allSettled(
    devices.results.map(async (device) => {
      const res = await fetch(endpoint, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            fid: device.fcm_token,
            android: { priority },
            data: {
              type: "jal_wakeup",
              ownerUserId: payload.ownerUserId,
              alertId: payload.alertId,
              rev: String(payload.rev),
              kind: payload.kind,
            },
          },
        }),
      });

      if (res.status === 404 || res.status === 410) {
        await env.DB.prepare("UPDATE devices SET fcm_token = NULL WHERE id = ?")
          .bind(device.id)
          .run();
        return;
      }
      if (!res.ok) {
        const text = await res.text();
        if (text.includes("UNREGISTERED") || text.includes("NOT_FOUND")) {
          await env.DB.prepare("UPDATE devices SET fcm_token = NULL WHERE id = ?")
            .bind(device.id)
            .run();
        }
      }
    }),
  );
}
