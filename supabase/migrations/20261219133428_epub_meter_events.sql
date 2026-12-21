-- Only verified reading spans, never the last page or CFI.
create table public.epub_meter_events (
  seq bigint generated always as identity primary key,
  owner_id uuid not null references auth.users(id) on delete cascade,
  book_hash text not null check (book_hash ~ '^[0-9a-f]{64}$'),
  section integer not null check (section >= 0),
  lo integer not null check (lo >= 0),
  hi integer not null check (hi > lo),
  read_day date not null,
  unique(owner_id,book_hash,section,lo,hi)
);
create index epub_meter_delta on public.epub_meter_events(owner_id,book_hash,seq);
alter table public.epub_meter_events enable row level security;
revoke all on public.epub_meter_events from public, anon, authenticated;

create function public.sync_epub_meter(p_owner uuid,p_book text,p_after bigint,p_events jsonb)
returns table(seq bigint,section integer,lo integer,hi integer,read_day date)
language plpgsql security definer set search_path = '' as $$
begin
  if p_owner is null or p_owner is distinct from auth.uid() or p_after < 0
     or jsonb_array_length(p_events)>100 then
    raise exception 'Invalid meter request';
  end if;
  -- Serialise writers before assigning sequence numbers to prevent cursor gaps.
  perform pg_advisory_xact_lock(hashtextextended(p_owner::text || p_book,0));
  insert into public.epub_meter_events(owner_id,book_hash,section,lo,hi,read_day)
  select p_owner,p_book,e.section,e.lo,e.hi,e.read_day
    from jsonb_to_recordset(p_events) as e(section integer,lo integer,hi integer,read_day date)
  on conflict do nothing;
  return query select m.seq,m.section,m.lo,m.hi,m.read_day
    from public.epub_meter_events m
    where m.owner_id=p_owner and m.book_hash=p_book and m.seq>p_after
    order by m.seq limit 100;
end;
$$;
revoke all on function public.sync_epub_meter(uuid,text,bigint,jsonb) from public, anon;
grant execute on function public.sync_epub_meter(uuid,text,bigint,jsonb) to authenticated;
