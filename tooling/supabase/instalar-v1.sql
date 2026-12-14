-- Executar todo o arquivo no SQL Editor do Meu Acervo 2.0.
begin;
set local lock_timeout = '8s';
lock table supabase_migrations.schema_migrations in share row exclusive mode;
do $guard$
begin
  if (select max(version) from supabase_migrations.schema_migrations) is distinct from '20261207002300' then
    raise exception 'Confira o histórico. Este pacote exige a última versão 20261207002300.';
  end if;
end $guard$;

-- 20261209002400_epub_reading_positions.sql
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

insert into supabase_migrations.schema_migrations(version,name,statements) values ('20261209002400','epub_reading_positions',array[$migration$create table public.epub_reading_positions (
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
$migration$]);

-- 20261212002500_copy_destination.sql
-- Preserve the original registration (including quantity and idempotency key).
alter table collection.copies
  add column destination_id uuid,
  add foreign key (destination_id, owner_id) references collection.acervos(id, owner_id);
grant update (destination_id) on collection.copies to meu_acervo_api;
grant delete on collection.copy_locations to meu_acervo_api;

insert into supabase_migrations.schema_migrations(version,name,statements) values ('20261212002500','copy_destination',array[$migration$-- Preserve the original registration (including quantity and idempotency key).
alter table collection.copies
  add column destination_id uuid,
  add foreign key (destination_id, owner_id) references collection.acervos(id, owner_id);
grant update (destination_id) on collection.copies to meu_acervo_api;
grant delete on collection.copy_locations to meu_acervo_api;
$migration$]);

-- 20261212002600_copy_series.sql
alter table collection.acquisition_history
  add column series varchar(120) not null default '',
  add column volume integer not null default 0,
  add column total integer not null default 0,
  add constraint valid_series_volume check (
    (series='' and volume=0 and total=0) or
    (length(trim(series))>0 and volume between 1 and 10000 and (total=0 or total between volume and 10000))
  );

insert into supabase_migrations.schema_migrations(version,name,statements) values ('20261212002600','copy_series',array[$migration$alter table collection.acquisition_history
  add column series varchar(120) not null default '',
  add column volume integer not null default 0,
  add column total integer not null default 0,
  add constraint valid_series_volume check (
    (series='' and volume=0 and total=0) or
    (length(trim(series))>0 and volume between 1 and 10000 and (total=0 or total between volume and 10000))
  );
$migration$]);

-- 20261212002700_edition_author.sql
alter table catalog.editions
  add column author varchar(200),
  add column external_cover boolean not null default false;

insert into supabase_migrations.schema_migrations(version,name,statements) values ('20261212002700','edition_author',array[$migration$alter table catalog.editions
  add column author varchar(200),
  add column external_cover boolean not null default false;
$migration$]);

-- 20261212002800_rename_shelves.sql
-- Existing own_shelves policy limits writes to the current account.
grant update(name) on collection.shelves to meu_acervo_api;

insert into supabase_migrations.schema_migrations(version,name,statements) values ('20261212002800','rename_shelves',array[$migration$-- Existing own_shelves policy limits writes to the current account.
grant update(name) on collection.shelves to meu_acervo_api;
$migration$]);

-- 20261212002900_offline_batches.sql
-- A receipt and the movement commit together. Retries never repeat a move.
create table collection.batch_receipts (
  owner_id uuid not null,
  operation_id uuid not null,
  source_id uuid not null,
  fingerprint text not null,
  primary key(owner_id, operation_id),
  foreign key(source_id,owner_id) references collection.acervos(id,owner_id) on delete cascade
);
alter table collection.batch_receipts enable row level security;
create policy own_receipts on collection.batch_receipts to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id',true),'')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id',true),'')::uuid);
grant select,insert on collection.batch_receipts to meu_acervo_api;
create index copies_owner_destination on collection.copies(owner_id,destination_id) where destination_id is not null;

insert into supabase_migrations.schema_migrations(version,name,statements) values ('20261212002900','offline_batches',array[$migration$-- A receipt and the movement commit together. Retries never repeat a move.
create table collection.batch_receipts (
  owner_id uuid not null,
  operation_id uuid not null,
  source_id uuid not null,
  fingerprint text not null,
  primary key(owner_id, operation_id),
  foreign key(source_id,owner_id) references collection.acervos(id,owner_id) on delete cascade
);
alter table collection.batch_receipts enable row level security;
create policy own_receipts on collection.batch_receipts to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id',true),'')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id',true),'')::uuid);
grant select,insert on collection.batch_receipts to meu_acervo_api;
create index copies_owner_destination on collection.copies(owner_id,destination_id) where destination_id is not null;
$migration$]);

-- 20261213003000_catalog_search.sql
-- Match the normalized search expressions without changing the stored ISBN.
create schema if not exists extensions;
create extension if not exists pg_trgm with schema extensions;
set search_path = pg_catalog, extensions, public;
create index if not exists works_title_search on catalog.works using gin(lower(title) gin_trgm_ops);
create index if not exists editions_author_search on catalog.editions using gin(lower(author) gin_trgm_ops);
create index if not exists editions_label_search on catalog.editions using gin(lower(label) gin_trgm_ops);
create index if not exists editions_publisher_search on catalog.editions using gin(lower(publisher) gin_trgm_ops);
create index if not exists editions_isbn_search on catalog.editions using gin(upper(regexp_replace(coalesce(isbn,''),'[^0-9Xx]','','g')) gin_trgm_ops);
reset search_path;

insert into supabase_migrations.schema_migrations(version,name,statements) values ('20261213003000','catalog_search',array[$migration$-- Match the normalized search expressions without changing the stored ISBN.
create schema if not exists extensions;
create extension if not exists pg_trgm with schema extensions;
set search_path = pg_catalog, extensions, public;
create index if not exists works_title_search on catalog.works using gin(lower(title) gin_trgm_ops);
create index if not exists editions_author_search on catalog.editions using gin(lower(author) gin_trgm_ops);
create index if not exists editions_label_search on catalog.editions using gin(lower(label) gin_trgm_ops);
create index if not exists editions_publisher_search on catalog.editions using gin(lower(publisher) gin_trgm_ops);
create index if not exists editions_isbn_search on catalog.editions using gin(upper(regexp_replace(coalesce(isbn,''),'[^0-9Xx]','','g')) gin_trgm_ops);
reset search_path;
$migration$]);

-- 20261213003100_copy_revisions.sql
alter table collection.copies
  add column archived boolean not null default false,
  add column copy_version integer not null default 0,
  add column collector_tag varchar(120) not null default '',
  add column shelf_position varchar(120) not null default '';
grant update(archived,copy_version,collector_tag,shelf_position) on collection.copies to meu_acervo_api;

create table collection.copy_revisions (
 owner_id uuid not null,
 copy_id uuid not null,
 operation_id uuid not null,
 device_id uuid not null,
 version integer not null,
 archived boolean not null,
 tag varchar(120) not null,
 position_label varchar(120) not null,
 recorded_at timestamptz not null default clock_timestamp(),
 primary key(owner_id,operation_id),
 unique(copy_id,version),
 foreign key(copy_id,owner_id) references collection.copies(id,owner_id) on delete cascade
);
alter table collection.copy_revisions enable row level security;
create policy own_copy_revisions on collection.copy_revisions to meu_acervo_api
 using (owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid)
 with check (owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid);
grant select,insert on collection.copy_revisions to meu_acervo_api;
create index copies_trash on collection.copies(owner_id,id) where archived;

insert into supabase_migrations.schema_migrations(version,name,statements) values ('20261213003100','copy_revisions',array[$migration$alter table collection.copies
  add column archived boolean not null default false,
  add column copy_version integer not null default 0,
  add column collector_tag varchar(120) not null default '',
  add column shelf_position varchar(120) not null default '';
grant update(archived,copy_version,collector_tag,shelf_position) on collection.copies to meu_acervo_api;

create table collection.copy_revisions (
 owner_id uuid not null,
 copy_id uuid not null,
 operation_id uuid not null,
 device_id uuid not null,
 version integer not null,
 archived boolean not null,
 tag varchar(120) not null,
 position_label varchar(120) not null,
 recorded_at timestamptz not null default clock_timestamp(),
 primary key(owner_id,operation_id),
 unique(copy_id,version),
 foreign key(copy_id,owner_id) references collection.copies(id,owner_id) on delete cascade
);
alter table collection.copy_revisions enable row level security;
create policy own_copy_revisions on collection.copy_revisions to meu_acervo_api
 using (owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid)
 with check (owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid);
grant select,insert on collection.copy_revisions to meu_acervo_api;
create index copies_trash on collection.copies(owner_id,id) where archived;
$migration$]);

-- 20261213003200_loan_reminders_cron.sql
-- Supabase inclui pg_cron. Falhar explicitamente se a extensão estiver indisponível.
create extension if not exists pg_cron;

-- O nome é único por usuário. Reaplicar com o mesmo proprietário atualiza o job.
select cron.schedule(
  'meu-acervo-loans-overdue',
  '*/15 * * * *',
  'select notifications.enqueue_overdue_loan_events(24);'
);

insert into supabase_migrations.schema_migrations(version,name,statements) values ('20261213003200','loan_reminders_cron',array[$migration$-- Supabase inclui pg_cron. Falhar explicitamente se a extensão estiver indisponível.
create extension if not exists pg_cron;

-- O nome é único por usuário. Reaplicar com o mesmo proprietário atualiza o job.
select cron.schedule(
  'meu-acervo-loans-overdue',
  '*/15 * * * *',
  'select notifications.enqueue_overdue_loan_events(24);'
);
$migration$]);

do $verify$
declare errors text;
begin
-- Somente leitura. Executar no SQL Editor do projeto alvo.
with checks(item, ok) as (
 values
 ('backend assume papel da API', pg_has_role(to_regrole('meu_acervo_backend')::oid,to_regrole('meu_acervo_api')::oid,'SET')),
 ('02300 limpeza de capas', to_regclass('system.account_cover_cleanup') is not null),
 ('02400 posições EPUB', to_regclass('public.epub_reading_positions') is not null),
 ('02500 destino', has_column_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.copies')::oid,(select attnum from pg_attribute where attrelid=to_regclass('collection.copies') and attname='destination_id' and not attisdropped),'UPDATE')),
 ('02600 séries', has_column_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.acquisition_history')::oid,(select attnum from pg_attribute where attrelid=to_regclass('collection.acquisition_history') and attname='series' and not attisdropped),'SELECT')),
 ('02700 autoria', has_column_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('catalog.editions')::oid,(select attnum from pg_attribute where attrelid=to_regclass('catalog.editions') and attname='author' and not attisdropped),'SELECT')),
 ('02800 estantes', has_column_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.shelves')::oid,(select attnum from pg_attribute where attrelid=to_regclass('collection.shelves') and attname='name' and not attisdropped),'UPDATE')),
 ('02900 recibos', has_table_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.batch_receipts')::oid,'INSERT') and has_table_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.batch_receipts')::oid,'SELECT')),
 ('03100 versões de exemplares', has_table_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.copy_revisions')::oid,'INSERT')),
 ('03000 índices de pesquisa', (select count(*)=5 from pg_indexes where schemaname='catalog' and indexname in ('works_title_search','editions_author_search','editions_label_search','editions_publisher_search','editions_isbn_search'))),
 ('RLS do acervo', not exists (select from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='collection' and c.relkind='r' and not c.relrowsecurity)),
 ('02900 isolamento', exists(select from pg_class where oid=to_regclass('collection.batch_receipts') and relrowsecurity))
)

select string_agg(item, ', ') into errors from checks where ok is not true;
if errors is not null then
  raise exception 'Verificação falhou em %', errors;
end if;
end $verify$;
commit;
select 'Versão 1 instalada' as resultado, max(version) as ultima_migracao from supabase_migrations.schema_migrations;
