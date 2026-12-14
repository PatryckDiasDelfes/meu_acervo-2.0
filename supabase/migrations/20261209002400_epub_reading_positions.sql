create table public.epub_reading_positions (
  owner_id uuid not null references auth.users(id) on delete cascade,
  book_hash text not null check (book_hash ~ '^[0-9a-f]{64}$'),
  cfi text not null check (char_length(cfi) between 1 and 4096),
  progress double precision not null check (progress between 0 and 1),
  changed_at timestamptz not null,
  primary key (owner_id, book_hash)
);

alter table public.epub_reading_positions enable row level security;
revoke all on public.epub_reading_positions from public, anon, authenticated;
grant select, insert, update on public.epub_reading_positions to authenticated;

create policy own_epub_reading_positions on public.epub_reading_positions
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create function public.save_epub_reading_position(
  p_book_hash text, p_cfi text, p_progress double precision, p_changed_at timestamptz
) returns void language sql security invoker set search_path = '' as $$
  insert into public.epub_reading_positions as positions
    (owner_id, book_hash, cfi, progress, changed_at)
  values ((select auth.uid()), p_book_hash, p_cfi, p_progress, p_changed_at)
  on conflict (owner_id, book_hash) do update
    set cfi = excluded.cfi,
        progress = excluded.progress,
        changed_at = excluded.changed_at
    where positions.changed_at < excluded.changed_at;
$$;

revoke all on function public.save_epub_reading_position(text, text, double precision, timestamptz)
  from public, anon, authenticated;
grant execute on function public.save_epub_reading_position(text, text, double precision, timestamptz)
  to authenticated;
