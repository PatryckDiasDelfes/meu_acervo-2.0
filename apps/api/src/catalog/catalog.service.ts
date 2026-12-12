import { CatalogPage } from './dto/catalog-page.dto.js';
import { CatalogQuery } from './dto/catalog-query.dto.js';
import { Database } from '../database/database.module.js';
import { Edition } from './dto/edition.dto.js';
import { Injectable } from '@nestjs/common';
import { normalizeIsbn } from './isbn.js';
import { PAGE_SIZE } from './catalog.constants.js';

@Injectable()
export class CatalogService {
  constructor(private readonly database: Database) {}

  search(accountId: string, query: CatalogQuery): Promise<CatalogPage> {
    const term = query.q?.trim() ?? '';
    const isbn = normalizeIsbn(term) ??
      (/^[0-9Xx -]+$/.test(term) ? term.replace(/[^0-9Xx]/g, '').toUpperCase() : '');
    return this.database.asUser(accountId, async (client) => {
      const { rows } = await client.query<Edition>(
        `select e.id, w.id as "workId", w.title, w.category, e.label, e.publisher, e.isbn,e.author,e.external_cover "externalCover", w.publication='private' as "isPrivate"
           from catalog.editions e join catalog.works w on w.id = e.work_id
          where ($1::text is null or w.category = $1)
            and (
              $2 = '' or strpos(lower(e.author),lower($2))>0 or strpos(lower(w.title), lower($2)) > 0
              or strpos(lower(e.label), lower($2)) > 0
              or strpos(lower(e.publisher), lower($2)) > 0
              or ($3 <> '' and strpos(upper(regexp_replace(coalesce(e.isbn, ''), '[^0-9Xx]', '', 'g')), $3) > 0)
            )
          order by w.title, e.label, e.id
          limit $4 offset $5`,
        [query.category ?? null, term, isbn, PAGE_SIZE + 1, query.offset],
      );
      return {
        items: rows.slice(0, PAGE_SIZE),
        nextOffset: rows.length > PAGE_SIZE ? query.offset + PAGE_SIZE : null,
      };
    });
  }
}
