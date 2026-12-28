-- TEST ONLY. Read-only; private operational evidence, do not publish digests.
-- Confirm pinned TEST project/cluster using readiness check before executing.
-- Compare rows sorted by table_name before and after; all 34 must match exactly.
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
SELECT 'auth.users (IDs)',count(*),md5(coalesce(string_agg(id::text,',' ORDER BY id),'')) FROM auth.users
ORDER BY table_name;
