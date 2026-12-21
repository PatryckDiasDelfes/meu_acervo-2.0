import { CanActivate, ExecutionContext, ForbiddenException, Injectable } from '@nestjs/common';
import { Database } from '../database/database.module.js';
import { type AccountRequest } from '../auth/auth.module.js';

@Injectable()
export class AdminGuard implements CanActivate {
  constructor(private readonly database: Database) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AccountRequest>();
    const isAdmin = await this.database.asUser(request.accountId, async db => {
      const { rows: [row] } = await db.query<{ isAdmin: boolean }>(
        'select system.is_admin() as "isAdmin"',
      );
      return row?.isAdmin === true;
    });
    if (!isAdmin) throw new ForbiddenException('Acesso administrativo necessário.');
    return true;
  }
}
