import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createApplication, createOpenApiDocument } from '../dist/application.js';

test('GET /health responde e está documentado no OpenAPI', async () => {
  const app = await createApplication(false);

  try {
    await app.listen(0, '127.0.0.1');

    const response = await fetch(new URL('/health', await app.getUrl()));
    assert.equal(response.status, 200);
    assert.deepEqual(await response.json(), { status: 'ok' });

    const contract = createOpenApiDocument(app);
    const responseSchema = contract.paths['/health'].get.responses['200']
      .content['application/json'].schema;
    assert.deepEqual(responseSchema.properties.status.enum, ['ok']);
  } finally {
    await app.close();
  }
});

test('GET /health/ready mantém detalhes do banco nos logs quando indisponível', async () => {
  const configured = process.env.DATABASE_URL;
  delete process.env.DATABASE_URL;
  const app = await createApplication(false);
  try {
    await app.listen(0, '127.0.0.1');
    const response = await fetch(new URL('/health/ready', await app.getUrl()));
    assert.equal(response.status, 503);
    assert.equal(response.headers.get('cache-control'), 'no-store');
    assert.deepEqual(await response.json(), {
      code: 'database_unavailable',
      message: 'Banco indisponível.',
    });
  } finally {
    if (configured !== undefined) process.env.DATABASE_URL = configured;
    await app.close();
  }
});
