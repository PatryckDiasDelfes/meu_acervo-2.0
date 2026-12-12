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
