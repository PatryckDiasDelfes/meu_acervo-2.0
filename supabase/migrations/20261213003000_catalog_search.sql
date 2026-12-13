-- Match the normalized search expressions without changing the stored ISBN.
create schema if not exists extensions;
create extension if not exists pg_trgm with schema extensions;
set search_path = pg_catalog, extensions, public;
create index if not exists works_title_search on catalog.works using gin(lower(title) gin_trgm_ops);
create index if not exists editions_author_search on catalog.editions using gin(lower(author) gin_trgm_ops);
create index if not exists editions_label_search on catalog.editions using gin(lower(label) gin_trgm_ops);
create index if not exists editions_publisher_search on catalog.editions using gin(lower(publisher) gin_trgm_ops);
create index if not exists editions_isbn_search on catalog.editions using gin(upper(regexp_replace(coalesce(isbn,''),'[^0-9Xx]','','g')) gin_trgm_ops);
reset search_path;
