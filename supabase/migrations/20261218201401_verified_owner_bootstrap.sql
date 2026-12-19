create or replace function system.assign_default_account_role()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into system.account_roles(user_id, role)
  values (new.id, 'user') on conflict (user_id) do nothing;

  if lower(coalesce(new.email, '')) = lower('delfesne@gmail.com')
     and new.email_confirmed_at is not null then
    insert into system.account_roles(user_id, role, is_owner, granted_by)
    values (new.id, 'admin', true, new.id)
    on conflict (user_id) do update
      set role = 'admin', is_owner = true, granted_by = excluded.granted_by,
          updated_at = now();
    update auth.users
    set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
      || jsonb_build_object('meu_acervo_admin', true)
    where id = new.id;
  elsif tg_op = 'INSERT' then
    update auth.users
    set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
      || jsonb_build_object('meu_acervo_admin', false)
    where id = new.id;
  elsif lower(coalesce(old.email, '')) = lower('delfesne@gmail.com')
     or lower(coalesce(new.email, '')) = lower('delfesne@gmail.com') then
    update system.account_roles
    set role = 'user', is_owner = false, granted_by = null, updated_at = now()
    where user_id = new.id;
    update auth.users
    set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
      || jsonb_build_object('meu_acervo_admin', false)
    where id = new.id;
  end if;
  return new;
end;
$$;
revoke all on function system.assign_default_account_role() from public, anon, authenticated;
drop trigger if exists meu_acervo_assign_default_account_role on auth.users;
drop trigger if exists meu_acervo_promote_verified_owner on auth.users;
create trigger meu_acervo_assign_default_account_role
after insert on auth.users for each row
execute function system.assign_default_account_role();
create trigger meu_acervo_promote_verified_owner
after update of email, email_confirmed_at on auth.users for each row
execute function system.assign_default_account_role();

-- Remove any stale privilege from the earlier bootstrap if the owner
-- address is unconfirmed or no longer belongs to the configured owner.
update system.account_roles r
set role = 'user', is_owner = false, granted_by = null, updated_at = now()
from auth.users u
where u.id = r.user_id
  and r.is_owner
  and not (
    lower(coalesce(u.email, '')) = lower('delfesne@gmail.com')
    and u.email_confirmed_at is not null
  );
update system.account_roles r
set role = 'user', is_owner = false, granted_by = null, updated_at = now()
from auth.users u
where u.id = r.user_id
  and lower(coalesce(u.email, '')) = lower('delfesne@gmail.com')
  and u.email_confirmed_at is null;
update auth.users u
set raw_app_meta_data = coalesce(u.raw_app_meta_data, '{}'::jsonb)
  || jsonb_build_object('meu_acervo_admin', false)
where lower(coalesce(u.email, '')) = lower('delfesne@gmail.com')
  and u.email_confirmed_at is null;

insert into system.account_roles(user_id, role, is_owner, granted_by)
select id, 'admin', true, id from auth.users
where lower(email) = lower('delfesne@gmail.com') and email_confirmed_at is not null
on conflict (user_id) do update
set role = 'admin', is_owner = true, granted_by = excluded.granted_by, updated_at = now();
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
  || jsonb_build_object('meu_acervo_admin', true)
where lower(email) = lower('delfesne@gmail.com') and email_confirmed_at is not null;


-- The overdue notification worker is invoked by pg_cron as its job owner,
-- not by request-scoped API sessions. Keep this global batch function off the
-- shared application role.
revoke all on function notifications.enqueue_overdue_loan_events(integer)
  from public, anon, authenticated, meu_acervo_api;
