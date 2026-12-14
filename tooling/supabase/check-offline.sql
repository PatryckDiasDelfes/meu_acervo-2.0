-- Somente leitura. Executar no SQL Editor do projeto alvo.
with checks(item, ok) as (
 values
 ('backend assume papel da API', pg_has_role(to_regrole('meu_acervo_backend')::oid,to_regrole('meu_acervo_api')::oid,'SET')),
 ('02300 limpeza de capas', to_regclass('system.account_cover_cleanup') is not null),
 ('02400 posições EPUB', to_regclass('public.epub_reading_positions') is not null),
 ('02500 destino', has_column_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.copies')::oid,(select attnum from pg_attribute where attrelid=to_regclass('collection.copies') and attname='destination_id' and not attisdropped),'UPDATE')),
 ('02600 séries', has_column_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.acquisition_history')::oid,(select attnum from pg_attribute where attrelid=to_regclass('collection.acquisition_history') and attname='series' and not attisdropped),'SELECT')),
 ('02700 autoria', has_column_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('catalog.editions')::oid,(select attnum from pg_attribute where attrelid=to_regclass('catalog.editions') and attname='author' and not attisdropped),'SELECT')),
 ('02800 estantes', has_column_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.shelves')::oid,(select attnum from pg_attribute where attrelid=to_regclass('collection.shelves') and attname='name' and not attisdropped),'UPDATE')),
 ('02900 recibos', has_table_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.batch_receipts')::oid,'INSERT') and has_table_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.batch_receipts')::oid,'SELECT')),
 ('03100 versões de exemplares', has_table_privilege(to_regrole('meu_acervo_api')::oid,to_regclass('collection.copy_revisions')::oid,'INSERT')),
 ('03000 índices de pesquisa', (select count(*)=5 from pg_indexes where schemaname='catalog' and indexname in ('works_title_search','editions_author_search','editions_label_search','editions_publisher_search','editions_isbn_search'))),
 ('RLS do acervo', not exists (select from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='collection' and c.relkind='r' and not c.relrowsecurity)),
 ('02900 isolamento', exists(select from pg_class where oid=to_regclass('collection.batch_receipts') and relrowsecurity))
)
select item,coalesce(ok,false) as ok from checks order by item;
