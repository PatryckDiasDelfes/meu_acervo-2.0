import { Injectable } from '@nestjs/common';
import { Database } from '../database/database.module.js';
import { type AccountRequest } from '../auth/auth.module.js';

@Injectable()
export class AdminService {
  constructor(private readonly database: Database) {}

  access(request: AccountRequest) {
    return this.database.asUser(request.accountId, async db => {
      const { rows: [row] } = await db.query<{ isAdmin: boolean }>(
        'select system.is_admin() as "isAdmin"',
      );
      return { isAdmin: row?.isAdmin === true };
    });
  }

  catalogHealth(request: AccountRequest) {
    return this.database.asUser(request.accountId, async db => {
      const { rows: [row] } = await db.query<{ overview: Record<string, number> }>(
        'select system.admin_catalog_overview() as overview',
      );
      return row.overview;
    });
  }

  accounts(request: AccountRequest) {
    return this.database.asUser(request.accountId, async db => {
      const { rows: [row] } = await db.query<{ accounts: unknown }>(
        'select system.admin_list_accounts() as accounts',
      );
      return row.accounts;
    });
  }

  setAccountRole(request: AccountRequest, email: string, role: 'user' | 'admin') {
    return this.database.asUser(request.accountId, async db => {
      const { rows: [row] } = await db.query<{ account: unknown }>(
        'select system.admin_set_account_role($1, $2) as account',
        [email, role],
      );
      return row.account;
    });
  }
}
