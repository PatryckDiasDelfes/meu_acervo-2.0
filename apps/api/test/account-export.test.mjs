import assert from 'node:assert/strict';
import { UnauthorizedException } from '@nestjs/common';
import test from 'node:test';
import { AccountService } from '../dist/account/account.service.js';

test('coleta as capas fora da transação e verifica revogação antes de entregar o ZIP', async () => {
  const req = { accountId: '00000000-0000-0000-0000-000000000001' };
  let transactionOpen = false;
  let revoked = false;
  let calls = 0;
  const database = {
    async asUser(accountId, operation) {
      assert.equal(accountId, req.accountId);
      calls++;
      assert.equal(transactionOpen, false);
      transactionOpen = true;
      try {
        if (revoked) throw new UnauthorizedException();
        return await operation({ query: async () => ({ rows: [{ data: {} }] }) });
      } finally {
        transactionOpen = false;
      }
    },
  };
  const covers = {
    async *accountImages(accountId, signal) {
      assert.equal(accountId, req.accountId);
      assert.equal(transactionOpen, false);
      assert.equal(signal.aborted, false);
      yield { name: 'test.webp', bytes: Buffer.from('test') };
      assert.equal(transactionOpen, false);
      revoked = true;
    },
  };
  const service = new AccountService(database, covers);
  await assert.rejects(service.exportArchive(req), { status: 401 });
  assert.equal(calls, 2);
});

test('preserva a exportação e exclusão enquanto a migração de foto e resenhas está pendente', async () => {
  const req = { accountId: '00000000-0000-0000-0000-000000000001' };
  const queries = [];
  const database = {
    async asUser(_, operation) {
      return operation({
        async query(sql) {
          queries.push(sql);
          if (sql.includes('to_regclass')) return { rows: [{ photos: false, reviews: false }] };
          assert.doesNotMatch(sql, /(?:from|into) (?:system\.account_profile_photos|reading\.book_reviews)/);
          if (sql.includes('jsonb_build_object')) {
            assert.match(sql, /'profilePhoto', null/);
            assert.match(sql, /'bookReviews', '\[\]'::jsonb/);
            return { rows: [{ data: { profilePhoto: null, bookReviews: [] } }] };
          }
          return { rowCount: 0 };
        },
      });
    },
  };
  const service = new AccountService(database, {});
  assert.deepEqual((await service.export(req)).data, { profilePhoto: null, bookReviews: [] });
  assert.deepEqual(await service.erase(req, { confirmation: 'EXCLUIR' }), { deleted: true });
  assert.ok(queries.some(sql => sql.includes('system.erase_current_account()')));
});
