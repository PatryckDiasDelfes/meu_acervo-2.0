create table system.account_cover_cleanup (
  owner_id uuid primary key,
  queued_at timestamptz not null default now()
);

alter table system.account_cover_cleanup enable row level security;

create policy queue_own_account_cover_cleanup on system.account_cover_cleanup
  for insert to meu_acervo_api with check (
    owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  );

create policy read_pending_cover_cleanup on system.account_cover_cleanup
  for select to meu_acervo_api using (
    current_setting('meu_acervo.cover_cleanup', true) = 'yes'
  );

create policy remove_completed_cover_cleanup on system.account_cover_cleanup
  for delete to meu_acervo_api using (
    current_setting('meu_acervo.cover_cleanup', true) = 'yes'
  );

grant select, insert (owner_id), delete on system.account_cover_cleanup to meu_acervo_api;
