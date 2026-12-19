begin;
select plan(7);

select has_table('public', 'epub_meter_events', 'EPUB meter events table exists');
select has_function('public', 'sync_epub_meter',
  array['uuid', 'text', 'bigint', 'jsonb'], 'EPUB meter sync RPC exists');
select ok((select relrowsecurity from pg_class
  where oid = 'public.epub_meter_events'::regclass), 'RLS is enabled');
select ok(not has_function_privilege('anon',
  'public.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE'),
  'anon cannot execute meter sync');
select ok(has_function_privilege('authenticated',
  'public.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE'),
  'authenticated can execute meter sync');
select ok(
  (select prosecdef
      and pg_get_userbyid(proowner) = 'postgres'
      and exists (
        select 1 from unnest(coalesce(proconfig, array[]::text[])) cfg
        where cfg like 'search_path=%'
      )
   from pg_proc
   where oid = 'public.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)
  and position('auth.uid()' in pg_get_functiondef(
    'public.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)) > 0
  and position('pg_advisory_xact_lock' in pg_get_functiondef(
    'public.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)) > 0,
  'RPC uses a pinned SECURITY DEFINER path, verifies JWT ownership and serializes cursor writes'
);
select ok(
  not has_table_privilege('authenticated', 'public.epub_meter_events', 'SELECT')
  and not has_table_privilege('authenticated', 'public.epub_meter_events', 'INSERT')
  and not has_table_privilege('anon', 'public.epub_meter_events', 'SELECT')
  and not has_table_privilege('anon', 'public.epub_meter_events', 'INSERT'),
  'client roles cannot access meter rows directly'
);

select * from finish();
rollback;
