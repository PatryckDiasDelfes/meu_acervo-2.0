begin;

create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public;

select plan(5);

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
      and pg_get_constraintdef(oid) ilike '%position >= 0%'
      and pg_get_constraintdef(oid) ilike '%position <= 3%'),
  'only four display positions are allowed'
);
select ok(
  exists(select 1 from pg_constraint
    where conrelid='social.featured_works'::regclass
      and contype='u'
      and pg_get_constraintdef(oid) ilike '%owner_id, work_id%'),
  'a work cannot be featured twice by the same account'
);

select * from finish();
rollback;
