alter table collection.acquisition_history
  add column series varchar(120) not null default '',
  add column volume integer not null default 0,
  add column total integer not null default 0,
  add constraint valid_series_volume check (
    (series='' and volume=0 and total=0) or
    (length(trim(series))>0 and volume between 1 and 10000 and (total=0 or total between volume and 10000))
  );
