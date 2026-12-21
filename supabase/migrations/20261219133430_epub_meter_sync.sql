-- The client must not write meter rows directly. The authenticated RPC
-- is the only write path and validates the JWT owner before using its
-- narrowly-scoped SECURITY DEFINER privileges.
alter table public.epub_meter_events enable row level security;
revoke all on table public.epub_meter_events
  from public, anon, authenticated, service_role, meu_acervo_api;
revoke all on sequence public.epub_meter_events_seq_seq
  from public, anon, authenticated, service_role, meu_acervo_api;

drop policy if exists own_epub_meter_events_select on public.epub_meter_events;
drop policy if exists own_epub_meter_events_insert on public.epub_meter_events;

create or replace function public.sync_epub_meter(
  p_owner uuid,
  p_book text,
  p_after bigint,
  p_events jsonb
) returns table (
  seq bigint,
  section integer,
  lo integer,
  hi integer,
  read_day date
)
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_owner uuid := auth.uid();
begin
  if v_owner is null or p_owner is distinct from v_owner then
    raise exception 'Conta não autorizada para sincronizar este histórico.'
      using errcode = '42501';
  end if;

  if p_book is null or p_book !~ '^[0-9a-f]{64}$' then
    raise exception 'Identificador do EPUB inválido.' using errcode = '22023';
  end if;

  if p_after is null or p_after < 0 then
    raise exception 'Cursor de sincronização inválido.' using errcode = '22023';
  end if;

  if p_events is null then
    p_events := '[]'::jsonb;
  end if;
  if jsonb_typeof(p_events) <> 'array' then
    raise exception 'Lote de leitura inválido.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_events) > 100 then
    raise exception 'Lote de leitura inválido.' using errcode = '22023';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_events) as event(
      section integer,
      lo integer,
      hi integer,
      read_day date
    )
    where event.section is null or event.section < 0
       or event.lo is null or event.lo < 0
       or event.hi is null or event.hi <= event.lo
       or event.read_day is null
  ) then
    raise exception 'Evento de leitura inválido.' using errcode = '22023';
  end if;

  -- Serialize sequence allocation per account/book to prevent cursor gaps.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_owner::text || p_book, 0)
  );

  insert into public.epub_meter_events (
    owner_id, book_hash, section, lo, hi, read_day
  )
  select v_owner, p_book, event.section, event.lo, event.hi, event.read_day
  from jsonb_to_recordset(p_events) as event(
    section integer,
    lo integer,
    hi integer,
    read_day date
  )
  on conflict do nothing;

  return query
  select e.seq, e.section, e.lo, e.hi, e.read_day
  from public.epub_meter_events e
  where e.owner_id = v_owner
    and e.book_hash = p_book
    and (
      e.seq > p_after
      or exists (
        select 1
        from jsonb_to_recordset(p_events) as pending(
          section integer,
          lo integer,
          hi integer,
          read_day date
        )
        where pending.section = e.section
          and pending.lo = e.lo
          and pending.hi = e.hi
      )
    )
  order by e.seq
  limit 100;
end;
$$;

revoke all on function public.sync_epub_meter(uuid, text, bigint, jsonb)
  from public, anon, authenticated, service_role, meu_acervo_api;
grant execute on function public.sync_epub_meter(uuid, text, bigint, jsonb)
  to authenticated;
