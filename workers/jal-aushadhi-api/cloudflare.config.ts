import { bindings, defineConfig, exports, triggers } from "cf/config";

// Replace placeholder D1 database IDs after creating databases with `cf d1 create`.
// Deploy staging via `CLOUDFLARE_ENV=staging cf deploy` and production via `cf deploy`.
export default defineConfig(() => {
  const isStaging = process.env["CLOUDFLARE_ENV"] === "staging";
  const workerName = isStaging ? "jal-aushadhi-api-staging" : "jal-aushadhi-api";
  const hostname = isStaging
    ? "jal-aushadhi-api-staging.adityaaships.com"
    : "jal-aushadhi-api.adityaaships.com";

  return {
    accountId: "162f6442b43603e49bde28048cdabbd4",
    worker: {
      name: workerName,
      compatibilityDate: "2026-12-21",
      compatibilityFlags: ["nodejs_compat"],
      entrypoint: "src/index.ts",
      exports: {
        OwnerHubDO: exports.durableObject({ storage: "sqlite" }),
      },
      triggers: [
        triggers.fetch({
          pattern: `${hostname}/*`,
          zone: "adityaaships.com",
        }),
        triggers.scheduled({
          schedule: "0 3 * * *",
        }),
      ],
      env: {
        ENVIRONMENT: bindings.text(isStaging ? "staging" : "production"),
        PARTNER_MODE_ENABLED: bindings.text("true"),
        MIN_APP_VERSION: bindings.text("1.2.0"),
        EMAIL_FROM: bindings.text("noreply@adityaaships.com"),
        API_BASE_URL: bindings.text(`https://${hostname}`),
        JWT_SECRET: bindings.secret(),
        OTP_PEPPER: bindings.secret(),
        FCM_SERVICE_ACCOUNT_JSON: bindings.secret(),
        DB: bindings.d1({
          name: isStaging ? "jal-aushadhi-staging" : "jal-aushadhi-production",
          id: isStaging
            ? "07dadcd9-f003-4503-96de-c8dc40ea25ba"
            : "a98fc40b-b9f8-46df-88fd-9644207f5096",
        }),
        OWNER_HUB: bindings.durableObject({
          worker: workerName,
          exportName: "OwnerHubDO",
        }),
        EMAIL: bindings.sendEmail(),
      },
    },
  };
});
