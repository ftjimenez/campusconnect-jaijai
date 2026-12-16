// Run on Node.js 18+ after both deployments. No credentials or account creation.
import { strict as assert } from 'node:assert';

function origin(input) {
  const url = new URL(input);
  assert(url.protocol === 'https:' && url.href === url.origin + '/',
    'Supply an HTTPS origin only, with no path, credentials, query or fragment.');
  return url.origin;
}
async function check(label, url, expected, options = {}) {
  const response = await fetch(url, {
    redirect: 'error', signal: AbortSignal.timeout(120000), ...options
  });
  assert.equal(response.status, expected, label + ' returned HTTP ' + response.status);
  return response;
}
async function verify() {
  assert(process.argv.length === 4, 'Usage: node deploy/verify.mjs <Render origin> <Vercel origin>');
  const api = origin(process.argv[2]);
  const site = origin(process.argv[3]);
  assert.notEqual(api, site, 'Use two separate origins.');
  await check('Laravel', api + '/up', 200);
  const health = await check('API health', api + '/api/v1/health', 200);
  assert.equal((await health.json()).success, true, 'API health payload did not match.');
  console.log('PASS  Laravel and API health');
  const ready = await check('Database readiness', api + '/api/v1/ready', 200);
  assert.equal((await ready.json()).ready, true, 'Could not read the migrated users table.');
  console.log('PASS  Database and users table');
  const preflight = await check('CORS preflight', api + '/api/v1/auth/login', 204, {
    method: 'OPTIONS',
    headers: { Origin: site, 'Access-Control-Request-Method': 'POST',
      'Access-Control-Request-Headers': 'authorization,content-type' }
  });
  const cors = 'access-control-allow-';
  assert.equal(preflight.headers.get(cors + 'origin'), site, 'Check FRONTEND_URL on Render.');
  const allowed = key => (preflight.headers.get(cors + key) || '').toLowerCase().split(/\s*,\s*/);
  assert(allowed('methods').includes('post'), 'POST missing from CORS response.');
  for (const name of ['authorization', 'content-type']) {
    assert(allowed('headers').includes(name), 'Missing CORS header ' + name);
  }
  const me = await check('Unauthenticated profile', api + '/api/v1/auth/me', 401, {
    headers: { Accept: 'application/json', Origin: site }
  });
  assert.equal(me.headers.get(cors + 'origin'), site, 'The API did not allow the production origin.');
  console.log('PASS  Login preflight and protected profile');
  const web = await check('Flutter page', site + '/', 200);
  assert((await web.text()).includes('flutter_bootstrap.js'), 'Expected the public Flutter page.');
  const bundle = await check('Flutter bundle', site + '/main.dart.js', 200);
  assert((await bundle.text()).includes(api + '/api/v1'),
    'Set BASE_URL on Vercel to the new API URL with /api/v1 and rebuild.');
  console.log('PASS  Flutter bundle contains the expected API URL');
  console.log('No user data was submitted. Test sign-in separately with a demo account when ready.');
}
verify().catch(error => {
  console.error('FAIL ', error.message, error.cause?.message || '');
  process.exitCode = 1;
});
