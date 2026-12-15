import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { PoolClient } from 'pg';
import type { Database } from '../database/database.module.js';
import { Portability } from './portability.service.js';
import type { TransferFile } from './dto/transfer-file.dto.js';

type QueryResult = {
  rows: Array<Record<string, unknown>>;
  rowCount: number;
};

function harness(mergeRows: Array<Record<string, unknown>>) {
  const calls: Array<{ sql: string; values?: unknown[] }> = [];
  const client = {
    query: async (sql: string, values?: unknown[]) => {
      calls.push({ sql, values });
      if (sql.includes('select name from collection.acervos')) {
        return { rows: [{ name: 'Meu Acervo' }], rowCount: 1 } satisfies QueryResult;
      }
      if (sql.includes('with supplied as')) {
        return { rows: mergeRows, rowCount: mergeRows.length } satisfies QueryResult;
      }
      if (sql.includes('insert into collection.imported_copy_payloads')) {
        return { rows: [], rowCount: 1 } satisfies QueryResult;
      }
      return { rows: [], rowCount: 1 } satisfies QueryResult;
    },
  };
  const database = {
    asUser: async <T>(
      owner: string,
      operation: (db: PoolClient) => Promise<T>,
    ) => {
      assert.equal(owner, 'owner-uuid');
      return operation(client as unknown as PoolClient);
    },
  } as unknown as Database;
  return { service: new Portability(database), calls };
}

const file: TransferFile = {
  version: 1,
  items: [
    {
      id: '00000000-0000-4000-8000-000000000001',
      editionId: '00000000-0000-4000-8000-000000000011',
      title: 'Livro',
      author: 'Autora',
      location: 'Estante A',
      condition: 'Muito bom',
      inventory: {
        series: 'Coleção',
        volume: 1,
        total: 3,
        paid: 2500,
        value: 3000,
        source: 'Compra',
        date: '2026-12-01',
        history: ['2026-12-01 · Compra'],
      },
    },
  ],
};

test('preview counts edition matches without collapsing physical copies', async () => {
  const { service, calls } = harness([
    {
      source: file.items[0].id,
      edition: file.items[0].editionId,
      known: true,
      existing: null,
      existingCopyId: null,
      originCopyId: null,
      possible: true,
    },
  ]);

  const result = await service.merge('owner-uuid', 'destination-uuid', file, true);

  assert.deepEqual(result, {
    newItems: 1,
    existingItems: 0,
    possibleMatches: 1,
  });
  assert.equal(
    calls.some((call) => call.sql.includes('insert into collection.copies')),
    false,
  );
});

test('merge persists origin, full payload, inventory, condition and shelf', async () => {
  const { service, calls } = harness([
    {
      source: file.items[0].id,
      edition: file.items[0].editionId,
      known: true,
      existing: null,
      existingCopyId: null,
      originCopyId: null,
      possible: true,
    },
  ]);

  const result = await service.merge('owner-uuid', 'destination-uuid', file, false);
  const sql = calls.map((call) => call.sql).join('\n');

  assert.equal(result.newItems, 1);
  assert.equal(result.possibleMatches, 1);
  assert.match(sql, /insert into collection\.imported_copy_origins/);
  assert.match(sql, /insert into collection\.imported_copy_payloads/);
  assert.match(sql, /insert into collection\.acquisition_history/);
  assert.match(sql, /insert into collection\.item_valuations/);
  assert.match(sql, /insert into collection\.item_condition_history/);
  assert.match(sql, /insert into collection\.copy_locations/);
});

test('repeating an imported origin does not create another physical copy', async () => {
  const { service, calls } = harness([
    {
      source: file.items[0].id,
      edition: file.items[0].editionId,
      known: true,
      existing: file.items[0].editionId,
      existingCopyId: '00000000-0000-4000-8000-000000000021',
      originCopyId: '00000000-0000-4000-8000-000000000021',
      possible: false,
    },
  ]);

  const result = await service.merge('owner-uuid', 'destination-uuid', file, false);

  assert.equal(result.newItems, 0);
  assert.equal(result.existingItems, 1);
  assert.equal(
    calls.some((call) => call.sql.includes('insert into collection.registrations')),
    false,
  );
  assert.equal(
    calls.some((call) => call.sql.includes('insert into collection.copies')),
    false,
  );
});
