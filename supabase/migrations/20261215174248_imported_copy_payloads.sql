-- Keep the complete guest-side payload alongside the canonical copy.
-- The payload is scoped to the same owner and destination as the origin map.
create table collection.imported_copy_payloads (
  owner_id uuid not null,
  acervo_id uuid not null,
  original_id uuid not null,
  copy_id uuid not null,
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  imported_at timestamptz not null default now(),
  primary key (owner_id, acervo_id, original_id),
  unique (copy_id),
  foreign key (owner_id, acervo_id, original_id)
    references collection.imported_copy_origins(owner_id, acervo_id, original_id)
    on delete cascade,
  foreign key (copy_id, owner_id)
    references collection.copies(id, owner_id)
    on delete cascade
);

alter table collection.imported_copy_payloads enable row level security;
create policy own_imported_copy_payloads
  on collection.imported_copy_payloads
  to meu_acervo_api
  using (
    owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  )
  with check (
    owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  );

grant select, insert on collection.imported_copy_payloads to meu_acervo_api;
