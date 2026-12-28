-- AR-3.8 Physical Rack Safeguards: 17 scenarios.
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

-- R01: Rack addition normalizes case and metadata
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');
IF (EXISTS(SELECT 1 FROM public.locations WHERE id=a AND code='XR801' AND row_label='XR' AND bay_label='801' AND display_name='Rack XR801' AND is_active AND NOT is_pending)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: rack metadata'; END IF;
IF (EXISTS (SELECT 1 FROM public.audit_log WHERE action='ADD_LOCATION' AND entity_id=a::text)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: audit ADD_LOCATION'; END IF;
IF (EXISTS (SELECT 1 FROM public.audit_log WHERE action='ADD_LOCATION' AND entity_id=b::text)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: audit ADD_LOCATION'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (1,'R01','Rack addition normalizes case and metadata',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (1,'R01','Rack addition normalizes case and metadata',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R02: Invalid rack code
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
PERFORM public.add_location('XR8-BAD');
EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='PHYSICAL_RACK_CODE_FORMAT: Use letters followed by a positive number, for example A1, C97, or L12.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: PHYSICAL_RACK_CODE_FORMAT: Use letters followed by a positive number, for example A1, C97, or L12.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (2,'R02','Invalid rack code',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (2,'R02','Invalid rack code',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R03: Rename requires pause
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');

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
PERFORM public.owner_rename_physical_location_v1(a,'XR811',NULL,'AR3 rename');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='LOCATION_MAINTENANCE_PAUSE_REQUIRED: Activate Administrative Pause before renaming a physical rack.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: LOCATION_MAINTENANCE_PAUSE_REQUIRED: Activate Administrative Pause before renaming a physical rack.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (3,'R03','Rename requires pause',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (3,'R03','Rename requires pause',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R04: Delete requires pause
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');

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
PERFORM public.owner_delete_physical_location_v1(a,'AR3 delete');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='LOCATION_MAINTENANCE_PAUSE_REQUIRED: Activate Administrative Pause before deleting a physical rack.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: LOCATION_MAINTENANCE_PAUSE_REQUIRED: Activate Administrative Pause before deleting a physical rack.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (4,'R04','Delete requires pause',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (4,'R04','Delete requires pause',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R05: Reactivate requires pause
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
SELECT id INTO STRICT a FROM public.locations WHERE NOT is_active AND NOT is_pending ORDER BY code LIMIT 1;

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
PERFORM public.owner_reactivate_physical_location_v1(a,'AR3 reactivate');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='LOCATION_MAINTENANCE_PAUSE_REQUIRED: Activate Administrative Pause before reactivating a physical rack.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: LOCATION_MAINTENANCE_PAUSE_REQUIRED: Activate Administrative Pause before reactivating a physical rack.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (5,'R05','Reactivate requires pause',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (5,'R05','Reactivate requires pause',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R06: Locked rack rename blocked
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;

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
PERFORM public.owner_rename_physical_location_v1(a,'XR811',NULL,'AR3 rename');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='LOCATION_IN_USE: This physical rack still has an active warehouse-operation lock. Cancel the rack session or wait for the lock to expire.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: LOCATION_IN_USE: This physical rack still has an active warehouse-operation lock. Cancel the rack session or wait for the lock to expire.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (6,'R06','Locked rack rename blocked',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (6,'R06','Locked rack rename blocked',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R07: Locked rack deletion blocked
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');
SELECT x.lock_token INTO STRICT token FROM public.acquire_location_lock('XR801','TRANSFER',NULL) x;
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;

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
PERFORM public.owner_delete_physical_location_v1(a,'AR3 delete');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='LOCATION_IN_USE: This physical rack still has an active warehouse-operation lock. Cancel the rack session or wait for the lock to expire.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: LOCATION_IN_USE: This physical rack still has an active warehouse-operation lock. Cancel the rack session or wait for the lock to expire.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (7,'R07','Locked rack deletion blocked',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (7,'R07','Locked rack deletion blocked',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R08: Positive stock prevents deletion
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
item := '{"brand":"AR3R08","description":"AR3R08 regression","variant":"AR3R08","size":"AR3","case_barcode":"AR3R08C","pack_barcode":"AR3R08P","piece_barcode":"AR3R08E","container_no":"AR3R08BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3R08 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3R08';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;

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
PERFORM public.owner_delete_physical_location_v1(a,'AR3 delete');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='PHYSICAL_RACK_NOT_EMPTY: Move or consume all positive inventory from XR801 before deleting it.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: PHYSICAL_RACK_NOT_EMPTY: Move or consume all positive inventory from XR801 before deleting it.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (8,'R08','Positive stock prevents deletion',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (8,'R08','Positive stock prevents deletion',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R09: Invalid rename format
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;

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
PERFORM public.owner_rename_physical_location_v1(a,'XR8-BAD',NULL,'AR3 rename');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='PHYSICAL_RACK_CODE_FORMAT: Use letters followed by a positive number, for example A1, C97, or L12.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: PHYSICAL_RACK_CODE_FORMAT: Use letters followed by a positive number, for example A1, C97, or L12.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (9,'R09','Invalid rename format',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (9,'R09','Invalid rename format',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R10: Existing A1 code reserved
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;
IF (EXISTS(SELECT 1 FROM public.locations WHERE code='A1')) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: A1 prerequisite'; END IF;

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
PERFORM public.owner_rename_physical_location_v1(a,'A1',NULL,'AR3 rename');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='LOCATION_CODE_EXISTS: Location code A1 already exists or is reserved.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: LOCATION_CODE_EXISTS: Location code A1 already exists or is reserved.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (10,'R10','Existing A1 code reserved',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (10,'R10','Existing A1 code reserved',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R11: Rename retains UUID and stock relationship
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
item := '{"brand":"AR3R11","description":"AR3R11 regression","variant":"AR3R11","size":"AR3","case_barcode":"AR3R11C","pack_barcode":"AR3R11P","piece_barcode":"AR3R11E","container_no":"AR3R11BOX","expiry_date":"2099-12-31","case_qty":5,"pack_qty":0,"piece_qty":0,"user_remark":"AR3R11 remark"}'::jsonb;
SELECT x.transaction_id INTO tx FROM public.complete_putaway_with_user_remarks('XR801',jsonb_build_array(item)) x;
SELECT id INTO STRICT sku FROM public.skus WHERE brand='AR3R11';
SELECT id INTO STRICT lot FROM public.stock_lots WHERE sku_id=sku AND location_id=a AND uom='CASE';
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;
PERFORM public.owner_rename_physical_location_v1(a,'XR812',NULL,'AR3 rename');
IF (EXISTS(SELECT 1 FROM public.locations WHERE id=a AND code='XR812' AND row_label='XR' AND bay_label='812' AND display_name='Rack XR812')) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: renamed metadata'; END IF;
IF (EXISTS(SELECT 1 FROM public.stock_lots WHERE id=lot AND location_id=a AND qty=5)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: stock relationship'; END IF;
IF (EXISTS (SELECT 1 FROM public.audit_log WHERE action='RENAME_PHYSICAL_LOCATION' AND entity_id=a::text AND after_data @> '{"inventory_relationship_preserved":true}'::jsonb)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: audit RENAME_PHYSICAL_LOCATION'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (11,'R11','Rename retains UUID and stock relationship',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (11,'R11','Rename retains UUID and stock relationship',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R12: Empty rack soft-delete retains identity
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;
PERFORM public.owner_delete_physical_location_v1(a,'AR3 delete');
IF (EXISTS(SELECT 1 FROM public.locations WHERE id=a AND code='XR801' AND NOT is_active)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: same reserved row'; END IF;
IF (EXISTS (SELECT 1 FROM public.audit_log WHERE action='DELETE_PHYSICAL_LOCATION' AND entity_id=a::text AND after_data @> '{"soft_deleted":true,"history_preserved":true,"location_code_reserved":true}'::jsonb)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: audit DELETE_PHYSICAL_LOCATION'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (12,'R12','Empty rack soft-delete retains identity',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (12,'R12','Empty rack soft-delete retains identity',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R13: Soft-deleted code cannot be reused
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;
PERFORM public.owner_delete_physical_location_v1(a,'AR3 delete');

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
PERFORM public.add_location('XR801');
EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='23505') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE 23505'; END IF;
IF (left(err,0)='') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: '; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (13,'R13','Soft-deleted code cannot be reused',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (13,'R13','Soft-deleted code cannot be reused',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R14: Reactivate preserves UUID and history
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;
PERFORM public.owner_delete_physical_location_v1(a,'AR3 delete');
PERFORM public.owner_reactivate_physical_location_v1(a,'AR3 reactivate');
IF (EXISTS(SELECT 1 FROM public.locations WHERE id=a AND code='XR801' AND is_active)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: same reactivated rack'; END IF;
IF (EXISTS (SELECT 1 FROM public.audit_log WHERE action='REACTIVATE_PHYSICAL_LOCATION' AND entity_id=a::text AND after_data @> '{"reactivated_same_location_id":true,"historical_identity_preserved":true}'::jsonb)) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: audit REACTIVATE_PHYSICAL_LOCATION'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (14,'R14','Reactivate preserves UUID and history',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (14,'R14','Reactivate preserves UUID and history',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R15: Already active reactivate blocked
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
a:=public.add_location('xr801'); b:=public.add_location('XR802');
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;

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
PERFORM public.owner_reactivate_physical_location_v1(a,'AR3 reactivate');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='This physical rack is already active.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: This physical rack is already active.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (15,'R15','Already active reactivate blocked',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (15,'R15','Already active reactivate blocked',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R16: Pending location rename protected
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
SELECT id INTO STRICT a FROM public.locations WHERE is_pending AND is_active ORDER BY code LIMIT 1;
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;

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
PERFORM public.owner_rename_physical_location_v1(a,'XR811',NULL,'AR3 rename');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='PENDING_LOCATION_PROTECTED: Use the existing virtual/pending location manager for this location.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: PENDING_LOCATION_PROTECTED: Use the existing virtual/pending location manager for this location.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (16,'R16','Pending location rename protected',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (16,'R16','Pending location rename protected',false,
        err_code||': '||err,NULL);
  END;
END;
$scenario$;

-- R17: Pending location delete protected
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
SELECT id INTO STRICT a FROM public.locations WHERE is_pending AND is_active ORDER BY code LIMIT 1;
-- Harness-only mode fixture; runner authority is restored only for this rollback-scoped setting.
SET LOCAL ROLE NONE;
UPDATE public.app_settings SET operational_mode='ADMINISTRATIVE_PAUSE' WHERE id=1;
SET LOCAL ROLE authenticated;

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
PERFORM public.owner_delete_physical_location_v1(a,'AR3 delete');

EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS err = MESSAGE_TEXT, err_code = RETURNED_SQLSTATE;
END;
IF (err IS NOT NULL) IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: negative call must reject'; END IF;
IF (err_code='P0001') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected SQLSTATE P0001'; END IF;
IF (err='PENDING_LOCATION_PROTECTED: Use the existing virtual/pending location manager for this location.') IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'AR3 assertion: expected rejection: PENDING_LOCATION_PROTECTED: Use the existing virtual/pending location manager for this location.'; END IF;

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
      INSERT INTO pg_temp.ar3_results VALUES (17,'R17','Pending location delete protected',scenario_ok,
        CASE WHEN scenario_ok THEN 'PASS: assertions satisfied; scenario fixtures rolled back'
        ELSE 'FAIL: unexpected private exception' END,counts_json);
    WHEN OTHERS THEN
      GET STACKED DIAGNOSTICS err=MESSAGE_TEXT,err_code=RETURNED_SQLSTATE;
      INSERT INTO pg_temp.ar3_results VALUES (17,'R17','Pending location delete protected',false,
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
  'suite','AR-3.8 Physical Rack Safeguards',
  'expected_total',17,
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
