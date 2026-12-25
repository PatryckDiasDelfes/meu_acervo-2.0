-- Keep current series metadata independent from acquisition and valuation events.
-- Existing acquisition_history rows remain the legacy fallback until a copy is edited.
create table collection.copy_series_metadata (
  copy_id uuid primary key,
  owner_id uuid not null,
  series varchar(120) not null default '',
  volume integer not null default 0,
  total integer not null default 0,
  version integer not null default 1 check (version > 0),
  updated_at timestamptz not null default now(),
  foreign key (copy_id, owner_id)
    references collection.copies(id, owner_id)
    on delete cascade,
  constraint valid_copy_series_metadata check (
    (series = '' and volume = 0 and total = 0) or
    (length(trim(series)) > 0 and volume between 1 and 10000
      and (total = 0 or total between volume and 10000))
  )
);

create index copy_series_metadata_owner
  on collection.copy_series_metadata(owner_id, updated_at desc);

alter table collection.copy_series_metadata enable row level security;
create policy own_copy_series_metadata on collection.copy_series_metadata
  to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

grant select, insert, update on collection.copy_series_metadata to meu_acervo_api;

-- Append-only audit trail; it is deliberately separate from acquisition_history.
create table collection.copy_series_metadata_history (
  id uuid primary key default gen_random_uuid(),
  copy_id uuid not null,
  owner_id uuid not null,
  operation_id uuid not null,
  version integer not null check (version > 0),
  previous_state jsonb not null,
  next_state jsonb not null,
  recorded_at timestamptz not null default now(),
  foreign key (copy_id, owner_id)
    references collection.copies(id, owner_id)
    on delete cascade,
  unique (owner_id, operation_id, copy_id),
  unique (copy_id, version)
);

create index copy_series_metadata_history_copy
  on collection.copy_series_metadata_history(copy_id, recorded_at desc);

alter table collection.copy_series_metadata_history enable row level security;
create policy own_copy_series_metadata_history on collection.copy_series_metadata_history
  to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

grant select, insert on collection.copy_series_metadata_history to meu_acervo_api;
