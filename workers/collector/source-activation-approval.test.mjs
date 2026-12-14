import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const sql = await readFile(
  new URL("../../supabase/migrations/20261214100000_add_source_activation_approval.sql", import.meta.url),
  "utf8",
);

test("activation reviews are private to authorized admin roles", () => {
  assert.match(sql, /alter table public\.source_activation_reviews enable row level security/i);
  assert.match(sql, /revoke all on public\.source_activation_reviews from public, anon, authenticated/i);
  assert.match(sql, /private\.has_admin_role\(array\['super_admin','source_manager','reviewer'\]\)/i);
});

test("activation request requires current evidence and exact endpoint host", () => {
  assert.match(sql, /lower\(trim\(p_allowlist_host\)\) <> v_host/i);
  assert.match(sql, /p_collector_allowlist_confirmed/i);
  assert.match(sql, /p_permission_reconfirmed_at < now\(\) - interval '7 days'/i);
  assert.match(sql, /p_robots_rechecked_at < now\(\) - interval '7 days'/i);
  assert.match(sql, /p_terms_rechecked_at < now\(\) - interval '30 days'/i);
  assert.match(sql, /technical_smoke_test_notes/i);
});

test("only a different super admin can approve a pending request", () => {
  assert.match(sql, /private\.has_admin_role\(array\['super_admin'\]\)/i);
  assert.match(sql, /v_review\.requested_by = \(select auth\.uid\(\)\)/i);
  assert.match(sql, /activation_status <> 'pending_approval'/i);
});

test("approval rechecks source-link approval and enables source and endpoint atomically", () => {
  assert.match(sql, /v_candidate\.review_status <> 'approved'/i);
  assert.match(sql, /set is_active = true/i);
  assert.match(sql, /set is_enabled = true, next_check_at = now\(\)/i);
  assert.match(sql, /source_activated/i);
  assert.match(sql, /requested_by.*approved_by/s);
});

test("activation workflow never writes collector deployment secrets or allowlist configuration", () => {
  assert.doesNotMatch(sql, /service_role_key|supabase_service_role|process\.env|set_config/i);
  assert.match(sql, /does not modify deployment environment variables/i);
});
