import { AuthModule } from '../auth/auth.module.js';
import { DatabaseModule } from '../database/database.module.js';
import { LoansController, MascotController, ShelvesController } from './organization.controller.js';
import { Module } from '@nestjs/common';
import { Organization } from './organization.service.js';

@Module({ imports: [AuthModule, DatabaseModule], providers: [Organization],
  controllers: [ShelvesController, LoansController, MascotController] })
export class OrganizationModule {}
