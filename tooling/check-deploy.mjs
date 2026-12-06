const [apiAddress, webAddress] = process.argv.slice(2);

function origin(address, label) {
  const url = new URL(address ?? '');
  if (url.protocol !== 'https:' || url.username || url.password || url.href !== `${url.origin}/`) {
    throw new Error(`Informe uma origem HTTPS válida para ${label}.`);
  }
  return url.origin;
}

async function checkDeployment() {
  const api = origin(apiAddress, 'a API');
  const web = origin(webAddress, 'o site');

  const health = await fetch(`${api}/health`, { signal: AbortSignal.timeout(15_000) });
  if (!health.ok || (await health.json()).status !== 'ok') {
    throw new Error(`A API não confirmou seu estado em /health (HTTP ${health.status}).`);
  }

  const preflight = await fetch(`${api}/catalog/editions`, {
    method: 'OPTIONS',
    headers: {
      Origin: web,
      'Access-Control-Request-Method': 'GET',
      'Access-Control-Request-Headers': 'authorization',
    },
    signal: AbortSignal.timeout(15_000),
  });
  const methods = preflight.headers.get('access-control-allow-methods') ?? '';
  const headers = preflight.headers.get('access-control-allow-headers') ?? '';
  if (!preflight.ok || preflight.headers.get('access-control-allow-origin') !== web ||
      !methods.split(',').some((method) => method.trim() === 'GET') ||
      !headers.split(',').some((header) => header.trim().toLowerCase() === 'authorization')) {
    throw new Error(`O navegador não pode consultar o catálogo a partir de ${web} (CORS, HTTP ${preflight.status}). Confira CLIENT_ORIGINS na API.`);
  }

  console.log('A API respondeu em /health e autorizou a origem Web para consultar o catálogo.');
}

try {
  await checkDeployment();
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
