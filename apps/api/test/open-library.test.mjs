import assert from 'node:assert/strict';
import { test } from 'node:test';
import { normalizeIsbn } from '../dist/catalog/isbn.js';
import { IsbnLookupService } from '../dist/catalog/isbn-lookup.service.js';

test('normaliza ISBN-10 e ISBN-13 e valida o dígito verificador', () => {
  assert.equal(normalizeIsbn(' ISBN-13: 978-85-9508-474-2\t'), '9788595084742');
  assert.equal(normalizeIsbn('ISBN 0-8044-2957-x'), '080442957X');
  assert.equal(normalizeIsbn('9788595084741'), null);
  assert.equal(normalizeIsbn('O Hobbit'), null);
});

test('consulta o ISBN exato e reaproveita a resposta no cache', async t => {
  const provider = t.mock.method(globalThis, 'fetch', async (url, options) => {
    assert.equal(url.origin, 'https://openlibrary.org');
    assert.equal(url.pathname, '/api/books');
    assert.equal(url.searchParams.get('bibkeys'), 'ISBN:9788595084742');
    assert.ok(options.signal);
    return Response.json({
      'ISBN:9788595084742': { title: 'O Hobbit', publishers: [{ name: 'HarperCollins' }] },
    });
  });
  const service = new IsbnLookupService();
  const expected = { isbn: '9788595084742', title: 'O Hobbit', publisher: 'HarperCollins' };
  assert.deepEqual(await Promise.all([
    service.lookup('9788595084742'),
    service.lookup('ISBN: 978-85-9508-474-2'),
  ]), [expected, expected]);
  assert.deepEqual(await service.lookup('9788595084742'), expected);
  assert.equal(provider.mock.callCount(), 1);
});

test('distingue ausência no catálogo, ISBN inválido e indisponibilidade', async t => {
  const provider = t.mock.method(globalThis, 'fetch', async url => Response.json(url.hostname === 'openlibrary.org' ? {} : {totalItems:0}));
  provider.mock.mockImplementationOnce(async () => new Response(null, { status: 429 }));
  const service = new IsbnLookupService();
  await assert.rejects(service.lookup('9788595084741'), { status: 400 });
  await assert.rejects(service.lookup('9788595084742'), { status: 503 });
  await assert.rejects(service.lookup('9788595084742'), { status: 404 });
  await assert.rejects(service.lookup('9788595084742'), { status: 404 });
  assert.equal(provider.mock.callCount(), 6);
});

for (const status of [200, 429]) {
  test('usa Google Books após Open Library ' + status + ' e descarta outra edição', async t => {
    const provider = t.mock.method(globalThis, 'fetch', async url => {
      if (url.hostname === 'openlibrary.org') return Response.json({}, {status});
      if (url.hostname === 'brasilapi.com.br') return new Response(null, {status:404});
      assert.equal(url.hostname, 'www.googleapis.com');
      assert.equal(url.searchParams.get('q'), 'isbn:9788595084742');
      return Response.json({items: [
        {volumeInfo:{title:'Outra',industryIdentifiers:[{identifier:'080442957X'}]}},
        {volumeInfo:{title:'Correta',industryIdentifiers:[{identifier:'978-85-9508-474-2'}]}},
      ]});
    });
    const service = new IsbnLookupService();
    assert.equal((await service.lookup('9788595084742')).title, 'Correta');
    assert.equal(provider.mock.callCount(), 3);
  });
}

test('BrasilAPI responde pelo ISBN brasileiro antes de consultar Google Books',async t=>{
  const provider=t.mock.method(globalThis,'fetch',async url=>{
    if(url.hostname==='openlibrary.org')return Response.json({});
    assert.equal(url.hostname,'brasilapi.com.br');
    return Response.json({isbn:'9788595084742',title:'Livro teste',publisher:'Editora'});
  });
  assert.equal((await new IsbnLookupService().lookup('9788595084742')).title,'Livro teste');
  assert.equal(provider.mock.callCount(),2);
});
