import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { type PoolClient } from 'pg';
import { Database } from '../database/database.module.js';
import { TransferFile } from './dto/transfer-file.dto.js';
import { TransferItem } from './dto/transfer-item.dto.js';
import { TransferResult } from './dto/transfer-result.dto.js';

type MergeRow = {
  alreadyElsewhere: boolean;
  source: string;
  edition: string;
  known: boolean;
  existing: string | null;
  originCopyId: string | null;
  matches: Array<{
    copyId: string;
    title: string;
    editionId: string;
    isbn: string | null;
    acervoId: string;
  }>;
};

@Injectable()
export class Portability {
  constructor(private readonly database: Database) {}

  private async name(db: PoolClient, acervoId: string): Promise<string> {
    const { rows: [acervo] } = await db.query<{ name: string }>(
      'select name from collection.acervos where id=$1',
      [acervoId],
    );
    if (!acervo) throw new NotFoundException('Acervo não encontrado.');
    return acervo.name;
  }

  export(owner: string, acervoId: string): Promise<TransferFile> {
    return this.database.asUser(owner, async (db) => {
      const acervo = await this.name(db, acervoId);
      const { rows } = await db.query<TransferItem>(
        `select c.id,r.edition_id "editionId",
                coalesce(nullif(p.payload->>'title',''),w.title) title,
                coalesce(nullif(p.payload->>'edition',''),e.label) edition,
                coalesce(nullif(p.payload->>'publisher',''),e.publisher,'') publisher,
                w.category,
                coalesce(nullif(p.payload->>'author',''),e.author,'') author,
                coalesce(s.name,nullif(p.payload->>'location',''),'') location,
                coalesce(h.condition,nullif(p.payload->>'condition',''),'') condition,
                json_build_object(
                  'series',coalesce(a.series,''),
                  'volume',coalesce(a.volume,0),
                  'total',coalesce(a.total,0),
                  'source',coalesce(a.origin,''),
                  'date',coalesce(a.acquired_at::text,''),
                  'paid',coalesce((a.paid_value*100)::bigint,0),
                  'value',coalesce((v.avg_value*100)::bigint,0),
                  'paidCurrency',coalesce(a.currency,'BRL'),
                  'valueCurrency',coalesce(v.currency,'BRL'),
                  'history',coalesce(p.payload->'inventory'->'history','[]'::jsonb)
                ) inventory
           from collection.copies c
           join collection.registrations r on r.id=c.registration_id
           join catalog.editions e on e.id=r.edition_id
           join catalog.works w on w.id=e.work_id
           left join collection.copy_locations l on l.copy_id=c.id
           left join collection.shelves s on s.id=l.shelf_id
           left join lateral (
             select * from collection.acquisition_history
             where copy_id=c.id order by recorded_at desc limit 1
           ) a on true
           left join lateral (
             select * from collection.item_condition_history
             where copy_id=c.id order by recorded_at desc limit 1
           ) h on true
           left join collection.imported_copy_payloads p
             on p.owner_id=c.owner_id and p.copy_id=c.id
           left join lateral (
             select * from collection.item_valuations
             where copy_id=c.id and status='ok'
             order by queried_at desc limit 1
           ) v on true
           where coalesce(c.destination_id,r.acervo_id)=$1
           order by w.title,e.label,r.id,c.ordinal`,
        [acervoId],
      );
      return { version: 1, acervo, items: rows };
    });
  }

  merge(
    owner: string,
    acervoId: string,
    file: TransferFile,
    preview: boolean,
  ): Promise<TransferResult> {
    const ids = file.items.map((item) => item.id.toLowerCase());
    if (new Set(ids).size !== ids.length) {
      throw new BadRequestException('O arquivo repete identificadores.');
    }

    return this.database.asUser(owner, async (db) => {
      await this.name(db, acervoId);
      await db.query(
        'select pg_advisory_xact_lock(hashtextextended($1, 9811))',
        [owner.toLowerCase()],
      );

      const { rows } = await db.query<MergeRow>(
        `with supplied as (
           select i.source,i.edition,e.id is not null known,
             e.isbn,w.title,e.author
           from unnest($2::uuid[],$3::uuid[]) as i(source,edition)
           left join catalog.editions e on e.id=i.edition
           left join catalog.works w on w.id=e.work_id
         ),
         account_copies as (
           select c.id,coalesce(c.destination_id,r.acervo_id) acervo_id,
             r.edition_id,e.isbn,w.title,e.author
           from collection.copies c
           join collection.registrations r on r.id=c.registration_id
           join catalog.editions e on e.id=r.edition_id
           join catalog.works w on w.id=e.work_id
         ),
         local_copies as (
           select * from account_copies where acervo_id=$1
         )
         select i.source,i.edition,i.known,
           coalesce(direct.edition_id,imported_registration.edition_id) existing,
           imported_copy.id "originCopyId",
           (
             exists(select 1 from collection.imported_copy_origins prior
               where prior.original_id=i.source and prior.acervo_id<>$1)
             or exists(select 1 from account_copies prior_copy
               where prior_copy.id=i.source and prior_copy.acervo_id<>$1)
           ) "alreadyElsewhere",
           coalesce((
             select json_agg(json_build_object(
               'copyId',candidate.id,
               'title',candidate.title,
               'editionId',candidate.edition_id,
               'isbn',candidate.isbn,
               'acervoId',candidate.acervo_id
             ) order by candidate.title,candidate.id)
             from account_copies candidate
             where candidate.id is distinct from coalesce(direct.id,imported_copy.id)
               and (
                 candidate.edition_id=i.edition
                 or (
                   nullif(regexp_replace(coalesce(i.isbn,''),'[^0-9Xx]','','g'),'') is not null
                   and upper(regexp_replace(coalesce(candidate.isbn,''),'[^0-9Xx]','','g'))
                     = upper(regexp_replace(i.isbn,'[^0-9Xx]','','g'))
                 )
                 or (
                   lower(btrim(coalesce(i.title,''))) <> ''
                   and lower(btrim(coalesce(i.author,''))) <> ''
                   and lower(btrim(candidate.title))=lower(btrim(i.title))
                   and lower(btrim(coalesce(candidate.author,'')))=lower(btrim(i.author))
                 )
               )
           ),'[]'::json) matches
         from supplied i
         left join collection.imported_copy_origins o
           on o.acervo_id=$1 and o.original_id=i.source
         left join local_copies direct on direct.id=i.source
         left join collection.copies imported_copy on imported_copy.id=o.copy_id
         left join collection.registrations imported_registration
           on imported_registration.id=imported_copy.registration_id`,
        [acervoId, ids, file.items.map((item) => item.editionId)],
      );

      if (rows.some((row) => !row.known)) {
        throw new BadRequestException(
          'O arquivo contém edições ausentes deste catálogo.',
        );
      }
      if (rows.some(
        (row) => row.existing !== null && row.existing !== row.edition,
      )) {
        throw new ConflictException(
          'O arquivo conflita com exemplares existentes.',
        );
      }

      if (rows.some((row) => row.existing === null && row.alreadyElsewhere)) {
        throw new ConflictException(
          'Um exemplar já foi incorporado em outro acervo da conta. Localize-o antes de continuar.',
        );
      }

      const additions = rows.filter((row) => row.existing === null);
      const itemsById = new Map(
        file.items.map((item) => [item.id.toLowerCase(), item]),
      );
      const possibleMatchItems = rows
        .filter((row) => row.existing === null && row.matches.length > 0)
        .map((row) => ({
          sourceId: row.source,
          sourceTitle: itemsById.get(row.source.toLowerCase())?.title ?? 'Exemplar local',
          candidates: row.matches,
        }));
      const possibleMatches = possibleMatchItems.length;

      const copyIds: Record<string, string> = {};
      if (!preview) {
        for (const row of rows) {
          const copyId = row.originCopyId;
          if (copyId) copyIds[row.source] = copyId;
        }
        for (const row of additions) {
          const item = itemsById.get(row.source.toLowerCase());
          if (!item) {
            throw new BadRequestException(
              'Não foi possível recuperar os dados do exemplar.',
            );
          }

          const registrationId = randomUUID();
          const copyId = randomUUID();
          copyIds[row.source] = copyId;
          await db.query(
            `insert into collection.registrations
              (id,acervo_id,edition_id,quantity)
             values ($1,$2,$3,1)`,
            [registrationId, acervoId, row.edition],
          );
          await db.query(
            `insert into collection.copies(id,registration_id,ordinal)
             values ($1,$2,1)`,
            [copyId, registrationId],
          );
          await db.query(
            `insert into collection.imported_copy_origins
              (acervo_id,original_id,copy_id)
             values ($1,$2,$3)`,
            [acervoId, row.source, copyId],
          );
          await this.persistGuestMetadata(
            db,
            owner,
            acervoId,
            row.source,
            copyId,
            item,
          );
        }

        // Older imports may have a valid origin map but no preserved payload.
        // A retry can enrich those rows once, without overwriting newer data.
        for (const row of rows) {
          if (row.existing === null || !row.originCopyId) continue;
          const item = itemsById.get(row.source.toLowerCase());
          if (!item) continue;
          await this.persistGuestMetadata(
            db,
            owner,
            acervoId,
            row.source,
            row.originCopyId,
            item,
          );
        }
      }

      return {
        newItems: additions.length,
        existingItems: rows.length - additions.length,
        possibleMatches,
        possibleMatchItems,
        ...(!preview ? { copyIds } : {}),
      };
    });
  }

  private async persistGuestMetadata(
    db: PoolClient,
    owner: string,
    acervoId: string,
    sourceId: string,
    copyId: string,
    item: TransferItem,
  ): Promise<void> {
    const payload = JSON.stringify(item);
    const stored = await db.query(
      `insert into collection.imported_copy_payloads
        (owner_id,acervo_id,original_id,copy_id,payload)
       values ($1,$2,$3,$4,$5::jsonb)
       on conflict (owner_id,acervo_id,original_id) do nothing
       returning copy_id`,
      [owner, acervoId, sourceId, copyId, payload],
    );
    if (!stored.rowCount) return;

    const inventory = item.inventory;
    if (inventory) {
      const series = (inventory.series ?? '').trim();
      const volume = inventory.volume ?? 0;
      const total = inventory.total ?? 0;
      const paid = inventory.paid ?? 0;
      const value = inventory.value ?? 0;
      const source = (inventory.source ?? '').trim();
      const date = inventory.date || null;

      if (
        (series.length === 0 && (volume !== 0 || total !== 0)) ||
        (series.length > 0 &&
          (volume < 1 || (total > 0 && total < volume)))
      ) {
        throw new BadRequestException(
          'Confira a série e o volume do exemplar.',
        );
      }

      if (series || volume || total || paid || source || date || inventory.paidCurrency === 'USD') {
        await db.query(
          `insert into collection.acquisition_history
            (id,owner_id,copy_id,series,volume,total,paid_value,origin,acquired_at,currency)
           values ($1,$2,$3,$4,$5,$6,$7::numeric/100,$8,$9,$10)`,
          [
            randomUUID(),
            owner,
            copyId,
            series,
            volume,
            total,
            paid,
            source,
            date,
            inventory.paidCurrency ?? 'BRL',
          ],
        );
      }

      if (value > 0 || inventory.valueCurrency === 'USD') {
        await db.query(
          `insert into collection.item_valuations
            (id,owner_id,copy_id,avg_value,condition,source,status,currency)
           values ($1,$2,$3,$4::numeric/100,$5,$6,'ok',$7)`,
          [
            randomUUID(),
            owner,
            copyId,
            value,
            item.condition ?? '',
            'Importação do acervo local',
            inventory.valueCurrency ?? 'BRL',
          ],
        );
      }
    }

    const condition = (item.condition ?? '').trim();
    if (condition) {
      await db.query(
        `insert into collection.item_condition_history
          (id,owner_id,copy_id,condition,note)
         values ($1,$2,$3,$4,$5)`,
        [
          randomUUID(),
          owner,
          copyId,
          condition,
          'Importado do acervo local.',
        ],
      );
    }

    const location = (item.location ?? '').trim();
    if (location) {
      const { rows: [existingShelf] } = await db.query<{ id: string }>(
        `select id from collection.shelves
         where acervo_id=$1 and lower(name)=lower($2)
         order by id limit 1`,
        [acervoId, location],
      );
      const shelfId = existingShelf?.id ?? randomUUID();
      if (!existingShelf) {
        await db.query(
          'insert into collection.shelves(id,acervo_id,name) values($1,$2,$3)',
          [shelfId, acervoId, location],
        );
      }
      await db.query(
        `insert into collection.copy_locations(copy_id,shelf_id)
         values($1,$2)`,
        [copyId, shelfId],
      );
    }
  }
}

export function csvCell(value: string | undefined) {
  const text = value ?? '';
  const safe = /^\\s*[=+@\\-]|^[\\t\\r\\n]/.test(text)
    ? "'" + text
    : text;
  return '"' + safe.replaceAll('"', '""') + '"';
}
