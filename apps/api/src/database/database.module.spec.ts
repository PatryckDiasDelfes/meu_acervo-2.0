import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Client } from 'pg';
import { databasePoolConfig } from './database.module.js';

test('preserva a configuração PostgreSQL quando nenhuma CA é fornecida', () => {
  const connectionString = 'postgres://backend@localhost/postgres';
  assert.deepEqual(databasePoolConfig(connectionString, '  '), {
    connectionString,
    connectionTimeoutMillis: 5000,
  });
});

test('o driver usa a CA configurada e exige validação TLS mesmo com SSL na URI', () => {
  const certificate = '-----BEGIN CERTIFICATE-----\nfixture\n-----END CERTIFICATE-----';
  const options = databasePoolConfig(
    'postgres://backend:p%40ss@db.example.test/postgres?sslmode=require&application_name=acervo',
    certificate.replaceAll('\n', '\\n'),
  );
  const client = new Client(options);
  assert.equal(client.host, 'db.example.test');
  assert.equal(client.password, 'p@ss');
  assert.equal(new URL(options.connectionString!).searchParams.get('application_name'), 'acervo');
  assert.deepEqual(client.ssl, { ca: certificate, rejectUnauthorized: true });
});
