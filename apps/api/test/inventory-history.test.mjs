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

test('keeps legacy plain-text notes readable', () => {
  assert.deepEqual(decodeInventoryHistory('Registro legado'), ['Registro legado']);
});

test('handles missing, empty, malformed and oversized history safely', () => {
  assert.deepEqual(decodeInventoryHistory(null), []);
  assert.deepEqual(decodeInventoryHistory(''), []);
  assert.deepEqual(decodeInventoryHistory('{invalid'), ['{invalid']);
  const entries = Array.from({ length: 105 }, (_, index) => `entry-${index}`);
  assert.equal(decodeInventoryHistory(JSON.stringify(entries)).length, 100);
  assert.equal(decodeInventoryHistory(JSON.stringify(['x'.repeat(700)]))[0].length, 500);
});

test('does not serialize an empty history', () => {
  assert.equal(encodeInventoryHistory([]), null);
});
