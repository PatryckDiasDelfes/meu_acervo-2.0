alter table collection.acquisition_history
  add column currency text not null default 'BRL'
    check (currency in ('BRL', 'USD'));

alter table collection.item_valuations
  add column currency text not null default 'BRL'
    check (currency in ('BRL', 'USD'));
