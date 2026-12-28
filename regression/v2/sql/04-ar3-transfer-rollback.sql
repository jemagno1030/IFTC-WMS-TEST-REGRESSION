-- AR-3.3 Stock Transfer: 10 scenarios.
-- TEST ONLY: jemagno1030/IFTC-WMS-TEST-REGRESSION
-- Supabase project: gfswztynzocobxbtaitc
-- AR-3 v2 candidate: independent Phase 4 operational execution still required.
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

-- T01: Partial transfer, paired remarks and released lock
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T01","description":"AR3T01 regression","variant":"AR3T01","size":"AR3","case_barcode":"AR3T01C","pack_barcode":"AR3T01P","piece_barcode":"AR3T01E","container_no":"AR3T01BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T01 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T01';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;
SELECT x.transaction_id INTO tx FROM public.complete_transfer_with_user_remarks('XR801','XR802',token,jsonb_build_array(jsonb_build_object('lot_id',lot,'qty',2,'barcode','AR3T01C','user_remark','AR3 transfer remark'))) x;
IF ((SELECT s.qty FROM public.stock_lots s WHERE s.id=lot)=3) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: source quantity 3'; END IF;
IF ((SELECT qty FROM public.stock_lots WHERE sku_id=sku AND location_id=b)=2) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: destination qty'; END IF;
IF ((SELECT count(*)=2 AND sum(signed_qty)=0 AND count(DISTINCT move_group)=1 FROM public.transaction_lines WHERE transaction_id=tx)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: paired movements'; END IF;
IF ((SELECT count(*) FROM public.transaction_line_user_remarks WHERE transaction_id=tx AND remark='AR3 transfer remark')=2) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: paired remarks'; END IF;
IF (EXISTS (SELECT 1 FROM public.audit_log WHERE action='COMPLETE_TRANSFER' AND entity_id=tx::text)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: audit COMPLETE_TRANSFER'; END IF;
IF (EXISTS (SELECT 1 FROM public.audit_log WHERE action='TRANSFER_LINE_USER_REMARKS_RECORDED' AND entity_id=tx::text)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: audit TRANSFER_LINE_USER_REMARKS_RECORDED'; END IF;
IF (NOT EXISTS(SELECT 1 FROM public.location_locks WHERE location_id IN(a,b))) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: fixture rack locks cleared'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (1,'T01','Partial transfer, paired remarks and released lock',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (1,'T01','Partial transfer, paired remarks and released lock',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- T02: Zero transfer
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T02","description":"AR3T02 regression","variant":"AR3T02","size":"AR3","case_barcode":"AR3T02C","pack_barcode":"AR3T02P","piece_barcode":"AR3T02E","container_no":"AR3T02BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T02 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T02';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;

before_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  before_state := before_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
before_state := before_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
before_state := before_state || jsonb_build_object('uom_config_reports',rows_json);

err := NULL; err_code := NULL;
BEGIN
SELECT x.transaction_id INTO tx FROM public.complete_transfer_with_user_remarks('XR801','XR802',token,jsonb_build_array(jsonb_build_object('lot_id',lot,'qty',0,'barcode','AR3T02C','user_remark','AR3 transfer remark'))) x;

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='Transfer quantity must be greater than zero.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: Transfer quantity must be greater than zero.'; END IF;

after_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  after_state := after_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
after_state := after_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
after_state := after_state || jsonb_build_object('uom_config_reports',rows_json);
IF (before_state=after_state) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: rejected operation leaves observable state unchanged'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (2,'T02','Zero transfer',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (2,'T02','Zero transfer',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- T03: Fractional transfer
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T03","description":"AR3T03 regression","variant":"AR3T03","size":"AR3","case_barcode":"AR3T03C","pack_barcode":"AR3T03P","piece_barcode":"AR3T03E","container_no":"AR3T03BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T03 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T03';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;

before_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  before_state := before_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
before_state := before_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
before_state := before_state || jsonb_build_object('uom_config_reports',rows_json);

err := NULL; err_code := NULL;
BEGIN
SELECT x.transaction_id INTO tx FROM public.complete_transfer_with_user_remarks('XR801','XR802',token,jsonb_build_array(jsonb_build_object('lot_id',lot,'qty',1.5,'barcode','AR3T03C','user_remark','AR3 transfer remark'))) x;

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='Transfer quantity must be a whole number for CASE, PACK, or PIECE stock.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: Transfer quantity must be a whole number for CASE, PACK, or PIECE stock.'; END IF;

after_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  after_state := after_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
after_state := after_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
after_state := after_state || jsonb_build_object('uom_config_reports',rows_json);
IF (before_state=after_state) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: rejected operation leaves observable state unchanged'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (3,'T03','Fractional transfer',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (3,'T03','Fractional transfer',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- T04: Wrong barcode/UOM
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T04","description":"AR3T04 regression","variant":"AR3T04","size":"AR3","case_barcode":"AR3T04C","pack_barcode":"AR3T04P","piece_barcode":"AR3T04E","container_no":"AR3T04BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T04 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T04';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;

before_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  before_state := before_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
before_state := before_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
before_state := before_state || jsonb_build_object('uom_config_reports',rows_json);

err := NULL; err_code := NULL;
BEGIN
SELECT x.transaction_id INTO tx FROM public.complete_transfer_with_user_remarks('XR801','XR802',token,jsonb_build_array(jsonb_build_object('lot_id',lot,'qty',1,'barcode','AR3T04P','user_remark','AR3 transfer remark'))) x;

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (left(err,22)='BARCODE_UNIT_MISMATCH:') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: BARCODE_UNIT_MISMATCH:'; END IF;

after_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  after_state := after_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
after_state := after_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
after_state := after_state || jsonb_build_object('uom_config_reports',rows_json);
IF (before_state=after_state) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: rejected operation leaves observable state unchanged'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (4,'T04','Wrong barcode/UOM',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (4,'T04','Wrong barcode/UOM',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- T05: N/A substituted for real barcode
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T05","description":"AR3T05 regression","variant":"AR3T05","size":"AR3","case_barcode":"AR3T05C","pack_barcode":"AR3T05P","piece_barcode":"AR3T05E","container_no":"AR3T05BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T05 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T05';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;

before_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  before_state := before_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
before_state := before_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
before_state := before_state || jsonb_build_object('uom_config_reports',rows_json);

err := NULL; err_code := NULL;
BEGIN
SELECT x.transaction_id INTO tx FROM public.complete_transfer_with_user_remarks('XR801','XR802',token,jsonb_build_array(jsonb_build_object('lot_id',lot,'qty',1,'barcode','N/A','user_remark','AR3 transfer remark'))) x;

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (left(err,46)='N/A is not valid for this selected CASE stock.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: N/A is not valid for this selected CASE stock.'; END IF;

after_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  after_state := after_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
after_state := after_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
after_state := after_state || jsonb_build_object('uom_config_reports',rows_json);
IF (before_state=after_state) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: rejected operation leaves observable state unchanged'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (5,'T05','N/A substituted for real barcode',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (5,'T05','N/A substituted for real barcode',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- T06: Whole-rack transfer of two lots
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T06","description":"AR3T06 regression","variant":"AR3T06","size":"AR3","case_barcode":"AR3T06C","pack_barcode":"AR3T06P","piece_barcode":"AR3T06E","container_no":"AR3T06BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T06 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T06';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
PERFORM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item || '{"container_no":"AR3T06SECOND"}'::jsonb));
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;
SELECT * INTO STRICT r FROM public.complete_full_location_transfer_with_transaction_remark('XR801','XR802',token,'AR3 whole rack');
IF (r.moved_stock_lot_count=2) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: two lots moved'; END IF;
IF (NOT EXISTS(SELECT 1 FROM public.stock_lots WHERE location_id=a AND qty>0)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: source cleared'; END IF;
IF ((SELECT count(*) FROM public.stock_lots WHERE location_id=b AND qty=5)=2) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: destination lots'; END IF;
IF ((SELECT count(*) FROM public.transaction_lines WHERE transaction_id=r.transaction_id)=4) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: four movements'; END IF;
IF (EXISTS (SELECT 1 FROM public.audit_log WHERE action='COMPLETE_FULL_LOCATION_TRANSFER' AND entity_id=r.transaction_id::text)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: audit COMPLETE_FULL_LOCATION_TRANSFER'; END IF;
IF (NOT EXISTS(SELECT 1 FROM public.location_locks WHERE location_id IN(a,b))) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: fixture rack locks cleared'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (6,'T06','Whole-rack transfer of two lots',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (6,'T06','Whole-rack transfer of two lots',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- T07: Whole-rack destination locked
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T07","description":"AR3T07 regression","variant":"AR3T07","size":"AR3","case_barcode":"AR3T07C","pack_barcode":"AR3T07P","piece_barcode":"AR3T07E","container_no":"AR3T07BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T07 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T07';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;
PERFORM public.acquire_location_lock('XR802','TRANSFER',NULL);

before_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  before_state := before_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
before_state := before_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
before_state := before_state || jsonb_build_object('uom_config_reports',rows_json);

err := NULL; err_code := NULL;
BEGIN
SELECT * INTO STRICT r FROM public.complete_full_location_transfer_with_transaction_remark('XR801','XR802',token,'AR3 whole rack');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='Destination rack is currently locked for an active warehouse operation. Choose another rack or retry after the lock is released.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: Destination rack is currently locked for an active warehouse operation. Choose another rack or retry after the lock is released.'; END IF;

after_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  after_state := after_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
after_state := after_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
after_state := after_state || jsonb_build_object('uom_config_reports',rows_json);
IF (before_state=after_state) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: rejected operation leaves observable state unchanged'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (7,'T07','Whole-rack destination locked',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (7,'T07','Whole-rack destination locked',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- T08: Same source and destination
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T08","description":"AR3T08 regression","variant":"AR3T08","size":"AR3","case_barcode":"AR3T08C","pack_barcode":"AR3T08P","piece_barcode":"AR3T08E","container_no":"AR3T08BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T08 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T08';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;

before_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  before_state := before_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
before_state := before_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
before_state := before_state || jsonb_build_object('uom_config_reports',rows_json);

err := NULL; err_code := NULL;
BEGIN
SELECT x.transaction_id INTO tx FROM public.complete_transfer_with_user_remarks('XR801','XR801',token,jsonb_build_array(jsonb_build_object('lot_id',lot,'qty',1,'barcode','AR3T08C','user_remark','AR3 transfer remark'))) x;

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='Source and destination locations must be different.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: Source and destination locations must be different.'; END IF;

after_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  after_state := after_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
after_state := after_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
after_state := after_state || jsonb_build_object('uom_config_reports',rows_json);
IF (before_state=after_state) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: rejected operation leaves observable state unchanged'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (8,'T08','Same source and destination',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (8,'T08','Same source and destination',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- T09: Invalid source lock
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T09","description":"AR3T09 regression","variant":"AR3T09","size":"AR3","case_barcode":"AR3T09C","pack_barcode":"AR3T09P","piece_barcode":"AR3T09E","container_no":"AR3T09BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T09 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T09';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';

before_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  before_state := before_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
before_state := before_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
before_state := before_state || jsonb_build_object('uom_config_reports',rows_json);

err := NULL; err_code := NULL;
BEGIN
SELECT x.transaction_id INTO tx FROM public.complete_transfer_with_user_remarks('XR801','XR802',gen_random_uuid(),jsonb_build_array(jsonb_build_object('lot_id',lot,'qty',1,'barcode','AR3T09C','user_remark','AR3 transfer remark'))) x;

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='The source-location lock is invalid or expired.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: The source-location lock is invalid or expired.'; END IF;

after_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  after_state := after_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
after_state := after_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
after_state := after_state || jsonb_build_object('uom_config_reports',rows_json);
IF (before_state=after_state) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: rejected operation leaves observable state unchanged'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (9,'T09','Invalid source lock',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (9,'T09','Invalid source lock',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- T10: Insufficient quantity with dynamic UUID
DO $scenario$
DECLARE
  a uuid; b uuid; c uuid; d uuid; sku uuid; lot uuid; token uuid;
  tx uuid; corr uuid; line uuid;
  r record; item jsonb; rows_json jsonb;
  before_state jsonb; after_state jsonb; counts_json jsonb;
  so text; session_key text; old_key text; rack_code text; status_text text;
  rel text; err text; err_code text; n numeric; flag boolean;
  scenario_ok boolean := false;
BEGIN
  BEGIN
a := public.add_location('XR801');
b := public.add_location('XR802');
item := '{"brand":"AR3T10","description":"AR3T10 regression","variant":"AR3T10","size":"AR3","case_barcode":"AR3T10C","pack_barcode":"AR3T10P","piece_barcode":"AR3T10E","container_no":"AR3T10BOX","expiry_date":"2099-12-31","case_qty":3,"pack_qty":0,"piece_qty":0,"user_remark":"AR3T10 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3T10';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;

before_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  before_state := before_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
before_state := before_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
before_state := before_state || jsonb_build_object('uom_config_reports',rows_json);

err := NULL; err_code := NULL;
BEGIN
SELECT x.transaction_id INTO tx FROM public.complete_transfer_with_user_remarks('XR801','XR802',token,jsonb_build_array(jsonb_build_object('lot_id',lot,'qty',4,'barcode','AR3T10C','user_remark','AR3 transfer remark'))) x;

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err ~ '^Insufficient stock for lot [0-9a-f-]{36}\. Available: 3(\.0+)?$') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: ^Insufficient stock for lot [0-9a-f-]{36}\. Available: 3(\.0+)?$'; END IF;

after_state := '{}'::jsonb;
FOREACH rel IN ARRAY ARRAY['app_settings','skus','stock_lots','locations','transactions','transaction_lines','transaction_line_user_remarks','transaction_user_remarks','location_locks','pick_sales_orders','audit_log','fefo_override_events','inventory_lot_remark_overrides'] LOOP
  EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text), ''[]''::jsonb) FROM public.%I t',rel) INTO rows_json;
  after_state := after_state || jsonb_build_object(rel,rows_json);
END LOOP;
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.pick_sales_orders s
CROSS JOIN LATERAL public.get_saved_pick_corrections(s.sales_order) x
WHERE s.sales_order LIKE 'AR3%';
after_state := after_state || jsonb_build_object('correction_reports',rows_json);
SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text),'[]'::jsonb)
INTO rows_json FROM public.skus s
CROSS JOIN LATERAL public.get_sku_uom_conversion_config_v1(s.id) x
WHERE s.brand LIKE 'AR3%';
after_state := after_state || jsonb_build_object('uom_config_reports',rows_json);
IF (before_state=after_state) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: rejected operation leaves observable state unchanged'; END IF;

    counts_json := jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1));
    scenario_ok := true;
    -- A deliberate exception rolls successful fixture writes back as well.
    RAISE EXCEPTION USING ERRCODE='ZAR03', MESSAGE='AR3 scenario complete';
  EXCEPTION
    WHEN SQLSTATE 'ZAR03' THEN
      INSERT INTO pg_temp.ar3_results VALUES (10,'T10','Insufficient quantity with dynamic UUID',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (10,'T10','Insufficient quantity with dynamic UUID',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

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

SELECT jsonb_build_object(
  'preservation_pass',true,
  'preserved_table_count',(SELECT count(*) FROM pg_temp.ar3_preserve_before),
  'suite','AR-3.3 Stock Transfer',
  'expected_total',10,
  'total',count(*),
  'pass',count(*) FILTER (WHERE passed),
  'fail',count(*) FILTER (WHERE NOT passed),
  'results',jsonb_agg(jsonb_build_object('test_no',test_no,'test_id',test_id,
    'scenario',scenario,'pass',passed,'detail',detail,
    'in_tx_fixture_counts',in_tx_fixture_counts) ORDER BY test_no),
  'in_tx_fixture_counts',jsonb_build_object(
  'skus',(SELECT count(*) FROM public.skus WHERE brand LIKE 'AR3%'),
  'stock_lots',(SELECT count(*) FROM public.stock_lots s JOIN public.skus k ON k.id=s.sku_id WHERE k.brand LIKE 'AR3%'),
  'rack_rows',(SELECT count(*) FROM public.locations WHERE code LIKE 'XR8%'),
  'synthetic_sales_orders',(SELECT count(*) FROM public.pick_sales_orders WHERE sales_order LIKE 'AR3%' OR starts_with(order_key,'__WMS_ADJ0__:')),
  'synthetic_transactions',(SELECT count(DISTINCT t.id) FROM public.transactions t JOIN public.transaction_lines tl ON tl.transaction_id=t.id JOIN public.skus k ON k.id=tl.sku_id WHERE k.brand LIKE 'AR3%'),
  'active_locks',(SELECT count(*) FROM public.location_locks WHERE expires_at>now()),
  'operational_mode',(SELECT operational_mode FROM public.app_settings WHERE id=1)),
  'sequence_note','PostgreSQL sequences may advance despite rollback'
) AS ar3_result FROM pg_temp.ar3_results;
ROLLBACK;
