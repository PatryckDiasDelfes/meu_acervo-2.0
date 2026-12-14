alter table catalog.editions
  add column author varchar(200),
  add column external_cover boolean not null default false;
