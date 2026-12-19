-- This migration follows 20261218000000_epub_meter_events.sql.
-- The event table already exists; only add its account-scoped access policy,
-- supporting index and the hardened RPC implementation.
create index if not exists epub_meter_events_cursor_idx
  on public.epub_meter_events (owner_id, book_hash, seq);

alter table public.epub_meter_events enable row level security;
revoke all on public.epub_meter_events from public, anon, authenticated;
grant select, insert on public.epub_meter_events to authenticated;

drop policy if exists own_epub_meter_events_select on public.epub_meter_events;
create policy own_epub_meter_events_select
  on public.epub_meter_events for select to authenticated
  using (owner_id = (select auth.uid()));
drop policy if exists own_epub_meter_events_insert on public.epub_meter_events;
create policy own_epub_meter_events_insert
  on public.epub_meter_events for insert to authenticated
  with check (owner_id = (select auth.uid()));

create or replace function public.sync_epub_meter(
  p_owner uuid, p_book text, p_after bigint, p_events jsonb
) returns table (seq bigint, section integer, lo integer, hi integer, read_day date)
language plpgsql volatile security invoker set search_path = '' as $$
begin
  if auth.uid() is null or p_owner is distinct from auth.uid() then
    raise exception 'Conta não autorizada para sincronizar este histórico.' using errcode = '42501';
  end if;
  if p_book is null or p_book !~ '^[0-9a-f]{64}$' then
    raise exception 'Identificador do EPUB inválido.' using errcode = '22023';
  end if;
  if p_after is null or p_after < 0 then
    raise exception 'Cursor de sincronização inválido.' using errcode = '22023';
  end if;
  if p_events is null then p_events := '[]'::jsonb; end if;
  if jsonb_typeof(p_events) <> 'array' then
    raise exception 'Lote de leitura inválido.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_events) > 100 then
    raise exception 'Lote de leitura inválido.' using errcode = '22023';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_events) as event(
      section integer, lo integer, hi integer, read_day date
    )
    where event.section is null or event.section < 0
       or event.lo is null or event.lo < 0
       or event.hi is null or event.hi <= event.lo
       or event.read_day is null
  ) then
    raise exception 'Evento de leitura inválido.' using errcode = '22023';
  end if;

  -- Keep sequence assignment ordered per account/book so a later cursor
  -- cannot skip a transaction that commits after a higher sequence.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_owner::text || p_book, 0)
  );

  insert into public.epub_meter_events (owner_id, book_hash, section, lo, hi, read_day)
  select auth.uid(), p_book, event.section, event.lo, event.hi, event.read_day
  from jsonb_to_recordset(p_events) as event(
    section integer, lo integer, hi integer, read_day date
  )
  on conflict do nothing;

  return query
  select e.seq, e.section, e.lo, e.hi, e.read_day
  from public.epub_meter_events e
  where e.owner_id = auth.uid()
    and e.book_hash = p_book
    and (
      e.seq > p_after
      or exists (
        select 1
        from jsonb_to_recordset(p_events) as pending(
          section integer, lo integer, hi integer, read_day date
        )
        where pending.section = e.section
          and pending.lo = e.lo
          and pending.hi = e.hi
          and pending.read_day = e.read_day
      )
    )
  order by e.seq limit 100;
end;
$$;
revoke all on function public.sync_epub_meter(uuid, text, bigint, jsonb)
  from public, anon, authenticated;
grant execute on function public.sync_epub_meter(uuid, text, bigint, jsonb)
  to authenticated;
