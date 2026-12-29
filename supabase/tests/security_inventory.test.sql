begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public;
select plan(16);

-- Application schemas are private to the API role; every table must retain RLS.
select ok(
  not exists (
    select 1
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('r','p')
      and n.nspname in ('catalog','collection','reading','social','loans',
                        'gamification','notifications','system')
      and not c.relrowsecurity
  ),
  'all application tables enable RLS'
);

-- Check effective permissions, including PUBLIC, inherited and column grants.
select ok(
  not exists (
    select 1
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    cross join (values ('anon'::name), ('authenticated'::name)) roles(role_name)
    where c.relkind in ('r', 'p', 'v', 'm', 'f')
      and n.nspname in ('catalog','collection','reading','social','loans',
                        'gamification','notifications','system')
      and (
        has_any_column_privilege(roles.role_name, c.oid, 'SELECT,INSERT,UPDATE,REFERENCES')
        or has_table_privilege(roles.role_name, c.oid, 'DELETE,TRUNCATE,TRIGGER')
      )
  ),
  'client roles have no effective table or column grants on private schemas'
);

select ok(
  (select not rolcanlogin and not rolbypassrls and not rolsuper
     from pg_roles where rolname = 'meu_acervo_api'),
  'the API role cannot log in or bypass row-level security'
);

select ok(
  not exists (
    select 1 from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where p.prosecdef
      and n.nspname in ('catalog','collection','reading','social','loans',
                        'gamification','notifications','system','public')
      and not exists (
        select 1 from unnest(coalesce(p.proconfig, array[]::text[])) as cfg(setting)
        where cfg.setting like 'search_path=%'
      )
  ),
  'application SECURITY DEFINER functions pin search_path'
);

select ok(
  not exists (
    select 1 from information_schema.routine_privileges
    where routine_schema in ('catalog','collection','reading','social','loans',
                             'gamification','notifications','system')
      and grantee in ('PUBLIC','anon','authenticated')
      and privilege_type = 'EXECUTE'
  ),
  'private SECURITY DEFINER routines are not executable by client roles'
);

select ok(
  not has_function_privilege('meu_acervo_api',
    'notifications.enqueue_overdue_loan_events(integer)', 'EXECUTE'),
  'global overdue worker is not executable by the shared API role'
);

select ok(
  (select relrowsecurity from pg_class where oid = 'system.revoked_accounts'::regclass)
  and not exists (
    select 1 from pg_policies
    where schemaname = 'system' and tablename = 'revoked_accounts'
  ),
  'revocation marker has RLS enabled and no client policies'
);

select ok(
  (select prosecdef and pg_get_userbyid(proowner) = 'postgres'
   from pg_proc where oid = 'system.current_account_revoked()'::regprocedure)
  and has_function_privilege('meu_acervo_api',
    'system.current_account_revoked()', 'EXECUTE'),
  'revocation lookup remains available only through the trusted definer function'
);

select ok(
  not exists (
    select 1 from information_schema.role_table_grants
    where table_schema = 'system' and table_name = 'revoked_accounts'
      and grantee in ('PUBLIC','anon','authenticated','meu_acervo_api')
  ),
  'revocation markers have no direct grants to client or API roles'
);

select ok(
  not has_table_privilege('authenticated','system.account_roles','SELECT')
  and not has_table_privilege('anon','system.account_roles','SELECT')
  and not has_table_privilege('meu_acervo_api','system.account_roles','SELECT'),
  'account role registry is only reachable through guarded SECURITY DEFINER functions'
);


select ok(
  (select relrowsecurity from pg_class where oid = 'collection.copy_series_metadata'::regclass)
  and (select relrowsecurity from pg_class where oid = 'collection.copy_series_metadata_history'::regclass),
  'series metadata and its audit history both enable RLS'
);

select ok(
  exists (select 1 from pg_policies
    where schemaname='collection' and tablename='copy_series_metadata'
      and policyname='own_copy_series_metadata')
  and exists (select 1 from pg_policies
    where schemaname='collection' and tablename='copy_series_metadata_history'
      and policyname='own_copy_series_metadata_history'),
  'series metadata tables enforce account ownership policies'
);

select ok(
  has_table_privilege('meu_acervo_api','collection.copy_series_metadata','SELECT')
  and has_table_privilege('meu_acervo_api','collection.copy_series_metadata','INSERT')
  and not has_table_privilege('meu_acervo_api','collection.copy_series_metadata','UPDATE')
  and not exists (
    select 1 from unnest(array['series','volume','total','version','updated_at']) col
    where not has_column_privilege('meu_acervo_api','collection.copy_series_metadata',col,'UPDATE')
  )
  and not has_column_privilege('meu_acervo_api','collection.copy_series_metadata','copy_id','UPDATE')
  and not has_column_privilege('meu_acervo_api','collection.copy_series_metadata','owner_id','UPDATE')
  and not has_table_privilege('meu_acervo_api','collection.copy_series_metadata','DELETE'),
  'API can maintain current series metadata without deleting it'
);

select ok(
  has_table_privilege('meu_acervo_api','collection.copy_series_metadata_history','SELECT')
  and has_table_privilege('meu_acervo_api','collection.copy_series_metadata_history','INSERT')
  and not has_table_privilege('meu_acervo_api','collection.copy_series_metadata_history','UPDATE')
  and not has_table_privilege('meu_acervo_api','collection.copy_series_metadata_history','DELETE'),
  'series metadata audit history is append-only for the API role'
);

select ok(
  has_table_privilege('meu_acervo_api','collection.shelves','DELETE')
  and not has_table_privilege('authenticated','collection.shelves','DELETE'),
  'shelf deletion remains exclusive to the API role under RLS'
);

select ok(
  exists (
    select 1 from pg_constraint
    where conrelid = 'collection.copy_locations'::regclass
      and confrelid = 'collection.shelves'::regclass
      and conname = 'copy_locations_shelf_id_owner_id_fkey'
      and confdeltype = 'c'
  ),
  'removing a shelf cascades only to locations linked by shelf and owner'
);

select * from finish();
rollback;
