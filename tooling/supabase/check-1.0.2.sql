-- Consulta somente leitura para o SQL Editor do ambiente de destino.
with expected(version, relation, policy, needs_delete) as (
  values ('20261215174248','collection.imported_copy_payloads','own_imported_copy_payloads',false),
         ('20261215174253','social.featured_works','own_featured_works',true)
)
select e.version, e.relation,
       exists(select from supabase_migrations.schema_migrations m where m.version=e.version) as aplicada,
       c.oid is not null as tabela, c.relrowsecurity as rls,
       exists(select from pg_policy p where p.polrelid=c.oid and p.polname=e.policy
              and to_regrole('meu_acervo_api')::oid = any(p.polroles)) as politica,
       has_table_privilege(to_regrole('meu_acervo_api'),c.oid,'SELECT')
       and has_table_privilege(to_regrole('meu_acervo_api'),c.oid,'INSERT')
       and (not e.needs_delete or has_table_privilege(to_regrole('meu_acervo_api'),c.oid,'DELETE')) as permissoes
from expected e left join pg_class c on c.oid=to_regclass(e.relation);
