import test from "node:test";
import assert from "node:assert/strict";

const migration = (await import("node:fs/promises")).readFile(
  new URL("../../supabase/migrations/20261212170000_add_approved_source_onboarding.sql", import.meta.url),
  "utf8"
);

test("onboarding requires explicit authority, permission and public-access evidence", async () => {
  const sql = await migration;
  assert.match(sql, /permission_basis text not null/i);
  assert.match(sql, /public_access_confirmed boolean not null default false/i);
  assert.match(sql, /robots_allows_collection boolean not null default false/i);
  assert.match(sql, /technical_review_status = 'passed'/i);
});

test("provisioning accepts only approved candidates and ready onboarding reviews", async () => {
  const sql = await migration;
  assert.match(sql, /onboarding_status <> 'ready_for_provisioning'/i);
  assert.match(sql, /v_candidate\.review_status <> 'approved'/i);
});

test("provisioning always creates inactive source and disabled endpoint", async () => {
  const sql = await migration;
  assert.match(sql, /access_notes, is_active\)[\s\S]*?values\s*\([\s\S]*?\bfalse\b/i);
  assert.match(sql, /rate_limit_per_minute, is_enabled\)[\s\S]*?values\s*\([\s\S]*?\bfalse\b/i);
  assert.match(sql, /source_provisioned_inactive/i);
});

test("provisioning function is restricted to source managers", async () => {
  const sql = await migration;
  assert.match(sql, /private\.has_admin_role\(array\['super_admin','source_manager'\]\)/i);
  assert.match(sql, /grant execute on function public\.provision_approved_source\(uuid\) to authenticated/i);
  assert.match(sql, /mark_source_ready_for_provisioning/i);
  assert.match(sql, /interval '7 days'/i);
  assert.match(sql, /as \$onboarding\$/i);
});
