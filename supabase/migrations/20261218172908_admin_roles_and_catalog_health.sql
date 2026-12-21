create table system.account_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'user' check (role in ('user', 'admin')),
  is_owner boolean not null default false,
  granted_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint account_role_owner_must_be_admin check (not is_owner or role = 'admin')
);
alter table system.account_roles enable row level security;
revoke all on system.account_roles from public;
grant usage on schema system to meu_acervo_api;

alter table catalog.editions
  add column metadata_sources text[] not null default '{}',
  add column metadata_origin text not null default 'unknown',
  add constraint editions_metadata_origin_check
    check (metadata_origin in ('unknown', 'manual', 'external')),
  add constraint editions_metadata_sources_check
    check (metadata_sources <@ array['open_library', 'brasil_api', 'google_books']::text[]),
  add constraint editions_metadata_origin_sources_check
    check ((metadata_origin = 'external' and cardinality(metadata_sources) > 0)
      or (metadata_origin in ('unknown', 'manual') and cardinality(metadata_sources) = 0));

create function system.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from system.account_roles r
    where r.user_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
      and r.role = 'admin'
  );
$$;
revoke all on function system.is_admin() from public;
grant execute on function system.is_admin() to meu_acervo_api;

create function system.is_admin_owner() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from system.account_roles r
    where r.user_id = nullif(current_setting('meu_acervo.account_id', true), '')::uuid
      and r.role = 'admin' and r.is_owner
  );
$$;
revoke all on function system.is_admin_owner() from public;
grant execute on function system.is_admin_owner() to meu_acervo_api;

create function system.assign_default_account_role() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into system.account_roles(user_id, role) values (new.id, 'user')
  on conflict (user_id) do nothing;
  update auth.users
  set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
    || jsonb_build_object('meu_acervo_admin', false)
  where id = new.id;
  return new;
end;
$$;
revoke all on function system.assign_default_account_role() from public;
create trigger meu_acervo_assign_default_account_role
after insert on auth.users for each row
execute function system.assign_default_account_role();

insert into system.account_roles(user_id, role)
select id, 'user' from auth.users on conflict (user_id) do nothing;

-- Em ambientes limpos (DEV/CI) a conta proprietária pode ainda não existir.
-- Quando a conta está presente (como no Supabase hospedado verificado), é promovida abaixo.
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
  || jsonb_build_object('meu_acervo_admin', false);

update system.account_roles r
set role = 'admin', is_owner = true, granted_by = r.user_id, updated_at = now()
from auth.users u
where u.id = r.user_id and lower(u.email) = lower('delfesne@gmail.com')
  and u.email_confirmed_at is not null;
update auth.users u
set raw_app_meta_data = coalesce(u.raw_app_meta_data, '{}'::jsonb)
  || jsonb_build_object('meu_acervo_admin', true)
where lower(u.email) = lower('delfesne@gmail.com')
  and u.email_confirmed_at is not null;

insert into system.audit_logs(account_id, operation, entity, entity_id, details)
select id, 'admin_role_bootstrapped', 'account_role', id::text,
       jsonb_build_object('email', email, 'role', 'admin')
from auth.users
where lower(email) = lower('delfesne@gmail.com')
  and email_confirmed_at is not null;

create function system.admin_list_accounts() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not system.is_admin() then
    raise exception 'Acesso administrativo necessário.' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', u.id, 'email', u.email, 'role', coalesce(r.role, 'user'), 'isOwner', coalesce(r.is_owner, false),
      'createdAt', u.created_at, 'lastSignInAt', u.last_sign_in_at
    ) order by u.created_at desc)
    from auth.users u left join system.account_roles r on r.user_id = u.id
  ), '[]'::jsonb);
end;
$$;
revoke all on function system.admin_list_accounts() from public;
grant execute on function system.admin_list_accounts() to meu_acervo_api;

create function system.admin_set_account_role(p_email text, p_role text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_actor uuid := nullif(current_setting('meu_acervo.account_id', true), '')::uuid;
  v_target auth.users%rowtype;
begin
  if not system.is_admin_owner() then
    raise exception 'Somente a conta proprietária pode conceder ou revogar administradores.' using errcode = '42501';
  end if;
  if p_role is null or p_role not in ('user', 'admin') then
    raise exception 'Papel inválido.' using errcode = '22023';
  end if;
  if p_email is null or length(trim(p_email)) = 0 then
    raise exception 'Informe o e-mail da conta.' using errcode = '22023';
  end if;
  select * into v_target from auth.users
  where lower(email) = lower(trim(p_email)) for update;
  if not found then
    raise exception 'Conta não encontrada.' using errcode = 'P0002';
  end if;
  if exists (select 1 from system.account_roles where user_id = v_target.id and is_owner)
     and p_role <> 'admin' then
    raise exception 'A conta proprietária não pode perder o papel de administrador.' using errcode = '23514';
  end if;
  if p_role = 'user'
     and exists (select 1 from system.account_roles where user_id = v_target.id and role = 'admin')
     and (select count(*) from system.account_roles where role = 'admin') <= 1 then
    raise exception 'O sistema precisa manter ao menos um administrador.' using errcode = '23514';
  end if;

  insert into system.account_roles(user_id, role, granted_by)
  values (v_target.id, p_role, case when p_role = 'admin' then v_actor else null end)
  on conflict (user_id) do update set
    role = excluded.role, granted_by = excluded.granted_by, updated_at = now();

  update auth.users
  set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
    || jsonb_build_object('meu_acervo_admin', p_role = 'admin')
  where id = v_target.id;

  insert into system.audit_logs(account_id, operation, entity, entity_id, details)
  values (
    v_actor,
    case when p_role = 'admin' then 'admin_role_granted' else 'admin_role_revoked' end,
    'account_role', v_target.id::text,
    jsonb_build_object('email', v_target.email, 'role', p_role)
  );
  return jsonb_build_object('id', v_target.id, 'email', v_target.email,
    'role', p_role, 'createdAt', v_target.created_at);
end;
$$;
revoke all on function system.admin_set_account_role(text, text) from public;
grant execute on function system.admin_set_account_role(text, text) to meu_acervo_api;

create function system.admin_catalog_overview() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not system.is_admin() then
    raise exception 'Acesso administrativo necessário.' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'works', (select count(*)::int from catalog.works where publication = 'published'),
    'editions', (select count(*)::int from catalog.editions e join catalog.works w on w.id=e.work_id where w.publication = 'published'),
    'completeMetadata', (select count(*)::int from catalog.editions e join catalog.works w on w.id=e.work_id where w.publication = 'published' and nullif(btrim(e.isbn), '') is not null and nullif(btrim(e.author), '') is not null and nullif(btrim(e.publisher), '') is not null and e.editorial_format is not null),
    'externalMetadata', (select count(*)::int from catalog.editions e join catalog.works w on w.id=e.work_id where w.publication = 'published' and e.metadata_origin = 'external'),
    'manualMetadata', (select count(*)::int from catalog.editions e join catalog.works w on w.id=e.work_id where w.publication = 'published' and e.metadata_origin = 'manual'),
    'unknownMetadataOrigin', (select count(*)::int from catalog.editions e join catalog.works w on w.id=e.work_id where w.publication = 'published' and e.metadata_origin = 'unknown'),
    'missingIsbn', (select count(*)::int from catalog.editions e join catalog.works w on w.id=e.work_id where w.publication = 'published' and nullif(btrim(e.isbn), '') is null),
    'missingAuthor', (select count(*)::int from catalog.editions e join catalog.works w on w.id=e.work_id where w.publication = 'published' and nullif(btrim(e.author), '') is null),
    'missingPublisher', (select count(*)::int from catalog.editions e join catalog.works w on w.id=e.work_id where w.publication = 'published' and nullif(btrim(e.publisher), '') is null),
    'missingFormat', (select count(*)::int from catalog.editions e join catalog.works w on w.id=e.work_id where w.publication = 'published' and e.editorial_format is null),
    'pendingCorrections', (select count(*)::int from catalog.correction_requests where status = 'pending'),
    'pendingPublications', (select count(*)::int from catalog.publication_requests where status = 'pending')
  );
end;
$$;
revoke all on function system.admin_catalog_overview() from public;
grant execute on function system.admin_catalog_overview() to meu_acervo_api;


create table system.catalog_source_metrics (
  provider text primary key check (provider in ('open_library', 'brasil_api', 'google_books')),
  request_count bigint not null default 0,
  success_count bigint not null default 0,
  miss_count bigint not null default 0,
  failure_count bigint not null default 0,
  total_latency_ms bigint not null default 0,
  last_requested_at timestamptz,
  last_success_at timestamptz
);
alter table system.catalog_source_metrics enable row level security;
revoke all on system.catalog_source_metrics from public;

create function system.record_catalog_source_result(
  p_provider text,
  p_outcome text,
  p_duration_ms integer
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if p_provider is null or p_provider not in ('open_library', 'brasil_api', 'google_books') then
    raise exception 'Fonte ISBN inválida.' using errcode = '22023';
  end if;
  if p_outcome is null or p_outcome not in ('success', 'miss', 'failure') then
    raise exception 'Resultado de consulta inválido.' using errcode = '22023';
  end if;
  if p_duration_ms is null or p_duration_ms < 0 or p_duration_ms > 30000 then
    raise exception 'Duração inválida.' using errcode = '22023';
  end if;

  insert into system.catalog_source_metrics(
    provider, request_count, success_count, miss_count, failure_count,
    total_latency_ms, last_requested_at, last_success_at
  ) values (
    p_provider, 1,
    case when p_outcome = 'success' then 1 else 0 end,
    case when p_outcome = 'miss' then 1 else 0 end,
    case when p_outcome = 'failure' then 1 else 0 end,
    p_duration_ms, now(),
    case when p_outcome = 'success' then now() else null end
  )
  on conflict (provider) do update set
    request_count = system.catalog_source_metrics.request_count + 1,
    success_count = system.catalog_source_metrics.success_count + excluded.success_count,
    miss_count = system.catalog_source_metrics.miss_count + excluded.miss_count,
    failure_count = system.catalog_source_metrics.failure_count + excluded.failure_count,
    total_latency_ms = system.catalog_source_metrics.total_latency_ms + excluded.total_latency_ms,
    last_requested_at = excluded.last_requested_at,
    last_success_at = coalesce(excluded.last_success_at, system.catalog_source_metrics.last_success_at);
end;
$$;
revoke all on function system.record_catalog_source_result(text, text, integer) from public;
grant execute on function system.record_catalog_source_result(text, text, integer) to meu_acervo_api;

create function system.admin_catalog_source_metrics() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not system.is_admin() then
    raise exception 'Acesso administrativo necessário.' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'provider', provider,
      'requests', request_count,
      'successes', success_count,
      'misses', miss_count,
      'failures', failure_count,
      'averageLatencyMs', round(total_latency_ms::numeric / nullif(request_count, 0))::int,
      'successRate', round(success_count::numeric * 100 / nullif(request_count, 0), 1),
      'lastRequestedAt', last_requested_at,
      'lastSuccessAt', last_success_at
    ) order by provider)
    from system.catalog_source_metrics
  ), '[]'::jsonb);
end;
$$;
revoke all on function system.admin_catalog_source_metrics() from public;
grant execute on function system.admin_catalog_source_metrics() to meu_acervo_api;
