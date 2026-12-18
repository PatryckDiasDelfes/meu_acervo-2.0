import { Controller, Get, Header, Module } from '@nestjs/common';
import { ApiOkResponse, ApiServiceUnavailableResponse, ApiTags } from '@nestjs/swagger';

import { CatalogModule } from './catalog/catalog.module.js';
import { CollectionModule } from './collection/collection.module.js';
import { ReadingModule } from './reading/reading.module.js';
import { OrganizationModule } from './organization/organization.module.js';
import { PortabilityModule } from './portability/portability.module.js';
import { ContributionsModule } from './contributions/contributions.module.js';
import { SocialModule } from './social/social.module.js';
import { CoversModule } from './covers/covers.module.js';
import { BillingModule } from './billing/billing.module.js';
import { AccountModule } from './account/account.module.js';
import { AdminModule } from './admin/admin.module.js';

import { Database, DatabaseModule } from './database/database.module.js';

@ApiTags('Operação')
@Controller('health')
class HealthController {
  constructor(private readonly db: Database) {}

  @Get()
  @ApiOkResponse({
    description: 'O processo da API está respondendo.',
    schema: {
      type: 'object',
      required: ['status'],
      properties: { status: { type: 'string', enum: ['ok'] } },
    },
  })
  check(): { status: 'ok' } {
    return { status: 'ok' };
  }

  @Get('ready')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({
    description: 'A API consegue acessar o banco com o papel da aplicação.',
    schema: {
      type: 'object',
      required: ['status'],
      properties: { status: { type: 'string', enum: ['ok'] } },
    },
  })
  @ApiServiceUnavailableResponse({ description: 'Banco indisponível ou configuração incompleta.' })
  async ready(): Promise<{ status: 'ok' }> {
    await this.db.checkReadiness();
    return { status: 'ok' };
  }
}

@Module({ imports: [DatabaseModule, CatalogModule, CollectionModule, ReadingModule, OrganizationModule, PortabilityModule, ContributionsModule, SocialModule, CoversModule, BillingModule, AccountModule, AdminModule], controllers: [HealthController] })
export class AppModule {}
