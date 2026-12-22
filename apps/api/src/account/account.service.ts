import { BadRequestException, ConflictException, Injectable, Logger, PayloadTooLargeException, ServiceUnavailableException, StreamableFile } from '@nestjs/common';
import { Covers } from '../covers/covers.service.js';
import { Database } from '../database/database.module.js';
import { DeletionConfirmation } from './dto/deletion-confirmation.dto.js';
import { Readable } from 'node:stream';
import { ZipFile } from 'yazl';
import { createReadStream, createWriteStream } from 'node:fs';
import { finished, pipeline } from 'node:stream/promises';
import { join } from 'node:path';
import { mkdtemp, rm, stat } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { type AccountRequest } from '../auth/auth.module.js';
import { type PoolClient } from 'pg';

const maxActiveArchives = 2;
const maxArchiveCovers = 500;
const maxArchiveBytes = 128 * 1024 * 1024;
const archivePreparationMs = 45_000;

const cleanupActor = '00000000-0000-0000-0000-000000000000';

async function personalContentTables(db: PoolClient) {
  const { rows: [row] } = await db.query<{ photos: boolean; reviews: boolean }>(`
    select to_regclass('system.account_profile_photos') is not null as photos,
           to_regclass('reading.book_reviews') is not null as reviews
  `);
  return row;
}

@Injectable()
export class AccountService {
  private activeArchives = 0;
  private readonly logger = new Logger(AccountService.name);

  constructor(private readonly database: Database, private readonly covers: Covers) {}

  async erase(req: AccountRequest, input: DeletionConfirmation) {
    if (input.confirmation !== 'EXCLUIR') throw new BadRequestException('Confirme a exclusão da conta.');
    await this.database.asUser(req.accountId, async db => {
      const { rowCount } = await db.query(
        "select 1 from system.mp_subscriptions where status not in ('cancelled','failed')",
      );
      if (rowCount) throw new ConflictException('Cancele a renovação do Premium antes de excluir sua conta.');
      const { rowCount: activeLoans } = await db.query(
        "select 1 from loans.loans where owner_id=$1 and state not in ('returned','cancelled') limit 1",
        [req.accountId],
      );
      if (activeLoans) {
        throw new ConflictException('Existem empréstimos ativos. Resolva-os antes de excluir a conta.');
      }
      const content = await personalContentTables(db);
      if (content.photos) {
        await db.query('delete from system.account_profile_photos where owner_id=$1', [req.accountId]);
      }
      if (content.reviews) {
        await db.query('delete from reading.book_reviews where owner_id=$1', [req.accountId]);
      }
      await db.query('select system.erase_current_account()');
      await db.query('insert into system.account_cover_cleanup(owner_id) values ($1)', [req.accountId]);
    }, { serialize: true });
    await this.cleanCovers(req.accountId);
    return { deleted: true };
  }

  private async cleanCovers(owner: string): Promise<boolean> {
    try {
      await this.database.asUser(cleanupActor, async db => {
        const { rowCount } = await db.query(
          'select owner_id from system.account_cover_cleanup where owner_id=$1',
          [owner],
        );
        if (!rowCount) return;
        await this.covers.eraseAccount(owner);
        await db.query('delete from system.account_cover_cleanup where owner_id=$1', [owner]);
      }, { coverCleanup: true });
      return true;
    } catch {
      this.logger.warn('Limpeza de capas pendente após exclusão de conta.');
      return false;
    }
  }

  async retryCoverCleanup() {
    const { rows } = await this.database.asUser(cleanupActor, db => db.query<{ owner_id: string }>(
      'select owner_id from system.account_cover_cleanup order by queued_at, owner_id limit 100',
    ), { coverCleanup: true });
    let pending = 0;
    for (const { owner_id } of rows) {
      if (!await this.cleanCovers(owner_id)) pending++;
    }
    return { checked: rows.length, pending };
  }

  export(req: AccountRequest) {
    return this.database.asUser(req.accountId, db => this.exportData(db, req));
  }

  async exportArchive(req: AccountRequest, clientSignal?: AbortSignal) {
    if (this.activeArchives >= maxActiveArchives) {
      throw new ServiceUnavailableException('Há exportações em andamento. Tente novamente em instantes.');
    }
    this.activeArchives++;
    let directory: string | undefined;
    const cleanup = async () => {
      try {
        if (directory) await rm(directory, { recursive: true, force: true });
      } finally {
        this.activeArchives--;
      }
    };

    const timeout = AbortSignal.timeout(archivePreparationMs);
    const signal = clientSignal ? AbortSignal.any([clientSignal, timeout]) : timeout;
    try {
      const data = await this.export(req);
      const json = Buffer.from(JSON.stringify({ ...data, email: req.email }, null, 2));
      let bytesUsed = json.length;
      const tooLarge = () => new PayloadTooLargeException('A exportação ZIP excedeu o limite. Os dados da conta continuam disponíveis no formato JSON.');
      if (bytesUsed > maxArchiveBytes) throw tooLarge();
      signal.throwIfAborted();
      directory = await mkdtemp(join(tmpdir(), 'meu-acervo-export-'));
      const file = join(directory, 'export.zip');
      const archive = new ZipFile();
      const destination = createWriteStream(file, { mode: 0o600 });
      const completion = pipeline(archive.outputStream, destination, { signal });
      void completion.catch(() => undefined);
      try {
        archive.addBuffer(json, 'dados-da-conta.json');
        let count = 0;
        for await (const { name, bytes } of this.covers.accountImages(req.accountId, signal)) {
          bytesUsed += bytes.length;
          if (++count > maxArchiveCovers || bytesUsed > maxArchiveBytes) throw tooLarge();
          const cover = Readable.from([bytes]);
          archive.addReadStream(cover, `capas/${name}`, { compress: false });
          await Promise.race([finished(cover, { cleanup: true }), completion]);
        }
        archive.end();
        await completion;
      } catch (error) {
        destination.destroy();
        await completion.catch(() => undefined);
        throw error;
      }

      const { size } = await stat(file);
      // Recheck revocation under the account lock before handing off the
      // archive. Storage I/O must not hold a PostgreSQL connection.
      await this.database.asUser(req.accountId, async () => signal.throwIfAborted());
      const stream = createReadStream(file, { signal: clientSignal });
      stream.once('close', () => void cleanup().catch(() => undefined));
      return new StreamableFile(stream, {
        type: 'application/zip', length: size, disposition: 'attachment; filename="meu-acervo-dados-da-conta.zip"',
      });
    } catch (error) {
      await cleanup().catch(() => undefined);
      if (timeout.aborted) {
        throw new ServiceUnavailableException('A exportação demorou demais. Tente novamente em instantes.');
      }
      throw error;
    }
  }

  private async exportData(db: PoolClient, req: AccountRequest) {
    const content = await personalContentTables(db);
    // Vercel and Supabase deploy independently. Existing data remains exportable
    // while an older database schema waits for the account-content migration.
    const photo = content.photos
      ? "(select nullif(value, '') from system.account_profile_photos where owner_id=$1)"
      : 'null';
    const reviews = content.reviews
      ? `(select coalesce(jsonb_agg(jsonb_build_object('editionId', edition_id, 'text', value) order by edition_id), '[]')
          from reading.book_reviews where owner_id=$1 and value<>'')`
      : "'[]'::jsonb";
    const { rows: [row] } = await db.query(`
      select jsonb_build_object(
        'acervos', (select coalesce(jsonb_agg(a), '[]') from collection.acervos a),
        'registrations', (select coalesce(jsonb_agg(r), '[]') from collection.registrations r),
        'copies', (select coalesce(jsonb_agg(c), '[]') from collection.copies c),
        'copyRevisions', (select coalesce(jsonb_agg(v order by v.recorded_at), '[]') from collection.copy_revisions v where v.owner_id=$1),
        'shelves', (select coalesce(jsonb_agg(s), '[]') from collection.shelves s),
        'locations', (select coalesce(jsonb_agg(l), '[]') from collection.copy_locations l),
        'chapterMarks', (select coalesce(jsonb_agg(m), '[]') from reading.chapter_marks m),
        'manualPages', (select coalesce(jsonb_agg(p), '[]') from reading.manual_pages p),
        'readingNotes', (select coalesce(jsonb_agg(n), '[]') from reading.reading_notes n where n.owner_id=$1),
        'profilePhoto', ${photo},
        'bookReviews', ${reviews},
        'privacySettings', (select to_jsonb(p) - 'owner_id' from system.user_privacy_settings p where p.owner_id=$1),
        'interests', (select coalesce(jsonb_agg(i.genre order by i.genre), '[]') from system.user_interests i where i.owner_id=$1),
        'itemValuations', (select coalesce(jsonb_agg(v), '[]') from collection.item_valuations v where v.owner_id=$1),
        'conditionHistory', (select coalesce(jsonb_agg(h), '[]') from collection.item_condition_history h where h.owner_id=$1),
        'acquisitionHistory', (select coalesce(jsonb_agg(h), '[]') from collection.acquisition_history h where h.owner_id=$1),
        'loanDisputes', (select coalesce(jsonb_agg(to_jsonb(d) - 'resolved_by'), '[]') from loans.loan_disputes d where d.raised_by=$1),
        'loanReceipts', (select coalesce(jsonb_agg(r), '[]') from loans.loan_receipts r where r.owner_id=$1),
        'goals', (select coalesce(jsonb_agg(g), '[]') from reading.goals g),
        'mascot', (select to_jsonb(m) from gamification.account_mascots m),
        'profile', (select to_jsonb(p) - 'owner_id' from social.preferences p),
        'posts', (select coalesce(jsonb_agg(to_jsonb(a) - 'owner_id'), '[]')
          from social.activities a where a.owner_id=$1),
        'comments', (select coalesce(jsonb_agg(to_jsonb(c) - 'owner_id'), '[]')
          from social.comments c where c.owner_id=$1),
        'likes', (select coalesce(jsonb_agg(l.activity_id), '[]')
          from social.likes l where l.owner_id=$1),
        'rereads', (select coalesce(jsonb_agg(r), '[]') from reading.rereads r),
        'loans', (select coalesce(jsonb_agg(jsonb_build_object(
            'id', l.id, 'role', case when l.owner_id=$1 then 'lender' else 'borrower' end,
            'copyId', case when l.owner_id=$1 then l.copy_id end,
            'title', l.title, 'edition', l.edition, 'state', l.state,
            'dueAt', l.due_at, 'changedAt', l.changed_at
          ) order by l.changed_at desc,l.id), '[]') from loans.loans l
          where $1 in (l.owner_id,l.borrower_id))
      ) as data`, [req.accountId]);
    return { version: 1, accountId: req.accountId, data: row.data };
  }
}
