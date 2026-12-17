begin;

create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public;

select plan(10);

select has_table('social', 'featured_works', 'featured books are persisted in the social schema');
select ok(
  (select c.relrowsecurity from pg_class c where c.oid='social.featured_works'::regclass),
  'featured books enforce row-level security'
);
select ok(
  exists(select 1 from pg_policy where polrelid='social.featured_works'::regclass and polname='own_featured_works'),
  'featured books have an account-scoped policy'
);
select ok(
  exists(select 1 from pg_constraint
    where conrelid='social.featured_works'::regclass
      and contype='c'
      and conname='featured_works_position_check'
      and pg_get_constraintdef(oid) ~* 'position.*0.*3'),
  'only four display positions are allowed'
);
select ok(
  exists(select 1 from pg_constraint
    where conrelid='social.featured_works'::regclass
      and contype='u'
      and pg_get_constraintdef(oid) ilike '%owner_id, work_id%'),
  'a work cannot be featured twice by the same account'
);
select has_table('collection', 'imported_copy_payloads', 'imported payloads are persisted in the collection schema');
select ok(
  (select c.relrowsecurity from pg_class c where c.oid='collection.imported_copy_payloads'::regclass),
  'imported payloads enforce row-level security'
);
select ok(
  exists(select 1 from pg_policy
    where polrelid='collection.imported_copy_payloads'::regclass
      and polname='own_imported_copy_payloads'),
  'imported payloads have an account-scoped policy'
);

insert into auth.users (id, email) values
  ('90100000-0000-4000-8000-000000000001', 'featured-owner@example.test'),
  ('90100000-0000-4000-8000-000000000002', 'featured-outsider@example.test');

insert into catalog.works (id, title, category) values
  ('90200000-0000-4000-8000-000000000001', 'Obra destaque A', 'book'),
  ('90200000-0000-4000-8000-000000000002', 'Obra destaque B', 'book');
insert into catalog.editions (id, work_id, label)
  values ('90200000-0000-4000-8000-000000000003', '90200000-0000-4000-8000-000000000001', 'Edição teste');
insert into collection.acervos (id, owner_id, name)
  values ('90200000-0000-4000-8000-000000000004', '90100000-0000-4000-8000-000000000001', 'Acervo teste');
insert into collection.registrations (id, owner_id, acervo_id, edition_id, quantity)
  values ('90200000-0000-4000-8000-000000000005', '90100000-0000-4000-8000-000000000001',
    '90200000-0000-4000-8000-000000000004', '90200000-0000-4000-8000-000000000003', 1);
insert into collection.copies (id, owner_id, registration_id, ordinal)
  values ('90200000-0000-4000-8000-000000000006', '90100000-0000-4000-8000-000000000001',
    '90200000-0000-4000-8000-000000000005', 1);
insert into collection.imported_copy_origins (owner_id, acervo_id, original_id, copy_id)
  values ('90100000-0000-4000-8000-000000000001', '90200000-0000-4000-8000-000000000004',
    '90200000-0000-4000-8000-000000000007', '90200000-0000-4000-8000-000000000006');

set local role meu_acervo_api;
select set_config('meu_acervo.account_id', '90100000-0000-4000-8000-000000000001', true);
insert into collection.imported_copy_payloads (owner_id, acervo_id, original_id, copy_id, payload)
  values ('90100000-0000-4000-8000-000000000001', '90200000-0000-4000-8000-000000000004',
    '90200000-0000-4000-8000-000000000007', '90200000-0000-4000-8000-000000000006',
    '{"title":"payload privado"}'::jsonb);
insert into social.featured_works (work_id, position)
  values ('90200000-0000-4000-8000-000000000001', 0);

select set_config('meu_acervo.account_id', '90100000-0000-4000-8000-000000000002', true);
do $$
declare
  affected integer;
begin
  if exists (select 1 from collection.imported_copy_payloads)
    or exists (select 1 from social.featured_works)
  then
    raise exception 'RLS expôs dados da conta proprietária para outra conta';
  end if;

  begin
    insert into collection.imported_copy_payloads (owner_id, acervo_id, original_id, copy_id, payload)
      values ('90100000-0000-4000-8000-000000000001', '90200000-0000-4000-8000-000000000004',
        '90200000-0000-4000-8000-000000000007', '90200000-0000-4000-8000-000000000006',
        '{"title":"tentativa indevida"}'::jsonb);
    raise exception 'Conta externa conseguiu inserir payload em nome de outra conta' using errcode = 'XX000';
  exception when insufficient_privilege then
    null;
  end;

  begin
    insert into social.featured_works (owner_id, work_id, position)
      values ('90100000-0000-4000-8000-000000000001', '90200000-0000-4000-8000-000000000002', 1);
    raise exception 'Conta externa conseguiu inserir destaque em nome de outra conta' using errcode = 'XX000';
  exception when insufficient_privilege then
    null;
  end;

  delete from social.featured_works
    where owner_id = '90100000-0000-4000-8000-000000000001';
  get diagnostics affected = row_count;
  if affected <> 0 then
    raise exception 'Conta externa conseguiu excluir destaque de outra conta';
  end if;
end;
$$;
reset role;

select is(
  (select count(*)::integer from collection.imported_copy_payloads),
  1,
  'only the owner can read the imported payload'
);
select is(
  (select count(*)::integer from social.featured_works),
  1,
  'only the owner can read and retain the featured work'
);

select * from finish();
rollback;
