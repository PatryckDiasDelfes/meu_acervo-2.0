ALTER TABLE collection.acquisition_history
  ADD COLUMN history jsonb NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE collection.acquisition_history
  ADD CONSTRAINT acquisition_history_history_array
  CHECK (
    jsonb_typeof(history) = 'array'
    AND jsonb_array_length(history) <= 100
  );

COMMENT ON COLUMN collection.acquisition_history.history IS
  'Free-text inventory history entries for this acquisition event; each entry is validated by the API.';
