-- Preserve the original registration (including quantity and idempotency key).
alter table collection.copies
  add column destination_id uuid,
  add foreign key (destination_id, owner_id) references collection.acervos(id, owner_id);
grant update (destination_id) on collection.copies to meu_acervo_api;
grant delete on collection.copy_locations to meu_acervo_api;
