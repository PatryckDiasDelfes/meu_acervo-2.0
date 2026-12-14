-- Existing own_shelves policy limits writes to the current account.
grant update(name) on collection.shelves to meu_acervo_api;
