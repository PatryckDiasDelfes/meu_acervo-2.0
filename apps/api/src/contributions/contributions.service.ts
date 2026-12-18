import { BadRequestException, ConflictException, Injectable, NotFoundException, ServiceUnavailableException } from '@nestjs/common';
import { IsbnLookupService } from '../catalog/isbn-lookup.service.js';
import { normalizeIsbn } from '../catalog/isbn.js';
import { Correction } from './dto/correction.dto.js';
import { CorrectionInput } from './dto/correction-input.dto.js';
import { Database } from '../database/database.module.js';
import { Edition } from '../catalog/dto/edition.dto.js';
import { EditorialFields } from './dto/editorial-fields.dto.js';
import { ManualEdition } from './dto/manual-edition.dto.js';
import { Review } from './dto/review.dto.js';
import { Submission } from './dto/submission.dto.js';
import { type PoolClient } from 'pg';

const editorialFields = "jsonb_build_object('title',w.title,'category',w.category,'label',e.label,'publisher',e.publisher,'isbn',e.isbn)";
const correctionFields = 'id,edition_id "editionId",previous,proposed,status';
const editionsView = `e.id,w.id "workId",w.title,w.subtitle,w.category,e.label,e.publisher,e.isbn,e.author,
  e.external_cover "externalCover",e.editorial_format "editorialFormat",
  e.editorial_format_label "editorialFormatLabel",e.volume_number "volumeNumber",
  e.original_volume_start "originalVolumeStart",e.original_volume_end "originalVolumeEnd", e.metadata_sources "metadataSources",
  e.metadata_origin "metadataOrigin", w.publication='private' "isPrivate"`;

@Injectable()
export class Contributions {
  constructor(
    private readonly database: Database,
    private readonly isbnLookup: IsbnLookupService,
  ) {}

  async create(owner: string, work: string, input: ManualEdition): Promise<Edition> {
    const normalizedIsbn = normalizeIsbn(input.isbn ?? '');
    let metadataSources: string[] = [];
    if (normalizedIsbn) {
      try {
        metadataSources = (await this.isbnLookup.lookup(normalizedIsbn, owner)).metadataSources ?? [];
      } catch (error) {
        if (!(error instanceof NotFoundException) && !(error instanceof ServiceUnavailableException)) {
          throw error;
        }
      }
    }
    metadataSources = [...new Set(metadataSources)].sort();
    const metadataOrigin = metadataSources.length > 0 ? 'external' : 'manual';
    return this.database.asUser(owner, async (db) => {
      if ((input.originalVolumeStart == null) !== (input.originalVolumeEnd == null) ||
          (input.originalVolumeStart != null && input.originalVolumeEnd! < input.originalVolumeStart)) {
        throw new BadRequestException('A abrangência original precisa informar início e fim em ordem válida.');
      }
      if (input.editorialFormat === 'other' && !input.editorialFormatLabel?.trim()) {
        throw new BadRequestException('Descreva o formato editorial personalizado.');
      }
      const id = input.editionId.toLowerCase();
      const publisher = input.publisher || null;
      const isbn = input.isbn || null;
      const subtitle = input.subtitle || null;
      await db.query(`insert into catalog.works(id,title,subtitle,category,owner_id,publication)
         values($1,$2,$3,$4,$5,'private') on conflict do nothing`,
        [work,input.title,subtitle,input.category,owner]);
      const found = await db.query(
        'select 1 from catalog.works where id=$1 and owner_id=$2 and title=$3 and subtitle is not distinct from $4 and category=$5',
        [work,owner,input.title,subtitle,input.category]);
      if (!found.rowCount) throw new ConflictException('Já existe outro cadastro com este identificador.');
      const select = `select ${editionsView} from catalog.editions e
        join catalog.works w on w.id=e.work_id where e.id=$1 and w.id=$2`;
      let { rows: [edition] } = await db.query<Edition>(select,[id,work]);
      if (!edition) {
        await db.query(`insert into catalog.editions(
          id,work_id,label,publisher,isbn,author,external_cover,editorial_format,
          editorial_format_label,volume_number,original_volume_start,original_volume_end,
          metadata_sources,metadata_origin
        ) values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14) on conflict do nothing`, [
          id,work,input.label,publisher,isbn,input.author?.trim()||null,input.externalCover??false,
          input.editorialFormat ?? null,input.editorialFormatLabel?.trim() || null,
          input.volumeNumber?.trim() || null,input.originalVolumeStart ?? null,input.originalVolumeEnd ?? null,
          metadataSources,metadataOrigin,
        ]);
        ({ rows: [edition] } = await db.query<Edition>(select,[id,work]));
      }
      if (!edition ||
          edition.label !== input.label ||
          edition.publisher !== publisher ||
          edition.isbn !== isbn ||
          edition.author !== (input.author?.trim() || null) ||
          edition.externalCover !== (input.externalCover ?? false) ||
          (edition.editorialFormat ?? undefined) !== (input.editorialFormat ?? undefined) ||
          edition.editorialFormatLabel !== (input.editorialFormatLabel?.trim() || null) ||
          edition.volumeNumber !== (input.volumeNumber?.trim() || null) ||
          edition.originalVolumeStart !== (input.originalVolumeStart ?? null) ||
          edition.originalVolumeEnd !== (input.originalVolumeEnd ?? null) ||
          edition.metadataOrigin !== metadataOrigin ||
          JSON.stringify([...(edition.metadataSources ?? [])].sort()) !== JSON.stringify(metadataSources)) {
        throw new ConflictException('Já existe outra edição com este identificador.');
      }
      return edition;
    });
  }

  private async list(db: PoolClient, queue: boolean): Promise<Submission[]> {
    const { rows } = await db.query<Submission>(
      `select r.work_id "workId",w.title,w.category,r.status,
              json_agg(json_build_object('id',e.id,'workId',w.id,'title',w.title,'subtitle',w.subtitle,
                'category',w.category,'label',e.label,'publisher',e.publisher,'isbn',e.isbn,
                'editorialFormat',e.editorial_format,'volumeNumber',e.volume_number,
                'originalVolumeStart',e.original_volume_start,'originalVolumeEnd',e.original_volume_end,
                'isPrivate',w.publication='private') order by e.label,e.id) editions
         from catalog.publication_requests r join catalog.works w on w.id=r.work_id
         join catalog.editions e on e.work_id=w.id
        where ($1::boolean and r.status='pending') or
              (not $1::boolean and r.owner_id=nullif(current_setting('meu_acervo.account_id',true),'')::uuid)
        group by r.work_id,w.id order by r.submitted_at desc,r.work_id`, [queue]);
    return rows;
  }

  submissions(owner: string, queue: boolean): Promise<Submission[]> {
    return this.database.asUser(owner, (db) => this.list(db, queue), queue ? { catalogModerator: true } : undefined);
  }

  submit(owner: string, work: string) {
    return this.database.asUser(owner, async (db) => {
      const { rows: [candidate] } = await db.query<{ publication: string }>(
        'select publication from catalog.works where id=$1 and owner_id=$2', [work, owner]);
      if (!candidate) throw new NotFoundException('Cadastro próprio não encontrado.');
      if (candidate.publication === 'private') {
        await db.query('insert into catalog.publication_requests(work_id) values($1) on conflict do nothing',[work]);
      }
      const { rows: [request] } = await db.query<{ status: string }>(
        'select status from catalog.publication_requests where work_id=$1',[work]);
      if (!request) throw new NotFoundException('Solicitação não encontrada.');
      return request;
    });
  }

  corrections(owner: string, queue: boolean): Promise<Correction[]> {
    return this.database.asUser(owner, async (db) => (await db.query<Correction>(
      `select ${correctionFields} from catalog.correction_requests
       where ($1::boolean and status='pending') or (not $1::boolean and owner_id=$2)
       order by submitted_at desc,id`, [queue,owner],
    )).rows, queue ? { catalogModerator: true } : undefined);
  }

  proposeCorrection(owner: string, id: string, input: CorrectionInput): Promise<Correction> {
    return this.database.asUser(owner, async (db) => {
      const proposal = { title: input.title, category: input.category, label: input.label,
        publisher: input.publisher || null, isbn: input.isbn || null };
      const { rows: [edition] } = await db.query<{ previous: EditorialFields; changed: boolean }>(
        `select ${editorialFields} previous, ${editorialFields} <> $2::jsonb changed
         from catalog.editions e join catalog.works w on w.id=e.work_id
         where e.id=$1 and w.publication='published'`, [input.editionId,proposal]);
      if (!edition) throw new NotFoundException('Edição publicada não encontrada.');
      if (edition.changed) {
        await db.query(`insert into catalog.correction_requests(id,edition_id,previous,proposed)
          values($1,$2,$3,$4) on conflict do nothing`, [id,input.editionId,edition.previous,proposal]);
      }
      const { rows: [stored] } = await db.query<Correction>(
        `select ${correctionFields} from catalog.correction_requests
         where id=$1 and edition_id=$2 and proposed=$3::jsonb`, [id,input.editionId,proposal]);
      if (stored) return stored;
      if (!edition.changed) throw new BadRequestException('Altere ao menos um dado da edição.');
      throw new ConflictException('Identificador de sugestão em uso.');
    });
  }

  reviewCorrection(reviewer: string, id: string, input: Review): Promise<Correction> {
    return this.database.asUser(reviewer, async (db) => {
      const { rows: [base] } = await db.query<{ workId: string }>(
        `select e.work_id "workId" from catalog.correction_requests r
         join catalog.editions e on e.id=r.edition_id where r.id=$1`, [id]);
      if (!base) throw new NotFoundException('Sugestão não encontrada.');
      await db.query('select pg_advisory_xact_lock(hashtextextended($1,5841))', [base.workId]);
      const { rows: [request] } = await db.query<Correction>(
        `select ${correctionFields} from catalog.correction_requests where id=$1`, [id]);
      if (request.status === input.status) return request;
      if (request.status !== 'pending') throw new ConflictException('A sugestão já foi analisada.');
      if (input.status === 'approved') {
        const unchanged = await db.query(
          `select 1 from catalog.editions e join catalog.works w on w.id=e.work_id
           where e.id=$1 and w.publication='published' and ${editorialFields}=$2::jsonb
           for update of w,e`, [request.editionId,request.previous]);
        if (!unchanged.rowCount) throw new ConflictException('Os dados mudaram após o envio. Solicite uma sugestão atualizada.');
        const fields = request.proposed;
        await db.query('update catalog.works set title=$2,category=$3 where id=$1',
          [base.workId,fields.title,fields.category]);
        await db.query('update catalog.editions set label=$2,publisher=$3,isbn=$4 where id=$1',
          [request.editionId,fields.label,fields.publisher,fields.isbn]);
      }
      const { rows: [result] } = await db.query<Correction>(
        `update catalog.correction_requests set status=$2,reviewed_at=now(),reviewer_id=$3
         where id=$1 returning ${correctionFields}`, [id,input.status,reviewer]);
      return result;
    }, { catalogModerator: true });
  }

  review(reviewer: string, work: string, input: Review) {
    return this.database.asUser(reviewer, async (db) => {
      const updated = await db.query(
        `update catalog.publication_requests set status=$2, reviewed_at=now(), reviewer_id=$3
          where work_id=$1 and status='pending'`, [work, input.status, reviewer]);
      if (!updated.rowCount) {
        const { rows: [existing] } = await db.query<{ status: string }>(
          'select status from catalog.publication_requests where work_id=$1',[work]);
        if (existing?.status === input.status) return { status: input.status };
        if (existing) throw new ConflictException('A solicitação já foi analisada.');
        throw new NotFoundException('Solicitação não encontrada.');
      }
      if (input.status === 'approved') {
        const publication = await db.query("update catalog.works set publication='published' where id=$1",[work]);
        if (!publication.rowCount) throw new ConflictException('O título já mudou de estado.');
      }
      return { status: input.status };
    }, { catalogModerator: true });
  }
}
