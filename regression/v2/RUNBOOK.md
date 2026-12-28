# AR-3 v2 — verified TEST-only regression

Status on 2026-12-28: **85/85 operational scenarios PASS in TEST**, corrected P05 included, with 34/34 preservation scopes matched after each suite and at final verification. Tested commit: `949e89977193ad929364f0b68b78e0aae65a264e`. See manifest for verified results. Do not merge, deploy, or rerun without separate approval. The legacy regression folder and both deployed main branches remain untouched.

## What changed and why

- Retain 85 IDs across 7 operational suites; the existing TEST inventory, transaction history, sales orders, corrections, users, and audit records are legitimate data, not residue.
- Replace the empty-shell gate with a fail-closed readiness/residue check and row-content comparison. Every suite locks all 33 reviewed public base tables against concurrent writes (NOWAIT) in its outer transaction, then fingerprints them and auth user IDs. Each scenario retains its deliberate private exception rollback. Before returning results, compare all 34 scopes within the same transaction. Final ROLLBACK is mandatory. Auth sessions and sequence values are not part of preservation scope; PostgreSQL sequences may advance, and must never be reset. Keep TEST idle.
- Restrict picking audit assertions to the synthetic SO/transaction and simulated Owner; count independent SO-0 PICKs only for the fixture SKU, not existing TEST orders.
- U07 validates exact-output rejection and unchanged observable state. U08 validates exact BREAK then a separate SO-0 damaged-item deduction with reason and audit. The obsolete variance-confirmation wrapper/trigger are no longer called.
- The TEST Receiving report EXECUTE grant for PUBLIC/anon was removed; authenticated/service_role were retained; confirmed exact LIVE parity. All public table fingerprints and user IDs matched before/after that ACL-only migration.
- Phase 3 readiness gate 34/34 and a guard-only rollback dry run with 34 matched fingerprint scopes passed on 2026-12-28. All 85 scenario bodies also compiled as never-invoked, transaction-local pg_temp functions with check_function_bodies=on (syntax validation only). Those Phase 3 checks did not execute operational scenarios. The separately approved Phase 4 rerun on the corrected P05 version subsequently passed all 85 operational scenarios.

## Reviewed baseline

Use the exact schema and privilege fingerprints in AR3-SUITE-MANIFEST.json; the old baseline remains unmodified. Compare the per-signature function inventory with its exact four reviewed deltas; never accept new drift merely by recording current hashes.

- TEST-only V1 manual Supabase log usage read/save RPCs are legacy and unused by current frontends (V2); retain them, no deletion.
- Inventory snapshot body differs in whitespace; dashboard snapshot body differs in explicit equivalent output column aliases. Effective grants match. Both are recorded by signature and separate hashes.
- Both current databases use the same null-expiry-safe apply_stock_delta and exact-output UOM audit trigger. This is an approved business-rule evolution from old AR-3, not a relaxation of the test.
- Open separate defect: LIVE app.js has two callers but lacks getSystemHistoryPreview(), present in TEST. Do not claim identical frontend behavior. Before Phase 4, obtain explicit approval to limit the run to TEST operational RPC scope while this known LIVE defect remains, or separately correct and re-review it via the usual release workflow. No LIVE write is authorized here.

## Procedure for future full reruns (separate approval)

1. Verify exact connector project: TEST Supabase `gfswztynzocobxbtaitc`, TEST GitHub `jemagno1030/IFTC-WMS-TEST-REGRESSION`. Never send transactional scripts or the ACL migration to LIVE `sqpxgwhhfxojzblitnni`. Confirm TEST cluster 7678069749886157684 and the reviewed branch content. Record current LIVE and TEST main heads, compare reviewed environment-specific frontend differences, and stop on any new drift.
2. Ensure no TEST user is doing operational work; no active locks or SO-0 adjustment sessions. Run `sql/01-readonly-baseline.sql` and `sql/02-function-inventory-readonly.sql` on LIVE and TEST read-only; compare exact reviewed baseline + known exceptions. Run `sql/10-ar3-readiness-residue-readonly.sql` on TEST, require 34/34. If a legitimate identity/location change occurs, stop and review it rather than bypassing guards.
3. Capture private read-only `sql/00-preservation-fingerprint-readonly.sql` on TEST and retain all returned table names, counts and digests for comparison. Do not commit digests or expose any record content. Run `sql/11-guard-dry-run-rollback.sql` if re-verification is needed, require 34 scopes and zero scenarios.
4. Run complete SQL files 03–09 **only on TEST**, each in a single privileged postgres connector connection. Require the manifest's expected IDs and total, fail=0, preservation_pass=true and preserved_table_count=34. Stop after any missing result, failure, SQL error, or unexpected preflight. Never execute fragments or COMMIT. If execution aborts, issue ROLLBACK on the same connection when necessary and verify external fingerprints and residue before continuing.
5. Compare external before/after fingerprints after each suite and after the full run; all 34 scopes must match exactly. Re-run 10, require 34/34. If any mismatch, stop and investigate; never delete records or reset TEST to force success.
6. Report 85/85 only after all actual results and preservation gates pass. LIVE remains read-only even if TEST passes. Manual camera/QR/printing/layout/visual checks remain separate.
7. Test locks are temporary; if a lock cannot be acquired, do not force or terminate other user sessions. Do not run during concurrent TEST activity.

The protection covers the 33 reviewed public tables and auth ID membership; it does not guarantee unchanged sequence values, managed auth session metadata, or external service side effects. No operational scenario is claimed to have passed in Phase 3.
