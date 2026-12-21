begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public;
select plan(6);

select ok(
  not has_table_privilege('authenticated', 'public.epub_meter_events', 'INSERT')
  and not has_table_privilege('authenticated', 'public.epub_meter_events', 'SELECT')
  and not has_table_privilege('service_role', 'public.epub_meter_events', 'INSERT')
  and not has_table_privilege('service_role', 'public.epub_meter_events', 'SELECT')
  and not has_sequence_privilege('anon', 'public.epub_meter_events_seq_seq', 'USAGE')
  and not has_sequence_privilege('authenticated', 'public.epub_meter_events_seq_seq', 'USAGE')
  and not has_sequence_privilege('service_role', 'public.epub_meter_events_seq_seq', 'USAGE'),
  'direct table reads and writes are denied'
);
select ok(
  not has_function_privilege('anon',
    'public.sync_epub_meter(uuid,text,bigint,jsonb)', 'EXECUTE'),
  'anonymous RPC denied'
);

insert into auth.users(id)
values ('40000000-0000-4000-8000-000000000001');
set local "request.jwt.claim.sub" = '40000000-0000-4000-8000-000000000001';

select is(
  (select count(*) from public.sync_epub_meter(
    auth.uid(), repeat('a', 64), 0,
    '[{"section":0,"lo":5,"hi":50,"read_day":"2026-12-16"}]'
  )),
  1::bigint,
  'one confirmed range'
);
select is(
  (select read_day::text from public.sync_epub_meter(
    auth.uid(), repeat('a', 64),
    (select max(seq) from public.epub_meter_events where owner_id = auth.uid()),
    '[{"section":0,"lo":5,"hi":50,"read_day":"2026-12-17"}]'
  )),
  '2026-12-16',
  'retry acknowledges the original interval without changing its first-read day'
);
select is(
  (select count(*) from public.sync_epub_meter(
    auth.uid(), repeat('a', 64),
    (select max(seq) from public.epub_meter_events where owner_id = auth.uid()),
    '[]'
  )),
  0::bigint,
  'no delta after cursor'
);
select throws_ok(
  $$select * from public.sync_epub_meter(
    '40000000-0000-4000-8000-000000000002', repeat('a', 64), 0, '[]'
  )$$,
  '42501',
  'Conta não autorizada para sincronizar este histórico.',
  'cannot impersonate another reader'
);

select * from finish();
rollback;
