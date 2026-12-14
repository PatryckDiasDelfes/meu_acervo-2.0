alter table collection.copies
  add column archived boolean not null default false,
  add column copy_version integer not null default 0,
  add column collector_tag varchar(120) not null default '',
  add column shelf_position varchar(120) not null default '';
grant update(archived,copy_version,collector_tag,shelf_position) on collection.copies to meu_acervo_api;

create table collection.copy_revisions (
 owner_id uuid not null,
 copy_id uuid not null,
 operation_id uuid not null,
 device_id uuid not null,
 version integer not null,
 archived boolean not null,
 tag varchar(120) not null,
 position_label varchar(120) not null,
 recorded_at timestamptz not null default clock_timestamp(),
 primary key(owner_id,operation_id),
 unique(copy_id,version),
 foreign key(copy_id,owner_id) references collection.copies(id,owner_id) on delete cascade
);
alter table collection.copy_revisions enable row level security;
create policy own_copy_revisions on collection.copy_revisions to meu_acervo_api
 using (owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid)
 with check (owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid);
grant select,insert on collection.copy_revisions to meu_acervo_api;
create index copies_trash on collection.copies(owner_id,id) where archived;
