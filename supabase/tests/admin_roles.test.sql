begin;

create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public;

select plan(19);

insert into auth.users(id, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'rbac-owner-test@meuacervo.invalid', '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'rbac-admin-test@meuacervo.invalid', '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'rbac-user-test@meuacervo.invalid', '{}'::jsonb, '{}'::jsonb, now(), now());

update system.account_roles
set role = 'admin', is_owner = true
where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

select is(
  (select role from system.account_roles where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'),
  'user',
  'new accounts receive the common role'
);
select is(
  (select raw_app_meta_data ->> 'meu_acervo_admin' from auth.users where id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'),
  'false',
  'new accounts do not receive the admin claim'
);

select ok(
  position('new.email_confirmed_at is not null' in
    pg_get_functiondef('system.assign_default_account_role()'::regprocedure)) > 0,
  'owner bootstrap requires a confirmed email'
);

set local "meu_acervo.account_id" = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select ok(system.is_admin() and system.is_admin_owner(), 'owner is recognized as administrator and owner');
select ok(
  has_function_privilege('meu_acervo_api', 'system.record_catalog_source_result(text,text,integer)', 'EXECUTE'),
  'backend role can record provider metrics'
);
select ok(
  not has_function_privilege('authenticated', 'system.record_catalog_source_result(text,text,integer)', 'EXECUTE'),
  'authenticated clients cannot record provider metrics directly'
);
select lives_ok(
  $$select system.record_catalog_source_result('open_library', 'success', 125)$$,
  'successful provider metrics can be recorded'
);
select lives_ok(
  $$select system.record_catalog_source_result('open_library', 'miss', 200)$$,
  'provider misses can be recorded'
);
select is(
  (select (value ->> 'requests')::int
   from jsonb_array_elements(system.admin_catalog_source_metrics()) as metrics(value)
   where value ->> 'provider' = 'open_library'),
  2,
  'provider metrics are aggregated'
);
select throws_ok(
  $$select system.admin_set_account_role('rbac-owner-test@meuacervo.invalid', 'user')$$,
  '23514',
  'A conta proprietária não pode perder o papel de administrador.',
  'owner cannot demote itself'
);
select lives_ok(
  $$select system.admin_set_account_role('rbac-admin-test@meuacervo.invalid', 'admin')$$,
  'owner can promote another account'
);

set local "meu_acervo.account_id" = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
select ok(system.is_admin() and not system.is_admin_owner(), 'delegated account is admin but not owner');
select throws_ok(
  $$select system.admin_set_account_role('rbac-user-test@meuacervo.invalid', 'admin')$$,
  '42501',
  'Somente a conta proprietária pode conceder ou revogar administradores.',
  'delegated admin cannot promote accounts'
);

set local "meu_acervo.account_id" = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select lives_ok(
  $$select system.admin_set_account_role('rbac-admin-test@meuacervo.invalid', 'user')$$,
  'owner can revoke a delegated administrator'
);

set local "meu_acervo.account_id" = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
select throws_ok(
  $$select system.admin_catalog_source_metrics()$$,
  '42501',
  'Acesso administrativo necessário.',
  'common users cannot access global source metrics'
);

set local "meu_acervo.account_id" = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select ok(system.is_admin() and system.is_admin_owner(), 'owner retains permanent administration');

reset role;

select is(
  (select role from system.account_roles where user_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
  'user',
  'revoked administrator returns to common role'
);
select is(
  (select raw_app_meta_data ->> 'meu_acervo_admin' from auth.users where id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
  'false',
  'revocation clears the admin claim'
);
select ok(
  (select is_owner and role = 'admin' from system.account_roles where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
  'owner marker remains protected'
);

select * from finish();
rollback;
