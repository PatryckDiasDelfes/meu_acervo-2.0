-- The shared API role maintains series values, but copy ownership and
-- identity are fixed by the foreign key and may not be reassigned.
revoke update on collection.copy_series_metadata from meu_acervo_api;
grant update (series, volume, total, version, updated_at)
  on collection.copy_series_metadata to meu_acervo_api;
