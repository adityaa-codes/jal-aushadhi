import type { Env } from "./env";
import { ApiError, errorResponse, jsonOk } from "./errors";
import { assertPartnerModeAndVersion, isPartnerModeEnabled } from "./http";
import { OwnerHubDO } from "./owner_hub_do";
import { requireAuth } from "./auth_middleware";
import { runRetentionPrune } from "./retention";
import {
  handleDeleteAccount,
  handleExportAccount,
  handleGetMe,
  handlePatchMe,
  handleRequestEmailChange,
  handleRevokeAllSessions,
  handleVerifyEmailChange,
} from "./routes/account";
import { handleListAlerts, handleMarkAlertRead } from "./routes/alerts";
import {
  handleLogout,
  handleRefreshToken,
  handleRequestOtp,
  handleVerifyOtp,
} from "./routes/auth";
import {
  handleApproveLink,
  handleClaimInvite,
  handleCreateInvite,
  handleListLinks,
  handleManualNudge,
  handlePatchLink,
  handleRevokeLink,
} from "./routes/links";
import {
  handleCreateDoseLog,
  handleCreateMedicine,
  handleCreateWaterLog,
  handleDecideProposal,
  handleDeleteMedicine,
  handleListAuditLogs,
  handleListProposals,
  handleSyncPull,
  handleUpdateMedicine,
  handleUpsertHydrationProfile,
  handleWithdrawProposal,
  handleWsTicket,
  handleWsUpgrade,
} from "./routes/regimen";

export { OwnerHubDO };

function matchRoute(
  pathname: string,
  pattern: string,
): Record<string, string> | null {
  const actual = pathname.split("/").filter(Boolean);
  const expected = pattern.split("/").filter(Boolean);
  if (actual.length !== expected.length) return null;
  const params: Record<string, string> = {};
  for (let i = 0; i < expected.length; i += 1) {
    const exp = expected[i]!;
    const act = actual[i]!;
    if (exp.startsWith(":")) {
      params[exp.slice(1)] = decodeURIComponent(act);
    } else if (exp !== act) {
      return null;
    }
  }
  return params;
}

export async function routeRequest(request: Request, env: Env, nowMs = Date.now()): Promise<Response> {
  const url = new URL(request.url);
  const path = url.pathname;
  const method = request.method.toUpperCase();

  // Public health & remote kill switch (Q22)
  if (method === "GET" && path === "/health") {
    return jsonOk({ ok: true, env: env.ENVIRONMENT });
  }
  if (method === "GET" && path === "/v1/config") {
    return jsonOk({
      partnerModeEnabled: isPartnerModeEnabled(env),
      minAppVersion: env.MIN_APP_VERSION,
      maintenanceMessage: env.MAINTENANCE_MESSAGE ?? null,
    });
  }

  // Public security action link from old-email change alert (Q21)
  if ((method === "GET" || method === "POST") && path === "/v1/me/security/revoke-all") {
    const token =
      url.searchParams.get("token") ??
      ((await request.json().catch(() => ({}))) as { token?: string }).token ??
      "";
    return handleRevokeAllSessions(token, env, nowMs);
  }

  // WebSocket upgrade authenticates via single-use ticket inside OwnerHubDO
  const wsParams = method === "GET" ? matchRoute(path, "/v1/owners/:ownerId/ws") : null;
  if (wsParams?.["ownerId"]) {
    assertPartnerModeAndVersion(request, env);
    return handleWsUpgrade(request, env, wsParams["ownerId"]);
  }

  assertPartnerModeAndVersion(request, env);

  // Public auth endpoints
  if (method === "POST" && path === "/v1/auth/request-otp") {
    return handleRequestOtp(request, env, nowMs);
  }
  if (method === "POST" && path === "/v1/auth/verify-otp") {
    return handleVerifyOtp(request, env, nowMs);
  }
  if (method === "POST" && path === "/v1/auth/refresh") {
    return handleRefreshToken(request, env, nowMs);
  }

  // Authenticated routes
  const auth = await requireAuth(request, env, nowMs);

  if (method === "POST" && path === "/v1/auth/logout") {
    return handleLogout(env, auth.sessionId, auth.deviceId, nowMs);
  }
  if (method === "GET" && path === "/v1/me") {
    return handleGetMe(env, auth);
  }
  if (method === "PATCH" && path === "/v1/me") {
    return handlePatchMe(request, env, auth, nowMs);
  }
  if (method === "POST" && path === "/v1/me/email/request-change") {
    return handleRequestEmailChange(request, env, auth, nowMs);
  }
  if (method === "POST" && path === "/v1/me/email/verify-change") {
    return handleVerifyEmailChange(request, env, auth, nowMs);
  }
  if (method === "GET" && path === "/v1/me/export") {
    return handleExportAccount(env, auth);
  }
  if (method === "DELETE" && path === "/v1/me") {
    return handleDeleteAccount(env, auth);
  }

  // Invites & partner links
  if (method === "POST" && path === "/v1/invites") {
    return handleCreateInvite(request, env, auth, nowMs);
  }
  if (method === "POST" && path === "/v1/invites/claim") {
    return handleClaimInvite(request, env, auth, nowMs);
  }
  if (method === "GET" && path === "/v1/links") {
    return handleListLinks(env, auth);
  }
  const approveMatch = method === "POST" ? matchRoute(path, "/v1/links/:id/approve") : null;
  if (approveMatch?.["id"]) {
    return handleApproveLink(request, env, auth, approveMatch["id"], nowMs);
  }
  const nudgeMatch = method === "POST" ? matchRoute(path, "/v1/links/:id/nudge") : null;
  if (nudgeMatch?.["id"]) {
    return handleManualNudge(request, env, auth, nudgeMatch["id"], nowMs);
  }
  const linkMatch = matchRoute(path, "/v1/links/:id");
  if (linkMatch?.["id"]) {
    if (method === "PATCH") return handlePatchLink(request, env, auth, linkMatch["id"], nowMs);
    if (method === "DELETE") return handleRevokeLink(env, auth, linkMatch["id"], nowMs);
  }

  // Alerts
  if (method === "GET" && path === "/v1/alerts") {
    return handleListAlerts(request, env, auth);
  }
  const alertReadMatch = method === "POST" ? matchRoute(path, "/v1/alerts/:id/read") : null;
  if (alertReadMatch?.["id"]) {
    return handleMarkAlertRead(env, auth, alertReadMatch["id"], nowMs);
  }

  // Owner-scoped sync, medicines, hydration, logs, proposals
  const syncMatch = method === "GET" ? matchRoute(path, "/v1/owners/:ownerId/sync") : null;
  if (syncMatch?.["ownerId"]) {
    return handleSyncPull(request, env, auth, syncMatch["ownerId"]);
  }
  const wsTicketMatch = method === "POST" ? matchRoute(path, "/v1/owners/:ownerId/ws-ticket") : null;
  if (wsTicketMatch?.["ownerId"]) {
    return handleWsTicket(env, auth, wsTicketMatch["ownerId"], nowMs);
  }
  const medsBaseMatch = method === "POST" ? matchRoute(path, "/v1/owners/:ownerId/medicines") : null;
  if (medsBaseMatch?.["ownerId"]) {
    return handleCreateMedicine(request, env, auth, medsBaseMatch["ownerId"], nowMs);
  }
  const medItemMatch = matchRoute(path, "/v1/owners/:ownerId/medicines/:medId");
  if (medItemMatch?.["ownerId"] && medItemMatch["medId"]) {
    if (method === "PATCH") {
      return handleUpdateMedicine(
        request,
        env,
        auth,
        medItemMatch["ownerId"],
        medItemMatch["medId"],
        nowMs,
      );
    }
    if (method === "DELETE") {
      return handleDeleteMedicine(
        request,
        env,
        auth,
        medItemMatch["ownerId"],
        medItemMatch["medId"],
        nowMs,
      );
    }
  }
  const hydrationMatch =
    method === "PUT" ? matchRoute(path, "/v1/owners/:ownerId/hydration-profile") : null;
  if (hydrationMatch?.["ownerId"]) {
    return handleUpsertHydrationProfile(request, env, auth, hydrationMatch["ownerId"], nowMs);
  }
  const doseLogMatch = method === "POST" ? matchRoute(path, "/v1/owners/:ownerId/dose-logs") : null;
  if (doseLogMatch?.["ownerId"]) {
    return handleCreateDoseLog(request, env, auth, doseLogMatch["ownerId"], nowMs);
  }
  const waterLogMatch = method === "POST" ? matchRoute(path, "/v1/owners/:ownerId/water-logs") : null;
  if (waterLogMatch?.["ownerId"]) {
    return handleCreateWaterLog(request, env, auth, waterLogMatch["ownerId"], nowMs);
  }
  const auditMatch = method === "GET" ? matchRoute(path, "/v1/owners/:ownerId/audit-logs") : null;
  if (auditMatch?.["ownerId"]) {
    return handleListAuditLogs(request, env, auth, auditMatch["ownerId"]);
  }
  const propsBaseMatch = method === "GET" ? matchRoute(path, "/v1/owners/:ownerId/proposals") : null;
  if (propsBaseMatch?.["ownerId"]) {
    return handleListProposals(env, auth, propsBaseMatch["ownerId"]);
  }
  const propDecideMatch =
    method === "POST" ? matchRoute(path, "/v1/owners/:ownerId/proposals/:pid/decide") : null;
  if (propDecideMatch?.["ownerId"] && propDecideMatch["pid"]) {
    return handleDecideProposal(
      request,
      env,
      auth,
      propDecideMatch["ownerId"],
      propDecideMatch["pid"],
      nowMs,
    );
  }
  const propDeleteMatch =
    method === "DELETE" ? matchRoute(path, "/v1/owners/:ownerId/proposals/:pid") : null;
  if (propDeleteMatch?.["ownerId"] && propDeleteMatch["pid"]) {
    return handleWithdrawProposal(
      env,
      auth,
      propDeleteMatch["ownerId"],
      propDeleteMatch["pid"],
      nowMs,
    );
  }

  throw new ApiError(404, "not_found", `Route not found: ${method} ${path}`);
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    try {
      return await routeRequest(request, env);
    } catch (err) {
      return errorResponse(err);
    }
  },

  async scheduled(_controller: ScheduledController, env: Env, ctx: ExecutionContext): Promise<void> {
    ctx.waitUntil(runRetentionPrune(env, Date.now()));
  },
} satisfies ExportedHandler<Env>;
