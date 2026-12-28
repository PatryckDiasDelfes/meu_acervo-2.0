import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { access, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';
import { Pool } from 'pg';
import { AccountService } from '../dist/account/account.service.js';
import { Covers } from '../dist/covers/covers.service.js';
import { Database } from '../dist/database/database.module.js';
import { mock, test } from 'node:test';
import { decodeJwt, SignJWT } from 'jose';
import { createApplication } from '../dist/application.js';

const startConfigured = Boolean(process.env.DATABASE_URL && process.env.SUPABASE_URL && process.env.SUPABASE_JWT_SECRET);

async function createToken(accountId, claims) {
  if (process.env.TEST_LIVE_AUTH === '1' && !claims) {
    const response = await fetch(`${process.env.SUPABASE_URL}/auth/v1/signup`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: `test-${accountId}@example.com`, password: randomUUID() }),
    });
    assert.equal(response.status, 200, 'Criação de conta no Supabase Auth local');
    return (await response.json()).access_token;
  }

  return new SignJWT({ role: 'authenticated', ...claims })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(accountId)
    .setIssuer(process.env.SUPABASE_JWT_ISSUER ?? `${process.env.SUPABASE_URL}/auth/v1`)
    .setAudience('authenticated')
    .setIssuedAt()
    .setExpirationTime('5m')
    .sign(new TextEncoder().encode(process.env.SUPABASE_JWT_SECRET));
}

test('mantém leitura, organização, empréstimos e acervos isolados entre contas', { skip: !startConfigured }, async () => {
  const app = await createApplication(false);
  try {
    await app.listen(0, '127.0.0.1');
    const url = await app.getUrl();
    const ready = await fetch(`${url}/health/ready`);
    assert.equal(ready.status, 200);
    assert.deepEqual(await ready.json(), { status: 'ok' });
    const [one, two] = await Promise.all([createToken(randomUUID()), createToken(randomUUID())]);
    assert.ok(one && two);

    async function request(path, token, body) {
      const response = await fetch(`${url}${path}`, {
        method: body === undefined ? 'GET' : 'PUT',
        headers: {
          ...(token ? { Authorization: `Bearer ${token}` } : {}),
          ...(body ? { 'Content-Type': 'application/json' } : {}),
        },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
      return {
        status: response.status,
        body: response.status === 204 ? null : await (
          response.headers.get('content-type')?.includes('text/csv') ? response.text() :
          response.headers.get('content-type')?.includes('image/webp') ? response.arrayBuffer() : response.json()
        ),
      };
    }

    assert.equal((await request('/collection/acervos')).status, 401);
    assert.equal((await request('/collection/acervos', one + 'x')).status, 401);
    const catalog = await request('/catalog/editions?q=Horizonte&category=manga', one);
    assert.equal(catalog.status, 200);
    assert.equal(catalog.body.items.length, 2);
    assert.equal(catalog.body.items[0].workId, catalog.body.items[1].workId);
    assert.notEqual(catalog.body.items[0].id, catalog.body.items[1].id);
    const editionId = catalog.body.items[0].id;

    const acervoId = randomUUID();
    const acervo = `/collection/acervos/${acervoId}`;
    assert.deepEqual(await request(acervo, one, { name: ' Estante do teste ' }), {
      status: 200, body: { id: acervoId, name: 'Estante do teste' },
    });
    assert.equal((await request(acervo, two, { name: 'Outro' })).status, 409);
    assert.deepEqual(await request('/collection/acervos', two), { status: 200, body: [] });
    assert.equal((await request(`${acervo}/copies`, two)).status, 404);
    assert.equal((await request('/account/export')).status, 401);
    const accountExport = await request('/account/export', one);
    assert.equal(accountExport.status, 200);
    assert.equal(accountExport.body.data.acervos[0].id, acervoId);
    assert.deepEqual((await request('/account/export', two)).body.data.acervos, []);
    assert.equal((await request('/account/deletion', one, { confirmation: 'sim' })).status, 400);
    assert.equal((await request('/billing/admin', one)).status, 403);

    const revisions = async token => (await request('/collection/acervos?revisions=1',token)).body;
    const initialRevision = (await revisions(one)).find(a=>a.id===acervoId).revision;
    assert.deepEqual(await revisions(two),[]);
    const registrationId = randomUUID();
    const path = `${acervo}/registrations/${registrationId}`;
    assert.equal((await request(path, one, { editionId, quantity: 0 })).status, 400);
    assert.equal((await request(path, two, { editionId, quantity: 3 })).status, 404);
    const attempts = await Promise.all([
      request(path, one, { editionId, quantity: 3 }),
      request(path, one, { editionId, quantity: 3 }),
    ]);
    assert.deepEqual(attempts.map(result => result.status), [200, 200]);
    assert.equal((await request(path, one, { editionId, quantity: 2 })).status, 409);

    const copies = await request(`${acervo}/copies?category=manga`, one);
    assert.equal(copies.status, 200);
    const syncPath = acervo + '/sync';
    const page = await request(syncPath, one, { known: [] });
    assert.equal(page.status, 200);
    assert.equal(page.body.items.length, 3);
    assert.equal(page.body.items[0].inventory.id, page.body.items[0].id);
    const known = page.body.items.map(row => row.digest);
    const delta = await request(syncPath, one, { known });
    assert.deepEqual(delta.body.items, page.body.items.map(({ id, digest }) => ({ id, digest })));
    assert.equal((await request(syncPath, one, { known, after: page.body.items[0].id })).body.items.length, 2);
    assert.deepEqual((await request(syncPath, two, { known })).body.items, []);
    const updatedRevision = (await revisions(one)).find(a=>a.id===acervoId).revision;
    assert.notEqual(updatedRevision, initialRevision);
    assert.equal((await revisions(one)).find(a=>a.id===acervoId).revision, updatedRevision);
    assert.deepEqual(
      [...attempts[0].body.copyIds].sort(),
      copies.body.items.map(copy => copy.id).sort(),
    );
    assert.deepEqual(
      copies.body.items.map(copy => copy.ordinal).sort((a, b) => a - b),
      [1, 2, 3],
    );
    assert.equal(new Set(copies.body.items.map(copy => copy.id)).size, 3);
    assert.ok(copies.body.items.every(copy => copy.edition.id === editionId));
    assert.deepEqual(await request(`${acervo}/copies?category=book`, one), {
      status: 200, body: { items: [], nextOffset: null },
    });

    const work = catalog.body.items[0].workId;
    const reader = `/reading/works/${work}`;
    const day = '2026-11-27';
    const initial = (await request(reader, two)).body;
    assert.equal(initial.chapters.length, 80);
    const chapterTwo = initial.chapters[1].id;
    const chapterEighty = initial.chapters[79].id;
    for (const chapter of [chapterTwo, chapterEighty]) {
      assert.equal((await request(`${reader}/chapters`, two, {
        chapterIds: [chapter], read: true, day,
      })).status, 204);
    }
    const masked = (await request(reader, two)).body;
    assert.deepEqual(masked.chapters.filter(chapter => chapter.read).map(chapter => chapter.id), [chapterTwo, chapterEighty]);
    assert.ok(masked.volumes.every(volume => !volume.completed));
    const pages = `/reading/pages?day=${day}`;
    const monthPages = await request(
      '/reading/pages?day=2026-11-27&from=2026-11-01&to=2026-11-30',
      two,
    );
    assert.equal(monthPages.status, 200);
    assert.equal(monthPages.body.history.length, 30);
    assert.deepEqual(monthPages.body.history[0], { day: '2026-11-01', pages: 0 });
    assert.deepEqual(monthPages.body.history.at(-1), { day: '2026-11-30', pages: 0 });
    assert.equal((await request(
      '/reading/pages?day=2026-11-27&from=2026-10-01&to=2026-11-30',
      two,
    )).status, 400);
    assert.equal((await request(
      '/reading/pages?day=2026-11-27&from=2026-11-01',
      two,
    )).status, 400);
    assert.partialDeepStrictEqual((await request(pages, two)).body, {
      catalogued: 80, automatic: 20, manual: 0, today: 20, manualToday: 0, goal: null,
    });
    assert.equal((await request('/reading/pages/manual', two, { day, pages: 9 })).status, 204);
    assert.equal((await request('/reading/pages/goal', two, { pages: 30 })).status, 204);
    const volume = masked.volumes.find(row => row.edition.startsWith('Tank'));
    assert.equal((await request(`/reading/volumes/${volume.id}`, two, { day, read: true })).status, 204);
    assert.ok((await request(reader, two)).body.volumes.find(row => row.id === volume.id).completed);
    assert.partialDeepStrictEqual((await request(pages, two)).body, {
      catalogued: 80, automatic: 40, manual: 9, today: 49, manualToday: 9, goal: 30,
    });
    assert.ok((await request(reader, one)).body.chapters.every(chapter => !chapter.read));

    const nextDay = '2026-11-28';
    const rereadUrl = `/reading/pages/rereads/${chapterTwo}`;
    assert.equal((await request(rereadUrl, two, { day, recorded: true })).status, 400);
    const mascotBefore = (await request('/mascot', two)).body.xp;
    for (let attempt = 0; attempt < 2; attempt++) {
      assert.equal((await request(rereadUrl, two, { day: nextDay, recorded: true })).status, 204);
    }
    assert.equal((await request('/mascot', two)).body.xp, mascotBefore);
    assert.equal((await request('/reading/pages/manual', two, { day: nextDay, pages: 25, dailyTotal: true })).status, 204);
    const following = (await request(`/reading/pages?day=${nextDay}`, two)).body;
    assert.equal(following.rereadToday, initial.chapters[1].pages);
    assert.equal(following.today, 25);
    assert.deepEqual(following.history.at(-1), { day: nextDay, pages: 25 });
    assert.equal((await request(rereadUrl, two, { day: nextDay, recorded: false })).status, 204);

    const shelfId = randomUUID();
    const secondShelf = randomUUID();
    const copy = copies.body.items[0].id;
    const location = `${acervo}/copies/${copy}/location`;
    assert.equal((await request(`${acervo}/shelves/${shelfId}`, one, { name: 'Estante A' })).status, 200);
    assert.equal((await request(`${acervo}/shelves/${secondShelf}`, one, { name: 'Estante B' })).status, 200);
    assert.deepEqual((await request(location, one)).body, { shelf: null, loaned: false });
    assert.equal((await request(location, one, { shelfId, expectedShelfId: null })).status, 200);
    assert.equal((await request(location, two)).status, 404);
    const byShelf = await request(`${acervo}/copies?shelf=Estante%20A`, one);
    assert.deepEqual(byShelf.body.items.map(item => item.id), [copy]);
    const byShelfSearch = await request(`${acervo}/copies?q=Estante%20A`, one);
    assert.deepEqual(byShelfSearch.body.items.map(item => item.id), [copy]);
    const ascendingCopies = await request(`${acervo}/copies`, one);
    const descendingCopies = await request(`${acervo}/copies?descending=1`, one);
    assert.deepEqual(
      descendingCopies.body.items.map(item => item.id),
      ascendingCopies.body.items.map(item => item.id).reverse(),
    );
    assert.equal((await request(location, one, { shelfId: secondShelf, expectedShelfId: null })).status, 409);

    const revRoute = `${acervo}/copies/${copy}/revisions`;
    const op = revRoute+'/'+randomUUID();
    const change = {device:randomUUID(),version:0,archived:true,tag:'Especial',position:'A1'};
    assert.equal((await request(op,two,change)).status,409);
    assert.equal((await request(op,one,change)).status,200);
    assert.equal((await request(op,one,change)).status,200);
    const stale = await request(revRoute+'/'+randomUUID(),one,change);
    assert.equal(stale.status,409);
    assert.deepEqual(stale.body.current,{version:1,archived:true,tag:'Especial',position:'A1'});
    assert.equal((await request(revRoute+'/'+randomUUID(),two,change)).body.current,undefined);
    assert.equal((await request(acervo+'/copies',one)).body.items.length,2);
    assert.equal((await request(acervo+'/copies?includeArchived=1',one)).body.items.find(c=>c.id===copy).archived,true);
    assert.equal((await request(revRoute+'/'+randomUUID(),one,{...change,version:1,archived:false})).status,200);
    const destination = randomUUID();
    const target = `/collection/acervos/${destination}`;
    assert.equal((await request(target, one, { name: 'Outro acervo' })).status, 200);
    assert.equal((await request(`${acervo}/shelves/${secondShelf}/name`,two,{name:'Outra'})).status,404);
    assert.equal((await request(`${acervo}/shelves/${secondShelf}/name`,one,{name:'Estante B'})).status,200);
    const inventory = `${acervo}/copies/${copy}/inventory`;
    const record = { series:'Teste',volume:1,total:4,condition:'Bom',paid:2999,value:4500,source:'Loja',date:'2025-02-02',expectedMetadataVersion:0 };
    const recordPath = `${inventory}/${randomUUID()}`;
    assert.equal((await request(recordPath,two,record)).status,404);
    assert.equal((await request(recordPath,one,record)).status,200);
    assert.equal((await request(recordPath,one,record)).status,200);
    const saved = await request(inventory,one);
    assert.equal(saved.body.events.length,1);
    assert.equal(saved.body.paid,2999);
    assert.equal(saved.body.value,4500);
    assert.equal(saved.body.paidCurrency,'BRL');
    const USDRecord = { ...record, expectedMetadataVersion:1, paidCurrency:'USD', valueCurrency:'BRL' };
    assert.equal((await request(`${inventory}/${randomUUID()}`,one,{...USDRecord,paidCurrency:'EUR'})).status,400);
    assert.equal((await request(`${inventory}/${randomUUID()}`,one,USDRecord)).status,200);
    const withCurrency = (await request(inventory,one)).body;
    assert.equal(withCurrency.paidCurrency,'USD');
    assert.equal(withCurrency.valueCurrency,'BRL');
    assert.equal(withCurrency.paid,2999);
    assert.ok(withCurrency.events.some(event => event.paidCurrency === 'USD'));
    assert.ok(withCurrency.events.some(event => event.paidCurrency === 'BRL'));
    assert.equal(withCurrency.events.length, 2);
    assert.ok(withCurrency.events.some(event => event.paid === 2999));

    const seriesTargets = copies.body.items.slice(0,2);
    const seriesBefore = [];
    const seriesItems = [];
    for (let index = 0; index < seriesTargets.length; index++) {
      const current = await request(`${acervo}/copies/${seriesTargets[index].id}/inventory`,one);
      seriesBefore.push({ paid: current.body.paid, events: current.body.events.length, metadataVersion: current.body.metadataVersion ?? 0 });
      seriesItems.push({
        id: seriesTargets[index].id,
        series: 'Coleção revisada',
        volume: index + 1,
        total: 4,
        expectedVersion: current.body.metadataVersion ?? 0,
      });
    }
    const seriesBatch = { operationId: randomUUID(), items: seriesItems };
    assert.equal((await request(`${acervo}/batch-series-metadata`,two,seriesBatch)).status,404);
    assert.equal((await request(`${acervo}/batch-series-metadata`,one,seriesBatch)).status,200);
    assert.deepEqual(
      (await request(`${acervo}/batch-series-metadata`,one,seriesBatch)).body,
      { updated: 2, replayed: true },
    );
    for (let index = 0; index < seriesTargets.length; index++) {
      const current = await request(`${acervo}/copies/${seriesTargets[index].id}/inventory`,one);
      assert.equal(current.body.series,'Coleção revisada');
      assert.equal(current.body.volume,index + 1);
      assert.equal(current.body.total,4);
      assert.equal(current.body.metadataVersion,seriesBefore[index].metadataVersion + 1);
      assert.equal(current.body.paid,seriesBefore[index].paid);
      assert.equal(current.body.events.length,seriesBefore[index].events);
    }
    const listedWithSeries = await request(`${acervo}/copies`, one);
    for (const item of seriesItems) {
      const listed = listedWithSeries.body.items.find(row => row.id === item.id);
      assert.equal(listed.series, 'Coleção revisada');
      assert.equal(listed.volume, item.volume);
      assert.equal(listed.total, 4);
    }
    assert.equal((await request(`${acervo}/batch-series-metadata`,one,{
      operationId: randomUUID(),
      items: seriesItems,
    })).status,409);
    const seriesSync = await request(`${acervo}/sync`,one,{known:[]});
    for (const item of seriesItems) {
      const synced = seriesSync.body.items.find(row => row.id === item.id);
      assert.equal(synced.inventory.series,'Coleção revisada');
      assert.equal(synced.inventory.metadataVersion,seriesBefore[seriesItems.findIndex(item => item.id === synced.id)].metadataVersion + 1);
    }
    const beforeFormSeriesEdit = (await request(inventory,one)).body;
    const formSeriesEdit = {
      ...record,
      series: 'Série atualizada pelo formulário',
      volume: 2,
      total: 4,
      expectedMetadataVersion: beforeFormSeriesEdit.metadataVersion,
    };
    assert.equal((await request(`${inventory}/${randomUUID()}`,one,formSeriesEdit)).status,200);
    const afterFormSeriesEdit = (await request(inventory,one)).body;
    assert.equal(afterFormSeriesEdit.series,'Série atualizada pelo formulário');
    assert.equal(afterFormSeriesEdit.metadataVersion,beforeFormSeriesEdit.metadataVersion + 1);
    assert.equal((await request(`${inventory}/${randomUUID()}`,one,{
      ...formSeriesEdit,
      series:'Tentativa obsoleta',
      expectedMetadataVersion:beforeFormSeriesEdit.metadataVersion,
    })).status,409);
    assert.equal((await request(inventory,one)).body.series,'Série atualizada pelo formulário');
    // Old clients send the displayed values and omit version and currencies.
    const legacyForm = {
      ...record,
      series: afterFormSeriesEdit.series,
      volume: afterFormSeriesEdit.volume,
      total: afterFormSeriesEdit.total,
      condition: 'Ótimo',
    };
    delete legacyForm.expectedMetadataVersion;
    const legacyWrite = await request(`${inventory}/${randomUUID()}`,one,legacyForm);
    assert.equal(legacyWrite.status, 200);
    assert.equal(legacyWrite.body.metadataVersion, afterFormSeriesEdit.metadataVersion);
    const afterLegacyWrite = (await request(inventory,one)).body;
    assert.equal(afterLegacyWrite.condition, 'Ótimo');
    assert.equal(afterLegacyWrite.series, afterFormSeriesEdit.series);
    assert.equal(afterLegacyWrite.paidCurrency, 'USD');
    assert.equal((await request(`${inventory}/${randomUUID()}`,one,{
      ...legacyForm, series: 'Série antiga',
    })).status,409);
    assert.equal((await request(inventory,one)).body.events.length, afterLegacyWrite.events.length);
    assert.equal((await request(inventory,two)).status,404);
    assert.equal((await request(`${inventory}/${randomUUID()}`,undefined,legacyForm)).status,401);
    assert.equal((await request(`${inventory}/${randomUUID()}`,one,{
      ...legacyForm, ownerId: decodeJwt(two).sub,
    })).status,400);

    const database = app.get(Database);
    const readSeries = db => db.query(
      'select series from collection.copy_series_metadata where copy_id=$1', [copy],
    );
    const readHistory = db => db.query(
      'select version from collection.copy_series_metadata_history where copy_id=$1', [copy],
    );
    const owner = decodeJwt(one).sub;
    const outsider = decodeJwt(two).sub;
    assert.equal((await database.asUser(owner,readSeries)).rows[0].series, afterLegacyWrite.series);
    assert.ok((await database.asUser(owner,readHistory)).rowCount > 0);
    assert.equal((await database.asUser(outsider,readSeries)).rowCount, 0);
    assert.equal((await database.asUser(outsider,readHistory)).rowCount, 0);
    await database.asUser(outsider, async db => {
      const changed = await db.query(
        'update collection.copy_series_metadata set series=$2 where copy_id=$1', [copy, 'indisponível'],
      );
      assert.equal(changed.rowCount, 0);
    });

    const selectedForCondition = copies.body.items.slice(0,2);
    const conditionItems = [];
    for (const item of selectedForCondition) {
      const current = await request(`${acervo}/copies/${item.id}/inventory`,one);
      conditionItems.push({
        id:item.id,
        condition:'Conservado',
        expectedCondition:current.body.condition ?? '',
      });
    }
    const conditionOperation = randomUUID();
    const conditionBatch = {
      operationId:conditionOperation,
      items:conditionItems,
    };
    assert.equal((await request(`${acervo}/batch-condition`,two,conditionBatch)).status,404);
    assert.equal((await request(`${acervo}/batch-condition`,one,{
      ...conditionBatch,
      items:[...conditionItems,conditionItems[0]],
      operationId:randomUUID(),
    })).status,400);
    assert.deepEqual(
      (await request(`${acervo}/batch-condition`,one,conditionBatch)).body,
      {updated:2},
    );
    assert.deepEqual(
      (await request(`${acervo}/batch-condition`,one,conditionBatch)).body,
      {updated:2},
    );
    for (const item of conditionItems) {
      assert.equal(
        (await request(`${acervo}/copies/${item.id}/inventory`,one)).body.condition,
        'Conservado',
      );
    }
    assert.equal((await request(`${acervo}/batch-condition`,one,{
      operationId:randomUUID(),
      items:conditionItems.map(item=>({...item,condition:'Ótimo'})),
    })).status,409);
    assert.equal((await request(`${acervo}/batch`,one,{ids:[copies.body.items[1].id],destination,shelf:null,operationId:randomUUID(),expectedShelves:[randomUUID()]})).status,409);
    const batch = {operationId:randomUUID(),ids:copies.body.items.slice(1).map(item=>item.id),destination,shelf:null};
    assert.equal((await request(`${acervo}/batch`,two,batch)).status,409);
    assert.equal((await request(`${acervo}/batch`,one,{...batch,ids:[...batch.ids,randomUUID()]})).status,409);
    assert.equal((await request(`${acervo}/batch`,one,batch)).body.moved,2);
    assert.equal((await request(`${acervo}/batch`,one,{...batch,shelf:randomUUID()})).status,409);
    assert.equal((await request(`${acervo}/batch`,one,batch)).body.moved,2);
    assert.equal((await request(`${target}/inventory`,one)).body.length,2);
    assert.equal((await request(`${target}/batch`,one,{...batch,operationId:randomUUID(),destination:acervoId})).body.moved,2);
    const move = `${acervo}/copies/${copy}/destination/${destination}`;
    assert.equal((await request(move, two, {})).status, 404);
    assert.equal((await request(`${acervo}/copies?q=Estante`, one)).body.items.length, 1);
    assert.equal((await request(move, one, {})).status, 200);
    assert.equal((await request(move, one, {})).status, 200);
    assert.equal((await request(`${acervo}/copies?editionId=${editionId}`, one)).body.items.length, 2);
    const moved = (await request(`${target}/copies`, one)).body.items;
    assert.deepEqual(moved.map(item => item.id), [copy]);
    assert.equal(moved[0].shelf, null);
    assert.equal((await request(location, one)).status, 404);
    assert.equal((await request(`${target}/copies/${copy}/destination/${acervoId}`, one, {})).status, 200);
    assert.equal((await request(location, one, { shelfId, expectedShelfId: null })).status, 200);

    if (process.env.TEST_LIVE_AUTH === '1') {
      const loan = `/loans/${randomUUID()}`;
      const borrowerId = decodeJwt(two).sub;
      const opened = await request(loan, one, { copyId: copy, borrowerId });
      assert.equal(opened.status, 200);
      assert.equal((await request(move, one, {})).status, 409);
      assert.equal(opened.body.state, 'pending_receipt');
      assert.deepEqual(await request(loan, one, { copyId: copy, borrowerId }), opened);
      assert.equal((await request(`/loans/${randomUUID()}`, one, {
        copyId: copy, borrowerId,
      })).status, 409);
      assert.ok((await request(location, one)).body.loaned);
      assert.equal((await request('/account/deletion', one, { confirmation: 'EXCLUIR' })).status, 409);
      const inbox = (await request('/loans/notifications', two)).body;
      assert.equal(inbox.length, 1);
      assert.equal(inbox[0].kind, 'pending_receipt');
      assert.equal((await request(`/loans/notifications/${inbox[0].id}`, one, {})).status, 404);
      assert.equal((await request(`/loans/notifications/${inbox[0].id}`, two, {})).status, 200);
      assert.equal((await request(location, one, { shelfId: secondShelf, expectedShelfId: shelfId })).status, 409);
      assert.equal((await request(`${loan}/state`, one, { action: 'received' })).status, 404);
      assert.equal((await request(`${loan}/state`, two, { action: 'received' })).body.state, 'borrowed');
      assert.equal((await request(`${loan}/state`, two, { action: 'request_return' })).body.state, 'return_requested');
      assert.equal((await request(`${loan}/state`, one, { action: 'confirm_return' })).body.state, 'returned');
      for (const [token,role] of [[one,'lender'],[two,'borrower']]) {
        const exported = (await request('/account/export',token)).body.data.loans;
        assert.equal(exported.length,1);
        assert.partialDeepStrictEqual(exported[0],{role,state:'returned',copyId:role==='lender' ? copy : null});
        assert.ok(!('owner_id' in exported[0]) && !('borrower_id' in exported[0]));
      }

      assert.equal((await request(location, one, { shelfId: secondShelf, expectedShelfId: shelfId })).body.shelf.id, secondShelf);

      const requestUrl = `/loans/${randomUUID()}`;
      const deadline = new Date(Date.now()+172800000).toISOString();
      const scheduled = await request(requestUrl,one,{copyId:copy,borrowerId,dueAt:deadline});
      assert.equal(scheduled.body.dueAt,deadline);
      assert.equal((await request(requestUrl,two,{copyId:copy,borrowerId,dueAt:deadline})).status,400);
      assert.equal((await request(requestUrl+'/state',two,{action:'request_cancellation'})).status,404);
      assert.equal((await request(requestUrl+'/state',one,{action:'request_cancellation'})).body.state,'cancel_requested');
      assert.equal((await request(requestUrl+'/state',one,{action:'confirm_cancellation'})).status,404);
      assert.equal((await request(requestUrl+'/state',two,{action:'received'})).status,409);
      assert.equal((await request(location,one)).body.loaned,true);
      assert.ok((await request('/loans/notifications',two)).body.some(event => event.kind==='cancel_requested' && !event.read));
      assert.equal((await request(requestUrl+'/state',two,{action:'confirm_cancellation'})).body.state,'cancelled');
      assert.equal((await request(requestUrl+'/state',two,{action:'confirm_cancellation'})).body.state,'cancelled');
      assert.equal((await request(location,one)).body.loaned,false);
      assert.ok((await request('/loans/notifications',one)).body.some(event => event.kind==='cancelled' && !event.read));

      const databaseUrl = new URL(process.env.DATABASE_URL);
      if (databaseUrl.hostname==='127.0.0.1' && databaseUrl.port==='55432' && process.env.POSTGRES_PASSWORD) {
        const id = randomUUID();
        const reminderUrl = '/loans/' + id;
        assert.equal((await request(reminderUrl,one,{copyId:copy,borrowerId,dueAt:deadline})).status,200);
        assert.equal((await request(reminderUrl+'/state',two,{action:'received'})).status,200);
        assert.equal((await request(reminderUrl+'/state',one,{action:'request_cancellation'})).status,409);
        databaseUrl.username = 'postgres';
        databaseUrl.password = process.env.POSTGRES_PASSWORD;
        const admin = new Pool({connectionString:databaseUrl.toString()});
        try {
          const setHours = hours => admin.query(
            'update loans.loans set due_at=now()-make_interval(hours=>$2) where id=$1',[id,hours]);
          const enqueue = () => app.get(Database).asUser(decodeJwt(one).sub,db =>
            db.query('select notifications.enqueue_overdue_loan_events($1)',[24]));
          const overdue = async token => (await request('/loans/notifications',token)).body
            .filter(event => event.kind==='overdue');
          await setHours(23);
          await enqueue();
          assert.equal((await overdue(two)).length,0);
          await setHours(25);
          await Promise.all([enqueue(),enqueue()]);
          assert.equal((await overdue(two)).length,1);
          assert.equal((await overdue(one)).length,0);
        } finally {
          await admin.end();
        }
      }
    }

    const firstMascot = await request('/mascot', one, {});
    assert.equal(firstMascot.status, 200);
    assert.ok(firstMascot.body.personality);
    assert.deepEqual(await request('/mascot', one, {}), firstMascot);

    const file = await request(`${acervo}/transfer/json`, one);
    assert.equal(file.body.items.length, 3);
    assert.equal(file.body.items.find(item => item.id === copy).inventory.paidCurrency, 'USD');
    Object.assign(file.body.items[0].inventory, {
      paid: 123450, paidCurrency: 'USD', value: 2200, valueCurrency: 'BRL',
      history: ['2026-12-01 · Compra original'],
    });
    const legacyItem = file.body.items[1];
    Object.assign(legacyItem.inventory, { paid: 1750, value: 2800 });
    delete legacyItem.inventory.paidCurrency;
    delete legacyItem.inventory.valueCurrency;
    Object.assign(file.body.items[0], {
      title: 'Título local revisado',
      author: 'Autora local revisada',
      edition: 'Edição local revisada',
      publisher: 'Editora local revisada',
    });
    assert.equal((await request(`${acervo}/transfer/json`, two)).status, 404);
    assert.match((await request(`${acervo}/transfer/csv`, one)).body, /^exemplar_id,edicao_id/);
    assert.deepEqual((await request(`${acervo}/transfer/preview`, one, file.body)).body, {
      newItems: 0, existingItems: 3, possibleMatches: 0,
      possibleMatchItems: [],
    });
    const otherAcervo = `/collection/acervos/${randomUUID()}`;
    assert.equal((await request(otherAcervo, two, { name: 'Importado' })).status, 200);
    const existingRegistration = `${otherAcervo}/registrations/${randomUUID()}`;
    assert.equal(
      (await request(existingRegistration, two, { editionId, quantity: 1 })).status,
      200,
    );
    assert.equal((await request(`${otherAcervo}/copies`, two)).body.items.length, 1);
    const candidatePreview = await request(`${otherAcervo}/transfer/preview`, two, file.body);
    assert.equal(candidatePreview.status, 200);
    assert.equal(candidatePreview.body.newItems, 3);
    assert.equal(candidatePreview.body.existingItems, 0);
    assert.equal(candidatePreview.body.possibleMatches, 3);
    assert.equal(candidatePreview.body.possibleMatchItems.length, 3);
    assert.ok(candidatePreview.body.possibleMatchItems.every(match =>
      match.sourceTitle && match.candidates.some(candidate =>
        candidate.title && candidate.copyId,
      ),
    ));
    assert.equal((await request(`${otherAcervo}/copies`, two)).body.items.length, 1,
      'a prévia não pode gravar exemplares');
    const imported = await request(`${otherAcervo}/transfer/merge`, two, file.body);
    assert.equal(imported.body.newItems, 3);
    assert.equal(imported.body.existingItems, 0);
    assert.equal(imported.body.possibleMatches, 3);
    assert.equal(imported.body.possibleMatchItems.length, 3);
    assert.deepEqual(Object.keys(imported.body.copyIds).sort(),
      file.body.items.map(item => item.id).sort());
    assert.equal(new Set(Object.values(imported.body.copyIds)).size, 3);

    const importingAccount = decodeJwt(two).sub;
    const unrelatedAccount = decodeJwt(one).sub;
    const storedPayloads = await app.get(Database).asUser(importingAccount, db =>
      db.query('select count(*)::int count from collection.imported_copy_payloads'));
    assert.equal(storedPayloads.rows[0].count, 3);
    const hiddenPayloads = await app.get(Database).asUser(unrelatedAccount, db =>
      db.query('select count(*)::int count from collection.imported_copy_payloads'));
    assert.equal(hiddenPayloads.rows[0].count, 0);

    const repeated = await request(`${otherAcervo}/transfer/merge`, two, file.body);
    assert.equal(repeated.body.newItems, 0);
    assert.equal(repeated.body.existingItems, 3);
    assert.deepEqual(repeated.body.copyIds, imported.body.copyIds);
    assert.equal(repeated.body.possibleMatches, 0);
    assert.deepEqual(repeated.body.possibleMatchItems, []);
    const conflictingFile = structuredClone(file.body);
    conflictingFile.items[0].editionId = catalog.body.items[1].id;
    assert.equal(
      (await request(`${otherAcervo}/transfer/merge`, two, conflictingFile)).status,
      409,
      'uma origem já incorporada não pode ser reassociada silenciosamente a outra edição',
    );
    const legacyCopyId = imported.body.copyIds[legacyItem.id];
    const legacyInventory = await request(`${otherAcervo}/copies/${legacyCopyId}/inventory`, two);
    assert.equal(legacyInventory.status, 200);
    assert.equal(legacyInventory.body.paid, legacyItem.inventory.paid);
    assert.equal(legacyInventory.body.value, legacyItem.inventory.value);
    assert.equal(legacyInventory.body.paidCurrency, 'BRL');
    assert.equal(legacyInventory.body.valueCurrency, 'BRL');
    const importedCopies = (await request(`${otherAcervo}/copies`, two)).body.items;
    assert.equal(importedCopies.length, 4);
    assert.equal(importedCopies.length, 4);
    let importedInventory;
    let importedHistoryCopyId;
    for (const copy of importedCopies) {
      const result = await request(`${otherAcervo}/copies/${copy.id}/inventory`, two);
      if (result.status === 200 && result.body.history?.length) {
        importedInventory = result;
        importedHistoryCopyId = copy.id;
        break;
      }
    }
    assert.ok(importedInventory);
    assert.equal(importedInventory.body.paid, 123450);
    assert.equal(importedInventory.body.paidCurrency, 'USD');
    assert.equal(importedInventory.body.valueCurrency, 'BRL');
    assert.deepEqual(importedInventory.body.history, ['2026-12-01 · Compra original']);
    const movedAcervoId = randomUUID();
    assert.equal((await request(`/collection/acervos/${movedAcervoId}`, two, { name: 'Após mudança' })).status, 200);
    assert.equal((await request(`${otherAcervo}/copies/${importedHistoryCopyId}/destination/${movedAcervoId}`, two, {})).status, 200);
    const movedInventory = await request(`/collection/acervos/${movedAcervoId}/copies/${importedHistoryCopyId}/inventory`, two);
    assert.deepEqual(movedInventory.body.history, ['2026-12-01 · Compra original']);
    for (const action of ['preview', 'merge']) {
      const elsewhere = await request(
        `/collection/acervos/${movedAcervoId}/transfer/${action}`, two, file.body,
      );
      assert.equal(elsewhere.status, 409, 'uma origem não pode ser incorporada de novo em outro acervo');
    }
    const movedExport = await request(`/collection/acervos/${movedAcervoId}/transfer/json`, two);
    const roundTripped = movedExport.body.items.find(item => item.id === importedHistoryCopyId);
    assert.deepEqual(roundTripped.inventory.history, ['2026-12-01 · Compra original']);
    assert.equal(roundTripped.title, 'Título local revisado');
    assert.equal(roundTripped.author, 'Autora local revisada');
    assert.equal(roundTripped.edition, 'Edição local revisada');
    assert.equal(roundTripped.publisher, 'Editora local revisada');

    const moderator = await createToken(randomUUID(), { app_metadata: {
      meu_acervo_catalog_moderator: true, meu_acervo_social_moderator: true,
    }});
    const fakeModerator = await createToken(randomUUID(), { user_metadata: {
      meu_acervo_catalog_moderator: true, meu_acervo_social_moderator: true,
    }});
    const submissions = '/catalog/contributions';
    const workId = randomUUID();
    const editorial = {
      subtitle: 'Coleção de teste', editorialFormat: 'three_in_one',
      volumeNumber: '01', originalVolumeStart: 1, originalVolumeEnd: 3,
    };
    const manual = {
      ...editorial,
      editionId: randomUUID(), title: `Manual ${workId}`, author:'Autora de teste', category: 'book', label: '1ª edição',
    };
    const createManual = await request(`${submissions}/${workId}`, one, manual);
    assert.equal(createManual.status, 200);
    assert.equal(createManual.body.isPrivate, true);
    assert.equal(createManual.body.author,'Autora de teste');
    assert.deepEqual(await request(`${submissions}/${workId}`, one, manual), createManual);
    const manualSearch = '/catalog/editions?q=' + encodeURIComponent(manual.title);
    assert.equal((await request(manualSearch, two)).body.items.length, 0);
    assert.equal((await request(`${acervo}/registrations/${randomUUID()}`, one, {
      editionId: manual.editionId, quantity: 1,
    })).status, 200);

    const manualCopies = await request(`${acervo}/copies?editionId=${manual.editionId}`, one);
    assert.equal(manualCopies.status, 200);
    assert.equal(manualCopies.body.items.length, 1);
    const synced = await request(syncPath, one, { known: [] });
    assert.equal(synced.status, 200);
    const syncedEdition = synced.body.items.find(row => row.edition.id === manual.editionId)?.edition;
    assert.ok(syncedEdition);
    for (const [key, value] of Object.entries(editorial)) {
      assert.equal(manualCopies.body.items[0].edition[key], value, key);
      assert.equal(syncedEdition[key], value, key);
    }

    if (process.env.TEST_LIVE_AUTH === '1') {
      const outsiderWorkId = randomUUID();
      const outsiderEditionId = randomUUID();
      const outsiderManual = {
        editionId: outsiderEditionId, title: `Privado de B ${outsiderWorkId}`,
        author: 'Autora externa', category: 'book', label: '1ª edição',
      };
      assert.equal((await request(`${submissions}/${outsiderWorkId}`, two, outsiderManual)).status, 200);
      const featuredAcervo = `/collection/acervos/${randomUUID()}`;
      assert.equal((await request(featuredAcervo, two, { name: 'Acervo privado B' })).status, 200);
      assert.equal((await request(`${featuredAcervo}/registrations/${randomUUID()}`, two, {
        editionId: outsiderEditionId, quantity: 1,
      })).status, 200);

      const featured = '/social/profile/featured';
      const ownCandidates = (await request(featured + '/candidates', one)).body.items;
      const otherCandidates = (await request(featured + '/candidates', two)).body.items;
      assert.ok(ownCandidates.some(item => item.id === workId));
      assert.ok(!ownCandidates.some(item => item.id === outsiderWorkId));
      assert.ok(otherCandidates.some(item => item.id === outsiderWorkId));
      assert.equal((await request(featured, one, { workIds: [workId] })).status, 200);
      assert.deepEqual((await request(featured, two)).body.items, []);
      assert.equal((await request(featured, one, { workIds: [outsiderWorkId] })).status, 400);
      assert.deepEqual((await request(featured, one)).body.items.map(item => item.id), [workId]);
      assert.equal((await request(featured, two, { workIds: [outsiderWorkId] })).status, 200);
      assert.deepEqual((await request(featured, two)).body.items.map(item => item.id), [outsiderWorkId]);
    }

    assert.equal((await request(`${submissions}/${workId}/publication`, two, {})).status, 404);
    assert.deepEqual((await request(`${submissions}/${workId}/publication`, one, {})).body, { status: 'pending' });
    assert.equal((await request(`${submissions}/moderation`, fakeModerator)).status, 403);
    assert.ok((await request(`${submissions}/moderation`, moderator)).body.some(row => row.workId === workId));
    assert.equal((await request(`${submissions}/${workId}/review`, moderator, { status: 'approved' })).status, 200);
    assert.equal((await request(manualSearch, two)).body.items[0].isPrivate, false);
    assert.equal((await request(`${acervo}/copies`, two)).status, 404);


    const communityPost = `/social/posts/${randomUUID()}`;
    const privatePost = `/social/posts/${randomUUID()}`;
    const communityCaption = `Comunidade ${randomUUID()}`;
    const privateCaption = `Privado ${randomUUID()}`;
    const feed = (token) => request('/social/feed', token).then(res => res.body.items);
    assert.equal((await request('/social/preferences', one)).body.automatic, false);
    assert.equal((await request(communityPost, one, { caption: communityCaption, visibility: 'community' })).status, 200);
    assert.equal((await request(privatePost, one, { caption: privateCaption, visibility: 'private' })).status, 200);
    assert.ok((await feed(one)).some(row => row.caption === privateCaption));
    assert.ok((await feed(two)).some(row => row.caption === communityCaption));
    assert.ok((await feed(two)).every(row => row.caption !== privateCaption));
    assert.equal((await request(`${privatePost}/report`, two, { reason: 'Exemplo esperado de negação' })).status, 404);

    assert.equal((await request('/social/preferences', two, { displayName: 'Leitor teste', automatic: true })).status, 200);
    const firstChapter = initial.chapters[2].id;
    assert.equal((await request(`${reader}/chapters`, two, { chapterIds: [firstChapter], read: true, day })).status, 204);
    const automatic = (await feed(two)).find(row => row.kind === 'reading');
    assert.ok(automatic && automatic.visibility === 'private');
    assert.ok((await feed(one)).every(row => row.id !== automatic.id));
    assert.equal((await request(`/social/posts/${automatic.id}/visibility`, two, { visibility: 'community' })).status, 200);
    assert.ok((await feed(one)).some(row => row.id === automatic.id));

    if (process.env.TEST_LIVE_AUTH === '1') {
      const block = `/social/blocks/${decodeJwt(two).sub}`;
      assert.equal((await request(block, one, { active: true })).status, 200);
      assert.ok((await feed(two)).every(row => row.caption !== communityCaption));
      assert.ok((await feed(one)).every(row => row.id !== automatic.id));
      assert.equal((await request(block, one, { active: false })).status, 200);
    }
    assert.equal((await request(`${communityPost}/report`, two, { reason: 'Revisão de teste' })).status, 200);
    assert.equal((await request('/social/moderation', fakeModerator)).status, 403);
    const postId = communityPost.split('/').pop();
    assert.ok((await request('/social/moderation', moderator)).body.some(row => row.activityId === postId));
    assert.equal((await request(`/social/moderation/${postId}/${decodeJwt(two).sub}`, moderator, { decision: 'hidden' })).status, 200);
    assert.ok((await feed(one)).every(row => row.id !== postId));
    assert.ok((await feed(two)).every(row => row.id !== postId));
    const range = { firstChapterId: chapterTwo, lastChapterId: chapterEighty, day, read: true };
    assert.equal((await request(`${reader}/range`, two, range)).status, 403);
    const premium = await createToken(randomUUID(), { app_metadata: { meu_acervo_premium: true } });
    assert.equal((await request(`${reader}/range`, premium, range)).status, 204);
    const premiumRead = (await request(reader, premium)).body.chapters.filter(row => row.read);
    assert.equal(premiumRead.length, 79);
    assert.equal(premiumRead[0].id, chapterTwo);
    assert.equal(premiumRead.at(-1).id, chapterEighty);

    const beforeXp = (await request('/mascot', two, {})).body.xp;
    await request(`${reader}/chapters`, two, { chapterIds: [chapterTwo], read: false, day });
    await request(`${reader}/chapters`, two, { chapterIds: [chapterTwo], read: true, day });
    assert.equal((await request('/mascot', two, {})).body.xp, beforeXp);
    assert.equal((await request('/mascot', premium, {})).body.xp, 79);
    assert.equal((await request('/mascot', premium, {})).body.level, 1);
    assert.equal((await request('/mascot/equipment',premium,{rewardId:'golden_crown'})).status,409);
    const oldRewardXp = process.env.XP_PER_LEVEL;
    try {
      process.env.XP_PER_LEVEL='10';
      const evolved = await request('/mascot/equipment',premium,{rewardId:'golden_crown'});
      assert.equal(evolved.status,200);
      assert.equal(evolved.body.equippedReward,'golden_crown');
      assert.equal((await request('/mascot',premium,{})).body.equippedReward,'golden_crown');
      assert.equal((await request('/mascot/equipment',premium,{rewardId:null})).body.equippedReward,null);
    } finally {
      if (oldRewardXp === undefined) delete process.env.XP_PER_LEVEL;
      else process.env.XP_PER_LEVEL=oldRewardXp;
    }

    const oldXp = process.env.XP_PER_CHAPTER;
    const oldLevel = process.env.XP_PER_LEVEL;
    try {
      process.env.XP_PER_CHAPTER='3';
      process.env.XP_PER_LEVEL='50';
      const configured = (await request('/mascot',premium,{})).body;
      assert.deepEqual([configured.xp,configured.level,configured.xpPerLevel],[237,5,50]);
    } finally {
      if (oldXp === undefined) delete process.env.XP_PER_CHAPTER; else process.env.XP_PER_CHAPTER=oldXp;
      if (oldLevel === undefined) delete process.env.XP_PER_LEVEL; else process.env.XP_PER_LEVEL=oldLevel;
    }

    const correction = `${submissions}/corrections/${randomUUID()}`;
    const staleCorrection = `${submissions}/corrections/${randomUUID()}`;
    assert.equal((await request(correction, two, {editionId: manual.editionId, title: manual.title, category: manual.category, label: 'Edição corrigida'})).status, 200);
    assert.equal((await request(staleCorrection, two, {editionId: manual.editionId, title: manual.title, category: manual.category, label: 'Edição concorrente'})).status, 200);
    assert.equal((await request(manualSearch, one)).body.items[0].label, manual.label);
    assert.equal((await request(correction + '/review', two, { status: 'approved' })).status, 403);
    assert.equal((await request(correction + '/review', moderator, { status: 'approved' })).status, 200);
    assert.equal((await request(manualSearch, one)).body.items[0].label, 'Edição corrigida');
    assert.equal((await request(staleCorrection + '/review', moderator, { status: 'approved' })).status, 409);
    assert.equal((await request(manualSearch, one)).body.items[0].label, 'Edição corrigida');

    const coverDirectory = await mkdtemp(join(tmpdir(),'meu-acervo-covers-'));
    const configuredCoverDirectory = process.env.COVERS_DIRECTORY;
    process.env.COVERS_DIRECTORY = coverDirectory;
    try {
      const cover = `/catalog/editions/${manual.editionId}/cover`;
      const data = (await sharp({create:{width:12,height:20,channels:3,background:'#e7cb99'}}).png().toBuffer()).toString('base64');
      assert.equal((await request(cover,one,{data:Buffer.from('texto').toString('base64')})).status,400);
      assert.equal((await request(cover,one,{data})).status,200);
      const image = await request(cover,one);
      assert.equal(image.status,200);
      assert.equal((await sharp(Buffer.from(image.body)).metadata()).format,'webp');
      assert.equal((await request(cover,two)).status,404);
      const secondRegistration = await request(`${acervo}/registrations/${randomUUID()}`, one, {
        editionId: manual.editionId, quantity: 1,
      });
      assert.equal(secondRegistration.status, 200);
      const personal = `/collection/copies/${manualCopies.body.items[0].id}/cover`;
      const sibling = `/collection/copies/${secondRegistration.body.copyIds[0]}/cover`;
      const removableShelf = randomUUID();
      const siblingId = secondRegistration.body.copyIds[0];
      const removablePath = `${acervo}/shelves/${removableShelf}`;
      const siblingLocation = `${acervo}/copies/${siblingId}/location`;
      assert.equal((await request(removablePath, one, {name: 'Estante removível'})).status, 200);
      assert.equal((await request(siblingLocation, one, {shelfId: removableShelf, expectedShelfId: null})).status, 200);
      await request(removablePath + '/remove', two, {});
      assert.equal((await request(siblingLocation, one)).body.shelf.id, removableShelf);
      assert.equal((await request(removablePath + '/remove', one, {})).status, 200);
      assert.equal((await request(siblingLocation, one)).body.shelf, null);
      assert.ok((await request(`${acervo}/copies`, one)).body.items.some(copy => copy.id === siblingId));

      const personalData = (await sharp({create:{width:12,height:20,channels:3,background:'#3344cc'}}).png().toBuffer()).toString('base64');
      assert.equal((await request(personal, one, {data: personalData})).status, 200);
      const personalImage = await request(personal, one);
      assert.equal(personalImage.status, 200);
      assert.notDeepEqual(personalImage.body, image.body);
      assert.deepEqual((await request(personal, one, {data, ifMissing: true})).body,
        {saved: false});
      assert.deepEqual((await request(personal, one)).body, personalImage.body);
      assert.equal((await request(sibling, one)).status, 404);
      assert.equal((await request(personal, two)).status, 404);
      assert.equal((await request(personal, two, {data})).status, 404);
      assert.deepEqual((await request(personal, one)).body, personalImage.body);
      assert.deepEqual((await request(cover, one)).body, image.body);
      const version = (await request(personal + '/version', one)).body.version;
      assert.equal((await request(personal + '/version', two)).status, 404);
      const replacement = await request(personal, one, {data, expectedVersion: version});
      assert.equal(replacement.status, 200);
      assert.notEqual(replacement.body.version, version);
      const concurrent = await request(personal, one, {data: personalData, expectedVersion: version});
      assert.equal(concurrent.status, 409);
      assert.equal(concurrent.body.current.coverVersion, replacement.body.version);
      assert.equal((await request(personal + '/remove', one, {expectedVersion: version})).status, 409);
      assert.equal((await request(personal + '/remove', two, {expectedVersion: replacement.body.version})).status, 404);
      assert.equal((await request(personal + '/remove', one, {expectedVersion: replacement.body.version})).status, 200);
      assert.equal((await request(personal + '/remove', one, {expectedVersion: replacement.body.version})).status, 200);
      assert.equal((await request(personal, one)).status, 404);
      assert.deepEqual((await request(cover, one)).body, image.body);
      if (process.env.TEST_LIVE_AUTH === '1') {
        const shared = `/catalog/shared-covers/${manual.editionId}`;
        assert.equal((await request(shared, two)).status, 404);
        assert.equal((await request(shared, one, { consent: false })).status, 400);
        const proposal = await request(shared, one, { consent: true });
        assert.equal(proposal.status, 200);
        const draft = `/catalog/cover-requests/${proposal.body.id}`;
        assert.equal((await request(shared, two)).status, 404);
        assert.deepEqual((await request('/catalog/cover-requests', two)).body, []);
        assert.equal((await request(draft + '/image', two)).status, 403);
        assert.equal((await request(draft + '/review', two, { status: 'approved' })).status, 403);
        const ownCoverRequests = '/catalog/cover-requests?editionId=' + manual.editionId;
        assert.equal((await request(ownCoverRequests, one)).body[0].status, 'pending');
        assert.equal((await request(draft + '/review', moderator, { status: 'rejected', reason: '   ' })).status, 400);
        const reason = 'A imagem é de outra edição.';
        assert.equal((await request(draft + '/review', moderator, { status: 'rejected', reason })).status, 200);
        const rejected = (await request(ownCoverRequests, one)).body[0];
        assert.equal(rejected.status, 'rejected');
        assert.equal(rejected.rejectionReason, reason);
        assert.deepEqual((await request(ownCoverRequests, two)).body, []);
        assert.equal((await request(cover, one)).status, 200);
        assert.equal((await request(shared, two)).status, 404);
        const resubmitted = await request(shared, one, { consent: true });
        assert.equal(resubmitted.status, 200);
        const accepted = '/catalog/cover-requests/' + resubmitted.body.id;
        assert.equal((await request(accepted + '/image', moderator)).status, 200);
        assert.equal((await request(accepted + '/review', moderator, { status: 'approved' })).status, 200);
        assert.deepEqual((await request(shared, two)).body, image.body);
        assert.equal((await request(cover, two)).status, 404);
        assert.equal((await request(accepted + '/withdraw', one, {})).status, 200);
        assert.equal((await request(shared, two)).status, 404);
        assert.equal((await request(cover, one)).status, 200);
      }

      const oldLimit = process.env.COVER_MAX_BYTES;
      process.env.COVER_MAX_BYTES='65536';
      try {
        assert.equal((await request('/catalog/covers/settings',one)).body.maxBytes,65536);
        const tooLarge = Buffer.alloc(65537).toString('base64');
        assert.equal((await request(cover,one,{data:tooLarge})).status,400);
      } finally {
        if (oldLimit === undefined) delete process.env.COVER_MAX_BYTES; else process.env.COVER_MAX_BYTES=oldLimit;
      }
    } finally {
      if (configuredCoverDirectory === undefined) delete process.env.COVERS_DIRECTORY;
      else process.env.COVERS_DIRECTORY=configuredCoverDirectory;
      await rm(coverDirectory,{recursive:true,force:true});
    }

    const interactions = `/social/posts/${randomUUID()}`;
    const interactionsId = interactions.split('/').pop();
    assert.equal((await request(interactions,one,{caption:'Interações de teste',visibility:'community'})).status,200);
    assert.equal((await request(interactions+'/like',two,{active:true})).status,200);
    assert.equal((await request(interactions+'/like',two,{active:true})).status,200);
    const comment = interactions + '/comments/' + randomUUID();
    assert.equal((await request(comment,two,{message:'Vou ler esse título.'})).status,200);
    assert.equal((await request(comment,two,{message:'Vou ler esse título.'})).status,200);
    const liked = (await feed(two)).find(item => item.id === interactionsId);
    assert.equal(liked.likeCount,1);
    assert.equal(liked.commentCount,1);
    assert.equal(liked.liked,true);
    assert.equal((await request(comment+'/removal',one,{})).status,200);
    assert.equal((await request(interactions+'/comments',one)).body.items.length,1);
    if (process.env.TEST_LIVE_AUTH === '1') {
      const owner = decodeJwt(one).sub;
      assert.equal((await request('/social/following/'+owner,two,{active:true})).status,200);
      assert.equal((await request('/social/following',two)).body[0].id,owner);
      const followed = (await request('/social/feed?scope=following',two)).body.items;
      assert.ok(followed.some(item => item.id === interactionsId && item.following));
      assert.equal((await request('/social/blocks/'+decodeJwt(two).sub,one,{active:true})).status,200);
      assert.equal((await request(interactions+'/comments',two)).status,404);
      assert.ok((await feed(two)).every(item => item.id !== interactionsId));
      const authorView = (await feed(one)).find(item => item.id === interactionsId);
      assert.equal(authorView.commentCount,0);
      assert.equal(authorView.likeCount,0);
    }



  } finally {
    await app.close();
  }
});

test('administra o Premium e exclui uma conta fictícia com revogação de sessões', {
  skip: !startConfigured || process.env.TEST_LIVE_AUTH !== '1',
}, async () => {
  const app = await createApplication(false);
  const directory = await mkdtemp(join(tmpdir(),'acervo-erase-'));
  const existingDirectory = process.env.COVERS_DIRECTORY;
  process.env.COVERS_DIRECTORY = directory;
  try {
    await app.listen(0,'127.0.0.1');
    const base = await app.getUrl();
    const email = `erase-${randomUUID()}@example.test`;
    const password = randomUUID();
    const auth = (path,body) => fetch(`${process.env.SUPABASE_URL}/auth/v1/${path}`, {
      method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body),
    });
    const signup = await auth('signup',{email,password});
    assert.equal(signup.status,200);
    const {access_token: user} = await signup.json();
    const target = decodeJwt(user).sub;
    const admin = await createToken(randomUUID(),{app_metadata:{meu_acervo_premium_admin:true}});
    const api = (path,token,body) => fetch(base+path,{
      method:body ? 'PUT' : 'GET',
      headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json'},
      body:body ? JSON.stringify(body) : undefined,
    });
    const library = `/collection/acervos/${randomUUID()}`;
    assert.equal((await api(library,user,{name:'Acervo fictício'})).status,200);
    const catalogue = await (await api('/catalog/editions?q=Horizonte',user)).json();
    const edition = catalogue.items[0].id;
    const image = await sharp({create:{width:16,height:16,channels:3,background:'#008068'}}).png().toBuffer();
    assert.equal((await api(`/catalog/editions/${edition}/cover`,user,{data:image.toString('base64')})).status,200);
    const privateCover = join(directory,target,edition+'.webp');
    await access(privateCover);
    const photo = `/account/profile-photo?owner=${target}`;
    const review = `/account/reviews/${edition}?owner=${target}`;
    const secondLogin = await auth('token?grant_type=password', { email, password });
    assert.equal(secondLogin.status, 200);
    const { access_token: secondDevice } = await secondLogin.json();
    assert.notEqual(secondDevice, user);
    assert.deepEqual(await (await api(photo, secondDevice)).json(), { value: null });
    assert.equal((await api(photo, user, { value: 'bm90LWFuLWltYWdl' })).status, 400);
    const photoValue = image.toString('base64');
    assert.equal((await api(photo, user, { value: photoValue })).status, 200);
    const savedPhoto = (await (await api(photo, secondDevice)).json()).value;
    assert.equal((await sharp(Buffer.from(savedPhoto, 'base64')).metadata()).format, 'webp');
    assert.deepEqual(await (await api(review, user, { value: 'Primeira leitura', onlyIfAbsent: true })).json(),
      { value: 'Primeira leitura' });
    assert.deepEqual(await (await api(review, secondDevice)).json(), { value: 'Primeira leitura' });
    assert.equal((await api(review, secondDevice, { value: '' })).status, 200);
    assert.deepEqual(await (await api(review, user, { value: 'Resenha antiga', onlyIfAbsent: true })).json(),
      { value: '' });
    assert.equal((await api(photo, secondDevice, { value: '' })).status, 200);
    assert.deepEqual(await (await api(photo, user, { value: photoValue, onlyIfAbsent: true })).json(), { value: '' });
    assert.equal((await api(photo, user, { value: photoValue })).status, 200);
    assert.equal((await api(review, user, { value: 'Resenha atualizada' })).status, 200);

    const otherToken = await createToken(randomUUID());
    const otherId = decodeJwt(otherToken).sub;
    assert.equal((await api(`/catalog/editions/${edition}/cover`,otherToken,{data:image.toString('base64')})).status,200);
    await app.get(Database).asUser(target, async db => {
      await db.query("insert into system.user_interests (genre) values ('Fantasia')");
      await db.query("insert into system.user_privacy_settings (profile_public) values (true)");
      await db.query(
        "insert into reading.reading_notes (work_id, content) select work_id, $2 from catalog.editions where id=$1",
        [edition, 'Anotação pessoal'],
      );
    });
    await app.get(Database).asUser(otherId, db => db.query(
      "insert into system.user_interests (genre) values ('Suspense')",
    ));
    const otherExport = await (await api('/account/export',otherToken)).json();
    assert.deepEqual(otherExport.data.interests,['Suspense']);
    assert.deepEqual(otherExport.data.readingNotes,[]);
    assert.equal(otherExport.data.privacySettings,null);
    assert.equal(otherExport.data.profilePhoto, null);
    assert.deepEqual(otherExport.data.bookReviews, []);
    assert.equal((await api(photo, otherToken)).status, 403);
    assert.deepEqual(await (await api(review.replace(target, otherId), otherToken)).json(), { value: null });

    const archive = await api('/account/export/archive',user);
    assert.equal(archive.status,200);
    assert.equal(archive.headers.get('content-type'),'application/zip');
    assert.match(archive.headers.get('cache-control'),/no-store/);
    const path = join(directory,'export.zip');
    await writeFile(path,Buffer.from(await archive.arrayBuffer()));
    const entries = execFileSync('unzip',['-Z1',path],{encoding:'utf8'}).trim().split('\n');
    assert.deepEqual(entries,['dados-da-conta.json',`capas/${edition}.webp`]);
    const archiveJson = JSON.parse(execFileSync('unzip',['-p',path,'dados-da-conta.json'],{encoding:'utf8'}));
    assert.equal(archiveJson.email,email);
    assert.equal(archiveJson.data.acervos[0].name,'Acervo fictício');
    assert.deepEqual(archiveJson.data.interests,['Fantasia']);
    assert.equal(archiveJson.data.readingNotes[0].content,'Anotação pessoal');
    assert.equal(archiveJson.data.privacySettings.profile_public,true);
    assert.equal(archiveJson.data.profilePhoto, savedPhoto);
    assert.deepEqual(archiveJson.data.bookReviews, [{ editionId: edition, text: 'Resenha atualizada' }]);
    const media = execFileSync('unzip',['-p',path,`capas/${edition}.webp`]);
    assert.deepEqual(media,Buffer.from(await (await api(`/catalog/editions/${edition}/cover`,user)).arrayBuffer()));
    assert.equal((await sharp(media).metadata()).format,'webp');

    const postId = randomUUID();
    assert.equal((await api(`/social/posts/${postId}`,user,{caption:'Post a apagar',visibility:'community'})).status,200);
    const beforeFeed = await (await api('/social/feed',admin)).json();
    assert.ok(beforeFeed.items.some(item=>item.id===postId));
    const lookup = `/billing/admin/accounts/${target}`;
    assert.equal((await api(lookup,user)).status,403);
    assert.equal((await (await api(lookup,admin)).json()).manualUntil,null);
    const grantPath = `/billing/admin/grants/${target}`;
    assert.equal((await api(grantPath,user,{days:7})).status,403);
    assert.equal((await api(grantPath,admin,{days:7})).status,200);
    assert.equal((await (await api('/billing/status',user)).json()).premium,true);
    const consulted = await (await api(lookup,admin)).json();
    assert.equal(consulted.manualActive,true);
    assert.ok(consulted.manualUntil);
    assert.equal(consulted.legacy,false);
    const dashboard = await (await api('/billing/admin',admin)).json();
    assert.ok(dashboard.events.some(event=>event.accountId===target && event.validUntil));
    assert.equal((await api(grantPath,admin,{days:0})).status,200);
    assert.equal((await (await api('/billing/status',user)).json()).premium,false);
    assert.equal((await api(grantPath,admin,{days:1})).status,200);

    const covers = app.get(Covers);
    const failedCleanup = mock.method(covers,'eraseAccount',async () => {
      throw new Error('Falha fictícia no armazenamento');
    });
    try {
      const erased = await api('/account/deletion',user,{confirmation:'EXCLUIR'});
      assert.deepEqual(await erased.json(),{deleted:true});
      assert.equal((await api('/account/export',user)).status,401);
      assert.equal(failedCleanup.mock.callCount(),1);
      await access(privateCover);
    } finally {
      failedCleanup.mock.restore();
    }
    assert.deepEqual(await app.get(AccountService).retryCoverCleanup(),{checked:1,pending:0});
    assert.deepEqual(await app.get(AccountService).retryCoverCleanup(),{checked:0,pending:0});
    await access(join(directory,otherId,edition+'.webp'));
    await assert.rejects(access(privateCover),{code:'ENOENT'});
    const afterFeed = await (await api('/social/feed',admin)).json();
    assert.ok(!afterFeed.items.some(item=>item.id===postId));
    assert.equal((await api('/account/export',user)).status,401);
    assert.equal((await api(lookup,admin)).status,404);
    assert.equal((await auth('token?grant_type=password',{email,password})).status,400);
    assert.equal((await api(grantPath,admin,{days:7})).status,400);
    const after = await (await api('/billing/admin',admin)).json();
    assert.ok(!after.events.some(event=>event.accountId===target));
  } finally {
    if (existingDirectory === undefined) delete process.env.COVERS_DIRECTORY;
    else process.env.COVERS_DIRECTORY = existingDirectory;
    await app.close();
    await rm(directory,{recursive:true,force:true});
  }
});
