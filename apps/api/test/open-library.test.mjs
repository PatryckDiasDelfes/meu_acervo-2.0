import assert from 'node:assert/strict';
import { test } from 'node:test';
import { normalizeIsbn } from '../dist/catalog/isbn.js';
import { IsbnLookupService } from '../dist/catalog/isbn-lookup.service.js';

const isbn = '9788595084742';

test('normaliza ISBN-10 e ISBN-13 e valida o dígito verificador', () => {
  assert.equal(normalizeIsbn(' ISBN-13: 978-85-9508-474-2\t'), isbn);
  assert.equal(normalizeIsbn('ISBN 0-8044-2957-x'), '080442957X');
  assert.equal(normalizeIsbn('9788595084741'), null);
  assert.equal(normalizeIsbn('O Hobbit'), null);
});

test('consulta todas as fontes e combina metadados sem misturar colaboradores', async t => {
  const calls = [];
  const provider = t.mock.method(globalThis, 'fetch', async input => {
    const url = new URL(input); calls.push(url.hostname);
    if (url.hostname === 'openlibrary.org') return Response.json({
      ['ISBN:' + isbn]: { title: 'One Piece 3 em 1 Vol. 01', authors: [
        { name: 'Eiichiro Oda', role: 'Author' },
        { name: 'Tradutor indevido', role: 'Translator' },
        { name: 'Outro tradutor indevido', role: 'Author; Tradutor' },
      ] },
    });
    if (url.hostname === 'brasilapi.com.br') return Response.json({
      isbn, title: 'One Piece 3 em 1 Vol. 01', publisher: 'Penguin Company',
    });
    return Response.json({ totalItems: 1, items: [{ volumeInfo: {
      title: 'One Piece 3 em 1 Vol. 01', subtitle: 'Coleção especial', publisher: 'Penguin',
      industryIdentifiers: [{ type: 'ISBN_13', identifier: isbn }],
    } }] });
  });
  const service = new IsbnLookupService();
  const result = await service.lookup(isbn);
  assert.deepEqual(calls.sort(), ['brasilapi.com.br', 'openlibrary.org', 'www.googleapis.com']);
  assert.equal(provider.mock.callCount(), 3);
  assert.equal(result.author, 'Eiichiro Oda');
  assert.equal(result.publisher, 'Penguin');
  assert.equal(result.subtitle, 'Coleção especial');
  assert.equal(result.editorialFormat, 'three_in_one');
  assert.equal(result.volumeNumber, '01');
  assert.equal(result.originalVolumeStart, 1);
  assert.equal(result.originalVolumeEnd, 3);
  assert.deepEqual(result.metadataSources, ['open_library', 'brasil_api', 'google_books']);
  await service.lookup(isbn);
  assert.equal(provider.mock.callCount(), 3);
});

test('mantém metadados encontrados quando outra fonte falha', async t => {
  t.mock.method(globalThis, 'fetch', async input => {
    const url = new URL(input);
    if (url.hostname === 'openlibrary.org') return Response.json({
      ['ISBN:' + isbn]: { title: 'Entre Serpentes', authors: ['Autora principal'] },
    });
    if (url.hostname === 'brasilapi.com.br') return new Response(null, { status: 404 });
    return new Response(null, { status: 503 });
  });
  const result = await new IsbnLookupService().lookup(isbn);
  assert.equal(result.title, 'Entre Serpentes');
  assert.equal(result.author, 'Autora principal');
  assert.deepEqual(result.metadataSources, ['open_library']);
});

test('distingue ausência, ISBN inválido e indisponibilidade', async t => {
  const provider = t.mock.method(globalThis, 'fetch', async input => {
    const url = new URL(input);
    if (url.hostname === 'brasilapi.com.br') return new Response(null, { status: 404 });
    if (url.hostname === 'openlibrary.org') return Response.json({});
    return Response.json({ totalItems: 0 });
  });
  const service = new IsbnLookupService();
  await assert.rejects(service.lookup('9788595084741'), { status: 400 });
  await assert.rejects(service.lookup(isbn), { status: 404 });
  assert.equal(provider.mock.callCount(), 3);
  provider.mock.mockImplementation(async () => new Response(null, { status: 503 }));
  await assert.rejects(new IsbnLookupService().lookup(isbn), { status: 503 });
});
