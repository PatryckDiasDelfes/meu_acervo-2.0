begin;

insert into auth.users(id, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'rbac-owner-test@meuacervo.invalid', '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'rbac-admin-test@meuacervo.invalid', '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'rbac-user-test@meuacervo.invalid', '{}'::jsonb, '{}'::jsonb, now(), now());

update system.account_roles
set role = 'admin', is_owner = true
where user_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

set local role meu_acervo_api;
select set_config('meu_acervo.account_id', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', true);
select system.record_catalog_source_result('open_library', 'success', 125);
select system.record_catalog_source_result('open_library', 'miss', 200);

do $$
begin
  if not system.is_admin() or not system.is_admin_owner() then
    raise exception 'O papel proprietário não foi reconhecido.';
  end if;
  if (select (value->>'requests')::int from jsonb_array_elements(system.admin_catalog_source_metrics()) as metrics(value) where value->>'provider'='open_library') <> 2 then
    raise exception 'As métricas agregadas da fonte ISBN não foram registradas.';
  end if;
  begin
    perform system.admin_set_account_role('rbac-owner-test@meuacervo.invalid', 'user');
    raise exception 'A conta proprietária foi rebaixada indevidamente.';
  exception
    when check_violation then null;
  end;
end;
$;

select system.admin_set_account_role('rbac-admin-test@meuacervo.invalid', 'admin');

select set_config('meu_acervo.account_id', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', true);
do $$
begin
  if not system.is_admin() or system.is_admin_owner() then
    raise exception 'O administrador delegado recebeu privilégios incorretos.';
  end if;
  begin
    perform system.admin_set_account_role('rbac-user-test@meuacervo.invalid', 'admin');
    raise exception 'Um administrador delegado conseguiu promover outra conta.';
  exception
    when insufficient_privilege then null;
  end;
end;
$$;

reset role;

do $$
begin
  if not exists (
    select 1 from system.account_roles
    where user_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc' and role = 'user'
  ) then
    raise exception 'Uma conta nova não recebeu o papel comum por padrão.';
  end if;
  if not exists (
    select 1 from auth.users
    where id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'
      and raw_app_meta_data ->> 'meu_acervo_admin' = 'true'
  ) then
    raise exception 'O app_metadata não foi atualizado após a promoção.';
  end if;
end;
$$;

rollback;
