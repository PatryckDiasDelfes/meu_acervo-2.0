#!/bin/sh
set -eu

docker exec -i meu-acervo-dev-db-1 sh -ec \
  'PGPASSWORD="${POSTGRES_PASSWORD:?}" psql -w -U postgres -d postgres -v ON_ERROR_STOP=1' \
  < supabase/migrations/20261218172908_admin_roles_and_catalog_health.sql

docker exec -i meu-acervo-dev-db-1 sh -ec \
  'PGPASSWORD="${POSTGRES_PASSWORD:?}" psql -w -U postgres -d postgres -v ON_ERROR_STOP=1' \
  < supabase/migrations/20261222000000_catalog_cover_requests.sql

docker exec -i meu-acervo-dev-db-1 sh -ec \
  'PGPASSWORD="${POSTGRES_PASSWORD:?}" psql -w -U postgres -d postgres -v ON_ERROR_STOP=1' \
  < supabase/migrations/20261222183252_cover_review_reason.sql

docker exec -i meu-acervo-dev-db-1 sh -ec \
  'PGPASSWORD="${POSTGRES_PASSWORD:?}" psql -w -U postgres -d postgres -v ON_ERROR_STOP=1' \
  < supabase/migrations/20261223134017_inventory_currency.sql

docker exec -i meu-acervo-dev-db-1 sh -ec \
  'PGPASSWORD="${POSTGRES_PASSWORD:?}" psql -w -U postgres -d postgres -v ON_ERROR_STOP=1' \
  < supabase/migrations/20261224160000_copy_series_metadata.sql

docker exec -i meu-acervo-dev-db-1 sh -ec \
  'PGPASSWORD="${POSTGRES_PASSWORD:?}" psql -w -U postgres -d postgres -v ON_ERROR_STOP=1' \
  < supabase/migrations/20261227180000_remove_shelf.sql

docker exec -i meu-acervo-dev-db-1 sh -ec \
  'PGPASSWORD="${POSTGRES_PASSWORD:?}" psql -w -U postgres -d postgres -v ON_ERROR_STOP=1' \
  < supabase/migrations/20261229120000_limit_copy_series_update.sql
