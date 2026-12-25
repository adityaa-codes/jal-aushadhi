import type { Env } from "../src/env";

declare module "cloudflare:workers" {
  interface ProvidedEnv extends Env {
    TEST_MIGRATION_SQL: string;
  }
}
