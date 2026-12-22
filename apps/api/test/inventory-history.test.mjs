import test from 'node:test';
import assert from 'node:assert/strict';
import {
  decodeInventoryHistory,
  encodeInventoryHistory,
} from '../dist/collection/inventory-history.js';

test('encodes and decodes multiple free-text inventory history entries', () => {
  const history = ['Comprado em sebo', 'Recebido de presente', 'Troca com colecionador'];
  assert.deepEqual(decodeInventoryHistory(encodeInventoryHistory(history)), history);
});

test('decodes JSONB arrays returned by PostgreSQL directly', () => {
  assert.deepEqual(decodeInventoryHistory(['Registro legado', 'Presente']), [
    'Registro legado',
    'Presente',
  ]);
});

test('handles missing, empty, malformed and oversized history safely', () => {
  assert.deepEqual(decodeInventoryHistory(null), []);
  assert.deepEqual(decodeInventoryHistory([]), []);
  assert.deepEqual(decodeInventoryHistory('{invalid'), []);
  const entries = Array.from({ length: 105 }, (_, index) => `entry-${index}`);
  assert.equal(decodeInventoryHistory(entries).length, 100);
  assert.equal(decodeInventoryHistory(['x'.repeat(700)])[0].length, 500);
});

test('serializes an empty history as an empty JSON array', () => {
  assert.equal(encodeInventoryHistory([]), '[]');
  assert.equal(encodeInventoryHistory(), '[]');
});
