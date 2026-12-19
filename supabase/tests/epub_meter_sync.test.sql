begin;
select plan(6);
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
  not (select prosecdef from pg_proc
    where oid = 'public.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)
  and position('pg_advisory_xact_lock' in pg_get_functiondef(
    'public.sync_epub_meter(uuid,text,bigint,jsonb)'::regprocedure)) > 0,
  'sync RPC runs as invoker and serializes per-book cursor writes'
);
select * from finish();
rollback;
