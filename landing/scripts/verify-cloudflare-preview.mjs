import { createHash } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import path from 'node:path';

const baseUrl = (process.env.QA_BASE_URL ?? 'http://127.0.0.1:8787').replace(/\/$/, '');
const contactMode = process.env.QA_CONTACT_MODE ?? 'skip';
const sourceApk = path.resolve('public', 'journeysync.apk');

const expectedRoutes = new Map([
  ['/', 200],
  ['/about', 200],
  ['/account-deletion', 200],
  ['/community-guidelines', 200],
  ['/contact', 200],
  ['/cookies', 200],
  ['/download', 200],
  ['/faq', 200],
  ['/features', 200],
  ['/how-it-works', 200],
  ['/maintenance', 200],
  ['/offline', 200],
  ['/privacy', 200],
  ['/safety-guidelines', 200],
  ['/safety', 200],
  ['/terms', 200],
  ['/403', 200],
  ['/404', 404],
  ['/500', 500],
  ['/beta/download', 200],
  ['/robots.txt', 200],
  ['/sitemap.xml', 200],
  ['/does-not-exist', 404],
]);

function fail(message) {
  throw new Error(message);
}

async function hashFile(file) {
  const hash = createHash('sha256');
  for await (const chunk of createReadStream(file)) hash.update(chunk);
  return hash.digest('hex').toUpperCase();
}

async function hashResponse(response) {
  if (!response.body) fail('APK response body is missing.');
  const hash = createHash('sha256');
  let bytes = 0;
  for await (const chunk of response.body) {
    bytes += chunk.byteLength;
    hash.update(chunk);
  }
  return { bytes, sha256: hash.digest('hex').toUpperCase() };
}

for (const [route, expectedStatus] of expectedRoutes) {
  const response = await fetch(`${baseUrl}${route}`, { redirect: 'manual' });
  if (response.status !== expectedStatus) {
    fail(`${route}: expected ${expectedStatus}, received ${response.status}`);
  }
}

const homepage = await fetch(`${baseUrl}/`);
for (const header of [
  'content-security-policy',
  'strict-transport-security',
  'x-content-type-options',
  'x-frame-options',
  'referrer-policy',
  'permissions-policy',
]) {
  if (!homepage.headers.has(header)) fail(`Homepage is missing ${header}.`);
}

for (const method of ['GET', 'HEAD', 'PUT']) {
  const response = await fetch(`${baseUrl}/api/contact`, { method });
  if (response.status !== 405) fail(`/api/contact ${method}: expected 405, received ${response.status}`);
}

const invalidContact = await fetch(`${baseUrl}/api/contact`, {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: '{}',
});
if (invalidContact.status !== 400) {
  fail(`/api/contact invalid POST: expected 400, received ${invalidContact.status}`);
}

if (contactMode === 'unconfigured') {
  const validContact = await fetch(`${baseUrl}/api/contact`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: 'Cloudflare preview test',
      email: 'preview@example.invalid',
      topic: 'migration',
      message: 'Local failure-mode verification only.',
    }),
  });
  if (validContact.status !== 503) {
    fail(`/api/contact unconfigured POST: expected 503, received ${validContact.status}`);
  }
}

const apkHead = await fetch(`${baseUrl}/journeysync.apk?v=preview`, { method: 'HEAD' });
if (apkHead.status !== 200) fail(`APK HEAD: expected 200, received ${apkHead.status}`);
const expectedApkHeaders = {
  'cache-control': 'no-store, max-age=0',
  'content-disposition': 'attachment; filename="JourneySync.apk"',
  'content-type': 'application/vnd.android.package-archive',
};
for (const [header, expected] of Object.entries(expectedApkHeaders)) {
  if (apkHead.headers.get(header) !== expected) {
    fail(`APK ${header}: expected ${expected}, received ${apkHead.headers.get(header)}`);
  }
}

const rangeResponse = await fetch(`${baseUrl}/journeysync.apk?v=preview`, {
  headers: { Range: 'bytes=100-199' },
});
if (rangeResponse.status !== 206) {
  fail(`APK range: expected 206, received ${rangeResponse.status}`);
}
if (rangeResponse.headers.get('content-range') !== `bytes 100-199/${apkHead.headers.get('content-length')}`) {
  fail(`APK range returned an unexpected Content-Range header.`);
}
if ((await rangeResponse.arrayBuffer()).byteLength !== 100) fail('APK range did not return 100 bytes.');

const sourceStats = await stat(sourceApk);
const sourceSha256 = await hashFile(sourceApk);
const apkResponse = await fetch(`${baseUrl}/journeysync.apk?v=preview`);
if (apkResponse.status !== 200) fail(`APK GET: expected 200, received ${apkResponse.status}`);
const downloaded = await hashResponse(apkResponse);
if (downloaded.bytes !== sourceStats.size) {
  fail(`APK length mismatch: expected ${sourceStats.size}, received ${downloaded.bytes}`);
}
if (downloaded.sha256 !== sourceSha256) {
  fail(`APK SHA-256 mismatch: expected ${sourceSha256}, received ${downloaded.sha256}`);
}

console.log(
  JSON.stringify(
    {
      baseUrl,
      routes: expectedRoutes.size,
      contactMode,
      apkBytes: downloaded.bytes,
      apkSha256: downloaded.sha256,
      result: 'pass',
    },
    null,
    2,
  ),
);
