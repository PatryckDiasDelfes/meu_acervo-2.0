import assert from 'node:assert/strict';
import { test } from 'node:test';
import { BadRequestException } from '@nestjs/common';
import { Social } from '../dist/social/social.service.js';

function createDatabase(query) {
  return {
    asUser: async (_owner, operation) => operation({ query }),
  };
}

test('feed seguindo considera apenas relações de seguimento da conta autenticada', async () => {
  let sql = '';
  const social = new Social(createDatabase(async statement => {
    sql = statement;
    return { rows: [] };
  }));

  await social.feed('account-a', { offset: 0, scope: 'following' });

  assert.match(sql, /left join social\.follows f on f\.followed_id=a\.owner_id and f\.owner_id=\$1/);
});

test('ownPosts consulta exclusivamente as publicações da conta e mantém cursor', async () => {
  let sql = '';
  let params = [];
  const rows = Array.from({ length: 31 }, (_, index) => ({ id: String(index) }));
  const social = new Social(createDatabase(async (statement, values) => {
    sql = statement;
    params = values;
    return { rows };
  }));

  const page = await social.ownPosts('account-a', 30);

  assert.match(sql, /left join social\.follows f on f\.followed_id=a\.owner_id and f\.owner_id=\$1/);
  assert.match(sql, /where a\.owner_id=\$1/);
  assert.deepEqual(params, ['account-a', 30]);
  assert.equal(page.items.length, 30);
  assert.equal(page.nextOffset, 60);
});

test('featuredCandidates limita a seleção aos exemplares dos acervos da conta', async () => {
  let sql = '';
  const social = new Social(createDatabase(async statement => {
    sql = statement;
    return { rows: [] };
  }));

  await social.featuredCandidates('account-a');

  assert.match(sql, /collection\.copies/);
  assert.match(sql, /\) author\s+from collection\.copies/);
  assert.doesNotMatch(sql, /\) author,\s*from collection\.copies/);
  assert.match(sql, /select a\.id from collection\.acervos a/);
});

test('replaceFeaturedWorks rejeita obras que não pertencem ao acervo antes de apagar a seleção', async () => {
  const statements = [];
  const social = new Social(createDatabase(async (statement) => {
    statements.push(statement);
    return { rows: [{ count: 0 }] };
  }));

  await assert.rejects(
    social.replaceFeaturedWorks('account-a', ['00000000-0000-4000-8000-000000000001']),
    error => error instanceof BadRequestException,
  );
  assert.equal(statements.some(statement => /delete from social\.featured_works/i.test(statement)), false);
});

test('replaceFeaturedWorks persiste no máximo quatro posições ordenadas', async () => {
  const inserts = [];
  const social = new Social(createDatabase(async (statement, params) => {
    if (/count\(distinct w\.id\)/.test(statement)) return { rows: [{ count: 2 }] };
    if (/insert into social\.featured_works/.test(statement)) inserts.push(params);
    if (/select fw\.work_id id/.test(statement)) return { rows: [] };
    return { rows: [] };
  }));

  await social.replaceFeaturedWorks('account-a', [
    '00000000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000002',
  ]);

  assert.deepEqual(inserts, [
    ['00000000-0000-4000-8000-000000000001', 0],
    ['00000000-0000-4000-8000-000000000002', 1],
  ]);
});
