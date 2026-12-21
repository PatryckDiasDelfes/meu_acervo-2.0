import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import test from 'node:test';
import { exportJWK, generateKeyPair, SignJWT } from 'jose';
import { SupabaseAuthGuard } from '../dist/auth/auth.module.js';

test('JWKS indisponível retorna 503 e tokens inválidos continuam retornando 401', async t => {
  const keys = await generateKeyPair('ES256');
  const other = await generateKeyPair('ES256');
  const jwk = { ...await exportJWK(keys.publicKey), kid: 'test-key', alg: 'ES256' };
  let available = false;
  const server = createServer((_req, res) => {
    res.writeHead(available ? 200 : 503, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ keys: [jwk] }));
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const previous = new Map(['SUPABASE_URL', 'SUPABASE_JWT_SECRET', 'SUPABASE_JWT_ISSUER']
    .map(key => [key, process.env[key]]));
  t.after(async () => {
    for (const [key, value] of previous) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
    await new Promise((resolve, reject) => server.close(error => error ? reject(error) : resolve()));
  });
  const base = `http://127.0.0.1:${server.address().port}`;
  process.env.SUPABASE_URL = base;
  delete process.env.SUPABASE_JWT_SECRET;
  delete process.env.SUPABASE_JWT_ISSUER;
  const token = (key, ttl) => new SignJWT({ role: 'authenticated' })
    .setProtectedHeader({ alg: 'ES256', kid: 'test-key' })
    .setIssuer(`${base}/auth/v1`)
    .setAudience('authenticated')
    .setSubject('00000000-0000-0000-0000-000000000001')
    .setIssuedAt()
    .setExpirationTime(Math.floor(Date.now() / 1000) + ttl)
    .sign(key);
  const guard = new SupabaseAuthGuard();
  const verify = value => guard.canActivate({
    switchToHttp: () => ({ getRequest: () => ({ headers: { authorization: `Bearer ${value}` } }) }),
  });
  const valid = await token(keys.privateKey, 600);
  await assert.rejects(verify(valid), { status: 503 });
  available = true;
  assert.equal(await verify(valid), true);
  await assert.rejects(verify(await token(other.privateKey, 600)), { status: 401 });
  await assert.rejects(verify(await token(keys.privateKey, -600)), { status: 401 });
  await assert.rejects(verify('invalid'), { status: 401 });
});
