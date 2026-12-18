begin;
select plan(5);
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
select * from finish();
rollback;
