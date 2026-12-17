import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { MODULE_METADATA } from '@nestjs/common/constants.js';
import { PortabilityModule } from './portability.module.js';
import type { PoolClient } from 'pg';
import type { Database } from '../database/database.module.js';
import { Portability } from './portability.service.js';
import type { TransferFile } from './dto/transfer-file.dto.js';

test('PortabilityModule registra os controllers e serviços', () => {
  const controllers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.CONTROLLERS, PortabilityModule);
  assert.deepEqual(controllers.map(controller => controller.name), ['PortabilityController']);
  const providers: Array<{ name: string }> = Reflect.getMetadata(MODULE_METADATA.PROVIDERS, PortabilityModule);
  assert.deepEqual(providers.map(provider => provider.name).sort(), ['Portability']);
});

type QueryResult = {
  rows: Array<Record<string, unknown>>;
  rowCount: number;
};

function portabilityHarness(mergeRows: Array<Record<string, unknown>>) {
  const calls: Array<{ sql: string; values?: unknown[] }> = [];
  const client = {
    query: async (sql: string, values?: unknown[]) => {
      calls.push({ sql, values });
      if (sql.includes('select name from collection.acervos')) {
        return {
          rows: [{ name: 'Meu Acervo' }],
          rowCount: 1,
        } satisfies QueryResult;
      }
      if (sql.includes('with supplied as')) {
        return {
          rows: mergeRows,
          rowCount: mergeRows.length,
        } satisfies QueryResult;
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

const transferFile: TransferFile = {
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

test('prévia identifica correspondências sem fundir exemplares físicos', async () => {
  const { service, calls } = portabilityHarness([
    {
      source: transferFile.items[0].id,
      edition: transferFile.items[0].editionId,
      known: true,
      existing: null,
      existingCopyId: null,
      originCopyId: null,
      matches: [{
        copyId: '00000000-0000-4000-8000-000000000021',
        title: 'Livro já existente',
        editionId: transferFile.items[0].editionId,
        isbn: null,
        acervoId: '00000000-0000-4000-8000-000000000031',
      }],
    },
  ]);

  const result = await service.merge(
    'owner-uuid',
    'destination-uuid',
    transferFile,
    true,
  );

  assert.deepEqual(result, {
    newItems: 1,
    existingItems: 0,
    possibleMatches: 1,
    possibleMatchItems: [{
      sourceId: transferFile.items[0].id,
      sourceTitle: 'Livro',
      candidates: [{
        copyId: '00000000-0000-4000-8000-000000000021',
        title: 'Livro já existente',
        editionId: transferFile.items[0].editionId,
        isbn: null,
        acervoId: '00000000-0000-4000-8000-000000000031',
      }],
    }],
  });
  assert.equal(
    calls.some((call) => call.sql.includes('insert into collection.copies')),
    false,
  );
});

test('incorporação persiste origem, payload, inventário, conservação e estante', async () => {
  const { service, calls } = portabilityHarness([
    {
      source: transferFile.items[0].id,
      edition: transferFile.items[0].editionId,
      known: true,
      existing: null,
      existingCopyId: null,
      originCopyId: null,
      matches: [{
        copyId: '00000000-0000-4000-8000-000000000021',
        title: 'Livro já existente',
        editionId: transferFile.items[0].editionId,
        isbn: null,
        acervoId: '00000000-0000-4000-8000-000000000031',
      }],
    },
  ]);

  const result = await service.merge(
    'owner-uuid',
    'destination-uuid',
    transferFile,
    false,
  );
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

test('repetir uma origem importada não cria outro exemplar físico', async () => {
  const { service, calls } = portabilityHarness([
    {
      source: transferFile.items[0].id,
      edition: transferFile.items[0].editionId,
      known: true,
      existing: transferFile.items[0].editionId,
      existingCopyId: '00000000-0000-4000-8000-000000000021',
      originCopyId: '00000000-0000-4000-8000-000000000021',
      matches: [],
    },
  ]);

  const result = await service.merge(
    'owner-uuid',
    'destination-uuid',
    transferFile,
    false,
  );

  assert.equal(result.newItems, 0);
  assert.equal(result.existingItems, 1);
  assert.equal(
    calls.some((call) =>
      call.sql.includes('insert into collection.registrations'),
    ),
    false,
  );
  assert.equal(
    calls.some((call) => call.sql.includes('insert into collection.copies')),
    false,
  );
});
