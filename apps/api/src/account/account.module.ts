import { AccountContentController } from './account-content.controller.js';
import { AccountController } from './account.controller.js';
import { AccountService } from './account.service.js';
import { AuthModule } from '../auth/auth.module.js';
import { CoversModule } from '../covers/covers.module.js';
import { DatabaseModule } from '../database/database.module.js';
import { Module } from '@nestjs/common';

@Module({ imports: [DatabaseModule, AuthModule, CoversModule], controllers: [AccountController, AccountContentController], providers: [AccountService] })
export class AccountModule {}
