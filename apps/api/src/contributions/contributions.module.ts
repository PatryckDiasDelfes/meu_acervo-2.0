import { AuthModule } from '../auth/auth.module.js';
import { Contributions } from './contributions.service.js';
import { ContributionsController } from './contributions.controller.js';
import { DatabaseModule } from '../database/database.module.js';
import { CatalogModule } from '../catalog/catalog.module.js';
import { Module } from '@nestjs/common';

@Module({ imports: [AuthModule, DatabaseModule, CatalogModule], providers: [Contributions], controllers: [ContributionsController] })
export class ContributionsModule {}
