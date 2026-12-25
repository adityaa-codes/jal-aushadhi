import { emitAlert, writeAuditLog } from "../alerts";
import { requireOwnerAccess } from "../auth_middleware";
import {
  DOMAIN_BOUNDS,
  HHMM_REGEX,
  SERVICE_LIMITS,
  UUID_REGEX,
  isValidTimeZone,
  sanitizeDisplayText,
} from "../bounds";
import type {
  AuthenticatedContext,
  Env,
  HydrationProfileRow,
  LinkRow,
  MedicineRow,
} from "../env";
import { ApiError, jsonOk } from "../errors";
import { beginIdempotency, commitIdempotency, readJsonBody } from "../http";

interface MedicineInput {
  id?: string;
  name?: string;
  dosage?: string;
  unit?: string;
  format?: string;
  scheduledTime?: string;
  foodTiming?: string;
  frequency?: string;
  currentStock?: number;
  refillThreshold?: number;
  totalQuantity?: number;
  isActive?: boolean;
  isCritical?: boolean;
  instructions?: string;
  expectedRev?: number;
}

interface HydrationInput {
  bodyWeightKg?: number;
  calorieTarget?: number;
  activityLevel?: string;
  wakeTime?: string;
  sleepTime?: string;
  breakfastTime?: string;
  lunchTime?: string;
  dinnerTime?: string;
  pauseBeforeMealMinutes?: number;
  pauseAfterMealMinutes?: number;
  customTargetWaterMl?: number | null;
  timezoneId?: string;
  expectedRev?: number;
}

function asIntInRange(raw: unknown, field: string, min: number, max: number): number {
  if (typeof raw !== "number" || !Number.isFinite(raw)) {
    throw new ApiError(400, "validation_error", `${field} must be a finite number`);
  }
  const intVal = Math.trunc(raw);
  if (intVal < min || intVal > max) {
    throw new ApiError(400, "validation_error", `${field} must be between ${min} and ${max}`);
  }
  return intVal;
}

function asNumInRange(raw: unknown, field: string, min: number, max: number): number {
  if (typeof raw !== "number" || !Number.isFinite(raw) || raw < min || raw > max) {
    throw new ApiError(400, "validation_error", `${field} must be between ${min} and ${max}`);
  }
  return raw;
}

function requireHhMm(raw: unknown, field: string): string {
  if (typeof raw !== "string" || !HHMM_REGEX.test(raw)) {
    throw new ApiError(400, "validation_error", `${field} must use HH:mm format`);
  }
  return raw;
}

function validateMedicineCreate(input: MedicineInput) {
  const name = typeof input.name === "string" ? sanitizeDisplayText(input.name, 120) : "";
  const dosage = typeof input.dosage === "string" ? sanitizeDisplayText(input.dosage, 40) : "";
  if (!name || !dosage) {
    throw new ApiError(400, "validation_error", "name and dosage are required");
  }
  return {
    id:
      typeof input.id === "string" && UUID_REGEX.test(input.id) ? input.id : crypto.randomUUID(),
    name,
    dosage,
    unit: sanitizeDisplayText(typeof input.unit === "string" ? input.unit : "mg", 24) || "mg",
    format:
      sanitizeDisplayText(typeof input.format === "string" ? input.format : "pill", 24) || "pill",
    scheduledTime: requireHhMm(input.scheduledTime, "scheduledTime"),
    foodTiming:
      sanitizeDisplayText(
        typeof input.foodTiming === "string" ? input.foodTiming : "after food",
        40,
      ) || "after food",
    frequency:
      sanitizeDisplayText(typeof input.frequency === "string" ? input.frequency : "daily", 80) ||
      "daily",
    currentStock: asIntInRange(
      input.currentStock ?? DOMAIN_BOUNDS.defaultTotalQuantity,
      "currentStock",
      DOMAIN_BOUNDS.minStock,
      DOMAIN_BOUNDS.maxStock,
    ),
    refillThreshold: asIntInRange(
      input.refillThreshold ?? DOMAIN_BOUNDS.defaultRefillThreshold,
      "refillThreshold",
      DOMAIN_BOUNDS.minStock,
      DOMAIN_BOUNDS.maxStock,
    ),
    totalQuantity: asIntInRange(
      input.totalQuantity ?? DOMAIN_BOUNDS.defaultTotalQuantity,
      "totalQuantity",
      DOMAIN_BOUNDS.minStock,
      DOMAIN_BOUNDS.maxStock,
    ),
    isActive: input.isActive === false ? 0 : 1,
    isCritical: input.isCritical === true ? 1 : 0,
    instructions:
      typeof input.instructions === "string" ? sanitizeDisplayText(input.instructions, 500) : "",
  };
}

function validateHydrationInput(input: HydrationInput, fallbackTz: string) {
  const activity =
    typeof input.activityLevel === "string" ? input.activityLevel.trim().toLowerCase() : "";
  if (!DOMAIN_BOUNDS.validActivityLevels.has(activity)) {
    throw new ApiError(400, "validation_error", "activityLevel must be sedentary, moderate, or intense");
  }
  const tz =
    typeof input.timezoneId === "string" && input.timezoneId.trim()
      ? input.timezoneId.trim()
      : fallbackTz;
  if (!isValidTimeZone(tz)) {
    throw new ApiError(400, "validation_error", "Invalid timezoneId");
  }
  const customTarget =
    input.customTargetWaterMl === undefined || input.customTargetWaterMl === null
      ? null
      : asIntInRange(
          input.customTargetWaterMl,
          "customTargetWaterMl",
          DOMAIN_BOUNDS.minDailyTargetMl,
          DOMAIN_BOUNDS.maxDailyTargetMl,
        );
  return {
    bodyWeightKg: asNumInRange(
      input.bodyWeightKg,
      "bodyWeightKg",
      DOMAIN_BOUNDS.minBodyWeightKg,
      DOMAIN_BOUNDS.maxBodyWeightKg,
    ),
    calorieTarget: asIntInRange(
      input.calorieTarget,
      "calorieTarget",
      DOMAIN_BOUNDS.minCalorieTarget,
      DOMAIN_BOUNDS.maxCalorieTarget,
    ),
    activityLevel: activity as "sedentary" | "moderate" | "intense",
    wakeTime: requireHhMm(input.wakeTime, "wakeTime"),
    sleepTime: requireHhMm(input.sleepTime, "sleepTime"),
    breakfastTime: requireHhMm(input.breakfastTime, "breakfastTime"),
    lunchTime: requireHhMm(input.lunchTime, "lunchTime"),
    dinnerTime: requireHhMm(input.dinnerTime, "dinnerTime"),
    pauseBeforeMealMinutes: asIntInRange(
      input.pauseBeforeMealMinutes ?? 30,
      "pauseBeforeMealMinutes",
      DOMAIN_BOUNDS.minPauseMinutes,
      DOMAIN_BOUNDS.maxPauseMinutes,
    ),
    pauseAfterMealMinutes: asIntInRange(
      input.pauseAfterMealMinutes ?? 45,
      "pauseAfterMealMinutes",
      DOMAIN_BOUNDS.minPauseMinutes,
      DOMAIN_BOUNDS.maxPauseMinutes,
    ),
    customTargetWaterMl: customTarget,
    timezoneId: tz,
  };
}

async function markPendingProposalsStale(
  env: Env,
  ownerUserId: string,
  entityType: "medicine" | "hydration_profile",
  entityId: string | null,
  nowMs: number,
): Promise<void> {
  if (entityType === "hydration_profile") {
    await env.DB.prepare(
      "UPDATE change_proposals SET status = 'stale', updated_at_ms = ? WHERE owner_user_id = ? AND entity_type = 'hydration_profile' AND status = 'pending'",
    )
      .bind(nowMs, ownerUserId)
      .run();
    return;
  }
  await env.DB.prepare(
    "UPDATE change_proposals SET status = 'stale', updated_at_ms = ? WHERE owner_user_id = ? AND entity_type = 'medicine' AND entity_id = ? AND status = 'pending'",
  )
    .bind(nowMs, ownerUserId, entityId)
    .run();
}

async function notifyOwnerOfRemoteEdit(
  env: Env,
  ownerUserId: string,
  actorDisplayName: string,
  summary: string,
  rev: number,
  nowMs: number,
  entityId?: string,
): Promise<void> {
  await emitAlert(env, {
    ownerUserId,
    recipientUserId: ownerUserId,
    linkId: null,
    alertType: "remote_edit_applied",
    dedupKey: `edit:${rev}:${entityId ?? "profile"}`,
    entityId: entityId ?? null,
    title: `${actorDisplayName} updated your regimen`,
    body: summary,
    redactedBody: `${actorDisplayName} updated your regimen. Tap to review.`,
    rev,
    nowMs,
  });
}

async function createProposal(
  env: Env,
  params: {
    ownerUserId: string;
    actor: AuthenticatedContext;
    entityType: "medicine" | "hydration_profile";
    entityId: string | null;
    action: "create" | "update" | "delete";
    baseRev: number | null;
    payload: unknown;
    nowMs: number;
  },
): Promise<{ proposalId: string; expiresAtMs: number }> {
  const payloadJson = JSON.stringify(params.payload);
  if (payloadJson.length > SERVICE_LIMITS.maxProposalsPayloadBytes) {
    throw new ApiError(413, "payload_too_large", "Proposal payload too large");
  }
  const proposalId = crypto.randomUUID();
  const expiresAtMs = params.nowMs + SERVICE_LIMITS.proposalTtlMs;
  await env.DB.prepare(
    `INSERT INTO change_proposals
      (id, owner_user_id, proposed_by_user_id, entity_type, entity_id, action, base_rev, payload_json, status, expires_at_ms, created_at_ms, updated_at_ms)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'pending', ?, ?, ?)`,
  )
    .bind(
      proposalId,
      params.ownerUserId,
      params.actor.userId,
      params.entityType,
      params.entityId,
      params.action,
      params.baseRev,
      payloadJson,
      expiresAtMs,
      params.nowMs,
      params.nowMs,
    )
    .run();

  const hub = env.OWNER_HUB.getByName(params.ownerUserId);
  await hub.scheduleProposalLifecycle(params.ownerUserId, proposalId, params.nowMs);
  const rev = await hub.currentRev();

  await emitAlert(env, {
    ownerUserId: params.ownerUserId,
    recipientUserId: params.ownerUserId,
    linkId: null,
    alertType: "proposal_created",
    dedupKey: `proposal:${proposalId}`,
    entityId: proposalId,
    title: "Proposed change awaiting review",
    body: `${params.actor.displayName} proposed a ${params.action} to your ${params.entityType.replace("_", " ")}.`,
    redactedBody: `${params.actor.displayName} proposed a regimen change.`,
    rev,
    nowMs: params.nowMs,
  });

  await writeAuditLog(env, {
    ownerUserId: params.ownerUserId,
    actorUserId: params.actor.userId,
    actorDisplayName: params.actor.displayName,
    entityType: "proposal",
    entityId: proposalId,
    action: `propose_${params.action}`,
    after: params.payload,
    nowMs: params.nowMs,
  });

  return { proposalId, expiresAtMs };
}

export async function handleSyncPull(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
): Promise<Response> {
  const access = await requireOwnerAccess(env, auth, ownerUserId);
  const canViewMeds = access.isOwner || access.link?.can_view_meds === 1;
  const canViewWater = access.isOwner || access.link?.can_view_water === 1;
  const canViewLogs = access.isOwner || access.link?.can_view_logs === 1;

  const url = new URL(request.url);
  const sinceRev = Math.max(0, Number.parseInt(url.searchParams.get("sinceRev") ?? "0", 10) || 0);
  const limit = Math.min(
    SERVICE_LIMITS.maxSyncPullLimit,
    Math.max(1, Number.parseInt(url.searchParams.get("limit") ?? "1000", 10) || 1000),
  );

  const [meds, doseLogs, waterLogs, hydration, proposals, currentRev] = await Promise.all([
    canViewMeds
      ? env.DB.prepare(
          "SELECT * FROM medicines WHERE owner_user_id = ? AND server_rev > ? ORDER BY server_rev ASC LIMIT ?",
        )
          .bind(ownerUserId, sinceRev, limit)
          .all<MedicineRow>()
      : Promise.resolve({ results: [] as MedicineRow[] }),
    canViewLogs
      ? env.DB.prepare(
          "SELECT * FROM dose_logs WHERE owner_user_id = ? AND server_rev > ? ORDER BY server_rev ASC LIMIT ?",
        )
          .bind(ownerUserId, sinceRev, limit)
          .all()
      : Promise.resolve({ results: [] }),
    canViewLogs || canViewWater
      ? env.DB.prepare(
          "SELECT * FROM water_logs WHERE owner_user_id = ? AND server_rev > ? ORDER BY server_rev ASC LIMIT ?",
        )
          .bind(ownerUserId, sinceRev, limit)
          .all()
      : Promise.resolve({ results: [] }),
    canViewWater
      ? env.DB.prepare(
          "SELECT * FROM hydration_profiles WHERE owner_user_id = ? AND server_rev > ?",
        )
          .bind(ownerUserId, sinceRev)
          .first<HydrationProfileRow>()
      : Promise.resolve(null),
    env.DB.prepare(
      "SELECT * FROM change_proposals WHERE owner_user_id = ? AND (status IN ('pending', 'stale') OR updated_at_ms > ?) ORDER BY updated_at_ms DESC LIMIT 200",
    )
      .bind(ownerUserId, Date.now() - 7 * 24 * 60 * 60 * 1000)
      .all(),
    env.OWNER_HUB.getByName(ownerUserId).currentRev(),
  ]);

  const maxSeenRev = Math.max(
    sinceRev,
    ...meds.results.map((r) => r.server_rev),
    ...doseLogs.results.map((r) => (r as { server_rev: number }).server_rev),
    ...waterLogs.results.map((r) => (r as { server_rev: number }).server_rev),
    hydration?.server_rev ?? 0,
  );
  const hasMore =
    meds.results.length === limit ||
    doseLogs.results.length === limit ||
    waterLogs.results.length === limit;

  return jsonOk({
    ownerUserId,
    nextRev: hasMore ? maxSeenRev : Math.max(currentRev, maxSeenRev),
    hasMore,
    medicines: meds.results,
    doseLogs: doseLogs.results,
    waterLogs: waterLogs.results,
    hydrationProfile: hydration,
    proposals: proposals.results,
  });
}

export async function handleWsTicket(
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  nowMs: number,
): Promise<Response> {
  await requireOwnerAccess(env, auth, ownerUserId);
  const ticket = await env.OWNER_HUB.getByName(ownerUserId).issueWsTicket(auth.userId, nowMs);
  return jsonOk({ ticket, expiresInSeconds: Math.floor(SERVICE_LIMITS.wsTicketTtlMs / 1000) });
}

export async function handleWsUpgrade(
  request: Request,
  env: Env,
  ownerUserId: string,
): Promise<Response> {
  return env.OWNER_HUB.getByName(ownerUserId).fetch(request);
}

export async function handleCreateMedicine(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  nowMs: number,
): Promise<Response> {
  const access = await requireOwnerAccess(env, auth, ownerUserId, "can_manage_meds");
  const { body, rawText } = await readJsonBody<MedicineInput>(request, 16_384);
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const validated = validateMedicineCreate(body);
  const activeCount = await env.DB.prepare(
    "SELECT COUNT(*) AS cnt FROM medicines WHERE owner_user_id = ? AND deleted_at_ms IS NULL AND is_active = 1",
  )
    .bind(ownerUserId)
    .first<{ cnt: number }>();
  if (validated.isActive === 1 && (activeCount?.cnt ?? 0) >= SERVICE_LIMITS.maxActiveMedicinesPerOwner) {
    throw new ApiError(
      409,
      "medicine_limit_reached",
      `Maximum ${SERVICE_LIMITS.maxActiveMedicinesPerOwner} active medicines per account`,
    );
  }

  if (!access.isOwner && access.link?.apply_mode !== "direct") {
    const proposal = await createProposal(env, {
      ownerUserId,
      actor: auth,
      entityType: "medicine",
      entityId: null,
      action: "create",
      baseRev: null,
      payload: validated,
      nowMs,
    });
    return commitIdempotency(env.DB, auth.userId, idem, 202, { status: "proposed", ...proposal }, nowMs);
  }

  const hub = env.OWNER_HUB.getByName(ownerUserId);
  const rev = await hub.bumpRev(ownerUserId);

  await env.DB.prepare(
    `INSERT INTO medicines
      (id, owner_user_id, name, dosage, unit, format, scheduled_time, food_timing, frequency,
       current_stock, refill_threshold, total_quantity, is_active, is_critical, instructions,
       created_at_ms, updated_at_ms, server_rev, last_modified_by_user_id)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(
      validated.id,
      ownerUserId,
      validated.name,
      validated.dosage,
      validated.unit,
      validated.format,
      validated.scheduledTime,
      validated.foodTiming,
      validated.frequency,
      validated.currentStock,
      validated.refillThreshold,
      validated.totalQuantity,
      validated.isActive,
      validated.isCritical,
      validated.instructions,
      nowMs,
      nowMs,
      rev,
      auth.userId,
    )
    .run();

  await hub.syncMedicineSchedule(ownerUserId, validated.id, nowMs);
  await writeAuditLog(env, {
    ownerUserId,
    actorUserId: auth.userId,
    actorDisplayName: auth.displayName,
    entityType: "medicine",
    entityId: validated.id,
    action: "create",
    after: validated,
    nowMs,
  });
  if (!access.isOwner) {
    await notifyOwnerOfRemoteEdit(
      env,
      ownerUserId,
      auth.displayName,
      `Added ${validated.name} ${validated.dosage} ${validated.unit} at ${validated.scheduledTime}.`,
      rev,
      nowMs,
      validated.id,
    );
  }

  return commitIdempotency(env.DB, auth.userId, idem, 201, { id: validated.id, serverRev: rev }, nowMs);
}

export async function handleUpdateMedicine(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  medId: string,
  nowMs: number,
): Promise<Response> {
  const access = await requireOwnerAccess(env, auth, ownerUserId, "can_manage_meds");
  const { body, rawText } = await readJsonBody<MedicineInput>(request, 16_384);
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const existing = await env.DB.prepare(
    "SELECT * FROM medicines WHERE id = ? AND owner_user_id = ? AND deleted_at_ms IS NULL",
  )
    .bind(medId, ownerUserId)
    .first<MedicineRow>();
  if (!existing) throw new ApiError(404, "medicine_not_found", "Medicine not found");

  if (typeof body.expectedRev !== "number" || body.expectedRev !== existing.server_rev) {
    throw new ApiError(409, "conflict", "Medicine was updated elsewhere", {
      currentRev: existing.server_rev,
      currentSnapshot: existing,
    });
  }

  const merged = validateMedicineCreate({
    id: existing.id,
    name: body.name ?? existing.name,
    dosage: body.dosage ?? existing.dosage,
    unit: body.unit ?? existing.unit,
    format: body.format ?? existing.format,
    scheduledTime: body.scheduledTime ?? existing.scheduled_time,
    foodTiming: body.foodTiming ?? existing.food_timing,
    frequency: body.frequency ?? existing.frequency,
    currentStock: body.currentStock ?? existing.current_stock,
    refillThreshold: body.refillThreshold ?? existing.refill_threshold,
    totalQuantity: body.totalQuantity ?? existing.total_quantity,
    isActive: body.isActive ?? existing.is_active === 1,
    isCritical: body.isCritical ?? existing.is_critical === 1,
    instructions: body.instructions ?? existing.instructions,
  });

  if (!access.isOwner && access.link?.apply_mode !== "direct") {
    const proposal = await createProposal(env, {
      ownerUserId,
      actor: auth,
      entityType: "medicine",
      entityId: medId,
      action: "update",
      baseRev: existing.server_rev,
      payload: merged,
      nowMs,
    });
    return commitIdempotency(env.DB, auth.userId, idem, 202, { status: "proposed", ...proposal }, nowMs);
  }

  const hub = env.OWNER_HUB.getByName(ownerUserId);
  const rev = await hub.bumpRev(ownerUserId);

  const res = await env.DB.prepare(
    `UPDATE medicines SET
      name = ?, dosage = ?, unit = ?, format = ?, scheduled_time = ?, food_timing = ?, frequency = ?,
      current_stock = ?, refill_threshold = ?, total_quantity = ?, is_active = ?, is_critical = ?,
      instructions = ?, updated_at_ms = ?, server_rev = ?, last_modified_by_user_id = ?
     WHERE id = ? AND owner_user_id = ? AND server_rev = ?`,
  )
    .bind(
      merged.name,
      merged.dosage,
      merged.unit,
      merged.format,
      merged.scheduledTime,
      merged.foodTiming,
      merged.frequency,
      merged.currentStock,
      merged.refillThreshold,
      merged.totalQuantity,
      merged.isActive,
      merged.isCritical,
      merged.instructions,
      nowMs,
      rev,
      auth.userId,
      medId,
      ownerUserId,
      existing.server_rev,
    )
    .run();
  if ((res.meta.changes ?? 0) === 0) {
    const latest = await env.DB.prepare("SELECT * FROM medicines WHERE id = ?").bind(medId).first();
    throw new ApiError(409, "conflict", "Concurrent medicine update detected", {
      currentSnapshot: latest,
    });
  }

  await markPendingProposalsStale(env, ownerUserId, "medicine", medId, nowMs);
  await hub.syncMedicineSchedule(ownerUserId, medId, nowMs);
  await writeAuditLog(env, {
    ownerUserId,
    actorUserId: auth.userId,
    actorDisplayName: auth.displayName,
    entityType: "medicine",
    entityId: medId,
    action: "update",
    before: existing,
    after: merged,
    nowMs,
  });
  if (!access.isOwner) {
    await notifyOwnerOfRemoteEdit(
      env,
      ownerUserId,
      auth.displayName,
      `Updated ${merged.name} (${merged.dosage} ${merged.unit}, ${merged.scheduledTime}).`,
      rev,
      nowMs,
      medId,
    );
  }

  return commitIdempotency(env.DB, auth.userId, idem, 200, { id: medId, serverRev: rev }, nowMs);
}

export async function handleDeleteMedicine(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  medId: string,
  nowMs: number,
): Promise<Response> {
  const access = await requireOwnerAccess(env, auth, ownerUserId, "can_manage_meds");
  const { body, rawText } = await readJsonBody<{ expectedRev?: number }>(request, 1_024).catch(() => ({
    body: {} as { expectedRev?: number },
    rawText: "{}",
  }));
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const existing = await env.DB.prepare(
    "SELECT * FROM medicines WHERE id = ? AND owner_user_id = ? AND deleted_at_ms IS NULL",
  )
    .bind(medId, ownerUserId)
    .first<MedicineRow>();
  if (!existing) throw new ApiError(404, "medicine_not_found", "Medicine not found");

  const expectedRev =
    body.expectedRev ??
    (Number.parseInt(new URL(request.url).searchParams.get("expectedRev") ?? "", 10) || -1);
  if (expectedRev !== existing.server_rev) {
    throw new ApiError(409, "conflict", "Medicine was updated elsewhere", {
      currentRev: existing.server_rev,
      currentSnapshot: existing,
    });
  }

  if (!access.isOwner && access.link?.apply_mode !== "direct") {
    const proposal = await createProposal(env, {
      ownerUserId,
      actor: auth,
      entityType: "medicine",
      entityId: medId,
      action: "delete",
      baseRev: existing.server_rev,
      payload: { name: existing.name, dosage: existing.dosage, unit: existing.unit },
      nowMs,
    });
    return commitIdempotency(env.DB, auth.userId, idem, 202, { status: "proposed", ...proposal }, nowMs);
  }

  const hub = env.OWNER_HUB.getByName(ownerUserId);
  const rev = await hub.bumpRev(ownerUserId);
  await env.DB.prepare(
    "UPDATE medicines SET deleted_at_ms = ?, updated_at_ms = ?, server_rev = ?, last_modified_by_user_id = ? WHERE id = ? AND owner_user_id = ?",
  )
    .bind(nowMs, nowMs, rev, auth.userId, medId, ownerUserId)
    .run();

  await markPendingProposalsStale(env, ownerUserId, "medicine", medId, nowMs);
  await hub.syncMedicineSchedule(ownerUserId, medId, nowMs);
  await writeAuditLog(env, {
    ownerUserId,
    actorUserId: auth.userId,
    actorDisplayName: auth.displayName,
    entityType: "medicine",
    entityId: medId,
    action: "delete",
    before: existing,
    nowMs,
  });
  if (!access.isOwner) {
    await notifyOwnerOfRemoteEdit(
      env,
      ownerUserId,
      auth.displayName,
      `Removed ${existing.name} ${existing.dosage} ${existing.unit}.`,
      rev,
      nowMs,
      medId,
    );
  }

  return commitIdempotency(env.DB, auth.userId, idem, 200, { ok: true, serverRev: rev }, nowMs);
}

export async function handleUpsertHydrationProfile(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  nowMs: number,
): Promise<Response> {
  const access = await requireOwnerAccess(env, auth, ownerUserId, "can_manage_water_settings");
  const { body, rawText } = await readJsonBody<HydrationInput>(request, 8_192);
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const existing = await env.DB.prepare("SELECT * FROM hydration_profiles WHERE owner_user_id = ?")
    .bind(ownerUserId)
    .first<HydrationProfileRow>();

  const owner = await env.DB.prepare("SELECT timezone_id FROM users WHERE id = ?")
    .bind(ownerUserId)
    .first<{ timezone_id: string }>();
  const validated = validateHydrationInput(body, existing?.timezone_id ?? owner?.timezone_id ?? "UTC");

  if (existing && (typeof body.expectedRev !== "number" || body.expectedRev !== existing.server_rev)) {
    throw new ApiError(409, "conflict", "Hydration profile was updated elsewhere", {
      currentRev: existing.server_rev,
      currentSnapshot: existing,
    });
  }

  if (!access.isOwner && access.link?.apply_mode !== "direct") {
    const proposal = await createProposal(env, {
      ownerUserId,
      actor: auth,
      entityType: "hydration_profile",
      entityId: ownerUserId,
      action: existing ? "update" : "create",
      baseRev: existing?.server_rev ?? null,
      payload: validated,
      nowMs,
    });
    return commitIdempotency(env.DB, auth.userId, idem, 202, { status: "proposed", ...proposal }, nowMs);
  }

  const hub = env.OWNER_HUB.getByName(ownerUserId);
  const rev = await hub.bumpRev(ownerUserId);

  await env.DB.prepare(
    `INSERT INTO hydration_profiles
      (owner_user_id, body_weight_kg, calorie_target, activity_level, wake_time, sleep_time,
       breakfast_time, lunch_time, dinner_time, pause_before_meal_minutes, pause_after_meal_minutes,
       custom_target_water_ml, timezone_id, server_rev, last_modified_by_user_id, updated_at_ms)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
     ON CONFLICT(owner_user_id) DO UPDATE SET
       body_weight_kg = excluded.body_weight_kg,
       calorie_target = excluded.calorie_target,
       activity_level = excluded.activity_level,
       wake_time = excluded.wake_time,
       sleep_time = excluded.sleep_time,
       breakfast_time = excluded.breakfast_time,
       lunch_time = excluded.lunch_time,
       dinner_time = excluded.dinner_time,
       pause_before_meal_minutes = excluded.pause_before_meal_minutes,
       pause_after_meal_minutes = excluded.pause_after_meal_minutes,
       custom_target_water_ml = excluded.custom_target_water_ml,
       timezone_id = excluded.timezone_id,
       server_rev = excluded.server_rev,
       last_modified_by_user_id = excluded.last_modified_by_user_id,
       updated_at_ms = excluded.updated_at_ms`,
  )
    .bind(
      ownerUserId,
      validated.bodyWeightKg,
      validated.calorieTarget,
      validated.activityLevel,
      validated.wakeTime,
      validated.sleepTime,
      validated.breakfastTime,
      validated.lunchTime,
      validated.dinnerTime,
      validated.pauseBeforeMealMinutes,
      validated.pauseAfterMealMinutes,
      validated.customTargetWaterMl,
      validated.timezoneId,
      rev,
      auth.userId,
      nowMs,
    )
    .run();

  await markPendingProposalsStale(env, ownerUserId, "hydration_profile", null, nowMs);
  await hub.syncHydrationSchedule(ownerUserId, nowMs);
  await writeAuditLog(env, {
    ownerUserId,
    actorUserId: auth.userId,
    actorDisplayName: auth.displayName,
    entityType: "hydration_profile",
    entityId: ownerUserId,
    action: existing ? "update" : "create",
    before: existing,
    after: validated,
    nowMs,
  });
  if (!access.isOwner) {
    await notifyOwnerOfRemoteEdit(
      env,
      ownerUserId,
      auth.displayName,
      "Updated your hydration schedule and targets.",
      rev,
      nowMs,
    );
  }

  return commitIdempotency(env.DB, auth.userId, idem, 200, { serverRev: rev }, nowMs);
}

export async function handleCreateDoseLog(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  nowMs: number,
): Promise<Response> {
  const access = await requireOwnerAccess(env, auth, ownerUserId, "can_log_on_behalf");
  const { body, rawText } = await readJsonBody<{
    id?: string;
    medicineId?: string;
    action?: string;
    scheduledSlotMs?: number | null;
    timestampMs?: number;
    notes?: string | null;
    stockDelta?: number;
  }>(request, 8_192);
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const medicineId = typeof body.medicineId === "string" ? body.medicineId.trim() : "";
  const action = typeof body.action === "string" ? body.action.trim().toLowerCase() : "";
  if (!medicineId || !DOMAIN_BOUNDS.validDoseActions.has(action)) {
    throw new ApiError(400, "validation_error", "Valid medicineId and action (taken/snooze/skip) required");
  }

  const med = await env.DB.prepare(
    "SELECT * FROM medicines WHERE id = ? AND owner_user_id = ? AND deleted_at_ms IS NULL",
  )
    .bind(medicineId, ownerUserId)
    .first<MedicineRow>();
  if (!med) throw new ApiError(404, "medicine_not_found", "Medicine not found");

  const logId = typeof body.id === "string" && UUID_REGEX.test(body.id) ? body.id : crypto.randomUUID();
  const tsMs =
    typeof body.timestampMs === "number" && Number.isFinite(body.timestampMs) && body.timestampMs > 0
      ? Math.trunc(body.timestampMs)
      : nowMs;
  const scheduledSlotMs =
    typeof body.scheduledSlotMs === "number" && Number.isFinite(body.scheduledSlotMs)
      ? Math.trunc(body.scheduledSlotMs)
      : null;
  const notes = typeof body.notes === "string" ? sanitizeDisplayText(body.notes, 300) : null;
  const stockDelta =
    body.stockDelta !== undefined
      ? asIntInRange(body.stockDelta, "stockDelta", -10, 10)
      : action === "taken"
        ? -1
        : 0;

  const hub = env.OWNER_HUB.getByName(ownerUserId);
  const rev = await hub.bumpRev(ownerUserId);

  const stmts: D1PreparedStatement[] = [
    env.DB.prepare(
      `INSERT INTO dose_logs
        (id, owner_user_id, medicine_id, medicine_name, dosage, unit, action, scheduled_slot_ms,
         timestamp_ms, notes, logged_by_user_id, stock_delta, server_rev, created_at_ms)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    ).bind(
      logId,
      ownerUserId,
      med.id,
      med.name,
      med.dosage,
      med.unit,
      action,
      scheduledSlotMs,
      tsMs,
      notes,
      auth.userId,
      stockDelta,
      rev,
      nowMs,
    ),
  ];

  if (stockDelta !== 0) {
    stmts.push(
      env.DB.prepare(
        `UPDATE medicines SET
          current_stock = MIN(?, MAX(?, current_stock + ?)),
          updated_at_ms = ?,
          server_rev = ?
         WHERE id = ? AND owner_user_id = ?`,
      ).bind(
        DOMAIN_BOUNDS.maxStock,
        DOMAIN_BOUNDS.minStock,
        stockDelta,
        nowMs,
        rev,
        med.id,
        ownerUserId,
      ),
    );
  }

  await env.DB.batch(stmts);
  await hub.handleDoseLogged(
    ownerUserId,
    med.id,
    scheduledSlotMs,
    action as "taken" | "snooze" | "skip",
    rev,
    nowMs,
  );

  const updatedMed = await env.DB.prepare("SELECT current_stock, refill_threshold FROM medicines WHERE id = ?")
    .bind(med.id)
    .first<{ current_stock: number; refill_threshold: number }>();

  const owner = await env.DB.prepare("SELECT display_name FROM users WHERE id = ?")
    .bind(ownerUserId)
    .first<{ display_name: string }>();
  const ownerName = owner?.display_name ?? "Your partner";

  // Notify owner if a caregiver logged on their behalf so the owner cancels their local alarm.
  if (!access.isOwner) {
    await emitAlert(env, {
      ownerUserId,
      recipientUserId: ownerUserId,
      linkId: null,
      alertType: "dose_activity",
      dedupKey: `behalf:${logId}`,
      entityId: med.id,
      title: `${auth.displayName} marked dose ${action}`,
      body: `${auth.displayName} marked ${med.name} ${med.dosage} ${med.unit} ${action}.`,
      redactedBody: `${auth.displayName} logged a dose update.`,
      rev,
      nowMs,
    });
  }

  // Notify subscribed partners for low stock and optional live dose activity.
  const links = await env.DB.prepare(
    `SELECT l.*, u.timezone_id AS recipient_tz
     FROM partner_links l
     JOIN users u ON u.id = l.partner_user_id
     WHERE l.owner_user_id = ? AND l.status = 'active' AND l.can_receive_alerts = 1`,
  )
    .bind(ownerUserId)
    .all<LinkRow & { recipient_tz: string }>();

  const dayBucket = Math.floor(nowMs / 86_400_000);
  for (const link of links.results) {
    if (link.partner_user_id === auth.userId) continue;
    if (
      updatedMed &&
      updatedMed.current_stock <= updatedMed.refill_threshold &&
      link.notify_low_stock === 1
    ) {
      await emitAlert(env, {
        ownerUserId,
        recipientUserId: link.partner_user_id,
        linkId: link.id,
        alertType: "low_stock",
        dedupKey: `lowstock:${med.id}:${dayBucket}`,
        entityId: med.id,
        title: `Low stock for ${ownerName}`,
        body: `${med.name} has ${updatedMed.current_stock} left (refill threshold ${updatedMed.refill_threshold}).`,
        redactedBody: `Low stock warning for ${ownerName}.`,
        rev,
        nowMs,
        respectQuietHours: { recipientTimezoneId: link.recipient_tz, link },
      });
    }
    if (link.notify_dose_activity === 1) {
      await emitAlert(env, {
        ownerUserId,
        recipientUserId: link.partner_user_id,
        linkId: link.id,
        alertType: "dose_activity",
        dedupKey: `activity:${logId}`,
        entityId: med.id,
        title: `${ownerName} logged a dose`,
        body: `${med.name} ${med.dosage} ${med.unit} marked ${action}.`,
        redactedBody: `Dose update from ${ownerName}.`,
        rev,
        nowMs,
        respectQuietHours: { recipientTimezoneId: link.recipient_tz, link },
      });
    }
  }

  return commitIdempotency(
    env.DB,
    auth.userId,
    idem,
    201,
    { id: logId, serverRev: rev, currentStock: updatedMed?.current_stock ?? med.current_stock },
    nowMs,
  );
}

export async function handleCreateWaterLog(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  nowMs: number,
): Promise<Response> {
  const access = await requireOwnerAccess(env, auth, ownerUserId, "can_log_on_behalf");
  const { body, rawText } = await readJsonBody<{
    id?: string;
    amountMl?: number;
    timestampMs?: number;
    mealContext?: string;
  }>(request, 4_096);
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const amountMl = asIntInRange(
    body.amountMl,
    "amountMl",
    DOMAIN_BOUNDS.minWaterLogMl,
    DOMAIN_BOUNDS.maxWaterLogMl,
  );
  const logId = typeof body.id === "string" && UUID_REGEX.test(body.id) ? body.id : crypto.randomUUID();
  const tsMs =
    typeof body.timestampMs === "number" && Number.isFinite(body.timestampMs) && body.timestampMs > 0
      ? Math.trunc(body.timestampMs)
      : nowMs;
  const mealContext =
    sanitizeDisplayText(typeof body.mealContext === "string" ? body.mealContext : "interval", 64) ||
    "interval";

  const hub = env.OWNER_HUB.getByName(ownerUserId);
  const rev = await hub.bumpRev(ownerUserId);

  await env.DB.prepare(
    `INSERT INTO water_logs (id, owner_user_id, amount_ml, timestamp_ms, meal_context, logged_by_user_id, server_rev, created_at_ms)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(logId, ownerUserId, amountMl, tsMs, mealContext, auth.userId, rev, nowMs)
    .run();

  if (!access.isOwner) {
    await emitAlert(env, {
      ownerUserId,
      recipientUserId: ownerUserId,
      linkId: null,
      alertType: "dose_activity",
      dedupKey: `waterbehalf:${logId}`,
      title: `${auth.displayName} logged water for you`,
      body: `Logged ${amountMl} mL (${mealContext}).`,
      redactedBody: `${auth.displayName} logged water intake.`,
      rev,
      nowMs,
    });
  }

  return commitIdempotency(env.DB, auth.userId, idem, 201, { id: logId, serverRev: rev }, nowMs);
}

export async function handleListAuditLogs(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
): Promise<Response> {
  await requireOwnerAccess(env, auth, ownerUserId, "can_view_logs");
  const url = new URL(request.url);
  const beforeMs = Number.parseInt(url.searchParams.get("beforeMs") ?? String(Date.now() + 1000), 10);
  const limit = Math.min(200, Math.max(1, Number.parseInt(url.searchParams.get("limit") ?? "100", 10) || 100));

  const rows = await env.DB.prepare(
    "SELECT * FROM audit_logs WHERE owner_user_id = ? AND created_at_ms < ? ORDER BY created_at_ms DESC LIMIT ?",
  )
    .bind(ownerUserId, beforeMs, limit)
    .all();

  return jsonOk({ auditLogs: rows.results });
}

export async function handleListProposals(
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
): Promise<Response> {
  await requireOwnerAccess(env, auth, ownerUserId);
  const rows = await env.DB.prepare(
    `SELECT p.*, u.display_name AS proposer_display_name
     FROM change_proposals p
     JOIN users u ON u.id = p.proposed_by_user_id
     WHERE p.owner_user_id = ?
     ORDER BY p.created_at_ms DESC
     LIMIT 200`,
  )
    .bind(ownerUserId)
    .all();
  return jsonOk({ proposals: rows.results });
}

export async function handleDecideProposal(
  request: Request,
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  proposalId: string,
  nowMs: number,
): Promise<Response> {
  if (auth.userId !== ownerUserId) {
    throw new ApiError(403, "forbidden", "Only the owner can approve or reject proposals");
  }
  const { body, rawText } = await readJsonBody<{ decision?: "approve" | "reject" }>(request, 1_024);
  const idem = await beginIdempotency(request, env.DB, auth.userId, rawText, nowMs);
  if (idem.cachedResponse) return idem.cachedResponse;

  const prop = await env.DB.prepare(
    "SELECT * FROM change_proposals WHERE id = ? AND owner_user_id = ?",
  )
    .bind(proposalId, ownerUserId)
    .first<{
      id: string;
      proposed_by_user_id: string;
      entity_type: "medicine" | "hydration_profile";
      entity_id: string | null;
      action: "create" | "update" | "delete";
      base_rev: number | null;
      payload_json: string;
      status: string;
      expires_at_ms: number;
    }>();

  if (!prop) throw new ApiError(404, "proposal_not_found", "Proposal not found");
  if (prop.expires_at_ms <= nowMs && prop.status === "pending") {
    await env.DB.prepare("UPDATE change_proposals SET status = 'expired', updated_at_ms = ? WHERE id = ?")
      .bind(nowMs, proposalId)
      .run();
    throw new ApiError(410, "proposal_expired", "Proposal expired after 7 days");
  }
  if (prop.status === "stale") {
    throw new ApiError(409, "stale_proposal", "Underlying record changed after this proposal was created");
  }
  if (prop.status !== "pending") {
    throw new ApiError(409, "proposal_closed", `Proposal is already ${prop.status}`);
  }

  const hub = env.OWNER_HUB.getByName(ownerUserId);
  if (body.decision === "reject") {
    await env.DB.prepare(
      "UPDATE change_proposals SET status = 'rejected', decided_at_ms = ?, decided_by_user_id = ?, updated_at_ms = ? WHERE id = ?",
    )
      .bind(nowMs, auth.userId, nowMs, proposalId)
      .run();
    await hub.cancelProposalJobs(proposalId);
    const rev = await hub.currentRev();
    await emitAlert(env, {
      ownerUserId,
      recipientUserId: prop.proposed_by_user_id,
      linkId: null,
      alertType: "proposal_decided",
      dedupKey: `prop_dec:${proposalId}`,
      entityId: proposalId,
      title: "Proposal rejected",
      body: `${auth.displayName} declined your proposed ${prop.entity_type.replace("_", " ")} change.`,
      redactedBody: "Your proposed change was declined.",
      rev,
      nowMs,
    });
    return commitIdempotency(env.DB, auth.userId, idem, 200, { status: "rejected" }, nowMs);
  }

  if (body.decision !== "approve") {
    throw new ApiError(400, "invalid_decision", "decision must be approve or reject");
  }

  const payload = JSON.parse(prop.payload_json) as Record<string, unknown>;
  const rev = await hub.bumpRev(ownerUserId);

  if (prop.entity_type === "medicine") {
    if (prop.action === "create") {
      const m = validateMedicineCreate(payload as MedicineInput);
      await env.DB.prepare(
        `INSERT INTO medicines
          (id, owner_user_id, name, dosage, unit, format, scheduled_time, food_timing, frequency,
           current_stock, refill_threshold, total_quantity, is_active, is_critical, instructions,
           created_at_ms, updated_at_ms, server_rev, last_modified_by_user_id)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      )
        .bind(
          m.id,
          ownerUserId,
          m.name,
          m.dosage,
          m.unit,
          m.format,
          m.scheduledTime,
          m.foodTiming,
          m.frequency,
          m.currentStock,
          m.refillThreshold,
          m.totalQuantity,
          m.isActive,
          m.isCritical,
          m.instructions,
          nowMs,
          nowMs,
          rev,
          prop.proposed_by_user_id,
        )
        .run();
      await hub.syncMedicineSchedule(ownerUserId, m.id, nowMs);
    } else if (prop.action === "update" && prop.entity_id) {
      const existing = await env.DB.prepare(
        "SELECT server_rev FROM medicines WHERE id = ? AND owner_user_id = ? AND deleted_at_ms IS NULL",
      )
        .bind(prop.entity_id, ownerUserId)
        .first<{ server_rev: number }>();
      if (!existing || existing.server_rev !== prop.base_rev) {
        await env.DB.prepare("UPDATE change_proposals SET status = 'stale', updated_at_ms = ? WHERE id = ?")
          .bind(nowMs, proposalId)
          .run();
        throw new ApiError(409, "stale_proposal", "Medicine changed since proposal was submitted");
      }
      const m = validateMedicineCreate(payload as MedicineInput);
      await env.DB.prepare(
        `UPDATE medicines SET
          name = ?, dosage = ?, unit = ?, format = ?, scheduled_time = ?, food_timing = ?, frequency = ?,
          current_stock = ?, refill_threshold = ?, total_quantity = ?, is_active = ?, is_critical = ?,
          instructions = ?, updated_at_ms = ?, server_rev = ?, last_modified_by_user_id = ?
         WHERE id = ? AND owner_user_id = ?`,
      )
        .bind(
          m.name,
          m.dosage,
          m.unit,
          m.format,
          m.scheduledTime,
          m.foodTiming,
          m.frequency,
          m.currentStock,
          m.refillThreshold,
          m.totalQuantity,
          m.isActive,
          m.isCritical,
          m.instructions,
          nowMs,
          rev,
          prop.proposed_by_user_id,
          prop.entity_id,
          ownerUserId,
        )
        .run();
      await markPendingProposalsStale(env, ownerUserId, "medicine", prop.entity_id, nowMs);
      await hub.syncMedicineSchedule(ownerUserId, prop.entity_id, nowMs);
    } else if (prop.action === "delete" && prop.entity_id) {
      const existing = await env.DB.prepare(
        "SELECT server_rev FROM medicines WHERE id = ? AND owner_user_id = ? AND deleted_at_ms IS NULL",
      )
        .bind(prop.entity_id, ownerUserId)
        .first<{ server_rev: number }>();
      if (!existing || existing.server_rev !== prop.base_rev) {
        await env.DB.prepare("UPDATE change_proposals SET status = 'stale', updated_at_ms = ? WHERE id = ?")
          .bind(nowMs, proposalId)
          .run();
        throw new ApiError(409, "stale_proposal", "Medicine changed since proposal was submitted");
      }
      await env.DB.prepare(
        "UPDATE medicines SET deleted_at_ms = ?, updated_at_ms = ?, server_rev = ?, last_modified_by_user_id = ? WHERE id = ? AND owner_user_id = ?",
      )
        .bind(nowMs, nowMs, rev, prop.proposed_by_user_id, prop.entity_id, ownerUserId)
        .run();
      await markPendingProposalsStale(env, ownerUserId, "medicine", prop.entity_id, nowMs);
      await hub.syncMedicineSchedule(ownerUserId, prop.entity_id, nowMs);
    }
  } else {
    const existing = await env.DB.prepare(
      "SELECT server_rev FROM hydration_profiles WHERE owner_user_id = ?",
    )
      .bind(ownerUserId)
      .first<{ server_rev: number }>();
    if (prop.base_rev !== null && existing && existing.server_rev !== prop.base_rev) {
      await env.DB.prepare("UPDATE change_proposals SET status = 'stale', updated_at_ms = ? WHERE id = ?")
        .bind(nowMs, proposalId)
        .run();
      throw new ApiError(409, "stale_proposal", "Hydration profile changed since proposal was submitted");
    }
    const h = validateHydrationInput(payload as HydrationInput, auth.timezoneId);
    await env.DB.prepare(
      `INSERT INTO hydration_profiles
        (owner_user_id, body_weight_kg, calorie_target, activity_level, wake_time, sleep_time,
         breakfast_time, lunch_time, dinner_time, pause_before_meal_minutes, pause_after_meal_minutes,
         custom_target_water_ml, timezone_id, server_rev, last_modified_by_user_id, updated_at_ms)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT(owner_user_id) DO UPDATE SET
         body_weight_kg = excluded.body_weight_kg,
         calorie_target = excluded.calorie_target,
         activity_level = excluded.activity_level,
         wake_time = excluded.wake_time,
         sleep_time = excluded.sleep_time,
         breakfast_time = excluded.breakfast_time,
         lunch_time = excluded.lunch_time,
         dinner_time = excluded.dinner_time,
         pause_before_meal_minutes = excluded.pause_before_meal_minutes,
         pause_after_meal_minutes = excluded.pause_after_meal_minutes,
         custom_target_water_ml = excluded.custom_target_water_ml,
         timezone_id = excluded.timezone_id,
         server_rev = excluded.server_rev,
         last_modified_by_user_id = excluded.last_modified_by_user_id,
         updated_at_ms = excluded.updated_at_ms`,
    )
      .bind(
        ownerUserId,
        h.bodyWeightKg,
        h.calorieTarget,
        h.activityLevel,
        h.wakeTime,
        h.sleepTime,
        h.breakfastTime,
        h.lunchTime,
        h.dinnerTime,
        h.pauseBeforeMealMinutes,
        h.pauseAfterMealMinutes,
        h.customTargetWaterMl,
        h.timezoneId,
        rev,
        prop.proposed_by_user_id,
        nowMs,
      )
      .run();
    await hub.syncHydrationSchedule(ownerUserId, nowMs);
  }

  await env.DB.prepare(
    "UPDATE change_proposals SET status = 'approved', decided_at_ms = ?, decided_by_user_id = ?, updated_at_ms = ? WHERE id = ?",
  )
    .bind(nowMs, auth.userId, nowMs, proposalId)
    .run();
  await hub.cancelProposalJobs(proposalId);
  await writeAuditLog(env, {
    ownerUserId,
    actorUserId: auth.userId,
    actorDisplayName: auth.displayName,
    entityType: "proposal",
    entityId: proposalId,
    action: "approve",
    after: payload,
    nowMs,
  });
  await emitAlert(env, {
    ownerUserId,
    recipientUserId: prop.proposed_by_user_id,
    linkId: null,
    alertType: "proposal_decided",
    dedupKey: `prop_dec:${proposalId}`,
    entityId: proposalId,
    title: "Proposal approved",
    body: `${auth.displayName} approved your proposed ${prop.entity_type.replace("_", " ")} change.`,
    redactedBody: "Your proposed change was approved.",
    rev,
    nowMs,
  });

  return commitIdempotency(env.DB, auth.userId, idem, 200, { status: "approved", serverRev: rev }, nowMs);
}

export async function handleWithdrawProposal(
  env: Env,
  auth: AuthenticatedContext,
  ownerUserId: string,
  proposalId: string,
  nowMs: number,
): Promise<Response> {
  const res = await env.DB.prepare(
    "UPDATE change_proposals SET status = 'withdrawn', updated_at_ms = ? WHERE id = ? AND owner_user_id = ? AND proposed_by_user_id = ? AND status = 'pending'",
  )
    .bind(nowMs, proposalId, ownerUserId, auth.userId)
    .run();
  if ((res.meta.changes ?? 0) === 0) {
    throw new ApiError(404, "proposal_not_found", "Pending proposal not found");
  }
  await env.OWNER_HUB.getByName(ownerUserId).cancelProposalJobs(proposalId);
  return jsonOk({ ok: true });
}
