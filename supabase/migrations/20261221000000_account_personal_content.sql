create table system.account_profile_photos (
  owner_id uuid primary key,
  value text not null check (length(value) <= 333336)
);

create table reading.book_reviews (
  owner_id uuid not null,
  edition_id uuid not null references catalog.editions(id) on delete cascade,
  value text not null check (length(value) <= 2000),
  primary key (owner_id, edition_id)
);

alter table system.account_profile_photos enable row level security;
alter table reading.book_reviews enable row level security;

create policy own_profile_photo on system.account_profile_photos to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);
create policy own_book_reviews on reading.book_reviews to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

grant select, insert, update, delete on system.account_profile_photos, reading.book_reviews to meu_acervo_api;
