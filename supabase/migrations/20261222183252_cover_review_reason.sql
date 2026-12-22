alter table catalog.cover_requests
  add column rejection_reason text
  check (
    rejection_reason is null
    or (status = 'rejected' and char_length(btrim(rejection_reason)) between 1 and 500)
  );

grant update(rejection_reason) on catalog.cover_requests to meu_acervo_api;
