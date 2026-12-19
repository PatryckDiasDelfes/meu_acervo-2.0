begin;
select plan(11);

select has_table('public', 'epub_meter_events', 'EPUB meter events table exists');
select has_function('public', 'sync_epub_meter',
  array['uuid', 'text', 'bigint', 'jsonb'], 'EPUB meter sync RPC exists');
select ok((select relrowsecurity from pg_class
  where oid = 'public.epub_meter_events'::regclass), 'RLS is enabled');
select ok(
  not has_function_privilege('anon',
    'public.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE')
  and not has_function_privilege('service_role',
    'public.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE')
  and not has_function_privilege('meu_acervo_api',
    'public.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE'),
  'anonymous and privileged service roles cannot execute the public meter RPC'
);
select ok(has_function_privilege('authenticated',
  'public.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE'),
  'authenticated can execute meter sync');
select ok(
  (select not prosecdef
      and exists (
        select 1 from unnest(coalesce(proconfig, array[]::text[])) cfg
        where cfg like 'search_path=%'
      )
   from pg_proc
   where oid = 'public.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)
  and position('app_private.sync_epub_meter' in pg_get_functiondef(
    'public.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)) > 0,
  'public RPC is SECURITY INVOKER and delegates to the private implementation'
);
select ok(
  (select prosecdef
      and pg_get_userbyid(proowner) = 'postgres'
      and exists (
        select 1 from unnest(coalesce(proconfig, array[]::text[])) cfg
        where cfg like 'search_path=%'
      )
   from pg_proc
   where oid = 'app_private.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)
  and position('auth.uid()' in pg_get_functiondef(
    'app_private.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)) > 0
  and position('pg_advisory_xact_lock' in pg_get_functiondef(
    'app_private.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)) > 0,
  'private SECURITY DEFINER implementation pins search_path, verifies JWT ownership and serializes cursor writes'
);
select ok(
  not has_table_privilege('authenticated', 'public.epub_meter_events', 'SELECT')
  and not has_table_privilege('authenticated', 'public.epub_meter_events', 'INSERT')
  and not has_table_privilege('authenticated', 'public.epub_meter_events', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.epub_meter_events', 'DELETE')
  and not has_table_privilege('anon', 'public.epub_meter_events', 'SELECT')
  and not has_table_privilege('anon', 'public.epub_meter_events', 'INSERT')
  and not has_table_privilege('anon', 'public.epub_meter_events', 'UPDATE')
  and not has_table_privilege('anon', 'public.epub_meter_events', 'DELETE'),
  'client roles cannot access meter rows directly'
);

select ok(
  not has_table_privilege('service_role', 'public.epub_meter_events', 'SELECT')
  and not has_table_privilege('service_role', 'public.epub_meter_events', 'INSERT')
  and not has_table_privilege('service_role', 'public.epub_meter_events', 'UPDATE')
  and not has_table_privilege('service_role', 'public.epub_meter_events', 'DELETE')
  and not has_table_privilege('meu_acervo_api', 'public.epub_meter_events', 'SELECT')
  and not has_table_privilege('meu_acervo_api', 'public.epub_meter_events', 'INSERT')
  and not has_table_privilege('meu_acervo_api', 'public.epub_meter_events', 'UPDATE')
  and not has_table_privilege('meu_acervo_api', 'public.epub_meter_events', 'DELETE')
  and not has_sequence_privilege('anon', 'public.epub_meter_events_seq_seq', 'USAGE')
  and not has_sequence_privilege('anon', 'public.epub_meter_events_seq_seq', 'SELECT')
  and not has_sequence_privilege('anon', 'public.epub_meter_events_seq_seq', 'UPDATE')
  and not has_sequence_privilege('authenticated', 'public.epub_meter_events_seq_seq', 'USAGE')
  and not has_sequence_privilege('authenticated', 'public.epub_meter_events_seq_seq', 'SELECT')
  and not has_sequence_privilege('authenticated', 'public.epub_meter_events_seq_seq', 'UPDATE')
  and not has_sequence_privilege('service_role', 'public.epub_meter_events_seq_seq', 'USAGE')
  and not has_sequence_privilege('service_role', 'public.epub_meter_events_seq_seq', 'SELECT')
  and not has_sequence_privilege('service_role', 'public.epub_meter_events_seq_seq', 'UPDATE')
  and not has_sequence_privilege('meu_acervo_api', 'public.epub_meter_events_seq_seq', 'USAGE')
  and not has_sequence_privilege('meu_acervo_api', 'public.epub_meter_events_seq_seq', 'SELECT')
  and not has_sequence_privilege('meu_acervo_api', 'public.epub_meter_events_seq_seq', 'UPDATE'),
  'privileged API roles cannot access the event table or identity sequence directly'
);
select ok(
  has_function_privilege('authenticated', 'app_private.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE')
  and not has_function_privilege('anon', 'app_private.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE')
  and not has_function_privilege('service_role', 'app_private.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE')
  and not has_function_privilege('meu_acervo_api', 'app_private.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE'),
  'only authenticated can execute the non-exposed private implementation'
);

select ok(
  has_schema_privilege('authenticated', 'app_private', 'USAGE')
  and not has_schema_privilege('authenticated', 'app_private', 'CREATE')
  and not has_schema_privilege('anon', 'app_private', 'USAGE')
  and not has_schema_privilege('service_role', 'app_private', 'USAGE')
  and not has_schema_privilege('meu_acervo_api', 'app_private', 'USAGE'),
  'private schema grants usage only to authenticated and does not allow object creation'
);

select * from finish();
rollback;
