import type { SyncInput } from './dto/sync.dto.js';
import { RevisionInput } from './dto/revision.dto.js';
import { createHash } from 'node:crypto';
import { InventoryInput, BatchInput, BatchConditionInput, BatchSeriesMetadataInput } from './dto/inventory.dto.js';
import { Acervo } from './dto/acervo.dto.js';
import { AcervoInput } from './dto/acervo-input.dto.js';
import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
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

  // Opaque fingerprint per collection. RLS also scopes nested reads.
  revisions(owner: string) {
    return this.database.asUser(owner, async db => {
      const result = await db.query(`
        with fingerprints as (
          select coalesce(c.destination_id,r.acervo_id) as aid,c.id,
            concat_ws(':',c.id,c.xmin,r.xmin,e.xmin,w.xmin,l.shelf_id,
              (select max(recorded_at) from collection.acquisition_history where copy_id=c.id),
              (select version from collection.copy_series_metadata where copy_id=c.id),
              (select max(recorded_at) from collection.item_condition_history where copy_id=c.id),
              (select max(queried_at) from collection.item_valuations where copy_id=c.id and status='ok'),
              exists(select from loans.loans where copy_id=c.id and state not in ('returned','cancelled'))) as stamp
          from collection.copies c join collection.registrations r on r.id=c.registration_id
          join catalog.editions e on e.id=r.edition_id join catalog.works w on w.id=e.work_id
          left join collection.copy_locations l on l.copy_id=c.id
        )
        select a.id,a.name,500 as "syncPageSize",md5(concat_ws('|','editorial-v1',a.id,a.name,
          (select string_agg(concat_ws(':',s.id,s.xmin),',' order by s.id) from collection.shelves s where s.acervo_id=a.id),
          string_agg(f.stamp,',' order by f.id))) as revision
        from collection.acervos a left join fingerprints f on f.aid=a.id
        group by a.id order by a.name,a.id`);
      return result.rows;
    });
  }

  async syncPage(owner: string, acervo: string, input: SyncInput) {
    return this.database.asUser(owner, async db => {
      const { rows } = await db.query(
        `with page as (
          select c.id,c.archived,c.copy_version as "copyVersion",c.collector_tag as tag,c.shelf_position as position, c.registration_id as "registrationId", c.ordinal, r.quantity, s.name as shelf, s.id as "shelfId",
                exists(select 1 from loans.loans loan where loan.copy_id=c.id and loan.state not in ('returned','cancelled')) as loaned,
                coalesce(sm.series,a.series,'') as series,
                coalesce(sm.volume,a.volume,0)::int as volume,
                coalesce(sm.total,a.total,0)::int as total,
                json_build_object('id', e.id, 'workId', w.id, 'title', w.title,
                  'category', w.category, 'label', e.label, 'publisher', e.publisher,
                  'isbn', e.isbn, 'author',e.author,'externalCover',e.external_cover,'isPrivate', w.publication='private',
                  'subtitle', w.subtitle, 'editorialFormat', e.editorial_format,
                  'editorialFormatLabel', e.editorial_format_label, 'volumeNumber', e.volume_number,
                  'originalVolumeStart', e.original_volume_start, 'originalVolumeEnd', e.original_volume_end, 'metadataSources', e.metadata_sources,
                  'metadataOrigin', e.metadata_origin) as edition,
                (select row_to_json(i) from (select c.id,w.title,e.author,s.name as location,l.shelf_id as "shelfId",
          coalesce(sm.series,a.series,'') series,coalesce(sm.volume,a.volume,0) volume,coalesce(sm.total,a.total,0) total,
          coalesce(sm.version,0)::int as "metadataVersion",
          coalesce(a.origin,'') source,coalesce(a.acquired_at::text,'') date,
          coalesce(a.paid_value*100,0)::float8 paid,coalesce(v.avg_value*100,0)::float8 value,
          a.currency as "paidCurrency", v.currency as "valueCurrency",
          coalesce(h.condition,'') condition
) i) as inventory
           from collection.copies c
           join collection.registrations r on r.id = c.registration_id
           join catalog.editions e on e.id = r.edition_id
           join catalog.works w on w.id = e.work_id
           left join collection.copy_locations l on l.copy_id=c.id
           left join collection.shelves s on s.id=l.shelf_id
           left join lateral (select * from collection.acquisition_history where copy_id=c.id order by recorded_at desc limit 1) a on true
          left join collection.copy_series_metadata sm on sm.copy_id=c.id and sm.owner_id=c.owner_id
          left join lateral (select * from collection.item_condition_history where copy_id=c.id order by recorded_at desc limit 1) h on true
          left join lateral (select * from collection.item_valuations where copy_id=c.id and status='ok' order by queried_at desc limit 1) v on true

          where coalesce(c.destination_id,r.acervo_id)=$1
            and ($2::uuid is null or c.id > $2)
          order by c.id limit 501
        )
        , signed as materialized (
          select id, md5(row_to_json(page)::text) as digest, row_to_json(page) as payload
          from page
        )
        select id,digest,case when digest=any($3::text[]) then null else payload end as payload
        from signed order by id`,
        [acervo, input.after ?? null, input.known],
      );
      const items = rows.slice(0, 500).map(({ id, digest, payload }) =>
        payload === null ? { id, digest } : { ...payload, digest });
      return { items, next: rows.length > 500 ? rows[499].id : null };
    });
  }

  list(accountId: string): Promise<Acervo[]> {
    return this.database.asUser(accountId, async (client) => {
      const { rows } = await client.query<Acervo>('select id, name from collection.acervos order by name, id');
      return rows;
    });
  }

  create(accountId: string, id: string, input: AcervoInput): Promise<Acervo> {
    return this.database.asUser(accountId, async (client) => {
      await client.query('insert into collection.acervos(id, name) values ($1, $2) on conflict (id) do nothing', [
        id,
        input.name,
      ]);
      const {
        rows: [acervo],
      } = await client.query<Acervo>('select id, name from collection.acervos where id = $1', [id]);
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
      const {
        rows: [registration],
      } = await client.query<Registration>(
        `select id, acervo_id as "acervoId", edition_id as "editionId", quantity
           from collection.registrations where id = $1`,
        [id],
      );
      if (
        !registration ||
        registration.acervoId !== acervoId.toLowerCase() ||
        registration.editionId !== input.editionId.toLowerCase() ||
        registration.quantity !== input.quantity
      ) {
        throw new ConflictException('Identificador de cadastro em uso.');
      }

      if (inserted.rowCount) {
        await client.query(
          `insert into collection.copies(registration_id, ordinal)
           select $1, ordinal from generate_series(1, $2::integer) as ordinal`,
          [id, input.quantity],
        );
      }
      const copies = await client.query('select id from collection.copies where registration_id=$1 order by ordinal', [id]);
      return { ...registration, copyIds: copies.rows.map(row => row.id) };
    });
  }

  removeShelf(owner: string, acervo: string, id: string) {
    return this.database.asUser(owner, async db => {
      await db.query('delete from collection.shelves where id=$1 and acervo_id=$2 and owner_id=$3', [
        id, acervo, owner,
      ]);
      return { removed: true };
    });
  }

  renameShelf(owner: string, acervo: string, id: string, name: string) {
    return this.database.asUser(owner, async (db) => {
      const result = await db.query('update collection.shelves set name=$3 where id=$1 and acervo_id=$2', [
        id,
        acervo,
        name,
      ]);
      if (!result.rowCount) throw new NotFoundException('Estante não encontrada.');
      return { id, name };
    });
  }

  inventory(owner: string, acervo: string, copy?: string, offset = 0) {
    return this.database.asUser(owner, async (db) => {
      const { rows } = await db.query(
        `select c.id,w.title,e.author,s.name as location,
          coalesce(sm.series,a.series,'') series,coalesce(sm.volume,a.volume,0) volume,coalesce(sm.total,a.total,0) total,
          coalesce(sm.version,0)::int as "metadataVersion",
          coalesce(a.origin,'') source,coalesce(a.acquired_at::text,'') date,
          coalesce(a.paid_value*100,0)::float8 paid,coalesce(v.avg_value*100,0)::float8 value,
          a.currency as "paidCurrency", v.currency as "valueCurrency",
          coalesce(h.condition,'') condition
          from collection.copies c join collection.registrations r on r.id=c.registration_id
          join catalog.editions e on e.id=r.edition_id join catalog.works w on w.id=e.work_id
          left join collection.copy_locations l on l.copy_id=c.id
          left join collection.shelves s on s.id=l.shelf_id
          left join lateral (select * from collection.acquisition_history where copy_id=c.id order by recorded_at desc limit 1) a on true
          left join collection.copy_series_metadata sm on sm.copy_id=c.id and sm.owner_id=c.owner_id
          left join lateral (select * from collection.item_condition_history where copy_id=c.id order by recorded_at desc limit 1) h on true
          left join lateral (select * from collection.item_valuations where copy_id=c.id and status='ok' order by queried_at desc limit 1) v on true
          where not c.archived and coalesce(c.destination_id,r.acervo_id)=$1 and ($2::uuid is null or c.id=$2)
          order by w.title,c.id limit 200 offset $3`,
        [acervo, copy ?? null, offset],
      );
      if (!copy) return rows;
      if (!rows.length) throw new NotFoundException('Exemplar não encontrado.');
      const history = await db.query(
        `select recorded_at::date as day,origin,acquired_at::text as date,
                paid_value,(paid_value*100)::float8 as paid,h.condition,
                avg_value,(avg_value*100)::float8 as value,
                a.currency as "paidCurrency",v.currency as "valueCurrency"
         from collection.acquisition_history a
         left join collection.item_condition_history h using(id,copy_id,owner_id,recorded_at)
         left join collection.item_valuations v using(id,copy_id,owner_id)
         where copy_id=$1 order by recorded_at desc limit 100`,
        [copy],
      );
      const imported = await db.query<{ history: string[] }>(
        `select coalesce(payload->'inventory'->'history','[]'::jsonb) as history
         from collection.imported_copy_payloads
         where owner_id=$1 and copy_id=$2`,
        [owner, copy],
      );
      return {
        ...rows[0],
        events: history.rows,
        history: imported.rows[0]?.history ?? [],
      };
    });
  }

  saveInventory(owner: string, acervo: string, copy: string, id: string, input: InventoryInput) {
    const { volume, total, paid, value, date, condition, source, paidCurrency, valueCurrency } = input;
    const series = input.series.trim();
    if (series ? !volume || (total && total < volume) : volume || total)
      throw new BadRequestException('Confira a série e o volume.');
    return this.database.asUser(owner, async (db) => {
      await db.query('select pg_advisory_xact_lock(hashtextextended($1,1879))', [copy.toLowerCase()]);
      const found = await db.query(
        'select 1 from collection.copies c join collection.registrations r on r.id=c.registration_id where not c.archived and c.id=$1 and coalesce(c.destination_id,r.acervo_id)=$2',
        [copy, acervo],
      );
      if (!found.rowCount) throw new NotFoundException('Exemplar não encontrado.');
      const metadata = await db.query<{ series: string; volume: number; total: number; version: number }>(
        'select series,volume,total,version from collection.copy_series_metadata where copy_id=$1 and owner_id=$2 for update',
        [copy, owner],
      );
      const currentMetadata = metadata.rows[0];
      const currentVersion = Number(currentMetadata?.version ?? 0);
      const prior = await db.query('select copy_id from collection.acquisition_history where id=$1', [id]);
      if (prior.rowCount) {
        if (prior.rows[0].copy_id !== copy.toLowerCase()) throw new ConflictException('Registro em uso.');
        return { id, metadataVersion: currentVersion };
      }
      const seriesChanged =
        (currentMetadata?.series ?? '') !== series ||
        Number(currentMetadata?.volume ?? 0) !== volume ||
        Number(currentMetadata?.total ?? 0) !== total;
      const expectedVersion = input.expectedMetadataVersion;
      // Legacy clients send the whole form without a version. They can save
      // other fields with the current series, while stale series stay protected.
      const staleSeries = expectedVersion == null
        ? currentVersion > 0 && seriesChanged
        : expectedVersion !== currentVersion;
      if (staleSeries) {
        throw new ConflictException({
          message: 'Os metadados da série mudaram em outro aparelho. Atualize o exemplar antes de salvar.',
          current: {
            series: currentMetadata?.series ?? '',
            volume: Number(currentMetadata?.volume ?? 0),
            total: Number(currentMetadata?.total ?? 0),
            version: currentVersion,
          },
        });
      }
      await db.query(
        `insert into collection.acquisition_history(id,owner_id,copy_id,series,volume,total,paid_value,origin,acquired_at,currency)
        values($1,$2,$3,$4,$5,$6,$7::numeric/100,$8,$9,
          coalesce($10,(select currency from collection.acquisition_history
            where copy_id=$3 order by recorded_at desc limit 1),'BRL'))`,
        [id, owner, copy, series, volume, total, paid, source, date || null, paidCurrency],
      );
      await db.query(
        'insert into collection.item_condition_history(id,owner_id,copy_id,condition) values($1,$2,$3,$4)',
        [id, owner, copy, condition],
      );
      await db.query(
        `insert into collection.item_valuations(id,owner_id,copy_id,avg_value,source,currency)
        values($1,$2,$3,$4::numeric/100,'manual',
          coalesce($5,(select currency from collection.item_valuations
            where copy_id=$3 and status='ok' order by queried_at desc limit 1),'BRL'))`,
        [id, owner, copy, value, valueCurrency],
      );
      let metadataVersion = currentVersion;
      if (seriesChanged) {
        const savedMetadata = await db.query<{ version: number }>(
          `insert into collection.copy_series_metadata(copy_id,owner_id,series,volume,total,version)
           values($1,$2,$3,$4,$5,1)
           on conflict(copy_id) do update set series=excluded.series,volume=excluded.volume,total=excluded.total,
             version=collection.copy_series_metadata.version+1,updated_at=now()
           returning version`,
          [copy, owner, series, volume, total],
        );
        metadataVersion = Number(savedMetadata.rows[0].version);
        await db.query(
          `insert into collection.copy_series_metadata_history(
             copy_id,owner_id,operation_id,version,previous_state,next_state
           ) values($1,$2,$3,$4,$5::jsonb,$6::jsonb)`,
          [
            copy,
            owner,
            id,
            metadataVersion,
            JSON.stringify({
              series: currentMetadata?.series ?? '',
              volume: Number(currentMetadata?.volume ?? 0),
              total: Number(currentMetadata?.total ?? 0),
              version: currentVersion,
            }),
            JSON.stringify({ series, volume, total, version: metadataVersion }),
          ],
        );
      }
      return { id, metadataVersion };
    });
  }

  revise(owner: string, acervo: string, copy: string, id: string, input: RevisionInput) {
    return this.database.asUser(owner, async db => {
      await db.query('select pg_advisory_xact_lock(hashtextextended($1,1879))', [copy.toLowerCase()]);
      const prior = await db.query(
        `select version, copy_id=$2 and device_id=$3 and version=$4 and archived=$5 and tag=$6 and position_label=$7 as matches
         from collection.copy_revisions where operation_id=$1`,
        [id,copy,input.device,input.version+1,input.archived,input.tag,input.position],
      );
      if (prior.rowCount) {
        if (!prior.rows[0].matches) throw new ConflictException('Operação já registrada com outros dados.');
        return {version:prior.rows[0].version};
      }
      const updated = await db.query(
        `update collection.copies c set archived=$3,collector_tag=$4,shelf_position=$5,copy_version=copy_version+1
          from collection.registrations r where r.id=c.registration_id and c.id=$1
          and coalesce(c.destination_id,r.acervo_id)=$2 and c.copy_version=$6
          and (not $3 or not exists(select from loans.loans where copy_id=c.id and state not in ('returned','cancelled')))`,
        [copy,acervo,input.archived,input.tag,input.position,input.version],
      );
      if (!updated.rowCount) {
        const current = await db.query(
          `select c.copy_version as version,c.archived,coalesce(c.collector_tag,'') as tag,
            coalesce(c.shelf_position,'') as position
           from collection.copies c join collection.registrations r on r.id=c.registration_id
           where c.id=$1 and coalesce(c.destination_id,r.acervo_id)=$2 and c.copy_version>$3`,
          [copy,acervo,input.version],
        );
        if (current.rowCount) {
          throw new ConflictException({message:'O exemplar mudou em outro aparelho.',current:current.rows[0]});
        }
        throw new ConflictException('O exemplar mudou ou está emprestado. Confira antes de tentar novamente.');
      }
      await db.query(
        `insert into collection.copy_revisions(owner_id,copy_id,operation_id,device_id,version,archived,tag,position_label)
         values($1,$2,$3,$4,$5,$6,$7,$8)`,
        [owner,copy,id,input.device,input.version+1,input.archived,input.tag,input.position],
      );
      return {version:input.version+1};
    });
  }

  batch(owner: string, source: string, input: BatchInput) {
    return this.database.asUser(owner, async (db) => {
      const ids = input.ids.map((id) => id.toLowerCase()).sort();
      const expected = input.expectedShelves;
      if (expected && expected.length !== input.ids.length) throw new BadRequestException('Confira as estantes de origem.');
      if (input.operationId) {
        const fingerprint = createHash('sha256').update(JSON.stringify([source, ids, input.destination, input.shelf, ...(expected ? [input.ids,expected] : [])])).digest('hex');
        const receipt = await db.query(
          'insert into collection.batch_receipts(owner_id,operation_id,source_id,fingerprint) select $1,$2,id,$4 from collection.acervos where id=$3 on conflict do nothing',
          [owner, input.operationId, source, fingerprint],
        );
        if (!receipt.rowCount) {
          const prior = await db.query('select fingerprint from collection.batch_receipts where owner_id=$1 and operation_id=$2', [owner, input.operationId]);
          if (prior.rows[0]?.fingerprint !== fingerprint) throw new ConflictException('Movimentação incompatível.');
          return { moved: ids.length };
        }
      }
      await db.query(
        'select pg_advisory_xact_lock(hashtextextended(id,1879)) from unnest($1::text[]) with ordinality as locks(id,seq) order by seq',
        [ids],
      );
      const available = await db.query(
        `select c.id from collection.copies c join collection.registrations r on r.id=c.registration_id
        join collection.acervos dest on dest.id=$3
        where not c.archived and c.id=any($1::uuid[]) and coalesce(c.destination_id,r.acervo_id)=$2
        and ($5::text[] is null or coalesce((select shelf_id::text from collection.copy_locations where copy_id=c.id),'-')=($5::text[])[array_position($6::uuid[],c.id)])
        and ($4::uuid is null or exists(select 1 from collection.shelves where id=$4 and acervo_id=$3))
        and not exists(select 1 from loans.loans where copy_id=c.id and state not in ('returned','cancelled'))`,
        [ids, source, input.destination, input.shelf,expected??null,input.ids],
      );
      if (available.rowCount !== ids.length)
        throw new ConflictException('Confira o destino, os empréstimos e a seleção. Nenhum exemplar foi movido.');
      await db.query('delete from collection.copy_locations where copy_id=any($1::uuid[])', [ids]);
      await db.query('update collection.copies set destination_id=$2 where id=any($1::uuid[])', [
        ids,
        input.destination,
      ]);
      if (input.shelf)
        await db.query('insert into collection.copy_locations(copy_id,shelf_id) select unnest($1::uuid[]),$2', [
          ids,
          input.shelf,
        ]);
      return { moved: ids.length };
    });
  }


  batchSeriesMetadata(owner: string, acervo: string, input: BatchSeriesMetadataInput) {
    const items = [...input.items].sort((a, b) => a.id.localeCompare(b.id));
    for (const item of items) {
      const series = item.series.trim();
      if (series ? item.volume < 1 || (item.total > 0 && item.total < item.volume) : item.volume !== 0 || item.total !== 0) {
        throw new BadRequestException('Confira a série e o volume.');
      }
    }
    const ids = items.map(item => item.id.toLowerCase());
    if (new Set(ids).size !== ids.length) throw new BadRequestException('A seleção contém exemplares repetidos.');
    const fingerprint = createHash('sha256').update(JSON.stringify([
      acervo, items.map(item => [item.id.toLowerCase(), item.series.trim(), item.volume, item.total, item.expectedVersion]),
    ])).digest('hex');

    return this.database.asUser(owner, async db => {
      const collection = await db.query('select 1 from collection.acervos where id=$1', [acervo]);
      if (!collection.rowCount) throw new NotFoundException('Acervo não encontrado.');
      const receipt = await db.query(
        'insert into collection.batch_receipts(owner_id,operation_id,source_id,fingerprint) select $1,$2,id,$4 from collection.acervos where id=$3 on conflict do nothing',
        [owner, input.operationId, acervo, fingerprint],
      );
      if (!receipt.rowCount) {
        const prior = await db.query(
          'select fingerprint from collection.batch_receipts where owner_id=$1 and operation_id=$2',
          [owner, input.operationId],
        );
        if (prior.rows[0]?.fingerprint !== fingerprint) throw new ConflictException('Edição de metadados incompatível.');
        return { updated: ids.length, replayed: true };
      }

      await db.query(
        'select pg_advisory_xact_lock(hashtextextended(id,1879)) from unnest($1::text[]) with ordinality as locks(id,seq) order by seq',
        [ids],
      );
      const current = await db.query(
        `select c.id,coalesce(sm.series,a.series,'') as series,
          coalesce(sm.volume,a.volume,0)::int as volume,
          coalesce(sm.total,a.total,0)::int as total,
          coalesce(sm.version,0)::int as version
         from collection.copies c
         join collection.registrations r on r.id=c.registration_id
         left join collection.copy_series_metadata sm on sm.copy_id=c.id and sm.owner_id=c.owner_id
         left join lateral (select series,volume,total from collection.acquisition_history
           where copy_id=c.id order by recorded_at desc limit 1) a on true
         where c.owner_id=$1 and not c.archived and c.id=any($2::uuid[])
           and coalesce(c.destination_id,r.acervo_id)=$3
         order by c.id for update of c`,
        [owner, ids, acervo],
      );
      const byId = new Map(current.rows.map(row => [row.id, row]));
      if (byId.size !== ids.length) throw new ConflictException('Alguns exemplares não pertencem mais a este acervo.');
      for (const item of items) {
        const row = byId.get(item.id.toLowerCase());
        if (!row || Number(row.version) !== item.expectedVersion) {
          throw new ConflictException({
            message: 'Os metadados mudaram em outro aparelho. Atualize a seleção antes de tentar novamente.',
            current: row ?? null,
          });
        }
      }

      const updated = [];
      for (const item of items) {
        const id = item.id.toLowerCase();
        const before = byId.get(id);
        const next = { series: item.series.trim(), volume: item.volume, total: item.total };
        const saved = await db.query(
          `insert into collection.copy_series_metadata(copy_id,owner_id,series,volume,total,version)
           values($1,$2,$3,$4,$5,1)
           on conflict(copy_id) do update set series=excluded.series,volume=excluded.volume,total=excluded.total,
             version=collection.copy_series_metadata.version+1,updated_at=now()
           returning version`,
          [id, owner, next.series, next.volume, next.total],
        );
        const version = Number(saved.rows[0].version);
        await db.query(
          `insert into collection.copy_series_metadata_history(
             copy_id,owner_id,operation_id,version,previous_state,next_state
           ) values($1,$2,$3,$4,$5::jsonb,$6::jsonb)`,
          [id, owner, input.operationId, version,
            JSON.stringify({ series: before.series, volume: Number(before.volume), total: Number(before.total), version: Number(before.version) }),
            JSON.stringify({ ...next, version })],
        );
        updated.push({ id, version });
      }
      return { updated: updated.length, items: updated, replayed: false };
    });
  }

  batchCondition(owner: string, acervo: string, input: BatchConditionInput) {
    return this.database.asUser(owner, async (db) => {
      const items = [...input.items].sort((a, b) => a.id.localeCompare(b.id));
      const collection = await db.query(
        'select 1 from collection.acervos where id=$1',
        [acervo],
      );
      if (!collection.rowCount) throw new NotFoundException('Acervo não encontrado.');
      const ids = items.map((item) => item.id.toLowerCase());
      if (new Set(ids).size !== ids.length) {
        throw new BadRequestException('A seleção contém exemplares repetidos.');
      }
      const fingerprint = createHash('sha256')
        .update(JSON.stringify([acervo, items.map((item) => [
          item.id.toLowerCase(),
          item.condition,
          item.expectedCondition,
        ])]))
        .digest('hex');
      const receipt = await db.query(
        'insert into collection.batch_receipts(owner_id,operation_id,source_id,fingerprint) select $1,$2,id,$4 from collection.acervos where id=$3 on conflict do nothing',
        [owner, input.operationId, acervo, fingerprint],
      );
      if (!receipt.rowCount) {
        const prior = await db.query(
          'select fingerprint from collection.batch_receipts where owner_id=$1 and operation_id=$2',
          [owner, input.operationId],
        );
        if (prior.rows[0]?.fingerprint !== fingerprint) {
          throw new ConflictException('Edição em massa incompatível.');
        }
        return { updated: ids.length };
      }

      await db.query(
        'select pg_advisory_xact_lock(hashtextextended(id,1879)) from unnest($1::text[]) with ordinality as locks(id,seq) order by seq',
        [ids],
      );
      const current = await db.query(
        `select c.id,
          coalesce(h.condition,'') as condition,
          exists(select 1 from loans.loans loan where loan.copy_id=c.id and loan.state not in ('returned','cancelled')) as loaned
         from collection.copies c
         join collection.registrations r on r.id=c.registration_id
         left join lateral (
           select condition from collection.item_condition_history
           where copy_id=c.id order by recorded_at desc limit 1
         ) h on true
         where not c.archived and c.id=any($1::uuid[]) and coalesce(c.destination_id,r.acervo_id)=$2`,
        [ids, acervo],
      );
      const byId = new Map(current.rows.map((row) => [row.id, row]));
      if (byId.size !== ids.length) {
        throw new ConflictException('Alguns exemplares não pertencem mais a este acervo.');
      }
      for (const item of items) {
        const row = byId.get(item.id.toLowerCase());
        if (!row || row.condition !== item.expectedCondition || row.loaned) {
          throw new ConflictException('A seleção mudou ou contém exemplar emprestado. Nenhuma alteração foi aplicada.');
        }
      }
      await db.query(
        `insert into collection.item_condition_history(id,owner_id,copy_id,condition)
         select gen_random_uuid(),$1,item.copy_id,item.condition
         from unnest($2::uuid[],$3::text[]) as item(copy_id,condition)`,
        [owner, items.map((item) => item.id), items.map((item) => item.condition)],
      );
      return { updated: ids.length };
    });
  }

  move(accountId: string, source: string, copy: string, destination: string) {
    return this.database.asUser(accountId, async (db) => {
      // Same transaction lock as shelf changes and loans.
      await db.query('select pg_advisory_xact_lock(hashtextextended($1, 1879))', [copy.toLowerCase()]);
      const {
        rows: [item],
      } = await db.query<{ current_id: string; loaned: boolean }>(
        `select coalesce(c.destination_id,r.acervo_id) current_id,
          exists(select 1 from loans.loans where copy_id=c.id and state not in ('returned','cancelled')) loaned
         from collection.copies c join collection.registrations r on r.id=c.registration_id
         join collection.acervos a on a.id=$2 where not c.archived and c.id=$1`,
        [copy, destination],
      );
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
        `select c.id,c.archived,c.copy_version as "copyVersion",c.collector_tag as tag,c.shelf_position as position, c.registration_id as "registrationId", c.ordinal, r.quantity, s.name as shelf, s.id as "shelfId",
                exists(select 1 from loans.loans loan where loan.copy_id=c.id and loan.state not in ('returned','cancelled')) as loaned,
                coalesce(sm.series,a.series,'') as series,
                coalesce(sm.volume,a.volume,0)::int as volume,
                coalesce(sm.total,a.total,0)::int as total,
                json_build_object('id', e.id, 'workId', w.id, 'title', w.title,
                  'category', w.category, 'label', e.label, 'publisher', e.publisher,
                  'isbn', e.isbn, 'author',e.author,'externalCover',e.external_cover,'isPrivate', w.publication='private',
                  'subtitle', w.subtitle, 'editorialFormat', e.editorial_format,
                  'editorialFormatLabel', e.editorial_format_label, 'volumeNumber', e.volume_number,
                  'originalVolumeStart', e.original_volume_start, 'originalVolumeEnd', e.original_volume_end, 'metadataSources', e.metadata_sources,
                  'metadataOrigin', e.metadata_origin) as edition
           from collection.copies c
           join collection.registrations r on r.id = c.registration_id
           join catalog.editions e on e.id = r.edition_id
           join catalog.works w on w.id = e.work_id
           left join collection.copy_locations l on l.copy_id=c.id
           left join collection.shelves s on s.id=l.shelf_id
           left join collection.copy_series_metadata sm on sm.copy_id=c.id and sm.owner_id=c.owner_id
           left join lateral (select series,volume,total from collection.acquisition_history where copy_id=c.id order by recorded_at desc limit 1) a on true
          where (not c.archived or $7::boolean) and coalesce(c.destination_id,r.acervo_id) = $1 and ($2::text is null or w.category = $2)
            and ($5::uuid is null or e.id=$5)
            and strpos(
              lower(concat_ws(' ',
                nullif(btrim(w.title), ''),
                nullif(btrim(e.author), ''),
                nullif(btrim(e.label), ''),
                nullif(btrim(e.publisher), ''),
                nullif(btrim(e.isbn), ''),
                nullif(btrim(s.name), '')
              )),
              lower(btrim($6))
            ) > 0
            and ($8::text is null or s.name = $8)
          order by
            case when $9::boolean then lower(w.title) collate "C" end desc,
            case when not $9::boolean then lower(w.title) collate "C" end asc,
            case when $9::boolean then lower(coalesce(e.label,'')) collate "C" end desc,
            case when not $9::boolean then lower(coalesce(e.label,'')) collate "C" end asc,
            case when $9::boolean then lower(coalesce(e.isbn,'')) collate "C" end desc,
            case when not $9::boolean then lower(coalesce(e.isbn,'')) collate "C" end asc,
            case when $9::boolean then c.id end desc,
            case when not $9::boolean then c.id end asc
          limit $3 offset $4`,
        [
          acervoId,
          query.category ?? null,
          PAGE_SIZE + 1,
          query.offset,
          query.editionId ?? null,
          query.q?.trim() ?? '',
          query.includeArchived === '1',
          query.shelf?.trim() || null,
          query.descending === '1',
        ],
      );
      return {
        items: rows.slice(0, PAGE_SIZE),
        nextOffset: rows.length > PAGE_SIZE ? query.offset + PAGE_SIZE : null,
      };
    });
  }
}
