\set ON_ERROR_STOP on

begin;
do $$
declare
  existing pg_roles%rowtype;
begin
  if not exists (select from pg_roles where rolname = 'meu_acervo_api') then
    raise exception 'Aplique as migrações do Meu Acervo antes de provisionar o backend.';
  end if;

  select * into existing from pg_roles where rolname = 'meu_acervo_backend';
  if not found then
    create role meu_acervo_backend login noinherit nosuperuser nocreatedb nocreaterole noreplication nobypassrls;
  elsif not existing.rolcanlogin or existing.rolinherit or existing.rolsuper
      or existing.rolcreatedb or existing.rolcreaterole or existing.rolreplication or existing.rolbypassrls
      or exists(
        select 1 from pg_auth_members m
        join pg_roles r on r.oid=m.roleid
        where m.member=existing.oid and r.rolname <> 'meu_acervo_api'
      ) then
    raise exception 'O papel meu_acervo_backend já existe com permissões incompatíveis. Revise-o antes de usar.';
  end if;
end
$$;
grant meu_acervo_api to meu_acervo_backend with inherit false, set true;
commit;
