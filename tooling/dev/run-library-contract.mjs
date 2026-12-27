import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { createApplication } from '../../apps/api/dist/application.js';

for (const name of ['SUPABASE_URL', 'DATABASE_URL']) {
  assert.equal(new URL(process.env[name]).hostname, '127.0.0.1',
    'A matriz utiliza apenas o Supabase descartável do ambiente local.');
}

const signup = await fetch(new URL('/auth/v1/signup', process.env.SUPABASE_URL), {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    email: `contract-${randomUUID()}@example.com`,
    password: randomUUID(),
  }),
});
assert.equal(signup.status, 200, 'Criar conta fictícia no GoTrue local');
const { access_token: token } = await signup.json();
assert.ok(token, 'O GoTrue local deve fornecer uma sessão autenticada');

const app = await createApplication(false);
try {
  await app.listen(0, '127.0.0.1');
  const child = spawn(process.env.FLUTTER_BIN ?? 'flutter', [
    'test', '--no-pub', '--reporter', 'expanded',
    'test/features/collection/library_adapter_contract_test.dart',
  ], {
    cwd: fileURLToPath(new URL('../../apps/client/', import.meta.url)),
    env: {
      ...process.env,
      LIBRARY_CONTRACT_API_URL: await app.getUrl(),
      LIBRARY_CONTRACT_ACCESS_TOKEN: token,
    },
    stdio: 'inherit',
  });
  process.exitCode = await new Promise((resolve, reject) => {
    child.once('error', reject);
    child.once('exit', code => resolve(code ?? 1));
  });
} finally {
  await app.close();
}
