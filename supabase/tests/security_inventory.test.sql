begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public;
select plan(7);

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
      and not (n.nspname = 'system' and c.relname = 'revoked_accounts')
  ),
  'all application tables except the explicitly reviewed revocation marker enable RLS'
);

-- Private application schemas must not be directly reachable by client roles.
select ok(
  not exists (
    select 1 from information_schema.role_table_grants
    where table_schema in ('catalog','collection','reading','social','loans',
                           'gamification','notifications','system')
      and grantee in ('PUBLIC','anon','authenticated')
  ),
  'client roles have no direct table grants on private application schemas'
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

select * from finish();
rollback;
