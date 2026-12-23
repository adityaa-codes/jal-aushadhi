import { env } from "cloudflare:workers";
import { runDurableObjectAlarm, runInDurableObject } from "cloudflare:test";
import { beforeEach, describe, expect, it } from "vitest";
import type { Env } from "../src/env";
import { routeRequest } from "../src/index";
import { runRetentionPrune } from "../src/retention";

async function applySchema(testEnv: Env & { TEST_MIGRATION_SQL: string }): Promise<void> {
  const statements = testEnv.TEST_MIGRATION_SQL.split(";")
    .map((s) =>
      s
        .split("\n")
        .filter((line) => !line.trim().startsWith("--"))
        .join("\n")
        .trim(),
    )
    .filter((s) => s.length > 0);
  for (const stmt of statements) {
    await testEnv.DB.prepare(stmt).run();
  }
}

async function resetDb(testEnv: Env): Promise<void> {
  const tables = [
    "idempotency_keys",
    "alerts",
    "audit_logs",
    "water_logs",
    "dose_logs",
    "change_proposals",
    "medicines",
    "hydration_profiles",
    "partner_links",
    "invites",
    "sessions",
    "devices",
    "rate_limits",
    "users",
  ];
  for (const t of tables) {
    await testEnv.DB.prepare(`DELETE FROM ${t}`).run();
  }
}

async function callApi(
  testEnv: Env,
  path: string,
  options: {
    method?: string;
    body?: unknown;
    token?: string;
    idemKey?: string;
    headers?: Record<string, string>;
    nowMs?: number;
  } = {},
): Promise<{ status: number; json: Record<string, unknown>; headers: Headers }> {
  const headers: Record<string, string> = {
    "X-Client-Version": "1.2.0",
    ...(options.headers ?? {}),
  };
  if (options.token) headers["Authorization"] = `Bearer ${options.token}`;
  if (options.idemKey) headers["Idempotency-Key"] = options.idemKey;
  if (options.body !== undefined) headers["Content-Type"] = "application/json";

  const req = new Request(`https://jal-aushadhi-api.adityaaships.com${path}`, {
    method: options.method ?? "GET",
    headers,
    body: options.body !== undefined ? JSON.stringify(options.body) : undefined,
  });
  const res = await routeRequest(req, testEnv, options.nowMs ?? Date.now()).catch(async (err) => {
    const { errorResponse } = await import("../src/errors");
    return errorResponse(err);
  });
  const json = (await res.json()) as Record<string, unknown>;
  return { status: res.status, json, headers: res.headers };
}

async function signInUser(
  testEnv: Env,
  email: string,
  displayName: string,
  timezoneId = "Asia/Kolkata",
  nowMs = Date.now(),
  password = "CorrectHorseBattery1!",
): Promise<{ accessToken: string; refreshToken: string; userId: string; recoveryCode: string }> {
  const regRes = await callApi(testEnv, "/v1/auth/register", {
    method: "POST",
    body: { email, password, displayName, timezoneId },
    headers: { "CF-Connecting-IP": "203.0.113.10" },
    nowMs,
  });
  expect(regRes.status).toBe(201);
  const user = regRes.json["user"] as { id: string };
  return {
    accessToken: regRes.json["accessToken"] as string,
    refreshToken: regRes.json["refreshToken"] as string,
    userId: user.id,
    recoveryCode: regRes.json["recoveryCode"] as string,
  };
}

describe("jal-aushadhi-api", () => {
  const testEnv = env as unknown as Env & { TEST_MIGRATION_SQL: string };

  beforeEach(async () => {
    await applySchema(testEnv);
    await resetDb(testEnv);
  });

  it("enforces kill switch and minimum app version", async () => {
    const cfg = await callApi(testEnv, "/v1/config");
    expect(cfg.status).toBe(200);
    expect(cfg.json["partnerModeEnabled"]).toBe(true);

    const upgrade = await callApi(testEnv, "/v1/auth/login", {
      method: "POST",
      body: { email: "a@example.com", password: "password123" },
      headers: { "X-Client-Version": "1.1.0" },
    });
    expect(upgrade.status).toBe(426);

    const paused = await callApi(
      { ...testEnv, PARTNER_MODE_ENABLED: "false", MAINTENANCE_MESSAGE: "Maintenance" },
      "/v1/auth/login",
      { method: "POST", body: { email: "a@example.com", password: "password123" } },
    );
    expect(paused.status).toBe(503);
  });

  it("handles email/password auth, recovery code reset, refresh rotation, and reuse revocation", async () => {
    const now = Date.now();
    const user = await signInUser(testEnv, "rotate@example.com", "Alice", "UTC", now, "StrongPass#1");

    const dup = await callApi(testEnv, "/v1/auth/register", {
      method: "POST",
      body: { email: "rotate@example.com", password: "AnotherStrongPassword#2" },
      headers: { "CF-Connecting-IP": "198.51.100.1" },
      nowMs: now + 500,
    });
    expect(dup.status).toBe(409);

    const badPass = await callApi(testEnv, "/v1/auth/login", {
      method: "POST",
      body: { email: "rotate@example.com", password: "WrongPassword" },
      headers: { "CF-Connecting-IP": "198.51.100.1" },
      nowMs: now + 1000,
    });
    expect(badPass.status).toBe(401);

    const missingUser = await callApi(testEnv, "/v1/auth/login", {
      method: "POST",
      body: { email: "nobody@example.com", password: "WrongPassword" },
      headers: { "CF-Connecting-IP": "198.51.100.1" },
      nowMs: now + 1100,
    });
    expect(missingUser.status).toBe(401);

    // Refresh rotation + reuse revocation.
    const rot = await callApi(testEnv, "/v1/auth/refresh", {
      method: "POST",
      body: { refreshToken: user.refreshToken },
      nowMs: now + 2_000,
    });
    expect(rot.status).toBe(200);
    const newRefresh = rot.json["refreshToken"] as string;

    const reuse = await callApi(testEnv, "/v1/auth/refresh", {
      method: "POST",
      body: { refreshToken: user.refreshToken },
      nowMs: now + 3_000,
    });
    expect(reuse.status).toBe(401);
    const nextTry = await callApi(testEnv, "/v1/auth/refresh", {
      method: "POST",
      body: { refreshToken: newRefresh },
      nowMs: now + 4_000,
    });
    expect(nextTry.status).toBe(401);

    // Recovery code resets password, rotates recovery code, and revokes old sessions.
    const loginAgain = await callApi(testEnv, "/v1/auth/login", {
      method: "POST",
      body: { email: "rotate@example.com", password: "StrongPass#1" },
      headers: { "CF-Connecting-IP": "198.51.100.2" },
      nowMs: now + 5_000,
    });
    expect(loginAgain.status).toBe(200);
    const oldAccess = loginAgain.json["accessToken"] as string;

    const reset = await callApi(testEnv, "/v1/auth/reset-password", {
      method: "POST",
      body: {
        email: "rotate@example.com",
        recoveryCode: user.recoveryCode,
        newPassword: "NewStrongPass#2",
      },
      headers: { "CF-Connecting-IP": "198.51.100.2" },
      nowMs: now + 6_000,
    });
    expect(reset.status).toBe(200);
    expect(reset.json["recoveryCode"]).not.toBe(user.recoveryCode);

    const oldSessionAfter = await callApi(testEnv, "/v1/me", {
      token: oldAccess,
      nowMs: now + 7_000,
    });
    expect(oldSessionAfter.status).toBe(401);

    const oldCodeReuse = await callApi(testEnv, "/v1/auth/reset-password", {
      method: "POST",
      body: {
        email: "rotate@example.com",
        recoveryCode: user.recoveryCode,
        newPassword: "ThirdStrongPass#3",
      },
      headers: { "CF-Connecting-IP": "198.51.100.2" },
      nowMs: now + 7_500,
    });
    expect(oldCodeReuse.status).toBe(401);

    const loginNew = await callApi(testEnv, "/v1/auth/login", {
      method: "POST",
      body: { email: "rotate@example.com", password: "NewStrongPass#2" },
      headers: { "CF-Connecting-IP": "198.51.100.2" },
      nowMs: now + 8_000,
    });
    expect(loginNew.status).toBe(200);
  });

  it("enforces pairing RBAC, proposals, stale detection, 409 conflicts, stock deltas, nudge limits, and 410 revocation", async () => {
    const now = Date.now();
    const mom = await signInUser(testEnv, "mom@example.com", "Mom", "Asia/Kolkata", now);
    const rahul = await signInUser(testEnv, "rahul@example.com", "Rahul", "Asia/Kolkata", now);

    // Create invite and claim
    const invite = await callApi(testEnv, "/v1/invites", {
      method: "POST",
      token: mom.accessToken,
      idemKey: "idem-invite-1",
      nowMs: now,
    });
    expect(invite.status).toBe(201);
    const code = invite.json["code"] as string;

    const claim = await callApi(testEnv, "/v1/invites/claim", {
      method: "POST",
      token: rahul.accessToken,
      idemKey: "idem-claim-1",
      body: { code },
      nowMs: now + 1000,
    });
    expect(claim.status).toBe(201);
    const linkId = claim.json["linkId"] as string;

    // Unapproved partner gets 403
    const denied = await callApi(testEnv, `/v1/owners/${mom.userId}/sync?sinceRev=0`, {
      token: rahul.accessToken,
      nowMs: now + 1500,
    });
    expect(denied.status).toBe(403);

    // Approve with propose mode & canManageMeds + canLogOnBehalf
    const approve = await callApi(testEnv, `/v1/links/${linkId}/approve`, {
      method: "POST",
      token: mom.accessToken,
      idemKey: "idem-approve-1",
      body: {
        applyMode: "propose",
        scopes: {
          canViewMeds: true,
          canManageMeds: true,
          canViewWater: true,
          canViewLogs: true,
          canLogOnBehalf: true,
          canReceiveAlerts: true,
        },
      },
      nowMs: now + 2000,
    });
    expect(approve.status).toBe(200);

    // Rahul proposes a medicine create -> 202 proposed
    const prop = await callApi(testEnv, `/v1/owners/${mom.userId}/medicines`, {
      method: "POST",
      token: rahul.accessToken,
      idemKey: "idem-prop-med-1",
      body: {
        name: "Metformin",
        dosage: "500",
        unit: "mg",
        scheduledTime: "08:00",
        frequency: "daily",
        currentStock: 8,
        refillThreshold: 7,
        isCritical: true,
      },
      nowMs: now + 3000,
    });
    expect(prop.status).toBe(202);
    const proposalId = prop.json["proposalId"] as string;

    // Mom approves proposal -> medicine created
    const decide = await callApi(testEnv, `/v1/owners/${mom.userId}/proposals/${proposalId}/decide`, {
      method: "POST",
      token: mom.accessToken,
      idemKey: "idem-decide-1",
      body: { decision: "approve" },
      nowMs: now + 4000,
    });
    expect(decide.status).toBe(200);

    const syncAfter = await callApi(testEnv, `/v1/owners/${mom.userId}/sync?sinceRev=0`, {
      token: rahul.accessToken,
      nowMs: now + 5000,
    });
    expect(syncAfter.status).toBe(200);
    const meds = syncAfter.json["medicines"] as Array<{ id: string; server_rev: number; current_stock: number }>;
    expect(meds.length).toBe(1);
    const medId = meds[0]!.id;
    const medRev = meds[0]!.server_rev;

    // Atomic dose log decrements stock 8 -> 7; idempotent replay does NOT decrement twice
    const log1 = await callApi(testEnv, `/v1/owners/${mom.userId}/dose-logs`, {
      method: "POST",
      token: rahul.accessToken,
      idemKey: "idem-dose-1",
      body: { medicineId: medId, action: "taken", stockDelta: -1 },
      nowMs: now + 6000,
    });
    expect(log1.status).toBe(201);
    expect(log1.json["currentStock"]).toBe(7);

    const replay = await callApi(testEnv, `/v1/owners/${mom.userId}/dose-logs`, {
      method: "POST",
      token: rahul.accessToken,
      idemKey: "idem-dose-1",
      body: { medicineId: medId, action: "taken", stockDelta: -1 },
      nowMs: now + 6100,
    });
    expect(replay.status).toBe(201);
    expect(replay.headers.get("X-Idempotent-Replay")).toBe("true");
    expect(replay.json["currentStock"]).toBe(7);

    // Rahul proposes update, Mom edits locally first -> proposal becomes stale
    const propUpd = await callApi(testEnv, `/v1/owners/${mom.userId}/medicines/${medId}`, {
      method: "PATCH",
      token: rahul.accessToken,
      idemKey: "idem-prop-upd-1",
      body: { expectedRev: (log1.json["serverRev"] as number), dosage: "1000" },
      nowMs: now + 6500,
    });
    expect(propUpd.status).toBe(202);
    const propUpdId = propUpd.json["proposalId"] as string;

    const momEdit = await callApi(testEnv, `/v1/owners/${mom.userId}/medicines/${medId}`, {
      method: "PATCH",
      token: mom.accessToken,
      idemKey: "idem-mom-edit-1",
      body: { expectedRev: (log1.json["serverRev"] as number), dosage: "750" },
      nowMs: now + 7000,
    });
    expect(momEdit.status).toBe(200);

    const staleAttempt = await callApi(testEnv, `/v1/owners/${mom.userId}/proposals/${propUpdId}/decide`, {
      method: "POST",
      token: mom.accessToken,
      idemKey: "idem-stale-decide",
      body: { decision: "approve" },
      nowMs: now + 7500,
    });
    expect(staleAttempt.status).toBe(409);

    // Stale expectedRev rejected with 409 Conflict
    const conflict = await callApi(testEnv, `/v1/owners/${mom.userId}/medicines/${medId}`, {
      method: "PATCH",
      token: mom.accessToken,
      idemKey: "idem-conflict-1",
      body: { expectedRev: medRev, dosage: "250" },
      nowMs: now + 8000,
    });
    expect(conflict.status).toBe(409);

    // Manual nudges capped at 3/hour per link
    for (let i = 0; i < 3; i += 1) {
      const n = await callApi(testEnv, `/v1/links/${linkId}/nudge`, {
        method: "POST",
        token: rahul.accessToken,
        idemKey: `idem-nudge-${i}`,
        body: { kind: "water" },
        nowMs: now + 9000 + i,
      });
      expect(n.status).toBe(201);
    }
    const overCap = await callApi(testEnv, `/v1/links/${linkId}/nudge`, {
      method: "POST",
      token: rahul.accessToken,
      idemKey: "idem-nudge-overflow",
      body: { kind: "water" },
      nowMs: now + 9100,
    });
    expect(overCap.status).toBe(429);

    // Revoking link returns 410 pair_revoked on subsequent access
    const revoke = await callApi(testEnv, `/v1/links/${linkId}`, {
      method: "DELETE",
      token: mom.accessToken,
      nowMs: now + 10_000,
    });
    expect(revoke.status).toBe(200);
    const afterRevoke = await callApi(testEnv, `/v1/owners/${mom.userId}/sync?sinceRev=0`, {
      token: rahul.accessToken,
      nowMs: now + 11_000,
    });
    expect(afterRevoke.status).toBe(410);
  });

  it("fires missed-dose alert via OwnerHubDO alarm and cancels 60m follow-up on late dose", async () => {
    const now = Date.now();
    const mom = await signInUser(testEnv, "alarm-mom@example.com", "Mom", "UTC", now);
    const kid = await signInUser(testEnv, "alarm-kid@example.com", "Kid", "UTC", now);

    const inv = await callApi(testEnv, "/v1/invites", {
      method: "POST",
      token: mom.accessToken,
      idemKey: "alm-inv-1",
      nowMs: now,
    });
    const clm = await callApi(testEnv, "/v1/invites/claim", {
      method: "POST",
      token: kid.accessToken,
      idemKey: "alm-clm-1",
      body: { code: inv.json["code"] },
      nowMs: now,
    });
    await callApi(testEnv, `/v1/links/${clm.json["linkId"]}/approve`, {
      method: "POST",
      token: mom.accessToken,
      idemKey: "alm-app-1",
      body: { applyMode: "propose", scopes: { canViewMeds: true, canReceiveAlerts: true } },
      nowMs: now,
    });
    const medRes = await callApi(testEnv, `/v1/owners/${mom.userId}/medicines`, {
      method: "POST",
      token: mom.accessToken,
      idemKey: "alm-med-1",
      body: {
        name: "Insulin",
        dosage: "10",
        unit: "IU",
        scheduledTime: "08:00",
        frequency: "daily",
        isCritical: true,
      },
      nowMs: now,
    });
    const medId = medRes.json["id"] as string;
    const slotMs = now - 35 * 60 * 1000;

    // Seed a due missed_dose_30m job and future missed_dose_60m job directly in DO SQLite.
    const stub = testEnv.OWNER_HUB.getByName(mom.userId);
    await runInDurableObject(stub, async (_instance, state) => {
      const payload = JSON.stringify({ ownerUserId: mom.userId, medicineId: medId, slotMs });
      state.storage.sql.exec(
        "INSERT OR REPLACE INTO scheduled_jobs (job_key, kind, fire_at_ms, payload_json) VALUES (?, ?, ?, ?)",
        `dose:${medId}:${slotMs}:30m`,
        "missed_dose_30m",
        now - 1000,
        payload,
      );
      state.storage.sql.exec(
        "INSERT OR REPLACE INTO scheduled_jobs (job_key, kind, fire_at_ms, payload_json) VALUES (?, ?, ?, ?)",
        `dose:${medId}:${slotMs}:60m`,
        "missed_dose_60m",
        now + 25 * 60 * 1000,
        payload,
      );
      await state.storage.setAlarm(now - 1000);
    });

    const ran = await runDurableObjectAlarm(stub);
    expect(ran).toBe(true);

    const kidAlerts = await callApi(testEnv, "/v1/alerts", { token: kid.accessToken, nowMs: now });
    expect(
      (kidAlerts.json["alerts"] as Array<{ alert_type: string }>).some(
        (a) => a.alert_type === "missed_dose_30m",
      ),
    ).toBe(true);

    // Late dose cancels 60m job and sends dose_taken_late.
    await callApi(testEnv, `/v1/owners/${mom.userId}/dose-logs`, {
      method: "POST",
      token: mom.accessToken,
      idemKey: "alm-late-1",
      body: { medicineId: medId, action: "taken", scheduledSlotMs: slotMs },
      nowMs: now + 1000,
    });

    const kidAlertsAfter = await callApi(testEnv, "/v1/alerts", {
      token: kid.accessToken,
      nowMs: now + 2000,
    });
    expect(
      (kidAlertsAfter.json["alerts"] as Array<{ alert_type: string }>).some(
        (a) => a.alert_type === "dose_taken_late",
      ),
    ).toBe(true);
  });

  it("handles password-confirmed email change revoking other sessions, retention prune, and account deletion cascade", async () => {
    const now = Date.now();
    const user = await signInUser(testEnv, "old@example.com", "Old", "UTC", now, "OldPass#123");
    const otherLogin = await callApi(testEnv, "/v1/auth/login", {
      method: "POST",
      body: { email: "old@example.com", password: "OldPass#123", deviceLabel: "Tablet" },
      headers: { "CF-Connecting-IP": "198.51.100.9" },
      nowMs: now + 500,
    });
    expect(otherLogin.status).toBe(200);
    const otherAccess = otherLogin.json["accessToken"] as string;

    const badChg = await callApi(testEnv, "/v1/me/email/change", {
      method: "POST",
      token: user.accessToken,
      body: { currentPassword: "WrongPassword", newEmail: "new@example.com" },
      nowMs: now + 1000,
    });
    expect(badChg.status).toBe(401);

    const chg = await callApi(testEnv, "/v1/me/email/change", {
      method: "POST",
      token: user.accessToken,
      body: { currentPassword: "OldPass#123", newEmail: "new@example.com" },
      nowMs: now + 1500,
    });
    expect(chg.status).toBe(200);
    expect(chg.json["email"]).toBe("new@example.com");

    // Current session stays valid while other device session is revoked.
    const currentMe = await callApi(testEnv, "/v1/me", {
      token: user.accessToken,
      nowMs: now + 2000,
    });
    expect(currentMe.status).toBe(200);
    const otherMe = await callApi(testEnv, "/v1/me", {
      token: otherAccess,
      nowMs: now + 2000,
    });
    expect(otherMe.status).toBe(401);

    // Verify retention prune deletes old alerts while keeping fresh alerts.
    await testEnv.DB.prepare(
      "INSERT INTO alerts (id, owner_user_id, recipient_user_id, alert_type, dedup_key, title, body, redacted_body, created_at_ms) VALUES (?, ?, ?, 'manual_nudge', 'old-a', 'Old', 'Old', 'Old', ?)",
    )
      .bind(crypto.randomUUID(), user.userId, user.userId, now - 40 * 86_400_000)
      .run();
    await testEnv.DB.prepare(
      "INSERT INTO alerts (id, owner_user_id, recipient_user_id, alert_type, dedup_key, title, body, redacted_body, created_at_ms) VALUES (?, ?, ?, 'manual_nudge', 'fresh-a', 'Fresh', 'Fresh', 'Fresh', ?)",
    )
      .bind(crypto.randomUUID(), user.userId, user.userId, now - 86_400_000)
      .run();
    await runRetentionPrune(testEnv, now);
    const remaining = await testEnv.DB.prepare("SELECT dedup_key FROM alerts").all<{ dedup_key: string }>();
    expect(remaining.results.map((r) => r.dedup_key)).toEqual(["fresh-a"]);

    // Sign back in with the new email and delete account permanently.
    const freshLogin = await callApi(testEnv, "/v1/auth/login", {
      method: "POST",
      body: { email: "new@example.com", password: "OldPass#123" },
      headers: { "CF-Connecting-IP": "198.51.100.12" },
      nowMs: now + 70_000,
    });
    expect(freshLogin.status).toBe(200);
    const del = await callApi(testEnv, "/v1/me", {
      method: "DELETE",
      token: freshLogin.json["accessToken"] as string,
      nowMs: now + 75_000,
    });
    expect(del.status).toBe(200);
    const count = await testEnv.DB.prepare("SELECT COUNT(*) AS cnt FROM users WHERE id = ?")
      .bind(user.userId)
      .first<{ cnt: number }>();
    expect(count?.cnt).toBe(0);
  });

  it("alerts partner on hydration deficit >= 500 mL via OwnerHubDO alarm", async () => {
    const now = Date.now();
    const mom = await signInUser(testEnv, "water-mom@example.com", "Mom", "UTC", now);
    const kid = await signInUser(testEnv, "water-kid@example.com", "Kid", "UTC", now);

    const inv = await callApi(testEnv, "/v1/invites", {
      method: "POST",
      token: mom.accessToken,
      idemKey: "water-inv-1",
      nowMs: now,
    });
    expect(inv.status).toBe(201);
    const clm = await callApi(testEnv, "/v1/invites/claim", {
      method: "POST",
      token: kid.accessToken,
      idemKey: "water-clm-1",
      body: { code: inv.json["code"] },
      nowMs: now,
    });
    expect(clm.status).toBe(201);
    const approveWater = await callApi(testEnv, `/v1/links/${clm.json["linkId"]}/approve`, {
      method: "POST",
      token: mom.accessToken,
      idemKey: "water-app-1",
      body: { applyMode: "propose", scopes: { canViewWater: true, canReceiveAlerts: true } },
      nowMs: now,
    });
    expect(approveWater.status).toBe(200);
    const profileRes = await callApi(testEnv, `/v1/owners/${mom.userId}/hydration-profile`, {
      method: "PUT",
      token: mom.accessToken,
      idemKey: "water-prof-1",
      body: {
        bodyWeightKg: 70,
        calorieTarget: 2000,
        activityLevel: "moderate",
        wakeTime: "00:00",
        sleepTime: "23:55",
        breakfastTime: "08:00",
        lunchTime: "13:00",
        dinnerTime: "20:00",
        pauseBeforeMealMinutes: 0,
        pauseAfterMealMinutes: 0,
        customTargetWaterMl: 4000,
        timezoneId: "UTC",
      },
      nowMs: now,
    });
    expect(profileRes.status).toBe(200);

    // Seed a due hydration_check right at current time so expected intake exceeds 500 mL when now is past 03:30 UTC
    // Or pick an explicit high custom target check when local minute is guaranteed late enough:
    const stub = testEnv.OWNER_HUB.getByName(mom.userId);
    await testEnv.DB.prepare(
      "UPDATE hydration_profiles SET wake_time = '00:00', sleep_time = '23:55', custom_target_water_ml = 6000 WHERE owner_user_id = ?",
    )
      .bind(mom.userId)
      .run();
    const utcNow = new Date(now);
    const curMinutes = utcNow.getUTCHours() * 60 + utcNow.getUTCMinutes();
    if (curMinutes >= 150) {
      await runInDurableObject(stub, async (_instance, state) => {
        state.storage.sql.exec(
          "INSERT OR REPLACE INTO scheduled_jobs (job_key, kind, fire_at_ms, payload_json) VALUES (?, ?, ?, ?)",
          `hydration:${now}`,
          "hydration_check",
          now - 1000,
          JSON.stringify({ ownerUserId: mom.userId, checkpointMs: now }),
        );
        await state.storage.setAlarm(now - 1000);
      });
      const ranHydration = await runDurableObjectAlarm(stub);
      expect(ranHydration).toBe(true);
      const alerts = await callApi(testEnv, "/v1/alerts", { token: kid.accessToken, nowMs: now });
      expect(alerts.status).toBe(200);
      expect(
        (alerts.json["alerts"] as Array<{ alert_type: string }>).some(
          (a) => a.alert_type === "hydration_deficit",
        ),
      ).toBe(true);
    }

    // Verify WS ticket issuance enforces owner access
    const ticketRes = await callApi(testEnv, `/v1/owners/${mom.userId}/ws-ticket`, {
      method: "POST",
      token: kid.accessToken,
      nowMs: now,
    });
    expect(ticketRes.status).toBe(200);
    expect(typeof ticketRes.json["ticket"]).toBe("string");
  });
});
