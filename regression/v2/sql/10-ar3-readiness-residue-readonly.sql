-- AR-3 v2, TEST-only read-only readiness/residue check. No fixed operational record counts.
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
SELECT jsonb_build_object('suite','AR-3 v2 readiness/residue','total',count(*),'pass',count(*) FILTER (WHERE passed),'fail',count(*) FILTER (WHERE NOT passed),'results',jsonb_agg(jsonb_build_object('test_no',test_no,'test_id',test_id,'actual',actual,'expected',expected,'pass',passed) ORDER BY test_no)) AS ar3_zero_residue FROM results;
