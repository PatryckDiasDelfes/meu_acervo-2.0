#!/bin/sh
set -eu

docker exec -i meu-acervo-dev-db-1 sh -ec \
  'PGPASSWORD="${POSTGRES_PASSWORD:?}" psql -w -U postgres -d postgres -v ON_ERROR_STOP=1' \
  < supabase/migrations/20261218150000_admin_roles_and_catalog_health.sql
