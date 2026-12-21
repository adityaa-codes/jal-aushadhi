import type { Env } from "./env";

export async function sendOtpEmail(
  env: Env,
  toEmail: string,
  code: string,
  purpose: "login" | "change_email",
): Promise<void> {
  const label = purpose === "login" ? "sign in to" : "confirm your new email on";
  const subject = `Your Jal Aushadhi verification code: ${code}`;
  const text = [
    `Use this 6-digit code to ${label} Jal Aushadhi Partner Mode:`,
    "",
    code,
    "",
    "This code expires in 10 minutes. If you did not request it, ignore this email.",
  ].join("\n");
  const html = `<p>Use this 6-digit code to ${label} Jal Aushadhi Partner Mode:</p><p style="font-size:24px;font-weight:700;letter-spacing:4px;">${code}</p><p>This code expires in 10 minutes. If you did not request it, ignore this email.</p>`;

  if (!env.EMAIL) {
    console.log(JSON.stringify({ level: "info", event: "otp_email_skipped_no_binding", purpose }));
    return;
  }

  await env.EMAIL.send({
    from: { email: env.EMAIL_FROM, name: "Jal Aushadhi" },
    to: toEmail,
    subject,
    text,
    html,
  });
}

export async function sendEmailChangedAlert(
  env: Env,
  oldEmail: string,
  newEmail: string,
  revokeToken: string,
): Promise<void> {
  const base = env.API_BASE_URL ?? "https://jal-aushadhi-api.adityaaships.com";
  const revokeUrl = `${base}/v1/me/security/revoke-all?token=${encodeURIComponent(revokeToken)}`;
  const subject = "Your Jal Aushadhi email address was changed";
  const text = [
    `Your Jal Aushadhi Partner Mode email was changed to ${newEmail}.`,
    "",
    "If you did not make this change, revoke all active sessions immediately:",
    revokeUrl,
    "",
    "This link expires in 72 hours.",
  ].join("\n");
  const html = `<p>Your Jal Aushadhi Partner Mode email was changed to <strong>${newEmail}</strong>.</p><p>If you did not make this change, revoke all active sessions immediately:</p><p><a href="${revokeUrl}">Revoke all sessions</a></p><p>This link expires in 72 hours.</p>`;

  if (!env.EMAIL) {
    console.log(JSON.stringify({ level: "info", event: "email_change_alert_skipped_no_binding" }));
    return;
  }

  await env.EMAIL.send({
    from: { email: env.EMAIL_FROM, name: "Jal Aushadhi Security" },
    to: oldEmail,
    subject,
    text,
    html,
  });
}
