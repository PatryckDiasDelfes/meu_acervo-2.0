create table social.featured_works (
  owner_id uuid not null default nullif(current_setting('meu_acervo.account_id', true), '')::uuid,
  work_id uuid not null references catalog.works(id) on delete cascade,
  position smallint not null check (position between 0 and 3),
  created_at timestamptz not null default now(),
  primary key (owner_id, position),
  unique (owner_id, work_id)
);

alter table social.featured_works enable row level security;
create policy own_featured_works on social.featured_works to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid)
  with check (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

grant select, insert, delete on social.featured_works to meu_acervo_api;
create index featured_works_work on social.featured_works(work_id);
