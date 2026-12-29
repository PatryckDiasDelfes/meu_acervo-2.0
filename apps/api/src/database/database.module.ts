import { Injectable, Logger, Module, OnModuleDestroy, UnauthorizedException, ServiceUnavailableException } from '@nestjs/common';
import { Pool, PoolClient, type PoolConfig } from 'pg';

export function accountAdvisoryLockSql(serialize = false): string {
  return serialize
    ? 'select pg_advisory_xact_lock(hashtextextended(lower($1), 8021))'
    : 'select pg_advisory_xact_lock_shared(hashtextextended(lower($1), 8021))';
}

export function databasePoolConfig(connectionString: string, certificate?: string): PoolConfig {
  const ca = certificate?.replace(/\\n/g, '\n').trim();
  if (!ca) return { connectionString, connectionTimeoutMillis: 5000 };

  const url = new URL(connectionString);
  // The driver replaces the explicit SSL object when the URI supplies SSL options.
  for (const parameter of ['ssl', 'sslmode', 'sslrootcert', 'sslcert', 'sslkey', 'sslnegotiation']) {
    url.searchParams.delete(parameter);
  }
  return {
    connectionString: url.toString(),
    connectionTimeoutMillis: 5000,
    ssl: { ca, rejectUnauthorized: true },
  };
}

@Injectable()
export class Database implements OnModuleDestroy {
  private readonly logger = new Logger(Database.name);
  private pool?: Pool;

  private unavailable(phase: string, error?: unknown) {
    const candidate = (error as { code?: unknown } | undefined)?.code;
    const code = typeof candidate === 'string' && /^[A-Z0-9_]{1,32}$/.test(candidate)
      ? candidate : 'unknown';
    this.logger.error(`Database unavailable (${phase}, ${code})`);
    return new ServiceUnavailableException({
      code: 'database_unavailable',
      message: 'Banco indisponível.',
    });
  }

  async checkReadiness(): Promise<void> {
    try {
      await this.asUser('00000000-0000-0000-0000-000000000000', async client => {
        await client.query("set local statement_timeout = '3s'");
        const { rows: [row] } = await client.query(`
          select
            has_table_privilege('catalog.editions', 'SELECT') and
            has_table_privilege('collection.acervos', 'SELECT') and
            has_table_privilege('collection.acervos', 'INSERT') and
            has_table_privilege('reading.manual_pages', 'SELECT') and
            has_table_privilege('loans.loans', 'SELECT') and
            has_table_privilege('social.activities', 'SELECT') and
            has_column_privilege('collection.copies','destination_id','UPDATE') and
            has_column_privilege('collection.shelves','name','UPDATE') and
            has_table_privilege('collection.shelves','DELETE') and
            has_column_privilege('catalog.editions','author','SELECT') and
            has_column_privilege('catalog.editions','editorial_format','SELECT') and
            has_column_privilege('catalog.editions','volume_number','SELECT') and
            has_column_privilege('catalog.editions','metadata_sources','SELECT') and
            has_column_privilege('catalog.editions','metadata_sources','INSERT') and
            has_column_privilege('catalog.editions','metadata_origin','SELECT') and
            has_column_privilege('catalog.editions','metadata_origin','INSERT') and
            has_function_privilege('system.is_admin()','EXECUTE') and
            has_function_privilege('system.is_admin_owner()','EXECUTE') and
            has_function_privilege('system.admin_catalog_overview()','EXECUTE') and
            has_function_privilege('system.admin_catalog_source_metrics()','EXECUTE') and
            has_function_privilege('system.record_catalog_source_result(text,text,integer)','EXECUTE') and
            has_function_privilege('system.admin_list_accounts()','EXECUTE') and
            has_function_privilege('system.admin_set_account_role(text,text)','EXECUTE') and
            has_column_privilege('catalog.works','subtitle','SELECT') and
            has_column_privilege('collection.acquisition_history','series','SELECT') and
            has_table_privilege('collection.copy_revisions','INSERT') and
            has_table_privilege('collection.copy_series_metadata','SELECT') and
            has_table_privilege('collection.copy_series_metadata','INSERT') and
            has_column_privilege('collection.copy_series_metadata','series','UPDATE') and
            has_column_privilege('collection.copy_series_metadata','volume','UPDATE') and
            has_column_privilege('collection.copy_series_metadata','total','UPDATE') and
            has_column_privilege('collection.copy_series_metadata','version','UPDATE') and
            has_column_privilege('collection.copy_series_metadata','updated_at','UPDATE') and
            has_table_privilege('collection.copy_series_metadata_history','SELECT') and
            has_table_privilege('collection.copy_series_metadata_history','INSERT') and
            has_table_privilege('collection.batch_receipts','INSERT') and
            has_table_privilege('collection.batch_receipts','SELECT') and
            has_table_privilege('collection.imported_copy_payloads','SELECT') and
            has_table_privilege('collection.imported_copy_payloads','INSERT') and
            has_table_privilege('system.account_cover_cleanup', 'SELECT') and
            has_table_privilege('social.featured_works', 'SELECT') and
            has_table_privilege('social.featured_works', 'INSERT') and
            has_table_privilege('social.featured_works', 'DELETE') as ready
        `);
        if (!row.ready) throw Object.assign(new Error('Missing grants'), { code: '42501' });
      });
    } catch (error) {
      if (error instanceof ServiceUnavailableException) throw error;
      throw this.unavailable('readiness', error);
    }
  }

  async asUser<T>(accountId: string, operation: (client: PoolClient) => Promise<T>, options?: { serialize?: true; catalogModerator?: true; socialModerator?: true; billingWebhook?: true; premiumAdmin?: true; coverCleanup?: true }): Promise<T> {
    let client: PoolClient;
    let phase = 'connect';
    try {
      if (!this.pool) {
        const connectionString = process.env.DATABASE_URL;
        if (!connectionString) {
          throw Object.assign(new Error('Missing configuration'), { code: 'MISSING_DATABASE_URL' });
        }
        this.pool = new Pool(databasePoolConfig(connectionString, process.env.DATABASE_SSL_CA));
        this.pool.on('error', error => { this.unavailable('idle', error); });
      }
      client = await this.pool.connect();
    } catch (error) {
      throw this.unavailable(phase, error);
    }
    let discard = false;
    try {
      phase = 'begin';
      await client.query('begin');
      phase = 'role';
      await client.query('set local role meu_acervo_api');
      phase = 'account';
      await client.query("select set_config('meu_acervo.account_id', $1, true)", [accountId]);
      await client.query(accountAdvisoryLockSql(options?.serialize === true), [accountId]);
      if ((await client.query('select system.current_account_revoked() revoked')).rows[0].revoked) {
        throw new UnauthorizedException('Esta conta foi excluída.');
      }
      if (options?.premiumAdmin) {
        await client.query("select set_config('meu_acervo.premium_admin', 'yes', true)");
      }
      if (options?.catalogModerator) {
        await client.query("select set_config('meu_acervo.catalog_moderator', 'yes', true)");
      }
      if (options?.socialModerator) {
        await client.query("select set_config('meu_acervo.social_moderator', 'yes', true)");
      }
      if (options?.billingWebhook) {
        await client.query("select set_config('meu_acervo.billing_webhook', 'yes', true)");
      }
      if (options?.coverCleanup) {
        await client.query("select set_config('meu_acervo.cover_cleanup', 'yes', true)");
      }
      phase = 'operation';
      const result = await operation(client);
      await client.query('commit');
      return result;
    } catch (error) {
      try {
        await client.query('rollback');
      } catch {
        discard = true;
      }
      if (phase !== 'operation' && !(error instanceof UnauthorizedException)) {
        throw this.unavailable(phase, error);
      }
      throw error;
    } finally {
      client.release(discard);
    }
  }

  async onModuleDestroy(): Promise<void> {
    await this.pool?.end();
  }
}

@Module({ providers: [Database], exports: [Database] })
export class DatabaseModule {}
