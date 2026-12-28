-- AR-3 v2 safety guard dry run: ZERO operational scenarios.
-- TEST ONLY: jemagno1030/IFTC-WMS-TEST-REGRESSION
-- Supabase project: gfswztynzocobxbtaitc
-- Only transaction-local locks, temp tables and role/claim setup; no permanent application operations.
-- Each scenario rolls back its own fixtures using a caught private exception.
-- Result rows survive the scenario subtransaction; final ROLLBACK removes them.
-- No database objects are installed. Sequence gaps are expected; never reset them.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '120s';
-- Execute the entire file in ONE connection as the SQL-editor/connector runner.
-- Never select and execute just a scenario. External Project Lock and baseline
-- comparisons in RUNBOOK.md are mandatory. Cluster identity is an additional
-- fail-closed guard, not a substitute for verifying the connector project.
DO $preflight$
DECLARE owner_id uuid; failures text;
BEGIN
IF current_user IS DISTINCT FROM 'postgres' THEN RAISE EXCEPTION 'AR3 v2: privileged runner required'; END IF;
IF ((SELECT system_identifier::text FROM pg_control_system())='7678069749886157684') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 v2: TEST cluster mismatch'; END IF;
IF NOT pg_try_advisory_xact_lock(830320260923::bigint) THEN RAISE EXCEPTION 'AR3 v2: another suite running'; END IF;
-- Prevent concurrent public-table writes while fixture scenarios run. Never wait for writers.
LOCK TABLE public."app_settings", public."audit_log", public."barcode_bypass_execution_contexts", public."barcode_bypass_execution_lines", public."control_code_attempts", public."control_codes", public."fefo_override_events", public."hidden_containers", public."inbound_putaway_links", public."inbound_receipt_lines", public."inbound_receipts", public."inventory_lot_holds", public."inventory_lot_remark_overrides", public."location_locks", public."locations", public."pick_sales_orders", public."profiles", public."saved_pick_corrections", public."saved_pick_finish_approvals", public."shipper_batch_approvals", public."shipper_boxes", public."sku_uom_conversion_config", public."skus", public."stock_lots", public."supabase_usage_manual_readings", public."system_reset_secrets", public."transaction_line_user_remarks", public."transaction_lines", public."transaction_remark_scope_repairs", public."transaction_user_remarks", public."transactions", public."user_management_secrets", public."warehouse_action_approvals" IN SHARE ROW EXCLUSIVE MODE NOWAIT;
WITH checks AS (
SELECT 1 AS test_no, 'operational_mode' AS test_id, to_jsonb((SELECT operational_mode FROM public.app_settings WHERE id=1)) AS actual, '"ACTIVE"'::jsonb AS expected
UNION ALL
SELECT 3 AS test_no, 'owners' AS test_id, to_jsonb((SELECT count(*) FROM public.profiles WHERE lower(role)='owner')) AS actual, '1'::jsonb AS expected
UNION ALL
SELECT 4 AS test_no, 'active_owners' AS test_id, to_jsonb((SELECT count(*) FROM public.profiles WHERE lower(role)='owner' AND is_active)) AS actual, '1'::jsonb AS expected
UNION ALL
SELECT 23 AS test_no, 'active_locks' AS test_id, to_jsonb((SELECT count(*) FROM public.location_locks WHERE expires_at>now())) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 24 AS test_no, 'owner_identity_md5' AS test_id, to_jsonb((SELECT md5(coalesce(string_agg(id::text,E'\n' ORDER BY id::text),'')) FROM public.profiles WHERE lower(role)='owner')) AS actual, '"8efe2f577bc98e25a9837ef275c7ae1a"'::jsonb AS expected
UNION ALL
SELECT 25 AS test_no, 'location_identity_md5' AS test_id, to_jsonb((SELECT md5(coalesce(string_agg(
id::text||'|'||coalesce(code,'')||'|'||coalesce(display_name,'')||'|'||
coalesce(zone,'')||'|'||coalesce(row_label,'')||'|'||coalesce(bay_label,'')||'|'||
coalesce(level_label,'')||'|'||coalesce(sort_order::text,'')||'|'||
coalesce(is_pending::text,'')||'|'||coalesce(is_active::text,''),
E'\n' ORDER BY id::text),'')) FROM public.locations)) AS actual, '"13e82ec85bae291a5c61fd8fff41abf8"'::jsonb AS expected
UNION ALL
SELECT 26 AS test_no, 'function_body_md5' AS test_id, to_jsonb((SELECT md5(coalesce(string_agg(
p.proname||'('||pg_get_function_identity_arguments(p.oid)||')|'||pg_get_functiondef(p.oid),
E'\n' ORDER BY p.proname,pg_get_function_identity_arguments(p.oid)),'')) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public')) AS actual, '"2adca6e711f10d396cede06c6aa1bdd8"'::jsonb AS expected
UNION ALL
SELECT 27 AS test_no, 'test_cluster_identity' AS test_id, to_jsonb((SELECT system_identifier::text FROM pg_control_system())) AS actual, '"7678069749886157684"'::jsonb AS expected
UNION ALL
SELECT 28 AS test_no, 'stock_lot_missing_sku' AS test_id, to_jsonb((SELECT count(*) FROM public.stock_lots sl LEFT JOIN public.skus s ON s.id=sl.sku_id WHERE s.id IS NULL)) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 29 AS test_no, 'stock_lot_missing_location' AS test_id, to_jsonb((SELECT count(*) FROM public.stock_lots sl LEFT JOIN public.locations l ON l.id=sl.location_id WHERE l.id IS NULL)) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 30 AS test_no, 'transaction_line_missing_transaction' AS test_id, to_jsonb((SELECT count(*) FROM public.transaction_lines tl LEFT JOIN public.transactions t ON t.id=tl.transaction_id WHERE t.id IS NULL)) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 31 AS test_no, 'transaction_line_missing_sku' AS test_id, to_jsonb((SELECT count(*) FROM public.transaction_lines tl LEFT JOIN public.skus s ON s.id=tl.sku_id WHERE tl.sku_id IS NOT NULL AND s.id IS NULL)) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 32 AS test_no, 'shipper_missing_location' AS test_id, to_jsonb((SELECT count(*) FROM public.shipper_boxes sb LEFT JOIN public.locations l ON l.id=sb.location_id WHERE sb.location_id IS NOT NULL AND l.id IS NULL)) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 33 AS test_no, 'ar3_sku_fields' AS test_id, to_jsonb((SELECT count(*) FROM public.skus t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 34 AS test_no, 'xr8_locations' AS test_id, to_jsonb((SELECT count(*) FROM public.locations t WHERE code ILIKE 'XR8%')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 35 AS test_no, 'ar3_sales_orders' AS test_id, to_jsonb((SELECT count(*) FROM public.pick_sales_orders t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 36 AS test_no, 'adjustment_control_rows' AS test_id, to_jsonb((SELECT count(*) FROM public.pick_sales_orders t WHERE starts_with(order_key,'__WMS_ADJ0__:'))) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 37 AS test_no, 'ar3_transactions_notes' AS test_id, to_jsonb((SELECT count(*) FROM public.transactions t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 38 AS test_no, 'ar3_transaction_lines' AS test_id, to_jsonb((SELECT count(*) FROM public.transaction_lines t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 39 AS test_no, 'ar3_line_remarks' AS test_id, to_jsonb((SELECT count(*) FROM public.transaction_line_user_remarks t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 40 AS test_no, 'ar3_transaction_remarks' AS test_id, to_jsonb((SELECT count(*) FROM public.transaction_user_remarks t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 41 AS test_no, 'ar3_saved_pick_corrections' AS test_id, to_jsonb((SELECT count(*) FROM public.saved_pick_corrections t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 42 AS test_no, 'ar3_audit_data_reasons' AS test_id, to_jsonb((SELECT count(*) FROM public.audit_log t WHERE to_jsonb(t)::text ~* '(AR3|XR8)')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 43 AS test_no, 'ar3_stock_containers' AS test_id, to_jsonb((SELECT count(*) FROM public.stock_lots t WHERE container_no ILIKE 'AR3%')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 44 AS test_no, 'regression_uom_active_locks' AS test_id, to_jsonb((SELECT count(*) FROM public.location_locks t WHERE expires_at>now() AND (operation='UOM_CONVERSION' OR sales_order ILIKE 'AR3%' OR starts_with(coalesce(sales_order,''),'__WMS_ADJ0__:') OR location_id IN (SELECT id FROM public.locations WHERE code ILIKE 'XR8%')))) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 45 AS test_no, 'ar3_fefo_events' AS test_id, to_jsonb((SELECT count(*) FROM public.fefo_override_events t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 46 AS test_no, 'ar3_warehouse_approvals' AS test_id, to_jsonb((SELECT count(*) FROM public.warehouse_action_approvals t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 47 AS test_no, 'ar3_finish_approvals' AS test_id, to_jsonb((SELECT count(*) FROM public.saved_pick_finish_approvals t WHERE to_jsonb(t)::text ~* 'AR3')) AS actual, '0'::jsonb AS expected
UNION ALL
SELECT 48 AS test_no, 'function_permission_md5' AS test_id, to_jsonb((SELECT md5(coalesce(string_agg(p.proname||'('||pg_get_function_identity_arguments(p.oid)||')|'||has_function_privilege('public',p.oid,'EXECUTE')::text||'|'||has_function_privilege('anon',p.oid,'EXECUTE')::text||'|'||has_function_privilege('authenticated',p.oid,'EXECUTE')::text||'|'||has_function_privilege('service_role',p.oid,'EXECUTE')::text,E'\n' ORDER BY p.proname,pg_get_function_identity_arguments(p.oid)),'')) AS permission_md5 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public')) AS actual, '"3cafa2e7f4a996f75a8cac7d62148aa6"'::jsonb AS expected
UNION ALL
SELECT 49 AS test_no, 'exact_public_base_table_set' AS test_id, to_jsonb((SELECT array_agg(table_name::text ORDER BY table_name::text)=ARRAY['app_settings','audit_log','barcode_bypass_execution_contexts','barcode_bypass_execution_lines','control_code_attempts','control_codes','fefo_override_events','hidden_containers','inbound_putaway_links','inbound_receipt_lines','inbound_receipts','inventory_lot_holds','inventory_lot_remark_overrides','location_locks','locations','pick_sales_orders','profiles','saved_pick_corrections','saved_pick_finish_approvals','shipper_batch_approvals','shipper_boxes','sku_uom_conversion_config','skus','stock_lots','supabase_usage_manual_readings','system_reset_secrets','transaction_line_user_remarks','transaction_lines','transaction_remark_scope_repairs','transaction_user_remarks','transactions','user_management_secrets','warehouse_action_approvals']::text[] FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE')) AS actual, 'true'::jsonb AS expected
UNION ALL
SELECT 50 AS test_no, 'receiving_rpc_access' AS test_id, to_jsonb((SELECT NOT has_function_privilege('public','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE') AND NOT has_function_privilege('anon','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE') AND has_function_privilege('authenticated','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE') AND has_function_privilege('service_role','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE'))) AS actual, 'true'::jsonb AS expected
UNION ALL
SELECT 51 AS test_no, 'exact_output_trigger' AS test_id, to_jsonb((SELECT count(*)=1 FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relname='audit_log' AND t.tgname='trg_uom_conversion_exact_output_v1' AND t.tgenabled IN ('O','A') AND NOT t.tgisinternal)) AS actual, 'true'::jsonb AS expected
UNION ALL
SELECT 52 AS test_no, 'expiry_horizon' AS test_id, to_jsonb((SELECT current_date < DATE '2098-01-01')) AS actual, 'true'::jsonb AS expected
UNION ALL
SELECT 53 AS test_no, 'runner_role' AS test_id, to_jsonb((SELECT current_user='postgres')) AS actual, 'true'::jsonb AS expected
), results AS (
SELECT *, actual IS NOT DISTINCT FROM expected AS passed FROM checks
)
SELECT string_agg(test_id,', ' ORDER BY test_no) INTO failures FROM results WHERE NOT passed;
IF failures IS NOT NULL THEN RAISE EXCEPTION 'AR3 v2 readiness failed: %',failures; END IF;
SELECT id INTO STRICT owner_id FROM public.profiles WHERE lower(role)='owner' AND is_active;
PERFORM set_config('request.jwt.claim.sub',owner_id::text,true);
PERFORM set_config('request.jwt.claim.role','authenticated',true);
PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',owner_id,'role','authenticated')::text,true);
END;
$preflight$;
CREATE TEMP TABLE ar3_preserve_before ON COMMIT DROP AS
SELECT 'app_settings' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."app_settings" t
UNION ALL
SELECT 'audit_log' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."audit_log" t
UNION ALL
SELECT 'barcode_bypass_execution_contexts' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."barcode_bypass_execution_contexts" t
UNION ALL
SELECT 'barcode_bypass_execution_lines' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."barcode_bypass_execution_lines" t
UNION ALL
SELECT 'control_code_attempts' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."control_code_attempts" t
UNION ALL
SELECT 'control_codes' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."control_codes" t
UNION ALL
SELECT 'fefo_override_events' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."fefo_override_events" t
UNION ALL
SELECT 'hidden_containers' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."hidden_containers" t
UNION ALL
SELECT 'inbound_putaway_links' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inbound_putaway_links" t
UNION ALL
SELECT 'inbound_receipt_lines' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inbound_receipt_lines" t
UNION ALL
SELECT 'inbound_receipts' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inbound_receipts" t
UNION ALL
SELECT 'inventory_lot_holds' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inventory_lot_holds" t
UNION ALL
SELECT 'inventory_lot_remark_overrides' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inventory_lot_remark_overrides" t
UNION ALL
SELECT 'location_locks' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."location_locks" t
UNION ALL
SELECT 'locations' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."locations" t
UNION ALL
SELECT 'pick_sales_orders' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."pick_sales_orders" t
UNION ALL
SELECT 'profiles' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."profiles" t
UNION ALL
SELECT 'saved_pick_corrections' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."saved_pick_corrections" t
UNION ALL
SELECT 'saved_pick_finish_approvals' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."saved_pick_finish_approvals" t
UNION ALL
SELECT 'shipper_batch_approvals' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."shipper_batch_approvals" t
UNION ALL
SELECT 'shipper_boxes' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."shipper_boxes" t
UNION ALL
SELECT 'sku_uom_conversion_config' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."sku_uom_conversion_config" t
UNION ALL
SELECT 'skus' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."skus" t
UNION ALL
SELECT 'stock_lots' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."stock_lots" t
UNION ALL
SELECT 'supabase_usage_manual_readings' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."supabase_usage_manual_readings" t
UNION ALL
SELECT 'system_reset_secrets' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."system_reset_secrets" t
UNION ALL
SELECT 'transaction_line_user_remarks' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transaction_line_user_remarks" t
UNION ALL
SELECT 'transaction_lines' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transaction_lines" t
UNION ALL
SELECT 'transaction_remark_scope_repairs' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transaction_remark_scope_repairs" t
UNION ALL
SELECT 'transaction_user_remarks' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transaction_user_remarks" t
UNION ALL
SELECT 'transactions' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transactions" t
UNION ALL
SELECT 'user_management_secrets' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."user_management_secrets" t
UNION ALL
SELECT 'warehouse_action_approvals' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."warehouse_action_approvals" t
UNION ALL
SELECT 'auth.users (IDs)',count(*),md5(coalesce(string_agg(id::text,',' ORDER BY id),'')) FROM auth.users;
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE ar3_results (
  test_no integer PRIMARY KEY, test_id text NOT NULL, scenario text NOT NULL,
  passed boolean NOT NULL, detail text NOT NULL, in_tx_fixture_counts jsonb
) ON COMMIT DROP;


-- Grant only on the transaction-local results table, then fingerprint as the privileged runner.
GRANT SELECT ON pg_temp.ar3_results TO postgres;
RESET ROLE;
CREATE TEMP TABLE ar3_preserve_after ON COMMIT DROP AS
SELECT 'app_settings' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."app_settings" t
UNION ALL
SELECT 'audit_log' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."audit_log" t
UNION ALL
SELECT 'barcode_bypass_execution_contexts' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."barcode_bypass_execution_contexts" t
UNION ALL
SELECT 'barcode_bypass_execution_lines' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."barcode_bypass_execution_lines" t
UNION ALL
SELECT 'control_code_attempts' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."control_code_attempts" t
UNION ALL
SELECT 'control_codes' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."control_codes" t
UNION ALL
SELECT 'fefo_override_events' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."fefo_override_events" t
UNION ALL
SELECT 'hidden_containers' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."hidden_containers" t
UNION ALL
SELECT 'inbound_putaway_links' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inbound_putaway_links" t
UNION ALL
SELECT 'inbound_receipt_lines' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inbound_receipt_lines" t
UNION ALL
SELECT 'inbound_receipts' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inbound_receipts" t
UNION ALL
SELECT 'inventory_lot_holds' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inventory_lot_holds" t
UNION ALL
SELECT 'inventory_lot_remark_overrides' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."inventory_lot_remark_overrides" t
UNION ALL
SELECT 'location_locks' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."location_locks" t
UNION ALL
SELECT 'locations' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."locations" t
UNION ALL
SELECT 'pick_sales_orders' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."pick_sales_orders" t
UNION ALL
SELECT 'profiles' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."profiles" t
UNION ALL
SELECT 'saved_pick_corrections' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."saved_pick_corrections" t
UNION ALL
SELECT 'saved_pick_finish_approvals' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."saved_pick_finish_approvals" t
UNION ALL
SELECT 'shipper_batch_approvals' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."shipper_batch_approvals" t
UNION ALL
SELECT 'shipper_boxes' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."shipper_boxes" t
UNION ALL
SELECT 'sku_uom_conversion_config' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."sku_uom_conversion_config" t
UNION ALL
SELECT 'skus' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."skus" t
UNION ALL
SELECT 'stock_lots' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."stock_lots" t
UNION ALL
SELECT 'supabase_usage_manual_readings' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."supabase_usage_manual_readings" t
UNION ALL
SELECT 'system_reset_secrets' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."system_reset_secrets" t
UNION ALL
SELECT 'transaction_line_user_remarks' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transaction_line_user_remarks" t
UNION ALL
SELECT 'transaction_lines' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transaction_lines" t
UNION ALL
SELECT 'transaction_remark_scope_repairs' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transaction_remark_scope_repairs" t
UNION ALL
SELECT 'transaction_user_remarks' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transaction_user_remarks" t
UNION ALL
SELECT 'transactions' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."transactions" t
UNION ALL
SELECT 'user_management_secrets' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."user_management_secrets" t
UNION ALL
SELECT 'warehouse_action_approvals' AS table_name,count(*) AS row_count,md5(coalesce(string_agg(md5(to_jsonb(t)::text),',' ORDER BY md5(to_jsonb(t)::text)),'')) AS digest FROM public."warehouse_action_approvals" t
UNION ALL
SELECT 'auth.users (IDs)',count(*),md5(coalesce(string_agg(id::text,',' ORDER BY id),'')) FROM auth.users;
DO $preserve$
BEGIN
IF (SELECT count(*) FROM pg_temp.ar3_preserve_before) <> 34 OR
EXISTS ((SELECT * FROM pg_temp.ar3_preserve_before EXCEPT SELECT * FROM pg_temp.ar3_preserve_after)
        UNION ALL
        (SELECT * FROM pg_temp.ar3_preserve_after EXCEPT SELECT * FROM pg_temp.ar3_preserve_before))
THEN RAISE EXCEPTION 'AR3 v2 preservation FAILED; abort and roll back'; END IF;
END;
$preserve$;


SELECT jsonb_build_object('guard_dry_run',true,'fingerprints_matched',(SELECT count(*) FROM pg_temp.ar3_preserve_before),'operational_scenarios_executed',0) AS ar3_guard_check;
ROLLBACK;
