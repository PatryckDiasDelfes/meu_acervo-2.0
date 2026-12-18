import { AuthModule } from '../auth/auth.module.js';
import { CatalogController } from './catalog.controller.js';
import { IsbnLookupService } from './isbn-lookup.service.js';
import { CatalogService } from './catalog.service.js';
import { DatabaseModule } from '../database/database.module.js';
import { Module } from '@nestjs/common';

@Module({ imports: [AuthModule, DatabaseModule], controllers: [CatalogController], providers: [CatalogService, IsbnLookupService], exports: [IsbnLookupService] })
export class CatalogModule {}
