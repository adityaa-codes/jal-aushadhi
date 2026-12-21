import fs from "node:fs";
import path from "node:path";
import { cloudflareTest } from "@cloudflare/vitest-plugin";
import { defineConfig } from "vitest/config";

const migrationSql = fs.readFileSync(
  path.resolve(import.meta.dirname, "./migrations/0001_initial.sql"),
  "utf8",
);

export default defineConfig({
  plugins: [
    cloudflareTest({
      main: "./src/index.ts",
      miniflare: {
        compatibilityDate: "2026-12-21",
        compatibilityFlags: ["nodejs_compat"],
        d1Databases: {
          DB: "test-db",
        },
        durableObjects: {
          OWNER_HUB: {
            className: "OwnerHubDO",
            useSQLite: true,
          },
        },
        bindings: {
          ENVIRONMENT: "test",
          PARTNER_MODE_ENABLED: "true",
          MIN_APP_VERSION: "1.2.0",
          EMAIL_FROM: "noreply@adityaaships.com",
          API_BASE_URL: "https://jal-aushadhi-api-staging.adityaaships.com",
          JWT_SECRET: "test-jwt-secret-key-0123456789abcdef",
          OTP_PEPPER: "test-otp-pepper-0123456789abcdef",
          TEST_MIGRATION_SQL: migrationSql,
        },
      },
    }),
  ],
  test: {
    include: ["test/**/*.test.ts"],
  },
});
