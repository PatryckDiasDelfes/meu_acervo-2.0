import { Injectable, Module, OnModuleDestroy, UnauthorizedException, ServiceUnavailableException } from '@nestjs/common';
import { Pool, PoolClient } from 'pg';

@Injectable()
export class Database implements OnModuleDestroy {
  private pool?: Pool;

  async asUser<T>(accountId: string, operation: (client: PoolClient) => Promise<T>, options?: { catalogModerator?: true; socialModerator?: true; billingWebhook?: true; premiumAdmin?: true; coverCleanup?: true }): Promise<T> {
    const connectionString = process.env.DATABASE_URL;
    if (!connectionString) {
      throw new ServiceUnavailableException('Banco indisponível.');
    }

    this.pool ??= new Pool({ connectionString, connectionTimeoutMillis: 5000 });
    const client = await this.pool.connect();
    let discard = false;
    try {
      await client.query('begin');
      await client.query('set local role meu_acervo_api');
      await client.query("select set_config('meu_acervo.account_id', $1, true)", [accountId]);
      await client.query('select pg_advisory_xact_lock(hashtextextended(lower($1), 8021))', [accountId]);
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
      const result = await operation(client);
      await client.query('commit');
      return result;
    } catch (error) {
      try {
        await client.query('rollback');
      } catch {
        discard = true;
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
