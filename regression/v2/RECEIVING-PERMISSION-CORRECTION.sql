-- ALREADY APPLIED TO TEST ONLY 2026-12-28. Historical evidence; do not reapply as part of regression.
-- Never run against LIVE. No application rows altered.
DO $guard$
BEGIN
 IF (SELECT system_identifier::text FROM pg_control_system()) IS DISTINCT FROM '7678069749886157684' THEN RAISE EXCEPTION 'TEST identity mismatch'; END IF;
 IF NOT has_function_privilege('authenticated','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE') OR NOT has_function_privilege('service_role','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE') THEN RAISE EXCEPTION 'Required grant missing'; END IF;
 IF EXISTS (SELECT 1 FROM public.location_locks WHERE expires_at > now()) THEN RAISE EXCEPTION 'Active rack lock'; END IF;
END $guard$;
REVOKE EXECUTE ON FUNCTION public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text) FROM PUBLIC, anon;
DO $verify$
BEGIN
 IF has_function_privilege('public','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE') OR has_function_privilege('anon','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE') OR NOT has_function_privilege('authenticated','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE') OR NOT has_function_privilege('service_role','public.get_inbound_receiving_report_v1_1(text,text,text,text,text,date,date,text,uuid,text,text)'::regprocedure,'EXECUTE') THEN RAISE EXCEPTION 'Permission verification failed'; END IF;
END $verify$;
