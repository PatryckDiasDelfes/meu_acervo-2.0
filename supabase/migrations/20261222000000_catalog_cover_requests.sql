create table catalog.cover_requests (
  id uuid primary key default gen_random_uuid(),
  edition_id uuid not null references catalog.editions(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  isbn text,
  image bytea check (octet_length(image) between 1 and 2097152),
  consented_at timestamptz not null default now(),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  reviewed_at timestamptz,
  reviewer_id uuid,
  check ((status = 'rejected') = (image is null)),
  check ((status = 'pending') = (reviewed_at is null and reviewer_id is null))
);

create unique index cover_requests_owner_pending
  on catalog.cover_requests (owner_id, edition_id) where status = 'pending';
create index cover_requests_latest_approved
  on catalog.cover_requests (edition_id, reviewed_at desc, id desc) where status = 'approved';
create index cover_requests_pending on catalog.cover_requests (consented_at, id)
  where status = 'pending';

alter table catalog.cover_requests enable row level security;

create policy view_cover_requests on catalog.cover_requests for select to meu_acervo_api
  using (
    owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
    or current_setting('meu_acervo.catalog_moderator', true) = 'yes'
    or (status = 'approved' and exists (
      select 1 from catalog.editions e join catalog.works w on w.id=e.work_id
      where e.id=edition_id and w.publication='published' and e.isbn is not distinct from cover_requests.isbn
    ))
  );
create policy submit_cover_request on catalog.cover_requests for insert to meu_acervo_api
  with check (
    owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
    and status = 'pending' and reviewed_at is null and reviewer_id is null
    and exists (
      select 1 from catalog.editions e join catalog.works w on w.id=e.work_id
      where e.id=edition_id and w.publication='published' and e.isbn is not distinct from cover_requests.isbn
    )
  );
create policy review_cover_request on catalog.cover_requests for update to meu_acervo_api
  using (
    current_setting('meu_acervo.catalog_moderator', true) = 'yes' and status='pending'
    and owner_id <> nullif(current_setting('meu_acervo.account_id', true), '')::uuid
  )
  with check (
    current_setting('meu_acervo.catalog_moderator', true) = 'yes' and status in ('approved','rejected')
    and reviewer_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
    and owner_id <> reviewer_id and reviewed_at is not null
  );
create policy withdraw_cover_request on catalog.cover_requests for delete to meu_acervo_api
  using (owner_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid);

grant select, delete on catalog.cover_requests to meu_acervo_api;
grant insert(edition_id, owner_id, isbn, image) on catalog.cover_requests to meu_acervo_api;
grant update(status, reviewed_at, reviewer_id, image) on catalog.cover_requests to meu_acervo_api;
