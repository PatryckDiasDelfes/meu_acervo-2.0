import { CatalogCoversController } from './catalog-covers.controller.js';
import { AuthModule } from '../auth/auth.module.js';
import { CoverSettingsController, CopyCoversController, CoversController } from './covers.controller.js';
import { Covers } from './covers.service.js';
import { DatabaseModule } from '../database/database.module.js';
import { Module } from '@nestjs/common';

@Module({imports:[AuthModule,DatabaseModule],providers:[Covers],controllers:[CoversController,CoverSettingsController,CatalogCoversController,CopyCoversController],exports:[Covers]})
export class CoversModule {}
