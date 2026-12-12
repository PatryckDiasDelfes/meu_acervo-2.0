import { Acervo } from './dto/acervo.dto.js';
import { AcervoInput } from './dto/acervo-input.dto.js';
import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { CopiesPage } from './dto/copies-page.dto.js';
import { Copy } from './dto/copy.dto.js';
import { Database } from '../database/database.module.js';
import { PAGE_SIZE } from '../catalog/catalog.constants.js';
import { CopiesQuery } from './dto/copies-query.dto.js';
import { Registration } from './dto/registration.dto.js';
import { RegistrationInput } from './dto/registration-input.dto.js';

@Injectable()
export class CollectionService {
  constructor(private readonly database: Database) {}

  list(accountId: string): Promise<Acervo[]> {
    return this.database.asUser(accountId, async (client) => {
      const { rows } = await client.query<Acervo>(
        'select id, name from collection.acervos order by name, id',
      );
      return rows;
    });
  }

  create(accountId: string, id: string, input: AcervoInput): Promise<Acervo> {
    return this.database.asUser(accountId, async (client) => {
      await client.query(
        'insert into collection.acervos(id, name) values ($1, $2) on conflict (id) do nothing',
        [id, input.name],
      );
      const { rows: [acervo] } = await client.query<Acervo>(
        'select id, name from collection.acervos where id = $1', [id],
      );
      if (!acervo || acervo.name !== input.name) {
        throw new ConflictException('Identificador de acervo em uso.');
      }
      return acervo;
    });
  }

  register(accountId: string, acervoId: string, id: string, input: RegistrationInput): Promise<Registration> {
    return this.database.asUser(accountId, async (client) => {
      const [acervo, edition] = [
        await client.query('select 1 from collection.acervos where id = $1', [acervoId]),
        await client.query('select 1 from catalog.editions where id = $1', [input.editionId]),
      ];
      if (!acervo.rowCount || !edition.rowCount) {
        throw new NotFoundException('Acervo ou edição não encontrado.');
      }

      const inserted = await client.query(
        `insert into collection.registrations(id, acervo_id, edition_id, quantity)
         values ($1, $2, $3, $4) on conflict (id) do nothing`,
        [id, acervoId, input.editionId, input.quantity],
      );
      const { rows: [registration] } = await client.query<Registration>(
        `select id, acervo_id as "acervoId", edition_id as "editionId", quantity
           from collection.registrations where id = $1`, [id],
      );
      if (!registration || registration.acervoId !== acervoId.toLowerCase() ||
          registration.editionId !== input.editionId.toLowerCase() ||
          registration.quantity !== input.quantity) {
        throw new ConflictException('Identificador de cadastro em uso.');
      }

      if (inserted.rowCount) {
        await client.query(
          `insert into collection.copies(registration_id, ordinal)
           select $1, ordinal from generate_series(1, $2::integer) as ordinal`,
          [id, input.quantity],
        );
      }
      return registration;
    });
  }

  move(accountId: string, source: string, copy: string, destination: string) {
    return this.database.asUser(accountId, async (db) => {
      // Same transaction lock as shelf changes and loans.
      await db.query('select pg_advisory_xact_lock(hashtextextended($1, 1879))', [copy.toLowerCase()]);
      const { rows: [item] } = await db.query<{ current_id: string; loaned: boolean }>(
        `select coalesce(c.destination_id,r.acervo_id) current_id,
          exists(select 1 from loans.loans where copy_id=c.id and state not in ('returned','cancelled')) loaned
         from collection.copies c join collection.registrations r on r.id=c.registration_id
         join collection.acervos a on a.id=$2 where c.id=$1`, [copy, destination]);
      if (!item) throw new NotFoundException('Exemplar ou acervo não encontrado.');
      if (item.current_id !== destination.toLowerCase()) {
        if (item.current_id !== source.toLowerCase()) throw new ConflictException('Atualize o acervo.');
        if (item.loaned) throw new ConflictException('Exemplar emprestado.');
        await db.query('delete from collection.copy_locations where copy_id=$1', [copy]);
        await db.query('update collection.copies set destination_id=$2 where id=$1', [copy, destination]);
      }
      return { id: copy, acervoId: destination };
    });
  }

  copies(accountId: string, acervoId: string, query: CopiesQuery): Promise<CopiesPage> {
    return this.database.asUser(accountId, async (client) => {
      const acervo = await client.query('select 1 from collection.acervos where id = $1', [acervoId]);
      if (!acervo.rowCount) {
        throw new NotFoundException('Acervo não encontrado.');
      }

      const { rows } = await client.query<Copy>(
        `select c.id, c.registration_id as "registrationId", c.ordinal, r.quantity, s.name as shelf,
                json_build_object('id', e.id, 'workId', w.id, 'title', w.title,
                  'category', w.category, 'label', e.label, 'publisher', e.publisher,
                  'isbn', e.isbn, 'isPrivate', w.publication='private') as edition
           from collection.copies c
           join collection.registrations r on r.id = c.registration_id
           join catalog.editions e on e.id = r.edition_id
           join catalog.works w on w.id = e.work_id
           left join collection.copy_locations l on l.copy_id=c.id
           left join collection.shelves s on s.id=l.shelf_id
          where coalesce(c.destination_id,r.acervo_id) = $1 and ($2::text is null or w.category = $2)
            and ($5::uuid is null or e.id=$5)
            and strpos(lower(concat_ws(' ',w.title,e.label,e.publisher,e.isbn,s.name)), lower($6)) > 0
          order by w.title, e.label, e.id, r.id, c.ordinal
          limit $3 offset $4`,
        [acervoId, query.category ?? null, PAGE_SIZE + 1, query.offset, query.editionId ?? null, query.q?.trim() ?? ''],
      );
      return {
        items: rows.slice(0, PAGE_SIZE),
        nextOffset: rows.length > PAGE_SIZE ? query.offset + PAGE_SIZE : null,
      };
    });
  }
}
