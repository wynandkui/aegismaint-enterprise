\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Isolated DB required'; END IF; END $$;
INSERT INTO public.a11_forensic_release_requests(case_id,tenant_id,from_id,through_id,requester,reason,expires_at)
VALUES('CASE-SVC-TCP-POS-01',1,1,41,'employee:3','Synthetic TCP approval',clock_timestamp()+interval '1 hour');
INSERT INTO public.a11_forensic_approver_grants(employee_id,tenant_id,approval_role,enabled) VALUES(1,1,'security',true);
INSERT INTO public.employee_sessions(employee_id,token_hash,csrf_hash,expires_at,session_epoch)
SELECT id,repeat('c',64),repeat('d',64),clock_timestamp()+interval '30 minutes',session_epoch FROM public.employee_accounts WHERE id=1;
COMMIT;
